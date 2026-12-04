// Het emojipaneel, zoals het emojitoetsenbord van iOS 26 (21 okt, met een screenshot van Apple's: "dit is hoe de
// emoji's eruitzien, ik wil dat je dit ook aanpast"): bovenaan "Zoek emoji", daaronder vier rijen grote emoji die opzij
// scrollen (zonder kopjes), onderaan ABC, de groepen (de groep waar je bent in een rondje) en wissen.
// Zoeken: tik op "Zoek emoji", typ met de gewone toetsen; de emoji die passen staan erboven (EmojiZoekBalk). De
// zoekwoorden komen uit emoji-zoek-<taal>.txt (emojibase-data, in de taal van Melo).
// "Vaak gebruikt" bewaart het toetsenbord in zijn eigen vak op de iPhone (UserDefaults van de extensie), nergens anders.
import UIKit
import SwiftUI

final class EmojiVlak: UIView, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {
  private let m: Toetsenbord
  private var groepen: [[String]] = []
  private let zoekVeld = ZoekVeld()
  private let raster: UICollectionView
  private let opmaak = UICollectionViewFlowLayout()
  private let abc = UIButton(type: .custom), wis = UIButton(type: .custom)
  private var knoppen: [UIButton] = []
  private let keuze = UIView()   // het rondje achter de groep waar je bent
  private var huidig = -1
  private var herhaal: Timer?
  /// Hoe hoog de strook boven de toetsen is (daar staat "Zoek emoji"); KeyboardViewController zet dit.
  var strook: CGFloat = 50 { didSet { setNeedsLayout() } }
  var rijen: Int = 4 { didSet { setNeedsLayout() } }

  static let namen: [String] = [
    L("Vaak gebruikt", "Frequently used", "Häufig benutzt"),
    L("Smileys en mensen", "Smileys & people", "Smileys & Personen"),
    L("Dieren en natuur", "Animals & nature", "Tiere & Natur"),
    L("Eten en drinken", "Food & drink", "Essen & Trinken"),
    L("Activiteiten", "Activity", "Aktivitäten"),
    L("Reizen en plaatsen", "Travel & places", "Reisen & Orte"),
    L("Voorwerpen", "Objects", "Objekte"),
    L("Symbolen", "Symbols", "Symbole"),
    L("Vlaggen", "Flags", "Flaggen"),
  ]
  private static let iconen = ["clock", "face.smiling", "dog", "carrot", "soccerball", "car", "lightbulb", "heart", "flag"]

  // MARK: vaak gebruikt

  private static let sleutel = "melo.emoji.recent"
  /// Wat iOS ook laat zien voordat je zelf emoji hebt gebruikt.
  private static let standaard = ["😂", "❤️", "😍", "🤣", "😊", "🙏", "💕", "😭", "😘", "👍", "😅", "👏", "😁", "🔥", "🥰", "💔", "💖", "😢"]
  static var recent: [String] {
    get { (UserDefaults.standard.array(forKey: sleutel) as? [String]).flatMap { $0.isEmpty ? nil : $0 } ?? standaard }
    set { UserDefaults.standard.set(Array(newValue.prefix(30)), forKey: sleutel) }
  }
  /// Een gebruikte emoji vooraan in "vaak gebruikt" (pas zichtbaar als het paneel weer opengaat, zodat niets verschuift).
  static func gebruikt(_ e: String) { var r = recent.filter { $0 != e }; r.insert(e, at: 0); recent = r }

  init(m: Toetsenbord) {
    self.m = m
    opmaak.scrollDirection = .horizontal
    opmaak.minimumLineSpacing = 0; opmaak.minimumInteritemSpacing = 0
    raster = UICollectionView(frame: .zero, collectionViewLayout: opmaak)
    super.init(frame: .zero)
    backgroundColor = .clear
    groepen = [Self.recent] + EmojiLijst.groepen.map { $0.split(separator: " ").map(String.init) }

    zoekVeld.addTarget(self, action: #selector(zoek), for: .touchUpInside)
    addSubview(zoekVeld)

    raster.backgroundColor = .clear
    raster.showsHorizontalScrollIndicator = false
    raster.delaysContentTouches = false
    raster.dataSource = self; raster.delegate = self
    raster.register(Cel.self, forCellWithReuseIdentifier: "e")
    addSubview(raster)

    keuze.isUserInteractionEnabled = false
    keuze.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.16) : UIColor(white: 0, alpha: 0.09) }
    addSubview(keuze)

    abc.setTitle("ABC", for: .normal); abc.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
    abc.setTitleColor(.label, for: .normal)
    abc.addTarget(self, action: #selector(naarLetters), for: .touchUpInside)
    abc.addTarget(self, action: #selector(klik), for: .touchDown)
    addSubview(abc)
    for (i, n) in Self.iconen.enumerated() {
      let b = UIButton(type: .custom)
      b.setImage(UIImage(systemName: n, withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .regular)), for: .normal)
      b.tintColor = .label; b.tag = i
      b.accessibilityLabel = Self.namen[i]
      b.addTarget(self, action: #selector(naarGroep(_:)), for: .touchUpInside)
      addSubview(b); knoppen.append(b)
    }
    wis.setImage(UIImage(systemName: "delete.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 21)), for: .normal)
    wis.tintColor = .label
    wis.accessibilityLabel = L("wis", "delete", "löschen")
    wis.addTarget(self, action: #selector(wisNeer), for: .touchDown)
    wis.addTarget(self, action: #selector(wisOp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
    addSubview(wis)
    zetGroep(0)
  }
  required init?(coder: NSCoder) { fatalError() }

  /// Bij openen: "vaak gebruikt" opnieuw inlezen en vooraan beginnen (zoals iOS).
  func vernieuw() {
    groepen[0] = Self.recent
    raster.reloadData()
    raster.setContentOffset(.zero, animated: false)
    huidig = -1; zetGroep(0)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let w = bounds.width, balk: CGFloat = 40, onder: CGFloat = strook > 45 ? 16 : 4
    // "Zoek emoji" in de strook boven de toetsen, net zo breed als de toetsen.
    zoekVeld.frame = CGRect(x: ToetsenVlak.rand + 4, y: (strook - 38) / 2, width: w - 2 * (ToetsenVlak.rand + 4), height: 38)
    let y0 = strook + 2, yBalk = bounds.height - onder - balk
    let cel = floor((yBalk - y0) / CGFloat(rijen))
    if opmaak.itemSize.height != cel {
      opmaak.itemSize = CGSize(width: cel + 6, height: cel)
      opmaak.sectionInset = UIEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
      opmaak.invalidateLayout()
      raster.reloadData()
    }
    raster.frame = CGRect(x: 0, y: y0, width: w, height: cel * CGFloat(rijen))
    abc.frame = CGRect(x: 6, y: yBalk, width: 50, height: balk)
    wis.frame = CGRect(x: w - 52, y: yBalk, width: 48, height: balk)
    let ruimte = (w - 116) / CGFloat(knoppen.count)
    for (i, b) in knoppen.enumerated() { b.frame = CGRect(x: 58 + CGFloat(i) * ruimte, y: yBalk, width: ruimte, height: balk) }
    plaatsKeuze()
  }

  private func plaatsKeuze() {
    guard huidig >= 0, huidig < knoppen.count else { keuze.isHidden = true; return }
    let k = knoppen[huidig].frame, d = min(k.height - 6, 32)
    keuze.frame = CGRect(x: k.midX - d / 2, y: k.midY - d / 2, width: d, height: d)
    keuze.layer.cornerRadius = d / 2
    keuze.isHidden = false
  }

  // MARK: raster

  func numberOfSections(in collectionView: UICollectionView) -> Int { groepen.count }
  func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { groepen[section].count }
  func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
    let c = collectionView.dequeueReusableCell(withReuseIdentifier: "e", for: indexPath) as! Cel
    c.zet(groepen[indexPath.section][indexPath.item], grootte: opmaak.itemSize.height)
    return c
  }

  func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
    collectionView.deselectItem(at: indexPath, animated: false)
    let e = groepen[indexPath.section][indexPath.item]
    UIDevice.current.playInputClick()
    m.emoji(e)
    Self.gebruikt(e)
  }

  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    // De groep waar je nu bent: die van de eerste emoji links in beeld.
    let x = scrollView.contentOffset.x + 20
    if let p = raster.indexPathForItem(at: CGPoint(x: x, y: opmaak.itemSize.height / 2)) ?? raster.indexPathsForVisibleItems.min() {
      zetGroep(p.section)
    }
  }

  private func zetGroep(_ g: Int) {
    guard g != huidig, g < knoppen.count else { return }
    huidig = g
    UIView.animate(withDuration: 0.15) { self.plaatsKeuze() }
  }

  // MARK: knoppen

  @objc private func klik() { UIDevice.current.playInputClick() }
  @objc private func naarLetters() { m.emojiOpen = false }
  @objc private func zoek() { UIDevice.current.playInputClick(); m.emojiZoek = "" }

  @objc private func naarGroep(_ b: UIButton) {
    UIDevice.current.playInputClick()
    guard b.tag < groepen.count, !groepen[b.tag].isEmpty else { return }
    raster.scrollToItem(at: IndexPath(item: 0, section: b.tag), at: .left, animated: false)
    zetGroep(b.tag)
  }

  @objc private func wisNeer() {
    UIDevice.current.playInputClick()
    m.terug()
    herhaal?.invalidate()
    herhaal = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated {
        self?.herhaal = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
          MainActor.assumeIsolated { self?.m.terug() }
        }
      }
    }
  }
  @objc private func wisOp() { herhaal?.invalidate() }

  final class Cel: UICollectionViewCell {
    private let l = UILabel()
    override init(frame: CGRect) {
      super.init(frame: frame)
      l.textAlignment = .center
      contentView.addSubview(l)
    }
    required init?(coder: NSCoder) { fatalError() }
    func zet(_ e: String, grootte: CGFloat) {
      l.text = e
      l.font = .systemFont(ofSize: floor(grootte * 0.7))
      l.accessibilityLabel = e
    }
    override func layoutSubviews() { super.layoutSubviews(); l.frame = contentView.bounds }
    override var isHighlighted: Bool {
      didSet { contentView.backgroundColor = isHighlighted ? UIColor.label.withAlphaComponent(0.1) : .clear; contentView.layer.cornerRadius = 10 }
    }
  }
}

/// Het zoekveld zoals bij Apple: een grijze, ronde balk met een vergrootglas en "Zoek emoji" (of wat je zoekt, met een
/// knipperende cursor, en een ✕ om te stoppen).
final class ZoekVeld: UIControl {
  private let glas = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)))
  private let tekst = UILabel()
  private let cursor = UIView()
  let sluit = UIButton(type: .custom)
  /// nil = nog niet aan het zoeken ("Zoek emoji" in grijs).
  var vraag: String? { didSet { zetTekst() } }

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.12) : UIColor(white: 0, alpha: 0.07) }
    layer.cornerCurve = .continuous
    glas.tintColor = .secondaryLabel; glas.contentMode = .center
    tekst.font = .systemFont(ofSize: 17)
    cursor.backgroundColor = UIColor(MeloGezicht.blauw); cursor.isHidden = true; cursor.layer.cornerRadius = 1
    sluit.setImage(UIImage(systemName: "xmark.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17)), for: .normal)
    sluit.tintColor = .tertiaryLabel; sluit.isHidden = true
    sluit.accessibilityLabel = L("Stop met zoeken", "Stop searching", "Suche beenden")
    [glas, tekst, cursor, sluit].forEach { $0.isUserInteractionEnabled = $0 === sluit; addSubview($0) }
    accessibilityTraits = .searchField
    zetTekst()
  }
  required init?(coder: NSCoder) { fatalError() }

  private func zetTekst() {
    if let v = vraag, !v.isEmpty { tekst.text = v; tekst.textColor = .label } else { tekst.text = L("Zoek emoji", "Search emoji", "Emoji suchen"); tekst.textColor = .secondaryLabel }
    let zoekt = vraag != nil
    cursor.isHidden = !zoekt; sluit.isHidden = !zoekt
    cursor.layer.removeAllAnimations()
    if zoekt {
      let a = CABasicAnimation(keyPath: "opacity"); a.fromValue = 1; a.toValue = 0; a.duration = 0.5; a.autoreverses = true; a.repeatCount = .infinity
      cursor.layer.add(a, forKey: "knipper")
    }
    accessibilityLabel = tekst.text
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    layer.cornerRadius = bounds.height / 2
    glas.frame = CGRect(x: 10, y: 0, width: 24, height: bounds.height)
    let maxB = bounds.width - 44 - 36
    let b = min(tekst.sizeThatFits(CGSize(width: maxB, height: bounds.height)).width, maxB)
    let leeg = vraag?.isEmpty ?? true
    tekst.frame = CGRect(x: 40, y: 0, width: b, height: bounds.height)
    cursor.frame = CGRect(x: leeg && vraag != nil ? 40 : tekst.frame.maxX + 1, y: bounds.height / 2 - 11, width: 2, height: 22)
    if leeg && vraag != nil { tekst.frame.origin.x = 44 }
    sluit.frame = CGRect(x: bounds.width - 40, y: 0, width: 36, height: bounds.height)
  }
}

/// Zoeken in emoji: de emoji die passen op een rij, en daaronder het zoekveld; de toetsen eronder typen in het zoekveld
/// (Toetsenbord.emojiZoek). Tik op een emoji en hij staat in je tekst, zoals bij Apple.
final class EmojiZoekBalk: UIView {
  private let m: Toetsenbord
  let veld = ZoekVeld()
  private let rij = UIScrollView()
  private var knoppen: [UIButton] = []
  private let niets = UILabel()
  static let rijHoogte: CGFloat = 50

  init(m: Toetsenbord) {
    self.m = m
    super.init(frame: .zero)
    rij.showsHorizontalScrollIndicator = false
    rij.delaysContentTouches = false
    addSubview(rij)
    niets.font = .systemFont(ofSize: 15); niets.textColor = .secondaryLabel; niets.textAlignment = .center
    addSubview(niets)
    veld.vraag = ""
    veld.sluit.addTarget(self, action: #selector(stop), for: .touchUpInside)
    addSubview(veld)
  }
  required init?(coder: NSCoder) { fatalError() }

  func toon(_ vraag: String) {
    veld.vraag = vraag
    let lijst = vraag.trimmingCharacters(in: .whitespaces).isEmpty ? EmojiVlak.recent : EmojiZoek.zoek(vraag)
    knoppen.forEach { $0.removeFromSuperview() }
    knoppen = lijst.prefix(40).map { e in
      let b = UIButton(type: .custom)
      b.setTitle(e, for: .normal); b.titleLabel?.font = .systemFont(ofSize: 32)
      b.addAction(UIAction { [weak self] _ in
        UIDevice.current.playInputClick()
        self?.m.emojiUitZoeken(e)
        EmojiVlak.gebruikt(e)
      }, for: .touchUpInside)
      rij.addSubview(b)
      return b
    }
    niets.text = lijst.isEmpty ? L("Geen emoji gevonden", "No emoji found", "Keine Emoji gefunden") : nil
    rij.setContentOffset(.zero, animated: false)
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let h = Self.rijHoogte
    rij.frame = CGRect(x: 0, y: 0, width: bounds.width, height: h)
    niets.frame = rij.frame
    for (i, b) in knoppen.enumerated() { b.frame = CGRect(x: 6 + CGFloat(i) * 50, y: 0, width: 50, height: h) }
    rij.contentSize = CGSize(width: 12 + CGFloat(knoppen.count) * 50, height: h)
    let rest = bounds.height - h
    veld.frame = CGRect(x: ToetsenVlak.rand + 4, y: h + (rest - 38) / 2, width: bounds.width - 2 * (ToetsenVlak.rand + 4), height: 38)
  }

  @objc private func stop() { UIDevice.current.playInputClick(); m.emojiZoek = nil }
}

/// De zoekwoorden per emoji (naam en trefwoorden, uit emojibase), in de taal van Melo; pas ingelezen bij de eerste zoekvraag.
enum EmojiZoek {
  private static let lijst: [(emoji: String, naam: String, woorden: String)] = {
    guard let u = Bundle.main.url(forResource: "emoji-zoek-" + MeloTaal.nu.rawValue, withExtension: "txt"),
          let t = try? String(contentsOf: u, encoding: .utf8) else { return [] }
    return t.split(separator: "\n").compactMap { r -> (emoji: String, naam: String, woorden: String)? in
      guard !r.hasPrefix("#") else { return nil }
      let d = r.split(separator: "\t", omittingEmptySubsequences: false)
      guard d.count >= 3 else { return nil }
      return (emoji: String(d[0]), naam: String(d[1]), woorden: String(d[2]))
    }
  }()

  /// Elk woord van de vraag moet het begin zijn van een woord in de naam of de trefwoorden. Volgorde zoals bij Apple: eerst
  /// emoji met het woord zelf in de naam ("hart" → ❤️), kortste naam eerst; dan namen die zo beginnen; dan de trefwoorden.
  static func zoek(_ vraag: String) -> [String] {
    let delen = vraag.lowercased().split(separator: " ").map(String.init)
    guard let eerste = delen.first else { return [] }
    func past(_ tekst: String) -> Bool {
      let woorden = tekst.split(separator: " ")
      return delen.allSatisfy { d in woorden.contains { $0.hasPrefix(d) } }
    }
    var gevonden: [(emoji: String, rang: Int, lengte: Int, plek: Int)] = []
    for (i, e) in lijst.enumerated() {
      let naamWoorden = e.naam.split(separator: " ").map(String.init)
      let rang: Int
      if past(e.naam) { rang = naamWoorden.contains(eerste) ? 0 : 1 } else if past(e.naam + " " + e.woorden) { rang = 2 } else { continue }
      gevonden.append((e.emoji, rang, e.naam.count, i))
    }
    return gevonden.sorted { ($0.rang, $0.rang < 2 ? $0.lengte : 0, $0.plek) < ($1.rang, $1.rang < 2 ? $1.lengte : 0, $1.plek) }.map(\.emoji)
  }
}

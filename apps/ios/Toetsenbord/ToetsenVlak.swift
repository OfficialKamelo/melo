// De toetsen zelf, in UIKit (17 okt 2026). Eerst waren het SwiftUI-knoppen met elk een eigen gebaar; bij snel typen zet je de
// volgende vinger al neer voor je de vorige loslaat, en dan brak SwiftUI de eerste aanraking af: die letter viel weg (
// "nogsteeds mist ie dingen"). Nu volgt één vlak alle vingers, zoals het toetsenbord van iOS: een toets typt bij loslaten,
// en zodra er een nieuwe vinger neerkomt typt de toets onder de vorige vinger meteen. Zo gaat er geen aanslag verloren.
//
// 21 okt ("niks verschilt met het normale Apple-toetsenbord"): alles wat het toetsenbord van iOS onder je vingers doet.
// - shift: tik = één hoofdletter, twee keer snel = caps lock, vasthouden en met een andere vinger typen = hoofdletters zolang
//   je vasthoudt, shift indrukken en naar een letter schuiven = die letter als hoofdletter;
// - letter vasthouden: de letters met accent erboven (é, ë, ü, ß, …), schuiven en loslaten kiest;
// - spatiebalk vasthouden: de toetsen worden leeg en je schuift de cursor door de tekst;
// - wissen vasthouden: eerst per teken, daarna per woord;
// - 123 indrukken en naar een teken schuiven: dat teken, en terug naar de letters;
// - de onderste rij en de returntoets volgen het veld (e-mail: @ en punt, webadres: / en .com, "zoek" in blauw, cijferblok
//   bij een pincode), met de emojitoets naast 123;
// - de letterballon heeft de vorm van iOS (breder dan de toets, met een hals), en past nu ook boven de bovenste rij omdat de
//   suggestiebalk erboven zit.
import UIKit
import Combine

final class ToetsenVlak: UIView {
  enum Soort: Equatable { case letter(String), shift, wissel(Toetsenbord.Laag), wis, spatie, enter, wereldbol, emoji, leeg }
  /// breed in lettertoetsen (0 = rest van de rij); onder = kleine letters onder een cijfer (cijferblok); plek = waar de
  /// toets staat in een rij die op het raster ligt (zie Plek).
  private struct Toets { let soort: Soort; let breed: CGFloat; let klein: Bool; var onder: String? = nil; var plek: Plek? = nil }
  /// Hoe een rij staat: in het midden, of op het raster van de letters (rij 3 en de onderste rij).
  private enum Uitlijning { case midden, raster }
  /// Het raster (21 okt: "het toetsenbord moet mooi zijn opgelijnd"): elke rand van een toets in de onderste twee
  /// rijen valt op een rand van een letter erboven. Shift en 123 eindigen waar de a eindigt, wis en de returntoets
  /// beginnen boven/onder de l en de m, de emojitoets staat precies onder de z, de spatiebalk loopt van x tot en met n.
  /// Tellen gaat in letters van rij 3 (z = 0, x = 1, …).
  private enum Plek { case links, rechts, onder(Int, Int), vanaf(Int), deel(Int, Int) }

  /// Maten staand en liggend (iPhone gedraaid: lagere toetsen, zoals iOS).
  struct Maat: Equatable {
    let rijHoogte: CGFloat, rijGat: CGFloat, boven: CGFloat, onder: CGFloat
    /// onder: tot de onderrand van het toetsenbord. Ook daar raak je nog de onderste rij, zoals op iOS.
    static let staand = Maat(rijHoogte: 44, rijGat: 11, boven: 2, onder: 21)
    static let liggend = Maat(rijHoogte: 32, rijGat: 6, boven: 3, onder: 7)
    var hoogte: CGFloat { rijHoogte * 4 + rijGat * 3 + boven + onder }
  }
  static let gat: CGFloat = 6, rand: CGFloat = 3   // rand: ook Melo's balk (Toetsen.swift) houdt die aan
  var maat = Maat.staand { didSet { if maat != oldValue { setNeedsLayout() } } }
  /// Hoeveel ruimte er boven de toetsen nog bij het toetsenbord hoort (de suggestiebalk): hoger dan dat kan iOS niets tekenen,
  /// dus de ballon en de accenten blijven daarbinnen (KeyboardViewController zet dit).
  var ruimteBoven: CGFloat = 46
  /// De wereldbol in de onderste rij: alleen als iOS hem niet zelf onder het toetsenbord zet (iPhone met thuisknop).
  var wereldbol: Bool { didSet { if wereldbol != oldValue { bouw() } } }

  private let m: Toetsenbord
  /// Wereldbol: iOS regelt zelf tikken (volgende toetsenbord) en vasthouden (lijst van toetsenborden).
  private let wereldbolGebaar: (UIView, UIEvent) -> Void
  private var rijen: [[Toets]] = []
  private var uitlijning: [Uitlijning] = []
  private var vakken: [UIView] = []       // één per toets, in leesvolgorde
  private var labels: [UILabel?] = []
  private var tekens: [UIImageView?] = []
  private var soorten: [Soort] = []
  private var raak: [CGRect] = []         // waar een vinger de toets raakt: het vak plus de helft van de gaten eromheen
  private var gebouwd = ""                // welke indeling nu staat; bouw() doet niets als dat al zo is
  /// Lagen die al eens gebouwd zijn (letters, 123, #+=, per veld): terugwisselen zet ze alleen weer zichtbaar. Opnieuw
  /// opbouwen kostte tot 20 ms, één gemist beeldje midden in het typen (meting 21 okt: "langste 20.6 ms").
  private struct Laagset { var vakken: [UIView], labels: [UILabel?], tekens: [UIImageView?], soorten: [Soort], rijen: [[Toets]], uitlijning: [Uitlijning] }
  private var lagen: [String: Laagset] = [:]

  private enum Modus { case gewoon, accent, cursor }
  private struct Vinger {
    let aanraking: UITouch
    var toets: Int
    /// De toets waar de vinger echt op viel (zonder de keuze naar de waarschijnlijke letter): pas als de vinger naar een
    /// andere toets schuift telt de beweging, niet als hij een paar punten trilt.
    var geraakt = -1
    /// De toets deed zijn werk al bij het neerzetten (shift, wis, 123, wereldbol): loslaten typt niets.
    var gedaan = false
    var modus = Modus.gewoon
    /// Begonnen op 123/ABC: typ je na het schuiven een teken, dan terug naar deze laag.
    var vanLaag: Toetsenbord.Laag? = nil
    var x: CGFloat = 0
  }
  private var actief: [Vinger] = []
  private var getekend: Set<Int> = []      // de toetsen die nu ingedrukt getekend staan; alleen wat verandert wordt opnieuw geverfd
  /// De letterballon boven je vinger, zoals op iOS: je ziet welke letter je raakt terwijl je vinger hem bedekt.
  private let ballon = UIView(), ballonVorm = CAShapeLayer(), ballonLetter = UILabel()
  /// De letters met accent als je een toets vasthoudt.
  private let accentVak = UIView(), accentVorm = CAShapeLayer()
  private var accentLabels: [UILabel] = [], accentOpties: [String] = [], accentKeus = 0, accentNaarLinks = false, accentCel: CGFloat = 0
  private var vasthoud: Timer?
  private var herhaal: Timer?, herhaalTel = 0
  private var laatsteShift: CFTimeInterval = 0
  private var luister: Set<AnyCancellable> = []

  init(m: Toetsenbord, wereldbol: Bool, wereldbolGebaar: @escaping (UIView, UIEvent) -> Void) {
    self.m = m; self.wereldbol = wereldbol; self.wereldbolGebaar = wereldbolGebaar
    super.init(frame: .zero)
    isMultipleTouchEnabled = true
    backgroundColor = .clear
    ballon.isUserInteractionEnabled = false; ballon.isHidden = true
    ballonVorm.shadowOffset = CGSize(width: 0, height: 1); ballonVorm.shadowRadius = 2; ballonVorm.shadowOpacity = 1
    ballon.layer.addSublayer(ballonVorm)
    ballonLetter.textAlignment = .center; ballonLetter.textColor = .label; ballonLetter.font = .systemFont(ofSize: 34)
    ballon.addSubview(ballonLetter)
    accentVak.isUserInteractionEnabled = false; accentVak.isHidden = true
    accentVorm.shadowOffset = CGSize(width: 0, height: 2); accentVorm.shadowRadius = 4; accentVorm.shadowOpacity = 1
    accentVak.layer.addSublayer(accentVorm)
    addSubview(ballon); addSubview(accentVak)
    bouw()
    m.$laag.dropFirst().removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.bouw() } }.store(in: &luister)
    m.$veld.dropFirst().map(\.indeling).removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.bouw() } }.store(in: &luister)
    m.$hoofdletter.dropFirst().removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.zetTeksten() } }.store(in: &luister)
    m.$capsLock.dropFirst().removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.zetTeksten() } }.store(in: &luister)
    m.$terugKnop.dropFirst().removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.zetTeksten(); self?.kleur() } }.store(in: &luister)
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (v: ToetsenVlak, _) in v.kleur() }
  }
  required init?(coder: NSCoder) { fatalError() }

  // MARK: opbouw

  /// De toetsen voor de laag (letters, 123, #+=) en het veld. Doet niets als precies deze indeling er al staat.
  private func sleutel(_ laag: Toetsenbord.Laag) -> String { "\(laag) \(m.veld.indeling) \(wereldbol) \(MeloTaal.nu.rawValue)" }

  func bouw() {
    let k = sleutel(m.laag)
    guard k != gebouwd else { return }
    bewaar()
    actief = []; getekend = []
    herhaal?.invalidate(); vasthoud?.invalidate(); sluitAccent(); ballon.isHidden = true
    if let l = lagen[k] { zetTerug(l) } else { maak(m.laag) }
    gebouwd = k
    bringSubviewToFront(ballon); bringSubviewToFront(accentVak)
    raak = []
    zetTeksten(); kleur(); setNeedsLayout(); layoutIfNeeded()   // meteen: een vinger die nu neerkomt raakt de nieuwe toetsen
  }

  /// De lagen waar je het eerst naartoe wisselt alvast bouwen (onzichtbaar), kort nadat het toetsenbord in beeld is.
  func bouwVooruit() {
    let nu = gebouwd
    guard !nu.isEmpty, !m.veld.indeling.blok, actief.isEmpty else { return }
    for laag in [Toetsenbord.Laag.cijfers, .letters] where sleutel(laag) != nu && lagen[sleutel(laag)] == nil {
      bewaar()
      maak(laag)
      gebouwd = sleutel(laag)
      bewaar()
      if let l = lagen[nu] { zetTerug(l) }
      gebouwd = nu
    }
    bringSubviewToFront(ballon); bringSubviewToFront(accentVak)
  }

  private func bewaar() {
    guard !gebouwd.isEmpty, !vakken.isEmpty else { return }
    lagen[gebouwd] = Laagset(vakken: vakken, labels: labels, tekens: tekens, soorten: soorten, rijen: rijen, uitlijning: uitlijning)
    vakken.forEach { $0.isHidden = true }
    vakken = []; labels = []; tekens = []; soorten = []
  }
  private func zetTerug(_ l: Laagset) {
    vakken = l.vakken; labels = l.labels; tekens = l.tekens; soorten = l.soorten; rijen = l.rijen; uitlijning = l.uitlijning
    vakken.forEach { $0.isHidden = false }
  }

  /// Nieuwe toetsen voor een laag (in vakken, labels, …).
  private func maak(_ laag: Toetsenbord.Laag) {
    let indeling = m.veld.indeling
    let letters = { (rij: [String], breed: CGFloat) in rij.map { Toets(soort: .letter($0), breed: breed, klein: $0.count > 1) } }
    if indeling.blok {
      // Cijferblok (pincode, bedrag, telefoonnummer): 1–9 met de letters eronder, zoals iOS; geen returntoets.
      func c(_ d: String, _ o: String?) -> Toets { Toets(soort: .letter(d), breed: 1, klein: false, onder: o) }
      let links: Toets = switch indeling {
      case .decimaal: c(Locale.current.decimalSeparator ?? ",", nil)
      case .telefoon: c("+", nil)
      default: Toets(soort: .leeg, breed: 1, klein: false)
      }
      rijen = [[c("1", " "), c("2", "ABC"), c("3", "DEF")], [c("4", "GHI"), c("5", "JKL"), c("6", "MNO")],
               [c("7", "PQRS"), c("8", "TUV"), c("9", "WXYZ")], [links, c("0", " "), Toets(soort: .wis, breed: 1, klein: false)]]
      uitlijning = [.midden, .midden, .midden, .midden]
    } else {
      let r = ToetsenbordWeergave.rijen[laag]!
      let links: Soort = switch laag { case .letters: .shift; case .cijfers: .wissel(.tekens); case .tekens: .wissel(.cijfers) }
      // Het raster telt in de letters van rij 3 van de lettertoetsen (ook in 123, zodat de onderste rij niet verspringt).
      let l3 = ToetsenbordWeergave.rijen[.letters]![2].count, laatste = l3 - 1, s = wereldbol ? 1 : 0
      func t(_ soort: Soort, _ plek: Plek, klein: Bool = false) -> Toets { Toets(soort: soort, breed: 0, klein: klein, plek: plek) }
      var onder = [t(.wissel(laag == .letters ? .cijfers : .letters), .links, klein: true)]
      if wereldbol { onder.append(t(.wereldbol, .onder(0, 0))) }
      onder.append(t(.emoji, .onder(s, s)))
      switch (laag, indeling) {
      case (.letters, .email), (.letters, .twitter):
        let paar = indeling == .email ? ["@", "."] : ["@", "#"]
        onder += [t(.spatie, .onder(s + 1, laatste - 3), klein: true), t(.letter(paar[0]), .onder(laatste - 2, laatste - 2)),
                  t(.letter(paar[1]), .onder(laatste - 1, laatste - 1))]
      case (.letters, .url):
        onder += [t(.letter("."), .onder(s + 1, s + 1)), t(.letter("/"), .onder(s + 2, s + 2)),
                  t(.letter(".com"), .onder(s + 3, laatste - 1), klein: true)]
      case (.letters, .zoeken):
        onder += [t(.spatie, .onder(s + 1, laatste - 2), klein: true), t(.letter("."), .onder(laatste - 1, laatste - 1))]
      default:
        onder.append(t(.spatie, .onder(s + 1, laatste - 1), klein: true))
      }
      onder.append(t(.enter, .vanaf(laatste), klein: true))
      // Rij 3: shift (of #+=) links, wis rechts, de letters ertussen op hun plek; in 123 vullen de vijf leestekens de
      // ruimte tussen shift en wis precies.
      let midden: [Toets] = laag == .letters
        ? r[2].enumerated().map { t(.letter($1), .onder($0, $0), klein: $1.count > 1) }
        : r[2].enumerated().map { t(.letter($1), .deel($0, r[2].count)) }
      rijen = [
        letters(r[0], 1), letters(r[1], 1),
        [t(links, .links, klein: laag != .letters)] + midden + [t(.wis, .rechts)],
        onder,
      ]
      uitlijning = [.midden, .midden, .raster, .raster]
    }
    for t in rijen.joined() {
      let vak = UIView()
      vak.layer.cornerRadius = 8.5; vak.layer.cornerCurve = .continuous
      vak.layer.shadowOffset = CGSize(width: 0, height: 1); vak.layer.shadowRadius = 0; vak.layer.shadowOpacity = t.soort == .leeg ? 0 : 1
      vak.isUserInteractionEnabled = false
      var label: UILabel?, teken: UIImageView?
      if let s = Self.symbool(t.soort) {
        let iv = UIImageView(image: UIImage(systemName: s, withConfiguration: Self.symboolMaat))
        iv.contentMode = .center; iv.tintColor = .label; vak.addSubview(iv); teken = iv
      } else if t.soort != .leeg {
        let l = UILabel(); l.textAlignment = .center; l.textColor = .label
        l.font = .systemFont(ofSize: t.klein ? 16 : 23)
        if let o = t.onder, case .letter(let d) = t.soort {
          // Cijfer groot met de letters klein eronder, zoals het cijferblok van iOS.
          l.numberOfLines = 2
          let a = NSMutableAttributedString(string: d, attributes: [.font: UIFont.systemFont(ofSize: 25)])
          a.append(NSAttributedString(string: "\n" + o, attributes: [.font: UIFont.systemFont(ofSize: 10, weight: .semibold), .kern: 2]))
          l.attributedText = a
        }
        vak.addSubview(l); label = l
      }
      addSubview(vak); vakken.append(vak); labels.append(label); tekens.append(teken); soorten.append(t.soort)
    }
  }

  static let spatie = L("spatie", "space", "Leerzeichen")
  private static let symboolMaat = UIImage.SymbolConfiguration(pointSize: 19, weight: .regular)

  private static func symbool(_ s: Soort) -> String? {
    switch s { case .wis: "delete.left"; case .wereldbol: "globe"; case .shift: "shift"; case .emoji: "face.smiling"; default: nil }
  }

  private func zetTeksten() {
    let k = m.terugKnop
    for (i, s) in soorten.enumerated() {
      switch s {
      case .letter(let t):
        if labels[i]?.numberOfLines != 2 { labels[i]?.text = m.hoofdletter && m.laag == .letters ? Toetsenbord.groot(t) : t }
      case .wissel(let naar): labels[i]?.text = naar == .letters ? "ABC" : naar == .cijfers ? "123" : "#+="
      case .spatie: labels[i]?.text = Self.spatie
      case .shift:
        let naam = m.capsLock ? "capslock.fill" : m.hoofdletter ? "shift.fill" : "shift"
        tekens[i]?.image = UIImage(systemName: naam, withConfiguration: Self.symboolMaat)
      case .enter:
        // "zoek", "ga", "verstuur" … als tekst; anders het ⏎-teken. Uit (grijs) als het veld leeg is en dat vraagt.
        if let t = k.label {
          labels[i]?.attributedText = nil; labels[i]?.text = t; labels[i]?.isHidden = false; tekens[i]?.isHidden = true
        } else {
          labels[i]?.text = nil
          if tekens[i] == nil {
            let iv = UIImageView(image: UIImage(systemName: "return.left", withConfiguration: Self.symboolMaat))
            iv.contentMode = .center; vakken[i].addSubview(iv); tekens[i] = iv; iv.frame = vakken[i].bounds
          }
          tekens[i]?.isHidden = false
        }
        let kleur: UIColor = k.blauw ? .white : .label
        labels[i]?.textColor = k.aan ? kleur : kleur.withAlphaComponent(0.35)
        tekens[i]?.tintColor = k.aan ? kleur : kleur.withAlphaComponent(0.35)
      default: break
      }
      vakken[i].isAccessibilityElement = s != .leeg
      vakken[i].accessibilityTraits = .keyboardKey
      vakken[i].accessibilityLabel = Self.voorlees(s, labels[i]?.text)
    }
  }

  private static func voorlees(_ s: Soort, _ tekst: String?) -> String? {
    switch s {
    case .wis: return L("wis", "delete", "löschen")
    case .shift: return "shift"
    case .wereldbol: return L("volgend toetsenbord", "next keyboard", "nächste Tastatur")
    case .emoji: return "emoji"
    case .enter: return tekst ?? L("return", "return", "Zeilenschaltung")
    default: return tekst
    }
  }

  /// Alles opnieuw verven (na het opbouwen of bij licht/donker).
  private func kleur() {
    let donker = traitCollection.userInterfaceStyle == .dark
    let schaduw = UIColor.black.withAlphaComponent(donker ? 0.5 : 0.28).cgColor
    for (i, v) in vakken.enumerated() { v.backgroundColor = vul(i, getekend.contains(i)); v.layer.shadowColor = schaduw }
    ballonVorm.fillColor = Self.vul(donker, false).cgColor; ballonVorm.shadowColor = schaduw
    accentVorm.fillColor = Self.vul(donker, false).cgColor; accentVorm.shadowColor = UIColor.black.withAlphaComponent(donker ? 0.5 : 0.22).cgColor
  }
  private func vul(_ i: Int, _ ingedrukt: Bool) -> UIColor {
    switch soorten[i] {
    case .leeg: return .clear
    case .enter where m.terugKnop.blauw: return ingedrukt ? UIColor.systemBlue.withAlphaComponent(0.7) : .systemBlue
    default: return Self.vul(traitCollection.userInterfaceStyle == .dark, ingedrukt)
    }
  }
  private static func vul(_ donker: Bool, _ ingedrukt: Bool) -> UIColor {
    donker ? UIColor(white: ingedrukt ? 0.30 : 0.42, alpha: 1) : UIColor(white: ingedrukt ? 0.80 : 1, alpha: 1)
  }

  /// Na elke aanraking: alleen de toetsen die anders worden opnieuw verven. Eerst ging dat bij elke beweging van je vinger
  /// over alle 33 toetsen, tientallen keren per seconde. Een letter onder de ballon en de spatiebalk als cursorvlak tellen niet.
  private func toonIngedrukt() {
    let nu = Set(actief.filter { $0.modus == .gewoon }.map(\.toets).filter { $0 < soorten.count })
    for i in getekend.symmetricDifference(nu) where i < vakken.count {
      vakken[i].backgroundColor = vul(i, nu.contains(i))
      if soorten[i] == .wis { tekens[i]?.image = UIImage(systemName: nu.contains(i) ? "delete.left.fill" : "delete.left", withConfiguration: Self.symboolMaat) }
    }
    getekend = nu
    toonBallon()
  }

  /// De ballon over de laatst geraakte letter, in de vorm van iOS: een breed kopje met de letter groot, en een hals naar de
  /// toets. Niet bij het cijferblok en niet terwijl de accenten openstaan.
  private func toonBallon() {
    guard let v = actief.last, v.modus == .gewoon, v.toets < soorten.count, case .letter = soorten[v.toets], !m.veld.indeling.blok,
          let tekst = labels[v.toets]?.text else { ballon.isHidden = true; return }
    let k = vakken[v.toets].frame
    // Boven de bovenste rij is maar zo veel ruimte als de suggestiebalk hoog is: dan een iets lager kopje.
    let top = max(k.minY - 56, -ruimteBoven)
    let kop = CGRect(x: min(max(k.midX - (k.width + 24) / 2, 0), bounds.width - k.width - 24), y: top, width: k.width + 24,
                     height: max(min(52, k.minY - 4 - top), 30))
    ballon.frame = bounds
    let pad = Self.ballonPad(toets: k, kop: kop)
    // Zonder animatie: een losse laag animeert elke verandering standaard 0,25 s, en dan gleed de ballon van de vorige
    // letter naar de nieuwe in plaats van er meteen te staan (typen voelde daardoor traag en niet strak).
    CATransaction.begin(); CATransaction.setDisableActions(true)
    ballonVorm.path = pad.cgPath; ballonVorm.shadowPath = pad.cgPath
    CATransaction.commit()
    ballonLetter.frame = kop
    ballonLetter.font = .systemFont(ofSize: tekst.count > 1 ? 22 : 34)
    ballonLetter.text = tekst
    ballon.isHidden = false
  }

  /// Kopje boven, hals, en de toets zelf: één vorm, zoals de ballon van iOS.
  private static func ballonPad(toets k: CGRect, kop: CGRect) -> UIBezierPath {
    let r: CGFloat = 10, kr: CGFloat = 8.5, hals = kop.maxY
    let p = UIBezierPath()
    p.move(to: CGPoint(x: kop.minX + r, y: kop.minY))
    p.addLine(to: CGPoint(x: kop.maxX - r, y: kop.minY))
    p.addArc(withCenter: CGPoint(x: kop.maxX - r, y: kop.minY + r), radius: r, startAngle: -.pi / 2, endAngle: 0, clockwise: true)
    p.addLine(to: CGPoint(x: kop.maxX, y: hals - 6))
    p.addCurve(to: CGPoint(x: k.maxX, y: k.minY + 10), controlPoint1: CGPoint(x: kop.maxX, y: hals + 4), controlPoint2: CGPoint(x: k.maxX, y: k.minY))
    p.addLine(to: CGPoint(x: k.maxX, y: k.maxY - kr))
    p.addArc(withCenter: CGPoint(x: k.maxX - kr, y: k.maxY - kr), radius: kr, startAngle: 0, endAngle: .pi / 2, clockwise: true)
    p.addLine(to: CGPoint(x: k.minX + kr, y: k.maxY))
    p.addArc(withCenter: CGPoint(x: k.minX + kr, y: k.maxY - kr), radius: kr, startAngle: .pi / 2, endAngle: .pi, clockwise: true)
    p.addLine(to: CGPoint(x: k.minX, y: k.minY + 10))
    p.addCurve(to: CGPoint(x: kop.minX, y: hals - 6), controlPoint1: CGPoint(x: k.minX, y: k.minY), controlPoint2: CGPoint(x: kop.minX, y: hals + 4))
    p.addLine(to: CGPoint(x: kop.minX, y: kop.minY + r))
    p.addArc(withCenter: CGPoint(x: kop.minX + r, y: kop.minY + r), radius: r, startAngle: .pi, endAngle: 1.5 * .pi, clockwise: true)
    p.close()
    return p
  }

  private var getekendGemeten = false
  override func layoutSubviews() {
    super.layoutSubviews()
    if !getekendGemeten, bounds.width > 0 { getekendGemeten = true; meet("toetsen op hun plek") }
    let breedte = bounds.width
    // Breedte van één lettertoets: de langste rij past precies (10 toetsen; Duits 11, met ü, ö en ä; cijferblok 3).
    let n = m.veld.indeling.blok ? 3 : CGFloat(max(10, rijen.prefix(2).map(\.count).max() ?? 10))
    let u = (breedte - Self.rand * 2 - Self.gat * (n - 1)) / n
    var i = 0, y = maat.boven
    raak = []
    for (r, rij) in rijen.enumerated() {
      let breed = rij.map { $0.breed * u }
      let gaten = Self.gat * CGFloat(rij.count - 1)
      let vast = breed.reduce(0, +)
      var vlakken: [CGRect] = []
      func vak(_ x: CGFloat, _ w: CGFloat) -> CGRect { CGRect(x: x, y: y, width: w, height: maat.rijHoogte) }
      switch uitlijning[r] {
      case .midden:
        var x = (breedte - vast - gaten) / 2
        for w in breed { vlakken.append(vak(x, w)); x += w + Self.gat }
      case .raster:
        for t in rij { let (x, w) = plek(t.plek ?? .links, u: u, kolommen: n); vlakken.append(vak(x, w)) }
      }
      for v in vlakken where i < vakken.count {
        vakken[i].frame = v
        labels[i]?.frame = vakken[i].bounds; tekens[i]?.frame = vakken[i].bounds
        vakken[i].layer.shadowPath = UIBezierPath(roundedRect: vakken[i].bounds, cornerRadius: 8.5).cgPath
        var r = v.insetBy(dx: -Self.gat / 2 - 0.5, dy: -maat.rijGat / 2 - 0.5)
        // De onderste rij loopt door tot de onderrand, de bovenste tot de bovenrand (zoals iOS).
        if r.minY < 0 || y == maat.boven { r = CGRect(x: r.minX, y: 0, width: r.width, height: r.maxY) }
        if y + maat.rijHoogte + maat.rijGat > bounds.height - maat.onder { r.size.height = bounds.height - r.minY }
        raak.append(soorten[i] == .leeg ? .null : r)
        i += 1
      }
      y += maat.rijHoogte + maat.rijGat
    }
  }

  /// Waar een toets op het raster staat (x en breedte). De letters van rij 3 staan in het midden van `kolommen` kolommen,
  /// net als rij 1 en 2, dus alles valt op dezelfde lijnen.
  private func plek(_ p: Plek, u: CGFloat, kolommen n: CGFloat) -> (CGFloat, CGFloat) {
    let l3 = CGFloat(ToetsenbordWeergave.rijen[.letters]![2].count), stap = u + Self.gat
    let begin = Self.rand + (n - l3) / 2 * stap
    func x(_ k: Int) -> CGFloat { begin + CGFloat(k) * stap }
    switch p {
    case .links: return (Self.rand, begin - Self.gat - Self.rand)
    case .rechts: let a = x(Int(l3) - 1) + u + Self.gat; return (a, bounds.width - Self.rand - a)
    case .onder(let a, let b): return (x(a), x(b) + u - x(a))
    case .vanaf(let a): return (x(a), bounds.width - Self.rand - x(a))
    case .deel(let i, let tal):
      let van = x(0), tot = x(Int(l3) - 1) + u, w = (tot - van - Self.gat * CGFloat(tal - 1)) / CGFloat(tal)
      return (van + CGFloat(i) * (w + Self.gat), w)
    }
  }

  // MARK: aanraken

  /// De toets onder een punt; in een gat de dichtstbijzijnde, zoals op iOS. Een leeg vak telt nooit.
  private func toets(bij p: CGPoint) -> Int? {
    if let i = raak.firstIndex(where: { $0.contains(p) }), i < soorten.count { return i }
    return vakken.indices.filter { $0 < soorten.count && soorten[$0] != .leeg }.min { afstand(p, vakken[$0].frame) < afstand(p, vakken[$1].frame) }
  }
  /// Op de rand tussen twee letters: de letter die je woord waarschijnlijk maakt (zoals iOS; TypRegels.bedoeldeToets).
  /// Midden op een toets telt altijd die toets.
  private func bedoeld(_ p: CGPoint, _ geraakt: Int) -> Int {
    guard geraakt < soorten.count, case .letter = soorten[geraakt], m.laag == .letters, !m.veld.indeling.blok else { return geraakt }
    let kans = m.volgendeKans()
    guard !kans.isEmpty else { return geraakt }
    let vakjes = vakken.indices.map { i -> TypRegels.Vak in
      let f = vakken[i].frame
      var l: Character?
      if case .letter(let s) = soorten[i], s.count == 1 { l = Character(s.lowercased()) }
      return TypRegels.Vak(x: Double(f.minX), y: Double(f.minY), b: Double(f.width), h: Double(f.height), letter: l)
    }
    return TypRegels.bedoeldeToets(x: Double(p.x), y: Double(p.y), vakken: vakjes, geraakt: geraakt, kans: kans)
  }

  private func afstand(_ p: CGPoint, _ r: CGRect) -> CGFloat { hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY)) }

  private var eersteGemeten = false
  /// Hoe laat aanrakingen binnenkomen (van de vinger op het glas tot deze code), per 40 aanslagen in de meting.
  private var laat: [Double] = []
  /// Hoe lang de hoofdthread per aanslag bezig is met de toets zelf (typen, hoofdletter, balk), langste per 40.
  private var bezig: [Double] = []
  /// Gemiste beeldjes tijdens het typen (alleen in een meetbuild): het scherm wachtte langer dan anderhalf beeld op ons.
  private var gemist = 0, laatsteBeeld: CFTimeInterval = 0, laatsteAanraking: CFTimeInterval = 0
  private var beeldKlok: CADisplayLink?
  private func kijkBeelden() {
    #if DEBUG || MEET
    laatsteAanraking = CACurrentMediaTime()
    guard beeldKlok == nil else { return }
    let k = CADisplayLink(target: BeeldDoel(self), selector: #selector(BeeldDoel.tik(_:)))
    k.add(to: .main, forMode: .common)
    beeldKlok = k; laatsteBeeld = 0
    #endif
  }
  fileprivate func beeld(_ k: CADisplayLink) {
    let verwacht = max(k.targetTimestamp - k.timestamp, 1.0 / 120)
    if laatsteBeeld > 0 {
      let d = k.timestamp - laatsteBeeld
      if d > verwacht * 1.5 { gemist += max(Int((d / verwacht).rounded()) - 1, 1) }
    }
    laatsteBeeld = k.timestamp
    // Een seconde na de laatste aanraking stoppen: niet de hele tijd meekijken.
    if CACurrentMediaTime() - laatsteAanraking > 1 { k.invalidate(); beeldKlok = nil; laatsteBeeld = 0 }
  }
  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    if !eersteGemeten { meet("eerste aanraking") }
    let nu = CACurrentMediaTime()
    for t in touches { laat.append((nu - t.timestamp) * 1000) }
    kijkBeelden()
    if laat.count >= 40 {
      meet(String(format: "aanraking: gemiddeld %.0f ms, langzaamste %.0f ms te laat; een toets verwerken: gemiddeld %.1f ms, langste %.1f ms; gemiste beeldjes: %ld",
                  laat.reduce(0, +) / Double(laat.count), laat.max() ?? 0, bezig.reduce(0, +) / Double(max(bezig.count, 1)), bezig.max() ?? 0, gemist))
      laat = []; bezig = []; gemist = 0
    }
    defer {
      let ms = (CACurrentMediaTime() - nu) * 1000
      bezig.append(ms)
      if ms > 8 { meet(String(format: "trage aanslag: %.1f ms (nu %@, Melo %@)", ms, "\(m.laag)", "\(m.toestand)")) }
    }
    // De spatiebalk is een cursorvlak: andere vingers doen dan niets (zoals op iOS).
    if actief.contains(where: { $0.modus == .cursor }) { return }
    // Twee vingers in hetzelfde moment: in de volgorde waarin ze neerkwamen.
    for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
      // Nieuwe vinger: wat de vorige vingers indrukten, typt nu meteen (anders raakt de volgorde zoek of valt iets weg).
      // Shift, wis en 123 deden hun werk al bij het neerzetten en blijven vastgehouden. Eerst alles opschrijven: een toets
      // kan de laag wisselen, en dan kloppen de nummers van de rest niet meer.
      if actief.contains(where: { $0.modus == .accent }) { kiesAccent() }
      let teTypen = actief.filter { !$0.gedaan && $0.modus == .gewoon && $0.toets < soorten.count }.map { (soorten[$0.toets], $0.vanLaag) }
      actief.removeAll { !$0.gedaan || $0.modus != .gewoon }
      for (soort, laag) in teTypen { druk(soort, vanLaag: laag) }
      vasthoud?.invalidate()
      guard let geraakt = toets(bij: t.location(in: self)) else { continue }
      let i = bedoeld(t.location(in: self), geraakt)
      UIDevice.current.playInputClick()   // tik bij het neerzetten, zoals iOS (alleen als Toetsenbordklikken aan staat)
      if !eersteGemeten { meet("eerste tikgeluid") }
      var v = Vinger(aanraking: t, toets: i)
      v.geraakt = geraakt
      switch soorten[i] {
      case .wis:
        v.gedaan = true; m.terug(); startHerhaal()
      case .shift:
        v.gedaan = true; shiftNeer()
      case .wissel(let naar):
        // 123 werkt bij het neerzetten: zo kun je doorschuiven naar een teken en loslaten (dan terug naar de letters).
        v.gedaan = true; v.vanLaag = m.laag
        m.shiftVast = false
        m.laag = naar
        if naar == .letters { m.veranderd() }
        bouw()   // nieuwe toetsen: de vingers van daarvoor tellen niet meer
        guard let nieuw = toets(bij: t.location(in: self)) else { continue }
        v.toets = nieuw; v.geraakt = nieuw
      case .wereldbol:
        v.gedaan = true; if let event { wereldbolGebaar(self, event) }
      default: break
      }
      actief.append(v)
      startVasthoud(v)
    }
    toonIngedrukt()
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
    var verschoven = false
    for t in touches {
      guard let k = actief.firstIndex(where: { $0.aanraking === t }) else { continue }
      let p = t.location(in: self)
      switch actief[k].modus {
      case .accent: kiesAccent(bij: p.x); continue
      case .cursor: schuifCursor(k, naar: p.x); continue
      case .gewoon: break
      }
      let oud = actief[k].toets
      guard oud < soorten.count else { continue }
      if soorten[oud] == .wis { continue }
      if soorten[oud] == .wereldbol { if let event { wereldbolGebaar(self, event) }; continue }
      guard let i = toets(bij: p), i != oud, i != actief[k].geraakt else { continue }
      actief[k].geraakt = i
      // Schuiven naar een andere toets: die telt bij loslaten (zoals op iOS). Niet naar shift, 123, wis of de wereldbol.
      switch soorten[i] {
      case .shift, .wis, .wereldbol: continue
      case .wissel where actief[k].vanLaag == nil: continue
      default: break
      }
      if soorten[oud] == .shift { m.shiftVast = false }   // shift ingedrukt en naar een letter geschoven
      actief[k].toets = i
      if case .wissel = soorten[i] { actief[k].gedaan = true } else { actief[k].gedaan = false }
      vasthoud?.invalidate()
      startVasthoud(actief[k])
      verschoven = true
    }
    guard verschoven else { return }   // vinger trilt binnen dezelfde toets: niets te doen
    toonIngedrukt()
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    for t in touches {
      guard let k = actief.firstIndex(where: { $0.aanraking === t }) else { continue }
      let v = actief.remove(at: k)
      guard v.toets < soorten.count else { continue }
      switch v.modus {
      case .accent: kiesAccent()
      case .cursor: stopCursor()
      case .gewoon:
        switch soorten[v.toets] {
        case .wis: herhaal?.invalidate()
        case .shift: shiftOp()
        case .wereldbol: if let event { wereldbolGebaar(self, event) }
        default: if !v.gedaan { druk(soorten[v.toets], vanLaag: v.vanLaag) }
        }
      }
      if !eersteGemeten { eersteGemeten = true; meet("eerste toets getypt") }
    }
    if actief.isEmpty { vasthoud?.invalidate() }
    toonIngedrukt()
  }

  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    for t in touches {
      guard let k = actief.firstIndex(where: { $0.aanraking === t }) else { continue }
      let v = actief.remove(at: k)
      if v.modus == .cursor { stopCursor() }
      if v.modus == .accent { sluitAccent() }
      if v.toets < soorten.count, soorten[v.toets] == .shift { m.shiftVast = false }
    }
    herhaal?.invalidate(); vasthoud?.invalidate()
    toonIngedrukt()
  }

  /// Een toets typt (bij loslaten, of als de volgende vinger neerkomt).
  private func druk(_ soort: Soort, vanLaag: Toetsenbord.Laag?) {
    switch soort {
    case .letter(let k): m.letter(k); laatsteShift = 0   // shift, letter, shift is geen caps lock
    case .spatie: m.spatie()
    case .enter: m.enter()
    case .emoji: m.emojiZoek = nil; m.emojiOpen = true
    case .shift, .wissel, .wis, .wereldbol, .leeg: return
    }
    // Vanaf 123 naar een teken geschoven: terug naar waar je was (de letters).
    if let terug = vanLaag, m.laag != terug { m.laag = terug; if terug == .letters { m.veranderd() } }
    // Meteen de nieuwe toetsen als de laag wisselde (spatie of apostrof in 123): een vinger die nu al neerkomt raakt die.
    bouw()
  }

  // MARK: shift

  /// Shift werkt bij het neerzetten. Twee keer snel achter elkaar: caps lock; tikken bij caps lock zet hem uit.
  private func shiftNeer() {
    let nu = CACurrentMediaTime()
    if m.capsLock { m.capsLock = false; m.hoofdletter = false; laatsteShift = 0 }
    else if nu - laatsteShift < 0.35 { m.capsLock = true; m.hoofdletter = true; laatsteShift = 0 }
    else { m.hoofdletter.toggle(); laatsteShift = nu }
    m.shiftVast = true; m.shiftGebruikt = false
  }

  /// Shift los: heb je met een andere vinger letters getypt terwijl je hem vasthield, dan gaat hij uit (zoals iOS).
  private func shiftOp() {
    m.shiftVast = false
    if m.shiftGebruikt && !m.capsLock { m.hoofdletter = false }
    m.shiftGebruikt = false
  }

  // MARK: vasthouden

  /// Letter met accenten of spatiebalk: na even vasthouden de accenten of het cursorvlak.
  private func startVasthoud(_ v: Vinger) {
    vasthoud?.invalidate()
    guard v.toets < soorten.count, !m.veld.indeling.blok else { return }
    let wacht: TimeInterval
    switch soorten[v.toets] {
    case .letter(let k) where !TypRegels.varianten(k, taal: MeloTaal.nu.rawValue).isEmpty: wacht = 0.42
    case .spatie: wacht = 0.38
    default: return
    }
    let id = ObjectIdentifier(v.aanraking), toets = v.toets
    vasthoud = Timer.scheduledTimer(withTimeInterval: wacht, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.vastgehouden(id, toets) }
    }
  }

  private func vastgehouden(_ id: ObjectIdentifier, _ toets: Int) {
    guard let k = actief.firstIndex(where: { ObjectIdentifier($0.aanraking) == id }), actief[k].toets == toets,
          actief[k].modus == .gewoon, toets < soorten.count else { return }
    switch soorten[toets] {
    case .letter(let s): openAccent(k, s)
    case .spatie: startCursor(k)
    default: break
    }
  }

  // MARK: accenten

  private func openAccent(_ k: Int, _ s: String) {
    let opties = TypRegels.varianten(s, taal: MeloTaal.nu.rawValue)
    guard !opties.isEmpty else { return }
    actief[k].modus = .accent
    accentOpties = opties; accentKeus = 0
    let toets = vakken[actief[k].toets].frame
    let cel = max(toets.width, 30), hoog = maat.rijHoogte + 6
    accentCel = cel
    let breed = cel * CGFloat(opties.count) + 8
    // Rechts op het toetsenbord gaan de accenten naar links (de eerste blijft het dichtst bij je vinger), zoals iOS.
    accentNaarLinks = toets.midX > bounds.width / 2
    let x = min(max(accentNaarLinks ? toets.maxX + 4 - breed : toets.minX - 4, 0), bounds.width - breed)
    accentVak.frame = CGRect(x: x, y: max(toets.minY - hoog - 12, -ruimteBoven), width: breed, height: hoog + 8)
    let pad = UIBezierPath(roundedRect: accentVak.bounds, cornerRadius: 12)
    CATransaction.begin(); CATransaction.setDisableActions(true)
    accentVorm.path = pad.cgPath; accentVorm.shadowPath = pad.cgPath
    CATransaction.commit()
    accentLabels.forEach { $0.removeFromSuperview() }
    accentLabels = opties.enumerated().map { j, o in
      let l = UILabel()
      l.text = m.hoofdletter && m.laag == .letters ? Toetsenbord.groot(o) : o
      l.font = .systemFont(ofSize: o.count > 1 ? 18 : 26); l.textAlignment = .center
      l.layer.cornerRadius = 8; l.layer.cornerCurve = .continuous; l.clipsToBounds = true
      let plek = accentNaarLinks ? opties.count - 1 - j : j
      l.frame = CGRect(x: 4 + CGFloat(plek) * cel, y: 4, width: cel, height: hoog)
      accentVak.addSubview(l)
      return l
    }
    toonAccentKeus()
    ballon.isHidden = true
    accentVak.isHidden = false
    toonIngedrukt()
  }

  private func kiesAccent(bij x: CGFloat) {
    guard !accentOpties.isEmpty, accentCel > 0 else { return }
    let plek = min(max(Int((x - accentVak.frame.minX - 4) / accentCel), 0), accentOpties.count - 1)
    let keus = accentNaarLinks ? accentOpties.count - 1 - plek : plek
    if keus != accentKeus { accentKeus = keus; toonAccentKeus() }
  }

  private func toonAccentKeus() {
    for (j, l) in accentLabels.enumerated() {
      l.backgroundColor = j == accentKeus ? .systemBlue : .clear
      l.textColor = j == accentKeus ? .white : .label
    }
  }

  /// Loslaten: de gekozen letter typt.
  private func kiesAccent() {
    guard !accentOpties.isEmpty else { return }
    let keus = accentOpties[min(accentKeus, accentOpties.count - 1)]
    sluitAccent()
    if let k = actief.firstIndex(where: { $0.modus == .accent }) { actief.remove(at: k) }
    m.letter(keus)
  }

  private func sluitAccent() {
    accentVak.isHidden = true
    accentLabels.forEach { $0.removeFromSuperview() }
    accentLabels = []; accentOpties = []
  }

  // MARK: cursor (spatiebalk vasthouden)

  private func startCursor(_ k: Int) {
    actief[k].modus = .cursor
    actief[k].x = actief[k].aanraking.location(in: self).x
    ballon.isHidden = true
    // De toetsen worden leeg, zoals iOS: je ziet dat het toetsenbord nu een cursorvlak is.
    UIView.animate(withDuration: 0.15) {
      self.labels.forEach { $0?.alpha = 0 }; self.tekens.forEach { $0?.alpha = 0 }
    }
    toonIngedrukt()
  }

  /// Elke 8 punten opzij één teken verder (adjustTextPosition).
  private func schuifCursor(_ k: Int, naar x: CGFloat) {
    let stap: CGFloat = 8
    let n = Int((x - actief[k].x) / stap)
    guard n != 0 else { return }
    m.schuif(n)
    actief[k].x += CGFloat(n) * stap
  }

  private func stopCursor() {
    UIView.animate(withDuration: 0.15) {
      self.labels.forEach { $0?.alpha = 1 }; self.tekens.forEach { $0?.alpha = 1 }
    }
    m.veranderd(opnieuw: true)
  }

  // MARK: wissen

  /// Vasthouden op wissen: na 0,45 s blijft hij wissen, en na zo'n anderhalve seconde gaat het per woord (zoals iOS).
  private func startHerhaal() {
    herhaal?.invalidate(); herhaalTel = 0
    herhaal = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated {
        self?.herhaal = Timer.scheduledTimer(withTimeInterval: 0.085, repeats: true) { [weak self] _ in
          MainActor.assumeIsolated { self?.wisStap() }
        }
      }
    }
  }

  private func wisStap() {
    herhaalTel += 1
    if herhaalTel <= 14 { m.terug() } else if herhaalTel % 3 == 0 { m.wisWoord() } else { return }
    UIDevice.current.playInputClick()
  }
}

/// Doel voor de beeldklok, zonder het toetsenvlak vast te houden (een CADisplayLink houdt zijn doel vast).
@MainActor private final class BeeldDoel: NSObject {
  weak var vlak: ToetsenVlak?
  init(_ v: ToetsenVlak) { vlak = v }
  @objc func tik(_ k: CADisplayLink) { if let vlak { vlak.beeld(k) } else { k.invalidate() } }
}

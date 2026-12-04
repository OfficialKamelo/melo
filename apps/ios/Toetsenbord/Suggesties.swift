// Suggesties en autocorrectie zoals op het toetsenbord van iOS (21 okt 2026). De spelling komt van iOS zelf (UITextChecker,
// dezelfde woordenboeken als het Apple-toetsenbord) en de tekstvervangingen van de gebruiker (Instellingen → Algemeen →
// Toetsenbord → Tekstvervanging, via UILexicon). Alles blijft op de iPhone: het toetsenbord heeft geen netwerk en vraagt geen
// volledige toegang. De keuze welke gissing het wordt staat in TypRegels.kiesCorrectie (getoetst met toets-toetsenbord.sh).
import UIKit

/// Eén woord in de suggestiebalk.
struct Suggestie: Equatable, Sendable {
  enum Soort: Equatable, Sendable {
    /// Wat je typte, tussen aanhalingstekens: tikken houdt het zo (en iOS leert het woord).
    case getypt
    /// Wat de autocorrectie bij de volgende spatie neemt (oplichtend, zoals op iOS).
    case correctie
    case aanvulling
    /// Na wissen direct na een autocorrectie: terug naar wat je typte.
    case terug
  }
  let tekst: String
  let soort: Soort
}

/// De vragen aan UITextChecker, op een eigen rij naast de hoofdthread (21 okt: "aanraking moet sneller"; meting op
/// zijn iPhone: 12–55 ms per keer). Zo wacht een aanraking nooit meer op de spelling, en kunnen de suggesties toch meteen
/// komen, zoals op iOS. De drie methodes worden via hun Objective-C-implementatie aangeroepen: zo staat UIKit's
/// hoofdthread-markering de rij niet in de weg. Eén checker, alleen op deze rij gebruikt.
final class SpellingWerk: @unchecked Sendable {
  let rij = DispatchQueue(label: "eu.kamelo.melo.spelling", qos: .userInitiated)
  private typealias Fout = @convention(c) (AnyObject, Selector, NSString, NSRange, Int, Bool, NSString) -> NSRange
  private typealias Lijst = @convention(c) (AnyObject, Selector, NSRange, NSString, NSString) -> NSArray?
  private let checker: AnyObject
  private let selFout: Selector, selGis: Selector, selAan: Selector
  private let fout: Fout, gis: Lijst, aan: Lijst
  let talen: [String]
  private let slot = NSLock()
  private var laatste = ""

  @MainActor init(talen: [String]) {
    self.talen = talen
    let c = UITextChecker()
    let sf = NSSelectorFromString("rangeOfMisspelledWordInString:range:startingAt:wrap:language:")
    let sg = NSSelectorFromString("guessesForWordRange:inString:language:")
    let sa = NSSelectorFromString("completionsForPartialWordRange:inString:language:")
    checker = c
    selFout = sf; selGis = sg; selAan = sa
    fout = unsafeBitCast(c.method(for: sf), to: Fout.self)
    gis = unsafeBitCast(c.method(for: sg), to: Lijst.self)
    aan = unsafeBitCast(c.method(for: sa), to: Lijst.self)
  }

  // Alleen op `rij` aanroepen.
  func bestaatRuw(_ w: String) -> Bool {
    let s = w as NSString, r = NSRange(location: 0, length: s.length)
    return talen.contains { fout(checker, selFout, s, r, 0, false, $0 as NSString).location == NSNotFound }
  }
  func gissingenRuw(_ w: String) -> [String] {
    let s = w as NSString, r = NSRange(location: 0, length: s.length)
    var l: [String] = []
    for t in talen.prefix(2) { for g in (gis(checker, selGis, r, s, t as NSString) as? [String]) ?? [] where !l.contains(g) { l.append(g) } }
    return l
  }
  func aanvullingenRuw(_ w: String) -> [[String]] {
    let s = w as NSString, r = NSRange(location: 0, length: s.length)
    return talen.prefix(2).map { Array(((aan(checker, selAan, r, s, $0 as NSString) as? [String]) ?? []).prefix(25)) }
  }

  /// Het woord waar de suggesties nu om vragen: ouder werk dat nog op de rij staat slaat de rij over.
  func zetLaatste(_ w: String) { slot.lock(); laatste = w; slot.unlock() }
  func isLaatste(_ w: String) -> Bool { slot.lock(); defer { slot.unlock() }; return laatste == w }
}

@MainActor final class Spelling {
  private let werk: SpellingWerk
  /// De talen om in te controleren, de taal van Melo eerst; daarna de andere talen van de iPhone (wie Nederlands en Engels
  /// door elkaar typt krijgt geen Engels woord "verbeterd" naar Nederlands).
  let talen: [String]
  private var vervangingen: [String: String] = [:]
  private var bekend: Set<String> = []
  private var cache: [String: String?] = [:]
  private var foutCache: [String: Bool] = [:], gisCache: [String: (tekst: String, kost: Double)?] = [:]
  private var gisLijst: [String: [String]] = [:]
  private var kansCache: [String: [Character: Double]] = [:]
  /// Woorden die met een begin beginnen, per taal; één keer per begin gevraagd (suggesties én toetskeuze gebruiken het).
  private var aanvulCache: [String: [[String]]] = [:]
  /// De indeling van de toetsen (QWERTZ bij Duits), voor welke letters naast elkaar liggen.
  let toetsTaal: String
  private var toetsLetters: Set<Character> { toetsTaal == "de" ? Set("qwertzuiopüasdfghjklöäyxcvbnmß") : Set("qwertyuiopasdfghjklzxcvbnm") }

  init(eerst: String) {
    toetsTaal = eerst
    let beschikbaar = UITextChecker.availableLanguages
    func zoek(_ taal: String) -> String? {
      let t = taal.replacingOccurrences(of: "-", with: "_")
      return beschikbaar.first { $0 == t } ?? beschikbaar.first { $0.hasPrefix(String(t.prefix(2))) }
    }
    var lijst: [String] = []
    for t in [eerst] + Locale.preferredLanguages { if let g = zoek(t), !lijst.contains(g) { lijst.append(g) } }
    talen = Array((lijst.isEmpty ? [zoek("en") ?? "en_US"] : lijst).prefix(3))
    werk = SpellingWerk(talen: talen)
    meet("spelling klaar (\(talen.joined(separator: ", ")))")
  }

  /// Tekstvervangingen en namen van iOS (UILexicon). Zonder volledige toegang geeft iOS alleen de tekstvervangingen.
  func lexicon(_ paren: [(invoer: String, tekst: String)]) {
    for (invoer, tekst) in paren {
      let in_ = invoer.lowercased()
      bekend.insert(tekst.lowercased())
      if in_ != tekst.lowercased() { vervangingen[in_] = tekst }
    }
    cache = [:]
  }

  private func zuiver(_ w: String) -> String { w.replacingOccurrences(of: "’", with: "'") }

  // MARK: klaarzetten op de rij (het typen wacht nergens op)

  /// Staat alles voor dit woord al klaar (bestaat het, de gissingen als het fout is, de aanvullingen)?
  func isVoorbereid(_ woord: String) -> Bool {
    let w = zuiver(woord), k = w.lowercased()
    let f: Bool? = bekend.contains(k) ? false : foutCache[k]
    guard let f else { return false }
    if f && gisLijst[w] == nil { return false }
    if k.count >= 4 && aanvulCache[k] == nil { return false }
    return true
  }

  /// Zet de antwoorden voor dit woord klaar op de rij en roept `klaar` op de hoofdthread als ze er zijn. Een nieuwer woord
  /// gaat voor: wat dan nog op de rij staat wordt overgeslagen.
  func bereidVoor(_ woord: String, klaar: @escaping @MainActor @Sendable () -> Void) {
    guard !isVoorbereid(woord) else { klaar(); return }
    let w = zuiver(woord), k = w.lowercased(), werk = self.werk
    let bekendFout: Bool? = bekend.contains(k) ? false : foutCache[k]
    let nodigGis = gisLijst[w] == nil, nodigAan = k.count >= 4 && aanvulCache[k] == nil
    werk.zetLaatste(k)
    werk.rij.async { [weak self] in
      guard werk.isLaatste(k) else { return }
      let fout = bekendFout ?? !werk.bestaatRuw(w)
      let gis: [String]? = fout && nodigGis ? werk.gissingenRuw(w) : nil
      let aan: [[String]]? = nodigAan ? werk.aanvullingenRuw(k) : nil
      DispatchQueue.main.async {
        guard let self else { return }
        if bekendFout == nil { self.zetFout(fout, k) }
        if let gis { self.zetGissingen(gis, w) }
        if let aan { if self.aanvulCache.count > 200 { self.aanvulCache = [:] }; self.aanvulCache[k] = aan }
        klaar()
      }
    }
  }

  /// Voor de detectie: bestaat het woord, en zo niet de gissingen, op de rij. Wacht tot het er is (zonder het typen op te
  /// houden: de hoofdthread is vrij zolang de rij werkt).
  func bereidVoorDetectie(_ woord: String) async {
    let w = zuiver(woord).lowercased(), werk = self.werk
    if bekend.contains(w) { return }
    let bekendFout = foutCache[w]
    if bekendFout == false || (bekendFout == true && gisLijst[w] != nil) { return }
    let fout = await withCheckedContinuation { (c: CheckedContinuation<(Bool, [String]?), Never>) in
      werk.rij.async {
        let f = bekendFout ?? !werk.bestaatRuw(w)
        c.resume(returning: (f, f && w.count >= 4 ? werk.gissingenRuw(w) : nil))
      }
    }
    if bekendFout == nil { zetFout(fout.0, w) }
    if let g = fout.1 { zetGissingen(g, w) }
  }

  private func zetFout(_ f: Bool, _ k: String) { if foutCache.count > 2000 { foutCache = [:] }; foutCache[k] = f }
  private func zetGissingen(_ g: [String], _ w: String) { if gisLijst.count > 300 { gisLijst = [:] }; gisLijst[w] = g }

  // MARK: vragen (uit de caches; alleen als iets er nog niet is, kort op de rij wachten)

  /// Staat het woord in een van de woordenboeken (of heeft iOS het geleerd)?
  func bestaat(_ woord: String) -> Bool { !isFout(woord) }

  /// Bestaat dit woord niet?
  func isFout(_ woord: String) -> Bool {
    let w = zuiver(woord), k = w.lowercased()
    if bekend.contains(k) { return false }
    if let f = foutCache[k] { return f }
    let werk = self.werk
    let f = werk.rij.sync { !werk.bestaatRuw(w) }
    zetFout(f, k)
    return f
  }

  /// Gissingen voor een fout woord, per taal in de volgorde van iOS (waarschijnlijkste eerst); twee talen, gecachet.
  func gissingen(_ woord: String, slim: Bool) -> [String] {
    let w = zuiver(woord)
    let lijst: [String]
    if let c = gisLijst[w] { lijst = c } else {
      let werk = self.werk
      lijst = werk.rij.sync { werk.gissingenRuw(w) }
      zetGissingen(lijst, w)
    }
    return slim ? lijst.map { $0.replacingOccurrences(of: "'", with: "’") } : lijst
  }

  /// Weet de spelling dit woord al (fout of goed, en de gissing)? Dan kost vragen niets meer.
  func alBekeken(_ woord: String) -> Bool {
    let k = woord.lowercased()
    guard let f = foutCache[k] else { return false }
    return !f || gisCache[k] != nil
  }

  /// Woorden die zo beginnen, waarschijnlijkste eerst (eerst de taal van Melo).
  func aanvullingen(_ woord: String, slim: Bool) -> [String] {
    var lijst: [String] = []
    for perTaal in woordenMetBegin(woord) { for a in perTaal.prefix(3) where !lijst.contains(a) { lijst.append(a) } }
    return slim ? lijst.map { $0.replacingOccurrences(of: "'", with: "’") } : lijst
  }

  /// UITextChecker.completions per taal, waarschijnlijkste eerst, hooguit 25; met een cache.
  private func woordenMetBegin(_ woord: String) -> [[String]] {
    let w = zuiver(woord).lowercased()
    guard w.count >= 4 else { return [] }   // korter: duizenden woorden, en de traagste vraag aan UITextChecker
    if let c = aanvulCache[w] { return c }
    let werk = self.werk
    let c = werk.rij.sync { werk.aanvullingenRuw(w) }
    if aanvulCache.count > 200 { aanvulCache = [:] }
    aanvulCache[w] = c
    return c
  }

  /// Wat de autocorrectie van dit woord maakt, of nil. Tekstvervangingen gaan voor (zoals iOS), daarna "i" → "I" in het
  /// Engels, daarna de woordenboeken.
  /// - Parameter splits: ook een gemiste spatie proberen (alleen bij de spatie zelf, niet bij elke toets: dat kost veel
  ///   woordenboekvragen en geeft rare suggesties midden in een woord).
  func correctie(_ woord: String, zinBegin: Bool, slim: Bool, splits: Bool = false) -> String? {
    if let v = vervangingen[woord.lowercased()] { return v }
    if woord == "i", talen.contains(where: { $0.hasPrefix("en") }) { return "I" }
    let sleutel = "\(zinBegin ? 1 : 0)\(slim ? 1 : 0)\(splits ? 1 : 0)\(woord)"
    if let c = cache[sleutel] { return c }
    var c: String?
    if !bestaat(woord) {
      // Namen: de lijst van bekende namen en plaatsen, plus wat je iOS zelf hebt geleerd (een naam die je terugzette).
      c = TypRegels.kiesCorrectie(woord, gissingen: gissingen(woord, slim: slim), zinBegin: zinBegin, taal: toetsTaal,
                                  naam: { TypRegels.bekendeNaam($0) || UITextChecker.hasLearnedWord($0) })
      // Spatie gemist of net naast de spatiebalk getikt ("hallonhoe"): twee woorden. Niet bij een naam midden in een zin.
      if c == nil, splits, zinBegin || woord == woord.lowercased() {
        c = TypRegels.splitsing(woord, taal: toetsTaal) { !self.isFout($0) }
      }
    }
    if cache.count > 300 { cache = [:] }
    cache[sleutel] = c
    return c
  }

  /// Wat je bewust zo laat (getypt woord gekozen, of een correctie teruggedraaid): iOS verbetert het daarna niet meer.
  func leer(_ woord: String) {
    let w = zuiver(woord)
    guard !w.isEmpty, !bestaat(w) else { return }
    UITextChecker.learnWord(w)
    cache = [:]; foutCache = [:]
  }

  // MARK: voor de detectie

  /// De beste gissing voor een fout woord met de toetsafstand. Alleen om te lezen (de detectie), dus ook namen en
  /// hoofdletters, anders dan de autocorrectie.
  func gissing(_ woord: String) -> (tekst: String, kost: Double)? {
    let k = woord.lowercased()
    if let g = gisCache[k] { return g }
    var beste: (tekst: String, kost: Double)?
    let grens = woord.count <= 4 ? 1.0 : 2.0
    for g in gissingen(k, slim: false) where !g.contains(" ") {
      let a = TypRegels.toetsAfstand(k, g, taal: toetsTaal)
      if a <= grens, a < (beste?.kost ?? .infinity) { beste = (g, a) }
    }
    if gisCache.count > 1000 { gisCache = [:] }
    gisCache[k] = beste
    return beste
  }

  // MARK: welke toets bedoelde je

  /// Hoe waarschijnlijk elke volgende letter is na dit woordbegin (uit de woordenboeken van iOS), voor ToetsenVlak.
  func volgendeLetters(_ woord: String) -> [Character: Double] {
    let w = zuiver(woord).lowercased()
    guard w.count >= 4 else { return [:] }
    if let k = kansCache[w] { return k }
    let k = TypRegels.volgendeLetterKans(w, woordenMetBegin(w).prefix(2).flatMap { $0 }, toetsen: toetsLetters)
    if kansCache.count > 300 { kansCache = [:] }
    kansCache[w] = k
    return k
  }
}

/// De balk boven de toetsen met drie suggesties, zoals iOS: links wat je typte, in het midden de beste.
final class SuggestieBalk: UIView {
  var kies: (Suggestie) -> Void = { _ in }
  private var vakken: [UIButton] = []
  private var strepen: [UIView] = []
  private var lijst: [Suggestie] = []

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    for i in 0..<3 {
      let b = UIButton(type: .custom)
      b.titleLabel?.font = .systemFont(ofSize: 17)
      b.titleLabel?.lineBreakMode = .byTruncatingMiddle
      b.setTitleColor(.label, for: .normal)
      b.layer.cornerRadius = 8; b.layer.cornerCurve = .continuous
      b.tag = i
      b.addTarget(self, action: #selector(tik(_:)), for: .touchUpInside)
      b.addTarget(self, action: #selector(neer(_:)), for: .touchDown)
      addSubview(b); vakken.append(b)
    }
    for _ in 0..<2 { let s = UIView(); s.backgroundColor = UIColor.label.withAlphaComponent(0.18); addSubview(s); strepen.append(s) }
    toon([])
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (v: SuggestieBalk, _) in v.toon(v.lijst) }
  }
  required init?(coder: NSCoder) { fatalError() }

  /// Volgorde op het scherm zoals iOS: het getypte woord links, de beste suggestie (de correctie) in het midden.
  func toon(_ nieuw: [Suggestie]) {
    lijst = nieuw
    let donker = traitCollection.userInterfaceStyle == .dark
    for (i, b) in vakken.enumerated() {
      guard i < lijst.count else { b.setTitle(nil, for: .normal); b.isHidden = true; continue }
      let s = lijst[i]
      b.isHidden = false
      b.setTitle(s.soort == .getypt || s.soort == .terug ? "“\(s.tekst)”" : s.tekst, for: .normal)
      b.backgroundColor = s.soort == .correctie ? UIColor(white: donker ? 0.42 : 1, alpha: donker ? 0.9 : 0.95) : .clear
      b.accessibilityLabel = s.tekst
    }
    // Strepen alleen tussen twee gevulde vakken zonder oplichtende achtergrond (zoals iOS).
    for (i, s) in strepen.enumerated() {
      let links = i < lijst.count ? lijst[i] : nil, rechts = i + 1 < lijst.count ? lijst[i + 1] : nil
      s.isHidden = links == nil || rechts == nil || links?.soort == .correctie || rechts?.soort == .correctie
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let w = bounds.width / 3, h = bounds.height
    for (i, b) in vakken.enumerated() { b.frame = CGRect(x: CGFloat(i) * w, y: 0, width: w, height: h).insetBy(dx: 4, dy: 5) }
    for (i, s) in strepen.enumerated() { s.frame = CGRect(x: CGFloat(i + 1) * w - 0.5, y: h * 0.28, width: 1, height: h * 0.44) }
  }

  @objc private func neer(_ b: UIButton) { UIDevice.current.playInputClick() }
  @objc private func tik(_ b: UIButton) { if b.tag < lijst.count { kies(lijst[b.tag]) } }
}

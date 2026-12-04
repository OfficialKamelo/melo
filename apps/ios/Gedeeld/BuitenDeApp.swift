// Melo buiten de app (2 dec 2026: "zorg dat als ik Opdrachten en dan de Actieknop gebruik, Melo ook perfect met alle
// features werkt en connectors", en "hetzelfde op de computer"). Opdrachten, de Actieknop, Siri, de widget en de Watch op de
// iPhone; Opdrachten, Siri, Diensten, ⌃⌥M en Fn-dicteren op de Mac. Elke ingang krijgt dezelfde opbouw als de chat in de app:
// dezelfde route (Melo Cloud of je eigen AI), dezelfde haken (Over jou, geheugen, koppelingen, Mijn mappen, zoeken…) en
// dezelfde takenmotor. Wat buiten de app anders is, staat hier, in regels zonder model:
//   - agenda en herinneringen gaan meteen erin, met Terugdraaien (besluit 11 nov); versturen, wissen, verzetten of afzeggen van
//     wat er al is, en betalen vragen eerst ja (Poort: zonder tik nooit);
//   - wat Siri, Opdrachten of een melding toont is korte nette tekst, zonder markdown; het hele antwoord staat in een gesprek in
//     Melo;
//   - duurt het langer dan Siri wacht, dan zegt Melo eerlijk dat hij eraan werkt en komt het antwoord als melding.
// Alleen Foundation: hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-buitenapp.sh.
import Foundation

enum BuitenDeApp {
  /// Waar de vraag binnenkwam. Allemaal buiten de chat van de app.
  enum Bron: String, CaseIterable, Sendable { case opdrachten, actieknop, siri, widget, dienst, sneltoets, dicteren, watch }
  /// Wat buiten de app met een handeling gebeurt.
  enum Regel: Equatable, Sendable { case meteen, vraagJa }

  /// Agenda en herinneringen (iets nieuws maken) en een bericht aan jezelf: meteen, met Terugdraaien. Al het andere (versturen,
  /// verwijderen, verplaatsen of wijzigen van wat er al is, betalen, een formulier invullen): eerst ja.
  static func regel(_ soort: Handeling.Soort) -> Regel {
    switch soort {
    case .plannen, .jezelf: .meteen
    case .versturen, .verplaatsen, .verwijderen, .wijzigen, .betalen, .kaartInvullen: .vraagJa
    }
  }

  /// De beurt voor de poort (Startpoort.$beurt). Wat je zelf zegt of typt in Siri, Opdrachten, de Actieknop of het vraagvenster
  /// zijn jouw woorden: plannen mag dan zonder tik (de poort laat .plannen door), al het andere vraagt nog steeds een tik.
  /// `buiten`: tekst van buiten die meekomt (de selectie bij Diensten). Die maakt de beurt "met tekst van buiten": dan zet een
  /// selectie nooit zelf iets in je agenda.
  static func invoer(_ tekst: String, bron: Bron, buiten: String? = nil) -> Invoer {
    let eigen: Invoer = gesproken(bron) ? .gesproken(tekst) : .getypt(tekst)
    guard let b = buiten, !b.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return eigen }
    return .met(eigen: tekst, buiten: b, bron: .gedeeld)
  }
  /// Siri, Fn-dicteren en de Watch zijn gesproken; de rest getypt.
  static func gesproken(_ b: Bron) -> Bool { b == .siri || b == .dicteren || b == .watch }

  // MARK: korte nette tekst

  /// Korte nette tekst voor Siri, Opdrachten en een melding: geen markdown, geen vormtag of leerregels, geen merktekens van de
  /// app, hooguit `max` tekens (plus "…"). Het hele antwoord staat in het gesprek in Melo.
  static func kort(_ antwoord: String, max: Int = 600) -> String {
    let regels = schoon(antwoord)
    var uit = regels.joined(separator: "\n")
    if uit.isEmpty {
      // Er was tekst, maar alleen opmaak bleef over: de letters zelf, zonder tekens.
      uit = antwoord.unicodeScalars.filter { !"*#`|_~>[]".unicodeScalars.contains($0) }.map(String.init).joined()
        .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
    return ingekort(uit, max: max)
  }

  /// De regels zonder opmaak.
  static func schoon(_ s: String) -> [String] {
    var t = s.replacingOccurrences(of: "\r\n", with: "\n")
    t = t.replacingOccurrences(of: #"<!--[\s\S]*?-->"#, with: "", options: .regularExpression)
    var uit: [String] = []
    var eerste = true
    for ruw in t.components(separatedBy: "\n") {
      var r = ruw.trimmingCharacters(in: .whitespaces)
      // De vormtag van Antwoordvorm ("VORM: lijst", "**Vorm:** tabel") op de eerste regel met tekst.
      if eerste, !r.isEmpty {
        eerste = false
        if r.range(of: #"^[*_\s]*vorm[*_\s]*[:\-–][*_\s]*[\p{L}]+[*_\s]*$"#, options: [.regularExpression, .caseInsensitive]) != nil { continue }
      }
      // Code-hekken en tabelscheiders weg.
      if r.hasPrefix("```") || r.hasPrefix("~~~") { continue }
      if r.range(of: #"^\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?$"#, options: .regularExpression) != nil { continue }
      if r.range(of: #"^(-{3,}|\*{3,}|_{3,})$"#, options: .regularExpression) != nil { continue }
      // Koppen, citaten en opsommingstekens.
      r = r.replacingOccurrences(of: #"^#+\s*"#, with: "", options: .regularExpression)
      r = r.replacingOccurrences(of: #"^>+\s*"#, with: "", options: .regularExpression)
      r = r.replacingOccurrences(of: #"^[-*•+]\s+(\[[ xX]\]\s+)?"#, with: "", options: .regularExpression)
      // Leerregels (Uitleg.swift): het label weg, de tekst blijft.
      r = r.replacingOccurrences(of: #"^(KERN|STAP|SCHEMA|VOORBEELD|TABEL|ZELF|ANTWOORD)\s*:\s*"#, with: "", options: .regularExpression)
      // Een tabelregel: de cellen achter elkaar.
      if r.contains("|") {
        let cellen = r.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        r = cellen.joined(separator: ", ")
      }
      // Plaatjes en links: alleen de tekst.
      r = r.replacingOccurrences(of: #"!\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
      r = r.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
      // Vet, schuin, doorgestreept en code.
      r = r.replacingOccurrences(of: #"\*{2,}"#, with: "", options: .regularExpression)
      r = r.replacingOccurrences(of: #"(?<![\w*])\*(?=\S)|(?<=\S)\*(?![\w*])"#, with: "", options: .regularExpression)
      r = r.replacingOccurrences(of: #"(?<!\w)__(?=\S)|(?<=\S)__(?!\w)"#, with: "", options: .regularExpression)
      r = r.replacingOccurrences(of: #"(?<![\w_])_(?=\S)([^_\n]+?)(?<=\S)_(?![\w_])"#, with: "$1", options: .regularExpression)
      r = r.replacingOccurrences(of: "~~", with: "")
      r = r.replacingOccurrences(of: "`", with: "")
      // Een regel die nog met # begint (een hashtag): het teken weg.
      r = r.replacingOccurrences(of: #"^[\s#]+"#, with: "", options: .regularExpression)
      r = r.trimmingCharacters(in: .whitespaces)
      if r.isEmpty { if uit.last.map({ !$0.isEmpty }) == true { uit.append("") }; continue }
      uit.append(r)
    }
    while uit.last == "" { uit.removeLast() }
    return uit
  }

  /// Hooguit `max` tekens: liefst na een hele zin of regel, anders na een heel woord, met "…".
  static func ingekort(_ s: String, max: Int) -> String {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    guard max > 0 else { return "" }
    guard t.count > max else { return t }
    let stuk = Array(t.prefix(max))
    var knip: Int?
    for i in stride(from: stuk.count - 1, through: max / 2, by: -1) {
      if stuk[i] == "\n" { knip = i; break }
      if ".!?".contains(stuk[i]), i + 1 < stuk.count, stuk[i + 1].isWhitespace { knip = i + 1; break }
    }
    if knip == nil {
      for i in stride(from: stuk.count - 1, through: max / 2, by: -1) where stuk[i].isWhitespace { knip = i; break }
    }
    let uit = String(stuk[0..<(knip ?? stuk.count)]).trimmingCharacters(in: .whitespacesAndNewlines)
    return (uit.isEmpty ? String(stuk) : uit) + "…"
  }

  // MARK: wachten en een melding

  /// Zo lang wacht een ingang op het antwoord. Siri en Opdrachten tonen dan nog "Melo werkt…"; langer en het venster valt weg.
  static let siriWacht: Double = 20
  /// Zo lang mag de klus zelf duren (de kluis wacht hooguit 170 s, KluisLijnTinfoil.wacht).
  static let klusWacht: Double = 180

  static var werktEraan: String {
    L("Ik werk eraan, je krijgt een melding.", "I'm working on it, you'll get a notification.", "Ich arbeite daran, du bekommst eine Mitteilung.")
  }

  /// Wacht hooguit `seconden` op `klus`. Nil: nog niet klaar (de klus loopt gewoon door).
  static func wacht<T: Sendable>(_ klus: Task<T, Never>, seconden: Double) async -> T? {
    let een = Eenmaal()
    return await withCheckedContinuation { (c: CheckedContinuation<T?, Never>) in
      Task { let a = await klus.value; if een.neem() { c.resume(returning: a) } }
      Task { try? await Task.sleep(nanoseconds: UInt64(max(0, seconden) * 1_000_000_000)); if een.neem() { c.resume(returning: nil) } }
    }
  }

  /// Wacht hooguit `wacht` seconden op `klus`. Op tijd: kort(antwoord). Anders meteen `werktEraan`, en zodra de klus klaar is
  /// één keer `meld` met kort(antwoord).
  static func lever(_ klus: Task<String, Never>, wacht w: Double, meld: @escaping @Sendable (String) async -> Void) async -> String {
    if let a = await wacht(klus, seconden: w) { return kort(a) }
    Task { let a = await klus.value; await meld(kort(a)) }
    return werktEraan
  }

  /// Eén keer waar, daarna nooit meer (wie het eerst komt).
  final class Eenmaal: @unchecked Sendable {
    private let slot = NSLock()
    private var genomen = false
    func neem() -> Bool { slot.lock(); defer { slot.unlock() }; if genomen { return false }; genomen = true; return true }
  }

  // MARK: de opbouw: gelijk aan de app

  /// Welke haken een vraag krijgt. In de app en buiten de app dezelfde.
  enum Haak: String, CaseIterable, Sendable {
    case overJou, geheugen, voorkeuren, allergie, lessen, eerderZoeken, plannen, rekenen, koppelingen, connectors, mijnMappen, zoeken, antwoordvorm
  }
  enum Plannen: Equatable, Sendable { case kaart, meteenMetTerugdraaien }
  struct Opbouw: Equatable, Sendable {
    var route: String
    var haken: Set<Haak>
    var takenmotor: Bool
    var plannen: Plannen
  }

  /// De opbouw van een vraag. `bron == nil`: de chat in de app. Alleen `plannen` verschilt: in de app de kaart met Zet erin,
  /// buiten de app meteen met Terugdraaien. De ingangen lezen hieruit welke haken ze zetten (MeloIngang op de iPhone en de Mac).
  static func opbouw(_ bron: Bron?, route: String, takenmotor: Bool) -> Opbouw {
    Opbouw(route: route, haken: Set(Haak.allCases), takenmotor: takenmotor, plannen: bron == nil ? .kaart : .meteenMetTerugdraaien)
  }
}

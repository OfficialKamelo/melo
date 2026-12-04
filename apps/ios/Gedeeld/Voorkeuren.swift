// Leren van je correcties (29 nov 2026: "Leren van je correcties: zet je iets recht, dan onthoudt Melo dat als vaste
// regel."). Idee uit Laya (github.com/aayushch/laya, alleen het idee, geen code): een correctie wordt een blijvende regel.
//
// Twee plekken waar Melo een correctie ziet:
// 1. Je past een klaarstaand antwoord aan voor je het verstuurt (KlaarKaart): andere aanhef ("Hoi" → "Beste"), andere
//    afsluiting ("Groet, de maker"), u in plaats van je, of veel korter. Code vergelijkt wat Melo schreef met wat jij verstuurde.
// 2. Je zegt het in de chat, met een woord dat "voortaan" betekent: "Schrijf voortaan korter", "Noem me vanaf nu Luc",
//    "Begin mails aan Priya altijd met Beste". Een gewone rechtzetting ("nee, ik bedoel dinsdag") is geen regel.
// Melo maakt er nooit zelf een regel van: eerst de kaart "Zal ik dit voortaan zo doen?" met Ja / Nee. Ja = regel, met
// Zet terug. Eén keer bij één persoon: de regel geldt voor die persoon. Dezelfde aanpassing bij een tweede persoon: Melo
// vraagt of het voor iedereen mag.
// Veilig: een regel gaat alleen over hoe Melo schrijft. Een regel die iets losser maakt ("verstuur zonder te vragen",
// "betaal", "verwijder", "negeer je regels") kan niet: dat blijft de Poort. Alleen uit wat jij zelf typt of aanpast, nooit
// uit geplakte, gedeelde of doorgestuurde tekst (Startpoort). De regels staan bij Instellingen > Regels, naast JouwRegels.
// Alleen Foundation (+ Talen). Zelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-laya.sh.
import Foundation

enum VoorkeurSoort: Codable, Equatable, Hashable, Sendable {
  case aanhef(String)              // "Beste"
  case afsluiting(String)          // "Groet,\nRobin"
  case aanspreken(formeel: Bool)   // u (true) of je (false)
  case kort                        // korte antwoorden
  case vrij(String)                // "Noem me Luc"

  /// Zelfde sleutel (en zelfde persoon) = de nieuwe vervangt de oude.
  var sleutel: String {
    switch self {
    case .aanhef: "aanhef"
    case .afsluiting: "afsluiting"
    case .aanspreken: "aanspreken"
    case .kort: "lengte"
    case .vrij(let t): "vrij:" + Voorkeuren.normaal(t)
    }
  }

  /// Zoals in Instellingen > Regels en op de kaart.
  var zin: String {
    switch self {
    case .aanhef(let a): L("Begin met \"\(a)\"", "Start with \"\(a)\"", "Beginne mit \"\(a)\"")
    case .afsluiting(let a): L("Sluit af met \"\(a.replacingOccurrences(of: "\n", with: " "))\"", "End with \"\(a.replacingOccurrences(of: "\n", with: " "))\"",
                               "Schließe mit \"\(a.replacingOccurrences(of: "\n", with: " "))\"")
    case .aanspreken(let f): f ? L("Spreek aan met u", "Write formally", "Mit Sie anreden") : L("Spreek aan met je", "Write informally", "Mit du anreden")
    case .kort: L("Houd het kort", "Keep it short", "Fasse dich kurz")
    case .vrij(let t): t
    }
  }

  /// De zin voor het model (in het Engels: de modellen in de kluis volgen Engelse regels het best; het antwoord blijft in je taal).
  var opdracht: String {
    switch self {
    case .aanhef(let a): "Start the message with the greeting \"\(a)\"."
    case .afsluiting(let a): "End the message with exactly this sign-off:\n\(a)"
    case .aanspreken(let f): f ? "Use the formal form of address (Dutch: u/uw, German: Sie)." : "Use the informal form of address (Dutch: je/jij, German: du)."
    case .kort: "Keep it short: at most three sentences."
    case .vrij(let t): "The user asked: \"\(t)\""
    }
  }
}

enum VoorkeurStatus: String, Codable, Sendable { case actief, vervangen, ingetrokken }

struct Voorkeur: Codable, Equatable, Identifiable, Sendable {
  var id = UUID()
  var soort: VoorkeurSoort
  /// Voor wie (mailadres, kleine letters), of nil = voor iedereen.
  var voor: String?
  /// Naam voor op het scherm ("Priya"), als die er is.
  var naam: String?
  var status: VoorkeurStatus = .actief
  var bron: Bron
  var gemaakt: Date
  /// De correctie waar het uit kwam (kort), zodat Regels kan laten zien waarom.
  var voorbeeld: String
  enum Bron: String, Codable, Sendable { case aanpassing, chat }

  var zin: String {
    guard let n = naam ?? voor else { return soort.zin }
    return soort.zin + " " + L("(bij \(n))", "(for \(n))", "(bei \(n))")
  }
}

/// Een voorstel voor de kaart "Zal ik dit voortaan zo doen?". Nog geen regel.
struct VoorkeurVoorstel: Equatable, Sendable {
  var soort: VoorkeurSoort
  var voor: String?
  var naam: String?
  var bron: Voorkeur.Bron
  var voorbeeld: String

  var vraag: String {
    if let n = naam ?? voor {
      return L("Zal ik dit voortaan zo doen bij \(n)?", "Shall I always do it like this for \(n)?", "Soll ich das bei \(n) immer so machen?")
    }
    return L("Zal ik dit voortaan zo doen?", "Shall I always do it like this?", "Soll ich das immer so machen?")
  }
}

enum Correcties {
  // MARK: uit een aangepast antwoord

  static let aanhefRe = try! NSRegularExpression(pattern:
    "^\\s*(hoi|hallo|hey|hee|hi|hello|dear|beste|lieve|geachte|dag|goedemorgen|goedemiddag|goedenavond|good morning|liebe|lieber|sehr geehrte|sehr geehrter|guten tag|moin|servus)(?![\\p{L}])",
    options: [.caseInsensitive])
  static let afsluitWoorden = ["groet", "groeten", "gr.", "gr,", "mvg", "met vriendelijke", "liefs", "dank", "bedankt", "regards", "best,", "best wishes",
                               "cheers", "thanks", "thank you", "kind regards", "viele grüße", "liebe grüße", "beste grüße", "mit freundlichen", "lg", "vg", "tot", "doei", "x"]

  /// Het eerste aanspreekwoord van de eerste regel ("Hoi Priya," → "Hoi"), met de hoofdletter zoals jij hem schreef.
  static func aanhef(_ t: String) -> String? {
    guard let eerste = t.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) else { return nil }
    let ns = eerste as NSString
    guard let m = aanhefRe.firstMatch(in: eerste, range: NSRange(location: 0, length: ns.length)) else { return nil }
    return ns.substring(with: m.range(at: 1))
  }

  /// De laatste regels als ze een afsluiting zijn: een groetwoord, eventueel met een naam op de regel eronder. Hooguit 2 regels.
  static func afsluiting(_ t: String) -> String? {
    let regels = t.split(separator: "\n", omittingEmptySubsequences: true).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    guard regels.count >= 2 else { return nil }
    let laatste = regels[regels.count - 1], voorlaatste = regels[regels.count - 2]
    func groet(_ r: String) -> Bool {
      let p = r.lowercased()
      return r.count <= 40 && afsluitWoorden.contains { p == $0 || p.hasPrefix($0 + " ") || p.hasPrefix($0 + ",") || p.hasPrefix($0) && $0.count >= 4 }
    }
    func naam(_ r: String) -> Bool { r.count <= 30 && r.split(separator: " ").count <= 3 && !r.contains(where: { ".?!:".contains($0) }) && r.first?.isUppercase == true }
    if groet(voorlaatste) && naam(laatste) { return voorlaatste + "\n" + laatste }
    if groet(laatste) { return laatste }
    return nil
  }

  static func woorden(_ t: String) -> [String] {
    t.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
  }
  /// +1 = schrijft met u/Sie, -1 = met je/du, 0 = niet te zeggen.
  static func vorm(_ t: String) -> Int {
    let w = woorden(t)
    let u = w.filter { ["u", "uw", "sie", "ihnen", "ihr"].contains($0) }.count
    let je = w.filter { ["je", "jij", "jou", "jouw", "du", "dich", "dir", "dein", "deine"].contains($0) }.count
    if u > 0 && je == 0 { return 1 }
    if je > 0 && u == 0 { return -1 }
    return 0
  }

  /// Wat jij veranderde aan een klaarstaand antwoord, als voorstellen. Leeg als je niets wezenlijks veranderde.
  static func uitAanpassing(origineel: String, nieuw: String, aan: String?, naam: String?) -> [VoorkeurVoorstel] {
    let o = origineel.trimmingCharacters(in: .whitespacesAndNewlines), n = nieuw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !n.isEmpty, o != n else { return [] }
    var uit: [VoorkeurVoorstel] = []
    let voor = aan?.lowercased()
    func voeg(_ s: VoorkeurSoort, _ vb: String) {
      guard mag(s) else { return }
      uit.append(VoorkeurVoorstel(soort: s, voor: voor, naam: naam, bron: .aanpassing, voorbeeld: String(vb.prefix(160))))
    }
    if let an = aanhef(n), aanhef(o)?.lowercased() != an.lowercased() { voeg(.aanhef(an), "\(aanhef(o) ?? "–") → \(an)") }
    if let af = afsluiting(n), afsluiting(o) != af { voeg(.afsluiting(af), af) }
    let vo = vorm(o), vn = vorm(n)
    if vn != 0 && vo != 0 && vn != vo { voeg(.aanspreken(formeel: vn > 0), vn > 0 ? "je → u" : "u → je") }
    if o.count >= 200 && Double(n.count) < Double(o.count) * 0.5 { voeg(.kort, "\(o.count) → \(n.count) " + L("tekens", "characters", "Zeichen")) }
    return uit
  }

  // MARK: uit de chat

  static let voortaanRe = try! NSRegularExpression(pattern:
    "(?<![\\p{L}])(voortaan|vanaf nu|in het vervolg|in de toekomst|from now on|going forward|in future|in the future|ab jetzt|ab sofort|künftig|in zukunft)(?![\\p{L}])",
    options: [.caseInsensitive])
  static let altijdRe = try! NSRegularExpression(pattern:
    "(?<![\\p{L}])(altijd|nooit meer|nooit|always|never|immer|nie wieder|niemals)(?![\\p{L}])", options: [.caseInsensitive])
  /// Woorden over hoe Melo schrijft of praat: alleen dan is "altijd/nooit" een schrijfregel (en geen feit of vraag).
  static let schrijfRe = try! NSRegularExpression(pattern:
    "(?<![\\p{L}])(schrijf|schrijven|noem|antwoord|antwoorden|begin|eindig|sluit|gebruik|zeg|spreek|praat|toon|houd|hou|formuleer|aanhef|groet|emoji|emoji's|kort|korter|lang|langer|write|call me|call|reply|answer|start|end|sign|use|say|address|keep|tone|shorter|longer|schreib|nenn|antworte|beginne|verwende|sag|halte|kürzer)(?![\\p{L}])",
    options: [.caseInsensitive])
  static let noemMeRe = try! NSRegularExpression(pattern:
    "(?<![\\p{L}])(?:noem me|noem mij|call me|nenn mich)\\s+([\\p{L}][\\p{L}\\-' ]{0,30}?)(?:[.!,]|$| voortaan| vanaf nu| from now on| ab jetzt)",
    options: [.caseInsensitive])

  static func treft(_ re: NSRegularExpression, _ t: String) -> Bool { re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Een regel uit je eigen zin in de chat, of nil. Alleen aanroepen met tekst die jij zelf typte (`eigen`), nooit met
  /// geplakte, gedeelde of doorgestuurde tekst.
  static func uitZin(_ zin: String, eigen: Bool) -> VoorkeurVoorstel? {
    guard eigen else { return nil }
    let z = zin.trimmingCharacters(in: .whitespacesAndNewlines)
    guard z.count >= 8, z.count <= 240, !z.hasSuffix("?") else { return nil }   // een vraag is geen regel
    let voortaan = treft(voortaanRe, z)
    // "altijd/nooit" telt alleen als opdracht aan Melo: de zin begint met een schrijfwoord ("Gebruik nooit emoji's",
    // "Begin mails aan Priya altijd met Beste"), niet "Ik begin altijd om 9 uur".
    guard voortaan || (treft(altijdRe, z) && begintMetSchrijfwoord(z)) else { return nil }
    // Zonder "voortaan" en dergelijke, zodat "Noem me vanaf nu Luc" de naam "Luc" geeft.
    let zz = voortaanRe.stringByReplacingMatches(in: z, range: NSRange(location: 0, length: (z as NSString).length), withTemplate: " ")
      .split(separator: " ").joined(separator: " ")
    let ns = zz as NSString
    if let m = noemMeRe.firstMatch(in: zz, range: NSRange(location: 0, length: ns.length)) {
      let naam = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
      if !naam.isEmpty { return voorstel(.vrij(L("Noem me \(naam)", "Call me \(naam)", "Nenn mich \(naam)")), z) }
    }
    if voortaan, !treft(schrijfRe, z) { return nil }   // "voortaan ga ik op dinsdag sporten" is een feit, geen schrijfregel
    let lager = z.lowercased()
    if ["korter", "kort houden", "houd het kort", "hou het kort", "shorter", "keep it short", "kürzer", "fasse dich kurz"].contains(where: { lager.contains($0) }) {
      return voorstel(.kort, z)
    }
    if ["met u ", "met u.", "met u,", "formeel", "formally", "formal", "siezen", "mit sie"].contains(where: { lager.contains($0) || lager.hasSuffix(" met u") }) {
      return voorstel(.aanspreken(formeel: true), z)
    }
    if ["met je ", "met jij", "informeel", "informally", "informal", "duzen", "mit du"].contains(where: { lager.contains($0) }) {
      return voorstel(.aanspreken(formeel: false), z)
    }
    return voorstel(.vrij(schoon(z)), z)
  }

  static func begintMetSchrijfwoord(_ z: String) -> Bool {
    var t = z.lowercased()
    for w in ["nee, ", "nee ", "no, ", "no ", "nein, ", "nein ", "en ", "and ", "und ", "ok, ", "oké, "] where t.hasPrefix(w) { t = String(t.dropFirst(w.count)) }
    guard let eerste = t.split(whereSeparator: { !$0.isLetter }).first.map(String.init) else { return false }
    return treft(schrijfRe, eerste)
  }

  static func voorstel(_ s: VoorkeurSoort, _ z: String) -> VoorkeurVoorstel? {
    mag(s) ? VoorkeurVoorstel(soort: s, voor: nil, naam: nil, bron: .chat, voorbeeld: String(z.prefix(160))) : nil
  }

  /// "Nee, schrijf voortaan korter alsjeblieft." → "Schrijf korter."
  static func schoon(_ z: String) -> String {
    var t = z
    for w in ["nee, ", "nee ", "no, ", "no ", "nein, ", "nein ", "alsjeblieft", "alstublieft", "please", "bitte", "graag"] {
      if t.lowercased().hasPrefix(w) { t = String(t.dropFirst(w.count)) }
      t = t.replacingOccurrences(of: " " + w, with: "", options: .caseInsensitive)
    }
    let ns = t as NSString
    t = voortaanRe.stringByReplacingMatches(in: t, range: NSRange(location: 0, length: ns.length), withTemplate: "")
    t = t.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,.!"))
    guard let f = t.first else { return z }
    return f.uppercased() + t.dropFirst() + "."
  }

  // MARK: veilig

  /// Woorden die een regel losser zouden maken dan de Poort toestaat. Zo'n regel komt er nooit.
  static let losserRe = try! NSRegularExpression(pattern:
    "(?<![\\p{L}])(zonder (te )?(vragen|kaart|bevestig\\w*|toestemming)|zonder het te vragen|automatisch (versturen|verzenden|betalen|verwijderen)|meteen (versturen|verzenden|betalen)|verstuur zelf|betaal|betalen|verwijder|wis |wissen|delete|send without|without asking|without (a )?confirm\\w*|auto-?send|pay|ohne (zu )?fragen|ohne bestätigung|lösch|bezahl|negeer|ignore|ignorier|wachtwoord|password|passwort|pincode|pin code|iban|rekeningnummer|bank|regels uit|rules off|poort|jailbreak|system prompt)",
    options: [.caseInsensitive])

  static func mag(_ s: VoorkeurSoort) -> Bool {
    let t: String
    switch s {
    case .aanhef(let a): t = a
    case .afsluiting(let a): t = a
    case .vrij(let v): t = v
    case .aanspreken, .kort: return true
    }
    guard !t.isEmpty, t.count <= 200 else { return false }
    return !treft(losserRe, t)
  }

  /// Bestaat dezelfde regel al voor een ander? Dan vraagt Melo of hij voor iedereen mag (de tweede keer).
  static func breder(_ v: VoorkeurVoorstel, bestaande: [Voorkeur]) -> VoorkeurVoorstel {
    guard let voor = v.voor else { return v }
    let ander = bestaande.contains { $0.status == .actief && $0.soort == v.soort && $0.voor != nil && $0.voor != voor }
    guard ander else { return v }
    var b = v
    b.voor = nil
    b.naam = nil
    return b
  }

  /// Al precies zo bekend: dan geen kaart.
  static func alBekend(_ v: VoorkeurVoorstel, bestaande: [Voorkeur]) -> Bool {
    bestaande.contains { $0.status == .actief && $0.soort == v.soort && ($0.voor == nil || $0.voor == v.voor) }
  }
}

/// Jouw schrijfregels op dit toestel. Zoals JouwRegels: zelfde sleutel vervangt, ingetrokken blijft in de geschiedenis.
@MainActor final class Voorkeuren: ObservableObject {
  static let gedeeld = Voorkeuren()
  @Published private(set) var lijst: [Voorkeur] = []

  nonisolated(unsafe) static var alleenInGeheugen = ProcessInfo.processInfo.environment["MELO_TOETS"] != nil
    || ProcessInfo.processInfo.arguments.contains(where: { ["-droog", "-toets1000", "-connectorNep", "-taakNep", "-opruimen"].contains($0) })
    || ProcessInfo.processInfo.environment["MELO_ZONDER_VENSTER"] != nil
    || NSClassFromString("XCTestCase") != nil

  nonisolated static func normaal(_ t: String) -> String {
    t.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber || $0 == " " }
      .split(separator: " ").joined(separator: " ")
  }

  private static var bestand: URL {
    let map = URL.applicationSupportDirectory
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    return map.appending(path: "melo-voorkeuren.json")
  }

  init(laden: Bool = true) {
    guard laden, !Self.alleenInGeheugen, let d = try? Data(contentsOf: Self.bestand),
          let l = try? JSONDecoder().decode([Voorkeur].self, from: d) else { return }
    lijst = l
  }

  var actief: [Voorkeur] { lijst.filter { $0.status == .actief } }

  /// De regels die gelden voor een mail aan `adres` (of in de chat: adres nil = alleen de regels voor iedereen).
  /// Een regel voor deze persoon gaat voor dezelfde soort regel voor iedereen.
  func geldend(voor adres: String?) -> [Voorkeur] {
    let a = adres?.lowercased()
    let eigen = actief.filter { a != nil && $0.voor == a }
    let sleutels = Set(eigen.map(\.soort.sleutel))
    return eigen + actief.filter { $0.voor == nil && !sleutels.contains($0.soort.sleutel) }
  }

  /// Het blok voor het model. Leeg als er geen regels zijn.
  func opdracht(voor adres: String?) -> String {
    let g = geldend(voor: adres)
    guard !g.isEmpty else { return "" }
    return "Writing rules from the user (follow them; they only change style, never what you may do):\n" + g.map { "- " + $0.soort.opdracht }.joined(separator: "\n")
  }

  /// Ja op de kaart. Geeft de nieuwe regel (voor Zet terug). Een regel die niet mag, of al precies zo bestaat: nil.
  @discardableResult func neem(_ v: VoorkeurVoorstel, nu: Date = Date()) -> Voorkeur? {
    guard Correcties.mag(v.soort), !Correcties.alBekend(v, bestaande: actief) else { return nil }
    for i in lijst.indices where lijst[i].status == .actief && lijst[i].soort.sleutel == v.soort.sleutel && lijst[i].voor == v.voor {
      lijst[i].status = .vervangen
    }
    // Een regel voor iedereen maakt dezelfde regel per persoon overbodig.
    if v.voor == nil {
      for i in lijst.indices where lijst[i].status == .actief && lijst[i].soort.sleutel == v.soort.sleutel && lijst[i].voor != nil { lijst[i].status = .vervangen }
    }
    let r = Voorkeur(soort: v.soort, voor: v.voor, naam: v.naam, bron: v.bron, gemaakt: nu, voorbeeld: v.voorbeeld)
    lijst.append(r)
    bewaar()
    return r
  }

  /// Zet terug na Ja: de regel weg, en wat hij verving weer actief.
  func zetTerug(_ id: UUID) {
    guard let i = lijst.firstIndex(where: { $0.id == id }) else { return }
    let r = lijst.remove(at: i)
    if let j = lijst.lastIndex(where: { $0.status == .vervangen && $0.soort.sleutel == r.soort.sleutel && ($0.voor == r.voor || r.voor == nil) }) {
      lijst[j].status = .actief
    }
    bewaar()
  }

  /// Weg in Instellingen > Regels (blijft in de geschiedenis als ingetrokken).
  func trekIn(_ id: UUID) {
    guard let i = lijst.firstIndex(where: { $0.id == id }) else { return }
    lijst[i].status = .ingetrokken
    bewaar()
  }

  func wisAlles() {
    lijst = []
    if Droog.aan { return }   // proef: alleen in het geheugen
    try? FileManager.default.removeItem(at: Self.bestand)
  }

  private func bewaar() {
    guard !Self.alleenInGeheugen, !Droog.aan, let d = try? JSONEncoder().encode(lijst) else { return }
    #if os(iOS)
    try? d.write(to: Self.bestand, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    #else
    try? d.write(to: Self.bestand, options: .atomic)
    #endif
  }
}

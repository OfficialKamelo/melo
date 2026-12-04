// Notities (13 nov 2026: "Notities: 'Zet dit in mijn notities', lijstjes", "Lokaal"). Het herkennen van een
// uitdrukkelijke notitie-opdracht en het schrijven van een Markdown-bestand, zonder model en zonder iets van de app: alleen
// Foundation, zodat de toets (toets-zes.swift) en Melo voor Mac (zelfde bestand) het kunnen gebruiken. Waar het heen gaat
// (Melo-map, eigen map zoals Obsidian, of Apple Notities via een opdracht) staat in App/Notities.swift.
//
// Streng: alleen met het woord notitie/notities/note/Notiz (of "schrijf op dat …"). "Zet melk op mijn lijstje boodschappen" is
// een lijst in Herinneringen, geen notitie. "Wat is een notitie" en "hoe maak ik notities in Word" zijn gewone vragen.
import Foundation

/// Wat Melo bewaarde: voor de kaart onder het antwoord (App/Notities.swift).
struct NotitieKaartGegevens: Equatable, Sendable {
  var titel: String
  var waar: String
  /// Het bestand dat Melo net maakte (alleen dan Ongedaan maken). Nil bij toevoegen of bij een opdracht.
  var nieuwBestand: URL?
  /// De maat bij het maken: Ongedaan maken alleen als het bestand sindsdien niet veranderde.
  var maat: Int? = nil
}

enum NotitieOpdracht {
  struct Verzoek: Equatable, Sendable {
    /// Naar welke notitie (toevoegen), of nil: een nieuwe notitie.
    var titel: String?
    /// Wat erin moet. Nil: "dit" of "dat", het laatste antwoord van Melo.
    var tekst: String?
    var toevoegen: Bool { titel != nil }
  }

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  /// "Melo, kun je …", "please …", "kannst du …" vooraan.
  private static let voor = #"^\s*(?:melo[,:]?\s+)?(?:(?:kun|kan|wil|zou)\s+je\s+|(?:can|could|would)\s+you\s+|please\s+|(?:kannst|könntest)\s+du\s+|bitte\s+)?"#
  private static let bez = #"(?:mijn|m'n|de|my|the|meine|meinen|meiner|die|den)"#
  private static let werkwoord = #"(?:zet|schrijf|bewaar|voeg|sla|put|save|add|write|füge|fuege|schreib|schreibe|speicher|speichere|pack|leg)"#
  private static let ditDat: Set<String> = ["dit", "dat", "this", "that", "it", "das", "dies", "dieses", "het", "deze"]

  /// "zet X in mijn notitie Boodschappen", "voeg X toe aan mijn notitie Y", "add X to my note Y", "füge X zu meiner Notiz Y hinzu".
  private static let inNotitie = rx(voor + werkwoord + #"\s+(.+?)\s+(?:toe\s+)?(?:in|bij|aan|to|into|zu|op)\s+"# + bez + #"\s+(?:notitie|note|notiz)\s+["“”'‘’„]?(.+?)["“”'‘’]?(?:\s+(?:toe|hinzu|zetten|bij))?\s*[.!]?\s*$"#)
  /// "zet dit in mijn notities", "zet melk en brood in mijn notities", "save this to my notes", "speichere das in meinen Notizen".
  private static let inNotities = rx(voor + werkwoord + #"\s+(.+?)\s+(?:op\s+)?(?:in|bij|to|into|zu|op)\s+"# + bez + #"\s+(?:notities|notes|notizen)(?:\s+(?:zetten|toe|hinzu|bewaren|speichern|ab))?\s*[.!]?\s*$"#)
  /// "kun je dit in mijn notities zetten", "kannst du das in meinen Notizen speichern".
  private static let omgekeerd = rx(voor + #"(dit|dat|this|das|dies|deze tekst)\s+(?:in|bij|to)\s+"# + bez + #"\s+(?:notities|notes|notizen)\s+(?:zetten|bewaren|opslaan|speichern|ablegen|save)\s*[.!?]?\s*$"#)
  /// "notitie: X", "note: X", "Notiz: X", "noteer: X", "notiere: X", "nieuwe notitie: X".
  private static let dubbelePunt = rx(voor + #"(?:nieuwe\s+|new\s+|neue\s+)?(?:notitie|note|notiz|noteer|notiere|note down)\s*:\s*(.+)$"#)
  /// "maak een notitie dat X", "maak een notitie: X", "make a note that X", "mach eine Notiz, dass X". Niet "schrijf een notitie
  /// over fotosynthese": dat is een vraag om iets te schrijven (review 13 nov).
  private static let maakNotitie = rx(voor + #"(?:maak|make|mach|mache|erstelle)\s+(?:een|a|eine)\s+(?:notitie|note|notiz)\s*(?::|,?\s*(?:dat|that|dass))\s*(.+)$"#)
  /// "schrijf op dat X", "write down that X", "schreib auf, dass X".
  private static let schrijfOp = rx(voor + #"(?:schrijf\s+op|write\s+down|schreib(?:e)?\s+auf)\s*,?\s*(?:dat|that|dass)\s+(.+)$"#)

  /// "Note: I'm vegetarian. Suggest a dinner for tonight": na de dubbele punt een opdracht aan Melo, geen notitie.
  private static let opdrachtAanMelo = rx(#"[.!]\s+(?:suggest|give|tell|write|make|help|bedenk|geef|vertel|schrijf|maak|help|stel voor|schlag|gib|sag|schreib|mach|hilf)\b"#)
  static func vraagtIets(_ t: String) -> Bool { opdrachtAanMelo.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  static func verzoek(_ vraag: String) -> Verzoek? {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.count <= 4000 else { return nil }
    func groep(_ r: NSRegularExpression, _ i: Int) -> String? {
      guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), m.range(at: i).location != NSNotFound, let b = Range(m.range(at: i), in: t) else { return nil }
      return String(t[b]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    func inhoud(_ s: String) -> String? {
      let x = s.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”'‘’„")))
      return ditDat.contains(x.lowercased()) || x.isEmpty ? nil : x
    }
    if let x = groep(inNotitie, 1), let titel = groep(inNotitie, 2), !titel.isEmpty { return Verzoek(titel: titel, tekst: inhoud(x)) }
    if let x = groep(inNotities, 1) { return Verzoek(titel: nil, tekst: inhoud(x)) }
    if groep(omgekeerd, 1) != nil { return Verzoek(titel: nil, tekst: nil) }
    // "Note: my flight is at 9, when should I leave?" is een vraag, geen notitie (review 13 nov): na de dubbele punt geen "?" aan het eind.
    if let x = groep(dubbelePunt, 1), let i = inhoud(x), !i.contains("?"), !vraagtIets(i) { return Verzoek(titel: nil, tekst: i) }
    for r in [maakNotitie, schrijfOp] { if let x = groep(r, 1), let i = inhoud(x) { return Verzoek(titel: nil, tekst: i) } }
    return nil
  }

  // MARK: Markdown

  /// Een titel voor een nieuwe notitie: de eerste regel, hooguit zes woorden, zonder Markdown-tekens.
  static func titel(uit tekst: String) -> String {
    let regel = tekst.split(whereSeparator: \.isNewline).first.map(String.init) ?? tekst
    let schoon = regel.replacingOccurrences(of: #"^[#>\-\*\s]+|\*\*|__|`"#, with: "", options: .regularExpression)
    let woorden = schoon.split(separator: " ").prefix(6).joined(separator: " ")
    return woorden.trimmingCharacters(in: CharacterSet(charactersIn: ".,:;!? "))
  }

  /// "Boodschappen.md": de naam zoals Obsidian hem toont. Geen / \ : * ? " < > | # ^ [ ] (Obsidian en Bestanden weigeren ze),
  /// geen punt vooraan (verborgen bestand), hooguit 80 tekens.
  static func bestandsnaam(_ titel: String) -> String {
    var t = titel.replacingOccurrences(of: #"[\/\\:\*\?"<>\|#\^\[\]\x00-\x1F]"#, with: " ", options: .regularExpression)
    t = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
    if t.count > 80 { t = String(t.prefix(80)).trimmingCharacters(in: .whitespaces) }
    if t.isEmpty { t = "Notitie" }
    return t + ".md"
  }

  /// Een nieuwe notitie: front matter (gemaakt, tag melo), een kop en de tekst.
  static func nieuw(titel: String, tekst: String, datum: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm"
    return "---\ncreated: \(f.string(from: datum))\ntags:\n  - melo\n---\n\n# \(titel)\n\n\(tekst.trimmingCharacters(in: .whitespacesAndNewlines))\n"
  }

  /// Wat erbij komt: één regel als punt ("- melk"), meer regels als eigen alinea. Altijd op een nieuwe regel.
  static func toevoeging(_ tekst: String, bestaand: String) -> String {
    let x = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    let begin = bestaand.isEmpty || bestaand.hasSuffix("\n") ? "" : "\n"
    if x.contains("\n") { return begin + "\n" + x + "\n" }
    let lijst = bestaand.split(whereSeparator: \.isNewline).last.map { $0.hasPrefix("- ") } ?? false
    return begin + (lijst ? "" : "\n") + "- " + x + "\n"
  }

  // MARK: schrijven (in een map die de aanroeper kiest: in de toets een tijdelijke map)

  /// Een bestaande notitie met deze titel: "Titel.md" of "JJJJ-MM-DD Titel.md" (de Melo-map), hoofdletters maken niet uit.
  /// De nieuwste als er meer zijn.
  static func vind(_ titel: String, in map: URL) -> URL? {
    let doel = bestandsnaam(titel).lowercased()
    let fm = FileManager.default
    let lijst = (try? fm.contentsOfDirectory(at: map, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
    return lijst.filter { u in
      let n = u.lastPathComponent.lowercased()
      return n == doel || n.range(of: #"^\d{4}-\d{2}-\d{2} "#, options: .regularExpression).map { String(n[$0.upperBound...]) == doel } == true
    }.max { a, b in
      let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
      let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
      return da < db
    }
  }

  /// Een pad dat nog niet bestaat: "Titel.md", anders "Titel 2.md", …
  static func vrij(_ map: URL, _ naam: String) -> URL {
    let fm = FileManager.default
    var u = map.appending(path: naam)
    let basis = (naam as NSString).deletingPathExtension, e = (naam as NSString).pathExtension
    var n = 2
    while fm.fileExists(atPath: u.path) { u = map.appending(path: basis + " \(n)." + e); n += 1 }
    return u
  }

  /// Schrijft een nieuw bestand. Overschrijft nooit.
  @discardableResult static func schrijfNieuw(in map: URL, naam: String, titel: String, tekst: String, datum: Date) throws -> URL {
    if Droog.nep { return Droog.map.appending(path: naam) }
    try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    let u = vrij(map, naam)
    try Data(nieuw(titel: titel, tekst: tekst, datum: datum).utf8).write(to: u, options: .withoutOverwriting)
    Droog.noteer(.bestand, u.path)   // proef (-opruimen, 14 nov): na het gesprek weer weg
    return u
  }

  /// Voegt toe aan het bestand (alleen achteraan, nooit iets weg).
  static func voegToe(aan u: URL, tekst: String) throws {
    if Droog.nep { return }
    Droog.bewaarOrigineel(u.path)   // proef (-opruimen, 14 nov): de notitie krijgt na het gesprek haar oude inhoud terug
    let bestaand = (try? String(contentsOf: u, encoding: .utf8)) ?? ""
    let h = try FileHandle(forWritingTo: u)
    defer { try? h.close() }
    try h.seekToEnd()
    try h.write(contentsOf: Data(toevoeging(tekst, bestaand: bestaand).utf8))
  }
}

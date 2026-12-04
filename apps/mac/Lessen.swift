// Mac (14 nov 2026, zoals de iPhone; App/Lessen.swift in melo-ios, met gewone JSON in plaats van Opslag).
// Leren van fouten, op het apparaat (31 okt 2026: "zorg ervoor dat dit model leert van zijn eigen fouten. op iemand
// telefoon"). Bijtrainen kan hier niet: het model van Apple laat zich niet trainen, en Gemma trainen is te zwaar voor een
// iPhone. Wel: bij 👎 onthoudt Melo de vraag, het foute antwoord en (als je het invult) wat het had moeten zijn. Bij een
// vergelijkbare vraag gaat die les mee naar het model. Alles in één bestand op deze iPhone (versleuteld, niet in iCloud).
import Foundation

@MainActor final class Lessen: ObservableObject {
  static let gedeeld = Lessen()
  struct Les: Codable, Equatable {
    var vraag: String
    var fout: String
    var goed: String
    var op: Date
  }
  @Published private(set) var lijst: [Les] = []
  /// Zoveel lessen blijven bewaard; de oudste vallen eraf.
  static let maximum = 200

  private static let bestand: URL = {
    let map = URL.applicationSupportDirectory
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    return map.appending(path: "melo-lessen.json")
  }()

  private init() {
    if let d = try? Data(contentsOf: Self.bestand), let l = try? JSONDecoder().decode([Les].self, from: d) { lijst = l }
  }
  /// Op de Mac geen bestandsbeveiliging per slot: gewoon lezen en schrijven.
  @discardableResult func herlaadAlsNodig() -> Bool { true }
  private func bewaar() {
    if let d = try? JSONEncoder().encode(lijst) { try? d.write(to: Self.bestand, options: .atomic) }
  }

  /// 👎 met (eventueel) de goede versie. Hetzelfde foute antwoord nog eens: de les wordt bijgewerkt.
  func onthoud(vraag: String, fout: String, goed: String = "") {
    guard herlaadAlsNodig() else { return }
    let v = vraag.trimmingCharacters(in: .whitespacesAndNewlines), f = String(fout.prefix(600)), g = goed.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !v.isEmpty else { return }
    lijst.removeAll { $0.fout == f }
    lijst.append(Les(vraag: String(v.prefix(400)), fout: f, goed: String(g.prefix(600)), op: Date()))
    if lijst.count > Self.maximum { lijst.removeFirst(lijst.count - Self.maximum) }
    bewaar()
  }

  /// Het duimpje weer weg: de les ook.
  func vergeet(fout: String) {
    guard herlaadAlsNodig() else { return }
    let f = String(fout.prefix(600))
    guard lijst.contains(where: { $0.fout == f }) else { return }
    lijst.removeAll { $0.fout == f }
    bewaar()
  }

  /// Gegevens wissen (GegevensWissen.swift).
  func wisAlles() {
    lijst = []
    try? FileManager.default.removeItem(at: Self.bestand)
  }

  /// De les(sen) voor een vraag die lijkt op een eerdere vraag met een fout antwoord, als aanwijzing voor het model; of nil.
  func les(voor vraag: String) -> String? {
    let w = Self.woorden(vraag)
    guard w.count >= 2 else { return nil }
    let passend = lijst.reversed().filter { Self.lijkt(w, Self.woorden($0.vraag)) }.prefix(2)
    guard !passend.isEmpty else { return nil }
    return passend.map { l in
      let fout = String(l.fout.replacingOccurrences(of: "\n", with: " ").prefix(220))
      return l.goed.isEmpty
        ? L("(Les van de gebruiker: op een vergelijkbare vraag («\(l.vraag)») gaf je eerder een fout antwoord: «\(fout)». Geef dat niet nog eens; zeg eerlijk wat je niet zeker weet.)",
            "(Lesson from the user: to a similar question («\(l.vraag)») you earlier gave a wrong answer: «\(fout)». Don't give it again; say honestly what you're not sure of.)",
            "(Lektion vom Nutzer: Auf eine ähnliche Frage («\(l.vraag)») hast du früher falsch geantwortet: «\(fout)». Gib diese Antwort nicht noch einmal; sag ehrlich, was du nicht sicher weißt.)")
        : L("(Les van de gebruiker: op een vergelijkbare vraag («\(l.vraag)») was je antwoord fout. Wat klopt volgens de gebruiker: «\(l.goed)». Gebruik dit.)",
            "(Lesson from the user: to a similar question («\(l.vraag)») your answer was wrong. What's right, according to the user: «\(l.goed)». Use this.)",
            "(Lektion vom Nutzer: Auf eine ähnliche Frage («\(l.vraag)») war deine Antwort falsch. Was laut Nutzer stimmt: «\(l.goed)». Nutze das.)")
    }.joined(separator: "\n")
  }

  // MARK: lijkt deze vraag op die?

  nonisolated static let stopwoorden: Set<String> = ["de", "het", "een", "en", "of", "is", "ik", "je", "jij", "mijn", "wat", "hoe", "waar", "wanneer", "van", "in", "op",
    "aan", "met", "voor", "dat", "dit", "die", "er", "te", "om", "kan", "moet", "heb", "ben", "zijn", "the", "a", "an", "and", "or", "to", "of", "for",
    "my", "what", "how", "where", "when", "is", "are", "can", "do", "der", "die", "das", "und", "ich", "mein", "wie", "was", "wo", "ist"]
  nonisolated static func woorden(_ t: String) -> Set<String> {
    Set(t.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 3 && !stopwoorden.contains($0) })
  }
  /// Minstens twee inhoudswoorden samen, en de helft van de kortste vraag.
  nonisolated static func lijkt(_ a: Set<String>, _ b: Set<String>) -> Bool {
    let samen = a.intersection(b).count
    return samen >= 2 && Double(samen) >= 0.5 * Double(min(a.count, b.count))
  }
}

/// Soepel lezen (D-02): een les uit een oudere of nieuwere bouw zonder `goed` of `op` blijft staan.
extension Lessen.Les {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    vraag = try c.decode(String.self, forKey: .vraag)
    fout = try c.decode(String.self, forKey: .fout)
    goed = (try? c.decodeIfPresent(String.self, forKey: .goed)) ?? ""; op = (try? c.decodeIfPresent(Date.self, forKey: .op)) ?? Date()
  }
}

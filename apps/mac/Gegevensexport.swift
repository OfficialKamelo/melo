// Download je gegevens (28 nov 2026, Muse-functies stap 13). Eén zip met alles wat Melo van jou bewaart: Over jou, je gesprekken,
// taken, doelen, artefacten en de geschiedenis van je goedkeuringen. Pas ontsleuteld op het moment dat jij een plek kiest
// (NSSavePanel), en alleen daar; geen kopie in een tijdelijke map. Leesbaar zonder Melo: Markdown en JSON, met een LEESMIJ.
// Zip zonder compressie (Bestanden.zip, niets van buiten). Alleen Foundation.
import Foundation

enum Gegevensexport {
  struct Gesprek { var titel: String; var datum: Date; var berichten: [(ik: Bool, tekst: String)] }
  struct Stuk { var titel: String; var tekst: String; var datum: Date }

  /// Een veilige bestandsnaam: geen / : \ en hooguit 60 tekens.
  static func naam(_ t: String, standaard: String = "zonder titel") -> String {
    let s = t.components(separatedBy: CharacterSet(charactersIn: "/\\:*?\"<>|\n\r\t")).joined(separator: " ")
      .trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "."))
    return String((s.isEmpty ? standaard : s).prefix(60))
  }
  static func datum(_ d: Date) -> String { d.formatted(.iso8601.year().month().day()) }

  static func bestanden(jouwNaam: String, overJou: String, feiten: [String], gesprekken: [Gesprek], taken: [(titel: String, wanneer: String)],
                        doelen: [Doel], artefacten: [Stuk], beslissingen: [Beslissing], nu: Date = Date()) -> [(String, Data)] {
    var uit: [(String, Data)] = []
    func tekst(_ pad: String, _ s: String) { uit.append((pad, Data(s.utf8))) }
    tekst("LEESMIJ.txt", L("""
      Je gegevens uit Melo, \(datum(nu)).
      Over jou.md: wat je zelf schreef en wat Melo onthield.
      Gesprekken/: elk gesprek als Markdown.
      Taken.md, Doelen.json, Artefacten/, Goedkeuringen.json.
      Dit bestand is niet versleuteld. Bewaar het op een plek die alleen jij kunt openen.
      """, """
      Your data from Melo, \(datum(nu)).
      About you.md, Chats/, Tasks.md, Goals.json, Artifacts/, Approvals.json.
      This file is not encrypted. Keep it somewhere only you can open.
      """))
    var oj = "# " + L("Over jou", "About you") + "\n\n"
    if !jouwNaam.isEmpty { oj += L("Naam: ", "Name: ") + jouwNaam + "\n\n" }
    if !overJou.isEmpty { oj += overJou + "\n\n" }
    if !feiten.isEmpty { oj += "## " + L("Wat Melo onthield", "What Melo remembered") + "\n\n" + feiten.map { "- " + $0 }.joined(separator: "\n") + "\n" }
    tekst(L("Over jou.md", "About you.md"), oj)
    var gezien: [String: Int] = [:]
    for g in gesprekken where !g.berichten.isEmpty {
      var n = datum(g.datum) + " " + Self.naam(g.titel)
      gezien[n, default: 0] += 1
      if gezien[n]! > 1 { n += " \(gezien[n]!)" }
      let s = "# \(g.titel)\n\n" + g.berichten.map { ($0.ik ? "**" + L("Jij", "You") + ":** " : "**Melo:** ") + $0.tekst }.joined(separator: "\n\n") + "\n"
      tekst(L("Gesprekken/", "Chats/") + n + ".md", s)
    }
    if !taken.isEmpty { tekst(L("Taken.md", "Tasks.md"), "# " + L("Taken", "Tasks") + "\n\n" + taken.map { "- \($0.titel) (\($0.wanneer))" }.joined(separator: "\n") + "\n") }
    let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]; enc.dateEncodingStrategy = .iso8601
    if !doelen.isEmpty, let d = try? enc.encode(doelen) { uit.append((L("Doelen.json", "Goals.json"), d)) }
    for (i, a) in artefacten.enumerated() { tekst(L("Artefacten/", "Artifacts/") + "\(datum(a.datum)) \(Self.naam(a.titel)) \(i + 1).md", a.tekst + "\n") }
    if !beslissingen.isEmpty, let d = try? enc.encode(beslissingen) { uit.append((L("Goedkeuringen.json", "Approvals.json"), d)) }
    return uit
  }
}

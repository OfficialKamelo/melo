// Meet de inhoud van Melo's antwoorden op adviesvragen (22 okt 2026: "dit moet echt beter", de inhoud), met de AI van
// Apple op deze Mac (hetzelfde model als de iPhone) en dezelfde weg als de app (Gesprek.stroom: MeloRegels.prompt + Kennis +
// Schrijfstijl, optiesApp, Kennis.nagekeken). Vragen en
// wat erin moet: KAMELO/tests/inhoud/vragen.json (één set voor Mac, iPhone en extensie). --zonder-kennis meet zonder de
// nagekeken kaartjes (de stand van vóór 22 okt). Per vraag: inhoud (elke regex), niets fouts, vorm (kopjes of punten en een
// vraag aan het eind). Gebruik: sh meet-inhoud.sh [--zonder-kennis] [--keer N]
import Foundation
import FoundationModels

struct Set_: Decodable { let vragen: [Vraag] }
struct Vraag: Decodable { let id: String; let vraag: String; let moet: [String]; let nietMag: [String]? }
struct NepAgenda: Tool {
  let name = "agenda"; let description = "Leest de agenda van de gebruiker voor de komende dagen."
  @Generable struct Arguments { @Guide(description: "Aantal dagen") var dagen: Int }
  func call(arguments: Arguments) async throws -> String { "Er staat niets in de agenda." }
}
struct NepPlan: Tool {
  let name = "plan"; let description = "Zet een afspraak of herinnering klaar in Agenda of Herinneringen; de gebruiker keurt hem eerst goed."
  @Generable struct Arguments { @Guide(description: "Wat") var titel: String; @Guide(description: "Dag in woorden") var dag: String }
  func call(arguments: Arguments) async throws -> String { "De gebruiker koos Niet nu." }
}
func past(_ p: String, _ t: String) -> Bool { (try? NSRegularExpression(pattern: p, options: [.caseInsensitive]))?.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
func vorm(_ a: String) -> Bool {
  let regels = a.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
  let punten = regels.filter { $0.hasPrefix("-") || $0.hasPrefix("*") || $0.hasPrefix("•") || $0.first?.isNumber == true }.count
  return (a.contains("**") || punten >= 2) && (regels.last?.contains("?") ?? false)
}

@main struct Meet {
  @MainActor static func main() async {
    setvbuf(stdout, nil, _IONBF, 0)
    var args = Array(CommandLine.arguments.dropFirst())
    let zonder = args.contains("--zonder-kennis"); args.removeAll { $0 == "--zonder-kennis" }
    let keer = args.firstIndex(of: "--keer").flatMap { Int(args[$0 + 1]) } ?? 1
    let kamelo = URL(fileURLWithPath: "../..")
    Kennis.bestand = zonder ? nil : kamelo.appendingPathComponent("chat/kennis.js")
    let set = try! JSONDecoder().decode(Set_.self, from: Data(contentsOf: kamelo.appendingPathComponent("tests/inhoud/vragen.json")))
    var heel = 0, groepen = 0, groepenMax = 0, vormGoed = 0, totaal = 0, rapport: [String] = []
    for v in set.vragen {
      for _ in 0..<keer {
        let s = LanguageModelSession(tools: [NepAgenda(), NepPlan(), RekenTool()],
                                     instructions: MeloRegels.metKunnen(Rekenen.instructies(MeloRegels.instructiesApp), plannen: true, mail: false))
        var a = (try? await s.respond(to: Beeld.taalVooraf(v.vraag, app: MeloTaal.nu.rawValue) + MeloRegels.prompt(v.vraag) + Kennis.hint(v.vraag, app: MeloTaal.nu.rawValue) + Schrijfstijl.aanwijzing(v.vraag), options: MeloRegels.optiesApp).content) ?? "FOUT"
        a = Kennis.nagekeken(Schrijfstijl.zonderEcho(MeloRegels.naCheck(a, app: true)), vraag: v.vraag, taal: MeloTaal.nu.rawValue)
        let mist = v.moet.filter { !past($0, a) }, fout = (v.nietMag ?? []).filter { past($0, a) }
        totaal += 1; groepenMax += v.moet.count; groepen += v.moet.count - mist.count
        let vg = vorm(a); if vg { vormGoed += 1 }
        let ok = mist.isEmpty && fout.isEmpty
        if ok { heel += 1 }
        let r = "\(ok ? "✓" : "✗") \(v.id) inhoud \(v.moet.count - mist.count)/\(v.moet.count)\(fout.isEmpty ? "" : " · FOUT: " + fout.joined(separator: ", "))\(mist.isEmpty ? "" : " · mist: " + mist.joined(separator: " | ")) · vorm \(vg ? "✓" : "✗") · \(a.split(whereSeparator: \.isWhitespace).count) woorden\n    \(a.replacingOccurrences(of: "\n", with: " ⏎ ").prefix(420))"
        print(r); rapport.append(r)
      }
    }
    let kop = "Inhoudtoets Melo voor iPhone\(zonder ? " ZONDER kennis" : "") · \(Date().formatted(date: .numeric, time: .shortened)) · \(heel)/\(totaal) helemaal goed · inhoudspunten \(groepen)/\(groepenMax) · vorm \(vormGoed)/\(totaal)"
    print("\n" + kop)
    try? ([kop, ""] + rapport).joined(separator: "\n").write(to: URL(fileURLWithPath: "inhoudtoets/uitslag\(zonder ? "-zonder-kennis" : "").txt"), atomically: true, encoding: .utf8)
  }
}

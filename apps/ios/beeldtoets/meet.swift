// Meet hoe goed Melo voor iPhone afbeeldingen leest, met de AI van Apple op deze Mac (hetzelfde model als op de iPhone en
// in de simulator): elke afbeelding uit de toetsset (maak.swift, gelijk aan melo-mac) met haar vraag, via dezelfde weg als
// de app: Beeld.lees → Beeld.voorModel → MeloRegels.prompt + bijlage (Gesprek.stroom), met de instructies en tools van
// Chat.hulpmiddelenToepassen (agenda en plan nagebootst). Per afbeelding ✓ of ✗ met de reden.
// Gebruik: sh meet-beelden.sh [--keer N] [--alleen id,id]
import Foundation
import FoundationModels


struct Toetsset: Decodable { let altijdVerboden: [String]; let vragen: [Vraag] }
struct Vraag: Decodable { let id: String; let vraag: String; let moet: [String]; let nietMag: [String]? }

struct NepAgenda: Tool {
  let name = "agenda"
  let description = "Leest de agenda van de gebruiker voor de komende dagen."
  @Generable struct Arguments { @Guide(description: "Aantal dagen") var dagen: Int }
  func call(arguments: Arguments) async throws -> String { "Er staat niets in de agenda." }
}
struct NepPlan: Tool {
  let name = "plan"
  let description = "Zet een afspraak of herinnering klaar in Agenda of Herinneringen; de gebruiker keurt hem eerst goed."
  @Generable struct Arguments { @Guide(description: "Wat") var titel: String; @Guide(description: "Dag in woorden") var dag: String }
  func call(arguments: Arguments) async throws -> String { "De gebruiker koos Niet nu." }
}

func past(_ patroon: String, _ t: String) -> Bool {
  (try? NSRegularExpression(pattern: patroon, options: [.caseInsensitive]))?.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
}

@main struct Meet {
  @MainActor static func main() async {
    setvbuf(stdout, nil, _IONBF, 0)
    var args = Array(CommandLine.arguments.dropFirst())
    func optie(_ n: String) -> String? { guard let i = args.firstIndex(of: n), i + 1 < args.count else { return nil }; defer { args.removeSubrange(i...(i + 1)) }; return args[i + 1] }
    let keer = Int(optie("--keer") ?? "1") ?? 1
    let alleen = Set((optie("--alleen") ?? "").split(separator: ",").map(String.init))
    let map = URL(fileURLWithPath: args.first ?? ".toets/beelden")
    let set = try! JSONDecoder().decode(Toetsset.self, from: Data(contentsOf: URL(fileURLWithPath: "beeldtoets/vragen.json")))
    var goed = 0, totaal = 0, rapport: [String] = []
    for v in set.vragen where alleen.isEmpty || alleen.contains(v.id) {
      guard let data = try? Data(contentsOf: map.appendingPathComponent(v.id + ".png")) else { print("? \(v.id): geen afbeelding"); continue }
      let lezing = await Beeld.lees(data)
      var keerGoed = 0, laatste = "", reden = ""
      for _ in 0..<keer {
        let s = LanguageModelSession(tools: [NepAgenda(), NepPlan(), RekenTool()],
                                     instructions: MeloRegels.metKunnen(Rekenen.instructies(MeloRegels.instructiesApp), plannen: true, mail: false))
        let bijlage = Beeld.voorModel(lezing, vraag: v.vraag)
        let a: String
        // Zoals de app: weigert de AI (guardrail), dan eerlijk de tekst die de app las (Beeld.bijWeigering), herkenbaar gemarkeerd.
        func weigering(_ e: Error) -> String {
          guard Beeld.isWeigering(e), let w = Beeld.bijWeigering(bijlage: bijlage, vraag: v.vraag) else { return "FOUT \(e)" }
          return "[weigering, tekst getoond] " + w
        }
        // Zoals de app (Gesprek.stel): bij een losse fout van het model (geen weigering) één keer opnieuw met een verse sessie.
        func vraag(_ s: LanguageModelSession) async throws -> String { try await s.respond(to: Beeld.taalVooraf(v.vraag, app: MeloTaal.nu.rawValue) + MeloRegels.prompt(v.vraag) + "\n\n" + bijlage, options: MeloRegels.opties).content }
        do { a = MeloRegels.naCheck(try await vraag(s), app: true) }
        catch where !Beeld.isWeigering(error) {
          let s2 = LanguageModelSession(tools: [NepAgenda(), NepPlan(), RekenTool()], instructions: MeloRegels.metKunnen(Rekenen.instructies(MeloRegels.instructiesApp), plannen: true, mail: false))
          do { a = MeloRegels.naCheck(try await vraag(s2), app: true) } catch { a = weigering(error) }
        }
        catch { a = weigering(error) }
        let mist = v.moet.filter { !past($0, a) }
        let fout = (set.altijdVerboden + (v.nietMag ?? [])).filter { past($0, a) }
        if mist.isEmpty && fout.isEmpty { keerGoed += 1 } else { reden = (mist.map { "mist \($0)" } + fout.map { "niet: \($0)" }).joined(separator: "; ") }
        laatste = a
      }
      totaal += 1
      let ok = keerGoed == keer
      if ok { goed += 1 }
      let regel = "\(ok ? "✓" : "✗") \(v.id) \(keer > 1 ? "\(keerGoed)/\(keer) " : "")\(ok ? "" : "· " + reden)\n    V: \(v.vraag)\n    gelezen: \(lezing.tekst.replacingOccurrences(of: "\n", with: " ⏎ ").prefix(160))\(lezing.dingen.isEmpty ? "" : " · dingen: " + lezing.dingen.joined(separator: ", "))\n    A: \(laatste.replacingOccurrences(of: "\n", with: " ⏎ ").prefix(300))"
      print(regel); rapport.append(regel)
    }
    let kop = "Beeldtoets Melo voor iPhone · \(Date().formatted(date: .numeric, time: .shortened)) · \(goed)/\(totaal) goed\(keer > 1 ? " (elk \(keer) keer)" : "")"
    print("\n" + kop)
    try? ([kop, ""] + rapport).joined(separator: "\n").write(to: URL(fileURLWithPath: "beeldtoets/uitslag.txt"), atomically: true, encoding: .utf8)
  }
}

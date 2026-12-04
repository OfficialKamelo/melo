// Toets voor GemmaRij (Gemma.swift, 31 okt): twee antwoorden van Gemma tegelijk, zoals Over jou ná een antwoord naast de
// volgende vraag of ⌃⌥M. Melo voor Mac viel daarbij in Metal (crashrapport 27 okt, EXC_BAD_ACCESS in SliceUpdate).
//   sh gemma-toets.sh tegelijk              via GemmaSessie (met de rij): moet heel blijven, elk antwoord met tekst
//   ZONDER_RIJ=1 sh gemma-toets.sh tegelijk  rechtstreeks op ChatSession, zonder rij: laat zien wat er misging
import Foundation
import MLXLMCommon

@main struct Toets {
  @MainActor static func main() async {
    await Gemma.voorToets()
    guard let c = Gemma.gedeeld.container else { print("Gemma niet geladen"); exit(2) }
    let rondes = Int(ProcessInfo.processInfo.environment["RONDES"] ?? "") ?? 5
    let zonderRij = ProcessInfo.processInfo.environment["ZONDER_RIJ"] != nil
    let vragen = ["Schrijf drie zinnen over de zee.", "Noem vijf groenten en waarom ze gezond zijn.", "Leg in vier zinnen uit hoe een trein remt."]
    var goed = 0
    for r in 1...rondes {
      let begin = Date()
      let antwoorden = await withTaskGroup(of: String.self) { groep in
        for v in vragen {
          groep.addTask {
            if zonderRij {
              // Zoals de app: streamen.
              let s = ChatSession(c, instructions: "Antwoord kort in het Nederlands.", generateParameters: GenerateParameters(maxTokens: 120, temperature: 0.4))
              var tot = ""
              do { for try await stuk in s.streamResponse(to: v) { tot += stuk } } catch { return "" }
              return tot
            }
            return (try? await GemmaSessie(c, instructies: "Antwoord kort in het Nederlands.").antwoord(v, maxTokens: 120, temperatuur: 0.4)) ?? ""
          }
        }
        var uit: [String] = []
        for await a in groep { uit.append(a) }
        return uit
      }
      let ok = antwoorden.count == vragen.count && antwoorden.allSatisfy { $0.count > 20 }
      if ok { goed += 1 }
      print(String(format: "%@ ronde %d in %.1f s: %@", ok ? "✓" : "✗", r, Date().timeIntervalSince(begin),
                   antwoorden.map { String($0.prefix(50)).replacingOccurrences(of: "\n", with: " ") }.joined(separator: " | ")))
    }
    print("\(goed)/\(rondes) rondes heel, elk antwoord met tekst\(zonderRij ? " (zonder rij)" : "")")
    // Gestopt terwijl het in de rij wachtte: niet alsnog uitrekenen (31 okt). A loopt, B wordt meteen gestopt, C moet komen.
    var stopGoed = true
    if !zonderRij {
      func vraag(_ v: String) -> Task<String, Never> { Task { (try? await GemmaSessie(c, instructies: "Antwoord kort in het Nederlands.").antwoord(v, maxTokens: 120, temperatuur: 0.4)) ?? "" } }
      let begin = Date()
      let a = vraag(vragen[0]); try? await Task.sleep(for: .milliseconds(30))
      let b = vraag(vragen[1]); try? await Task.sleep(for: .milliseconds(30))
      let d = vraag(vragen[2]); b.cancel()
      let (ta, tb, td) = (await a.value, await b.value, await d.value)
      stopGoed = ta.count > 20 && tb.isEmpty && td.count > 20
      print(String(format: "%@ stoppen in de rij: A %d tekens, B (gestopt) %d, C %d, samen %.1f s", stopGoed ? "✓" : "✗", ta.count, tb.count, td.count, Date().timeIntervalSince(begin)))
    }
    exit(goed == rondes && stopGoed ? 0 : 1)
  }
}

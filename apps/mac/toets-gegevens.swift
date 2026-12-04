// Toets voor Download je gegevens (Gegevensexport.swift, Muse-functies stap 13). Alles in het geheugen. sh toets-gegevens.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }
func L(_ nl: String, _ en: String) -> String { nl }
func L(_ nl: String, _ en: String, _ de: String) -> String { nl }

@main struct ToetsGegevens {
  static func main() {
    let nu = Date(timeIntervalSince1970: 1_795_000_000)
    let b = Gegevensexport.bestanden(jouwNaam: "Robin", overJou: "Ik woon in Amsterdam.", feiten: ["Dochter heet Noor"],
      gesprekken: [.init(titel: "Belasting / aangifte", datum: nu, berichten: [(true, "Wanneer?"), (false, "Vóór 1 mei.")]),
                   .init(titel: "Belasting / aangifte", datum: nu, berichten: [(true, "En uitstel?")]),
                   .init(titel: "Leeg", datum: nu, berichten: [])],
      taken: [(titel: "Je dag", wanneer: "Elke dag om 08:00")], doelen: [Doel(titel: "Hardlopen", categorie: .gezondheid)],
      artefacten: [.init(titel: "Brief: huur", tekst: "Beste verhuurder,", datum: nu)],
      beslissingen: [Beslissing(op: nu, kop: "3 mails naar Archief", uitkomst: .toegestaan)], nu: nu)
    let namen = b.map(\.0)
    check(namen.first == "LEESMIJ.txt", "eerst een LEESMIJ")
    check(namen.contains("Over jou.md") && String(data: b.first { $0.0 == "Over jou.md" }!.1, encoding: .utf8)!.contains("- Dochter heet Noor"), "Over jou met wat Melo onthield")
    let g = namen.filter { $0.hasPrefix("Gesprekken/") }
    check(g.count == 2, "twee gesprekken, de lege niet", "\(g)")
    check(g.allSatisfy { !$0.dropFirst("Gesprekken/".count).contains("/") }, "geen / in een bestandsnaam")
    check(Set(g).count == 2, "zelfde titel: eigen naam")
    check(String(data: b.first { $0.0 == g[0] }!.1, encoding: .utf8)!.contains("**Melo:** Vóór 1 mei."), "gesprek leesbaar als Markdown")
    check(namen.contains("Taken.md") && namen.contains("Doelen.json") && namen.contains("Goedkeuringen.json"), "taken, doelen, goedkeuringen")
    check(namen.contains { $0.hasPrefix("Artefacten/") && $0.hasSuffix(".md") }, "artefacten")
    // De zip zelf is Bestanden.zip (BestandenOffice.swift), dezelfde als voor Word en Excel; die bouwt deze toets niet mee.
    check(b.allSatisfy { !$0.1.isEmpty }, "geen lege bestanden")
    check(Gegevensexport.naam("a/b:c") == "a b c" && Gegevensexport.naam("   ") == "zonder titel", "veilige namen")
    let leeg = Gegevensexport.bestanden(jouwNaam: "", overJou: "", feiten: [], gesprekken: [], taken: [], doelen: [], artefacten: [], beslissingen: [])
    check(leeg.map(\.0) == ["LEESMIJ.txt", "Over jou.md"], "niets bewaard: alleen LEESMIJ en Over jou")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

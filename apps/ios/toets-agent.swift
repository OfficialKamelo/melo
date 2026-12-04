// Toets voor de pagina Agent (Agent.swift en Taakjournaal.recent, Muse-functies stap 9). Een eigen sqlite in een tijdelijke map.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

@main struct ToetsAgent {
  static func main() throws {
    let map = FileManager.default.temporaryDirectory.appendingPathComponent("toets-agent-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: map) }
    let j = try Taakjournaal(url: map.appendingPathComponent("taken.sqlite"))
    let nu = Date()
    try j.vraag("a", soort: "tafel", tekst: "Welke dag?", nu: nu.addingTimeInterval(-120))
    try j.vraag("b", soort: "mail", tekst: "Aan wie?", nu: nu.addingTimeInterval(-60))
    try j.naar("a", .geannuleerd, nu: nu)
    let recent = try j.recent()
    check(recent.map(\.id) == ["a", "b"], "recent: nieuwste eerst, ook klaar", recent.map(\.id).joined(separator: ","))
    check(try j.recent(1).count == 1, "limiet")
    let rijen = AgentRegels.activiteit(journaal: recent, taken: [(id: "x", titel: "Je dag", tijd: nu.addingTimeInterval(-90), tekst: "Taak aangenomen")])
    check(rijen.map(\.id) == ["j:a", "j:b", "t:x"], "journaal en taken door elkaar op tijd", rijen.map(\.id).joined(separator: ","))
    check(rijen[0].titel == "Tafel reserveren" && rijen[0].regel == "Geannuleerd", "toestand in gewone taal", rijen[0].regel)
    check(TaakToestand.allCases.allSatisfy { !AgentRegels.toestand($0).isEmpty && !AgentRegels.toestand($0).contains("_") }, "elke toestand een zin")
    check(AgentRegels.activiteit(journaal: [], taken: (0..<150).map { (id: "\($0)", titel: "t", tijd: nu, tekst: "") }).count == 100, "hooguit 100")

    let s = AgentRegels.sleutels(koppelingen: ["Outlook", "Dropbox"], logins: [(naam: "Ziggo", site: "ziggo.nl")], mcp: ["Notion"], denkplek: "Eigen Tinfoil")
    check(s.map(\.naam) == ["Dropbox", "Outlook", "Ziggo", "Notion", "Eigen Tinfoil"], "per soort, op naam", s.map(\.naam).joined(separator: ","))
    check(s.first { $0.naam == "Ziggo" }?.regel == "ziggo.nl", "website: alleen naam en site")
    check(AgentRegels.sleutels(koppelingen: [], logins: [], mcp: [], denkplek: nil).isEmpty, "geen sleutels: leeg")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

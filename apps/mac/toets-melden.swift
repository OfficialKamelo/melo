// Toets voor Probleem melden (Melden.swift, Muse-functies stap 14). Verstuurt niets. sh toets-melden.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }
func L(_ nl: String, _ en: String) -> String { nl }

@main struct ToetsMelden {
  static func main() {
    var m = Melding(onderwerp: .werktNiet, tekst: "  ", versie: "1.2 (99)", systeem: "macOS 27.3")
    check(m.probleem != nil, "lege melding kan niet weg")
    m.tekst = String(repeating: "x", count: 2001)
    check(m.probleem != nil, "te lang kan niet weg")
    m.tekst = "De knop Bekijk doet niets"
    check(m.probleem == nil, "gewone melding kan weg")
    check(m.ticket.hasPrefix("MEL-") && m.ticket.count == 10 && !m.ticket.contains("0") && !m.ticket.contains("O"), "meldingsnummer", m.ticket)
    check(Set((0..<200).map { _ in Melding.nieuwTicket() }).count == 200, "elk nummer anders")
    let j = try! JSONSerialization.jsonObject(with: m.json()) as! [String: Any]
    check(Set(j.keys) == ["ticket", "onderwerp", "tekst", "versie", "systeem"], "alleen deze velden, zonder afbeelding", j.keys.sorted().joined(separator: ","))
    check(m.voorbeeld().contains("\"tekst\" : \"De knop Bekijk doet niets\""), "voorbeeld = wat weggaat")
    m.scherm = Data(repeating: 7, count: 4096)
    let j2 = try! JSONSerialization.jsonObject(with: m.json()) as! [String: Any]
    check((j2["scherm"] as? String).flatMap { Data(base64Encoded: $0) }?.count == 4096, "met afbeelding: de afbeelding gaat mee")
    check(m.voorbeeld().contains("4 kB") && !m.voorbeeld().contains("BwcH"), "voorbeeld toont de grootte, niet de bytes")
    let r = m.verzoek()
    check(r.httpMethod == "POST" && r.url?.host() == "api.kamelo.eu" && r.value(forHTTPHeaderField: "User-Agent") == "Melo", "één POST naar api.kamelo.eu, geen naam")
    check(Melding.Onderwerp.allCases.map(\.naam) == ["Iets werkt niet", "Antwoord klopt niet", "Idee", "Anders"], "onderwerpen")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

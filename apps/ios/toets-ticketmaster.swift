// Toets voor Ticketmaster (17 nov 2026): de zoekvraag en het lezen van het antwoord (voorbeeld volgens de documentatie van de
// Discovery API v2). Zonder netwerk. Draaien: sh toets-ticketmaster.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct ToetsTicketmaster {
  static func main() {
    let d = try! Data(contentsOf: URL(fileURLWithPath: "Toets/ticketmaster-voorbeeld.json"))
    let e = Ticketmaster.lees(d)
    check(e.count == 2, "twee evenementen, het kapotte valt weg", "\(e.count)")
    check(e.first?.naam == "Dua Lipa" && e.first?.datum == "2026-12-05" && e.first?.tijd == "20:30", "naam, datum, tijd")
    check(e.first?.zaal == "Ziggo Dome" && e.first?.stad == "Amsterdam", "zaal en stad")
    check(e.first?.beeld?.absoluteString == "https://s1.ticketm.net/c.jpg", "breedste 16:9-beeld")
    check(e.first.flatMap(Ticketmaster.prijs) == "€ 45–89,50", "prijs", "\(String(describing: e.first.flatMap(Ticketmaster.prijs)))")
    check(Ticketmaster.stand(e[0]) == "Te koop" && Ticketmaster.stand(e[1]) == "Afgelast", "status in woorden")
    check(Ticketmaster.prijs(e[1]) == nil, "geen prijs bekend: geen prijs")
    check(Ticketmaster.lees(Data(#"{"page":{"totalElements":0}}"#.utf8)).isEmpty, "geen treffers: leeg")
    check(Ticketmaster.lees(Data("<html>fout</html>".utf8)).isEmpty, "geen JSON: leeg")
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "UTC")!
    let u = Ticketmaster.zoekURL(zoek: "Dua Lipa", van: k.date(from: DateComponents(year: 2026, month: 12, day: 1)), sleutel: "SLEUTEL")?.absoluteString ?? ""
    check(u.hasPrefix("https://app.ticketmaster.com/discovery/v2/events.json?") && u.contains("keyword=Dua%20Lipa") && u.contains("countryCode=NL")
          && u.contains("startDateTime=2026-12-01T00:00:00Z") && u.contains("apikey=SLEUTEL"), "zoekvraag", u)
    print("toets-ticketmaster: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

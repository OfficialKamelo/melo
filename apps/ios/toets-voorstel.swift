// Toets voor VoorstelRegels.botsing (App/Voorstellen.swift): sh toets-voorstel.sh. Zelfde gevallen als melo-mac.
import Foundation

@main struct Toets {
  static func main() {
    let k = Calendar.current, dag = k.startOfDay(for: Date())
    func t(_ u: Int, _ m: Int = 0) -> Date { k.date(bySettingHour: u, minute: m, second: 0, of: dag)! }
    func i(_ id: String, _ a: Date, _ b: Date, _ v: Bool = true) -> VoorstelRegels.Item { .init(id: id, start: a, eind: b, verplaatsbaar: v) }
    var goed = 0, totaal = 0
    func moet(_ naam: String, _ ok: Bool) { totaal += 1; if ok { goed += 1 }; print(ok ? "✓" : "✗", naam) }

    let b1 = VoorstelRegels.botsing([i("overleg", t(10), t(11)), i("tandarts", t(10, 30), t(11))])
    moet("tandarts schuift naar 11:00", b1?.verzet.id == "tandarts" && b1?.nieuweStart == t(11) && b1?.met.id == "overleg")
    moet("geen botsing: na elkaar", VoorstelRegels.botsing([i("a", t(9), t(10)), i("b", t(10), t(11))]) == nil)
    moet("met genodigden: niet verzetten", VoorstelRegels.botsing([i("a", t(10), t(11)), i("b", t(10, 30), t(11), false)]) == nil)
    moet("plek bezet: niet verzetten", VoorstelRegels.botsing([i("a", t(10), t(11)), i("b", t(10, 30), t(11)), i("c", t(11), t(12))]).map { $0.verzet.id != "b" } ?? true)
    let b2 = VoorstelRegels.botsing([i("a", t(14), t(15, 30)), i("b", t(15), t(16))])
    moet("duur blijft gelijk (1 uur vanaf 15:30)", b2?.nieuweStart == t(15, 30))
    moet("lege agenda", VoorstelRegels.botsing([]) == nil)
    // 31 okt: "NEW YORK" 04:00–02:00 is een dag waarin je plant, geen botsing; en nooit verzetten naar de nacht.
    let morgen = k.date(byAdding: .day, value: 1, to: dag)!
    moet("blok van een hele dag: geen botsing", VoorstelRegels.botsing([i("newyork", t(4), k.date(bySettingHour: 2, minute: 0, second: 0, of: morgen)!), i("borrel", t(14), t(15))]) == nil)
    moet("werkdag 9–17 met een afspraak erin: geen botsing", VoorstelRegels.botsing([i("werk", t(9), t(17)), i("tandarts", t(10), t(11))]) == nil)
    moet("binnen een blok botsen twee afspraken wel", VoorstelRegels.botsing([i("newyork", t(4), t(23, 59)), i("lunch", t(12), t(13)), i("museum", t(12, 30), t(13, 30))])?.verzet.id == "museum")
    moet("niet verzetten naar de nacht (22:00–23:30, dan 23:00)", VoorstelRegels.botsing([i("film", t(21), t(23, 30)), i("bel", t(22), t(22, 30))]) == nil)
    // Audit 18 nov: de poort ziet de echte duur, en Ja op een oude melding verzet niets meer als het niet meer klopt.
    let tv = VoorstelRegels.tijdvak(start: t(17, 30), duur: 2 * 3600)
    moet("tijdvak: echte duur (17:30–19:30)", tv.start == t(17, 30) && tv.end == t(19, 30))
    moet("tijdvak: oud voorstel zonder duur = 30 min", VoorstelRegels.tijdvak(start: t(10), duur: nil).duration == 30 * 60)
    moet("tijdvak: nooit korter dan een minuut", VoorstelRegels.tijdvak(start: t(10), duur: 0).duration == 60)
    moet("nog geldig: lege plek in de toekomst", VoorstelRegels.nogGeldig(start: t(11), duur: 3600, nu: t(9), anderen: [i("a", t(10), t(11))]))
    moet("niet meer geldig: tijd voorbij", !VoorstelRegels.nogGeldig(start: t(11), duur: 3600, nu: t(11, 5), anderen: []))
    moet("niet meer geldig: plek intussen bezet", !VoorstelRegels.nogGeldig(start: t(11), duur: 3600, nu: t(9), anderen: [i("nieuw", t(11, 30), t(12))]))
    moet("nog geldig: blok van een hele dag telt niet", VoorstelRegels.nogGeldig(start: t(11), duur: 3600, nu: t(9), anderen: [i("werk", t(8), t(17))]))
    moet("nog geldig: aansluitend is geen botsing", VoorstelRegels.nogGeldig(start: t(11), duur: 3600, nu: t(9), anderen: [i("na", t(12), t(13))]))
    print("\(goed)/\(totaal) goed")
    exit(goed == totaal ? 0 : 1)
  }
}

// Toets voor Feed en Ochtendkrant (Feed.swift, Muse-functies stap 4). Zonder mail, agenda of internet. sh toets-feed.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }
func L(_ nl: String, _ en: String) -> String { nl }

@main struct ToetsFeed {
  @MainActor static func main() {
    let nu = Date()
    let mails: [(id: String, van: String, onderwerp: String, datum: Date, verdacht: Bool)] = [
      ("1", "PostNL", "We hebben je gemist! Je pakket ligt bij het afhaalpunt", nu, false),
      ("2", "Ziggo", "Herinnering: betaal vóór 12 december je factuur", nu.addingTimeInterval(-3600), false),
      ("3", "Ticketmaster", "Je tickets voor Racoon in Ziggo Dome", nu.addingTimeInterval(-7200), false),
      ("4", "Oma", "Zondag koffie?", nu, false),
      ("5", "Pakketdienst", "We hebben je gemist, betaal 1,99 verzendkosten", nu, true),
      ("6", "NS", "Je e-ticket voor zaterdag", nu.addingTimeInterval(-60), false),
    ]
    let m = FeedRegels.uitMail(mails)
    check(m.count == 4, "vier mails om te doen (geen gewone mail, geen verdachte)", "\(m.count)")
    check(m.first { $0.id == "mail:1" }?.soort == .pakket, "pakket gemist")
    check(m.first { $0.id == "mail:2" }?.soort == .deadline, "betaal vóór = deadline")
    check(m.first { $0.id == "mail:2" }?.regel.hasPrefix("Vóór 12 december") == true, "deadline met datum", m.first { $0.id == "mail:2" }?.regel ?? "")
    check(m.first { $0.id == "mail:3" }?.soort == .kaartje && m.first { $0.id == "mail:6" }?.soort == .kaartje, "tickets en e-ticket")
    check(!m.contains { $0.id == "mail:5" }, "verdachte mail nooit in de feed")

    let n = [FeedItem(id: "n1", soort: .nieuws, titel: "Ajax wint", regel: "nos.nl", datum: nu, adres: "https://nos.nl/a")]
    let e = FeedRegels.editie(mail: m, nieuws: n)
    check(e.map(\.soort) == [.pakket, .deadline, .kaartje, .kaartje, .nieuws], "wat om je vraagt eerst, nieuws erna", e.map(\.soort.rawValue).joined(separator: ","))
    check(e[2].id == "mail:6", "per soort het nieuwste eerst")
    check(FeedRegels.editie(mail: m, nieuws: n, verborgen: ["mail:1"]).count == 4, "weggedaan blijft weg")
    let dubbel = FeedRegels.editie(mail: m + [FeedItem(id: "x", soort: .pakket, titel: "WE HEBBEN JE GEMIST! Je pakket ligt bij het afhaalpunt", regel: "", datum: nu)], nieuws: [])
    check(dubbel.filter { $0.soort == .pakket }.count == 1, "geen dubbele")
    check(e.first!.bespreek.hasPrefix("Help me met dit: We hebben je gemist"), "Bespreek zet het item in het veld")

    check(FeedRegels.zoektermen([" Ajax ", "ajax", "", "Formule 1 en nog veel meer woorden hier"]) == ["Ajax nieuws", "Formule 1 en nog veel nieuws"], "zoektermen: kort, geen dubbele",
          FeedRegels.zoektermen([" Ajax ", "ajax", "", "Formule 1 en nog veel meer woorden hier"]).joined(separator: "|"))
    check(FeedRegels.zoektermen(Array(repeating: "x", count: 1) + (1...9).map { "onderwerp\($0)" }).count == 5, "hooguit vijf zoektermen")

    // Instructie: bewaard, geldt vanaf de volgende editie
    let s = MuseStand(plek: .geheugen())
    let zin = s.bewaarInstructie("  Alleen sport en tech  ")
    check(zin == "Bewaard. Geldt vanaf de volgende editie.", "de zin na bewaren")
    check(s.w.feedInstructie == "Alleen sport en tech" && s.w.feedInstructieNu == "", "nog niet in deze editie")
    s.nieuweEditie()
    check(s.w.feedInstructieNu == "Alleen sport en tech" && s.w.editie == 1, "wel in de volgende editie")

    // Instructie toepassen
    check(FeedRegels.pasToe("geen nieuws", op: e).allSatisfy { $0.soort != .nieuws }, "geen nieuws")
    check(Set(FeedRegels.pasToe("Alleen pakketjes en deadlines", op: e).map(\.soort)) == [.pakket, .deadline], "alleen pakketjes en deadlines")
    check(FeedRegels.pasToe("iets wat de regels niet snappen", op: e) == e, "onbekende instructie: alles blijft")
    check(FeedRegels.vastID("PostNL\nPakket") == FeedRegels.vastID("PostNL\nPakket") && FeedRegels.vastID("a") != FeedRegels.vastID("b"), "vast id per mail")

    // Krant
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let vijf = k.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 5, minute: 30))!
    let zeven = k.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 7))!
    check(!Ochtendkrant.moetMaken(aan: true, laatst: nil, nu: vijf, kalender: k), "niet voor 6:00")
    check(Ochtendkrant.moetMaken(aan: true, laatst: nil, nu: zeven, kalender: k), "om 7:00 de eerste")
    check(!Ochtendkrant.moetMaken(aan: true, laatst: zeven, nu: zeven.addingTimeInterval(3600), kalender: k), "één keer per dag")
    check(Ochtendkrant.moetMaken(aan: true, laatst: zeven.addingTimeInterval(-86400), nu: zeven, kalender: k), "de volgende dag weer")
    check(!Ochtendkrant.moetMaken(aan: false, laatst: nil, nu: zeven, kalender: k), "uit: nooit")
    let t = Ochtendkrant.tekst(datum: zeven, afspraken: [("09:00", "Tandarts"), ("", "Verjaardag Noor")], deadlines: ["Ziggo vóór 12 december"],
                               pakketten: [], weer: "8° · Bewolkt", mail: (1...7).map { "Mail \($0)" })
    check(t.hasPrefix("# Ochtendkrant\nZondag 29 november"), "kop en datum", String(t.prefix(40)))
    check(t.contains("## Agenda\n- 09:00  Tandarts\n- Verjaardag Noor"), "agenda")
    check(!t.contains("Pakketjes"), "leeg deel staat er niet")
    check(t.contains("- en nog 2"), "hooguit vijf per deel")
    check(Ochtendkrant.tekst(datum: zeven, afspraken: [], deadlines: [], pakketten: [], weer: nil, mail: []).contains("Niets bijzonders vandaag."), "lege krant zegt het")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

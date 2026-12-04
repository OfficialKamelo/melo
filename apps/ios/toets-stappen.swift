// Toetst de stappen onder een antwoord (Gedeeld/Stappen.swift) en welke acties de goedkeuringskaart vragen (Gedeeld/GoedkeuringRegels.swift).
// Zonder model en zonder venster: sh toets-stappen.sh (TAAL=en voor Engels).
import Foundation

@main struct ToetsStappen {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

  static func main() {
    let nl = MeloTaal.nu == .nl
    // Tijd opmaken
    check(StappenRegels.duur(0) == "1s", "0 s telt als 1s", StappenRegels.duur(0))
    check(StappenRegels.duur(12.4) == "12s", "12s", StappenRegels.duur(12.4))
    check(StappenRegels.duur(60) == "1m", "precies een minuut: 1m", StappenRegels.duur(60))
    check(StappenRegels.duur(80) == "1m 20s", "1m 20s", StappenRegels.duur(80))
    check(StappenRegels.duur(125) == "2m 5s", "2m 5s", StappenRegels.duur(125))
    check(StappenRegels.duur(754) == "12m", "boven 10 minuten zonder seconden", StappenRegels.duur(754))
    check(StappenRegels.duur(3600 + 300) == (nl ? "1u 5m" : "1h 5m"), "uur en minuten", StappenRegels.duur(3900))
    check(StappenRegels.duur(7200) == (nl ? "2u" : "2h"), "hele uren", StappenRegels.duur(7200))

    // Stappen tellen en het chipje
    let boek = StappenBoek(start: Date(timeIntervalSinceNow: -125))
    check(boek.verslag() == nil, "geen stappen: geen verslag")
    check(!StappenRegels.toon(nil) && !StappenRegels.toon(StappenVerslag(stappen: [], duur: 3)), "geen stappen: geen chipje")
    boek.noteer("zoek", json: #"{"term":"openingstijden bibliotheek Utrecht"}"#)
    boek.noteer("agenda", json: #"{"dagen":7}"#)
    boek.noteer("reken", json: #"{"som":"84.60/6"}"#)
    boek.noteer("mcp_notion_search", detail: "Notion")
    boek.noteer("maak_bestand", json: #"{"titel":"Brief","inhoud":"Beste meneer, … heel lang …"}"#)
    boek.noteer("lees_bestand", json: #"{"naam":"\#(String(repeating: "x", count: 90)).pdf"}"#)
    boek.noteer("bericht")
    let v = boek.verslag()
    check(v?.stappen.count == 7, "7 stappen geteld", "\(v?.stappen.count ?? 0)")
    check(StappenRegels.toon(v), "met stappen: chipje")
    check(abs((v?.duur ?? 0) - 125) < 2, "duur = vanaf de vraag", "\(v?.duur ?? 0)")
    let samen = v.map(StappenRegels.samenvatting) ?? ""
    check(samen == (nl ? "Bezig geweest 2m 5s · 7 stappen" : "Worked for 2m 5s · 7 steps"), "samenvatting", samen)
    check(StappenRegels.aantal(1) == (nl ? "1 stap" : "1 step"), "enkelvoud")
    let o = (v?.stappen ?? []).map(StappenRegels.omschrijving)
    check(o.first == (nl ? "Gezocht op internet: openingstijden bibliotheek Utrecht" : "Searched the web: openingstijden bibliotheek Utrecht"), "zoekterm als detail", o.first ?? "")
    check(o[1] == (nl ? "Gekeken in je agenda" : "Checked your calendar"), "agenda zonder detail", o[1])
    check(o[2] == (nl ? "Uitgerekend" : "Did the math"), "som niet in het lijstje", o[2])
    check(o[3].hasSuffix(": Notion"), "MCP: de dienst", o[3])
    check(!o[4].contains("Beste meneer"), "inhoud van een brief niet in het lijstje", o[4])
    check(o[5].count < 100 && o[5].hasSuffix("…"), "lange naam ingekort", o[5])
    check(StappenRegels.omschrijving(Stap(tool: "iets_nieuws")) == (nl ? "Hulpmiddel gebruikt" : "Used a tool"), "onbekende tool")
    let veel = StappenBoek()
    for _ in 0..<100 { veel.noteer("zoek") }
    check(veel.stappen.count == StappenBoek.maximum, "hooguit \(StappenBoek.maximum) stappen")
    // De regel boven het antwoord (23 nov)
    check(StappenRegels.kop(StappenVerslag(stappen: [Stap(tool: "agenda"), Stap(tool: "agenda")], duur: 2)) == (nl ? "Gekeken in je agenda" : "Checked your calendar"), "kop: één plek, ook als Melo er twee keer keek")
    check(StappenRegels.kop(StappenVerslag(stappen: [Stap(tool: "agenda"), Stap(tool: "zoek", detail: "x"), Stap(tool: "reken")], duur: 2)) == (nl ? "Gekeken in je agenda +2" : "Checked your calendar +2"), "kop: meer plekken")
    check(StappenRegels.kop(StappenVerslag(stappen: [Stap(tool: "mail_lezen")], duur: 0)) == (nl ? "Gekeken in je mail" : "Checked your mail"), "kop: mail")
    // Bewaren en terug (Gesprekken.swift)
    if let v, let d = try? JSONEncoder().encode(v), let terug = try? JSONDecoder().decode(StappenVerslag.self, from: d) {
      check(terug == v, "verslag blijft gelijk na bewaren")
    } else { check(false, "verslag bewaren") }

    // Welke acties een kaart vragen
    check(GoedkeuringRegels.soort("maak_bestand") == nil, "maken: geen kaart")
    check(GoedkeuringRegels.soort("maak_map") == nil, "map maken: geen kaart")
    check(GoedkeuringRegels.soort("zoek") == nil && GoedkeuringRegels.soort("agenda") == nil, "lezen: geen kaart")
    check(GoedkeuringRegels.soort("send_message") == .verstuur, "bericht versturen: kaart (versturen)")
    check(GoedkeuringRegels.soort("gmail_send_email") == .verstuur, "mail versturen: kaart")
    check(GoedkeuringRegels.soort("whatsapp") == .verstuur, "WhatsApp: kaart")
    check(GoedkeuringRegels.soort("delete_event") == .verwijder, "agenda-item verwijderen: kaart (verwijderen)")
    check(GoedkeuringRegels.soort("remove_task") == .verwijder, "taak verwijderen: kaart")
    check(GoedkeuringRegels.soort("verwijder") == .verwijder, "verwijder (nl): kaart")
    check(GoedkeuringRegels.soort("overwrite_file") == .overschrijf, "bestand overschrijven: kaart")
    check(GoedkeuringRegels.soort("update_page") == .overschrijf, "pagina bijwerken: kaart")
    check(GoedkeuringRegels.soort("rename_file") == .wijzig, "hernoemen: kaart")
    check(GoedkeuringRegels.soort(mcp: "list_pages", leesAlleen: true) == nil, "MCP alleen lezen: geen kaart")
    check(GoedkeuringRegels.soort(mcp: "create_page", leesAlleen: false) == .wijzig, "MCP dat iets verandert, onbekende naam: toch een kaart")
    check(GoedkeuringRegels.soort(mcp: "delete_page", leesAlleen: false) == .verwijder, "MCP verwijderen: kaart (verwijderen)")
    check(GoedkeuringRegels.vraagtKaart("send_message") && !GoedkeuringRegels.vraagtKaart("maak_bestand"), "vraagtKaart")
    // 23 nov, bord "Kaart wacht op jouw ja"
    check(GoedkeuringRegels.nee == (nl ? "Nee" : "No") && GoedkeuringRegels.wacht == (nl ? "Wacht op jou" : "Waiting for you") && GoedkeuringRegels.alles == (nl ? "Alles" : "All"), "Nee, Wacht op jou, Alles")
    check(GoedkeuringRegels.ja(.verstuur) == (nl ? "Ja, verstuur" : "Yes, send") && GoedkeuringRegels.ja(.verwijder) == (nl ? "Ja, verwijder" : "Yes, delete"), "Ja zegt wat er gebeurt")
    check([GoedkeuringSoort.verstuur, .verwijder, .overschrijf, .wijzig].allSatisfy { GoedkeuringRegels.kop($0).hasSuffix("?") }, "de kop is een vraag")
    check(GoedkeuringRegels.alsVraag("2 taken afvinken") == "2 taken afvinken?" && GoedkeuringRegels.alsVraag("Klaar?") == "Klaar?", "als vraag, niet dubbel")
    check(GoedkeuringRegels.jaKnop(.taak, 0) == (nl ? "Kies eerst een taak" : "Choose a task first") && GoedkeuringRegels.jaKnop(.taak, 1) == (nl ? "Ja, 1 taak" : "Yes, 1 task") && GoedkeuringRegels.jaKnop(.bestand, 3) == (nl ? "Ja, 3 bestanden" : "Yes, 3 files"), "de knop telt mee; 0 = kies eerst")
    check(GoedkeuringRegels.vragen(3) { "\($0) x" } == ["1 x?", "1 x?", "2 x?", "3 x?"], "kop per aantal, als vraag")
    check(GoedkeuringRegels.past(rijen: 5) && !GoedkeuringRegels.past(rijen: 6), "vijf rijen zonder scrollen")

    // De Melo-map (MeloMap.swift): de soort uit de vaste zinnen, ook met een rare bestandsnaam
    check(GoedkeuringRegels.soort(meloMap: "Bericht aan Sanne.md naar de Prullenbak?") == .verwijder, "Melo-map: weggooien = verwijderen, ook met 'Bericht' in de naam")
    check(GoedkeuringRegels.soort(meloMap: "Move Notes.md to the Trash?") == .verwijder, "Melo-map: Trash (en)")
    check(GoedkeuringRegels.soort(meloMap: "Brief.docx vervangen door de nieuwe versie?") == .overschrijf, "Melo-map: overschrijven")
    check(GoedkeuringRegels.soort(meloMap: "Hernoem a.md naar b.md?") == .wijzig, "Melo-map: hernoemen")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

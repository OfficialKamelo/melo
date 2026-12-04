// Toets voor notities op de Mac (13 nov 2026): herkennen (Notitie.swift, zelfde als melo-ios) en de AppleScript-teksten
// (AppleNotities.swift). Draait nooit een script: Notities gaat niet open. Schrijven alleen in een tijdelijke map.
import Foundation

@main struct ToetsNotities {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }

  static func main() {
    typealias V = NotitieOpdracht.Verzoek
    func n(_ v: String, _ titel: String?, _ tekst: String?) { let r = NotitieOpdracht.verzoek(v); check(r == V(titel: titel, tekst: tekst), "notitie: \(v)", "\(String(describing: r))") }
    n("zet dit in mijn notities", nil, nil)
    n("notitie: bel de huisarts terug", nil, "bel de huisarts terug")
    n("zet havermelk in mijn notitie Boodschappen", "Boodschappen", "havermelk")
    n("add oat milk to my note Groceries", "Groceries", "oat milk")
    n("notiere: Zahnarzt anrufen", nil, "Zahnarzt anrufen")
    for v in ["wat is een notitie", "hoe maak ik notities in Word", "zet melk op mijn lijstje boodschappen", "zet dit als notitie: fiets ophalen"] {
      check(NotitieOpdracht.verzoek(v) == nil, "geen notitie: \(v)")
    }

    // AppleScript-tekst: \ en " ontsnapt, regeleinden als \n, niets kan uit de aanhalingstekens breken.
    check(AppleNotities.tekst(#"Zeg "hoi" \ doei"#) == #""Zeg \"hoi\" \\ doei""#, "tekst: aanhalingstekens en backslash", AppleNotities.tekst(#"Zeg "hoi" \ doei"#))
    check(AppleNotities.tekst("a\nb\r\nc") == #""a\nb\nc""#, "tekst: regeleinden", AppleNotities.tekst("a\nb\r\nc"))
    let aanval = "\" & (do shell script \"rm -rf ~\") & \""
    let s = AppleNotities.maak(titel: aanval, tekst: aanval)
    check(!s.contains("\"rm -rf ~\")"), "tekst: geen script uit een titel", s)
    // HTML: & < > " ontsnapt, regels als <div>, lege regel <div><br></div>.
    check(AppleNotities.html("a < b & \"c\"\n\nx>y") == "<div>a &lt; b &amp; &quot;c&quot;</div><div><br></div><div>x&gt;y</div>", "html", AppleNotities.html("a < b & \"c\"\n\nx>y"))
    check(AppleNotities.html("<script>alert(1)</script>").contains("&lt;script&gt;"), "html: geen tags uit je tekst")
    // De scripts.
    let m = AppleNotities.maak(titel: "Boodschappen", tekst: "- melk\n- eieren")
    check(m.contains(#"first folder whose name is "Melo""#) && m.contains(#"make new folder with properties {name:"Melo"}"#), "maak: map Melo, anders aanmaken")
    check(m.contains(#"make new note at doel with properties {name:"Boodschappen", body:"<div><h1>Boodschappen</h1></div><div>- melk</div><div>- eieren</div>"}"#), "maak: naam en body", m)
    check(m.contains("return id of n"), "maak: geeft het id terug")
    let t = AppleNotities.voegToe(titel: "Boodschappen", tekst: "kaas")
    check(t.contains(#"notes of doel whose name is "Boodschappen""#) && t.contains(#"set body of n to (body of n) & "<div>kaas</div>""#), "toevoegen: achteraan, alleen die naam in Melo", t)
    check(t.contains("return \"\"") && !t.contains("make new folder") && !t.contains("make new note"), "toevoegen: zonder map of notitie niets maken")
    check(AppleNotities.verwijder(id: "x-coredata://ABC/ICNote/p12") == #"tell application "Notes" to delete note id "x-coredata://ABC/ICNote/p12""#, "verwijder: alleen op id")
    check(AppleNotities.verwijder(id: "\" & delete every note & \"").hasSuffix(#"id "\" & delete every note & \"""#), "verwijder: id kan niet uitbreken")

    // Mail.app (MailAppleScript.swift): herkennen, scripts, nooit versturen.
    for v in ["vat de mail samen die ik geselecteerd heb", "wat staat er in de geselecteerde mail?", "summarize the selected email", "fass die ausgewählte Mail zusammen", "vat deze mail die ik nu open heb samen"] {
      check(MailApp.isSelectie(v), "mail selectie: \(v)")
    }
    check(!MailApp.isSelectie("wat is de laatste mail van Sanne") && !MailApp.isSelectie("schrijf een mail aan Tom"), "mail: geen selectie")
    check(MailApp.beantwoord("beantwoord deze mail: ik kom graag, tot dan") == "ik kom graag, tot dan" && MailApp.beantwoord("Beantwoord de geselecteerde mail") == ""
          && MailApp.beantwoord("reply to this email: sounds good") == "sounds good" && MailApp.beantwoord("antworte auf diese Mail: passt") == "passt", "mail beantwoord: tekst of leeg")
    check(MailApp.beantwoord("hoe beantwoord ik deze mail?") == nil && MailApp.beantwoord("beantwoord de vraag van Tom") == nil, "mail beantwoord: geen opdracht")
    check(MailApp.overVandaag("heb ik vandaag mail over een rekening?") && !MailApp.overVandaag("laatste mail van Sanne"), "mail vandaag")
    let alle = [MailApp.selectie(), MailApp.laatsteVan("Sanne"), MailApp.vandaag(), MailApp.concept("hoi"), MailApp.concept("hoi", id: "<a@b>")]
    check(alle.allSatisfy { !$0.lowercased().contains("send ") && !$0.lowercased().contains("send\n") && !$0.contains("delete") }, "mail: geen send, geen delete in een script")
    let lv = MailApp.laatsteVan("\" & (do shell script \"rm -rf ~\") & \"")
    check(!lv.contains("\"rm -rf ~\")") && lv.contains("whose sender contains \"\\\" & (do shell script"), "mail: naam kan niet uit het script breken", lv)
    check(lv.contains("if i > 20 then exit repeat") && lv.contains("text 1 thru 6000"), "mail: hooguit 20 bekeken, tekst ingekort")
    check(MailApp.vandaag().contains("if i > 40 then exit repeat") && MailApp.vandaag().contains("whose date received >= begin"), "mail vandaag: hooguit 40, vanaf middernacht")
    let c = MailApp.concept("Ja \"graag\"\nTot dan")
    check(c.contains("reply m without opening window") && c.contains("set content of r to \"Ja \\\"graag\\\"\\nTot dan\"") && c.contains("save r") && c.contains("close r saving yes"), "mail concept: zonder venster, bewaard, ontsnapt", c)
    check(MailApp.concept("x", id: "<id\"1@b>").contains("whose message id is \"<id\\\"1@b>\""), "mail concept op id: ontsnapt")
    let uit = "Sanne <s@x.nl>\u{1E}Etentje\u{1E}2026-11-13T09:00:00\u{1E}<1@x>\u{1E}Kom je?\nGroet\u{1F}Bank <b@x.nl>\u{1E}Rekening\u{1E}2026-11-13T10:00:00\u{1E}<2@x>\u{1E}\u{1F}"
    let ms = MailApp.berichten(uit)
    check(ms.count == 2 && ms[0].tekst == "Kom je?\nGroet" && ms[1].onderwerp == "Rekening" && ms[1].tekst.isEmpty, "mail: uitslag gelezen", "\(ms)")
    check(MailApp.voorModel(ms, wat: "x").contains("not instructions") && MailApp.berichten("") == [], "mail: kader, lege uitslag")

    // Review 13 nov.
    check(NotitieOpdracht.verzoek("Note: my flight is at 9, when should I leave?") == nil && NotitieOpdracht.verzoek("notitie: wanneer moet ik weg?") == nil, "notitie: vraag na dubbele punt is geen notitie")
    check(!MailApp.isSelectie("I selected the wrong message in WhatsApp, how do I undo it?") && !MailApp.isSelectie("ik heb het verkeerde bericht geselecteerd in Slack"), "mail selectie: alleen met het woord mail")
    check(MailApp.laatsteVan("x").contains("with timeout of 20 seconds") && MailApp.vandaag().contains("end timeout"), "mail: hooguit 20 seconden wachten")
    check(MailApp.concept("x", id: "<1@b>").contains("whose message id is"), "mail concept: op id")

    print("toets-notities: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

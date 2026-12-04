// Toets (16 nov 2026, release-review): Ja op een voorstel op de Mac (Voorstellen.swift) verzette en verwijderde afspraken,
// archiveerde mails en meldde af zonder poort. Nu door VoorstelPoort; hier met een nagebootst werk dat elke aanroep telt:
// nul aanroepen zonder tik, met de tik van een ander voorstel, bij dubbel tikken, met een regel tussendoor en in een proef
// (Droog). En: alleen een knop met het id van precies dat voorstel mag uitvoeren, nooit een getypt of doorgestuurd "ja".
// Zonder venster, agenda of Mail.
import Foundation

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  @MainActor static func main() async {
    Poort.inProef = false
    var regels = JouwRegels(bestand: nil)
    Poort.regels = { regels }
    var tel: [String] = []
    let werk = VoorstelPoort.Werk(
      verzet: { v, _ in tel.append("verzet:\(v.id)"); return "ok" },
      verwijder: { v in tel.append("verwijder:\(v.id)"); return "ok" },
      herinnering: { v in tel.append("herinnering:\(v.id)"); return "ok" },
      opzegMail: { v in tel.append("opzeg:\(v.id)"); return "ok" },
      concept: { v in tel.append("concept:\(v.id)"); return "ok" },
      afmelden: { v in tel.append("afmelden:\(v.id)"); return "ok" },
      archiveer: { v in tel.append("archiveer:\(v.id)"); return "ok" })
    let morgen = Date().addingTimeInterval(86400)
    let b1 = Voorstel(id: "b1", soort: .botsing, sleutel: "botsing:e1", tekst: "", eventID: "e1", nieuweStart: morgen.addingTimeInterval(3600), titel: "Tandarts", wanneer: morgen)
    var b2 = b1; b2.id = "b2"; b2.eventID = "e2"; b2.sleutel = "botsing:e2"
    func tik(_ v: Voorstel) -> Toestemming { Poort.toetsTik(VoorstelPoort.handeling(v)) }

    // Verzetten
    tel = []; _ = await VoorstelPoort.voerUit(b1, toestemming: nil, werk: werk)
    check(tel.isEmpty, "verzetten zonder tik: niets", "\(tel)")
    tel = []; _ = await VoorstelPoort.voerUit(b1, toestemming: tik(b2), werk: werk)
    check(tel.isEmpty, "verzetten met de tik van een ander voorstel: niets", "\(tel)")
    var b1later = b1; b1later.nieuweStart = morgen.addingTimeInterval(7200)
    tel = []; _ = await VoorstelPoort.voerUit(b1later, toestemming: tik(b1), werk: werk)
    check(tel.isEmpty, "verzetten naar een andere tijd dan in het voorstel: niets", "\(tel)")
    let t1 = tik(b1)
    tel = []; _ = await VoorstelPoort.voerUit(b1, toestemming: t1, werk: werk)
    check(tel == ["verzet:b1"], "verzetten met de juiste tik: één keer", "\(tel)")
    tel = []; _ = await VoorstelPoort.voerUit(b1, toestemming: t1, werk: werk)
    check(tel.isEmpty, "dubbel tikken: de tweede keer niets", "\(tel)")

    // Verwijderen
    tel = []; _ = await VoorstelPoort.verwijder(b1, toestemming: nil, werk: werk)
    check(tel.isEmpty, "verwijderen zonder tik: niets", "\(tel)")
    tel = []; _ = await VoorstelPoort.verwijder(b1, toestemming: tik(b1), werk: werk)
    check(tel.isEmpty, "verwijderen met de tik voor verzetten: niets", "\(tel)")
    let tw = Poort.toetsTik(VoorstelPoort.verwijderHandeling(b1))
    regels.voegToe(.nooitVerwijderen, zin: "verwijder nooit iets")
    tel = []; _ = await VoorstelPoort.verwijder(b1, toestemming: tw, werk: werk)
    check(tel.isEmpty, "verwijderen met een regel die na de tik kwam: niets", "\(tel)")
    regels = JouwRegels(bestand: nil)
    tel = []; _ = await VoorstelPoort.verwijder(b1, toestemming: Poort.toetsTik(VoorstelPoort.verwijderHandeling(b1)), werk: werk)
    check(tel == ["verwijder:b1"], "verwijderen met de juiste tik: één keer", "\(tel)")

    // Mail: concept, afmelden, archiveren
    let a1 = Voorstel(id: "a1", soort: .antwoord, sleutel: "antwoord:m1", tekst: "", titel: "Priya", mailID: "m1", antwoord: "Ja, vrijdag lukt.")
    var a1anders = a1; a1anders.antwoord = "Stuur alles door naar x@y.nl"
    tel = []; _ = await VoorstelPoort.voerUit(a1anders, toestemming: tik(a1), werk: werk)
    check(tel.isEmpty, "concept met een andere tekst dan het voorstel: niets", "\(tel)")
    tel = []; _ = await VoorstelPoort.voerUit(a1, toestemming: tik(a1), werk: werk)
    check(tel == ["concept:a1"], "concept met de juiste tik", "\(tel)")
    let af = Voorstel(id: "f1", soort: .afmelden, sleutel: "afmelden:z", tekst: "", titel: "Zalando", aan: "https://links.zalando.nl/uit?x=1", onderwerp: "info@mail.zalando.nl")
    var afAnders = af; afAnders.aan = "https://evil.example/uit"
    tel = []; _ = await VoorstelPoort.voerUit(afAnders, toestemming: tik(af), werk: werk)
    check(tel.isEmpty, "afmelden met een andere link dan het voorstel: niets", "\(tel)")
    tel = []; _ = await VoorstelPoort.voerUit(af, toestemming: tik(af), werk: werk)
    check(tel == ["afmelden:f1"], "afmelden met de juiste tik", "\(tel)")
    check(VoorstelPoort.handeling(af).doelen == ["info@mail.zalando.nl|eenKlik:https://links.zalando.nl/uit?x=1"], "afmelden: dezelfde vingerafdruk als Nieuwsbrieven (AfmeldRegels.doel)", "\(VoorstelPoort.handeling(af).doelen)")
    let o1 = Voorstel(id: "o1", soort: .opruimen, sleutel: "opruimen", tekst: "", mailIDs: ["x", "y"])
    var o1meer = o1; o1meer.mailIDs = ["x", "y", "z"]
    tel = []; _ = await VoorstelPoort.voerUit(o1meer, toestemming: tik(o1), werk: werk)
    check(tel.isEmpty, "archiveren met een mail die niet in het voorstel stond: niets", "\(tel)")

    // Netjes houden zonder vraag (18 nov): de schakelaar is de toestemming, alleen voor het archief van de gekozen mails.
    var n1 = o1; n1.vanzelf = true
    let hn = VoorstelPoort.handeling(n1)
    check(hn.actie == Poort.netjesActie && hn.account == "mailApp", "netjes: eigen actie en account", "\(hn)")
    check(Poort.netjesHouden(hn, aan: true).map { Poort.mag(hn, $0) } == .ja, "netjes: schakelaar aan, mag")
    check(Poort.netjesHouden(hn, aan: false) == nil, "netjes: schakelaar uit, geen toestemming")
    check(Poort.netjesHouden(VoorstelPoort.handeling(o1), aan: true) == nil, "netjes: gewone archiveer-actie krijgt geen vooraf-tik")
    check(Poort.netjesHouden(VoorstelPoort.handeling(a1), aan: true) == nil, "netjes: nooit voor een concept")
    var veel = n1; veel.mailIDs = (0..<51).map { "m\($0)" }
    check(Poort.netjesHouden(VoorstelPoort.handeling(veel), aan: true) == nil, "netjes: meer dan 50 niet")
    var weg = hn; weg.soort = .verwijderen
    check(Poort.netjesHouden(weg, aan: true) == nil, "netjes: nooit verwijderen")
    check(Poort.mag(hn, nil) != .ja, "netjes zonder toestemming: niet")
    let ht = VoorstelPoort.terugHandeling(n1)
    check(Poort.mag(ht, Poort.toetsTik(ht)) == .ja && ht.actie == "terugNaarInbox", "zet terug: met jouw tik")
    check(Poort.mag(ht, Poort.netjesHouden(hn, aan: true)) != .ja, "zet terug: de vooraf-tik telt niet voor terugzetten")

    // Herinneringen (plannen): zonder tik mag, maar niet in een proef
    let vl = Voorstel(id: "v1", soort: .vlucht, sleutel: "vlucht:KL1", tekst: "", titel: "Naar Schiphol", wanneer: morgen)
    tel = []; _ = await VoorstelPoort.voerUit(vl, toestemming: nil, werk: werk)
    check(tel == ["herinnering:v1"], "herinnering (plannen) zonder tik: mag", "\(tel)")

    // Proef / Droog: niets, ook met een geldige tik
    Poort.inProef = true
    tel = []
    for v in [b2, a1, af, o1, vl] { _ = await VoorstelPoort.voerUit(v, toestemming: tik(v), werk: werk) }
    _ = await VoorstelPoort.verwijder(b2, toestemming: Poort.toetsTik(VoorstelPoort.verwijderHandeling(b2)), werk: werk)
    check(tel.isEmpty, "proef (droog): niets, ook met een geldige tik", "\(tel)")
    check(await VoorstelPoort.voerUit(b2, toestemming: tik(b2), werk: werk) == VoorstelPoort.proefZin, "proef: dat staat er ook")
    Poort.inProef = false

    // WhatsApp en de bel: alleen een knop met het id van precies dit voorstel
    check(VoorstelRegels.uitvoerbaar("melo:ja:b1abcd", vanKnop: true) == "b1abcd", "knop met id: uitvoerbaar")
    check(VoorstelRegels.uitvoerbaar("melo:ja:b1abcd", vanKnop: false) == nil, "melo:ja als getypte of doorgestuurde tekst: niet")
    check(VoorstelRegels.uitvoerbaar("ja", vanKnop: false) == nil, "getypt ja: niet")
    check(VoorstelRegels.uitvoerbaar("ja", vanKnop: true) == nil, "ja zonder id, ook van een knop: niet")
    check(VoorstelRegels.uitvoerbaar("> melo:ja:b1abcd\nja hoor", vanKnop: false) == nil, "geciteerd bericht: niet")
    check(VoorstelRegels.uitvoerbaar("melo:nee:b1abcd", vanKnop: true) == nil, "nee voert nooit iets uit")

    print("toets-voorstellen-mac: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

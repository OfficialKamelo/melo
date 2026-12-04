// Toets voor de weg van een mailvraag (MailRoute in Gedeeld/Connectors.swift, 15 nov 2026). TestFlight 15 nov: "Wat is er
// belangrijk in mijn mail van vorige week?" ging naar het model, dat op internet zocht, en "Heb ik iets gemist?" bleef hangen.
// Een mailvraag gaat altijd naar de mailweg (ordenen, lezen of een vaste zin als er geen mailbox is), nooit naar het model.
// Ook: het overzicht van een tijdvak schrijft de code zelf (Outlook.overzichtTekst).
// Zonder netwerk, zonder inloggen en zonder de echte Sleutelhanger (Sleutelhanger.geheugen, ConnectorStand.geheugen).
// Draaien: sh toets-mailroute.sh.
import Foundation
import SwiftUI

extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  @MainActor static func main() async {
    // Nooit de echte Sleutelhanger of UserDefaults van de connectors.
    Sleutelhanger.geheugen = [:]
    ConnectorStand.geheugen = [:]
    let k = MailPeriode.kal
    let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 12, minute: 29))!

    let belangrijk = "Wat is er belangrijk in mijn mail van vorige week?"
    let gemist = "Heb ik iets gemist?"
    let maand = "Kijk naar mijn mail van een maand geleden en geef weer wat belangrijk is en of ik iets heb gemist"
    let spam = "Kan je mails naar spam zetten die niet belangrijk zijn?"

    func toon(_ k: MailRoute.Keuze?) -> String {
      switch k { case nil: "geen"; case .ordenen?: "ordenen"; case .lezen(let v)?: "lezen(\(v.replacingOccurrences(of: "\n", with: " / ")))"; case .nietVerbonden(let z)?: "nietVerbonden(\(z))" }
    }
    func lezen(_ k: MailRoute.Keuze?) -> String? { if case .lezen(let v)? = k { return v }; return nil }
    func nietVerbonden(_ k: MailRoute.Keuze?) -> String? { if case .nietVerbonden(let z)? = k { return z }; return nil }

    // De herkenning zelf: alle vier zijn mail (direct of als vervolg)
    check(Outlook.herken(belangrijk, nu: nu)?.soort == .overzicht, "herken: belangrijk vorige week = overzicht", "\(String(describing: Outlook.herken(belangrijk, nu: nu)))")
    check(Outlook.herken(belangrijk, nu: nu)?.periode != nil, "herken: belangrijk vorige week heeft een tijdvak")
    check(Outlook.herken(maand, nu: nu)?.soort == .overzicht, "herken: een maand geleden = overzicht")
    check(Outlook.herken(gemist, nu: nu) == nil, "herken: los 'Heb ik iets gemist?' is geen mailvraag")
    check(MailActies.herken(spam, nu: nu) != nil, "MailActies: naar spam zetten")

    // Niets verbonden (MailBron.voor leeg): een vaste zin, nooit het model
    check(!MailBron.ergensAan, "proef: geen mailbox aan")
    for t in [belangrijk, maand, spam, "Wat staat er in mijn inbox?", "Waar moet ik nog op reageren?", "Did I miss anything important in my email last week?"] {
      let k = MailRoute.kies(t, vorige: nil, nu: nu)
      check(nietVerbonden(k)?.contains("Koppelingen") == true, "niet verbonden: \(t)", toon(k))
    }
    // 3 dec: Gmail via IMAP kan altijd, dus de zin noemt alle drie.
    check(nietVerbonden(MailRoute.kies(belangrijk, vorige: nil, nu: nu)) == "Je mail is nog niet verbonden in Melo. Koppel Outlook, Gmail of iCloud Mail bij Koppelingen.",
          "niet verbonden: de zin noemt Outlook, Gmail en iCloud Mail", toon(MailRoute.kies(belangrijk, vorige: nil, nu: nu)))
    let vervolgUit = MailRoute.kies(gemist, vorige: belangrijk, nu: nu)
    check(nietVerbonden(vervolgUit) != nil, "niet verbonden: vervolg 'Heb ik iets gemist?' na een mailvraag", toon(vervolgUit))
    check(MailRoute.kies(gemist, vorige: nil, nu: nu) == nil, "los 'Heb ik iets gemist?' zonder mailvraag ervoor: geen mailweg")
    check(MailRoute.kies(gemist, vorige: "Hoe laat is het in Tokio?", nu: nu) == nil, "'Heb ik iets gemist?' na een andere vraag: geen mailweg")
    check(nietVerbonden(MailRoute.kies("Wat staat er in mijn iCloud mail?", vorige: nil, nu: nu))?.hasPrefix("iCloud Mail is nog niet verbonden") == true, "niet verbonden: iCloud genoemd",
          toon(MailRoute.kies("Wat staat er in mijn iCloud mail?", vorige: nil, nu: nu)))

    // Geen mailvraag: blijft bij de andere wegen
    for t in ["Hoe stel ik mijn mail in op de iPhone?", "Is e-mail veiliger dan WhatsApp?", "Schrijf een mail aan Sanne dat ik later kom",
              "Wat staat er morgen in mijn agenda?", "Hoe laat gaat de trein naar Utrecht?", "Wat is de hoofdstad van Frankrijk?", "Plan mijn week"] {
      check(MailRoute.kies(t, vorige: nil, nu: nu) == nil, "geen mailweg: \(t)", toon(MailRoute.kies(t, vorige: nil, nu: nu)))
    }
    // Een vervolg dat over iets anders gaat
    check(MailRoute.kies("En wat staat er morgen in mijn agenda?", vorige: belangrijk, nu: nu) == nil, "vervolg over de agenda: geen mailweg")
    check(MailRoute.kies("Wat is de hoofdstad van Frankrijk?", vorige: belangrijk, nu: nu) == nil, "vervolg zonder mailwoord: geen mailweg")

    // Eigen gegevens: dan zoekt Melo nooit op internet (ZoekTool en de bronnen)
    for t in [belangrijk, maand, spam, "Wat staat er in mijn inbox?", "Welke pull requests wachten op mij?", "Wat staat er op mijn To Do-lijst?"] {
      check(EigenGegevens.gaatErover(t), "eigen gegevens: \(t)")
    }
    check(EigenGegevens.gaatErover(gemist, vorige: belangrijk), "eigen gegevens: 'Heb ik iets gemist?' na een mailvraag")
    for t in ["Wat is de hoofdstad van Frankrijk?", "Tot hoe laat is de Albert Heijn open?", "Hoeveel huurtoeslag krijg ik?", "Hoe stel ik mijn mail in op de iPhone?", gemist] {
      check(!EigenGegevens.gaatErover(t), "geen eigen gegevens: \(t)")
    }

    // Outlook verbonden (in het geheugen, geen echte login)
    Sleutelhanger.geheugen = [.microsoft: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin@example.nl")]
    ConnectorStand.geheugen = ["outlook": true]
    check(MailBron.ergensAan && MailBron.voor(belangrijk) == [.outlook], "proef: Outlook aan")
    check(lezen(MailRoute.kies(belangrijk, vorige: nil, nu: nu)) == belangrijk, "verbonden: belangrijk vorige week = lezen", toon(MailRoute.kies(belangrijk, vorige: nil, nu: nu)))
    check(lezen(MailRoute.kies(maand, vorige: nil, nu: nu)) == maand, "verbonden: een maand geleden = lezen")
    check(MailRoute.kies(spam, vorige: nil, nu: nu) == .ordenen, "verbonden: naar spam = ordenen", toon(MailRoute.kies(spam, vorige: nil, nu: nu)))
    // 15 nov, basisrun: naar spam zetten is een actie (kaart), tellen is een vraag (lezen, door de code)
    for t in ["zet die mails naar spam", "verplaats reclame naar ongewenst", "move the promo emails to junk"] {
      check(MailRoute.kies(t, vorige: nil, nu: nu) == .ordenen, "verbonden: \(t) = ordenen", toon(MailRoute.kies(t, vorige: nil, nu: nu)))
    }
    for t in ["Hoeveel mails staan in spam?", "How many emails are in junk?", "Wat staat er in mijn spam?"] {
      check(lezen(MailRoute.kies(t, vorige: nil, nu: nu)) == t, "verbonden: \(t) = lezen (tellen of tonen), geen actie", toon(MailRoute.kies(t, vorige: nil, nu: nu)))
    }
    let vervolg = lezen(MailRoute.kies(gemist, vorige: belangrijk, nu: nu))
    check(vervolg != nil, "verbonden: vervolg 'Heb ik iets gemist?' = lezen", toon(MailRoute.kies(gemist, vorige: belangrijk, nu: nu)))
    let vv = vervolg.flatMap { Outlook.herken($0, nu: nu) }
    check(vv?.soort == .overzicht && vv?.periode == Outlook.herken(belangrijk, nu: nu)?.periode, "vervolg: overzicht van hetzelfde tijdvak", "\(String(describing: vv))")
    // 15 nov: het vervolg krijgt een kort antwoord (alleen gemist), niet het hele overzicht opnieuw.
    check(vervolg.map { Outlook.vervolgGroepen($0) } == [.gemist], "vervolg 'Heb ik iets gemist?': alleen de groep gemist", vervolg ?? "")
    check(lezen(MailRoute.kies("En wat is belangrijk?", vorige: maand, nu: nu)).map { Outlook.vervolgGroepen($0) } == [.belangrijk], "vervolg 'En wat is belangrijk?': alleen belangrijk")
    check(Outlook.vervolgGroepen(belangrijk).isEmpty && Outlook.vervolgGroepen(maand).isEmpty, "eerste vraag (ook met 'gemist' erin): het hele overzicht")
    for (t, voor) in [("En wat is belangrijk?", maand), ("Nog meer?", "Wat staat er in mijn inbox?"), ("Did I miss anything?", "What's in my email from last week?"), ("Moet ik nog ergens op reageren?", belangrijk)] {
      check(lezen(MailRoute.kies(t, vorige: voor, nu: nu)) != nil, "vervolg: \(t) na \(voor)", toon(MailRoute.kies(t, vorige: voor, nu: nu)))
    }
    check(nietVerbonden(MailRoute.kies("Wat staat er in mijn Gmail?", vorige: nil, nu: nu))?.hasPrefix("Gmail is nog niet verbonden in Melo. Koppel Gmail bij Koppelingen") == true, "Gmail genoemd, niet verbonden: koppel Gmail",
          toon(MailRoute.kies("Wat staat er in mijn Gmail?", vorige: nil, nu: nu)))

    // Het overzicht door de code (geen model): feitenzin, gemist, belangrijk, kan weg, verdacht
    func mail(_ van: String, _ onderwerp: String, _ stukje: String, dag: Int, label: MailRegels.Label, gelezen: Bool = false, ongewenst: Bool = false) -> Outlook.Mail {
      var m = Outlook.Mail(van: van, onderwerp: onderwerp, datum: k.date(from: DateComponents(year: 2026, month: 11, day: dag, hour: 9))!, stukje: stukje, gelezen: gelezen)
      m.id = "\(van)\(dag)"; m.gesprek = m.id; m.adres = "\(van.lowercased())@example.nl"; m.label = label; m.ongewenst = ongewenst
      return m
    }
    let p = Outlook.herken(belangrijk, nu: nu)!.periode!
    let o = Outlook.groepeer([
      mail("Priya", "Offerte", "Kun je de offerte voor vrijdag bevestigen?", dag: 3, label: .vraag),
      mail("Belastingdienst", "Aanslag 2026", "Je aanslag staat klaar.", dag: 4, label: .belangrijk, gelezen: true),
      mail("Zalando", "Sale", "Tot 50% korting.", dag: 5, label: .reclame, gelezen: true),
      mail("Zalando", "Nieuw binnen", "Nieuwe collectie.", dag: 6, label: .reclame, gelezen: true),
      mail("Bank", "Ingelogd?", "Klik hier om je rekening te herstellen.", dag: 7, label: .verdacht, ongewenst: true),
    ], verstuurd: [:])
    let tekst = Outlook.overzichtTekst(o, periode: p, waar: "Outlook", nu: nu)
    check(tekst.hasPrefix(Outlook.feitZin(o, periode: p, waar: "Outlook", nu: nu)), "overzicht: begint met de feitenzin", tekst)
    check(tekst.contains("**Gemist**") && tekst.contains("Priya") && tekst.contains("offerte voor vrijdag"), "overzicht: gemist met wie en wat", tekst)
    check(tekst.contains("**Belangrijk**") && tekst.contains("Belastingdienst"), "overzicht: belangrijk", tekst)
    check(tekst.contains("Kan weg: 2 mails, vooral van Zalando (2)."), "overzicht: kan weg", tekst)
    check(tekst.contains("**Verdacht**") && tekst.contains("Klik niet op links"), "overzicht: verdacht met waarschuwing", tekst)
    check(!tekst.contains("rekening te herstellen"), "overzicht: tekst van een verdachte mail niet herhaald", tekst)
    check(Outlook.overzichtTekst(Outlook.Overzicht(), periode: p, waar: "Outlook", nu: nu).hasPrefix("Ik vond geen mail"), "overzicht: leeg eerlijk")
    // Het vervolg op dit overzicht: kort, door de code
    let kortVervolg = Outlook.vervolgTekst(o, groepen: [.gemist], nu: nu)
    check(kortVervolg == "Ja, één mail:\n• **Priya** · Offerte: Kun je de offerte voor vrijdag bevestigen? (wacht 12 dagen)", "vervolg: alleen Priya, kort", kortVervolg)
    check(!kortVervolg.contains(Outlook.feitZin(o, periode: p, waar: "Outlook", nu: nu)) && !kortVervolg.contains("Zalando"), "vervolg: het overzicht niet woord voor woord herhaald")
    // Een mail uit Ongewenst zonder phishing-tekens (Skool): kan weg in het overzicht, niet onder Verdacht.
    let metJunk = Outlook.groepeer([mail("Skool", "Nieuwe post", "Bekijk de post.", dag: 6, label: .nieuwsbrief, ongewenst: true)], verstuurd: [:])
    let junkTekst = Outlook.overzichtTekst(metJunk, periode: p, waar: "Outlook", nu: nu)
    check(!junkTekst.contains("Verdacht") && !junkTekst.contains("verdacht") && junkTekst.contains("Kan weg: 1 mail (1 in Ongewenst), van Skool (1)."), "overzicht: Skool uit Ongewenst = kan weg, niet verdacht", junkTekst)

    // 15 nov, iPhone-run O01/O02: na een mailkaart zonder Doe het ging "Zet terug" naar Muziek ("terug staat niet in je
    // muziekbibliotheek"). Nu: altijd terugzetten (Ongedaan), nooit een koppeling of het model.
    for z in ["Zet terug", "zet ze terug", "Zet het terug.", "draai terug", "draai het terug", "maak ongedaan", "Maak het ongedaan", "ongedaan maken",
              "undo", "Undo that", "put back", "put them back", "Put it back please", "kun je het terugzetten?", "terugdraaien", "mach das rückgängig"] {
      check(Ongedaan.vraag(z), "terugzetten herkend: \(z)")
      check(MailRoute.kies(z, vorige: spam, nu: nu) == nil || MailRoute.kies(z, vorige: spam, nu: nu) == .ordenen, "terugzetten geen mailvraag: \(z)", toon(MailRoute.kies(z, vorige: spam, nu: nu)))
    }
    for z in ["zet ze terug in de inbox", "zet Coldplay terug op", "zet de wekker terug naar 7 uur", "zet een herinnering", "Wat is de terugkeer van Jezus?", "zet terug naar 18 graden en doe de lampen uit"] {
      check(!Ongedaan.vraag(z), "geen kaal terugzetten: \(z)")
    }
    check(MailActies.herken("zet ze terug in de inbox", nu: nu)?.actie == .terugNaarInbox, "'zet ze terug in de inbox' blijft een mailactie")
    // O01/O02: de kaart is er, maar niemand tikte Doe het: niets gedaan, dus niets terug te zetten.
    check(Ongedaan.keuze(klaarKaart: false) == .niets && Ongedaan.nietsZin == "Er is nog niets gedaan, dus er valt niets terug te zetten.", "O01/O02: kaart zonder Doe het: eerlijk niets gedaan")
    check(Ongedaan.keuze(klaarKaart: true) == .biedAan && !Ongedaan.biedAanZin.isEmpty, "na een gedane kaart: terugzetten aangeboden")
    check(MeloTaal.$vraag.withValue(.en) { Ongedaan.nietsZin } == "Nothing has been done yet, so there's nothing to put back.", "Engelse vraag: Engelse zin")
    check(MeloTaal.$vraag.withValue(.de) { Ongedaan.nietsZin }.hasPrefix("Es wurde noch nichts"), "Duitse vraag: Duitse zin")

    // 16 nov, bouw 53: "Wat staat er in mijn mail wat belangrijk is om op te antwoorden?" kreeg de weigering van de antwoordroute.
    // Een triagevraag is lezen (opvolgen), door de code; antwoorden schrijft een concept, nooit versturen.
    let triage = ["Wat staat er in mijn mail wat belangrijk is om op te antwoorden?", "Wat staat er in mijn mail wat belangrijk is om op tr antwoorden?",
                  "welke mails moet ik nog beantwoorden", "Moet ik nog op iets antwoorden in mijn mail?", "wat moet ik beantwoorden in mijn mail?",
                  "Op welke mails moet ik reageren?", "welke mails wachten op antwoord", "Is er iets belangrijks in mijn mail waar ik op moet antwoordne?",
                  "moet ik ergens op reageren in mijn inbox", "Which emails need a reply?", "What do I need to answer in my email?",
                  "anything important in my inbox I should reply to?", "what should I respond to in my email", "Worauf muss ich in meinen Mails antworten?",
                  "Was muss ich in meinem Posteingang beantworten?", "Auf welche Mails muss ich antworten?", "wat is belangrijk om te beantwoorden in mn mail",
                  "Welke mails hebben nog een antwoord nodig?"]
    for t in triage {
      let v = Outlook.herken(t, nu: nu)
      check(v?.soort == .opvolgen, "triage = opvolgen: \(t)", "\(String(describing: v))")
      check(lezen(MailRoute.kies(t, vorige: nil, nu: nu)) != nil, "triage gaat naar de mail (lezen): \(t)", toon(MailRoute.kies(t, vorige: nil, nu: nu)))
      check(Outlook.antwoordAan(t) == nil || v?.soort == .opvolgen, "triage is geen antwoordverzoek: \(t)")
    }
    // Antwoorden: een concept met de knop Antwoord in Mail, nooit versturen
    for (t, wie, wat) in [("Beantwoord de mail van Priya dat vrijdag goed is", "Priya", "vrijdag goed is"), ("reply to Tom that I'll be there", "Tom", "I'll be there"),
                          ("respond to the email from HR", "HR", nil), ("Antworte Anna, dass Montag passt", "Anna", "Montag passt"),
                          ("schrijf een antwoord aan Sanne", "Sanne", nil), ("beantwoord Bram met een ja", "Bram", "een ja")] as [(String, String, String?)] {
      check(Outlook.herken(t, nu: nu)?.soort != .opvolgen, "antwoordverzoek is geen triage: \(t)")
      check(Outlook.antwoordAan(t) == wie, "antwoord aan \(wie): \(t)", Outlook.antwoordAan(t) ?? "nil")
      check(Outlook.antwoordWat(t) == wat, "wat je wilt zeggen: \(t)", Outlook.antwoordWat(t) ?? "nil")
    }
    check(Outlook.antwoordAan("beantwoord deze mail") == nil && Outlook.antwoordAan("wat is het antwoord op 6 keer 7") == nil, "geen afzender: geen antwoordflow")
    var pm = Outlook.Mail(van: "Priya", onderwerp: "Offerte", datum: nu.addingTimeInterval(-3 * 86400), stukje: "Hoi Robin. Kun je de offerte vóór vrijdag sturen? Groet", gelezen: false)
    pm.adres = "priya@example.nl"
    let klaar = Outlook.antwoordKlaar(pm, waar: "Outlook")
    check(klaar.contains("Priya") && klaar.contains("concept") && klaar.contains("versturen doe jij") && !klaar.contains("doe ik nog niet"), "antwoord: concept, jij verstuurt", klaar)
    let kaart = Outlook.kaarten([pm], van: "robin@example.nl")
    check(kaart.first?.antwoordAan == "priya@example.nl", "de kaart heeft Antwoord in Mail")
    check(!Outlook.antwoordNietGevonden("Priya", bronnen: [.outlook]).isEmpty, "niets gevonden: zin van de code")
    // De triagelijst: wie, waarover, waarom, termijn
    let ot = Outlook.opvolgTekst([pm], waar: "Outlook", nu: nu)
    check(ot.hasPrefix("1 mail in Outlook wacht op jouw antwoord:") && ot.contains("**Priya** · Offerte — Kun je de offerte vóór vrijdag sturen?") && ot.contains("termijn: vóór vrijdag") && ot.contains("wacht 3 dagen"), "triagelijst met waarom en termijn", ot)
    check(Outlook.opvolgTekst([], waar: "Outlook", nu: nu) == "In Outlook wacht geen mail van de laatste 14 dagen op jouw antwoord.", "niets te beantwoorden: door de code")
    check(MeloTaal.$vraag.withValue(.en) { Outlook.opvolgTekst([pm], waar: "Outlook", nu: nu) }.hasPrefix("1 email in Outlook is waiting for your reply:"), "Engels")
    var em = pm; em.stukje = "Could you send the report by Friday? Thanks"
    check(Outlook.termijn(em) == "by Friday" && Outlook.waarom(em) == "Could you send the report by Friday?", "Engels: termijn en waarom")

    // 16 nov, stap 2a: eerst het tijdvak, dan de volgorde (termijn, vraag, nieuwste), dan pas de grens van 6
    func om(_ id: String, _ dagenTerug: Double, _ stukje: String, label: MailRegels.Label = .vraag) -> Outlook.Mail {
      var m = Outlook.Mail(van: "P\(id)", onderwerp: "Onderwerp \(id)", datum: nu.addingTimeInterval(-dagenTerug * 86400), stukje: stukje, gelezen: false)
      m.id = id; m.gesprek = "g" + id; m.adres = "p\(id)@example.nl"; m.label = label; return m
    }
    var stapel = (1...8).map { om("oud\($0)", 15 + Double($0), "Kun je even kijken?") }   // 8 vragen ouder dan 14 dagen
    stapel += [om("nieuw1", 1, "Kun je dit lezen?"), om("nieuw2", 3, "Wil je reageren?"), om("termijn", 9, "Kun je de offerte vóór vrijdag sturen?"),
               om("belangrijk", 2, "Ter info.", label: .belangrijk)]
    let triageKeus = Outlook.opvolgen(stapel, verstuurd: [:], nu: nu, dagen: 14, hooguit: 6)
    check(triageKeus.map(\.id) == ["termijn", "nieuw1", "nieuw2", "belangrijk"], "triage: alleen de laatste 14 dagen, termijn eerst, dan vragen nieuwste eerst", "\(triageKeus.map(\.id))")
    check(Outlook.opvolgen(stapel, verstuurd: [:], nu: nu, dagen: 21, hooguit: 6).count == 6 && Outlook.opvolgen(stapel, verstuurd: [:], nu: nu, dagen: 21, hooguit: 6).first?.id == "termijn", "21 dagen: grens 6 ná het tijdvak en de volgorde")
    check(!Outlook.opvolgen(stapel, verstuurd: ["gnieuw1": nu], nu: nu, dagen: 14).contains { $0.id == "nieuw1" }, "al beantwoord: niet in de triage")
    // 16 nov, stap 2b: alle mailboxen, de nieuwste wint; een fout is geen "niets gevonden"
    struct Kapot: Error {}
    let oudOutlook = om("o1", 5, "Hoi"), nieuwICloud = om("i1", 1, "Hoi")
    let k1 = Outlook.kiesAntwoordMail([(.outlook, .success([oudOutlook])), (.icloud, .success([nieuwICloud]))])
    check(k1.mail?.1 == .icloud && k1.mail?.0.id == "i1" && k1.fouten.isEmpty, "antwoord: de nieuwste mail wint, ook uit de tweede mailbox")
    let k2 = Outlook.kiesAntwoordMail([(.outlook, .failure(Kapot())), (.icloud, .success([]))])
    check(k2.mail == nil && k2.fouten.count == 1 && k2.fouten[0].0 == .outlook && k2.zonderFout == [.icloud], "antwoord: Outlook-fout en iCloud leeg zijn twee verschillende dingen")
    let k3 = Outlook.kiesAntwoordMail([(.outlook, .failure(Kapot())), (.icloud, .success([nieuwICloud]))])
    check(k3.mail?.1 == .icloud && k3.fouten.count == 1, "antwoord: gedeeltelijk (Outlook fout, iCloud gevonden): wel de mail, en de fout erbij")
    var lijstMail = om("l1", 0.5, "Nieuwsbrief"); lijstMail.automatisch = true
    check(Outlook.kiesAntwoordMail([(.outlook, .success([lijstMail, oudOutlook]))]).mail?.0.id == "o1", "antwoord: een verzendlijst wint nooit, ook als hij nieuwer is")

    // De echte weg (Connectors.vastMetKaarten) met een nagebootste Graph die elk verzoek bijhoudt
    Sleutelhanger.geheugen = [.microsoft: Sleutels(toegang: "x", vernieuw: "x", tot: Date().addingTimeInterval(3600), account: "robin@example.nl")]
    ConnectorStand.geheugen = ["outlook": true]
    var verzoeken: [String] = []
    OAuth.nep = { m, url, _ in verzoeken.append(m + " " + url); throw ConnectorFout.dienst("500") }
    let fr = await Connectors.vastMetKaarten("Beantwoord de mail van Priya dat vrijdag goed is")
    check(fr != nil && fr?.tekst.contains("Ik vond geen mail") == false && fr?.tekst.isEmpty == false, "antwoord met een Outlook-fout: een foutzin, niet 'geen mail gevonden'", fr?.tekst ?? "nil")
    check(verzoeken.allSatisfy { $0.hasPrefix("GET ") }, "antwoord: alleen lezen bij Outlook", "\(verzoeken)")
    verzoeken = []
    OAuth.nep = { m, url, _ in verzoeken.append(m + " " + url); return ["value": []] }
    let leeg = await Connectors.vastMetKaarten("Beantwoord de mail van Priya dat vrijdag goed is")
    check(leeg?.tekst.hasPrefix("Ik vond geen mail van Priya in Outlook") == true, "antwoord, Outlook leeg: eerlijk niets gevonden", leeg?.tekst ?? "nil")
    let triageEcht = await Connectors.vastMetKaarten("Welke mails moet ik nog beantwoorden?")
    check(triageEcht?.tekst.contains("laatste 14 dagen") == true && verzoeken.allSatisfy { $0.hasPrefix("GET ") } && verzoeken.contains { $0.contains("receivedDateTime%20ge") || $0.contains("receivedDateTime ge") }, "triage door de echte weg: alleen GET, met het tijdvak in de vraag aan Graph", "\(triageEcht?.tekst ?? "nil") \(verzoeken)")
    OAuth.nep = nil
    Sleutelhanger.geheugen = [:]; ConnectorStand.geheugen = [:]

    print("toets-mailroute: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

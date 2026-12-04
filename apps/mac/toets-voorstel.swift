// Toetst VoorstelRegels (Voorstellen.swift). Draai: sh toets-voorstel.sh
import Foundation

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct Toets {
  @MainActor static func main() {
    let t0 = Date(timeIntervalSince1970: 1_793_000_000), u = 3600.0
    typealias I = VoorstelRegels.Item
    // Botsingen
    var b = VoorstelRegels.botsing([I(id: "tand", start: t0, eind: t0 + u, verplaatsbaar: true), I(id: "overleg", start: t0 + 0.5 * u, eind: t0 + 1.5 * u, verplaatsbaar: true)])
    zie("botsing: de latere schuift naar het eind van de eerste", b?.verzet.id == "overleg" && b?.nieuweStart == t0 + u, "\(String(describing: b))")
    b = VoorstelRegels.botsing([I(id: "a", start: t0, eind: t0 + u, verplaatsbaar: true), I(id: "b", start: t0 + 0.5 * u, eind: t0 + 1.5 * u, verplaatsbaar: false)])
    zie("botsing: met genodigden niet verzetten", b == nil)
    b = VoorstelRegels.botsing([I(id: "a", start: t0, eind: t0 + u, verplaatsbaar: true), I(id: "b", start: t0 + 0.5 * u, eind: t0 + u, verplaatsbaar: true), I(id: "c", start: t0 + u, eind: t0 + 2 * u, verplaatsbaar: true)])
    zie("botsing: niet verzetten naar een plek waar al iets staat", b == nil)
    b = VoorstelRegels.botsing([I(id: "a", start: t0, eind: t0 + u, verplaatsbaar: true), I(id: "b", start: t0 + u, eind: t0 + 2 * u, verplaatsbaar: true)])
    zie("botsing: aansluitend is geen botsing", b == nil)
    // Verwijderen bij een botsing (10 nov)
    zie("begin uit de sleutel", VoorstelRegels.beginUitSleutel("b:ABC-123:DEF:1793000000") == Date(timeIntervalSince1970: 1_793_000_000))
    zie("begin: geen botsingsleutel", VoorstelRegels.beginUitSleutel("v:ABC:1793000000") == nil)
    var q = VoorstelRegels.verwijderVraag(titel: "11/11 HUEHHH", dag: "Morgen", uur: "14:00", herhaalt: false)
    zie("vraag: titel in de kop", q.kop == "‘11/11 HUEHHH’ verwijderen?", q.kop)
    zie("vraag: wanneer en niet terug te draaien", q.tekst.hasPrefix("Morgen om 14:00.") && q.tekst.contains("niet ongedaan"), q.tekst)
    zie("vraag: niet herhalend zegt niets over andere keren", !q.tekst.contains("andere keren"))
    q = VoorstelRegels.verwijderVraag(titel: "Yoga", dag: "Morgen", uur: "07:00", herhaalt: true)
    zie("vraag: herhalend = alleen deze keer", q.tekst.contains("Alleen deze keer"), q.tekst)
    zie("vraag: zonder titel", VoorstelRegels.verwijderVraag(titel: "", dag: "Morgen", uur: "14:00", herhaalt: false).kop == "Deze afspraak verwijderen?")
    // Vluchten
    zie("vlucht: KL 1234 met pijl", VoorstelRegels.vlucht("KL 1234 Amsterdam → Rome") == "KL1234")
    zie("vlucht: woord + code", VoorstelRegels.vlucht("Vlucht naar Lissabon (TP671)") == "TP671")
    zie("vlucht: woord zonder code", VoorstelRegels.vlucht("Flight to Berlin") == "")
    zie("vlucht: geen vlucht", VoorstelRegels.vlucht("Overleg AB 12") == nil)
    zie("vlucht: tandarts", VoorstelRegels.vlucht("Tandarts") == nil)
    // Mail
    zie("mail: PostNL bezorgt", VoorstelRegels.mail(onderwerp: "Je pakket wordt vandaag bezorgd", afzender: "PostNL <noreply@postnl.nl>") == .pakket)
    zie("mail: shipped", VoorstelRegels.mail(onderwerp: "Your order has shipped", afzender: "Amazon <ship@amazon.nl>") == .pakket)
    zie("mail: abonnement verlengt", VoorstelRegels.mail(onderwerp: "Je abonnement wordt op 3 november verlengd", afzender: "Netflix <info@netflix.com>") == .abonnement)
    zie("mail: renewal", VoorstelRegels.mail(onderwerp: "Your subscription renews soon", afzender: "Spotify <no-reply@spotify.com>") == .abonnement)
    zie("mail: gewone mail", VoorstelRegels.mail(onderwerp: "Etentje zaterdag?", afzender: "Sanne <sanne@example.nl>") == nil)
    zie("mail: nieuwsbrief bol zonder bestelling", VoorstelRegels.mail(onderwerp: "De beste deals van de week", afzender: "bol.com <nieuws@bol.com>") == nil)
    zie("adres uit afzender", VoorstelRegels.adres("Netflix <info@netflix.com>") == "info@netflix.com")
    zie("naam uit afzender", VoorstelRegels.naam("\"Netflix\" <info@netflix.com>") == "Netflix" && VoorstelRegels.naam("info@netflix.com") == "netflix.com")
    // Welke mail krijgt een antwoord? (2 nov: "een melding op je telefoon van de mail en dan of dit antwoord goed is")
    func vraagt(_ afzender: String, _ onderwerp: String, _ inhoud: String, lijst: Bool = false) -> Bool {
      VoorstelRegels.vraagtAntwoord(afzender: afzender, onderwerp: onderwerp, inhoud: inhoud, lijst: lijst, eigen: ["robin@example.nl"])
    }
    zie("antwoord: vraag van een vriend", vraagt("Priya Shah <priya@example.com>", "Eten op vrijdag?", "Hoi! Zin om vrijdag te eten? Om 8 uur bij ons."))
    zie("antwoord: vraag alleen in de tekst", vraagt("Tom <tom@gmail.com>", "Zaterdag", "Kun je zaterdag helpen met verhuizen?"))
    zie("antwoord: laat even weten", vraagt("Anne <anne@werk.nl>", "Offerte", "Hierbij de offerte. Laat even weten wat je ervan vindt."))
    zie("antwoord: Engels, let me know", vraagt("Sam <sam@example.co.uk>", "Drinks", "Drinks on Thursday. Let me know."))
    zie("antwoord: mededeling zonder vraag niet", !vraagt("Tom <tom@gmail.com>", "Foto's", "Hier de foto's van gisteren."))
    zie("antwoord: noreply niet", !vraagt("PostNL <noreply@postnl.nl>", "Ben je thuis?", "Ben je morgen thuis voor je pakket?"))
    zie("antwoord: nieuwsbrief (List-Unsubscribe) niet", !vraagt("NRC <redactie@nrc.nl>", "Wat vind jij?", "Wat vind jij van het nieuwe kabinet?", lijst: true))
    zie("antwoord: info@ niet", !vraagt("Bol <info@bol.com>", "Hoe was je bestelling?", "Hoe beviel je bestelling?"))
    zie("antwoord: afmeldlink in de tekst niet", !vraagt("Sanne <sanne@winkel.nl>", "Nieuwe collectie", "Al gezien? Klik hier om je af te melden: afmelden"))
    zie("antwoord: van jezelf niet", !vraagt("Robin <robin@example.nl>", "Test?", "Werkt dit?"))
    zie("antwoord: abonnement niet", !vraagt("Netflix <hulp@netflix.com>", "Je abonnement wordt verlengd", "Wil je je plan wijzigen?"))
    zie("antwoord: vraag alleen in het citaat niet", !vraagt("Tom <tom@gmail.com>", "Re: Zaterdag", "Top, tot dan.\n\nOp 1 nov. 2026 om 10:00 schreef Robin <robin@example.nl>:\n> Kom je zaterdag?"))
    zie("antwoord: vraag na '> ' niet", !vraagt("Tom <tom@gmail.com>", "Re: Etentje", "Prima.\n> Zal ik reserveren?"))
    zie("citaat: Engels wrote eraf", VoorstelRegels.zonderCitaat("Sounds good!\nOn Mon, 2 Nov 2026, Sam wrote:\n> Coffee?") == "Sounds good!")
    zie("citaat: iPhone-handtekening eraf", VoorstelRegels.zonderCitaat("Kom je?\n\nVerzonden vanaf mijn iPhone") == "Kom je?")
    zie("automatisch: no-reply+x", VoorstelRegels.isAutomatisch("X <no-reply+abc@x.com>") && VoorstelRegels.isAutomatisch("<nieuwsbrief@ah.nl>"))
    zie("automatisch: een mens niet", !VoorstelRegels.isAutomatisch("Priya <priya.shah@example.com>") && !VoorstelRegels.isAutomatisch("teamleider.anne@werk.nl"))
    // Wat mag Melo opruimen? Alleen archiveren, nooit verwijderen.
    typealias O = VoorstelRegels.Opruim
    zie("opruimen: nieuwsbrief met List-Unsubscribe", VoorstelRegels.opruimen(afzender: "NRC <redactie@nrc.nl>", onderwerp: "Het beste van de week", lijst: true) == O.nieuwsbrief)
    zie("opruimen: nieuwsbrief aan het onderwerp", VoorstelRegels.opruimen(afzender: "AH <nieuwsbrief@ah.nl>", onderwerp: "Je wekelijkse nieuwsbrief", lijst: false) == O.nieuwsbrief)
    zie("opruimen: reclame", VoorstelRegels.opruimen(afzender: "Zalando <info@zalando.nl>", onderwerp: "Tot 50% korting op jassen", lijst: true) == O.reclame)
    zie("opruimen: Black Friday", VoorstelRegels.opruimen(afzender: "Coolblue <nieuws@coolblue.nl>", onderwerp: "Black Friday begint nu", lijst: false) == O.reclame)
    zie("opruimen: pakket bezorgd", VoorstelRegels.opruimen(afzender: "PostNL <noreply@postnl.nl>", onderwerp: "Je pakket is bezorgd", lijst: false) == O.afgehandeld)
    zie("opruimen: delivered", VoorstelRegels.opruimen(afzender: "Amazon <shipment-tracking@amazon.nl>", onderwerp: "Delivered: your package", lijst: false) == O.afgehandeld)
    zie("opruimen: delivered van noreply", VoorstelRegels.opruimen(afzender: "Amazon <no-reply@amazon.nl>", onderwerp: "Delivered: your package", lijst: false) == O.afgehandeld)
    zie("opruimen: betaling ontvangen", VoorstelRegels.opruimen(afzender: "Tikkie <noreply@tikkie.me>", onderwerp: "Betaling ontvangen van Tom", lijst: false) == O.afgehandeld)
    zie("opruimen: nog onderweg niet", VoorstelRegels.opruimen(afzender: "PostNL <noreply@postnl.nl>", onderwerp: "Je pakket wordt vandaag bezorgd", lijst: false) == nil)
    zie("opruimen: korting van een vriend niet", VoorstelRegels.opruimen(afzender: "Tom <tom@gmail.com>", onderwerp: "Korting bij de bakker?", lijst: false) == nil)
    zie("opruimen: gewone mail van een mens niet", VoorstelRegels.opruimen(afzender: "Priya <priya@example.com>", onderwerp: "Eten op vrijdag?", lijst: false) == nil)
    zie("opruimen: beveiligingsmelding niet", VoorstelRegels.opruimen(afzender: "Google <no-reply@accounts.google.com>", onderwerp: "Beveiligingsmelding", lijst: false) == nil)
    // Antwoorden
    zie("knop ja", VoorstelRegels.antwoord("melo:ja:abc123def") == .ja("abc123def"))
    zie("knop nee", VoorstelRegels.antwoord("melo:nee:abc123def") == .nee("abc123def"))
    zie("getypt ja", VoorstelRegels.antwoord("Ja!") == .ja(nil) && VoorstelRegels.antwoord("nee") == .nee(nil))
    zie("ok telt niet", VoorstelRegels.antwoord("ok") == nil && VoorstelRegels.antwoord("prima") == nil)
    zie("een gewone vraag telt niet", VoorstelRegels.antwoord("Ja, maar wat eet ik vanavond?") == nil)
    // Verjaardagen (28 okt): wie is morgen jarig? Dinsdag 27 oktober 2026, 14:00.
    let k = Calendar.current, nu = k.date(from: DateComponents(year: 2026, month: 10, day: 27, hour: 14))!
    typealias P = Koppelingen.Persoon
    let mensen = [P(naam: "Tom Jansen", verjaardag: DateComponents(month: 10, day: 28)), P(naam: "Anne de Vries", verjaardag: DateComponents(year: 1968, month: 10, day: 28)),
                  P(naam: "Priya Shah", verjaardag: DateComponents(month: 10, day: 27)), P(naam: "Opa Henk", verjaardag: DateComponents(month: 2, day: 14)), P(naam: "Zonder datum")]
    let jarig = VoorstelRegels.jarigMorgen(mensen, nu: nu).map(\.naam)
    zie("verjaardag: alleen wie morgen jarig is, op naam", jarig == ["Anne de Vries", "Tom Jansen"], "\(jarig)")
    zie("verjaardag: vandaag jarig telt niet (dat is te laat)", !jarig.contains("Priya Shah"))
    let veel = (1...6).map { P(naam: "Mens \($0)", verjaardag: DateComponents(month: 10, day: 28)) }
    zie("verjaardag: hooguit drie per dag", VoorstelRegels.jarigMorgen(veel, nu: nu).count == 3)
    // Audit 18 nov: de poort ziet de echte duur, en Ja op een oude melding verzet niets meer als het niet meer klopt.
    let dag0 = Calendar.current.startOfDay(for: Date())
    func om(_ u: Int, _ m: Int = 0) -> Date { Calendar.current.date(bySettingHour: u, minute: m, second: 0, of: dag0)! }
    func it(_ id: String, _ a: Date, _ b: Date) -> VoorstelRegels.Item { .init(id: id, start: a, eind: b, verplaatsbaar: false) }
    let tv = VoorstelRegels.tijdvak(start: om(17, 30), duur: 2 * 3600)
    zie("tijdvak: echte duur (17:30–19:30)", tv.start == om(17, 30) && tv.end == om(19, 30))
    zie("tijdvak: oud voorstel zonder duur = 30 min", VoorstelRegels.tijdvak(start: om(10), duur: nil).duration == 30 * 60)
    zie("nog geldig: lege plek in de toekomst", VoorstelRegels.nogGeldig(start: om(11), duur: 3600, nu: om(9), anderen: [it("a", om(10), om(11))]))
    zie("niet meer geldig: tijd voorbij", !VoorstelRegels.nogGeldig(start: om(11), duur: 3600, nu: om(11, 5), anderen: []))
    zie("niet meer geldig: plek intussen bezet", !VoorstelRegels.nogGeldig(start: om(11), duur: 3600, nu: om(9), anderen: [it("nieuw", om(11, 30), om(12))]))
    zie("nog geldig: aansluitend is geen botsing", VoorstelRegels.nogGeldig(start: om(11), duur: 3600, nu: om(9), anderen: [it("na", om(12), om(13))]))
    var vb = Voorstel(id: "x", soort: .botsing, sleutel: "b:e:m:0", tekst: "", eventID: "e", nieuweStart: om(17, 30), wanneer: om(16))
    vb.duur = 2 * 3600
    zie("poort: regel \"niets na 18:00\" ziet het eind van de verzette afspraak",
        VoorstelPoort.handeling(vb).wanneer.first?.end == om(19, 30) && JouwRegels.verbiedt(.nietNa(18 * 60), VoorstelPoort.handeling(vb), kalender: .current))
    // 18 nov (Robin's schermafbeelding): geen "Goed zo?" meer op systeemmail; opruimen zonder vraag.
    zie("antwoord: eBay-zoekopdracht niet", !VoorstelRegels.vraagtAntwoord(afzender: "eBay <ebay@ebay.com>", onderwerp: "naruto n-085: Slechts 1 overeenkomst", inhoud: "Nog interesse?\n\nJe ontvangt deze e-mail omdat je een zoekopdracht hebt opgeslagen.", lijst: false))
    zie("antwoord: Mozilla Monitor niet", !VoorstelRegels.vraagtAntwoord(afzender: "Mozilla <monitor@mozilla.com>", onderwerp: "Geen datalekken gevonden", inhoud: "Wil je meer weten?\n\nYou’re receiving this email because you signed up. © 2026 Mozilla", lijst: false))
    zie("antwoord: vriend met gewone vraag blijft", VoorstelRegels.vraagtAntwoord(afzender: "Tom <tom@gmail.com>", onderwerp: "Logo", inhoud: "Wat vind je van dit logo?", lijst: false))
    zie("gelijk: adres en onderwerp, klein", VoorstelRegels.gelijk(afzender: "Mozilla <Monitor@mozilla.com>", onderwerp: " Geen lekken ") == "s:monitor@mozilla.com|geen lekken")
    zie("samen: 15 nieuwsbrieven en 5 reclame", VoorstelRegels.samen(["15 nieuwsbrieven", "5 reclame"]) == "15 nieuwsbrieven en 5 reclame")
    zie("zin: Ik heb 20 mails naar ‘Archief’ gezet", VoorstelRegels.opgeruimdZin(20, map: "Archief", delen: "15 nieuwsbrieven en 5 reclame") == "Ik heb 20 mails naar ‘Archief’ gezet: 15 nieuwsbrieven en 5 reclame.")
    print("\n\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}

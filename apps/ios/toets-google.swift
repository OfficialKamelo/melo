// Toets van Google Agenda en Google Drive (17 nov 2026, Gedeeld/Google.swift). Met een nagebootste Google (OAuth.nep): elk
// verzoek wordt bijgehouden (methode, adres, body), nooit het netwerk, nooit de echte Sleutelhanger (Sleutelhanger.geheugen),
// geen venster. Staten: niet geregistreerd, niet verbonden, verbonden; lijkt erop; tijdvakken; leeg; verlopen en ingetrokken.
// Draai: sh toets-google.sh
import Foundation
import SwiftUI


nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
  if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
}

/// De nagebootste Google: antwoorden per adres, en een logboek van elk verzoek.
final class NepGoogle: @unchecked Sendable {
  var log: [(m: String, url: String, body: String)] = []
  var agenda: [[String: Any]] = []
  var bestanden: [[String: Any]] = []
  var tokenAntwoord: [String: Any] = ["access_token": "tok2", "expires_in": 3600]
  var eerstGet401 = false
  var email = "robin@example.com"
  func antwoord(_ m: String, _ url: String, _ body: Data?) throws -> Any {
    log.append((m, url, body.map { String(decoding: $0, as: UTF8.self) } ?? ""))
    if url.hasPrefix("https://oauth2.googleapis.com/token") { return tokenAntwoord }
    if url.hasPrefix("https://oauth2.googleapis.com/revoke") { return [:] as [String: Any] }
    if url.hasPrefix("https://openidconnect.googleapis.com/v1/userinfo") { return ["email": email] }
    if eerstGet401 { eerstGet401 = false; throw ConnectorFout.dienst("401") }
    if url.hasPrefix(GoogleAgenda.api) {
      // Zoals Google: met q alleen afspraken met dat woord in de titel.
      if let q = URLComponents(string: url)?.queryItems?.first(where: { $0.name == "q" })?.value {
        return ["items": agenda.filter { ($0["summary"] as? String ?? "").localizedCaseInsensitiveContains(q) }]
      }
      return ["items": agenda]
    }
    if url.hasPrefix(GoogleDrive.api) { return ["files": bestanden] }
    throw ConnectorFout.dienst("onbekend adres \(url)")
  }
  var gets: [String] { log.filter { $0.m == "GET" }.map(\.url) }
}

func datum(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }
func ontsleuteld(_ u: String) -> String { u.removingPercentEncoding ?? u }

/// De rijen in Connections (rijen, alleen in de app): klaar of aan.
var rijen: [ConnectorDienst] { ConnectorDienst.allCases.filter { $0 != .agenda && ($0.klaar || $0.aan) } }

@main struct ToetsGoogle {
  @MainActor static func main() async {
    let k = Calendar.current
    let nu = datum("2026-11-17T09:00:00Z")   // dinsdag 17 nov, 10:00 in Amsterdam
    let vandaag = k.startOfDay(for: nu)
    let morgen = k.date(byAdding: .day, value: 1, to: vandaag)!
    let nep = NepGoogle()
    OAuth.nep = { m, u, b in try nep.antwoord(m, u, b) }
    Sleutelhanger.geheugen = [:]; ConnectorStand.geheugen = [:]
    let agendaRecht = Google.scope(.googleAgenda), driveRecht = Google.scope(.googleDrive)
    let weigering = try! NSRegularExpression(pattern: #"\b(dat kan ik niet|kan ik niet|i can'?t|kann ich nicht)\b"#, options: [.caseInsensitive])
    func weigert(_ z: String) -> Bool { weigering.firstMatch(in: z, range: NSRange(z.startIndex..., in: z)) != nil }

    // 0. Het advies uit de kaart: Drive alleen de namen (metadata), de agenda alleen lezen.
    check(agendaRecht == "https://www.googleapis.com/auth/calendar.readonly", "recht agenda = calendar.readonly")
    check(driveRecht == "https://www.googleapis.com/auth/drive.metadata.readonly", "recht Drive = drive.metadata.readonly")

    // 1. Niet geregistreerd (geen client-ID): komt eraan, geen kaart om te koppelen, geen verzoek.
    Gmail.toetsClientID = ""
    check(!ConnectorDienst.googleAgenda.klaar && !ConnectorDienst.googleDrive.klaar, "zonder client-ID niet klaar")
    check(ConnectorDienst.komtEraan(.googleDrive).contains("Google Drive komt eraan"), "komt eraan noemt Google Drive", ConnectorDienst.komtEraan(.googleDrive))
    check(ChatRoute.connector("wat staat er morgen in mijn google agenda", nu: nu) == nil, "zonder client-ID: geen kaart (nietBeschikbaar)")
    check(!rijen.contains(.googleAgenda), "zonder client-ID geen rij in Connections (App Review 2.1)")

    // 2. Geregistreerd, niet verbonden: koppelen met je vraag, geen verzoek naar Google.
    Gmail.toetsClientID = "123-abc.apps.googleusercontent.com"
    let vraagA = "wat staat er morgen in mijn google agenda?"
    check(!ConnectorDienst.googleAgenda.aan, "niet verbonden: agenda uit")
    check(ChatRoute.connector(vraagA, nu: nu) == .koppelEerst(.dienst(.googleAgenda), oorspronkelijkeVraag: vraagA), "niet verbonden = koppelEerst(Google Agenda)")
    check(ChatRoute.connector("zoek mijn cv in google drive", nu: nu) == .koppelEerst(.dienst(.googleDrive), oorspronkelijkeVraag: "zoek mijn cv in google drive"), "niet verbonden = koppelEerst(Google Drive)")
    let zin = ChatRoute.koppelZin(.dienst(.googleAgenda))
    check(zin.contains("Google Agenda") && !weigert(zin), "koppelzin noemt Google Agenda, geen weigering", zin)
    check(await Connectors.vastMetKaarten(vraagA, nu: nu) == nil, "niet verbonden: geen vast antwoord")
    check(Connectors.nietVerbonden(vraagA).map { $0.contains("Google Agenda") && !weigert($0) } ?? false, "nietVerbonden: verbind Google Agenda")
    check(nep.log.isEmpty, "niet verbonden: geen enkel verzoek naar Google", "\(nep.log.map(\.url))")
    check(rijen.contains(.googleAgenda) && rijen.contains(.googleDrive), "met client-ID: rijen in Connections")

    // 3. Inloggen: alleen het recht van de rij die je aanzet, erbij (incrementeel), met PKCE.
    let u1 = Google.inlogURL(id: "123-abc.apps.googleusercontent.com", dienst: .googleAgenda, challenge: "c", staat: "s", hint: nil).absoluteString
    check(ontsleuteld(u1).contains("scope=openid email \(agendaRecht)") || ontsleuteld(u1).contains("scope=openid+email+\(agendaRecht)"), "inlog: openid email + alleen agenda", ontsleuteld(u1))
    check(!u1.contains("gmail") && !u1.contains("drive"), "inlog agenda vraagt geen Gmail of Drive")
    check(u1.contains("include_granted_scopes=true") && u1.contains("code_challenge_method=S256") && u1.contains("prompt=select_account"), "incrementeel, PKCE, account kiezen")
    check(u1.contains("redirect_uri=com.googleusercontent.apps.123-abc:/oauth2redirect"), "redirect = omgekeerde client-ID", u1)
    let u2 = Google.inlogURL(id: "123-abc.apps.googleusercontent.com", dienst: .googleDrive, challenge: "c", staat: "s", hint: "robin@example.com").absoluteString
    check(u2.contains("login_hint=robin@example.com") && !u2.contains("select_account"), "recht erbij: zelfde account (login_hint)")

    // Het tokenantwoord bewaren: adres en rechten.
    try? await Google.bewaar(antwoord: ["access_token": "tok", "refresh_token": "ref", "expires_in": 3600, "scope": "openid email \(agendaRecht)"], vorige: nil)
    let s1 = Sleutelhanger.lees(.google)
    check(s1?.account == "robin@example.com" && s1?.rechten?.contains(agendaRecht) == true, "bewaard: adres en recht", "\(String(describing: s1))")
    Google.zetAan(.googleAgenda)
    check(ConnectorDienst.googleAgenda.aan && !ConnectorDienst.googleDrive.aan && !ConnectorDienst.gmail.aan, "alleen Google Agenda aan, Drive en Gmail niet")
    // Drive erbij: Google geeft de rechten samen terug.
    try? await Google.bewaar(antwoord: ["access_token": "tok", "expires_in": 3600, "scope": "openid email \(agendaRecht) \(driveRecht)"], vorige: s1)
    Google.zetAan(.googleDrive)
    check(ConnectorDienst.googleAgenda.aan && ConnectorDienst.googleDrive.aan, "agenda en Drive aan met één login")
    check(Sleutelhanger.lees(.google)?.vernieuw == "ref", "vernieuwsleutel blijft als Google geen nieuwe geeft")
    // Recht uitgevinkt op het scherm van Google: niet aan, eerlijke zin.
    ConnectorStand.zet(.gmail, true)
    check(!ConnectorDienst.gmail.aan, "Gmail aangezet maar geen recht van Google: uit")
    check(Connectors.fout(.gmail, ConnectorFout.dienst("geen-recht")).contains("vinkje"), "geen recht: zin over het vinkje")
    ConnectorStand.zet(.gmail, false)

    // 4. Verbonden: Google Agenda.
    nep.log = []
    nep.agenda = [
      ["summary": "Tandarts", "start": ["dateTime": "2026-11-18T09:00:00+01:00"], "end": ["dateTime": "2026-11-18T10:30:00+01:00"], "location": "Utrecht", "htmlLink": "https://www.google.com/calendar/event?eid=abc"],
      ["summary": "Stand-up", "start": ["dateTime": "2026-11-18T11:00:00+01:00"], "end": ["dateTime": "2026-11-18T12:00:00+01:00"], "htmlLink": "https://evil.example/phish"],
      ["summary": "Werk blokkeren (beschikbaar)", "start": ["dateTime": "2026-11-18T13:00:00+01:00"], "end": ["dateTime": "2026-11-18T17:00:00+01:00"], "transparency": "transparent"],
      ["summary": "Verjaardag Sanne", "start": ["date": "2026-11-18"], "end": ["date": "2026-11-19"]],
      ["summary": "Afgezegd", "status": "cancelled", "start": ["dateTime": "2026-11-18T15:00:00+01:00"], "end": ["dateTime": "2026-11-18T16:00:00+01:00"]],
    ]
    let aanRoute = ChatRoute.connector(vraagA, nu: nu)
    if case .connector(.dienst(.googleAgenda), let q)? = aanRoute { check(GoogleAgenda.herken(q, nu: nu) != nil, "verbonden: de connector herkent \"\(q)\"") }
    else { check(false, "verbonden = connector(Google Agenda)", "\(String(describing: aanRoute))") }
    let a1 = await Connectors.vastMetKaarten(vraagA, nu: nu)
    check(a1?.tekst.contains("Tandarts") == true && a1?.tekst.contains("Stand-up") == true && a1?.tekst.contains("Verjaardag Sanne") == true, "morgen: de afspraken", a1?.tekst ?? "nil")
    check(a1?.tekst.contains("Afgezegd") == false, "afgezegde afspraak niet getoond")
    check(a1.map { ($0.tekst.range(of: "Tandarts")?.lowerBound ?? $0.tekst.endIndex) < ($0.tekst.range(of: "Stand-up")?.lowerBound ?? $0.tekst.startIndex) } ?? false, "op begintijd")
    check(a1?.kaarten.count == 1 && a1?.kaarten.first?.link.hasPrefix("https://www.google.com/") == true, "alleen een link van google.com wordt een knop", "\(a1?.kaarten.map(\.link) ?? [])")
    let g1 = nep.gets.first ?? ""
    let f = ISO8601DateFormatter()
    check(g1.hasPrefix(GoogleAgenda.api) && ontsleuteld(g1).contains("timeMin=\(f.string(from: morgen))") && ontsleuteld(g1).contains("timeMax=\(f.string(from: morgen.addingTimeInterval(86400)))"), "tijdvak morgen in het verzoek", ontsleuteld(g1))
    check(g1.contains("singleEvents=true") && g1.contains("orderBy=startTime"), "herhalingen uitgeschreven, op begintijd")

    // Tijdvakken.
    func tijdvak(_ t: String) -> DateInterval? { if case .lijst(let p)? = GoogleAgenda.herken(t, nu: nu) { return p }; return nil }
    check(tijdvak("wat heb ik vandaag in google agenda") == DateInterval(start: vandaag, duration: 86400), "vandaag")
    check(tijdvak("wat staat er deze week in mijn google calendar") == DateInterval(start: vandaag, duration: 7 * 86400), "deze week: vandaag + 7 dagen")
    check(tijdvak("what's in my google calendar next week") == DateInterval(start: datum("2026-11-22T23:00:00Z"), duration: 7 * 86400), "next week: maandag 23 nov", "\(String(describing: tijdvak("what's in my google calendar next week")))")
    check(tijdvak("wat heb ik vrijdag in mijn google agenda") == DateInterval(start: k.date(byAdding: .day, value: 3, to: vandaag)!, duration: 86400), "vrijdag = 20 nov")
    check(tijdvak("was steht morgen in meinem google kalender") == DateInterval(start: morgen, duration: 86400), "DE: morgen")
    check(tijdvak("wat staat er in mijn google agenda") == DateInterval(start: vandaag, duration: 86400), "zonder dag: vandaag")

    // Vrije tijd: de beschikbare blokkade en de hele dag houden je niet bezet.
    nep.log = []
    let vrijVraag = "wanneer heb ik morgen een uur vrij in mijn google agenda?"
    check(GoogleAgenda.herken(vrijVraag, nu: nu) == .vrij(DateInterval(start: morgen, duration: 86400), minuten: 60), "vrij: morgen, 60 minuten", "\(String(describing: GoogleAgenda.herken(vrijVraag, nu: nu)))")
    check(ChatRoute.ordenen(vrijVraag, nu: nu) == nil, "vrij met Google Agenda gaat niet naar Apple Agenda (ordenen)")
    check(ChatRoute.ordenen("wanneer heb ik morgen een uur vrij?", nu: nu) != nil, "vrij zonder Google blijft Apple Agenda")
    let v = await Connectors.vastMetKaarten(vrijVraag, nu: nu)
    check(v?.tekst.contains("Vrij in je Google Agenda") == true && v?.tekst.contains("12:00") == true && v?.tekst.contains("10:30–") == false, "vrij: eerste uur om 12:00 (10:30–11:00 te kort)", v?.tekst ?? "nil")
    // Wanneer is X.
    nep.log = []
    let wVraag = "wanneer is de tandarts in mijn google agenda?"
    check(GoogleAgenda.herken(wVraag, nu: nu) == .wanneer("tandarts"), "wanneer: zoekwoord tandarts", "\(String(describing: GoogleAgenda.herken(wVraag, nu: nu)))")
    check(GoogleAgenda.herken("when is my dentist appointment in google calendar", nu: nu) == .wanneer("dentist appointment"), "when (EN)")
    let w = await Connectors.vastMetKaarten(wVraag, nu: nu)
    check(w?.tekst.contains("Tandarts") == true, "wanneer: de afspraak", w?.tekst ?? "nil")
    check(ontsleuteld(nep.gets.first ?? "").contains("q=tandarts") && ontsleuteld(nep.gets.first ?? "").contains("timeMin=\(f.string(from: nu))"), "wanneer: zoekt vanaf nu", ontsleuteld(nep.gets.first ?? ""))
    // Leeg.
    nep.agenda = []
    let leeg = await Connectors.vastMetKaarten(vraagA, nu: nu)
    check(leeg?.tekst == "In je Google Agenda staat morgen niets.", "leeg: morgen niets", leeg?.tekst ?? "nil")
    let leegW = await Connectors.vastMetKaarten(wVraag, nu: nu)
    check(leegW?.tekst.contains("niets met \"tandarts\"") == true, "leeg: wanneer vond niets", leegW?.tekst ?? "nil")

    // 5. Verbonden: Google Drive.
    nep.log = []
    nep.bestanden = [
      ["id": "1", "name": "Offerte Jansen.pdf", "mimeType": "application/pdf", "modifiedTime": "2026-11-10T08:00:00Z", "webViewLink": "https://drive.google.com/file/d/1/view"],
      ["id": "2", "name": "Offerte oud", "mimeType": "application/vnd.google-apps.document", "modifiedTime": "2026-10-01T08:00:00Z", "webViewLink": "javascript:alert(1)"],
    ]
    let dVraag = "zoek de offerte in mijn google drive"
    check(GoogleDrive.herken(dVraag) == .zoek("offerte"), "Drive: zoek offerte", "\(String(describing: GoogleDrive.herken(dVraag)))")
    let d = await Connectors.vastMetKaarten(dVraag, nu: nu)
    check(d?.tekst.contains("Offerte Jansen.pdf") == true && d?.tekst.contains("Google Drive") == true, "Drive: de bestanden", d?.tekst ?? "nil")
    check(d?.kaarten.count == 2 && d?.kaarten.first?.url != nil && d?.kaarten.last?.url == nil, "Drive: Open alleen met een link van Google", "\(d?.kaarten.map(\.link) ?? [])")
    let gd = ontsleuteld(nep.gets.first ?? "")
    check(gd.contains("name contains 'offerte'") && gd.contains("trashed = false") && gd.contains("mimeType != 'application/vnd.google-apps.folder'"), "Drive: zoeken op naam, geen prullenbak of mappen", gd)
    check(!gd.contains("fullText") && !gd.contains("alt=media") && !gd.contains("export"), "Drive: geen inhoud gevraagd (metadata)")
    nep.log = []
    check(GoogleDrive.herken("wat zijn mijn recente bestanden in google drive") == .recent, "Drive: recent")
    check(GoogleDrive.herken("what's in my google drive") == .recent, "Drive: what's in")
    _ = await Connectors.vastMetKaarten("wat zijn mijn recente bestanden in google drive", nu: nu)
    check(ontsleuteld(nep.gets.first ?? "").contains("orderBy=modifiedTime desc"), "Drive recent: nieuwste eerst")
    nep.bestanden = []
    let dLeeg = await Connectors.vastMetKaarten(dVraag, nu: nu)
    check(dLeeg?.tekst == "In Google Drive vond ik niets.", "Drive leeg", dLeeg?.tekst ?? "nil")
    // Een bestandsvraag zonder naam met alleen Drive verbonden: naar Drive, met een zin die Drive herkent.
    let zonderNaam = ChatRoute.connector("waar is mijn huurcontract", nu: nu, staat: { $0 == .dienst(.googleDrive) ? .aan : .uit })
    if case .connector(.dienst(.googleDrive), let q)? = zonderNaam { check(GoogleDrive.herken(q) == .zoek("huurcontract"), "zonder naam → Drive: \"\(q)\"", "\(String(describing: GoogleDrive.herken(q)))") }
    else { check(false, "zonder naam, alleen Drive verbonden = Drive", "\(String(describing: zonderNaam))") }

    // 6. Alleen lezen: elk verzoek aan een Google-API is GET.
    nep.log = []
    for t in [vraagA, vrijVraag, wVraag, dVraag, "wat zijn mijn recente bestanden in google drive"] { _ = await Connectors.vastMetKaarten(t, nu: nu); _ = await Connectors.aanwijzing(t, nu: nu) }
    let api = nep.log.filter { $0.url.hasPrefix("https://www.googleapis.com/") }
    check(!api.isEmpty && api.allSatisfy { $0.m == "GET" && $0.body.isEmpty }, "alleen GET zonder body", "\(api.filter { $0.m != "GET" }.map(\.url))")

    // 7. Lijkt erop: geen connectorvraag, geen kaart, geen verzoek.
    nep.log = []
    for t in ["wat is google agenda?", "is google drive veilig?", "wat kost google drive?", "hoe deel ik mijn google agenda met mijn partner?", "how do I share a folder in google drive",
              "zet morgen om 10 uur tandarts in mijn google agenda", "maak een google doc met mijn boodschappen", "deel de offerte uit mijn google drive met Priya",
              "wat staat er morgen in mijn agenda?", "google maps route naar huis", "google even hoe laat het is in Tokio", "mijn google account is gehackt",
              "verwijder de tandarts uit mijn google agenda", "upload mijn cv naar google drive", "google drive is vol, wat nu?"] {
      let r = ChatRoute.connector(t, nu: nu, staat: { _ in .aan })
      let googleRoute: Bool = { if case .connector(.dienst(let x), _)? = r { return x.google && x != .gmail }; if case .koppelEerst(.dienst(let x), _)? = r { return x.google && x != .gmail }; return false }()
      check(!googleRoute, "lijkt erop: \(t)", "\(String(describing: r))")
      check(GoogleAgenda.herken(t, nu: nu) == nil && GoogleDrive.herken(t) == nil, "lijkt erop, Agenda en Drive lezen niet: \(t)")
    }
    let lijktLog = nep.log.filter { $0.url.hasPrefix("https://www.googleapis.com/") }
    check(lijktLog.isEmpty, "lijkt erop: geen verzoek", "\(lijktLog.map(\.url))")
    for t in ["zet morgen om 10 uur tandarts in mijn google agenda", "maak een google doc met mijn boodschappen", "upload mijn cv naar google drive", "verwijder de tandarts uit mijn google agenda"] {
      check(await Connectors.vastMetKaarten(t, nu: nu) == nil, "schrijfopdracht: geen leesantwoord van Google: \(t)")
    }

    // 8. Verlopen: de sleutel wordt vernieuwd (POST naar de tokenplek, met refresh_token), daarna lezen.
    nep.log = []
    nep.agenda = [["summary": "Tandarts", "start": ["dateTime": "2026-11-18T09:00:00+01:00"], "end": ["dateTime": "2026-11-18T10:00:00+01:00"]]]
    var s = Sleutelhanger.lees(.google)!; s.tot = nu.addingTimeInterval(-3600); s.tot = Date().addingTimeInterval(-60); Sleutelhanger.bewaar(s, .google)
    nep.tokenAntwoord = ["access_token": "tok2", "expires_in": 3600]
    let ve = await Connectors.vastMetKaarten(vraagA, nu: nu)
    let vern = nep.log.filter { $0.url.hasPrefix(Google.token) }
    check(ve?.tekst.contains("Tandarts") == true && vern.count == 1 && vern[0].body.contains("grant_type=refresh_token") && vern[0].body.contains("refresh_token=ref"), "verlopen: één keer vernieuwd, dan gelezen", "\(vern.map(\.body)) \(ve?.tekst ?? "nil")")
    check(Sleutelhanger.lees(.google)?.toegang == "tok2" && Sleutelhanger.lees(.google)?.rechten?.contains(driveRecht) == true, "nieuwe sleutel bewaard, rechten blijven")
    // 401 terwijl de sleutel nog geldig leek: één keer vernieuwen en opnieuw.
    nep.log = []; nep.eerstGet401 = true
    let na401 = await Connectors.vastMetKaarten(vraagA, nu: nu)
    check(na401?.tekst.contains("Tandarts") == true && nep.log.filter { $0.url.hasPrefix(Google.token) }.count == 1 && nep.gets.count == 2, "401: vernieuwd en één keer opnieuw", "\(nep.log.map(\.url))")
    // Ingetrokken: Google weigert de vernieuwsleutel. Eerlijk: opnieuw verbinden, geen weigering, geen "niets gevonden".
    s = Sleutelhanger.lees(.google)!; s.tot = Date().addingTimeInterval(-60); Sleutelhanger.bewaar(s, .google)
    nep.tokenAntwoord = ["error": "invalid_grant", "error_description": "Token has been expired or revoked."]
    nep.log = []
    let ing = await Connectors.vastMetKaarten(vraagA, nu: nu)
    check(ing?.tekst.contains("Verbind Google Agenda opnieuw") == true && !weigert(ing?.tekst ?? "") && ing?.tekst.contains("niets") == false, "ingetrokken: verbind opnieuw", ing?.tekst ?? "nil")
    check(nep.gets.isEmpty, "ingetrokken: geen leesverzoek met een oude sleutel")
    let ingD = await Connectors.vastMetKaarten(dVraag, nu: nu)
    check(ingD?.tekst.contains("Verbind Google Drive opnieuw") == true, "ingetrokken (Drive): verbind opnieuw", ingD?.tekst ?? "nil")

    // 9. Ontkoppelen: één dienst uit houdt de login voor de andere; de laatste uit trekt hem in bij Google.
    nep.log = []
    Google.ontkoppel(.googleAgenda)
    check(!ConnectorDienst.googleAgenda.aan && ConnectorDienst.googleDrive.aan && Sleutelhanger.lees(.google) != nil, "agenda uit: Drive blijft, login blijft")
    Google.ontkoppel(.googleDrive)
    try? await Task.sleep(nanoseconds: 300_000_000)
    check(Sleutelhanger.lees(.google) == nil && !ConnectorDienst.googleDrive.aan, "laatste uit: login weg")
    check(nep.log.contains { $0.url.hasPrefix("https://oauth2.googleapis.com/revoke") && $0.body.contains("token=ref") }, "laatste uit: ingetrokken bij Google", "\(nep.log.map(\.url))")

    // 10. Een Gmail-login van vóór 17 nov (zonder rechten): Gmail aan, de agenda niet; ook uit oude JSON te lezen.
    let oud = #"{"toegang":"t","vernieuw":"r","tot":800000000,"account":"oud@example.com"}"#
    let oudS = try? JSONDecoder().decode(Sleutels.self, from: Data(oud.utf8))
    check(oudS != nil && oudS?.rechten == nil, "oude sleutel zonder rechten leest nog")
    Sleutelhanger.bewaar(Sleutels(toegang: "t", vernieuw: "r", tot: Date().addingTimeInterval(3600), account: "oud@example.com"), .google)
    check(ConnectorDienst.gmail.aan && !ConnectorDienst.googleAgenda.aan && !ConnectorDienst.googleDrive.aan, "oude Gmail-login: Gmail aan, agenda en Drive niet")
    // Ander account gekozen bij een recht erbij: niets van het oude account mee.
    ConnectorStand.zet(.googleDrive, true)
    nep.email = "ander@example.com"
    try? await Google.bewaar(antwoord: ["access_token": "tokX", "refresh_token": "refX", "expires_in": 3600, "scope": "openid email \(agendaRecht)"], vorige: Sleutelhanger.lees(.google))
    check(Sleutelhanger.lees(.google)?.account == "ander@example.com" && Sleutelhanger.lees(.google)?.vernieuw == "refX" && !ConnectorStand.aan(.googleDrive), "ander account: oude keuzes en sleutel weg")

    // 11. KoppelWacht: je vraag gaat na koppelen van precies die connector één keer opnieuw.
    KoppelWacht.zet(.dienst(.googleAgenda), vraagA, nu: nu)
    check(KoppelWacht.neem(na: .dienst(.gmail), nu: nu) == nil, "KoppelWacht: niet na Gmail")
    check(KoppelWacht.neem(na: .dienst(.googleAgenda), nu: nu) == vraagA, "KoppelWacht: wel na Google Agenda")
    check(KoppelWacht.neem(na: .dienst(.googleAgenda), nu: nu) == nil, "KoppelWacht: één keer")
    check(!weigert(ChatRoute.doorvraag(.dienst(.googleDrive))) && ChatRoute.doorvraag(.dienst(.googleDrive)).contains("Google Drive"), "doorvraag Drive")

    // 12. De Google-rijen uit Toetsen/connector-zinnen.tsv (dezelfde drie staten als toets-scenarios deel 4).
    let tsv = (try? String(contentsOf: URL(fileURLWithPath: "Toetsen/connector-zinnen.tsv"), encoding: .utf8)) ?? ""
    var rijenGoogle = 0
    for regel in tsv.split(separator: "\n") {
      let k = regel.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard k.count >= 4, let dd = ["googleagenda": ConnectorDienst.googleAgenda, "googledrive": .googleDrive][k[0]] else { continue }
      rijenGoogle += 1
      let d = ConnectorDoel.dienst(dd), zin = k[3], id = "tsv \(k[0])/\(k[1]) \(zin)"
      let aan = ChatRoute.connector(zin, nu: nu, staat: { _ in .aan }), uit = ChatRoute.connector(zin, nu: nu, staat: { _ in .uit })
      if k[2] == "a" { check(aan == nil && uit == nil && GoogleAgenda.herken(zin, nu: nu) == nil && GoogleDrive.herken(zin) == nil, "\(id): over de dienst gaat door", "\(String(describing: aan))"); continue }
      guard case .connector(let x, let q)? = aan, x == d else { check(false, "\(id): verbonden = \(k[0])", "\(String(describing: aan))"); continue }
      check(uit == .koppelEerst(d, oorspronkelijkeVraag: zin), "\(id): niet verbonden = koppelEerst")
      check(dd == .googleAgenda ? GoogleAgenda.herken(q, nu: nu) != nil : GoogleDrive.herken(q) != nil, "\(id): de connector herkent \"\(q)\"")
    }
    check(rijenGoogle >= 20, "tsv: Google-rijen gelezen (\(rijenGoogle))")

    OAuth.nep = nil
    print("toets-google: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

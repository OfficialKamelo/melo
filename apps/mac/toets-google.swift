// Toets van Google Agenda en Google Drive op de Mac (17 nov 2026, Google.swift), gelijk met melo-ios toets-google.swift. Een
// nagebootste Google (OAuth.nep) houdt elk verzoek bij (methode, adres, body); nooit het netwerk, nooit de echte Sleutelhanger
// (Sleutelhanger.geheugen), geen venster. Op de Mac gaat wat Google teruggeeft als achtergrond naar het model: de toets kijkt
// naar die achtergrond (Connectors.aanwijzing) en naar de weg (ChatRoute.connector).
// Draai: sh toets-google.sh
import Foundation
import SwiftUI

enum Proef { static let zonderKoppelingen = false; static var args: [String] { CommandLine.arguments } }
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
  if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
}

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

@main struct ToetsGoogle {
  @MainActor static func main() async {
    let k = Calendar.current
    let nu = datum("2026-11-17T09:00:00Z")   // dinsdag 17 nov, 10:00 in Amsterdam
    let vandaag = k.startOfDay(for: nu)
    let morgen = k.date(byAdding: .day, value: 1, to: vandaag)!
    let nep = NepGoogle()
    OAuth.nep = { m, u, b in try nep.antwoord(m, u, b) }
    Sleutelhanger.geheugen = [:]; DienstStand.geheugen = [:]
    let agendaRecht = Google.scope(.googleAgenda), driveRecht = Google.scope(.googleDrive)
    let weigering = try! NSRegularExpression(pattern: #"\b(dat kan ik niet|kan ik niet|i can'?t|kann ich nicht)\b"#, options: [.caseInsensitive])
    func weigert(_ z: String) -> Bool { weigering.firstMatch(in: z, range: NSRange(z.startIndex..., in: z)) != nil }
    let f = ISO8601DateFormatter()

    check(agendaRecht == "https://www.googleapis.com/auth/calendar.readonly", "recht agenda = calendar.readonly")
    check(driveRecht == "https://www.googleapis.com/auth/drive.metadata.readonly", "recht Drive = drive.metadata.readonly")
    check(Google.scope(.outlook).isEmpty, "geen Google-recht voor andere diensten")

    // 1. Niet geregistreerd.
    Google.toetsClientID = ""
    check(!ConnectorDienst.googleAgenda.klaar && !ConnectorDienst.googleDrive.klaar, "zonder client-ID niet klaar")
    check(ChatRoute.connector("wat staat er morgen in mijn google agenda", nu: nu) == nil, "zonder client-ID: geen kaart (nietBeschikbaar)")

    // 2. Niet verbonden.
    Google.toetsClientID = "123-abc.apps.googleusercontent.com"
    let vraagA = "wat staat er morgen in mijn google agenda?"
    check(ChatRoute.connector(vraagA, nu: nu) == .koppelEerst(.dienst(.googleAgenda), oorspronkelijkeVraag: vraagA), "niet verbonden = koppelEerst(Google Agenda)")
    check(ChatRoute.connector("zoek mijn cv in google drive", nu: nu) == .koppelEerst(.dienst(.googleDrive), oorspronkelijkeVraag: "zoek mijn cv in google drive"), "niet verbonden = koppelEerst(Google Drive)")
    check(ChatRoute.koppelZin(.dienst(.googleAgenda)).contains("Google Agenda") && !weigert(ChatRoute.koppelZin(.dienst(.googleAgenda))), "koppelzin noemt Google Agenda")
    check(await Connectors.aanwijzing(vraagA, nu: nu) == nil, "niet verbonden: geen achtergrond")
    check(Connectors.nietVerbonden(vraagA).map { $0.contains("Google Agenda") && !weigert($0) } ?? false, "nietVerbonden: verbind Google Agenda")
    check(nep.log.isEmpty, "niet verbonden: geen verzoek naar Google", "\(nep.log.map(\.url))")

    // 3. Inloggen: alleen het recht van de rij die je aanzet.
    let u1 = Google.inlogURL(id: "123-abc.apps.googleusercontent.com", dienst: .googleAgenda, challenge: "c", staat: "s", hint: nil).absoluteString
    check(ontsleuteld(u1).contains("openid email \(agendaRecht)") && !u1.contains("drive") && !u1.contains("gmail"), "inlog: openid email + alleen agenda", ontsleuteld(u1))
    check(u1.contains("include_granted_scopes=true") && u1.contains("code_challenge_method=S256") && u1.contains("prompt=select_account") && u1.contains("state=s"), "incrementeel, PKCE, state, account kiezen")
    check(u1.contains("redirect_uri=com.googleusercontent.apps.123-abc:/oauth2redirect"), "redirect = omgekeerde client-ID")
    let u2 = Google.inlogURL(id: "123-abc.apps.googleusercontent.com", dienst: .googleDrive, challenge: "c", staat: "s", hint: "robin@example.com").absoluteString
    check(u2.contains("login_hint=robin@example.com") && !u2.contains("select_account"), "recht erbij: login_hint")
    try? await Google.bewaar(antwoord: ["access_token": "tok", "refresh_token": "ref", "expires_in": 3600, "scope": "openid email \(agendaRecht)"], vorige: nil)
    check(Sleutelhanger.lees(.google)?.account == "robin@example.com", "bewaard met adres")
    Google.zetAan(.googleAgenda)
    check(ConnectorDienst.googleAgenda.aan && !ConnectorDienst.googleDrive.aan, "alleen Google Agenda aan")
    DienstStand.zet("googleDrive", true)
    check(!ConnectorDienst.googleDrive.aan, "Drive aangezet zonder recht van Google: uit")
    check(Connectors.foutZin(.googleDrive, fout: ConnectorFout.dienst("geen-recht")).contains("vinkje"), "geen recht: zin over het vinkje")
    try? await Google.bewaar(antwoord: ["access_token": "tok", "expires_in": 3600, "scope": "openid email \(agendaRecht) \(driveRecht)"], vorige: Sleutelhanger.lees(.google))
    check(ConnectorDienst.googleAgenda.aan && ConnectorDienst.googleDrive.aan && Sleutelhanger.lees(.google)?.vernieuw == "ref", "agenda en Drive aan met één login")

    // 4. Agenda.
    nep.log = []
    nep.agenda = [
      ["summary": "Tandarts", "start": ["dateTime": "2026-11-18T09:00:00+01:00"], "end": ["dateTime": "2026-11-18T10:30:00+01:00"], "location": "Utrecht", "htmlLink": "https://www.google.com/calendar/event?eid=abc"],
      ["summary": "Stand-up", "start": ["dateTime": "2026-11-18T11:00:00+01:00"], "end": ["dateTime": "2026-11-18T12:00:00+01:00"], "htmlLink": "https://evil.example/phish"],
      ["summary": "Werk blokkeren (beschikbaar)", "start": ["dateTime": "2026-11-18T13:00:00+01:00"], "end": ["dateTime": "2026-11-18T17:00:00+01:00"], "transparency": "transparent"],
      ["summary": "Verjaardag Sanne", "start": ["date": "2026-11-18"], "end": ["date": "2026-11-19"]],
      ["summary": "Afgezegd", "status": "cancelled", "start": ["dateTime": "2026-11-18T15:00:00+01:00"], "end": ["dateTime": "2026-11-18T16:00:00+01:00"]],
    ]
    if case .connector(.dienst(.googleAgenda), let q)? = ChatRoute.connector(vraagA, nu: nu) { check(GoogleAgenda.herken(q, nu: nu) != nil, "verbonden: de connector herkent \"\(q)\"") }
    else { check(false, "verbonden = connector(Google Agenda)") }
    let a1 = await Connectors.aanwijzing(vraagA, nu: nu) ?? ""
    check(a1.contains("Tandarts") && a1.contains("Stand-up") && a1.contains("Verjaardag Sanne") && !a1.contains("Afgezegd"), "morgen: de afspraken, zonder afgezegde", a1)
    check(a1.contains("https://www.google.com/calendar") && !a1.contains("evil.example"), "alleen links van google.com")
    check(a1.contains("Google Agenda (robin@example.com)"), "bron met account")
    let g1 = ontsleuteld(nep.gets.first ?? "")
    check(g1.contains("timeMin=\(f.string(from: morgen))") && g1.contains("timeMax=\(f.string(from: morgen.addingTimeInterval(86400)))") && g1.contains("singleEvents=true"), "tijdvak morgen in het verzoek", g1)
    func tijdvak(_ t: String) -> DateInterval? { if case .lijst(let p)? = GoogleAgenda.herken(t, nu: nu) { return p }; return nil }
    check(tijdvak("wat heb ik vandaag in google agenda") == DateInterval(start: vandaag, duration: 86400), "vandaag")
    check(tijdvak("wat staat er deze week in mijn google calendar") == DateInterval(start: vandaag, duration: 7 * 86400), "deze week")
    check(tijdvak("what's in my google calendar next week") == DateInterval(start: datum("2026-11-22T23:00:00Z"), duration: 7 * 86400), "next week: maandag 23 nov")
    check(tijdvak("wat heb ik vrijdag in mijn google agenda") == DateInterval(start: k.date(byAdding: .day, value: 3, to: vandaag)!, duration: 86400), "vrijdag = 20 nov")
    check(tijdvak("wat staat er in mijn google agenda") == DateInterval(start: vandaag, duration: 86400), "zonder dag: vandaag")
    // Vrije tijd.
    let vrijVraag = "wanneer heb ik morgen een uur vrij in mijn google agenda?"
    check(GoogleAgenda.herken(vrijVraag, nu: nu) == .vrij(DateInterval(start: morgen, duration: 86400), minuten: 60), "vrij: morgen, 60 minuten")
    DienstStand.zet("agenda", true); Sleutelhanger.geheugen?[.microsoft] = Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "werk@example.nl")
    check(ChatRoute.ordenen(vrijVraag, nu: nu) == nil, "vrij met Google Agenda niet naar de Outlook-agenda (ordenen)")
    check(ChatRoute.ordenen("wanneer heb ik morgen een uur vrij?", nu: nu) != nil, "vrij zonder Google blijft de Outlook-agenda")
    DienstStand.zet("agenda", false); Sleutelhanger.geheugen?[.microsoft] = nil
    let v = await Connectors.aanwijzing(vrijVraag, nu: nu) ?? ""
    check(v.contains("vrije stukken van 60 minuten") && v.contains("12:00") && !v.contains("10:30–"), "vrij: eerste uur om 12:00", v)
    // Wanneer is X.
    nep.log = []
    let wVraag = "wanneer is de tandarts in mijn google agenda?"
    check(GoogleAgenda.herken(wVraag, nu: nu) == .wanneer("tandarts"), "wanneer: tandarts")
    let w = await Connectors.aanwijzing(wVraag, nu: nu) ?? ""
    check(w.contains("Tandarts") && !w.contains("Stand-up"), "wanneer: de afspraak", w)
    check(ontsleuteld(nep.gets.first ?? "").contains("q=tandarts") && ontsleuteld(nep.gets.first ?? "").contains("timeMin=\(f.string(from: nu))"), "wanneer: zoekt vanaf nu")
    // Leeg.
    nep.agenda = []
    let leeg = await Connectors.aanwijzing(vraagA, nu: nu) ?? ""
    check(leeg.contains("geen") && leeg.contains("verzin niets"), "leeg: eerlijk dat er niets is", leeg)

    // 5. Drive.
    nep.log = []
    nep.bestanden = [
      ["id": "1", "name": "Offerte Jansen.pdf", "mimeType": "application/pdf", "modifiedTime": "2026-11-10T08:00:00Z", "webViewLink": "https://drive.google.com/file/d/1/view"],
      ["id": "2", "name": "Offerte oud", "mimeType": "application/vnd.google-apps.document", "modifiedTime": "2026-10-01T08:00:00Z", "webViewLink": "javascript:alert(1)"],
    ]
    let dVraag = "zoek de offerte in mijn google drive"
    check(GoogleDrive.herken(dVraag) == .zoek("offerte"), "Drive: zoek offerte")
    let d = await Connectors.aanwijzing(dVraag, nu: nu) ?? ""
    check(d.contains("Offerte Jansen.pdf") && d.contains("https://drive.google.com/file/d/1/view") && !d.contains("javascript:"), "Drive: bestanden met link van Google", d)
    let gd = ontsleuteld(nep.gets.first ?? "")
    check(gd.contains("name contains 'offerte'") && gd.contains("trashed = false") && !gd.contains("fullText") && !gd.contains("alt=media"), "Drive: op naam, geen inhoud", gd)
    nep.log = []
    check(GoogleDrive.herken("wat zijn mijn recente bestanden in google drive") == .recent, "Drive: recent")
    _ = await Connectors.aanwijzing("wat zijn mijn recente bestanden in google drive", nu: nu)
    check(ontsleuteld(nep.gets.first ?? "").contains("orderBy=modifiedTime desc"), "Drive recent: nieuwste eerst")
    let zonderNaam = ChatRoute.connector("waar is die pdf van de huur", nu: nu, staat: { $0 == .dienst(.googleDrive) ? .aan : .uit })
    if case .connector(.dienst(.googleDrive), let q)? = zonderNaam { check(GoogleDrive.herken(q) == .zoek("huur"), "zonder naam → Drive: \"\(q)\"") }
    else { check(false, "zonder naam, alleen Drive verbonden = Drive", "\(String(describing: zonderNaam))") }

    // 6. Alleen GET.
    nep.log = []
    for t in [vraagA, vrijVraag, wVraag, dVraag] { _ = await Connectors.aanwijzing(t, nu: nu) }
    let api = nep.log.filter { $0.url.hasPrefix("https://www.googleapis.com/") }
    check(!api.isEmpty && api.allSatisfy { $0.m == "GET" && $0.body.isEmpty }, "alleen GET zonder body")

    // 7. Lijkt erop.
    nep.log = []
    for t in ["wat is google agenda?", "is google drive veilig?", "wat kost google drive?", "hoe deel ik mijn google agenda met mijn partner?", "how do I share a folder in google drive",
              "zet morgen om 10 uur tandarts in mijn google agenda", "maak een google doc met mijn boodschappen", "deel de offerte uit mijn google drive met Priya",
              "wat staat er morgen in mijn agenda?", "google maps route naar huis", "mijn google account is gehackt", "upload mijn cv naar google drive", "google drive is vol, wat nu?"] {
      let r = ChatRoute.connector(t, nu: nu, staat: { _ in .aan })
      let googleRoute: Bool = { if case .connector(.dienst(let x), _)? = r { return x.google }; if case .koppelEerst(.dienst(let x), _)? = r { return x.google }; return false }()
      check(!googleRoute && GoogleAgenda.herken(t, nu: nu) == nil && GoogleDrive.herken(t) == nil, "lijkt erop: \(t)", "\(String(describing: r))")
      _ = await Connectors.aanwijzing(t, nu: nu)
    }
    check(nep.log.filter { $0.url.hasPrefix("https://www.googleapis.com/") }.isEmpty, "lijkt erop: geen verzoek")

    // 8. Verlopen, 401, ingetrokken.
    nep.log = []
    nep.agenda = [["summary": "Tandarts", "start": ["dateTime": "2026-11-18T09:00:00+01:00"], "end": ["dateTime": "2026-11-18T10:00:00+01:00"]]]
    var s = Sleutelhanger.lees(.google)!; s.tot = Date().addingTimeInterval(-60); Sleutelhanger.bewaar(s, .google)
    let ve = await Connectors.aanwijzing(vraagA, nu: nu) ?? ""
    let vern = nep.log.filter { $0.url.hasPrefix(Google.token) }
    check(ve.contains("Tandarts") && vern.count == 1 && vern[0].body.contains("grant_type=refresh_token") && vern[0].body.contains("refresh_token=ref"), "verlopen: vernieuwd, dan gelezen")
    check(Sleutelhanger.lees(.google)?.toegang == "tok2" && Sleutelhanger.lees(.google)?.rechten?.contains(driveRecht) == true, "nieuwe sleutel, rechten blijven")
    nep.log = []; nep.eerstGet401 = true
    let na401 = await Connectors.aanwijzing(vraagA, nu: nu) ?? ""
    check(na401.contains("Tandarts") && nep.gets.count == 2 && nep.log.filter { $0.url.hasPrefix(Google.token) }.count == 1, "401: vernieuwd en één keer opnieuw")
    s = Sleutelhanger.lees(.google)!; s.tot = Date().addingTimeInterval(-60); Sleutelhanger.bewaar(s, .google)
    nep.tokenAntwoord = ["error": "invalid_grant", "error_description": "Token has been expired or revoked."]
    nep.log = []
    let ing = await Connectors.aanwijzing(vraagA, nu: nu) ?? ""
    check(ing.contains("Verbind Google Agenda opnieuw") && !weigert(ing), "ingetrokken: verbind opnieuw", ing)
    check(nep.gets.isEmpty, "ingetrokken: geen leesverzoek")

    // 9. Ontkoppelen.
    nep.log = []
    Google.ontkoppel(.googleAgenda)
    check(!ConnectorDienst.googleAgenda.aan && ConnectorDienst.googleDrive.aan && Sleutelhanger.lees(.google) != nil, "agenda uit: Drive en login blijven")
    Google.ontkoppel(.googleDrive)
    try? await Task.sleep(nanoseconds: 300_000_000)
    check(Sleutelhanger.lees(.google) == nil, "laatste uit: login weg")
    check(nep.log.contains { $0.url.hasPrefix("https://oauth2.googleapis.com/revoke") && $0.body.contains("token=ref") }, "laatste uit: ingetrokken bij Google")
    // Oude sleutels zonder rechten lezen nog (Sleutels is gedeeld met Microsoft, Dropbox, GitHub).
    let oud = #"{"toegang":"t","vernieuw":"r","tot":800000000,"account":"oud@example.com"}"#
    check((try? JSONDecoder().decode(Sleutels.self, from: Data(oud.utf8)))?.rechten == nil, "oude sleutel zonder rechten leest nog")
    // Ander account bij een recht erbij.
    Sleutelhanger.bewaar(Sleutels(toegang: "t", vernieuw: "r", tot: Date().addingTimeInterval(3600), account: "robin@example.com", rechten: "openid email \(driveRecht)"), .google)
    DienstStand.zet("googleDrive", true)
    nep.email = "ander@example.com"
    try? await Google.bewaar(antwoord: ["access_token": "tokX", "refresh_token": "refX", "expires_in": 3600, "scope": "openid email \(agendaRecht)"], vorige: Sleutelhanger.lees(.google))
    check(Sleutelhanger.lees(.google)?.account == "ander@example.com" && Sleutelhanger.lees(.google)?.vernieuw == "refX" && !DienstStand.aan("googleDrive"), "ander account: oude keuzes en sleutel weg")

    // 10. KoppelWacht en doorvraag.
    KoppelWacht.zet(.dienst(.googleDrive), "zoek mijn cv in google drive", nu: nu)
    check(KoppelWacht.neem(na: .dienst(.dropbox), nu: nu) == nil && KoppelWacht.neem(na: .dienst(.googleDrive), nu: nu) == "zoek mijn cv in google drive", "KoppelWacht: alleen na Google Drive")
    check(ChatRoute.doorvraag(.dienst(.googleAgenda)).contains("Google Agenda") && !weigert(ChatRoute.doorvraag(.dienst(.googleAgenda))), "doorvraag Agenda")

    // 11. De Google-rijen uit Toetsen/connector-zinnen.tsv.
    let tsv = (try? String(contentsOf: URL(fileURLWithPath: "Toetsen/connector-zinnen.tsv"), encoding: .utf8)) ?? ""
    var n = 0
    for regel in tsv.split(separator: "\n") {
      let c = regel.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard c.count >= 4, let dd = ["googleagenda": ConnectorDienst.googleAgenda, "googledrive": .googleDrive][c[0]] else { continue }
      n += 1
      let doel = ConnectorDoel.dienst(dd), zin = c[3], id = "tsv \(c[0])/\(c[1]) \(zin)"
      let aan = ChatRoute.connector(zin, nu: nu, staat: { _ in .aan }), uit = ChatRoute.connector(zin, nu: nu, staat: { _ in .uit })
      if c[2] == "a" { check(aan == nil && uit == nil, "\(id): over de dienst gaat door"); continue }
      guard case .connector(let x, let q)? = aan, x == doel else { check(false, "\(id): verbonden", "\(String(describing: aan))"); continue }
      check(uit == .koppelEerst(doel, oorspronkelijkeVraag: zin) && (dd == .googleAgenda ? GoogleAgenda.herken(q, nu: nu) != nil : GoogleDrive.herken(q) != nil), "\(id): koppelEerst en de connector herkent \"\(q)\"")
    }
    check(n >= 20, "tsv: Google-rijen gelezen (\(n))")

    OAuth.nep = nil
    print("toets-google (Mac): \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

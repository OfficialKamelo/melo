// Stap 3 (16 nov 2026): dezelfde echte scenario's als op de iPhone (Toetsen/scenarios-connectors.tsv, hetzelfde bestand als
// melo-ios), zonder venster. Vraagt de ECHTE routebeslissing (ChatRoute.swift, die MailOrdenenMac en AgendaOrdenenMac
// aanroepen), niet een kopie. Daarna MailActies.voerUit met een nagebootste Outlook (MailActies.graph) en de poort met de
// lastige gevallen: dubbel tikken, andere actie, een mail die niet op de kaart stond, vinkje weg, regel tussendoor, te laat,
// zonder tik; en de vingerafdruk bij GitHub, bestanden en taken.
//
// Anders dan op de iPhone: de Mac heeft geen MailRoute (mail lezen en "terug" lopen hier via het model met connectors en
// MotorVoorrang.zelf, die deze toets niet ziet). Voor die rijen toetst hij alleen dat ChatRoute ze niet wegkaapt.
import Foundation
import SwiftUI

/// Proef en Color(hex:) staan in Koppelingen.swift en MacKleuren.swift (horen niet bij deze toets), zoals in toets-mailacties.
enum Proef { static let zonderKoppelingen = false; static var args: [String] { CommandLine.arguments } }
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

final class NepGraph: @unchecked Sendable {
  struct Bericht { var map: String; var gelezen: Bool; var vlag: String }
  var berichten: [String: Bericht] = [:]
  var log: [String] = []
  var negeerMove = false   // de server zegt ok, maar de mail blijft staan (nakijken moet dat zien)
  var teller = 0
  func map(_ naam: String) -> String { "MAP-" + naam }
  func doe(_ methode: String, _ pad: String, _ body: [String: Any]?) throws -> [String: Any] {
    let b = body.flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys]) }.map { String(decoding: $0, as: UTF8.self) } ?? ""
    log.append("\(methode) \(pad) \(b)")
    if pad.hasPrefix("/me/mailFolders/") {
      let naam = String(pad.dropFirst("/me/mailFolders/".count).prefix { $0 != "?" })
      return ["id": map(naam)]
    }
    guard pad.hasPrefix("/me/messages/") else { throw ConnectorFout.dienst("404") }
    let rest = pad.dropFirst("/me/messages/".count)
    let id = String(rest.prefix { $0 != "/" && $0 != "?" })
    guard var m = berichten[id] else { throw ConnectorFout.dienst("ErrorItemNotFound") }
    if methode == "POST", rest.hasSuffix("/move"), let naar = body?["destinationId"] as? String {
      if negeerMove { return ["id": id] }
      teller += 1
      let nieuw = "\(id)-\(teller)"
      berichten[id] = nil; m.map = map(naar); berichten[nieuw] = m
      return ["id": nieuw]
    }
    if methode == "PATCH" {
      if let r = body?["isRead"] as? Bool { m.gelezen = r }
      if let f = (body?["flag"] as? [String: Any])?["flagStatus"] as? String { m.vlag = f }
      berichten[id] = m
      return ["id": id]
    }
    return ["id": id, "parentFolderId": m.map, "isRead": m.gelezen, "flag": ["flagStatus": m.vlag]]
  }
}

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  @MainActor static func weg(_ zin: String, nu: Date) -> String {
    if ChatRoute.mailOrdenen(zin, mailAan: true) != nil { return "mail-ordenen" }
    switch ChatRoute.ordenen(zin, nu: nu) {
    case .uitnodiging?: return "agenda-uitnodiging"
    case .vrij?: return "agenda-vrij"
    case .taken?: return "taken-ordenen"
    case .github?: return "github-ordenen"
    case .bestanden?: return "bestanden-ordenen"
    case nil: return "verder"
    }
  }

  @MainActor static func main() async {
    Poort.inProef = false
    var regels = JouwRegels(bestand: nil)
    Poort.regels = { regels }
    let nu = Date()
    Sleutelhanger.geheugen = [.microsoft: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin@example.nl"),
                              .github: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin"),
                              .dropbox: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin")]
    DienstStand.geheugen = ["outlook": true, "agenda": true, "todo": true, "onedrive": true]

    // 1. De routetabel
    // Een ander bestand als argument (de held-out set: Toetsen/scenarios-heldout.tsv, niet op afgestemd).
    let tsvNaam = CommandLine.arguments.dropFirst().first { $0.hasSuffix(".tsv") } ?? "Toetsen/scenarios-connectors.tsv"
    guard let tsv = try? String(contentsOf: URL(fileURLWithPath: tsvNaam), encoding: .utf8) else { print("geen \(tsvNaam)"); exit(1) }
    let eigen: Set<String> = ["mail-ordenen", "agenda-uitnodiging", "agenda-vrij", "taken-ordenen", "github-ordenen", "bestanden-ordenen"]
    var rijen = 0, perWeg: [String: (goed: Int, alle: Int)] = [:]
    for regel in tsv.split(separator: "\n").dropFirst() {
      let k = regel.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard k.count >= 7 else { continue }
      rijen += 1
      let (id, zin, route) = (k[0], k[3], k[4])
      let w = weg(zin, nu: nu)
      let ok = eigen.contains(route) ? w == route : w == "verder"
      check(ok, "\(id) \(zin)", "verwacht \(eigen.contains(route) ? route : "verder (" + route + ")"), kreeg \(w)")
      perWeg[route, default: (0, 0)].alle += 1
      if ok { perWeg[route, default: (0, 0)].goed += 1 }
    }
    check(rijen >= (tsvNaam.contains("heldout") ? 40 : 160), "de tsv is helemaal gelezen", "\(rijen)")
    // Mail.app of Outlook uit: geen mailweg
    check(ChatRoute.mailOrdenen("zet de mails die niet belangrijk zijn naar spam", mailAan: false) == nil, "mail uit: geen mail ordenen")
    DienstStand.geheugen?["agenda"] = false
    check(weg("accepteer de uitnodiging van Anna", nu: nu) != "agenda-uitnodiging", "Outlook-agenda uit: geen uitnodigingskaart")
    DienstStand.geheugen?["agenda"] = true

    // 2. Mail ordenen uitvoeren, met de poort
    let g = NepGraph()
    for x in ["m1", "m2", "m3"] { g.berichten[x] = .init(map: g.map("inbox"), gelezen: false, vlag: "notFlagged") }
    MailActies.graph = { m, pad, b in try g.doe(m, pad, b) }
    func doel(_ id: String) -> MailDoel { MailDoel(bron: .outlook, id: id, titel: id, regel: id) }
    func moves() -> [String] { g.log.filter { $0.hasPrefix("POST ") } }
    let kaart = [doel("m2"), doel("m3")]
    g.log = []
    var tik = Poort.toetsTik(MailActies.handeling(.archiveer, kaart))
    var u = await MailActies.voerUit(.archiveer, kaart, toestemming: tik)
    check(u.gelukt.count == 2 && moves().count == 2, "archiveren: twee mails, twee verzoeken", "\(u) \(moves())")
    g.log = []
    u = await MailActies.voerUit(.archiveer, u.gelukt, toestemming: tik)
    check(u.gelukt.isEmpty && moves().isEmpty, "dubbel tikken: de tweede keer niets", "\(u) \(moves())")
    for x in ["m4", "m5"] { g.berichten[x] = .init(map: g.map("inbox"), gelezen: false, vlag: "notFlagged") }
    let kaart2 = [doel("m4"), doel("m5")]
    g.log = []
    tik = Poort.toetsTik(MailActies.handeling(.archiveer, kaart2))
    u = await MailActies.voerUit(.prullenbak, kaart2, toestemming: tik)
    check(u.gelukt.isEmpty && moves().isEmpty, "andere actie dan de kaart: geweigerd", "\(u)")
    tik = Poort.toetsTik(MailActies.handeling(.archiveer, [doel("m4")]))
    u = await MailActies.voerUit(.archiveer, [doel("m4"), doel("m1")], toestemming: tik)
    check(u.gelukt.isEmpty && moves().isEmpty, "een mail die niet op de kaart stond: geweigerd", "\(u)")
    var uit = kaart2; uit[1].aan = false
    tik = Poort.toetsTik(MailActies.handeling(.archiveer, uit))
    u = await MailActies.voerUit(.archiveer, uit, toestemming: tik)
    check(u.gelukt.map(\.titel) == ["m4"] && moves().count == 1, "vinkje weg: alleen wat aan stond", "\(u) \(moves())")
    g.log = []
    tik = Poort.toetsTik(MailActies.handeling(.prullenbak, [doel("m5")]))
    regels.voegToe(.nooitVerwijderen, zin: "verwijder nooit iets", nu: nu)
    u = await MailActies.voerUit(.prullenbak, [doel("m5")], toestemming: tik)
    check(u.gelukt.isEmpty && u.geweigerd != nil && moves().isEmpty, "regel na de tik: toch niet verwijderd", "\(u)")
    regels = JouwRegels(bestand: nil)
    let oud = Poort.toetsTik(MailActies.handeling(.archiveer, [doel("m5")]), nu: nu.addingTimeInterval(-660))
    check(Poort.mag(MailActies.handeling(.archiveer, [doel("m5")]), oud, nu: nu).isNee, "tik van 11 minuten geleden: verlopen")
    check(Poort.mag(MailActies.handeling(.archiveer, [doel("m5")]), nil, nu: nu).isNee, "zonder tik: nee")

    // 3. Vingerafdruk bij GitHub, bestanden en taken
    let issue = GitHubDoel(id: "a/x#12", repo: "OfficialKamelo/melo-mac", nummer: 12, titel: "Login bug", open: true)
    check(Poort.mag(GitHubActies.handeling(.sluit, [issue]), Poort.toetsTik(GitHubActies.handeling(.label("bug"), [issue]), nu: nu), nu: nu).isNee, "GitHub: tik voor een label sluit het issue niet")
    check(!Poort.mag(GitHubActies.handeling(.label("bug"), [issue]), Poort.toetsTik(GitHubActies.handeling(.label("bug"), [issue]), nu: nu), nu: nu).isNee, "GitHub: dat label mag")
    let bestand = BestandDoel(bron: .onedrive, id: "f1", naam: "offerte.pdf", map: "m1")
    check(Poort.mag(BestandActies.handeling(.hernoem(naar: "x.pdf"), [bestand]), Poort.toetsTik(BestandActies.handeling(.verplaats(naar: "Klanten"), [bestand]), nu: nu), nu: nu).isNee, "bestanden: tik voor verplaatsen hernoemt niet")
    let taak = TaakItem(bron: .todo, id: "t1", lijstID: "l1", lijst: "Taken", titel: "Melk", voor: nil)
    check(Poort.mag(TakenActies.handeling(.belangrijk, [taak]), Poort.toetsTik(TakenActies.handeling(.afvinken, [taak]), nu: nu), nu: nu).isNee, "taken: tik voor afvinken maakt niet belangrijk")
    check(!Poort.mag(TakenActies.handeling(.afvinken, [taak]), Poort.toetsTik(TakenActies.handeling(.afvinken, [taak]), nu: nu), nu: nu).isNee, "taken: afvinken mag")

    Sleutelhanger.geheugen = nil; DienstStand.geheugen = nil
    for (w, t) in perWeg.sorted(by: { $0.key < $1.key }) where t.goed < t.alle { print("  \(w): \(t.goed)/\(t.alle)") }
    // 2. Connector herkennen (17 nov): dezelfde zinnen als melo-ios, met de Mac-diensten.
    connectorHerkennen(nu: nu)
    print("toets-scenarios (Mac): \(goed) goed, \(fout) fout (\(rijen) zinnen)")
    exit(fout == 0 ? 0 : 1)
  }
  @MainActor static func connectorHerkennen(nu: Date) {
    guard let tsv = try? String(contentsOf: URL(fileURLWithPath: "Toetsen/connector-zinnen.tsv"), encoding: .utf8) else { check(false, "Toetsen/connector-zinnen.tsv"); return }
    let doelen: [String: ConnectorDoel] = ["outlook": .dienst(.outlook), "agenda": .dienst(.agenda), "gmail": .eenMailbox, "icloud": .eenMailbox,
      "onedrive": .dienst(.onedrive), "todo": .dienst(.todo), "dropbox": .dienst(.dropbox), "github": .dienst(.github), "ns": .dienst(.ns),
      "googleagenda": .dienst(.googleAgenda), "googledrive": .dienst(.googleDrive),
      "notities": .notities, "mail": .eenMailbox]   // Mac: Gmail en iCloud via Mail op deze Mac; geen Pakketten
    let weigering = try! NSRegularExpression(pattern: #"\b(dat kan ik niet|kan ik niet|i can'?t|i cannot|can['’]t do|kann ich nicht|das geht nicht)\b"#, options: [.caseInsensitive])
    func weigert(_ z: String) -> Bool { weigering.firstMatch(in: z, range: NSRange(z.startIndex..., in: z)) != nil }
    var perDoel: [String: (c: Int, a: Int)] = [:]
    var zinnen = 0
    let start = (goed, fout)
    for regel in tsv.split(separator: "\n").dropFirst() {
      let k = regel.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard k.count >= 4, let d = doelen[k[0]] else { continue }
      zinnen += 1
      let (taal, soort, zin) = (k[1], k[2], k[3])
      let id = "K \(k[0])/\(taal) \(zin)"
      let aan = ChatRoute.connector(zin, nu: nu, staat: { _ in .aan })
      let uit = ChatRoute.connector(zin, nu: nu, staat: { _ in .uit })
      if soort == "a" {
        perDoel[k[0], default: (0, 0)].a += 1
        check(aan == nil, "\(id): verbonden, vraag over de dienst gaat door", "\(String(describing: aan))")
        check(uit == nil, "\(id): niet verbonden, geen kaart om te koppelen", "\(String(describing: uit))")
        continue
      }
      perDoel[k[0], default: (0, 0)].c += 1
      guard case .connector(let dAan, let q)? = aan else { check(false, "\(id): verbonden = connector", "\(String(describing: aan))"); continue }
      check(dAan == d, "\(id): verbonden = \(k[0])", "\(dAan)")
      check(uit == .koppelEerst(d, oorspronkelijkeVraag: zin), "\(id): niet verbonden = .koppelEerst(\(k[0]))", "\(String(describing: uit))")
      // De connector herkent de zin die hij krijgt zelf (anders las hij niets en kwam alleen de doorvraag).
      let herkent: Bool
      switch d {
      case .dienst(.outlook), .eenMailbox: herkent = Outlook.herken(q, nu: nu) != nil || MailActies.herken(q, nu: nu) != nil
      case .dienst(.agenda): herkent = WerkAgenda.herken(q, nu: nu) != nil
      case .dienst(.todo): herkent = Lijstjes.herken(q)
      case .dienst(.github): herkent = CodeWerk.herken(q)
      case .dienst(.onedrive), .dienst(.dropbox): herkent = ConnectorBestanden.herken(q) != nil
      case .dienst(.googleAgenda): herkent = GoogleAgenda.herken(q, nu: nu) != nil
      case .dienst(.googleDrive): herkent = GoogleDrive.herken(q) != nil
      case .dienst(.ns): herkent = true   // zonder twee stations vraagt Melo ernaar (doorvraag); met stations leest NS
      case .notities: herkent = NotitieOpdracht.verzoek(q) != nil
      case .muziek: herkent = AppleMuziek.verzoek(q) != nil
      case .systeem: herkent = true   // Agenda, Herinneringen, Contacten, Foto's: de app leest zelf (toets-toegang)
      }
      check(herkent, "\(id): de connector herkent \"\(q)\"")
      check(!weigert(ChatRoute.koppelZin(d)) && !weigert(ChatRoute.doorvraag(d)), "\(id): nooit \"dat kan ik niet\"")
    }
    // Na koppelen gaat de vraag één keer opnieuw, alleen na die connector, hooguit 10 minuten.
    KoppelWacht.zet(.dienst(.dropbox), "zoek mijn cv in dropbox", nu: nu)
    check(KoppelWacht.neem(na: .dienst(.github), nu: nu) == nil, "KoppelWacht: andere connector neemt de vraag niet")
    check(KoppelWacht.neem(na: .dienst(.dropbox), nu: nu) == "zoek mijn cv in dropbox", "KoppelWacht: na Dropbox de vraag")
    check(KoppelWacht.neem(na: .dienst(.dropbox), nu: nu) == nil, "KoppelWacht: één keer")
    KoppelWacht.zet(.eenMailbox, "wat staat er in mijn mail", nu: nu)
    check(KoppelWacht.neem(na: .dienst(.outlook), nu: nu) == "wat staat er in mijn mail", "KoppelWacht: een mailbox = Outlook")
    KoppelWacht.zet(.dienst(.ns), "trein naar Utrecht", nu: nu)
    check(KoppelWacht.neem(na: .dienst(.ns), nu: nu.addingTimeInterval(601)) == nil, "KoppelWacht: na 10 minuten weg")
    // Een bestand zonder naam: alleen naar OneDrive/Dropbox als die verbonden is; anders geen kaart.
    check(ChatRoute.connector("Zoek mijn huurcontract", nu: nu, staat: { _ in .uit }) == nil, "bestand zonder naam, niets verbonden: geen kaart")
    check(ChatRoute.connector("Zoek mijn huurcontract", nu: nu, staat: { $0 == .dienst(.dropbox) ? .aan : .uit }).map { if case .connector(.dienst(.dropbox), _) = $0 { true } else { false } } == true, "bestand zonder naam, Dropbox verbonden: Dropbox")
    check(ChatRoute.connector("zoek in mijn dropbox", zorg: true, nu: nu, staat: { _ in .uit }) == nil, "zorg gaat voor")
    // Gewone vragen (gedrag-set en toets van 20 uit harnas/toets1000/bron, en eigen): nooit een connector of een koppelkaart.
    var algemeen = 0, kaping: [String] = []
    if let lijst = try? String(contentsOf: URL(fileURLWithPath: "Toetsen/connector-algemeen.txt"), encoding: .utf8) {
      for z in lijst.split(separator: "\n").map(String.init) where !z.isEmpty && !z.hasPrefix("#") {
        algemeen += 1
        if let r = ChatRoute.connector(z, nu: nu, staat: { _ in .uit }) { kaping.append("\(z)  →  \(r)") }
      }
    }
    // De scenario-rijen die geen connector zijn (muziek, vorm, wekker, bestand maken, bericht, web, geen):
    // ook daar geen connector en geen kaart.
    for f in ["Toetsen/scenarios-connectors.tsv", "Toetsen/scenarios-heldout.tsv"] {
      guard let t = try? String(contentsOf: URL(fileURLWithPath: f), encoding: .utf8) else { continue }
      for r in t.split(separator: "\n").dropFirst() {
        let k = r.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        // De rijen die een connector lezen (route connector, ns): de router herkent ze ook.
        // Taken zonder "To Do" die Lijstjes niet kent (TO05, TO07) gaan naar Herinneringen van Apple, niet naar To Do.
        // Kolom 9 "platform" (17 nov): alleen-iphone = de Mac heeft die connector niet (Pakketten). Dan de gewone weg: geen kaart
        // om te koppelen en geen connector (en dus ook geen "dat kan ik niet" van een connector).
        if k.count >= 9, k[8] == "alleen-iphone" {
          let aan = ChatRoute.connector(k[3], nu: nu, staat: { _ in .aan }), uit = ChatRoute.connector(k[3], nu: nu, staat: { _ in .uit })
          check(aan == nil && uit == nil, "\(k[0]) \(k[3]): alleen iPhone, op de Mac de gewone weg", "\(String(describing: aan)) \(String(describing: uit))")
        } else if k.count >= 7, ["connector", "ns"].contains(k[4]), !(k[1] == "todo" && !Lijstjes.herken(k[3]) && !k[3].lowercased().contains("to do")) {
          check(ChatRoute.connector(k[3], nu: nu, staat: { _ in .aan }) != nil, "\(k[0]) \(k[3]): connectorvraag herkend")
        }
        guard k.count >= 7, ["geen", "muziek", "vorm", "wekker", "bestand", "bericht", "web", "route"].contains(k[4]) else { continue }
        algemeen += 1
        let x = ChatRoute.connector(k[3], nu: nu, staat: { _ in .uit })
        // Muziek (17 nov): Apple Music is nu een connector. Een muziekrij mag de kaart "Koppel Apple Music" geven, nooit een andere.
        if k[4] == "muziek", x == nil || x == .koppelEerst(.muziek, oorspronkelijkeVraag: k[3]) { continue }
        if let x { kaping.append("\(k[0]) \(k[3])  →  \(x)") }
      }
    }
    check(algemeen >= 400, "Toetsen/connector-algemeen.txt gelezen", "\(algemeen)")
    for k in kaping { check(false, "gewone vraag gekaapt", k) }
    print("gewone vragen: \(algemeen - kaping.count)/\(algemeen) gaan gewoon door")
    let regel = perDoel.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value.c)+\($0.value.a)" }.joined(separator: ", ")
    print("connector herkennen: \(goed - start.0) goed, \(fout - start.1) fout (\(zinnen) zinnen; \(regel))")
  }

}

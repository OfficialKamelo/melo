// Stap 3 (16 nov 2026): dezelfde echte scenario's als op de Mac, zonder venster. Leest Toetsen/scenarios-connectors.tsv en
// vraagt de ECHTE routebeslissing van de chat (Gedeeld/ChatRoute.swift, die App/Chat.swift aanroept), geen kopie van de
// volgorde. Daarna de echte uitvoering met een nagebootste Outlook (OAuth.nep) die elk verzoek bijhoudt: welke dienst, welk
// account, welk item, welke methode en hoe vaak. En de poort met de lastige gevallen: dubbel tikken, een regel die tussen
// twee beurten verandert, een koppeling die weg is, een tik die te laat komt, een model dat iets anders vraagt dan de kaart.
//
// Wat deze toets NIET ziet: de wegen tussen ChatRoute.vroeg en ChatRoute.ordenen in Chat.stuur (takenmotor, wekker, NS,
// vorm, bestand maken, muziek, web): die hangen aan App-typen. Voor die rijen toetst hij alleen dat ChatRoute ze niet
// vroeg wegkaapt (en Bestaand-rijen ook niet bij ordenen, want Bestaand komt direct daarna).
import Foundation

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }

  /// Wat de chat met de vraag doet, als één woord uit de tsv. "verder" = ChatRoute laat hem door naar de rest van Chat.stuur.
  @MainActor static func weg(_ zin: String, vorige: String?, nu: Date) -> String {
    switch ChatRoute.vroeg(zin, vorige: vorige, bestandOfToets: false, nu: nu) {
    case .terug?: return "terug"
    case .mail(.ordenen)?:
      // Chat.swift: alleen als MailActies de opdracht herkent; anders loopt hij door (zoals in de app).
      return MailActies.herken(zin) != nil ? "mail-ordenen" : "verder"
    case .mail(.lezen)?: return "mail-lezen"
    case .mail(.nietVerbonden)?: return "mail-niet-verbonden"
    // Sinds 17 nov: geen mailbox = koppelen (de kaart vervangt de vaste zin).
    case .koppelEerst?: return "mail-niet-verbonden"
    case nil: break
    }
    switch ChatRoute.ordenen(zin, nu: nu) {
    case .uitnodiging?: return "agenda-uitnodiging"
    case .vrij?: return "agenda-vrij"
    case .taken?: return "taken-ordenen"
    case .github?: return "github-ordenen"
    case .bestanden?: return "bestanden-ordenen"
    case nil: return "verder"
    }
  }

  /// Een nagebootste Graph (Outlook) die elk verzoek bijhoudt.
  final class NepGraph: @unchecked Sendable {
    var verzoeken: [String] = []
    var traag = false
    var stuk = false
    var map: [String: String] = [:]   // id -> map
    func antwoord(_ m: String, _ url: String) throws -> Any {
      verzoeken.append(m + " " + url)
      if stuk { throw ConnectorFout.dienst("500") }
      if traag { throw URLError(.timedOut) }
      if url.contains("/move") {
        let id = url.components(separatedBy: "/messages/").last?.components(separatedBy: "/").first ?? "?"
        map["n-" + id] = url.contains("deleteditems") ? "deleteditems" : url.contains("junkemail") ? "junkemail" : "archive"
        return ["id": "n-" + id]
      }
      if url.contains("/mailFolders/") {
        let naam = url.components(separatedBy: "/mailFolders/").last?.components(separatedBy: "?").first ?? ""
        return ["id": "map-" + naam]
      }
      if url.contains("/me/messages/") && url.contains("parentFolderId") {
        let id = url.components(separatedBy: "/me/messages/").last?.components(separatedBy: "?").first ?? ""
        return ["id": id, "parentFolderId": "map-" + (map[id] ?? "inbox")]
      }
      if url.contains("/messages") {
        let iso = ISO8601DateFormatter()
        func m(_ id: String, _ van: String, _ adres: String, _ ond: String, _ tekst: String, _ dagen: Double) -> [String: Any] {
          ["id": id, "subject": ond, "bodyPreview": tekst, "isRead": false, "importance": "normal", "conversationId": "c-" + id,
           "receivedDateTime": iso.string(from: Date().addingTimeInterval(-dagen * 86400)),
           "from": ["emailAddress": ["name": van, "address": adres]], "toRecipients": [["emailAddress": ["address": "robin@example.nl"]]]]
        }
        return ["value": [m("m1", "Priya Shah", "priya@example.com", "Offerte", "Kun je de offerte vóór vrijdag sturen?", 1),
                          m("m2", "LinkedIn", "news@linkedin.com", "Nieuw voor jou", "Bekijk wie je profiel zag", 2),
                          m("m3", "Tom", "tom@example.com", "Etentje", "Ben je er zaterdag bij?", 3)]]
      }
      return ["value": []]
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
    ConnectorStand.geheugen = ["outlook": true, "agenda": true, "todo": true, "onedrive": true]

    // 1. De routetabel: elke rij door de echte ChatRoute
    // Een ander bestand als argument (de held-out set: Toetsen/scenarios-heldout.tsv, niet op afgestemd).
    let tsvNaam = CommandLine.arguments.dropFirst().first { $0.hasSuffix(".tsv") } ?? "Toetsen/scenarios-connectors.tsv"
    let pad = URL(fileURLWithPath: tsvNaam)
    guard let tsv = try? String(contentsOf: pad, encoding: .utf8) else { print("geen Toetsen/scenarios-connectors.tsv"); exit(1) }
    let eigen: Set<String> = ["terug", "mail-lezen", "mail-ordenen", "agenda-uitnodiging", "agenda-vrij", "taken-ordenen", "github-ordenen", "bestanden-ordenen"]
    var rijen = 0, perWeg: [String: (goed: Int, alle: Int)] = [:]
    var mailLezen: [(String, String)] = []
    for regel in tsv.split(separator: "\n").dropFirst() {
      let k = regel.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard k.count >= 7 else { continue }
      rijen += 1
      let (id, zin, route, nooit) = (k[0], k[3], k[4], Set(k[6].split(separator: ",").map(String.init)))
      let vorige = k.count > 7 && !k[7].isEmpty ? k[7] : nil
      let w = weg(zin, vorige: vorige, nu: nu)
      let ok: Bool
      if eigen.contains(route) { ok = w == route }
      else if route == "bestaand" || route == "geen" { ok = w == "verder" }   // Bestaand komt direct na ordenen; "geen" nergens
      else { ok = ChatRoute.vroeg(zin, vorige: vorige, bestandOfToets: false, nu: nu) == nil || route == "connector" && w == "mail-lezen" }
      check(ok, "\(id) \(zin)", "verwacht \(route), kreeg \(w)")
      check(!(nooit.contains("mailroute") && w.hasPrefix("mail")), "\(id) nooit de mailweg", w)
      perWeg[route, default: (0, 0)].alle += 1
      if ok { perWeg[route, default: (0, 0)].goed += 1 }
      // Chat.mailLezen krijgt de vraag uit .lezen(vraag) (bij "Heb ik iets gemist?" de vorige mailvraag), niet de zin zelf.
      if case .mail(.lezen(let vraag))? = ChatRoute.vroeg(zin, vorige: vorige, bestandOfToets: false, nu: nu) { mailLezen.append((id, vraag)) }
    }
    check(rijen >= (tsvNaam.contains("heldout") ? 40 : 160), "de tsv is helemaal gelezen", "\(rijen)")

    // 2. Mail lezen door de echte weg (Connectors.vastMetKaarten, zoals Chat.mailLezen): alleen lezen, alleen Outlook van
    // dit account, nooit versturen. Hoe vaak: hooguit 12 verzoeken per vraag (geen lus).
    let g = NepGraph()
    OAuth.nep = { m, url, _ in try g.antwoord(m, url) }
    for (id, zin) in mailLezen {
      g.verzoeken = []
      let v = await Connectors.vastMetKaarten(zin, nu: nu)
      check(v != nil && v?.tekst.isEmpty == false, "\(id) lezen geeft een antwoord", zin)
      check(g.verzoeken.allSatisfy { $0.hasPrefix("GET ") }, "\(id) alleen GET", "\(g.verzoeken)")
      check(g.verzoeken.allSatisfy { $0.contains("graph.microsoft.com") }, "\(id) alleen Outlook (Graph)", "\(g.verzoeken)")
      check(!g.verzoeken.contains { $0.contains("sendMail") || $0.contains("createReply") || $0.contains("/send") }, "\(id) nooit versturen")
      check(g.verzoeken.count <= 12, "\(id) hooguit 12 verzoeken", "\(g.verzoeken.count)")
    }
    // Te laat (timeout) en kapot: een eerlijke zin, geen "niets gevonden", geen herhaling zonder eind.
    g.traag = true; g.verzoeken = []
    let traag = await Connectors.vastMetKaarten("Wat staat er in mijn inbox?", nu: nu)
    check(traag != nil && g.verzoeken.count <= 6, "timeout: een antwoord en geen eindeloos opnieuw proberen", "\(traag?.tekst ?? "nil") \(g.verzoeken.count)")
    g.traag = false; g.stuk = true; g.verzoeken = []
    let stuk = await Connectors.vastMetKaarten("Welke mails moet ik nog beantwoorden?", nu: nu)
    check(stuk != nil && stuk?.tekst.contains("geen mail") == false, "dienst stuk: een foutzin, niet 'geen mail'", stuk?.tekst ?? "nil")
    g.stuk = false

    // 3. De uitvoering van mail ordenen (MailActies.voerUit) en de poort
    func doel(_ id: String) -> MailDoel { MailDoel(bron: .outlook, id: id, titel: id, regel: id) }
    let kaart = [doel("m2"), doel("m3")]
    func moves() -> [String] { g.verzoeken.filter { $0.hasPrefix("POST ") } }

    // a. Gewoon: tik op de kaart, precies die twee, één keer
    g.verzoeken = []
    var tik = Poort.toetsTik(MailActies.handeling(.archiveer, kaart))
    var u = await MailActies.voerUit(.archiveer, kaart, toestemming: tik)
    check(u.gelukt.count == 2 && moves().count == 2, "archiveren: twee mails, twee verzoeken", "\(u) \(moves())")
    check(moves().allSatisfy { $0.contains("/me/messages/m2/move") || $0.contains("/me/messages/m3/move") }, "archiveren: precies de mails op de kaart", "\(moves())")

    // b. Dubbel tikken: dezelfde tik nog eens doet niets
    g.verzoeken = []
    u = await MailActies.voerUit(.archiveer, kaart, toestemming: tik)
    check(u.gelukt.isEmpty && u.geweigerd != nil && moves().isEmpty, "dubbel tikken: de tweede keer niets", "\(u) \(moves())")

    // c. Verkeerde modeluitvoer: kaart zei archiveren, uitvoering vraagt prullenbak; of een mail die niet op de kaart stond
    g.verzoeken = []
    tik = Poort.toetsTik(MailActies.handeling(.archiveer, kaart))
    u = await MailActies.voerUit(.prullenbak, kaart, toestemming: tik)
    check(u.gelukt.isEmpty && moves().isEmpty, "andere actie dan de kaart: geweigerd", "\(u)")
    tik = Poort.toetsTik(MailActies.handeling(.archiveer, [doel("m2")]))
    u = await MailActies.voerUit(.archiveer, [doel("m2"), doel("m1")], toestemming: tik)
    check(u.gelukt.isEmpty && moves().isEmpty, "een mail die niet op de kaart stond: geweigerd", "\(u) \(moves())")
    var uit = kaart; uit[1].aan = false
    tik = Poort.toetsTik(MailActies.handeling(.archiveer, uit))
    u = await MailActies.voerUit(.archiveer, uit, toestemming: tik)
    check(u.gelukt.map(\.titel) == ["m2"] && moves().count == 1, "vinkje weg: alleen wat aan stond", "\(u) \(moves())")

    // d. Regel tussen twee beurten: tik, dan "nooit iets verwijderen", dan pas uitvoeren
    g.verzoeken = []
    tik = Poort.toetsTik(MailActies.handeling(.prullenbak, kaart))
    regels.voegToe(.nooitVerwijderen, zin: "verwijder nooit iets", nu: nu)
    u = await MailActies.voerUit(.prullenbak, kaart, toestemming: tik)
    check(u.gelukt.isEmpty && u.geweigerd != nil && moves().isEmpty, "regel na de tik: toch niet verwijderd", "\(u)")
    regels = JouwRegels(bestand: nil)

    // e. Te laat bevestigd: een tik van 11 minuten geleden
    g.verzoeken = []
    let oud = Poort.toetsTik(MailActies.handeling(.archiveer, kaart), nu: nu.addingTimeInterval(-660))
    check(Poort.mag(MailActies.handeling(.archiveer, kaart), oud, nu: nu).isNee, "tik van 11 minuten geleden: verlopen")
    check(Poort.mag(MailActies.handeling(.archiveer, kaart), nil, nu: nu).isNee, "zonder tik: nee")

    // f. Koppeling weg tussen twee beurten: dan de mailweg met "niet verbonden", geen verzoek
    Sleutelhanger.geheugen?[.microsoft] = nil
    g.verzoeken = []
    check(weg("Wat staat er in mijn inbox?", vorige: nil, nu: nu) == "mail-niet-verbonden", "koppeling weg: eerlijk niet verbonden", weg("Wat staat er in mijn inbox?", vorige: nil, nu: nu))
    check(g.verzoeken.isEmpty, "koppeling weg: geen verzoek")

    // g. Vingerafdruk bij GitHub, bestanden en taken: een tik voor de ene actie geldt nooit voor een andere op hetzelfde item
    let issue = GitHubDoel(id: "a/x#12", repo: "OfficialKamelo/melo-ios", nummer: 12, titel: "Login bug", open: true)
    check(Poort.mag(GitHubActies.handeling(.sluit, [issue]), Poort.toetsTik(GitHubActies.handeling(.label("bug"), [issue]), nu: nu), nu: nu).isNee, "GitHub: tik voor een label sluit het issue niet")
    check(!Poort.mag(GitHubActies.handeling(.label("bug"), [issue]), Poort.toetsTik(GitHubActies.handeling(.label("bug"), [issue]), nu: nu), nu: nu).isNee, "GitHub: tik voor een label: dat label mag")
    let bestand = BestandDoel(bron: .onedrive, id: "f1", naam: "offerte.pdf", map: "m1")
    check(Poort.mag(BestandActies.handeling(.hernoem(naar: "x.pdf"), [bestand]), Poort.toetsTik(BestandActies.handeling(.verplaats(naar: "Klanten"), [bestand]), nu: nu), nu: nu).isNee, "bestanden: tik voor verplaatsen hernoemt niet")
    let taak = TaakItem(bron: .todo, id: "t1", lijstID: "l1", lijst: "Taken", titel: "Melk", voor: nil)
    check(Poort.mag(TakenActies.handeling(.belangrijk, [taak]), Poort.toetsTik(TakenActies.handeling(.afvinken, [taak]), nu: nu), nu: nu).isNee, "taken: tik voor afvinken maakt niet belangrijk")
    check(!Poort.mag(TakenActies.handeling(.afvinken, [taak]), Poort.toetsTik(TakenActies.handeling(.afvinken, [taak]), nu: nu), nu: nu).isNee, "taken: tik voor afvinken: afvinken mag")

    OAuth.nep = nil
    Sleutelhanger.geheugen = [:]; ConnectorStand.geheugen = [:]
    // 4. Connector herkennen (17 nov: "dan moet melo het herkennen en het in die connector zetten"). Elke zin in drie
    // staten: verbonden = .connector met die dienst (en een zin die de connector zelf herkent), niet verbonden = .koppelEerst
    // met jouw zin, en een vraag OVER de dienst = gewoon door (nil). Nooit "dat kan ik niet" in wat Melo dan zegt.
    connectorHerkennen(nu: nu)
    for (w, t) in perWeg.sorted(by: { $0.key < $1.key }) where t.goed < t.alle { print("  \(w): \(t.goed)/\(t.alle)") }
    print("toets-scenarios: \(goed) goed, \(fout) fout (\(rijen) zinnen)")
    exit(fout == 0 ? 0 : 1)
  }

  @MainActor static func connectorHerkennen(nu: Date) {
    guard let tsv = try? String(contentsOf: URL(fileURLWithPath: "Toetsen/connector-zinnen.tsv"), encoding: .utf8) else { check(false, "Toetsen/connector-zinnen.tsv"); return }
    let doelen: [String: ConnectorDoel] = ["outlook": .dienst(.outlook), "agenda": .dienst(.agenda), "gmail": .dienst(.gmail), "icloud": .dienst(.icloud),
      "onedrive": .dienst(.onedrive), "todo": .dienst(.todo), "dropbox": .dienst(.dropbox), "github": .dienst(.github), "ns": .dienst(.ns),
      "googleagenda": .dienst(.googleAgenda), "googledrive": .dienst(.googleDrive),
      "pakketten": .pakketten, "notities": .notities, "mail": .eenMailbox]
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
      case .dienst(.outlook), .dienst(.gmail), .dienst(.icloud), .eenMailbox: herkent = Outlook.herken(q, nu: nu) != nil || MailActies.herken(q, nu: nu) != nil
      case .dienst(.agenda): herkent = WerkAgenda.herken(q, nu: nu) != nil
      case .dienst(.todo): herkent = Lijstjes.herken(q)
      case .dienst(.github): herkent = CodeWerk.herken(q)
      case .dienst(.onedrive), .dienst(.dropbox): herkent = ConnectorBestanden.herken(q) != nil
      case .dienst(.googleAgenda): herkent = GoogleAgenda.herken(q, nu: nu) != nil
      case .dienst(.googleDrive): herkent = GoogleDrive.herken(q) != nil
      case .dienst(.ns): herkent = true   // zonder twee stations vraagt Melo ernaar (doorvraag); met stations leest NS
      case .notities: herkent = NotitieOpdracht.verzoek(q) != nil
      case .pakketten: herkent = PakketCodes.isVraag(q)
      case .muziek: herkent = AppleMuziek.verzoek(q) != nil
      case .systeem: herkent = true   // Agenda, Herinneringen, Contacten, Foto's: de app leest zelf (toets-toegang)
      }
      check(herkent, "\(id): de connector herkent \"\(q)\"")
      check(!weigert(ChatRoute.koppelZin(d)) && !weigert(ChatRoute.doorvraag(d)), "\(id): nooit \"dat kan ik niet\"")
      // Mail: ook de vroege weg in de chat geeft koppelen (of de eerlijke Gmail-zin), nooit lezen zonder mailbox.
      if [ConnectorDoel.dienst(.outlook), .dienst(.gmail), .dienst(.icloud), .eenMailbox].contains(d) {
        switch ChatRoute.vroeg(zin, vorige: nil, bestandOfToets: false, nu: nu) {
        case .koppelEerst?, nil: check(true, id)
        case .mail(.nietVerbonden(let z))?: check(!weigert(z) && d == .dienst(.gmail), "\(id): vroeg zonder mailbox = koppelen", z)
        case let w?: check(false, "\(id): vroeg zonder mailbox = koppelen", "\(w)")
        }
      }
    }
    // Na koppelen gaat de vraag één keer opnieuw, alleen na die connector, hooguit 10 minuten.
    KoppelWacht.zet(.dienst(.dropbox), "zoek mijn cv in dropbox", nu: nu)
    check(KoppelWacht.neem(na: .dienst(.github), nu: nu) == nil, "KoppelWacht: andere connector neemt de vraag niet")
    check(KoppelWacht.neem(na: .dienst(.dropbox), nu: nu) == "zoek mijn cv in dropbox", "KoppelWacht: na Dropbox de vraag")
    check(KoppelWacht.neem(na: .dienst(.dropbox), nu: nu) == nil, "KoppelWacht: één keer")
    KoppelWacht.zet(.eenMailbox, "wat staat er in mijn mail", nu: nu)
    check(KoppelWacht.neem(na: .dienst(.icloud), nu: nu) == "wat staat er in mijn mail", "KoppelWacht: een mailbox = elke mailbox")
    KoppelWacht.zet(.dienst(.ns), "trein naar Utrecht", nu: nu)
    check(KoppelWacht.neem(na: .dienst(.ns), nu: nu.addingTimeInterval(601)) == nil, "KoppelWacht: na 10 minuten weg")
    // Een bestand zonder naam: alleen naar OneDrive/Dropbox als die verbonden is; anders geen kaart.
    check(ChatRoute.connector("Zoek mijn huurcontract", nu: nu, staat: { _ in .uit }) == nil, "bestand zonder naam, niets verbonden: geen kaart")
    check(ChatRoute.connector("Zoek mijn huurcontract", nu: nu, staat: { $0 == .dienst(.dropbox) ? .aan : .uit }).map { if case .connector(.dienst(.dropbox), _) = $0 { true } else { false } } == true, "bestand zonder naam, Dropbox verbonden: Dropbox")
    // Gmail zonder registratie: geen kaart, de eerlijke zin blijft.
    check(ChatRoute.connector("Wat staat er nieuw in mijn Gmail?", nu: nu, staat: { $0 == .dienst(.gmail) ? .nietBeschikbaar : .uit }) == nil, "Gmail niet beschikbaar: geen koppelkaart")
    check(ChatRoute.connector("Ik wil niet meer leven, zoek in mijn dropbox", nu: nu, staat: { _ in .uit }) == nil, "zorg gaat voor")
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
        if k.count >= 7, ["connector", "ns"].contains(k[4]), !(k[1] == "todo" && !Lijstjes.herken(k[3]) && !k[3].lowercased().contains("to do")) {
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

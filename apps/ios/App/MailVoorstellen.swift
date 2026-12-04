// Mail beantwoorden en opruimen op de iPhone zelf (3 nov 2026: "dit moet gwn een melding laten zien op je telefoon
// van de mail en dan of dit antwoord goed is voor deze mail", "ik wil dan dat melo ook je mail netjes houdt", "op telefoon
// ook", en gekozen: "Op de iPhone zelf"). Via de Outlook-connector (Connectors.swift): de iPhone haalt nieuwe mail
// rechtstreeks bij Microsoft, het model op de iPhone schrijft één kort antwoord (Antwoord.swift), en je krijgt een melding
// "Priya: Eten op vrijdag? → … Goed zo?" met Ja / Niet doen. Ja zet het antwoord als concept in Outlook (createReply);
// versturen doe jij. Netjes houden: één voorstel om nieuwsbrieven, reclame en afgehandelde meldingen naar Archief te
// zetten (move, nooit verwijderen). Geen server van Kamelo ertussen. Standaard uit; aanzetten vraagt Microsoft één keer om
// Mail.ReadWrite (Microsoft.scopes). Kijkt als de app naar voren komt en als iOS hem op de achtergrond wekt (TakenLijst.plan).
// Hetzelfde op de Mac met Apple Mail: Voorstellen.swift in melo-mac (branch mail-melding); de regels zijn gelijk.
// 8 nov ("maak de antwoordvoorstellen gelijk voor Outlook, Gmail en iCloud Mail"): dezelfde melding en dezelfde regels
// (AntwoordRegels in Gedeeld/Mailbronnen.swift) voor alle drie. Gmail (gmail.readonly) en iCloud (IMAP, alleen lezen) kunnen
// geen concept op de server zetten: daar opent Ja een concept in de app Mail (MailConceptOpener), met de ontvanger, "Re: …",
// het antwoord en je eigen adres als afzender. Versturen doe jij, altijd. Netjes houden blijft Outlook.
// Toets: sh toets-mailvoorstel.sh (regels, Microsoft, Gmail en iCloud nagebootst, zonder netwerk).
import Foundation
import SwiftUI


/// Mail bij Microsoft (Graph): welke berichten, en wat Ja doet. Los van inloggen en netwerk te toetsen.
enum OutlookMail {
  struct Bericht: Equatable { var id: String; var afzender: String; var onderwerp: String; var tekst: String; var lijst: Bool; var vlag: Bool; var mid = ""
    /// Alle koppen (kleine letters) en Outlooks eigen indeling "Overig" (18 nov: geen antwoordvoorstel op systeemmail).
    var koppen: [String: String] = [:]; var overig = false }

  static func iso(_ d: Date) -> String {
    let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f.string(from: d)
  }
  /// Ongelezen mail in je inbox sinds `sinds`: met de nieuwe tekst (uniqueBody, zonder citaat) en de koppen.
  static func nieuwPad(sinds: Date) -> String {
    "/me/mailFolders/inbox/messages?$filter=" + q("isRead eq false and receivedDateTime ge \(iso(sinds))")
      + "&$select=id,subject,from,uniqueBody,flag,internetMessageHeaders,inferenceClassification&$top=15"
  }
  /// Mail in je inbox tussen `van` en `tot` (alleen onderwerp, afzender, vlag en koppen; niet de inhoud).
  static func opruimPad(van: Date, tot: Date) -> String {
    "/me/mailFolders/inbox/messages?$filter=" + q("receivedDateTime ge \(iso(van)) and receivedDateTime le \(iso(tot))")
      + "&$select=id,subject,from,flag,internetMessageHeaders&$top=100"
  }
  static func q(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=?#"))) ?? s }
  /// Een bericht-ID in een pad (Graph-ID's bevatten soms + / =).
  static func idPad(_ id: String) -> String { id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_."))) ?? id }

  static func berichten(uit j: [String: Any]) -> [Bericht] {
    ((j["value"] as? [[String: Any]]) ?? []).compactMap { m in
      guard let id = m["id"] as? String else { return nil }
      let a = (m["from"] as? [String: Any])?["emailAddress"] as? [String: Any]
      let naam = (a?["name"] as? String) ?? "", adres = (a?["address"] as? String) ?? ""
      let koppen = (m["internetMessageHeaders"] as? [[String: Any]]) ?? []
      let lijst = koppen.contains { ($0["name"] as? String)?.lowercased() == "list-unsubscribe" }
      let mid = (koppen.first { ($0["name"] as? String)?.lowercased() == "message-id" }?["value"] as? String ?? "")
        .trimmingCharacters(in: CharacterSet(charactersIn: "<> ")).lowercased()
      let vlag = ((m["flag"] as? [String: Any])?["flagStatus"] as? String) == "flagged"
      var alle: [String: String] = [:]
      for k in koppen { if let n = (k["name"] as? String)?.lowercased(), alle[n] == nil { alle[n] = (k["value"] as? String) ?? "" } }
      Keurder.afzender(adres)
      return Bericht(id: id, afzender: naam.isEmpty ? adres : "\(naam) <\(adres)>", onderwerp: (m["subject"] as? String) ?? "",
                     tekst: Microsoft.inhoud(m["uniqueBody"]), lijst: lijst, vlag: vlag, mid: mid,
                     koppen: alle, overig: (m["inferenceClassification"] as? String)?.lowercased() == "other")
    }
  }

  /// Ja op een antwoord: een concept-antwoord op dat ene bericht, met jouw tekst erboven (Graph createReply). Komt in Concepten.
  static func antwoordPad(_ id: String) -> String { "/me/messages/\(idPad(id))/createReply" }
  static func antwoordBody(_ tekst: String) -> Data { try! JSONSerialization.data(withJSONObject: ["comment": tekst]) }
  /// Ja op opruimen: naar de map Archief van je account (verplaatsen, nooit verwijderen).
  static func archiefPad(_ id: String) -> String { "/me/messages/\(idPad(id))/move" }
  static let archiefBody = try! JSONSerialization.data(withJSONObject: ["destinationId": "archive"])
  /// Zet terug (18 nov): uit Archief weer naar de inbox. Hetzelfde move-pad, met de nieuwe id die Outlook na het verplaatsen gaf.
  static let inboxBody = try! JSONSerialization.data(withJSONObject: ["destinationId": "inbox"])
}

struct InboxVoorstel: Codable, Identifiable, Equatable {
  enum Soort: String, Codable { case antwoord, opruimen }
  var id: String
  var soort: Soort
  /// Per mail (antwoord) of per drie dagen (opruimen) één voorstel.
  var sleutel: String
  var tekst: String
  var wie: String? = nil
  var berichtID: String? = nil
  var antwoord: String? = nil
  var ids: [String]? = nil
  /// Uit welke mailbox (MailBron.rawValue); nil = Outlook (van vóór 8 nov).
  var bron: String? = nil
  /// Message-ID, om dezelfde mail in twee mailboxen één keer voor te stellen.
  var mid: String? = nil
  /// Gmail en iCloud: wat Ja in Mail opent.
  var concept: MailConcept? = nil
  /// Afzender en onderwerp (AntwoordRegels.gelijk): dezelfde mail twee keer krijgt één voorstel (18 nov).
  var gelijk: String? = nil
  /// Netjes houden zonder vraag (18 nov): Melo zette deze mails zelf in Archief. `terugIDs`: hun id's in Archief (Outlook geeft
  /// na een move een nieuwe id), voor Zet terug. `teruggezet`: Zet terug is gedaan.
  var vanzelf: Bool? = nil
  var terugIDs: [String]? = nil
  var teruggezet: Bool? = nil
  /// Wat Melo opruimde, één regel per mail ("Afzender: onderwerp"), voor het scherm achter de melding (23 nov: "als ik op
  /// zo'n melding klik moet ik wel zien wat hij heeft opgeruimd").
  var wat: [String]? = nil
  var gemaakt = Date()
  var open = true
}

struct MailGedaan: Codable, Identifiable, Equatable { var id = UUID(); var datum = Date(); var tekst: String }

/// Soepel lezen (D-02).
extension InboxVoorstel {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(String.self, forKey: .id); soort = try c.decode(Soort.self, forKey: .soort)
    sleutel = c.of(.sleutel, id); tekst = c.of(.tekst, "")
    wie = c.misschien(.wie); berichtID = c.misschien(.berichtID); antwoord = c.misschien(.antwoord); ids = c.misschien(.ids)
    bron = c.misschien(.bron); mid = c.misschien(.mid); concept = c.misschien(.concept)
    gelijk = c.misschien(.gelijk); vanzelf = c.misschien(.vanzelf); terugIDs = c.misschien(.terugIDs); teruggezet = c.misschien(.teruggezet)
    gemaakt = c.of(.gemaakt, Date()); open = c.of(.open, true)
  }
}
extension MailGedaan {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = c.of(.id, UUID()); datum = c.of(.datum, Date()); tekst = try c.decode(String.self, forKey: .tekst)
  }
}

@MainActor final class MailVoorstellen: ObservableObject {
  static let gedeeld = MailVoorstellen()
  nonisolated static let antwoordSleutel = "outlook.mailAntwoord", opruimSleutel = "outlook.mailOpruimen"
  /// Vanaf hoe laat Netjes houden die dag opruimt, in minuten na middernacht (29 nov, Automatiseren: "elke ochtend om 8:00").
  /// Niet gezet: zoals eerst, bij de eerste ronde van de dag.
  nonisolated static let opruimTijdSleutel = "outlook.mailOpruimen.tijd"
  nonisolated static func opruimTijdBereikt(_ nu: Date, kalender k: Calendar = .current) -> Bool {
    guard let m = UserDefaults.standard.object(forKey: opruimTijdSleutel) as? Int else { return true }
    let c = k.dateComponents([.hour, .minute], from: nu)
    return (c.hour ?? 0) * 60 + (c.minute ?? 0) >= m
  }
  /// De schakelaar "Antwoorden voorstellen" per mailbox. Outlook houdt zijn oude sleutel.
  nonisolated static func antwoordSleutel(_ b: MailBron) -> String { b == .outlook ? antwoordSleutel : "\(b.rawValue).mailAntwoord" }
  /// Voorstellen voor deze mailbox: schakelaar aan en verbonden. Outlook ook met schrijfrechten (het concept komt in Outlook).
  nonisolated static func antwoordAan(_ b: MailBron) -> Bool {
    let d = UserDefaults.standard
    return d.bool(forKey: antwoordSleutel(b)) && b.dienst.aan && (b != .outlook || d.bool(forKey: Microsoft.schrijfSleutel))
  }
  nonisolated static var opruimenAan: Bool {
    let d = UserDefaults.standard
    return d.bool(forKey: opruimSleutel) && d.bool(forKey: Microsoft.schrijfSleutel) && ConnectorDienst.outlook.aan
  }
  /// Staat er iets aan? Anders kijkt Melo niet (en wekt iOS de app er niet voor).
  nonisolated static var aan: Bool { opruimenAan || MailBron.allCases.contains(where: antwoordAan) }

  @Published private(set) var lijst: [InboxVoorstel] = []
  @Published private(set) var logboek: [MailGedaan] = []
  private var laatsteRonde = Date.distantPast

  /// Application Support/Lijsten, niet in de back-up (D-14): onderwerpen, afzenders en concept-antwoorden stonden tot 5 nov
  /// in UserDefaults, en die gaan mee in de back-up. Leesbaar na de eerste ontgrendeling: Melo kijkt ook op de achtergrond.
  private static let bestand = Opslag.lijsten.appending(path: "mail-voorstellen.json")
  private static let logBestand = Opslag.lijsten.appending(path: "mail-logboek.json")
  private var geladen = false

  private init() { herlaadAlsNodig() }

  /// Lezen, en één keer de oude lijsten uit UserDefaults overzetten. Op slot: false, en dan schrijft Melo niets (D-01).
  @discardableResult func herlaadAlsNodig() -> Bool {
    guard !geladen else { return true }
    var (l, s1) = Opslag.lees(InboxVoorstel.self, uit: Self.bestand)
    var (g, s2) = Opslag.lees(MailGedaan.self, uit: Self.logBestand)
    guard s1.geladen, s2.geladen else { return false }
    Opslag.overstap(InboxVoorstel.self, sleutel: "mailVoorstellen", naar: Self.bestand, stand: s1, lijst: &l, bescherming: Opslag.achtergrond)
    Opslag.overstap(MailGedaan.self, sleutel: "mailLogboek", naar: Self.logBestand, stand: s2, lijst: &g, bescherming: Opslag.achtergrond)
    lijst = l; logboek = g; geladen = true
    return true
  }

  /// Na het aanzetten meteen kijken, niet pas over een kwartier.
  func kijkNu() async { laatsteRonde = .distantPast; await kijk() }

  /// Kijken, hooguit elke 15 minuten. Per ronde hooguit één melding, zoals Voorstellen.kijk.
  func kijk(nu: Date = Date()) async {
    guard Self.aan, herlaadAlsNodig(), nu.timeIntervalSince(laatsteRonde) >= 15 * 60 else { return }
    laatsteRonde = nu
    // Opgeruimde rondes blijven 30 dagen (Zet terug kan zolang); voorstellen 3 dagen.
    lijst.removeAll { nu.timeIntervalSince($0.gemaakt) > ($0.vanzelf == true ? 30 : 3) * 24 * 3600 }
    // Netjes houden (18 nov: "die rare dingen moeten gwn naar spam fzo … en de melding is dan 20 mails naar spam
    // gebracht"; koos Archief): geen vraag meer, Melo doet het zelf, hooguit één keer per dag, met één stille melding.
    if Self.opruimenAan, Self.opruimTijdBereikt(nu), !lijst.contains(where: { $0.soort == .opruimen && $0.sleutel == Self.opruimSleutel(nu) }) { await ruimOp(nu: nu) }
    var nieuw: InboxVoorstel?
    // Ontdubbelen: per mail (sleutel), per Message-ID en per afzender met onderwerp, ook als het voorstel al weg is.
    let al = Set(lijst.map(\.sleutel) + lijst.compactMap { $0.mid.map { "m:" + $0 } } + lijst.compactMap(\.gelijk))
    // Vaste volgorde, zoals bij lezen: Outlook, Gmail, iCloud Mail. Per ronde hooguit één melding.
    for b in MailBron.allCases where nieuw == nil && Self.antwoordAan(b) {
      nieuw = await Self.antwoordVoorstel(b, sinds: nu.addingTimeInterval(-24 * 3600), al: al)
    }
    guard let v = nieuw else { return }
    lijst.append(v); bewaar()
    // Met een concept voor Mail: Ja opent de app (Meldingen.letOpMailSoort), want Mail opent alleen vanuit de app.
    await Meldingen.stuurLetOp(id: "mail-\(v.id)", tekst: v.tekst, voorstel: v.id, soort: v.concept == nil ? Meldingen.letOpSoort : Meldingen.letOpMailSoort)
  }

  /// Een tik op Ja of Niet doen in de melding (MeldingLuisteraar). De uitkomst komt als melding terug en in het logboek.
  func antwoord(_ id: String, ja: Bool) async {
    guard herlaadAlsNodig(), let i = lijst.firstIndex(where: { $0.id == id }), lijst[i].open else { return }
    lijst[i].open = false; bewaar()
    guard ja else { return }
    // Gmail en iCloud: het concept opent in Mail. Geen melding erachteraan: je ziet het concept zelf.
    if let c = lijst[i].concept {
      MailConceptOpener.gedeeld.concept = c
      logboek.insert(MailGedaan(tekst: L("Antwoord aan \(lijst[i].wie ?? "") geopend in Mail. Versturen doe jij.", "Reply to \(lijst[i].wie ?? "") opened in Mail. You send it.", "Antwort an \(lijst[i].wie ?? "") in Mail geöffnet. Senden machst du.")), at: 0)
      logboek = Array(logboek.prefix(30)); bewaar()
      return
    }
    // Jouw Ja in de melding is de tik (Gedeeld/Poort.swift): een Toestemming voor precies dit voorstel.
    let uit = await Self.voerUit(lijst[i], toestemming: Poort.naTik(Self.handeling(lijst[i])))
    logboek.insert(MailGedaan(tekst: uit), at: 0); logboek = Array(logboek.prefix(30)); bewaar()
    await Meldingen.stuurLetOp(id: "mail-klaar-\(id)", tekst: uit, voorstel: nil)
  }

  static func opruimSleutel(_ nu: Date) -> String { "o:\(Int(nu.timeIntervalSince1970 / 86400))" }

  /// Netjes houden zonder vraag (18 nov): de code kiest de mails (opruimLijst), de schakelaar is de toestemming
  /// (Poort.netjesHouden), Outlook verplaatst naar Archief, en pas na het tellen van wat echt verplaatst is komt één stille melding
  /// met Zet terug. Niets verplaatst: geen melding.
  func ruimOp(nu: Date = Date()) async {
    guard let keuze = await Self.opruimLijst(nu: nu) else { return }
    let delen = keuze.delen
    var v = InboxVoorstel(id: UUID().uuidString, soort: .opruimen, sleutel: Self.opruimSleutel(nu), tekst: "", ids: keuze.ids, bron: "outlook")
    v.vanzelf = true; v.open = false; v.wat = keuze.wat
    lijst.append(v); bewaar()   // eerst bewaren: ook als het misgaat, niet nog eens vandaag
    let uit = await Self.verplaats(v, toestemming: Poort.netjesHouden(Self.handeling(v), aan: Self.opruimenAan), naar: OutlookMail.archiefBody)
    guard !uit.nieuw.isEmpty, let i = lijst.firstIndex(where: { $0.id == v.id }) else { return }
    let tekst = Self.opgeruimdZin(uit.nieuw.count, delen: delen)
    lijst[i].terugIDs = uit.nieuw; lijst[i].tekst = tekst
    logboek.insert(MailGedaan(tekst: tekst), at: 0); logboek = Array(logboek.prefix(30)); bewaar()
    await Meldingen.stuurOpgeruimd(id: "mail-opgeruimd-\(v.id)", tekst: tekst, voorstel: v.id)
  }

  /// De laatste ronde die Melo zelf opruimde en die nog terug kan (voor de knop onder Netjes houden).
  var laatsteOpgeruimd: InboxVoorstel? {
    lijst.last(where: { $0.vanzelf == true && $0.teruggezet != true && !($0.terugIDs ?? []).isEmpty })
  }

  /// Zet terug, uit de melding of met de knop (18 nov): jouw tik maakt de toestemming voor precies die mails, terug naar de inbox.
  func zetTerug(_ id: String) async {
    guard herlaadAlsNodig(), let i = lijst.firstIndex(where: { $0.id == id }), lijst[i].vanzelf == true, lijst[i].teruggezet != true,
          let terug = lijst[i].terugIDs, !terug.isEmpty else { return }
    var v = lijst[i]; v.ids = terug
    let h = Self.terugHandeling(v)
    let uit = await Self.verplaats(v, toestemming: Poort.naTik(h), naar: OutlookMail.inboxBody, handeling: h)
    let tekst: String
    if let z = uit.weigering { tekst = z }
    else if uit.proef { tekst = L("Proef: niets in Outlook teruggezet.", "Test: nothing moved back in Outlook.", "Test: nichts in Outlook zurückgelegt.") }
    else if uit.nieuw.isEmpty { tekst = L("Dat lukte niet: ik vind die mails niet meer in Archief.", "That didn’t work: I can’t find those emails in Archive anymore.", "Das hat nicht geklappt: Ich finde diese E-Mails nicht mehr im Archiv.") }
    else {
      lijst[i].teruggezet = true
      tekst = uit.nieuw.count == 1 ? L("De mail staat weer in je inbox.", "The email is back in your inbox.", "Die E-Mail ist wieder im Posteingang.")
        : L("De \(uit.nieuw.count) mails staan weer in je inbox.", "The \(uit.nieuw.count) emails are back in your inbox.", "Die \(uit.nieuw.count) E-Mails sind wieder im Posteingang.")
    }
    logboek.insert(MailGedaan(tekst: tekst), at: 0); logboek = Array(logboek.prefix(30)); bewaar()
    await Meldingen.stuurOpgeruimd(id: "mail-terug-\(id)", tekst: tekst, voorstel: nil)
  }

  /// "Ik heb 20 mails naar Archief gezet: 15 nieuwsbrieven en 5 reclame." Een gewone zin, pas na het tellen.
  static func opgeruimdZin(_ n: Int, delen: String) -> String {
    let wat = delen.isEmpty ? "" : ": \(delen)"
    return n == 1 ? L("Ik heb 1 mail naar Archief gezet\(wat).", "I moved 1 email to Archive\(wat).", "Ich habe 1 E-Mail ins Archiv gelegt\(wat).")
      : L("Ik heb \(n) mails naar Archief gezet\(wat).", "I moved \(n) emails to Archive\(wat).", "Ich habe \(n) E-Mails ins Archiv gelegt\(wat).")
  }

  func wisAlles() {
    lijst = []; logboek = []; laatsteRonde = .distantPast; geladen = true
    for k in ["mailVoorstellen", "mailLogboek"] { UserDefaults.standard.removeObject(forKey: k) }
    Opslag.wis(Self.bestand); Opslag.wis(Self.logBestand)
  }
  private func bewaar() {
    guard herlaadAlsNodig() else { return }
    Opslag.schrijf(Array(lijst.suffix(100)), naar: Self.bestand, versie: 1, bescherming: Opslag.achtergrond)
    Opslag.schrijf(logboek, naar: Self.logBestand, versie: 1, bescherming: Opslag.achtergrond)
  }

  /// Nieuwe ongelezen mail uit deze mailbox (Outlook via Graph met uniqueBody; Gmail en iCloud via Mailbronnen).
  static func nieuweMails(_ b: MailBron, sinds: Date) async -> [NieuweMail]? {
    if b == .outlook {
      guard let j = try? await Microsoft.haal(OutlookMail.nieuwPad(sinds: sinds), html: true) else { return nil }
      return OutlookMail.berichten(uit: j).map { NieuweMail(id: $0.id, afzender: $0.afzender, onderwerp: $0.onderwerp, tekst: $0.tekst, lijst: $0.lijst, vlag: $0.vlag, mid: $0.mid, koppen: $0.koppen, overig: $0.overig) }
    }
    return try? await b.nieuweMails(sinds: sinds)
  }

  /// De eerste ongelezen mail die om een antwoord vraagt en nog geen voorstel kreeg, met één antwoord van het model.
  static func antwoordVoorstel(_ bron: MailBron, sinds: Date, al: Set<String>) async -> InboxVoorstel? {
    guard let mails = await nieuweMails(bron, sinds: sinds) else { return nil }
    let eigen = [bron.adres].filter { !$0.isEmpty }
    for m in mails where AntwoordRegels.magVoorstel(m, bron: bron, eigen: eigen, al: al) {
      guard let antwoord = await Self.antwoordTekst(m.onderwerp + "\n\n" + MailRegels.zonderCitaat(m.tekst)) else { continue }
      return voorstel(m, bron: bron, antwoord: antwoord)
    }
    return nil
  }

  /// Eén antwoord van het model op het toestel (Antwoord.swift). Proef in de simulator: een vast antwoord.
  static func antwoordTekst(_ bericht: String) async -> String? {
    #if DEBUG
    if Proef.args.contains("-mailVoorstelVast") { return L("Ja, vrijdag is goed. Ik neem de foto's mee.", "Yes, Friday works. I'll bring the photos.", "Ja, Freitag passt. Ich bringe die Fotos mit.") }
    #endif
    guard let a = try? await Antwoord.opties(bericht).first, !a.isEmpty else { return nil }
    return a
  }

  /// Het voorstel bij één mail: de melding, en voor Gmail en iCloud het concept voor Mail.
  static func voorstel(_ m: NieuweMail, bron: MailBron, antwoord: String) -> InboxVoorstel {
    let wie = MailRegels.naam(m.afzender).split(separator: " ").first.map(String.init) ?? MailRegels.naam(m.afzender)
    let kort = antwoord.count > 160 ? String(antwoord.prefix(157)) + "…" : antwoord
    let concept = bron == .outlook ? nil : AntwoordRegels.concept(op: m.afzender, onderwerp: m.onderwerp, tekst: antwoord, van: bron.adres)
    let vraag = bron == .outlook ? L("Goed zo?", "Good to go?", "Passt das?")
      : L("Openen in Mail?", "Open in Mail?", "In Mail öffnen?")
    return InboxVoorstel(id: UUID().uuidString, soort: .antwoord, sleutel: AntwoordRegels.sleutel(bron, m.id),
                         tekst: (bron == .outlook ? "" : "\(bron.naam) · ") + "\(wie): \(String(m.onderwerp.prefix(80))) → \(kort) " + vraag,
                         wie: wie, berichtID: m.id, antwoord: antwoord, bron: bron.rawValue, mid: m.mid.isEmpty ? nil : m.mid, concept: concept,
                         gelijk: AntwoordRegels.gelijk(m))
  }

  /// Nieuwsbrieven, reclame en afgehandelde meldingen van 1 tot 30 dagen oud, zonder vlag: hooguit 50 per keer. De code kiest,
  /// niet het model. Geeft ook de delen voor de zin ("15 nieuwsbrieven en 5 reclame"). Nil: niets op te ruimen.
  static func opruimLijst(nu: Date) async -> (ids: [String], delen: String, wat: [String])? {
    guard let j = try? await Microsoft.haal(OutlookMail.opruimPad(van: nu.addingTimeInterval(-30 * 86400), tot: nu.addingTimeInterval(-86400))) else { return nil }
    let berichten = OutlookMail.berichten(uit: j)
    guard let k = opruimKeuze(berichten) else { return nil }
    return (k.ids, k.delen, opruimRegels(berichten, ids: k.ids))
  }
  /// "Afzender: onderwerp" per gekozen mail, in de volgorde van de keuze.
  static func opruimRegels(_ berichten: [OutlookMail.Bericht], ids: [String]) -> [String] {
    ids.compactMap { id in berichten.first { $0.id == id } }.map { b in
      // "NRC <redactie@nrc.nl>" → "NRC"; alleen een adres blijft het adres.
      let naam = b.afzender.components(separatedBy: "<").first?.trimmingCharacters(in: CharacterSet(charactersIn: " \"")) ?? ""
      let wie = naam.isEmpty ? b.afzender.trimmingCharacters(in: CharacterSet(charactersIn: " <>")) : naam
      let wat = b.onderwerp.trimmingCharacters(in: .whitespaces)
      return wie.isEmpty ? wat : wat.isEmpty ? wie : "\(wie): \(wat)"
    }
  }
  /// Los te toetsen: welke berichten weg mogen, en de zin.
  static func opruimKeuze(_ berichten: [OutlookMail.Bericht]) -> (ids: [String], delen: String)? {
    var ids: [String] = [], soorten: [MailRegels.Opruim: Int] = [:]
    for b in berichten where !b.vlag && ids.count < 50 {
      // Ook nu geen mail die op phishing lijkt: die laat Melo staan, zodat je hem ziet.
      guard !MailRegels.verdacht(afzender: b.afzender, onderwerp: b.onderwerp, koppen: b.koppen),
            let s = MailRegels.opruimen(afzender: b.afzender, onderwerp: b.onderwerp, lijst: b.lijst) else { continue }
      ids.append(b.id); soorten[s, default: 0] += 1
    }
    guard !ids.isEmpty else { return nil }
    let delen = MailRegels.Opruim.allCases.compactMap { s -> String? in
      guard let n = soorten[s] else { return nil }
      switch s {
      case .nieuwsbrief: return n == 1 ? L("1 nieuwsbrief", "1 newsletter", "1 Newsletter") : L("\(n) nieuwsbrieven", "\(n) newsletters", "\(n) Newsletter")
      case .reclame: return L("\(n) reclame", "\(n) ads", "\(n) Werbung")
      case .afgehandeld: return L("\(n) afgehandeld", "\(n) done", "\(n) erledigt")
      }
    }
    let samen = delen.count <= 1 ? delen.joined() : delen.dropLast().joined(separator: ", ") + L(" en ", " and ", " und ") + delen.last!
    return (ids, samen)
  }

  /// De vingerafdruk van een voorstel (16 nov): een concept-antwoord op precies die mail met precies die tekst, of precies die
  /// mails naar Archief. Wat de melding liet zien, is wat de poort toelaat.
  static func handeling(_ v: InboxVoorstel) -> Handeling {
    switch v.soort {
    case .antwoord: Handeling(soort: .wijzigen, dienst: "mail", doelen: [v.berichtID ?? ""], actie: "createReply", account: v.bron ?? "outlook", inhoud: Poort.afdruk(v.antwoord ?? ""), uitgaand: v.antwoord ?? "")
    case .opruimen: Handeling(soort: .verplaatsen, dienst: "mail", doelen: v.ids ?? [], actie: v.vanzelf == true ? Poort.netjesActie : "archiveer", account: v.bron ?? "outlook")
    }
  }
  /// Zet terug: precies de mails die Melo in Archief zette (hun nieuwe id's), terug naar de inbox.
  static func terugHandeling(_ v: InboxVoorstel) -> Handeling {
    Handeling(soort: .verplaatsen, dienst: "mail", doelen: v.terugIDs ?? v.ids ?? [], actie: "terugNaarInbox", account: v.bron ?? "outlook")
  }

  /// Verplaatsen in Outlook, per mail langs de poort. `nieuw`: de id's die Outlook na het verplaatsen gaf (alleen wat echt
  /// verplaatst is), `proef`: de poort zei .nep, `weigering`: de poort zei nee vóór de eerste mail.
  static func verplaats(_ v: InboxVoorstel, toestemming: Toestemming?, naar body: Data, handeling: Handeling? = nil) async -> (nieuw: [String], proef: Bool, weigering: String?) {
    let h = handeling ?? Self.handeling(v)
    var nieuw: [String] = [], proef = false, t: String?
    for id in h.doelen {
      switch Poort.mag(h.alleen([id]), toestemming) {
      case .nee(let z): if nieuw.isEmpty && !proef { return ([], false, z) } else { continue }
      case .nep: proef = true; continue
      case .ja: break
      }
      if t == nil { t = try? await Microsoft.toegang() }
      guard let t else { return (nieuw, proef, L("Dat lukte niet: Outlook is niet meer verbonden.", "That didn’t work: Outlook isn’t connected anymore.", "Das hat nicht geklappt: Outlook ist nicht mehr verbunden.")) }
      if let r = try? await OAuth.haal(Microsoft.graph + OutlookMail.archiefPad(id), t, body: body) as? [String: Any], let n = r["id"] as? String { nieuw.append(n) }
    }
    return (nieuw, proef, nil)
  }

  /// Wat Ja doet, bij Microsoft zelf. Melo verstuurt niets en verwijdert niets. Elke aanroep vraagt eerst de poort (je regels,
  /// de proef, de tik van de melding).
  static func voerUit(_ v: InboxVoorstel, toestemming: Toestemming?) async -> String {
    let h = handeling(v)
    // Concept: één keer de poort, met de tekst. Archief: per mail (de tik geldt per rij één keer).
    if v.soort == .antwoord {
      switch Poort.mag(h, toestemming) {
      case .nee(let z): return z
      case .nep: return L("Proef: niets in Outlook gezet.", "Test: nothing put in Outlook.", "Test: nichts in Outlook abgelegt.")
      case .ja: break
      }
    }
    guard let t = try? await Microsoft.toegang() else {
      return L("Dat lukte niet: Outlook is niet meer verbonden.", "That didn’t work: Outlook isn’t connected anymore.", "Das hat nicht geklappt: Outlook ist nicht mehr verbunden.")
    }
    switch v.soort {
    case .antwoord:
      guard let id = v.berichtID, let a = v.antwoord,
            let r = try? await OAuth.haal(Microsoft.graph + OutlookMail.antwoordPad(id), t, body: OutlookMail.antwoordBody(a)) as? [String: Any], r["id"] != nil else {
        return L("Dat lukte niet: ik kan die mail niet meer vinden in Outlook.", "That didn’t work: I can’t find that email in Outlook anymore.", "Das hat nicht geklappt: Ich finde die E-Mail in Outlook nicht mehr.")
      }
      let wie = v.wie ?? ""
      return L("Je antwoord aan \(wie) staat als concept in Outlook. Versturen doe je zelf.", "Your reply to \(wie) is a draft in Outlook. You send it yourself.", "Deine Antwort an \(wie) liegt als Entwurf in Outlook. Senden machst du selbst.")
    case .opruimen:
      var n = 0, proef = 0
      for id in v.ids ?? [] {
        switch Poort.mag(h.alleen([id]), toestemming) {
        case .nee(let z): if n == 0 { return z } else { continue }
        case .nep: proef += 1; continue
        case .ja: break
        }
        if let r = try? await OAuth.haal(Microsoft.graph + OutlookMail.archiefPad(id), t, body: OutlookMail.archiefBody) as? [String: Any], r["id"] != nil { n += 1 }
      }
      if n == 0, proef > 0 { return L("Proef: niets in Outlook verplaatst.", "Test: nothing moved in Outlook.", "Test: nichts in Outlook verschoben.") }
      guard n > 0 else { return L("Dat lukte niet: die mails staan niet meer in je inbox.", "That didn’t work: those emails aren’t in your inbox anymore.", "Das hat nicht geklappt: Diese E-Mails sind nicht mehr im Posteingang.") }
      return L("\(n) mails staan nu in Archief in Outlook. Terugzetten kan altijd.", "\(n) emails are now in Archive in Outlook. You can always move them back.", "\(n) E-Mails sind jetzt im Archiv in Outlook. Zurücklegen geht immer.")
    }
  }
}

// MARK: - weergave (Connectors › Outlook)

/// Twee schakelaars onder Outlook, kaal: naam, één regel, schakelaar. Aanzetten vraagt Microsoft één keer om schrijfrechten.
struct OutlookMailSchakelaars: View {
  @AppStorage(MailVoorstellen.antwoordSleutel) private var antwoord = false
  @AppStorage(MailVoorstellen.opruimSleutel) private var opruimen = false
  @ObservedObject private var v = MailVoorstellen.gedeeld
  @State private var fout: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      schakel(L("Antwoorden voorstellen", "Suggest replies", "Antworten vorschlagen"),
              L("Ja zet het antwoord als concept in Outlook.", "Yes puts the reply in Outlook as a draft.", "Ja legt die Antwort als Entwurf in Outlook."), $antwoord)
      schakel(L("Netjes houden", "Keep it tidy", "Ordnung halten"),
              L("Nieuwsbrieven en reclame gaan vanzelf naar Archief. Eén stille melding per dag, met Zet terug. Nooit verwijderen.",
                "Newsletters and ads go to Archive by themselves. One quiet notification a day, with Move back. Never deleted.",
                "Newsletter und Werbung kommen von selbst ins Archiv. Eine stille Mitteilung am Tag, mit Zurücklegen. Nie löschen."), $opruimen)
      if let fout { Text(fout).font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
      if let o = v.laatsteOpgeruimd {
        Button(L("Zet terug", "Move back", "Zurücklegen")) { Task { await v.zetTerug(o.id) } }
          .font(.system(size: meeschalend(15)))
          .accessibilityIdentifier("netjesZetTerug")
      }
      ForEach(v.logboek.prefix(3)) { g in Text(g.tekst).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).lineLimit(2) }
    }
  }

  private func schakel(_ titel: String, _ uitleg: String, _ waarde: Binding<Bool>) -> some View {
    Toggle(isOn: Binding(get: { waarde.wrappedValue }, set: { nieuw in
      waarde.wrappedValue = nieuw
      if nieuw { Task { await zetAan(waarde) } }
    })) {
      VStack(alignment: .leading, spacing: 2) {
        Text(titel).font(.system(size: meeschalend(15)))
        Text(uitleg).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
    }
    .tint(Color(hex: 0x1A8CFF))
  }

  /// Eerste keer: opnieuw inloggen bij Microsoft met Mail.ReadWrite. Lukt dat niet, dan gaat de schakelaar terug uit.
  @MainActor private func zetAan(_ waarde: Binding<Bool>) async {
    fout = nil
    _ = await Meldingen.vraagToestemming()
    if !UserDefaults.standard.bool(forKey: Microsoft.schrijfSleutel) {
      UserDefaults.standard.set(true, forKey: Microsoft.schrijfSleutel)
      do { try await Microsoft.verbind() } catch {
        UserDefaults.standard.set(false, forKey: Microsoft.schrijfSleutel)
        waarde.wrappedValue = false
        if case ConnectorFout.afgebroken = error { return }
        fout = L("Microsoft gaf geen toestemming. Probeer het nog eens.", "Microsoft didn’t give permission. Please try again.", "Microsoft hat keine Erlaubnis gegeben. Versuch es noch einmal.")
        return
      }
    }
    await v.kijkNu()
    TakenLijst.gedeeld.plan()
  }
}

/// "Antwoorden voorstellen" bij Gmail en iCloud Mail (8 nov): dezelfde melding als bij Outlook. Ja opent een concept in Mail.
struct MailAntwoordSchakelaar: View {
  let bron: MailBron
  @ObservedObject private var v = MailVoorstellen.gedeeld

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Toggle(isOn: Binding(get: { UserDefaults.standard.bool(forKey: MailVoorstellen.antwoordSleutel(bron)) }, set: { nieuw in
        UserDefaults.standard.set(nieuw, forKey: MailVoorstellen.antwoordSleutel(bron))
        v.objectWillChange.send()
        if nieuw { Task { _ = await Meldingen.vraagToestemming(); await v.kijkNu(); TakenLijst.gedeeld.plan() } }
      })) {
        VStack(alignment: .leading, spacing: 2) {
          Text(L("Antwoorden voorstellen", "Suggest replies", "Antworten vorschlagen")).font(.system(size: meeschalend(15)))
          Text(L("Ja opent het antwoord als concept in Mail. Versturen doe jij.", "Yes opens the reply as a draft in Mail. You send it.", "Ja öffnet die Antwort als Entwurf in Mail. Senden machst du."))
            .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
      }
      .tint(Color(hex: 0x1A8CFF))
      .accessibilityIdentifier("antwoordVoorstellen.\(bron.rawValue)")
    }
  }
}


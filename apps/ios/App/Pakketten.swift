// Pakketten (13 nov 2026: "PostNL/DHL-pakketten ... super chill"). Melo onthoudt trackcodes die jij plakt, of die op
// een screenshot of in een document staan dat je deelt (App/BijlageLezen.swift), en zegt op "waar is mijn pakket?" welke er
// onderweg zijn, met een knop naar de volgpagina van de vervoerder. Herkennen: App/PakketCodes.swift (toets-pakketten.sh).
// - Alles op je iPhone: de lijst staat in Application Support (niet in de back-up van iCloud), hooguit 30 pakketten, en een
//   pakket valt na 30 dagen vanzelf weg. Je postcode (voor de volgpagina) staat alleen op je iPhone.
// - PostNL heeft geen API voor ontvangers (hun Shipping status API toont alleen pakketten van je eigen zakelijke klantnummer),
//   dus voor PostNL altijd de knop.
// - DHL live (13 nov: "DHL live, standaard uit"): zet je het aan, dan vraagt Melo de status van een DHL-pakket via
//   zoek.kamelo.eu/pakket (App Attest, de sleutel van DHL blijft op de relay, zoek-relay/worker.js). Alleen de code, en je
//   postcode als je die invulde, gaan naar DHL. Standaard uit.
import SwiftUI

struct Pakket: Codable, Identifiable, Equatable, Sendable {
  var code: String
  var vervoerder: PakketVervoerder
  var sinds: Date
  /// De laatste status van DHL live, en wanneer die opgehaald is (nil: nooit, of niet DHL).
  var status: String? = nil
  var statusTijd: Date? = nil
  /// Een volglink uit een mail (App/PakketCodes.swift, links): dan is code de link zelf en naam de host.
  var link: String? = nil
  var naam: String? = nil
  var id: String { vervoerder.rawValue + ":" + code }
  var titel: String { link != nil ? (naam ?? vervoerder.naam) : "\(vervoerder.naam) · \(code)" }
  func volg(postcode: String?) -> URL? { link.flatMap(URL.init(string:)) ?? vervoerder.volgLink(code, postcode: postcode) }
}

/// Wat DHL live teruggeeft (zoek-relay/worker.js, kortPakket).
struct DHLStatus: Decodable, Sendable {
  struct Stap: Decodable, Sendable { var tijd: String?; var tekst: String?; var plaats: String? }
  var gevonden: Bool
  var status: String?
  var beschrijving: String?
  var tijd: String?
  var plaats: String?
  var verwacht: String?
  var stappen: [Stap]?
}

@MainActor final class Pakketten: ObservableObject {
  static let gedeeld = Pakketten()
  static let schakel = "pakketten"
  static let postcodeSleutel = "pakketten.postcode"
  static let dhlLiveSleutel = "pakketten.dhlLive"
  static let hooguit = 30, dagen = 30

  @Published private(set) var lijst: [Pakket] = []

  /// Ophalen bij DHL via de relay (App/Zoeken.swift, ZoekDienst.pakket). In de toetsen leeg.
  var haalDHL: ((String, String?) async throws -> DHLStatus)? = { code, postcode in try await ZoekDienst.pakket(code: code, postcode: postcode) }

  static var postcode: String? {
    let p = (UserDefaults.standard.string(forKey: postcodeSleutel) ?? "").uppercased().filter { $0.isLetter || $0.isNumber }
    return p.isEmpty ? nil : p
  }
  static var dhlLive: Bool { UserDefaults.standard.bool(forKey: dhlLiveSleutel) }

  private static var bestand: URL? {
    guard let map = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      .appending(path: "Pakketten") else { return nil }
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true,
                                             attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
    var m = map
    var w = URLResourceValues(); w.isExcludedFromBackup = true
    try? m.setResourceValues(w)
    return map.appending(path: "pakketten.json")
  }

  init() {
    if let b = Self.bestand, let d = try? Data(contentsOf: b), let l = try? JSONDecoder().decode([Pakket].self, from: d) { lijst = l }
    ruimOp()
  }

  private func bewaar() {
    if Droog.aan { return }   // proef (14 nov): je pakketlijst blijft zoals hij is
    guard let b = Self.bestand, let d = try? JSONEncoder().encode(lijst) else { return }
    try? d.write(to: b, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }

  /// Ouder dan 30 dagen weg, en nooit meer dan 30.
  private func ruimOp(nu: Date = Date()) {
    let voor = lijst.count
    lijst.removeAll { nu.timeIntervalSince($0.sinds) > Double(Self.dagen) * 86400 }
    if lijst.count > Self.hooguit { lijst = Array(lijst.suffix(Self.hooguit)) }
    if lijst.count != voor { bewaar() }
  }

  /// Nieuwe codes erbij (een code die er al is, blijft staan). Geeft terug wat nieuw was.
  @discardableResult func onthoud(_ gevonden: [PakketCodes.Gevonden], nu: Date = Date()) -> [Pakket] {
    guard KoppelSchakel.aan(Self.schakel) else { return [] }
    var nieuw: [Pakket] = []
    for g in gevonden where !lijst.contains(where: { $0.code == g.code && $0.vervoerder == g.vervoerder }) {
      let p = Pakket(code: g.code, vervoerder: g.vervoerder, sinds: nu)
      lijst.append(p); nieuw.append(p)
    }
    if !nieuw.isEmpty { ruimOp(nu: nu); bewaar() }
    return nieuw
  }
  /// Uit de tekst van een screenshot, foto of document (App/BijlageLezen.swift): zonder vraag, zonder antwoord.
  func onthoud(uitTekst t: String) {
    let codes = PakketCodes.codes(in: t)
    onthoud(codes)
    // Geen code die Melo kent, wel een volglink van een winkel of bezorger: dan de link. Alleen als de tekst over een
    // bezorging gaat (review 13 nov: een brief van de bank met "volg uw aanvraag" is geen pakket).
    if codes.isEmpty, t.range(of: "(pakket|bezorg|zending|verzonden|onderweg|track|shipped|shipping|delivery|parcel|package|paket|sendung|zustell)",
                              options: [.regularExpression, .caseInsensitive]) != nil {
      onthoud(links: PakketCodes.links(in: t))
    }
  }
  @discardableResult func onthoud(links: [PakketCodes.Link], nu: Date = Date()) -> [Pakket] {
    guard KoppelSchakel.aan(Self.schakel) else { return [] }
    var nieuw: [Pakket] = []
    for l in links where !lijst.contains(where: { $0.link == l.url.absoluteString }) {
      let p = Pakket(code: l.url.absoluteString, vervoerder: .anders, sinds: nu, link: l.url.absoluteString, naam: l.naam)
      lijst.append(p); nieuw.append(p)
    }
    if !nieuw.isEmpty { ruimOp(nu: nu); bewaar() }
    return nieuw
  }

  func haalWeg(_ p: Pakket) { lijst.removeAll { $0.id == p.id }; bewaar() }
  func wis() { lijst = []; bewaar() }

  // MARK: in het gesprek

  /// "Waar is mijn pakket?" of een geplakte code: een antwoord met kaarten, zonder model. Nil: geen pakketvraag.
  /// Een lange tekst met een code erin (een geplakte mail met "vat samen") onthoudt de code, maar het model antwoordt.
  func actie(_ t: String) async -> KoppelActie? {
    guard KoppelSchakel.aan(Self.schakel) else { return nil }
    let gevonden = PakketCodes.codes(in: t)
    let vraag = PakketCodes.isVraag(t)
    // Een geplakte volglink van een winkel of bezorger (Budbee, Trunkrs, bol…): bewaren, en kort zeggen dat Melo hem bijhoudt.
    if gevonden.isEmpty, t.count <= 400, case let l = PakketCodes.links(in: t), !l.isEmpty {
      let nieuw = onthoud(links: l)
      if t.count <= 200 || vraag {
        let hier = l.compactMap { k in lijst.first { $0.link == k.url.absoluteString } }
        return await antwoord(hier, kop: nieuw.isEmpty ? L("Dit pakket houd ik al bij.", "I'm already tracking this parcel.", "Dieses Paket behalte ich schon im Blick.")
                                                       : L("Ik houd dit pakket voor je bij.", "I'll keep track of this parcel.", "Ich behalte dieses Paket im Blick."))
      }
      return nil
    }
    if !gevonden.isEmpty {
      onthoud(gevonden)
      guard t.count <= 160 || vraag else { return nil }
      let hier = gevonden.compactMap { g in lijst.first { $0.code == g.code && $0.vervoerder == g.vervoerder } }
      let kop = hier.count == 1 || Set(hier.map(\.code)).count == 1
        ? L("Ik houd dit pakket voor je bij. Vraag later gewoon \"waar is mijn pakket?\".",
            "I'll keep track of this parcel. Just ask \"where is my parcel?\" later.",
            "Ich behalte dieses Paket im Blick. Frag später einfach \"Wo ist mein Paket?\".")
        : L("Ik houd deze pakketten voor je bij.", "I'll keep track of these parcels.", "Ich behalte diese Pakete im Blick.")
      return await antwoord(hier, kop: kop)
    }
    guard vraag else { return nil }
    let k = t.lowercased()
    var open = lijst.reversed().map { $0 }
    // "Waar is mijn DHL-pakket": alleen die vervoerder, als er een van die is.
    let genoemd = PakketVervoerder.allCases.filter { $0 != .anders && $0 != .amazon || $0 == .amazon && k.contains("amazon") }.filter { k.range(of: "(?<![a-z])" + $0.naam.lowercased().replacingOccurrences(of: "postnl", with: "post ?nl") + "(?![a-z])", options: .regularExpression) != nil }
    if !genoemd.isEmpty, open.contains(where: { genoemd.contains($0.vervoerder) }) { open = open.filter { genoemd.contains($0.vervoerder) } }
    if open.isEmpty {
      return KoppelActie(tekst: L(
        "Ik zie nog geen pakketten. Plak de trackcode hier, of deel een screenshot of de mail met de code met Melo. Dan houd ik hem bij.",
        "I don't see any parcels yet. Paste the tracking code here, or share a screenshot or the email with the code with Melo. Then I'll keep track of it.",
        "Ich sehe noch keine Pakete. Füge die Sendungsnummer hier ein oder teile einen Screenshot oder die Mail mit der Nummer mit Melo. Dann behalte ich sie im Blick."))
    }
    let kop = open.count == 1
      ? L("Dit pakket houd ik bij:", "This is the parcel I'm tracking:", "Dieses Paket behalte ich im Blick:")
      : L("Deze \(min(open.count, LinkKaartGegevens.hooguit)) pakketten houd ik bij:", "These are the \(min(open.count, LinkKaartGegevens.hooguit)) parcels I'm tracking:", "Diese \(min(open.count, LinkKaartGegevens.hooguit)) Pakete behalte ich im Blick:")
    return await antwoord(Array(open.prefix(LinkKaartGegevens.hooguit)), kop: kop)
  }

  private func antwoord(_ pakketten: [Pakket], kop: String) async -> KoppelActie {
    var regels: [String] = [kop]
    var kaarten: [LinkKaartGegevens] = []
    for var p in pakketten {
      if p.vervoerder == .dhl, Self.dhlLive, let haal = haalDHL {
        p = await vernieuw(p, haal)
      }
      let status = p.status ?? (p.vervoerder == .anders
        ? L("Tik op Volg voor de status", "Tap Track for the status", "Tippe auf Verfolgen für den Status")
        : p.vervoerder == .amazon
        ? L("De status staat bij je bestellingen op Amazon", "The status is in your Amazon orders", "Der Status steht in deinen Amazon-Bestellungen")
        : p.vervoerder == .dhl && !Self.dhlLive
        ? L("Tik op Volg voor de status", "Tap Track for the status", "Tippe auf Verfolgen für den Status")
        : L("Tik op Volg voor de status bij \(p.vervoerder.naam)", "Tap Track for the status at \(p.vervoerder.naam)", "Tippe auf Verfolgen für den Status bei \(p.vervoerder.naam)"))
      regels.append("• \(p.link != nil ? p.titel : p.vervoerder.naam + " " + p.code): \(status)")
      kaarten.append(LinkKaartGegevens(soort: .pakket, titel: p.titel, regel: status,
                                       link: p.volg(postcode: Self.postcode)?.absoluteString ?? ""))
    }
    if pakketten.contains(where: { $0.vervoerder == .postnl }) {
      regels.append(L("PostNL deelt de status alleen op hun eigen site en in hun app; de knop opent die pagina met je code erin.",
                      "PostNL only shares the status on their own site and in their app; the button opens that page with your code.",
                      "PostNL zeigt den Status nur auf der eigenen Seite und in der App; der Knopf öffnet die Seite mit deiner Nummer."))
    }
    return KoppelActie(tekst: regels.joined(separator: "\n"), links: kaarten)
  }

  /// De status van DHL (hooguit eens per 30 minuten per pakket, gelijk aan de cache van de relay: 16 nov, DHL geeft 250 vragen per dag voor iedereen samen). Een fout laat de oude status staan en zegt het eerlijk.
  private func vernieuw(_ p: Pakket, _ haal: (String, String?) async throws -> DHLStatus) async -> Pakket {
    var p = p
    if let t = p.statusTijd, Date().timeIntervalSince(t) < 1800 { return p }
    do {
      Koppelingen.opInternet?()
      let s = try await haal(p.code, Self.postcode)
      p.status = s.gevonden ? Self.zin(s) : L("DHL kent deze code (nog) niet", "DHL doesn't know this code (yet)", "DHL kennt diese Nummer (noch) nicht")
      p.statusTijd = Date()
      if let i = lijst.firstIndex(where: { $0.id == p.id }) { lijst[i] = p; bewaar() }
    } catch let f as ConnectorFout {
      if case .nietGeregistreerd = f { p.status = p.status ?? L("DHL live werkt nog niet, tik op Volg", "DHL live isn't working yet, tap Track", "DHL live geht noch nicht, tippe auf Verfolgen") }
      else if case .dienst(let tekst) = f { p.status = p.status ?? tekst }
      else { p.status = p.status ?? L("DHL gaf geen antwoord, tik op Volg", "DHL didn't respond, tap Track", "DHL hat nicht geantwortet, tippe auf Verfolgen") }
    } catch {
      p.status = p.status ?? L("DHL gaf geen antwoord, tik op Volg", "DHL didn't respond, tap Track", "DHL hat nicht geantwortet, tippe auf Verfolgen")
    }
    return p
  }

  /// "Onderweg naar de bezorger · Utrecht · verwacht vr 14 nov"
  static func zin(_ s: DHLStatus) -> String {
    var delen: [String] = []
    if let b = s.beschrijving, !b.isEmpty { delen.append(b) }
    if let p = s.plaats, !p.isEmpty { delen.append(p) }
    if let v = s.verwacht, let d = datum(v) {
      delen.append(L("verwacht ", "expected ", "erwartet ") + d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(MeloTaal.nu.locale)))
    }
    return delen.isEmpty ? L("Onderweg", "On its way", "Unterwegs") : delen.joined(separator: " · ")
  }
  static func datum(_ s: String) -> Date? {
    let f = ISO8601DateFormatter()
    for o: ISO8601DateFormatter.Options in [[.withInternetDateTime], [.withFullDate, .withTime, .withColonSeparatorInTime, .withDashSeparatorInDate]] {
      f.formatOptions = o
      if let d = f.date(from: s) { return d }
    }
    return nil
  }
}

// MARK: - het scherm onder Koppelingen › Pakketten

struct PakkettenScherm: View {
  @ObservedObject private var p = Pakketten.gedeeld
  @AppStorage(Pakketten.postcodeSleutel) private var postcode = ""
  @AppStorage(Pakketten.dhlLiveSleutel) private var dhlLive = false
  @Environment(\.openURL) private var open
  var body: some View {
    Section(L("Onderweg", "On the way", "Unterwegs")) {
      if p.lijst.isEmpty {
        Text(L("Nog geen pakketten. Plak een trackcode in de chat, of deel een screenshot of mail met de code.",
               "No parcels yet. Paste a tracking code in the chat, or share a screenshot or email with the code.",
               "Noch keine Pakete. Füge eine Sendungsnummer in den Chat ein oder teile einen Screenshot oder eine Mail mit der Nummer."))
          .font(.system(size: meeschalend(14, tot: 1.3))).foregroundStyle(.secondary)
      }
      ForEach(p.lijst.reversed()) { k in
        Button { if let u = k.volg(postcode: Pakketten.postcode) { open(u) } } label: {
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(k.titel).font(.system(size: meeschalend(15, tot: 1.3), weight: .medium)).foregroundStyle(.primary)
            Text(k.status ?? k.sinds.formatted(.relative(presentation: .named))).font(.system(size: meeschalend(13, tot: 1.3))).foregroundStyle(.secondary).lineLimit(2)
          }
        }
        .swipeActions { Button(role: .destructive) { p.haalWeg(k) } label: { Label(L("Weg", "Remove", "Entfernen"), systemImage: "trash") } }
      }
    }
    Section {
      TextField(L("Postcode (bijv. 1234AB)", "Postcode (e.g. 1234AB)", "Postleitzahl (z. B. 10115)"), text: $postcode)
        .textInputAutocapitalization(.characters).autocorrectionDisabled()
    } footer: {
      Text(L("Sommige vervoerders tonen de status pas met je postcode. Die staat alleen op je iPhone en gaat alleen mee in de link als jij op Volg tikt.",
             "Some carriers only show the status with your postcode. It stays on your iPhone and only goes into the link when you tap Track.",
             "Manche Versender zeigen den Status erst mit deiner Postleitzahl. Sie bleibt auf deinem iPhone und kommt nur in den Link, wenn du auf Verfolgen tippst."))
    }
    Section {
      Toggle(L("DHL-status in Melo", "DHL status in Melo", "DHL-Status in Melo"), isOn: $dhlLive).tint(MeloGezicht.blauw)
        .accessibilityIdentifier("schakel.dhlLive")
    } footer: {
      Text(L("Aan: je trackcode gaat online naar DHL, via Kamelo. Ook je postcode, als je die invulde. DHL ziet niet wie je bent. Kamelo bewaart het antwoord kort (hooguit 6 uur), zonder je code. PostNL deelt geen status met apps: daar blijft het de knop.",
             "On: your tracking code goes online to DHL, via Kamelo. So does your postcode, if you filled it in. DHL doesn't see who you are. Kamelo keeps the answer briefly (6 hours at most), without your code. PostNL doesn't share status with apps: there it stays a button.",
             "An: deine Sendungsnummer geht online an DHL, über Kamelo. Auch deine Postleitzahl, wenn du sie eingetragen hast. DHL sieht nicht, wer du bist. Kamelo behält die Antwort kurz (höchstens 6 Stunden), ohne deine Nummer. PostNL teilt keinen Status mit Apps: dort bleibt es ein Knopf."))
    }
    if !p.lijst.isEmpty {
      Section { Button(L("Alle pakketten vergeten", "Forget all parcels", "Alle Pakete vergessen"), role: .destructive) { p.wis() } }
    }
  }
}

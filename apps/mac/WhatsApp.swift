// Melo op WhatsApp, beantwoord door deze Mac (23 okt 2026: "alles op dat lokale model natuurlijk via de app"; ontwerp
// KAMELO/docs/melo-ios/WHATSAPP.md). Alleen gebouwd met de vlag MELO_WHATSAPP (de kamelo.eu-versie, project-direct.yml).
//
// Zo werkt het:
// - Koppelen (Instellingen → WhatsApp): de Mac maakt twee sleutels (Keychain, alleen deze Mac), krijgt een code van
//   wa.kamelo.eu en opent WhatsApp met "Koppel CODE". Jij verstuurt het; daarmee hoort je nummer bij deze Mac.
// - Daarna houdt Melo een verbinding open met de server (WebSocket, whatsapp-server/kanaal.js). Appt iemand Melo, dan komt
//   de vraag versleuteld voor deze Mac binnen; Apple Intelligence op deze Mac schrijft het antwoord, en dat gaat terug naar
//   WhatsApp. De vraag en het antwoord worden op deze Mac niet bewaard.
// - Staat de Mac uit of slaapt hij, dan antwoordt de server zelf (de cloud), tot LOKAAL_VERPLICHT aan staat.
#if MELO_WHATSAPP
import SwiftUI
import CryptoKit
import FoundationModels
import Security
import AVFoundation
import Speech
import PDFKit

@MainActor final class WhatsAppMac: ObservableObject {
  static let gedeeld = WhatsAppMac()
  nonisolated static let adres = URL(string: "https://wa.kamelo.eu")!
  private static let toestelNaam = "whatsappToestel", gekoppeldNaam = "whatsappGekoppeld"

  @Published private(set) var gekoppeld = UserDefaults.standard.bool(forKey: gekoppeldNaam)
  @Published private(set) var verbonden = false
  @Published private(set) var beantwoord = 0
  @Published private(set) var bezig = false
  /// Heeft dit nummer Melo Pro (op de iPhone gekocht, of ONBEPERKT)? En kent de server het nummer, zodat Melo jou kan appen?
  @Published private(set) var pro = UserDefaults.standard.bool(forKey: "whatsappPro")
  @Published private(set) var kanAppen = UserDefaults.standard.bool(forKey: "whatsappKanAppen")
  /// Betaalt dit account het gezin? (Een lid heeft de pot van een ander, g.) Alleen de betaler nodigt uit.
  @Published private(set) var gezinBetaler = false
  /// Het abonnement dat de server kent (nil zonder Pro).
  @Published private(set) var niveau: KluisNiveau? = UserDefaults.standard.string(forKey: KluisNiveau.sleutel).flatMap(KluisNiveau.init)
  @Published var melding: String?
  /// Stap 2 van koppelen (beveiligingsaudit 5 nov): Melo appte een bevestigcode; die hoort hier, op deze Mac.
  @Published var wachtOpCode = false
  private var toestel: String? { UserDefaults.standard.string(forKey: Self.toestelNaam) }
  private var taak: URLSessionWebSocketTask?
  private var wachtTijd: Double = 2

  private static let sessie: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.urlCache = nil
    c.timeoutIntervalForRequest = 15; c.waitsForConnectivity = true
    return URLSession(configuration: c)
  }()

  // MARK: sleutels (Keychain van deze Mac)

  private static let dienst = "eu.kamelo.melo.whatsapp"
  private static func sleutel(_ naam: String) -> Data? {
    var uit: CFTypeRef?
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: naam, kSecReturnData as String: true]
    return Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess ? uit as? Data : nil
  }
  private static func bewaar(_ data: Data, als naam: String) {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: naam]
    Sleutelkast.wis(q as CFDictionary)
    var nieuw = q
    nieuw[kSecValueData as String] = data
    nieuw[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    Sleutelkast.voegToe(nieuw as CFDictionary, nil)
  }
  private static var teken: P256.Signing.PrivateKey? { sleutel("teken").flatMap { try? .init(rawRepresentation: $0) } }
  private static var kluis: P256.KeyAgreement.PrivateKey? { sleutel("kluis").flatMap { try? .init(rawRepresentation: $0) } }

  // MARK: koppelen

  /// Vraagt een code en geeft de wa.me-link ("Koppel CODE" staat dan al in WhatsApp).
  func koppelLink() async -> URL? {
    bezig = true; defer { bezig = false }
    let t = Self.teken ?? P256.Signing.PrivateKey(), k = Self.kluis ?? P256.KeyAgreement.PrivateKey()
    Self.bewaar(t.rawRepresentation, als: "teken"); Self.bewaar(k.rawRepresentation, als: "kluis")
    struct Uit: Decodable { let toestel: String, link: String }
    var r = URLRequest(url: Self.adres.appending(path: "koppel"))
    r.httpMethod = "POST"
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    r.httpBody = try? JSONEncoder().encode(["sleutel": t.publicKey.x963Representation.base64EncodedString(),
                                            "kluis": k.publicKey.x963Representation.base64EncodedString(), "soort": "mac"])
    guard let (d, a) = try? await Self.sessie.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200,
          let uit = try? JSONDecoder().decode(Uit.self, from: d), let link = URL(string: uit.link), link.host == "wa.me"
    else { melding = L("Dat lukte even niet. Probeer het zo nog eens.", "That didn't work. Try again in a moment."); return nil }
    UserDefaults.standard.set(uit.toestel, forKey: Self.toestelNaam)
    wachtOpCode = true; melding = nil
    return link
  }

  /// De bevestigcode die Melo in WhatsApp terugstuurde. Pas daarna is dit nummer aan deze Mac gekoppeld: zo kan niemand een
  /// koppelcode van zijn eigen toestel naar jou sturen en daarna je vragen lezen en de antwoorden schrijven.
  func bevestig(_ code: String) async {
    let cijfers = code.filter(\.isNumber)
    guard cijfers.count == 6 else { melding = L("De code heeft 6 cijfers.", "The code has 6 digits."); return }
    bezig = true; defer { bezig = false }
    guard let (_, s) = await getekend("bevestig", ["code": cijfers]) else { melding = L("Dat lukte even niet. Probeer het zo nog eens.", "That didn't work. Try again in a moment."); return }
    switch s {
    case 200:
      wachtOpCode = false; melding = nil
      if await vraagStand() { start() }
    case 410: wachtOpCode = false; melding = L("Die code is verlopen. Koppel opnieuw.", "That code expired. Link again.")
    default: melding = L("Die code klopt niet.", "That code isn't right.")
    }
  }

  private func getekend(_ pad: String, _ extra: [String: Any] = [:]) async -> (Data, Int)? {
    guard let toestel, let t = Self.teken else { return nil }
    var body = extra
    body["toestel"] = toestel
    body["tijd"] = Int64(Date().timeIntervalSince1970 * 1000)
    guard let raw = try? JSONSerialization.data(withJSONObject: body), let hand = try? WhatsAppKluis.teken(raw, met: t) else { return nil }
    var r = URLRequest(url: Self.adres.appending(path: pad))
    r.httpMethod = "POST"; r.httpBody = raw
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    r.setValue(hand, forHTTPHeaderField: "X-Handtekening")
    guard let (d, a) = try? await Self.sessie.data(for: r) else { return nil }
    return (d, (a as? HTTPURLResponse)?.statusCode ?? 0)
  }

  /// Een getekend verzoek waarvan alleen de status telt (WhatsAppZelf, route /zelf). Nil zonder verbinding.
  func getekendStatus(_ pad: String, _ extra: [String: Any]) async -> Int? { guard magNaarJezelf(pad, extra) else { return nil }; return await getekend(pad, extra)?.1 }
  /// Idem, met het antwoord erbij (RemoteControl, route /remote).
  func getekendData(_ pad: String, _ extra: [String: Any]) async -> (Data, Int)? { guard magNaarJezelf(pad, extra) else { return nil }; return await getekend(pad, extra) }
  /// De poort (Poort.swift) vlak voor het versturen: /zelf en /remote appen jou zelf (geen tik nodig), maar in een proef nooit.
  /// "aan" (na stop weer aanzetten) stuurt niemand iets.
  private func magNaarJezelf(_ pad: String, _ extra: [String: Any]) -> Bool {
    guard pad == "zelf" || pad == "remote", extra["soort"] as? String != "aan" else { return true }
    return Poort.mag(Handeling(soort: .jezelf, dienst: "whatsapp"), nil) == .ja
  }

  enum BetaalFout: Error { case nietGekoppeld, nietTeKoop, geenVerbinding }
  /// Een betaallink (Stripe, via wa.kamelo.eu/pro/link) voor dit abonnement, 7 dagen geldig. Betalen gebeurt in de browser;
  /// daarna ziet /post het nieuwe abonnement.
  func betaalLink(_ niveau: KluisNiveau, jaar: Bool) async -> Result<URL, BetaalFout> {
    let taal = ["nl", "en", "de", "fr", "es"].contains(MeloTaal.toestel.rawValue) ? MeloTaal.toestel.rawValue : "en"
    guard let (d, s) = await getekend("pro/link", ["n": niveau.rawValue, "p": jaar ? "jaar" : "maand", "taal": taal]) else { return .failure(.geenVerbinding) }
    if s == 409 || s == 401 { return .failure(.nietGekoppeld) }
    if s == 503 { return .failure(.nietTeKoop) }
    struct Uit: Decodable { let link: URL }
    guard s == 200, let u = try? JSONDecoder().decode(Uit.self, from: d), u.link.scheme == "https", u.link.host() == Self.adres.host() else { return .failure(.geenVerbinding) }
    return .success(u.link)
  }

  // MARK: Gezin zoals Netflix (28 nov): de betaler maakt een code, het lid typt hem in zijn eigen Melo.
  struct GezinsLid: Decodable, Identifiable, Equatable { let id: String; let rol: String; let naam: String }
  func gezinUitnodig(ouder: Bool) async -> String? {
    guard let (d, s) = await getekend("gezin/uitnodig", ["rol": ouder ? "ouder" : "kind"]), s == 200 else { return nil }
    struct Uit: Decodable { let code: String }
    return (try? JSONDecoder().decode(Uit.self, from: d))?.code
  }
  func gezinLeden() async -> [GezinsLid] {
    guard let (d, s) = await getekend("gezin/lijst"), s == 200 else { return [] }
    struct Uit: Decodable { let leden: [GezinsLid] }
    return (try? JSONDecoder().decode(Uit.self, from: d))?.leden ?? []
  }
  func gezinWeg(_ id: String?) async { _ = await getekend("gezin/weg", id.map { ["id": $0] } ?? [:]); await vraagStand() }
  /// 200: gelukt; 404: code onbekend of gebruikt; 409: vol of je eigen gezin; nil: geen verbinding.
  func gezinDoeMee(code: String, naam: String) async -> Int? {
    let s = await getekend("gezin/lid", ["code": code, "naam": naam])?.1
    if s == 200 { await vraagStand() }
    return s
  }

  /// Is dit toestel gekoppeld, met Pro? (route /post; de Mac krijgt geen postbus, dus die is altijd leeg.)
  @discardableResult func vraagStand() async -> Bool {
    struct Abo: Decodable { let n: String; let p: String?; let r: String?; let g: String? }
    struct Uit: Decodable { let gekoppeld: Bool; let pro: Bool?; let kanAppen: Bool?; let zoekbewijs: String?; let remote: Bool?; let abo: Abo? }
    guard let (d, s) = await getekend("post") else { return gekoppeld }
    if s == 401 { vergeet(); return false }
    if s == 200, let uit = try? JSONDecoder().decode(Uit.self, from: d) {
      zetGekoppeld(uit.gekoppeld)
      pro = uit.pro ?? false; kanAppen = uit.kanAppen ?? false
      RemoteControl.gedeeld.vanServer(uit.remote ?? false, pro: pro)
      UserDefaults.standard.set(pro, forKey: "whatsappPro"); UserDefaults.standard.set(kanAppen, forKey: "whatsappKanAppen")
      // Melo Pro zoekt onbeperkt in de app (Zoeken.swift stuurt dit mee naar zoek.kamelo.eu); zonder Pro: weg.
      KluisToegang.vanWhatsApp(uit.zoekbewijs)   // 2 dec: een abonnement of de proef gaat voor; wist alleen een eigen WhatsApp-bewijs
      // Welk abonnement (28 nov): bepaalt welk model Melo Kluis voor moeilijke stappen vraagt (Denkplek.swift, KluisNiveau).
      // De relay beslist zelf ook; dit is alleen zodat de app niet iets vraagt wat niet mag.
      let d = UserDefaults.standard
      if let a = uit.abo, KluisNiveau(rawValue: a.n) != nil { d.set(a.n, forKey: KluisNiveau.sleutel); d.set(a.r, forKey: KluisNiveau.rolSleutel) }
      else { d.removeObject(forKey: KluisNiveau.sleutel); d.removeObject(forKey: KluisNiveau.rolSleutel) }
      niveau = uit.abo.flatMap { KluisNiveau(rawValue: $0.n) }
      gezinBetaler = (niveau == .gezin || niveau == .gezinplus) && uit.abo?.g == nil
    }
    return gekoppeld
  }

  /// Eerst de server, dan pas de sleutels hier (data-audit 5 nov, M4). Eerst gingen ze hier altijd weg, ook als de server het
  /// niet kreeg: dan bleef daar een koppeling over die niemand meer kon opruimen. 401: de server kent dit toestel al niet meer.
  /// Zonder toestel of tekensleutel valt er niets te ondertekenen; dan alleen hier opruimen.
  func ontkoppel() async {
    guard toestel != nil, Self.teken != nil else { vergeet(); return }
    bezig = true; defer { bezig = false }
    guard let (_, s) = await getekend("ontkoppel"), (200..<300).contains(s) || s == 401 else {
      melding = L("Ontkoppelen lukte niet, probeer het zo nog eens.", "Unlinking didn’t work. Try again in a moment.")
      return
    }
    melding = nil
    vergeet()
  }

  /// Delete data (GegevensWissen.swift): ontkoppelen (wa.kamelo.eu hoort het, als er verbinding is) en ook Pro en de tellers
  /// uit het geheugen.
  func wisAlles() async {
    await ontkoppel()
    pro = false; kanAppen = false; beantwoord = 0; melding = nil
    for k in ["whatsappPro", "whatsappKanAppen"] { UserDefaults.standard.removeObject(forKey: k) }
  }

  private func vergeet() {
    stop()
    // Ook wat Melo voor WhatsApp bijhield (data-audit 5 nov, D-09): rekeningen, voorstellen, logboek, Pro, zoekbewijs.
    for k in Kluis.whatsAppGegevens { UserDefaults.standard.removeObject(forKey: k) }
    Zoekbewijs.wisVanWhatsApp()   // het bewijs van WhatsApp in de sleutelhanger; dat van de TestFlight-proef blijft (review 2 dec)
    Voorstellen.gedeeld.vergeet(); WhatsAppZelf.gedeeld.vergeet()
    pro = false; kanAppen = false
    for naam in ["teken", "kluis"] {
      Sleutelkast.wis([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: Self.dienst, kSecAttrAccount as String: naam] as CFDictionary)
    }
    UserDefaults.standard.removeObject(forKey: Self.toestelNaam)
    zetGekoppeld(false)
  }
  private func zetGekoppeld(_ g: Bool) { gekoppeld = g; UserDefaults.standard.set(g, forKey: Self.gekoppeldNaam) }

  // MARK: het kanaal

  /// Bij het opstarten van Melo (App.swift) en na het koppelen.
  func start() {
    guard gekoppeld, taak == nil, let toestel, let t = Self.teken else { return }
    Task.detached { await Self.dicteerModelKlaar() }
    let tijd = Int64(Date().timeIntervalSince1970 * 1000)
    // Base64url: een "+" in de link komt bij de server aan als spatie (proef 23 okt: verbinden lukte pas na 35 seconden).
    guard let h = try? Self.base64url(WhatsAppKluis.teken(Data("kanaal:\(toestel):\(tijd)".utf8), met: t)) else { return }
    var c = URLComponents(url: Self.adres.appending(path: "kanaal"), resolvingAgainstBaseURL: false)!
    c.scheme = "wss"
    c.queryItems = [.init(name: "toestel", value: toestel), .init(name: "tijd", value: String(tijd)), .init(name: "h", value: h)]
    let w = Self.sessie.webSocketTask(with: c.url!)
    taak = w
    w.resume()
    luister(w)
    Task { await houdLevend(w) }
    Task { await vraagStand(); WhatsAppZelf.gedeeld.start() }
  }

  func stop() { taak?.cancel(with: .goingAway, reason: nil); taak = nil; verbonden = false }

  private func luister(_ w: URLSessionWebSocketTask) {
    w.receive { [weak self] uitkomst in
      Task { @MainActor in
        guard let self, self.taak === w else { return }
        switch uitkomst {
        case .success(let m):
          self.verbonden = true; self.wachtTijd = 2
          if case .string(let s) = m { await self.behandel(s, via: w) }
          self.luister(w)
        case .failure:
          self.opnieuw()
        }
      }
    }
  }

  /// Elke 25 seconden een ping (de server antwoordt zelf met pong), zodat de verbinding niet dichtvalt.
  private func houdLevend(_ w: URLSessionWebSocketTask) async {
    while taak === w {
      try? await w.send(.string(#"{"soort":"ping"}"#))
      try? await Task.sleep(for: .seconds(25))
    }
  }

  private func opnieuw() {
    taak = nil; verbonden = false
    let wacht = wachtTijd
    wachtTijd = min(wachtTijd * 2, 60)
    Task { try? await Task.sleep(for: .seconds(wacht)); start() }
  }

  private struct Binnen: Decodable { let soort: String; let id: String?; let e: String?; let n: String?; let c: String? }

  private func behandel(_ s: String, via w: URLSessionWebSocketTask) async {
    guard let b = try? JSONDecoder().decode(Binnen.self, from: Data(s.utf8)), b.soort == "vraag", let id = b.id,
          let e = b.e, let n = b.n, let c = b.c, let k = Self.kluis else { return }
    let tekst: String?
    if let v = try? WhatsAppKluis.vraag(WhatsAppEnvelop(id: id, e: e, n: n, c: c), met: k) {
      let regel = v.berichten.last(where: { $0.rol == "gebruiker" })
      let laatste = regel?.tekst ?? ""
      // De startpoort (17 nov, Startpoort.swift): een doorgestuurd bericht of de tekst uit een bestand start nooit zelf iets.
      // De beurt draagt zijn bron mee; de poort houdt plannen zonder jouw eigen woorden tegen, Remote control kijkt hier ook.
      let invoer = regel?.invoer ?? .getypt("")
      // "terug": draait terug wat Melo net meteen deed (Remote control of Melo let voor je op; Meteen, Plannen.swift).
      if v.taak != "lees", Meteen.wilTerug(laatste), let t = Meteen.laatste() { tekst = Meteen.teruggedraaid(await Meteen.draaiTerug(t)) }
      // Remote control (RemoteControl.swift): een opdracht gaat meteen in je agenda op deze Mac, "verslag".
      else if v.taak != "lees", let r = await Startpoort.$beurt.withValue(invoer, operation: { await RemoteControl.gedeeld.behandel(invoer) }) { tekst = r }
      // Ja / Niet doen op een voorstel (Voorstellen.swift), ook als je gewoon "ja" typt op het laatste voorstel.
      // Uitvoeren alleen bij de Ja-knop onder het voorstel (taak "voorstel": de server stuurt dan melo:ja:<id>, 16 nov); een
      // getypt of doorgestuurd "ja" voert niets uit (Voorstellen.reageer).
      else if v.taak == "voorstel" || v.taak == "antwoord" || v.taak == nil, let r = await Voorstellen.gedeeld.reageer(laatste, vanKnop: v.taak == "voorstel") { tekst = r }
      else if v.taak == "voorstel" { tekst = L("Dat voorstel ken ik niet meer.", "I don’t have that suggestion anymore.") }
      else { tekst = v.taak == "lees" ? await lees(v) : await Startpoort.$beurt.withValue(invoer, operation: { await Self.antwoord(op: v) }) }
    } else { tekst = nil }
    let uit: [String: String] = tekst.map { ["soort": "antwoord", "id": id, "tekst": $0] } ?? ["soort": "fout", "id": id]
    if let d = try? JSONEncoder().encode(uit), let str = String(data: d, encoding: .utf8) { try? await w.send(.string(str)) }
    if tekst != nil { beantwoord += 1 }
  }

  // MARK: bestanden lezen (spraak, foto, pdf), alles op deze Mac

  /// Haalt het klaargezette bestand op (/bijlage, getekend), ontsleutelt het en leest het: spraak wordt tekst (dicteren van
  /// Apple, op deze Mac), een foto tekst en wat erop staat (Beeld.swift), een pdf zijn tekst (PDFKit; een scan: herkennen).
  private func lees(_ v: WhatsAppVraag) async -> String? {
    guard let b = v.bijlage, let toestel, let t = Self.teken, let k = Self.kluis else { return nil }
    let tijd = Int64(Date().timeIntervalSince1970 * 1000)
    guard let h = try? Self.base64url(WhatsAppKluis.teken(Data("bijlage:\(b.id):\(toestel):\(tijd)".utf8), met: t)) else { return nil }
    var c = URLComponents(url: Self.adres.appending(path: "bijlage"), resolvingAgainstBaseURL: false)!
    c.queryItems = [.init(name: "id", value: b.id), .init(name: "toestel", value: toestel), .init(name: "tijd", value: String(tijd)), .init(name: "h", value: h)]
    var r = URLRequest(url: c.url!); r.timeoutInterval = 15
    guard let (d, a) = try? await Self.sessie.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200,
          let env = try? JSONDecoder().decode(WhatsAppEnvelop.self, from: d), let data = try? WhatsAppKluis.bytes(env, met: k) else { return nil }
    let tekst: String?
    switch b.soort {
    case "spraak": return await Self.spraakNaarTekst(data, mime: b.mime, taal: v.taal ?? "nl")
    case "beeld": let l = await Beeld.lees(data); tekst = l.leeg ? nil : Beeld.voorModel(l)
    case "pdf": tekst = await Self.pdfTekst(data)
    default: return nil
    }
    // Een rekening (Pro, Melo appt je): onthouden en, na het antwoord, bevestigen in WhatsApp.
    if let tekst, let g = Betalen.lees(tekst), let (bevestig, velden) = WhatsAppZelf.gedeeld.rekening(g, naam: b.naam) {
      Task { try? await Task.sleep(for: .seconds(12)); await WhatsAppZelf.gedeeld.stuur("rekening", bevestig, velden) }
    }
    return tekst
  }

  /// Het Nederlandse dicteermodel alvast op de Mac zetten, zodat het eerste spraakbericht niet op een download wacht.
  nonisolated static func dicteerModelKlaar() async {
    guard let l = await DictationTranscriber.supportedLocale(equivalentTo: Locale(identifier: "nl_NL")) else { return }
    let t = DictationTranscriber(locale: l, contentHints: [], transcriptionOptions: [], reportingOptions: [], attributeOptions: [])
    if let v = try? await AssetInventory.assetInstallationRequest(supporting: [t]) { try? await v.downloadAndInstall() }
  }

  nonisolated static func base64url(_ s: String) -> String {
    s.replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }

  /// Spraak naar tekst met het dicteermodel van Apple, op deze Mac (SpeechTranscriber kent geen Nederlands, dicteren wel;
  /// proef 23 okt: "Dinsdag om 10:00 uur de tandarts in mijn agenda", 0,2 s). WhatsApp stuurt Ogg/Opus; macOS opent dat zelf.
  nonisolated static func spraakNaarTekst(_ data: Data, mime: String, taal: String) async -> String? {
    let ext = mime.contains("ogg") ? "ogg" : mime.contains("mpeg") ? "mp3" : mime.contains("mp4") || mime.contains("aac") ? "m4a" : mime.contains("amr") ? "amr" : "ogg"
    let bestand = FileManager.default.temporaryDirectory.appending(path: "melo-\(UUID().uuidString).\(ext)")
    defer { try? FileManager.default.removeItem(at: bestand) }
    guard (try? data.write(to: bestand)) != nil else { return nil }
    let gewenst = ["nl": "nl_NL", "en": "en_GB", "de": "de_DE", "fr": "fr_FR", "es": "es_ES"][taal] ?? "nl_NL"
    do {
      guard let locale = await DictationTranscriber.supportedLocale(equivalentTo: Locale(identifier: gewenst)) else { return nil }
      let t = DictationTranscriber(locale: locale, contentHints: [], transcriptionOptions: [.punctuation], reportingOptions: [], attributeOptions: [])
      if let verzoek = try await AssetInventory.assetInstallationRequest(supporting: [t]) { try await verzoek.downloadAndInstall() }
      let a = SpeechAnalyzer(modules: [t])
      let f = try AVAudioFile(forReading: bestand)
      async let tekst: String = t.results.reduce("") { $0 + String($1.text.characters) }
      if let laatste = try await a.analyzeSequence(from: f) { try await a.finalizeAndFinish(through: laatste) } else { await a.cancelAndFinishNow() }
      let uit = try await tekst.trimmingCharacters(in: .whitespacesAndNewlines)
      return uit.isEmpty ? nil : uit
    } catch { return nil }
  }

  /// De tekst van een pdf: de eerste 6 pagina's (het model ziet toch maar een paar duizend tekens). Een scan: herkennen.
  nonisolated static func pdfTekst(_ data: Data) async -> String? {
    guard let doc = PDFDocument(data: data), doc.pageCount > 0 else { return nil }
    var delen: [String] = []
    for i in 0..<min(doc.pageCount, 6) {
      guard let p = doc.page(at: i) else { continue }
      let laag = (p.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      var tekst = laag
      if laag.filter({ !$0.isWhitespace }).count < 40, let cg = Documenten.plaatje(p, maat: 2400) { tekst = await Documenten.herken(cg) }
      if !tekst.isEmpty { delen.append(doc.pageCount > 1 ? "Pagina \(i + 1):\n\(tekst)" : tekst) }
      if delen.joined().count > 4000 { break }
    }
    let uit = delen.joined(separator: "\n\n")
    return uit.isEmpty ? nil : String(uit.prefix(4000))
  }

  /// Apple Intelligence op deze Mac. Nil als het model er niet is of weigert (dan antwoordt de server zelf).
  /// Taak "agenda": het model vult een vaste structuur in (proef 23 okt: vrije regels kwamen er rommelig uit); de server
  /// rekent de dag na en schrapt een verzonnen plek of tijd.
  nonisolated static func antwoord(op v: WhatsAppVraag) async -> String? {
    guard case .available = SystemLanguageModel.default.availability else { return nil }
    let s = LanguageModelSession(instructions: v.instructies)
    if v.taak == "agenda" {
      guard let a = try? await s.respond(to: WhatsAppKluis.prompt(v), generating: WhatsAppAfspraak.self).content else { return nil }
      let start = a.tijd.isEmpty ? a.datum : "\(a.datum)T\(a.tijd)"
      var veld: [String: String] = ["titel": a.titel, "start": start]
      if !a.plek.isEmpty { veld["plek"] = a.plek }
      guard let d = try? JSONSerialization.data(withJSONObject: veld), let json = String(data: d, encoding: .utf8) else { return nil }
      return "AGENDA: " + json
    }
    // Hooguit ~500 tokens: zonder grens schreef het model door tot het venster vol was (proef 23 okt).
    guard let r = try? await s.respond(to: WhatsAppKluis.prompt(v), options: GenerationOptions(maximumResponseTokens: 500)) else { return nil }
    let t = r.content.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty ? nil : t
  }
}

/// Een afspraak, ingevuld door het model op de Mac (guided generation).
@Generable struct WhatsAppAfspraak {
  @Guide(description: "Korte titel van de afspraak, zoals Tandarts of Verjaardag Sanne.") var titel: String
  @Guide(description: "De datum als JJJJ-MM-DD, uitgerekend met de lijst van komende dagen in je instructies.") var datum: String
  @Guide(description: "De tijd als HH:MM, of leeg als er geen tijd is genoemd.") var tijd: String
  @Guide(description: "Plaats of adres, alleen als de gebruiker die letterlijk noemt; anders leeg.") var plek: String
}

// MARK: weergave (Instellingen → Verbindingen)

/// De secties voor WhatsApp in Instellingen → Verbindingen (Instellingen.swift): status, koppelen, en Melo appt jou eerst.
struct WhatsAppSecties: View {
  @ObservedObject private var wa = WhatsAppMac.gedeeld
  @Environment(\.openURL) private var openURL
  @State private var vraagOntkoppel = false
  @State private var code = ""
  var body: some View {
    Section {
      if wa.gekoppeld {
        InstRij(titel: "WhatsApp", regel: wa.melding) {
          InstStand(tekst: wa.verbonden ? L("Verbonden", "Connected") : L("Verbinden…", "Connecting…"), goed: wa.verbonden)
          if wa.bezig { ProgressView().controlSize(.small) }
          Button(L("Ontkoppel", "Unlink")) { vraagOntkoppel = true }.disabled(wa.bezig)
        }
        if wa.beantwoord > 0 { LabeledContent(L("Beantwoord", "Answered"), value: "\(wa.beantwoord)") }
      } else {
        InstRij(titel: "WhatsApp", uitleg: L("Vraag Melo in WhatsApp; deze Mac schrijft het antwoord.", "Ask Melo in WhatsApp; this Mac writes the answer."), regel: wa.melding) {
          InstStand(tekst: L("Niet gekoppeld", "Not linked"), goed: false)
          if wa.bezig { ProgressView().controlSize(.small) }
          Button(wa.wachtOpCode ? L("Nieuwe code", "New code") : L("Koppel", "Link")) { Task { code = ""; if let l = await wa.koppelLink() { openURL(l) } } }.disabled(wa.bezig)
        }
        if wa.wachtOpCode {
          // Stap 2: de bevestigcode die Melo in WhatsApp terugstuurde. Deel hem met niemand.
          InstRij(titel: L("Bevestigcode", "Confirmation code"), uitleg: L("Melo appte je 6 cijfers. Deel ze met niemand.", "Melo sent you 6 digits. Don't share them with anyone.")) {
            TextField("123456", text: $code).frame(width: 90).textFieldStyle(.roundedBorder).onSubmit { Task { await wa.bevestig(code) } }
            Button(L("Bevestig", "Confirm")) { Task { await wa.bevestig(code) } }.disabled(wa.bezig || code.filter(\.isNumber).count != 6)
          }
        }
      }
    }
    .task { if wa.gekoppeld { await wa.vraagStand(); wa.start() } }
    .alert(L("WhatsApp ontkoppelen?", "Unlink WhatsApp?"), isPresented: $vraagOntkoppel) {
        Button(L("Annuleer", "Cancel"), role: .cancel) {}
        Button(L("Ontkoppel", "Unlink"), role: .destructive) { Task { await wa.ontkoppel() } }
      }
    if wa.gekoppeld { InstWhatsAppZelf() }
  }
}
#endif

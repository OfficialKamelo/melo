// Melo op WhatsApp (23 okt 2026: "Route 1: Melo krijgt een eigen WhatsApp-nummer via een Kamelo-server"; ontwerp
// KAMELO/docs/melo-ios/WHATSAPP.md). Je appt het nummer van Melo; antwoorden komen uit de cloud (whatsapp-server/, wa.kamelo.eu).
// Dit bestand koppelt de app aan jouw WhatsApp-nummer en haalt de gesprekken op, zodat ze ook in Melo staan.
// Alleen gebouwd met de vlag MELO_WHATSAPP (WHATSAPP=1 ./iphone.sh); zonder die vlag zit het er niet in.
//
// Zo werkt het:
// - Koppelen: de app maakt twee sleutels (in de Keychain, alleen op deze iPhone), krijgt van de server een code, en opent
//   WhatsApp met "Koppel CODE" al ingevuld. Jij verstuurt het; daarmee weet de server dat dit nummer bij deze app hoort.
//   Geen account, geen telefoonnummer in de app.
// - Ophalen: als de app naar voren komt. De server heeft elk gesprek versleuteld voor deze iPhone klaargezet
//   (WhatsAppKluis.swift); de app ontsleutelt het, zet het in Gesprekken (Bewaard.swift), en de server wist het.
//   Staat bewaren uit (of geen Pro), dan haalt de app niets op: het blijft hooguit 30 dagen versleuteld op de server.
#if MELO_WHATSAPP
import SwiftUI
import CryptoKit
import Security
import StoreKit
import UserNotifications

@MainActor final class WhatsApp: ObservableObject {
  static let gedeeld = WhatsApp()
  nonisolated static let adres = URL(string: "https://wa.kamelo.eu")!
  private static let toestelNaam = "whatsappToestel", gekoppeldNaam = "whatsappGekoppeld", pushNaam = "whatsappPushAdres"
  /// Gedeelde sleutelhanger met de extensie die pushes beantwoordt (WhatsAppNSE): sleutels en toestel-ID staan daar ook.
  nonisolated static let groep = "XXXXXXXXXX.eu.kamelo.melo.whatsapp"

  @Published private(set) var gekoppeld = UserDefaults.standard.bool(forKey: gekoppeldNaam)
  @Published private(set) var bezig = false
  /// Stap 2 van koppelen (beveiligingsaudit 5 nov): Melo appte een bevestigcode; die hoort hier, in deze app.
  @Published var wachtOpCode = false
  @Published var melding: String?
  private var toestel: String? { UserDefaults.standard.string(forKey: Self.toestelNaam) }

  /// Toestemming (15 nov, App Review 5.1.2(i): persoonsgegevens naar een AI van derden alleen na uitdrukkelijke toestemming).
  /// Wat je Melo appt, leest Mistral Small (Workers AI van Cloudflare) voor wa.kamelo.eu. Vóór de eerste koppeling vraagt
  /// de app het één keer met WhatsAppToestemming; Akkoord bewaart de datum. Wissen of ontkoppelen haalt hem weg.
  nonisolated static let toestemmingNaam = "whatsappToestemmingAI"
  @Published private(set) var toestemming = UserDefaults.standard.object(forKey: toestemmingNaam) != nil
  func geefToestemming() {
    UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.toestemmingNaam); toestemming = true
  }

  private static let sessie: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.urlCache = nil
    c.timeoutIntervalForRequest = 12; c.waitsForConnectivity = false
    return URLSession(configuration: c.metWaarnemer())
  }()

  // MARK: sleutels (Keychain, alleen dit toestel, niet in iCloud of een back-up)

  private static func sleutel(_ naam: String) -> Data? {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.whatsapp", kSecAttrAccessGroup as String: groep,
                            kSecAttrAccount as String: naam, kSecReturnData as String: true]
    var uit: CFTypeRef?
    return Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess ? uit as? Data : nil
  }
  /// Eerst bijwerken, anders toevoegen, met de uitkomst nagekeken (D-20).
  @discardableResult private static func bewaar(_ data: Data, als naam: String) -> Bool {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.whatsapp", kSecAttrAccessGroup as String: groep,
                            kSecAttrAccount as String: naam]
    let waarde: [String: Any] = [kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
    var status = Sleutelkast.werkBij(q as CFDictionary, waarde as CFDictionary)
    if status == errSecItemNotFound { status = Sleutelkast.voegToe(q.merging(waarde) { _, b in b } as CFDictionary, nil) }
    if status != errSecSuccess { print("[WhatsApp] sleutel \(naam) niet bewaard: \(status)") }
    return status == errSecSuccess
  }
  nonisolated private static func wisSleutels() {
    Sleutelkast.wis([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.whatsapp", kSecAttrAccessGroup as String: groep] as CFDictionary)
  }
  private static var teken: P256.Signing.PrivateKey? { sleutel("teken").flatMap { try? .init(rawRepresentation: $0) } }
  private static var kluis: P256.KeyAgreement.PrivateKey? { sleutel("kluis").flatMap { try? .init(rawRepresentation: $0) } }

  // MARK: koppelen

  /// Vraagt een code en geeft de wa.me-link terug ("Koppel CODE" staat dan al in WhatsApp).
  func koppelLink() async -> URL? {
    guard toestemming else { return nil }
    bezig = true; defer { bezig = false }
    // Stap 3 (23 okt): de iPhone beantwoordt WhatsApp zelf. Daarvoor stuurt wa.kamelo.eu een push; die mag alleen met
    // toestemming voor meldingen. Weigert de gebruiker, dan koppelen we toch (gesprekken in Melo), maar antwoordt de iPhone niet.
    await Self.vraagMeldingen()
    let t = Self.teken ?? P256.Signing.PrivateKey(), k = Self.kluis ?? P256.KeyAgreement.PrivateKey()
    guard Self.bewaar(t.rawRepresentation, als: "teken"), Self.bewaar(k.rawRepresentation, als: "kluis") else {
      melding = L("Dat lukte even niet. Probeer het zo nog eens.", "That didn't work. Try again in a moment.", "Das hat nicht geklappt. Versuch es gleich noch mal."); return nil
    }
    struct Uit: Decodable { let toestel: String, code: String, link: String }
    var r = URLRequest(url: Self.adres.appending(path: "koppel"))
    r.httpMethod = "POST"
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    r.httpBody = try? JSONEncoder().encode(["sleutel": t.publicKey.x963Representation.base64EncodedString(),
                                            "kluis": k.publicKey.x963Representation.base64EncodedString()])
    guard let (d, a) = try? await Self.sessie.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200,
          let uit = try? JSONDecoder().decode(Uit.self, from: d), let link = URL(string: uit.link), link.host == "wa.me"
    else { melding = L("Dat lukte even niet. Probeer het zo nog eens.", "That didn't work. Try again in a moment.", "Das hat nicht geklappt. Versuch es gleich noch mal."); return nil }
    UserDefaults.standard.set(uit.toestel, forKey: Self.toestelNaam)
    Self.bewaar(Data(uit.toestel.utf8), als: "toestel")
    wachtOpCode = true
    return link
  }

  /// De bevestigcode die Melo in WhatsApp terugstuurde. Pas daarna is dit nummer aan deze iPhone gekoppeld: zo kan niemand
  /// een koppelcode van zijn eigen toestel naar jou sturen en daarna meelezen.
  func bevestig(_ code: String) async {
    let cijfers = code.filter(\.isNumber)
    guard cijfers.count == 6 else { melding = L("De code heeft 6 cijfers.", "The code has 6 digits.", "Der Code hat 6 Ziffern."); return }
    bezig = true; defer { bezig = false }
    guard let (_, s) = await getekend("bevestig", ["code": cijfers]) else { melding = L("Dat lukte even niet. Probeer het zo nog eens.", "That didn't work. Try again in a moment.", "Das hat nicht geklappt. Versuch es gleich noch mal."); return }
    switch s {
    case 200:
      wachtOpCode = false; melding = nil
      bezig = false
      await haalOp()
    case 410: wachtOpCode = false; melding = L("Die code is verlopen. Koppel opnieuw.", "That code expired. Link again.", "Der Code ist abgelaufen. Verknüpfe neu.")
    default: melding = L("Die code klopt niet.", "That code isn't right.", "Der Code stimmt nicht.")
    }
  }

  // MARK: push (stap 3)

  /// Toestemming voor meldingen en het pushadres van Apple aanvragen. Het adres komt binnen in de AppDelegate
  /// (didRegisterForRemoteNotificationsWithDeviceToken) en gaat met `zetPushAdres` naar de server.
  static func vraagMeldingen() async {
    let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) ?? false
    if ok { UIApplication.shared.registerForRemoteNotifications() }
  }

  /// Het pushadres van Apple (AppDelegate). Is de app nog niet gekoppeld, dan bewaren we het en sturen het na het koppelen.
  func zetPushAdres(_ adres: Data) async {
    let hex = adres.map { String(format: "%02x", $0) }.joined()
    UserDefaults.standard.set(hex, forKey: Self.pushNaam)
    await stuurPushAdres()
  }
  private func stuurPushAdres() async {
    guard toestel != nil, let hex = UserDefaults.standard.string(forKey: Self.pushNaam) else { return }
#if DEBUG
    let omgeving = "sandbox"
#else
    let omgeving = "productie"   // TestFlight en App Store gebruiken de productieserver van Apple
#endif
    _ = await getekend("pushadres", ["adres": hex, "omgeving": omgeving])
  }

  // MARK: ophalen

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

  /// Nieuwe gesprekken ophalen en in Gesprekken zetten. Als de app naar voren komt, en na het koppelen.
  func haalOp() async {
    guard toestel != nil, !bezig, let k = Self.kluis else { return }
    bezig = true; defer { bezig = false }
    struct Uit: Decodable { let berichten: [WhatsAppEnvelop]; let gekoppeld: Bool; let zoekbewijs: String? }
    var extra: [String: Any] = [:]
    if let a = await Plus.gedeeld.aankoop() { extra["aankoop"] = a }   // Pro: meer vragen per dag in WhatsApp
    else if let tf = await Self.testFlightBewijs() { extra["testflight"] = tf }
    guard let (d, s) = await getekend("post", extra) else { return }
    if s == 401 { vergeet(); return }   // de server kent dit toestel niet meer (ontkoppeld in WhatsApp)
    guard s == 200, let uit = try? JSONDecoder().decode(Uit.self, from: d) else { return }
    let wasGekoppeld = gekoppeld
    zetGekoppeld(uit.gekoppeld)
    // Melo Pro zoekt onbeperkt in de app (Zoeken.swift stuurt dit mee naar zoek.kamelo.eu); zonder Pro: weg.
    KluisToegang.vanWhatsApp(uit.zoekbewijs)   // 2 dec: een abonnement of de proef gaat voor; wist alleen een eigen WhatsApp-bewijs
    if uit.gekoppeld && !wasGekoppeld { await stuurPushAdres() }   // net gekoppeld: nu kan de server pushen
    guard Bewaard.gedeeld.aan else { return }   // niet ophalen: dan blijft het op de server (versleuteld, hooguit 30 dagen)
    var klaar: [String] = []
    for env in uit.berichten {
      guard let id = env.id else { continue }
      // Kan het niet open (kapot of een oude sleutel)? Dan ook weg: niemand anders kan het lezen.
      // Lukt bewaren niet (op slot, schijf vol), dan blijft het op de server en komt het de volgende keer (D-12). Dezelfde
      // envelop twee keer komt er maar één keer in (dedup op id in Bewaard).
      if let stuk = try? WhatsAppKluis.ontsleutel(env, met: k), !Bewaard.gedeeld.voegToeUitWhatsApp(stuk, postbus: id) { continue }
      klaar.append(id)
    }
    if !klaar.isEmpty { _ = await getekend("klaar", ["ids": klaar]) }
  }

  func ontkoppel() async {
    _ = await getekend("ontkoppel")
    vergeet()
  }

  /// Gegevens wissen (GegevensWissen.swift, D-09): ook als de koppeling nog op de bevestigcode wacht. Heeft dit toestel een
  /// ID, dan eerst ontkoppelen bij wa.kamelo.eu (lukt dat niet, dan vergeet de server het na 400 dagen); de sleutels gaan
  /// altijd weg.
  func wisAlles() async {
    if toestel != nil { _ = await getekend("ontkoppel") }
    vergeet()
    wachtOpCode = false; melding = nil
    UserDefaults.standard.removeObject(forKey: Self.pushNaam)
  }

  /// Wat in de sleutelhanger staat, blijft staan als je Melo verwijdert. Na opnieuw installeren: weg (GegevensWissen).
  nonisolated static func wisSleutelsNaInstalleren() { wisSleutels() }

  /// Uitkomst van een Melo-taak ook in WhatsApp (28 okt). Standaard aan; alleen als je gekoppeld bent en Pro hebt.
  nonisolated static let taakInstelling = "whatsappTaken"
  nonisolated static func standaard() { UserDefaults.standard.register(defaults: [taakInstelling: true]) }

  /// Melo appt je zelf (de route /zelf, dezelfde als Melo voor Mac): de server stuurt het alleen met Pro (402) en hooguit
  /// 12 keer per dag (429). Geeft de status terug, of nil zonder koppeling of verbinding.
  @discardableResult func stuurZelf(_ tekst: String) async -> Int? {
    // De poort (Gedeeld/Poort.swift): een bericht aan jezelf vraagt geen tik, maar in een proef gaat er niets weg.
    guard Poort.mag(Handeling(soort: .jezelf, dienst: "whatsapp"), nil) == .ja else { return nil }
    guard gekoppeld, let (_, s) = await getekend("zelf", ["soort": "dag", "tekst": String(tekst.prefix(900))]) else { return nil }
    if s == 402 { melding = L("Melo appt je alleen met Melo Pro.", "Melo only messages you first with Melo Pro.", "Melo schreibt dir nur mit Melo Pro zuerst.") }
    if s == 410 { melding = L("Je stuurde ‘stop’ in WhatsApp.", "You sent ‘stop’ in WhatsApp.", "Du hast ‚stop‘ in WhatsApp geschickt.") }
    return s
  }

  /// TestFlight-testers krijgen Melo Pro vanzelf (26 okt). Het bewijs is de AppTransaction zoals Apple hem tekende;
  /// de server kijkt of de omgeving Sandbox is (TestFlight). Uit de App Store is die Production en geeft dit niets.
  private static func testFlightBewijs() async -> String? {
    guard let r = try? await AppTransaction.shared, case .verified(let t) = r, t.environment == .sandbox else { return nil }
    return r.jwsRepresentation
  }

  /// Het zoekbewijs van Melo Pro (wa.kamelo.eu, /post), 26 uur geldig.
  nonisolated static let zoekbewijsNaam = "zoekbewijs"
  private func vergeet() {
    UserDefaults.standard.removeObject(forKey: Self.toestemmingNaam); toestemming = false
    KluisToegang.vanWhatsApp(nil)   // ontkoppeld: alleen het WhatsApp-bewijs weg
    Self.wisSleutels()
    UserDefaults.standard.removeObject(forKey: Self.toestelNaam)
    zetGekoppeld(false)
  }
  private func zetGekoppeld(_ g: Bool) {
    gekoppeld = g
    UserDefaults.standard.set(g, forKey: Self.gekoppeldNaam)
  }

#if DEBUG
  /// Proef stap 3 in de simulator: `-whatsappKoppelProef` koppelt meteen, schrijft de code naar Documents/koppelcode.txt
  /// (de proef stuurt hem als nagemaakt WhatsApp-bericht) en kijkt 2 minuten of de koppeling er is.
  func koppelProef() async {
    guard Proef.args.contains("-whatsappKoppelProef") else { return }
    print("koppelproef: start")
    let link = await koppelLink()
    print("koppelproef: link \(link?.absoluteString.prefix(30) ?? "nil") melding \(melding ?? "-")")
    guard let link,
          let code = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems?.first?.value?.replacingOccurrences(of: "Koppel ", with: "") else { return }
    try? code.write(to: URL.documentsDirectory.appending(path: "koppelcode.txt"), atomically: true, encoding: .utf8)
    for _ in 0..<40 {
      try? await Task.sleep(for: .seconds(3))
      await haalOp()
      if gekoppeld { try? "gekoppeld".write(to: URL.documentsDirectory.appending(path: "koppelstand.txt"), atomically: true, encoding: .utf8); return }
    }
  }

  /// Proef in de simulator zonder server: `-whatsappProef` zet een gekoppeld toestel en één gesprek klaar.
  private var proefGedaan = false
  func proef() {
    guard Proef.args.contains("-whatsappProef"), !proefGedaan else { return }
    proefGedaan = true
    zetGekoppeld(true)
    Bewaard.gedeeld.voegToeUitWhatsApp(WhatsAppStuk(wanneer: Date().timeIntervalSince1970 * 1000,
      vraag: "Mag mijn verhuurder de huur dit jaar met 10% verhogen?",
      antwoord: "Nee, niet bij een sociale huurwoning: daar mag het dit jaar hooguit 5%. Bij vrije sector staat het maximum in je contract."))
  }
#endif
}

// MARK: weergave

/// De rij in Over jou: icoon, titel, stand. De uitleg zit in het scherm erachter (memory melo-ui-minder-tekst).
struct WhatsAppRij: View {
  @ObservedObject private var wa = WhatsApp.gedeeld
  @State private var open = false
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei
  var body: some View {
    Button { open = true } label: {
      HStack(spacing: 14) {
        Teken(naam: "bubble.left.and.text.bubble.right.fill")
        Text("WhatsApp").foregroundStyle(Color.primary)
        Spacer()
        Text(wa.gekoppeld ? L("Gekoppeld", "Linked", "Verknüpft") : L("Koppel", "Link", "Verknüpfen")).foregroundStyle(.secondary)
        Image(systemName: "chevron.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.tertiary)
      }
    }
    .accessibilityIdentifier("whatsapp")
    .groeiBron("whatsapp", in: groei, hoek: 12)
    .sheet(isPresented: $open) { WhatsAppScherm().groeitUit("whatsapp", in: groei) }
  }
}

struct WhatsAppScherm: View {
  @ObservedObject private var wa = WhatsApp.gedeeld
  @ObservedObject private var bewaard = Bewaard.gedeeld
  @Environment(\.openURL) private var openURL
  @Environment(\.dismiss) private var dismiss
  @State private var vraagOntkoppel = false
  @State private var vraagToestemming = false
  @State private var code = ""
  @AppStorage(WhatsApp.taakInstelling) private var taken = true

  var body: some View {
    NavigationStack {
      List {
        Section {
          VStack(alignment: .leading, spacing: 8) {
            Text(L("Vraag Melo in WhatsApp", "Ask Melo in WhatsApp", "Frag Melo in WhatsApp")).font(.system(size: meeschalend(22), weight: .bold))
            Text(L("Je gesprekken komen hier in Melo.", "Your chats show up here in Melo.", "Deine Gespräche erscheinen hier in Melo."))
              .foregroundStyle(.secondary)
          }
          .padding(.vertical, 6)
        } footer: {
          // Eerlijk over de grens: WhatsApp is niet op de iPhone (KOERS: "eerlijk over de grens").
          Text(L("In WhatsApp antwoordt Melo vanuit de cloud van Kamelo, niet vanaf je iPhone.",
                 "In WhatsApp, Melo answers from Kamelo's cloud, not from your iPhone.",
                 "In WhatsApp antwortet Melo aus der Cloud von Kamelo, nicht von deinem iPhone."))
        }
        Section {
          if wa.gekoppeld {
            Button(L("Ontkoppel", "Unlink", "Trennen"), role: .destructive) { vraagOntkoppel = true }
              .confirmationDialog(L("WhatsApp ontkoppelen?", "Unlink WhatsApp?", "WhatsApp trennen?"), isPresented: $vraagOntkoppel, titleVisibility: .visible) {
                Button(L("Ontkoppel", "Unlink", "Trennen"), role: .destructive) { Task { await wa.ontkoppel() } }
              }
          } else if wa.wachtOpCode {
            // Stap 2: de bevestigcode die Melo in WhatsApp terugstuurde.
            TextField(L("Bevestigcode uit WhatsApp", "Confirmation code from WhatsApp", "Bestätigungscode aus WhatsApp"), text: $code)
              .keyboardType(.numberPad).textContentType(.oneTimeCode)
              .accessibilityIdentifier("bevestigCode")
            Button { Task { await wa.bevestig(code) } } label: {
              HStack { Text(L("Bevestig", "Confirm", "Bestätigen")).fontWeight(.semibold); Spacer(); if wa.bezig { ProgressView() } }
            }
            .disabled(wa.bezig || code.filter(\.isNumber).count != 6)
            Button(L("Nieuwe code", "New code", "Neuer Code")) { Task { code = ""; if let link = await wa.koppelLink() { openURL(link) } } }
              .disabled(wa.bezig)
          } else {
            Button {
              if !wa.toestemming { vraagToestemming = true; return }
              Task { if let link = await wa.koppelLink() { openURL(link) } }
            } label: {
              HStack { Text(L("Koppel WhatsApp", "Link WhatsApp", "WhatsApp verknüpfen")).fontWeight(.semibold); Spacer(); if wa.bezig { ProgressView() } }
            }
            .disabled(wa.bezig)
            .accessibilityIdentifier("koppelWhatsapp")
          }
          if wa.gekoppeld {
            Toggle(L("Uitkomst van taken appen", "Message task results", "Ergebnisse von Aufgaben schicken"), isOn: $taken)
          }
        } footer: {
          if let m = wa.melding { Text(m) }
          else if wa.gekoppeld && taken { Text(L("Als een Melo-taak klaar is, appt Melo je de uitkomst. Met Melo Pro.", "When a Melo task is done, Melo messages you the result. With Melo Pro.", "Wenn eine Melo-Aufgabe fertig ist, schickt Melo dir das Ergebnis. Mit Melo Pro.")) }
          else if !bewaard.aan { Text(L("Gesprekken bewaren staat uit: dan komt WhatsApp niet in Melo.", "Saving chats is off, so WhatsApp won't show up in Melo.", "Gespräche speichern ist aus: Dann erscheint WhatsApp nicht in Melo.")) }
          else if !wa.gekoppeld && wa.wachtOpCode { Text(L("Melo appte je een code van 6 cijfers. Typ hem hier. Deel hem met niemand.", "Melo sent you a 6-digit code. Type it here. Don't share it with anyone.", "Melo hat dir einen 6-stelligen Code geschickt. Gib ihn hier ein. Teile ihn mit niemandem.")) }
          else if !wa.gekoppeld { Text(L("WhatsApp opent met een code. Verstuur hem, en typ de code die Melo terugstuurt hier.", "WhatsApp opens with a code. Send it, then type the code Melo sends back here.", "WhatsApp öffnet sich mit einem Code. Schick ihn ab und gib den Code, den Melo zurückschickt, hier ein.")) }
        }
      }
      .listStyle(.insetGrouped)
      .navigationBarTitleDisplayMode(.inline)
      .sheet(isPresented: $vraagToestemming) {
        WhatsAppToestemming {
          wa.geefToestemming(); vraagToestemming = false
          Task { if let link = await wa.koppelLink() { openURL(link) } }
        } nietNu: { vraagToestemming = false }
      }
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { dismiss() }.fontWeight(.semibold) } }
    }
  }
}

/// Toestemming vóór WhatsApp (15 nov, App Review 5.1.2(i); ontwerp https://claude.ai/artifact/NtWNrrMNQFvqef3dBJvBw7).
/// Eén blad, kort: waar het heen gaat, wat er beschermd is, Akkoord of Niet nu. Geen systeemvraag erna, dus Niet nu mag.
struct WhatsAppToestemming: View {
  let akkoord: () -> Void
  let nietNu: () -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: 32) {
      VStack(alignment: .leading, spacing: 16) {
        VStack(alignment: .leading, spacing: 4) {
          Text(L("WhatsApp gaat via de cloud", "WhatsApp goes through the cloud", "WhatsApp läuft über die Cloud"))
            .font(.system(size: meeschalend(24), weight: .bold))
          Text(L("Wat je Melo appt, leest een AI-model van Mistral op de servers van Cloudflare.",
                 "What you send Melo is read by an AI model from Mistral on Cloudflare's servers.",
                 "Was du Melo schreibst, liest ein KI-Modell von Mistral auf den Servern von Cloudflare."))
            .foregroundStyle(.secondary)
        }
        Label(L("Nummers, e-mail en IBAN schermt Melo eerst af.", "Melo hides numbers, email and IBAN first.", "Nummern, E-Mail und IBAN verdeckt Melo vorher."), systemImage: "lock")
        Label(L("Het gesprek blijft 24 uur. Er wordt niet op getraind.", "The chat is kept for 24 hours. It's never used for training.", "Das Gespräch bleibt 24 Stunden. Es wird nicht zum Training genutzt."), systemImage: "clock")
      }
      .font(.system(size: meeschalend(15)))
      VStack(spacing: 8) {
        Button(action: akkoord) {
          Text(L("Akkoord", "Agree", "Einverstanden")).fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.borderedProminent).tint(Color(uiColor: .label)).foregroundStyle(Color(uiColor: .systemBackground))
        .accessibilityIdentifier("whatsappAkkoord")
        Button(L("Niet nu", "Not now", "Nicht jetzt"), action: nietNu).frame(minHeight: 44)
      }
    }
    .padding(.horizontal, 24).padding(.top, 32).padding(.bottom, 16)
    .presentationDetents([.medium, .large])
    .presentationBackground(Color(.systemBackground))
  }
}
#endif

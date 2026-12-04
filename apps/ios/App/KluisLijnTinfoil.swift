// De echte lijn naar de kluis (28 nov 2026): tinfoil-swift 0.9.0-rc.7 (exact vastgezet). Twee soorten:
//  - Melo Kluis (.relay): via zoek.kamelo.eu. Het bewijs van de router en de routerlijst haalt de relay op
//    (/kluis/attestation/.well-known/tinfoil-attestation en /kluis/attestation/routers); de CONTROLE gebeurt hier op de Mac,
//    door de verifier in de SDK. De vraag gaat met EHBP naar /kluis/v1/chat/completions: versleuteld tot de sleutel uit dat
//    bewijs, dus de relay ziet alleen de koppen. De relay zet de Tinfoil-sleutel van Kamelo erbij; de app stuurt het
//    zoekbewijs van Pro als Bearer.
//  - Je eigen Tinfoil-sleutel (.eigen): rechtstreeks naar Tinfoil, met pinned TLS tot de gecontroleerde sleutel. Kamelo zit
//    er niet tussen.
// Geen verse, geslaagde controle = niets versturen (KluisWeigering). De SDK stuurt zelf ook nooit platte tekst.
// De kopregel X-Tinfoil-Model gaat mee (niet versleuteld): zo rekent de relay het tegoed met de juiste prijs.
import Foundation
import Tinfoil

final class KluisLijnTinfoil: KluisLijn, @unchecked Sendable {
  enum Soort: Sendable {
    /// Melo Kluis via de relay; het token is het zoekbewijs van Pro (nil = geen Pro, dan gaat er niets weg).
    case relay(token: @Sendable () -> String?)
    /// Je eigen Tinfoil-sleutel, rechtstreeks.
    case eigen(sleutel: @Sendable () -> String?)
  }

  static let relay = URL(string: "https://zoek.kamelo.eu/kluis")!
  static var bewijsRelay: URL { relay.appendingPathComponent("attestation") }

  let soort: Soort
  /// Elke controle, geslaagd of niet (voor het label bovenaan het gesprek).
  private let gezien: @Sendable (KluisBewijs?) -> Void
  /// Via de relay zonder Pro-bewijs of met 401: eerst een vers bewijs (abonnement of TestFlight-proef, KluisToegang) afwachten
  /// en één keer opnieuw (review 2 dec).
  private let vernieuwBewijs: (@Sendable () async -> Void)?
  private let maker: KluisOpbouw<RouterHTTPClient>

  /// Hoe lang een vraag mag duren. Kimi met 4000 tokens (zonder streaming) kan lang zijn; de relay stopt na 110 s (504).
  static let wacht: TimeInterval = 170

  /// verwachteMeting: een vaste meting van de router (alleen -kluisPinProef). Nil = de SDK controleert tegen een ondertekende
  /// release van Tinfoil.
  init(_ soort: Soort, verwachteMeting: VerifiedFacts.Measurement? = nil, vernieuwBewijs: (@Sendable () async -> Void)? = nil,
       gezien: @escaping @Sendable (KluisBewijs?) -> Void = { _ in }) {
    self.soort = soort
    self.vernieuwBewijs = vernieuwBewijs
    self.gezien = gezien
    // Eén client, pas bij de eerste vraag gemaakt (de initializer controleert al). Na een fout weg (vergeet/weg): de volgende
    // vraag bouwt een verse, in plaats van tot de app sluit te falen (review 2 dec).
    // freshnessMaxAge is de leeftijd van Tinfoils eigen versheidsbewijs, niet hoe lang wij een controle vertrouwen. Met
    // 3600 faalde elke controle ("freshness witness is stale", proef 28 nov): de standaard (7 dagen) houden. Ons uur zit
    // in KluisBewijs.vers.
    let beleid = Policy(pinnedRegisters: verwachteMeting)
    let opties: RouterOptions
    switch soort {
    case .relay:
      opties = .init(transport: .ehbp(proxyURL: KluisLijnTinfoil.relay), policy: beleid,
                     fetchAttestation: .relay(KluisLijnTinfoil.bewijsRelay), fetchRouterList: .relay(KluisLijnTinfoil.bewijsRelay))
    case .eigen:
      opties = .init(transport: .tls, policy: beleid)
    }
    maker = KluisOpbouw(maak: { try await RouterHTTPClient(options: opties) }, sluit: { await $0.close() })
  }

#if DEBUG
  /// -kluisMeting (29 nov): de meting die de kluis nu laat zien, om vast te pinnen. Alleen openbare waarden, geen sleutel.
  static func toonMeting() async {
    do {
      let c = try await RouterHTTPClient(options: .init(transport: .ehbp(proxyURL: relay), policy: Policy(),
                                                        fetchAttestation: .relay(bewijsRelay), fetchRouterList: .relay(bewijsRelay)))
      let r = try await c.ensureVerified()
      if let f = r.verifiedFacts {
        FileHandle.standardError.write(Data("[meting] repo \(f.configRepo) tag \(f.codeTag) digest \(f.codeDigest)\n".utf8))
        if let m = f.codeMeasurement { FileHandle.standardError.write(Data("[meting] code \(m.type) \(m.registers)\n".utf8)) }
        if let m = f.enclaveMeasurement { FileHandle.standardError.write(Data("[meting] enclave \(m.type) \(m.registers)\n".utf8)) }
      } else { FileHandle.standardError.write(Data("[meting] geen feiten\n".utf8)) }
      await c.close()
    } catch { FileHandle.standardError.write(Data("[meting] fout \(error)\n".utf8)) }
  }
#endif

  /// Opnieuw beginnen (andere sleutel, of na Vergeet alles).
  func vergeet() async { await maker.weg() }

  /// Warm houden (2 dec: "er moet sowieso geen kapotte verbinding zijn"): bouw en controleer de verbinding nu (start,
  /// naar voren komen), en houd hem daarna stil vers: telkens vijf minuten voor het uur om is (KluisWarm). Alleen met Melo Cloud
  /// of je eigen AI (AltijdKluis.aan). Eén lus per lijn; nog een keer aanroepen controleert alleen meteen.
  func houdWarm() {
    let start: Bool = slot.withLock { if warmLus { return false }; warmLus = true; return true }
    guard start else {
      Task.detached(priority: .utility) { [self] in if AltijdKluis.aan { _ = try? await controleer() } }
      return
    }
    Task.detached(priority: .utility) { [self] in
      while !Task.isCancelled {
        let b: KluisBewijs? = AltijdKluis.aan ? try? await controleer() : nil
        try? await Task.sleep(for: .seconds(AltijdKluis.aan ? max(5, KluisWarm.wachtTot(b, nu: Date())) : 60))
      }
    }
  }
  private let slot = NSLock()
  private var warmLus = false

  func controleer() async throws -> KluisBewijs {
    do {
      let client = try await maker.client()
      var b = Self.bewijs(try await client.ensureVerified())
      // De SDK onthoudt zijn controle tot het versheidsbewijs verloopt (7 dagen); wij vertrouwen een controle een uur
      // (KluisBewijs.geldig). Sinds 2 dec al vijf minuten vóór dat uur opnieuw (KluisWarm), zodat een vraag nooit op een
      // verlopen controle stuit.
      if KluisWarm.moetVernieuwen(b, nu: Date()) { b = Self.bewijs(try await client.reverify()) }
      gezien(b)
      return b
    } catch {
      gezien(nil)
      await maker.weg()   // een mislukte controle of opbouw: de volgende vraag met een verse client
      if let f = error as? TinfoilError { throw Self.weigering(f, eigen: isEigen) }
      throw KluisWeigering.controleMislukt
    }
  }

  private var isEigen: Bool { if case .eigen = soort { true } else { false } }

  private var token: String? {
    switch soort {
    case .relay(let t): t()
    case .eigen(let s): s()
    }
  }

  /// Gewone chat: temperatuur 0,6 (2 dec; met 0 klonken de antwoorden vlak en herhalend).
  func vraag(_ berichten: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
    try await vraag(berichten, model: model, maxTokens: maxTokens, temperatuur: 0.6)
  }

  /// Met een eigen temperatuur: 0 voor plekken die JSON of een vast formaat verwachten (de takenmotor, Klusroute).
  func vraag(_ berichten: [ChatBericht], model: String, maxTokens: Int, temperatuur: Double) async throws -> String {
    // Stil tot twee herkansingen (KluisPoging): onbereikbaar, storing of controle mislukt → verse client en een korte pauze;
    // geen Pro (geen bewijs, of 401: het bewijs is verlopen of onbekend) → eerst een vers bewijs uit je abonnement of de
    // TestFlight-proef (vernieuwBewijs = KluisToegang.zorg, 2 dec), dan één keer opnieuw. Nooit als de vraag al weg was (Verstuurd).
    let maker = maker
    return try await KluisPoging.metHerkansing(vernieuwBewijs: isEigen ? nil : vernieuwBewijs, weg: { await maker.weg() }) {
      try await self.poging(berichten, model: model, maxTokens: maxTokens, temperatuur: temperatuur)
    }
  }

  private func poging(_ berichten: [ChatBericht], model: String, maxTokens: Int, temperatuur: Double) async throws -> String {
    guard let token, !token.isEmpty else { throw isEigen ? KluisWeigering.sleutelFout : KluisWeigering.van(status: 401, fout: "geen-pro", eigen: false)! }
    MeloStappen.gedeeld.meld(MeloStap(.kluis))   // Wat Melo doet (2 dec): echte stappen, nooit een modelnaam
    let bewijs = try await controleer()
    guard bewijs.vers() else { throw KluisWeigering.nietGecontroleerd }
    MeloStappen.gedeeld.meld(MeloStap(.denkt))
    return try await stuur(berichten, model: model, maxTokens: maxTokens, temperatuur: temperatuur, token: token)
  }

  private func stuur(_ berichten: [ChatBericht], model: String, maxTokens: Int, temperatuur: Double, token: String) async throws -> String {
    struct Leeg: Encodable {}
    struct Vraag: Encodable { let model: String; let messages: [ChatBericht]; let max_tokens: Int; let temperature: Double; let stream: Bool; let reasoning_effort: String
      /// Alleen bij een zoekvraag (KluisZoeken.opWeb, 3 dec): {} = Tinfoil zoekt op het web. Nil = weggelaten.
      let web_search_options: Leeg? }
    let zoekt = KluisZoeken.opWeb
    let client = try await maker.client()
    var r = URLRequest(url: client.baseURL.appendingPathComponent("v1/chat/completions"), timeoutInterval: Self.wacht)
    r.httpMethod = "POST"
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    r.setValue("application/json", forHTTPHeaderField: "Accept")
    r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    r.setValue(model, forHTTPHeaderField: "X-Tinfoil-Model")
    // De relay ziet de versleutelde body niet: deze kop zegt dat er gezocht mag worden, voor het voorschot ($0,05).
    if zoekt { r.setValue("1", forHTTPHeaderField: "X-Melo-Zoekt") }
    r.httpBody = try JSONEncoder().encode(Vraag(model: model, messages: berichten, max_tokens: maxTokens, temperature: temperatuur, stream: false,
                                                reasoning_effort: Denkplek.kluisDenken, web_search_options: zoekt ? Leeg() : nil))

    let (d, a): (Data, HTTPURLResponse)
    do { (d, a) = try await client.data(for: r) }
    catch let f as TinfoilError {
      // Brak de verbinding nadat de vraag weg was (time-out, verbinding verloren, een antwoord dat de SDK weigerde), dan kan de
      // kluis hem al verwerkt hebben: niet opnieuw versturen (KluisPoging.Verstuurd). Anders stil opnieuw met een verse router.
      if case .networkError(let n) = f, n.status == nil, n.urlError.map({ KluisPoging.verstuurd($0.code) }) ?? true {
        throw KluisPoging.Verstuurd(.onbereikbaar)
      }
      throw Self.weigering(f, eigen: isEigen)
    } catch let u as URLError where KluisPoging.verstuurd(u.code) {
      throw KluisPoging.Verstuurd(.onbereikbaar)
    } catch { throw KluisWeigering.onbereikbaar }
    // De relay zegt in {"fout":"…"} waarom (zoek-relay/kluis.js): kimi-dag-op, model-niet-in-abonnement, kluis, kluis-traag, …
    if let w = KluisWeigering.van(status: a.statusCode, fout: KluisWeigering.foutCode(d), eigen: isEigen) { throw w }
    // Leeg (200 zonder tekst) is .leeg, geen storing: de route vraagt het dan aan het standaardmodel (review 2 dec).
    let tekst = try KluisAntwoord.lees(d)
    if zoekt { KluisZoeken.bronnen?.voeg(KluisZoeken.adressen(uit: d)) }
    return tekst
  }

  // MARK: - Vertalen naar Denkplek-taal

  /// Een geslaagde controle die ouder is dan een uur: opnieuw (Tinfoil zelf zou hem tot 7 dagen hergebruiken).
  static func moetOpnieuw(_ b: KluisBewijs, nu: Date = Date()) -> Bool { b.geslaagd && !b.vers(nu: nu) }

  static func bewijs(_ rapport: VerificationReport) -> KluisBewijs {
    guard let f = rapport.verifiedFacts else {
      return KluisBewijs(gecontroleerd: rapport.metadata.verifiedAt, geslaagd: false, vingerafdruk: "", vertrouwd: false)
    }
    let meting = (f.enclaveMeasurement ?? f.codeMeasurement)?.registers.joined() ?? f.codeDigest
    // Een pin in de Policy laat de controle zelf falen als hij niet klopt. Zonder pin controleert de SDK de hardware en een
    // ondertekende release, en legt hij zelf de router van Tinfoil vast (TinfoilConstants.routerPin: repo óf registerproject
    // tinfoilsh/confidential-model-router). Komt er een rapport met feiten, dan klopte het. Geen eigen repo-check: die zou bij
    // Tinfoils overstap naar het register (v3) elke vraag weigeren (review 2 dec).
    return KluisBewijs(gecontroleerd: rapport.metadata.verifiedAt, geslaagd: true, vingerafdruk: meting, vertrouwd: true,
                       kluis: rapport.metadata.host ?? "", code: f.configRepo + (f.codeTag.isEmpty ? "" : " " + f.codeTag))
  }

  static func weigering(_ f: TinfoilError, eigen: Bool) -> KluisWeigering {
    switch f {
    case .attestationError: .controleMislukt
    case .configurationError: .nietGecontroleerd
    case .networkError(let n):
      if let s = n.status, let w = weigering(status: s, eigen: eigen) { w } else { .onbereikbaar }
    }
  }

  /// Een status zonder de tekst van de relay (KluisWeigering.van).
  static func weigering(status: Int, eigen: Bool) -> KluisWeigering? { KluisWeigering.van(status: status, fout: nil, eigen: eigen) }
}

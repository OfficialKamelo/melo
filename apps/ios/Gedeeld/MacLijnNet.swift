// De lijn tussen iPhone en Mac over het lokale netwerk (17 nov 2026, Gedeeld/MacKoppeling.swift). Geen server: de Mac
// luistert met Bonjour (_melo-koppel._tcp, de naam is zijn id uit de QR), de iPhone zoekt precies die naam op je wifi.
// Elk bericht: 4 bytes lengte + inhoud, hooguit 256 kB.
//   - Koppelen: de iPhone stuurt {"koppel": Koppelverzoek}, de Mac {"antwoord": Koppelantwoord} of {"fout": "..."}. Klaar.
//   - Lijn: beide kanten sturen een LijnHallo; daarna alleen versleutelde berichten (Lijn.sluit). Het eerste versleutelde
//     bericht in elke richting is Lijnbericht.klaar; past het niet, dan gaat de verbinding dicht.
// Network.framework (Apple). Toets via localhost: sh toets-lijnnet.sh. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac.
import Foundation
import Network
import CryptoKit

enum MacLijnNet {
  static let dienstType = "_melo-koppel._tcp"
  static let maxBericht = 256 * 1024

  /// Eerste bericht zonder versleuteling.
  struct Open: Codable, Sendable {
    var koppel: Koppelverzoek?
    var antwoord: Koppelantwoord?
    var hallo: LijnHallo?
    var fout: String?
  }

  static func parameters() -> NWParameters {
    let p = NWParameters.tcp
    p.includePeerToPeer = false
    return p
  }
}

/// Eén TCP-verbinding met berichten (lengte + inhoud), async.
final class Berichtverbinding: @unchecked Sendable {
  let c: NWConnection
  private let rij = DispatchQueue(label: "eu.kamelo.melo.lijn")

  init(_ c: NWConnection) { self.c = c }

  func start(binnen seconden: Double = 10) async throws {
    try await withCheckedThrowingContinuation { (k: CheckedContinuation<Void, Error>) in
      let eenmaal = Eenmaal(k)
      c.stateUpdateHandler = { s in
        switch s {
        case .ready: eenmaal.goed()
        case .failed(let f), .waiting(let f): eenmaal.fout(f)
        case .cancelled: eenmaal.fout(KoppelFout.kapot)
        default: break
        }
      }
      c.start(queue: rij)
      rij.asyncAfter(deadline: .now() + seconden) { eenmaal.fout(KoppelFout.tijd) }
    }
  }

  func stuur(_ d: Data) async throws {
    guard d.count <= MacLijnNet.maxBericht else { throw KoppelFout.kapot }
    var n = UInt32(d.count).bigEndian
    let pakket = Data(bytes: &n, count: 4) + d
    try await withCheckedThrowingContinuation { (k: CheckedContinuation<Void, Error>) in
      c.send(content: pakket, completion: .contentProcessed { f in if let f { k.resume(throwing: f) } else { k.resume() } })
    }
  }

  func lees() async throws -> Data {
    let kop = try await precies(4)
    let n = Int(kop.reduce(UInt32(0)) { $0 << 8 | UInt32($1) })
    guard n <= MacLijnNet.maxBericht else { throw KoppelFout.kapot }
    return n == 0 ? Data() : try await precies(n)
  }

  private func precies(_ n: Int) async throws -> Data {
    try await withCheckedThrowingContinuation { (k: CheckedContinuation<Data, Error>) in
      c.receive(minimumIncompleteLength: n, maximumLength: n) { d, _, klaar, f in
        if let f { k.resume(throwing: f) }
        else if let d, d.count == n { k.resume(returning: d) }
        else { k.resume(throwing: klaar ? KoppelFout.kapot : KoppelFout.volgorde) }
      }
    }
  }

  func stuurOpen(_ o: MacLijnNet.Open) async throws { let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970; try await stuur(e.encode(o)) }
  func leesOpen() async throws -> MacLijnNet.Open { let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970; return try d.decode(MacLijnNet.Open.self, from: try await lees()) }
  func sluit() { c.cancel() }
}

/// Een continuation die precies één keer verder gaat.
private final class Eenmaal: @unchecked Sendable {
  private var k: CheckedContinuation<Void, Error>?
  private let slot = NSLock()
  init(_ k: CheckedContinuation<Void, Error>) { self.k = k }
  func goed() { slot.withLock { k?.resume(); k = nil } }
  func fout(_ e: Error) { slot.withLock { k?.resume(throwing: e); k = nil } }
}

/// Een open, versleutelde lijn over een verbinding.
actor OpenLijn {
  private var lijn: Lijn
  private let v: Berichtverbinding
  let ander: String
  init(_ lijn: Lijn, _ v: Berichtverbinding) { self.lijn = lijn; self.v = v; ander = lijn.ander }
  func stuur(_ b: Lijnbericht) async throws { try await v.stuur(try lijn.sluit(b.data())) }
  func lees() async throws -> Lijnbericht { try Lijnbericht.uit(try lijn.open(try await v.lees())) }
  func sluit() { v.sluit() }

  /// Beide kanten: hallo heen en weer, dan .klaar heen en weer.
  static func bouw(_ v: Berichtverbinding, begin: LijnBegin, ander: (LijnHallo) -> GekoppeldToestel?, eerstHallo: Bool) async throws -> OpenLijn {
    let hun: LijnHallo
    if eerstHallo { try await v.stuurOpen(.init(hallo: begin.hallo)); guard let h = try await v.leesOpen().hallo else { throw KoppelFout.kapot }; hun = h }
    else { guard let h = try await v.leesOpen().hallo else { throw KoppelFout.kapot }; hun = h }
    guard let t = ander(hun) else { if !eerstHallo { try? await v.stuurOpen(.init(fout: "onbekend")) }; throw KoppelFout.onbekendToestel }
    if !eerstHallo { try await v.stuurOpen(.init(hallo: begin.hallo)) }
    let l = OpenLijn(try begin.af(hun, ander: t), v)
    try await l.stuur(.klaar)
    guard try await l.lees() == .klaar else { throw KoppelFout.bewijs }
    return l
  }
}

// MARK: - de Mac

/// De Mac luistert. Koppelen alleen als er een code open staat (KoppelMac); een lijn alleen met een gekoppelde iPhone.
final class MacLijnServer: @unchecked Sendable {
  let koppel: KoppelMac
  private let vast: P256KeyAgreementPrivaat
  private var luisteraar: NWListener?
  /// Na koppelen: bewaar het toestel (KoppelOpslag.bewaar in de app).
  var gekoppeld: (@Sendable (GekoppeldToestel) -> Void)?
  /// Een open lijn met een iPhone; de app leest er voorstellen uit (MacUitvoerder.keur).
  var lijnOpen: (@Sendable (OpenLijn) -> Void)?
  /// De gekoppelde toestellen (KoppelOpslag.toestellen in de app).
  var toestellen: @Sendable () -> [GekoppeldToestel] = { KoppelOpslag.toestellen() }

  init(koppel: KoppelMac, vast: P256KeyAgreementPrivaat) { self.koppel = koppel; self.vast = vast }

  /// Start. Met `poort` (een toets) luistert hij op die poort zonder Bonjour; anders Bonjour met de id van de Mac als naam.
  func start(poort: UInt16? = nil) throws -> NWListener {
    let l: NWListener
    if let poort { l = try NWListener(using: MacLijnNet.parameters(), on: NWEndpoint.Port(rawValue: poort)!) }
    else { l = try NWListener(using: MacLijnNet.parameters()); l.service = NWListener.Service(name: koppel.id, type: MacLijnNet.dienstType) }
    l.newConnectionHandler = { [weak self] c in
      guard let self else { c.cancel(); return }
      Task { await self.behandel(Berichtverbinding(c)) }
    }
    l.start(queue: DispatchQueue(label: "eu.kamelo.melo.luister"))
    luisteraar = l
    return l
  }
  func stop() { luisteraar?.cancel(); luisteraar = nil }

  private func behandel(_ v: Berichtverbinding) async {
    do {
      try await v.start()
      let eerste = try await v.leesOpen()
      if let verzoek = eerste.koppel {
        switch koppel.ontvang(verzoek) {
        case .success(let (t, a)): gekoppeld?(t); try await v.stuurOpen(.init(antwoord: a))
        case .failure(let f): try await v.stuurOpen(.init(fout: "\(f)"))
        }
        v.sluit(); return
      }
      guard let h = eerste.hallo, let t = toestellen().first(where: { $0.id == h.id }) else { try? await v.stuurOpen(.init(fout: "onbekend")); v.sluit(); return }
      let begin = LijnBegin(rol: .mac, id: koppel.id, vast: vast.sleutel)
      try await v.stuurOpen(.init(hallo: begin.hallo))
      let l = OpenLijn(try begin.af(h, ander: t), v)
      try await l.stuur(.klaar)
      guard try await l.lees() == .klaar else { v.sluit(); return }
      lijnOpen?(l)
    } catch { v.sluit() }
  }
}

/// CryptoKit-sleutel in een Sendable doosje (de sleutel zelf is een struct zonder Sendable op oudere SDK's).
struct P256KeyAgreementPrivaat: @unchecked Sendable { let sleutel: P256.KeyAgreement.PrivateKey }

// MARK: - de iPhone

enum IPhoneLijn {
  /// Waar de Mac te vinden is: met Bonjour op naam (de id uit de QR), of een vast adres (toets).
  static func eindpunt(mac: String, host: String? = nil, poort: UInt16? = nil) -> NWEndpoint {
    if let host, let poort { return .hostPort(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: poort)!) }
    return .service(name: mac, type: MacLijnNet.dienstType, domain: "local.", interface: nil)
  }

  /// Koppelen na het scannen: verzoek heen, antwoord terug, gecontroleerd.
  static func koppel(_ code: KoppelCode, iphone: String, naam: String, vast: P256.KeyAgreement.PrivateKey, akkoord: Data,
                     naar e: NWEndpoint? = nil) async throws -> GekoppeldToestel {
    let v = Berichtverbinding(NWConnection(to: e ?? eindpunt(mac: code.mac), using: MacLijnNet.parameters()))
    defer { v.sluit() }
    try await v.start()
    let verzoek = KoppelIPhone.verzoek(code, iphone: iphone, naam: naam, lijnsleutel: vast.publicKey, akkoord: akkoord)
    try await v.stuurOpen(.init(koppel: verzoek))
    let o = try await v.leesOpen()
    guard let a = o.antwoord else { throw KoppelFout.bewijs }
    switch KoppelIPhone.controleer(a, code: code, verzoek: verzoek) {
    case .success(let t): return t
    case .failure(let f): throw f
    }
  }

  /// Een lijn naar een gekoppelde Mac.
  static func open(naar mac: GekoppeldToestel, iphone: String, vast: P256.KeyAgreement.PrivateKey, eindpunt e: NWEndpoint? = nil) async throws -> OpenLijn {
    let v = Berichtverbinding(NWConnection(to: e ?? eindpunt(mac: mac.id), using: MacLijnNet.parameters()))
    try await v.start()
    do {
      return try await OpenLijn.bouw(v, begin: LijnBegin(rol: .iphone, id: iphone, vast: vast), ander: { $0.id == mac.id ? mac : nil }, eerstHallo: true)
    } catch { v.sluit(); throw error }
  }
}

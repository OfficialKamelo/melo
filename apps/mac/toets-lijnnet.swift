// Toets van de lijn over het netwerk (17 nov 2026, Gedeeld/MacLijnNet.swift): koppelen en een taak sturen via localhost,
// zoals iPhone en Mac het op je wifi doen (daar met Bonjour). Zonder de echte Sleutelhanger. Draaien: sh toets-lijnnet.sh
import Foundation
import CryptoKit
import Network

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") }
}

final class Doos<T>: @unchecked Sendable { var w: T?; let slot = NSLock(); func zet(_ x: T) { slot.withLock { w = x } }; var waarde: T? { slot.withLock { w } } }

@main struct ToetsLijnNet {
  static func main() async {
    let macSleutel = P256.KeyAgreement.PrivateKey(), iSleutel = P256.KeyAgreement.PrivateKey(), akkoord = GeheugenSleutel()
    let koppel = KoppelMac(id: "MAC-T", naam: "Toets-Mac", lijnsleutel: macSleutel)
    let server = MacLijnServer(koppel: koppel, vast: P256KeyAgreementPrivaat(sleutel: macSleutel))
    let bewaard = Doos<[GekoppeldToestel]>(); bewaard.zet([])
    server.gekoppeld = { t in bewaard.zet((bewaard.waarde ?? []) + [t]) }
    server.toestellen = { bewaard.waarde ?? [] }
    let lijnBijMac = Doos<OpenLijn>()
    server.lijnOpen = { l in lijnBijMac.zet(l) }
    let poort = UInt16(40000 + Int.random(in: 0..<20000))
    _ = try! server.start(poort: poort)
    try? await Task.sleep(for: .milliseconds(300))
    let e = IPhoneLijn.eindpunt(mac: "MAC-T", host: "127.0.0.1", poort: poort)

    // Koppelen
    let code = koppel.nieuweCode()
    let mac = try? await IPhoneLijn.koppel(code, iphone: "IPH-T", naam: "Toets-iPhone", vast: iSleutel, akkoord: akkoord.publiek, naar: e)
    check(mac?.id == "MAC-T" && bewaard.waarde?.first?.id == "IPH-T", "net: koppelen over de verbinding")
    let nogEens = try? await IPhoneLijn.koppel(code, iphone: "IPH-T", naam: "x", vast: iSleutel, akkoord: akkoord.publiek, naar: e)
    check(nogEens == nil, "net: dezelfde code nog eens: nee")
    guard let mac else { print("✗ geen koppeling"); exit(1) }

    // Een lijn en een taak
    guard let iLijn = try? await IPhoneLijn.open(naar: mac, iphone: "IPH-T", vast: iSleutel, eindpunt: e) else { print("✗ geen lijn"); exit(1) }
    for _ in 0..<30 where lijnBijMac.waarde == nil { try? await Task.sleep(for: .milliseconds(50)) }
    guard let mLijn = lijnBijMac.waarde else { print("✗ Mac kreeg geen lijn"); exit(1) }
    let v = Actievoorstel(taakID: "t-net", soort: .agenda, versie: 1, uitvoerder: "mac:MAC-T", velden: ["titel": "Tandarts"], knop: "Zet in agenda", gemaakt: Date())
    try? await iLijn.stuur(.voorstel(v, try! akkoord.akkoord(op: v)))
    if case .voorstel(let vv, let aa)? = try? await mLijn.lees() {
      let iphone = bewaard.waarde!.first!
      check(MacUitvoerder.keur(vv, aa, van: iphone, mac: "MAC-T", gebruikt: []) == .goed, "net: de Mac keurt jouw getekende tik goed")
      try? await mLijn.stuur(.stand(taakID: "t-net", toestand: "bevestigd", extern: nil))
      check((try? await iLijn.lees()) == .stand(taakID: "t-net", toestand: "bevestigd", extern: nil), "net: de stand komt terug op de iPhone")
    } else { check(false, "net: voorstel komt aan op de Mac") }

    // Een toestel dat niet gekoppeld is
    let vreemd = try? await IPhoneLijn.open(naar: mac, iphone: "VREEMD", vast: P256.KeyAgreement.PrivateKey(), eindpunt: e)
    check(vreemd == nil, "net: een niet-gekoppeld toestel krijgt geen lijn")
    // Een toestel met de id van je iPhone maar een andere sleutel
    let nep = try? await IPhoneLijn.open(naar: mac, iphone: "IPH-T", vast: P256.KeyAgreement.PrivateKey(), eindpunt: e)
    check(nep == nil, "net: de id van je iPhone met een andere sleutel: geen lijn")

    server.stop()
    print(fout == 0 ? "✓ lijnnet \(goed)/0" : "lijnnet \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

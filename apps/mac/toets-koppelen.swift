// Toets van het koppelen (17 nov 2026, Gedeeld/MacKoppeling.swift): de QR-code, het koppelverzoek met HMAC, de lijn met
// efemere en vaste sleutels, en de Mac die alleen uitvoert wat jouw iPhone tekende. Met aanvallen: een verlopen of
// verzonnen code, een verwisselde sleutel, herhaalde of veranderde berichten, een derde toestel. Zonder netwerk, zonder de
// echte Sleutelhanger (Sleutelkast in het geheugen). Draaien: sh toets-koppelen.sh
import Foundation
import CryptoKit

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") }
}
func fout<T>(_ r: Result<T, KoppelFout>) -> KoppelFout? { if case .failure(let f) = r { return f }; return nil }
func waarde<T>(_ r: Result<T, KoppelFout>) -> T? { if case .success(let w) = r { return w }; return nil }

@main struct ToetsKoppelen {
  static func main() async {
    let nu = Date(timeIntervalSince1970: 1_795_000_000)
    let macSleutel = P256.KeyAgreement.PrivateKey(), iSleutel = P256.KeyAgreement.PrivateKey()
    let akkoordSleutel = GeheugenSleutel()
    let mac = KoppelMac(id: "MAC-1", naam: "MacBook Pro van Robin", lijnsleutel: macSleutel)

    // MARK: de QR-code
    let code = mac.nieuweCode(nu: nu)
    check(code.tekst.hasPrefix("melo-koppel:1:") && code.tekst.count < 400, "code: korte tekst voor de QR", "\(code.tekst.count) tekens")
    check(waarde(KoppelCode.lees(code.tekst, nu: nu)) == code, "code: lezen geeft dezelfde code")
    check(fout(KoppelCode.lees(code.tekst, nu: nu.addingTimeInterval(121))) == .verlopen, "code: na 2 minuten verlopen")
    check(fout(KoppelCode.lees("https://kamelo.eu", nu: nu)) == .geenMeloCode, "code: een gewone QR is geen Melo-code")
    check(fout(KoppelCode.lees("melo-koppel:1:bla", nu: nu)) == .kapot, "code: kapotte code")
    let lang = KoppelCode(mac: "M", naam: "x", sleutel: macSleutel.publicKey.rawRepresentation, geheim: Data(repeating: 1, count: 32), vervalt: nu.addingTimeInterval(86400))
    check(fout(KoppelCode.lees(lang.tekst, nu: nu)) == .kapot, "code: een dag geldig is geen Melo-code")

    // MARK: koppelen
    let v = KoppelIPhone.verzoek(code, iphone: "IPHONE-1", naam: "iPhone van Robin", lijnsleutel: iSleutel.publicKey, akkoord: akkoordSleutel.publiek, nu: nu)
    // Een aanvaller op het netwerk zonder de QR: eigen geheim, eigen sleutel.
    let nep = KoppelCode(mac: "MAC-1", naam: "x", sleutel: code.sleutel, geheim: Data(repeating: 7, count: 32), vervalt: code.vervalt)
    let boef = P256.KeyAgreement.PrivateKey()
    let nepVerzoek = KoppelIPhone.verzoek(nep, iphone: "BOEF", naam: "Boef", lijnsleutel: boef.publicKey, akkoord: GeheugenSleutel().publiek, nu: nu)
    check(fout(mac.ontvang(nepVerzoek, nu: nu)) == .bewijs, "koppelen: zonder het geheim uit de QR: nee")
    // Iemand die het echte verzoek onderschept en de sleutel verwisselt.
    let verwisseld = Koppelverzoek(mac: v.mac, iphone: v.iphone, naam: v.naam, sleutel: boef.publicKey.rawRepresentation, akkoord: v.akkoord, tijd: v.tijd, bewijs: v.bewijs)
    check(fout(mac.ontvang(verwisseld, nu: nu)) == .bewijs, "koppelen: verwisselde lijnsleutel: nee")
    let ok = waarde(mac.ontvang(v, nu: nu))
    check(ok?.0.id == "IPHONE-1" && ok?.0.akkoord == akkoordSleutel.publiek && ok?.0.sleutel == iSleutel.publicKey.rawRepresentation, "koppelen: Mac bewaart iPhone en zijn akkoordsleutel")
    check(fout(mac.ontvang(v, nu: nu)) == .geenCode, "koppelen: de code werkt één keer")
    guard let (iphoneBijMac, antwoord) = ok else { print("✗ koppelen mislukt"); exit(1) }
    let macBijIPhone = waarde(KoppelIPhone.controleer(antwoord, code: code, verzoek: v, nu: nu))
    check(macBijIPhone?.id == "MAC-1" && macBijIPhone?.sleutel == macSleutel.publicKey.rawRepresentation, "koppelen: iPhone bewaart de Mac uit de QR")
    let nepAntwoord = Koppelantwoord(mac: "MAC-1", naam: "Nep", bewijs: Data(repeating: 0, count: 32))
    check(fout(KoppelIPhone.controleer(nepAntwoord, code: code, verzoek: v, nu: nu)) == .bewijs, "koppelen: een nagemaakt antwoord: nee")
    // Drie foute pogingen: de code is weg.
    let c2 = mac.nieuweCode(nu: nu)
    for _ in 0..<2 { _ = mac.ontvang(nepVerzoek, nu: nu) }
    check(fout(mac.ontvang(nepVerzoek, nu: nu)) == .teVaak && !mac.heeftCode, "koppelen: na drie foute pogingen is de code weg")
    let laat = KoppelIPhone.verzoek(mac.nieuweCode(nu: nu), iphone: "IPHONE-1", naam: "i", lijnsleutel: iSleutel.publicKey, akkoord: akkoordSleutel.publiek, nu: nu.addingTimeInterval(130))
    check(fout(mac.ontvang(laat, nu: nu.addingTimeInterval(130))) == .verlopen, "koppelen: na 2 minuten niet meer")
    _ = c2

    // MARK: de lijn
    let iBegin = LijnBegin(rol: .iphone, id: "IPHONE-1", vast: iSleutel), mBegin = LijnBegin(rol: .mac, id: "MAC-1", vast: macSleutel)
    guard let macBij = macBijIPhone, var iLijn = try? iBegin.af(mBegin.hallo, ander: macBij), var mLijn = try? mBegin.af(iBegin.hallo, ander: iphoneBijMac) else {
      print("✗ lijn niet op te bouwen"); exit(1)
    }
    let b1 = try! iLijn.sluit(Lijnbericht.klaar.data())
    check((try? Lijnbericht.uit(mLijn.open(b1))) == .klaar, "lijn: iPhone → Mac")
    let b2 = try! mLijn.sluit(Lijnbericht.pong.data())
    check((try? Lijnbericht.uit(iLijn.open(b2))) == .pong, "lijn: Mac → iPhone")
    check(!b1.contains(Data("klaar".utf8)), "lijn: niets leesbaar onderweg")
    var kopie = mLijn
    check((try? kopie.open(b1)) == nil, "lijn: hetzelfde bericht nog eens (herhaling): nee")
    var b3 = try! iLijn.sluit(Lijnbericht.ping.data()); b3[b3.count - 20] ^= 1
    check((try? mLijn.open(b3)) == nil, "lijn: een veranderd bericht: nee")
    var mLijn2 = mLijn
    let b4 = try! iLijn.sluit(Lijnbericht.ping.data())
    check((try? mLijn2.open(b4)) == nil, "lijn: een bericht overslaan kan niet (volgorde)")
    // Een derde toestel dat zich voordoet als de iPhone (zelfde id, eigen sleutel): andere sleutels, de Mac leest niets.
    let doeAlsOf = LijnBegin(rol: .iphone, id: "IPHONE-1", vast: boef)
    if var bLijn = try? doeAlsOf.af(mBegin.hallo, ander: macBij) {
      var mVers = try! mBegin.af(doeAlsOf.hallo, ander: iphoneBijMac)
      check((try? mVers.open(try! bLijn.sluit(Lijnbericht.ping.data()))) == nil, "lijn: een ander toestel met de id van je iPhone: nee")
    }
    check((try? mBegin.af(LijnHallo(id: "ONBEKEND", efemeer: boef.publicKey.rawRepresentation), ander: iphoneBijMac)) == nil, "lijn: onbekende id: nee")
    // Elke verbinding nieuwe sleutels: een opname van gisteren helpt niet.
    var nieuwM = try! LijnBegin(rol: .mac, id: "MAC-1", vast: macSleutel).af(iBegin.hallo, ander: iphoneBijMac)
    check((try? nieuwM.open(b1)) == nil, "lijn: een nieuwe verbinding leest een oud bericht niet")

    // MARK: de Mac voert alleen jouw tik uit
    let voorstel = Actievoorstel(taakID: "t1", soort: .agenda, versie: 1, uitvoerder: "mac:MAC-1", velden: ["titel": "Tandarts"], knop: "Zet in agenda", gemaakt: nu)
    let akkoord = try! akkoordSleutel.akkoord(op: voorstel)
    // Een nieuwe verbinding (de vorige liep hierboven uit de pas door de aanvallen).
    let iB = LijnBegin(rol: .iphone, id: "IPHONE-1", vast: iSleutel), mB = LijnBegin(rol: .mac, id: "MAC-1", vast: macSleutel)
    var iL = try! iB.af(mB.hallo, ander: macBij), mL = try! mB.af(iB.hallo, ander: iphoneBijMac)
    let reis = try! iL.sluit(Lijnbericht.voorstel(voorstel, akkoord).data())
    guard case .voorstel(let vv, let aa)? = try? Lijnbericht.uit(mL.open(reis)) else { print("✗ voorstel niet over de lijn"); exit(1) }
    check(MacUitvoerder.keur(vv, aa, van: iphoneBijMac, mac: "MAC-1", nu: nu, gebruikt: []) == .goed, "uitvoerder: jouw getekende tik: goed")
    check(MacUitvoerder.keur(vv, aa, van: iphoneBijMac, mac: "MAC-1", nu: nu, gebruikt: [voorstel.nonce]) == .alGebruikt, "uitvoerder: dezelfde tik twee keer: nee")
    check(MacUitvoerder.keur(vv, aa, van: iphoneBijMac, mac: "MAC-2", nu: nu, gebruikt: []) == .andereUitvoerder, "uitvoerder: voor een andere Mac: nee")
    let anderAkkoord = try! GeheugenSleutel().akkoord(op: voorstel)
    check(MacUitvoerder.keur(voorstel, anderAkkoord, van: iphoneBijMac, mac: "MAC-1", nu: nu, gebruikt: []) == .handtekening, "uitvoerder: getekend door een ander toestel: nee")
    let anders = Actievoorstel(taakID: "t1", soort: .agenda, versie: 1, uitvoerder: "mac:MAC-1", velden: ["titel": "Bank"], knop: "Zet in agenda", gemaakt: nu, nonce: voorstel.nonce)
    check(MacUitvoerder.keur(anders, akkoord, van: iphoneBijMac, mac: "MAC-1", nu: nu, gebruikt: []) == .anderVoorstel, "uitvoerder: ander voorstel met jouw tik: nee")
    check(MacUitvoerder.keur(voorstel, akkoord, van: iphoneBijMac, mac: "MAC-1", nu: nu.addingTimeInterval(700), gebruikt: []) == .verlopen, "uitvoerder: na 10 minuten: nee")

    // MARK: bewaren (Sleutelkast in het geheugen)
    let k1 = KoppelOpslag.lijnsleutel(), k2 = KoppelOpslag.lijnsleutel()
    check(k1.rawRepresentation == k2.rawRepresentation, "opslag: dezelfde lijnsleutel na de eerste keer")
    check(KoppelOpslag.toestelID() == KoppelOpslag.toestelID(), "opslag: vaste toestel-id")
    KoppelOpslag.bewaar(iphoneBijMac); KoppelOpslag.bewaar(iphoneBijMac)
    check(KoppelOpslag.toestellen().map(\.id) == ["IPHONE-1"], "opslag: één keer bewaard")
    KoppelOpslag.ontkoppel("IPHONE-1")
    check(KoppelOpslag.toestellen().isEmpty, "opslag: ontkoppelen")
    check(Sleutelkast.echt == 0 && Sleutelkast.diensten.allSatisfy { $0 == KoppelOpslag.dienst }, "opslag: nooit de echte Sleutelhanger")

    print(fout == 0 ? "✓ koppelen \(goed)/0" : "koppelen \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

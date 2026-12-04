// Toets: de typkaart (VormStand, Vorm.swift) bij lange tekst (2 dec 2026: "lange tekst in Melo plakken maakt het
// laggy"). Geschreven door de toetsschrijver vóór de code; hoort bij toets-plakken.swift (bouwt met -D MET_VORM).
//   - korte zin: meteen dezelfde kaart als Vormen.herken; uitBij true of uit: geen kaart; "/" alleen het palet
//   - lange tekst: de kaart pas na rust(), en dan geen kaart (ook niet na een korte zin met kaart)
//   - 50 snelle wijzigingen met lange tekst: zware herkenning hooguit 2 keer, uitBij zag de laatste tekst, niet op de hoofddraad
//   - tekst(100k, uitBij: zware controle): de aanroep zelf < 8 ms
// Hetzelfde bestand in melo-ios en melo-mac. Mac: sh toets-plakken.sh. iPhone: sh toets-plakken-vorm.sh (eigen simulator).
import Foundation

enum PlakVorm {
  static let k = Calendar.current
  /// Dinsdag 27 oktober 2026, 14:00 (zoals toets-vorm.swift).
  static let nu = k.date(from: DateComponents(year: 2026, month: 10, day: 27, hour: 14))!

  /// De kaart zonder agenda en botsing (die komen later, buiten de hoofddraad, uit de agenda).
  static func kern(_ v: Vorm?) -> String {
    guard let v else { return "nil" }
    return "\(v.soort)|\(v.titel)|\(String(describing: v.dag))|\(String(describing: v.begin))|\(v.plek)|\(v.personen)|\(v.items)|\(v.uitkomst)|\(v.zeker)"
  }
  @MainActor static func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { U.check(ok, "vorm: " + naam, extra()) }

  @MainActor static func alles(_ t100k: String) async {
    print("— VormStand")
    let kaartZin = "tandarts morgen om 9"
    // Korte zinnen: meteen dezelfde kaart als Vormen.herken (nl, en, de, fr, es, een lijst, gewone tekst).
    let zinnen = [kaartZin, "zet morgen om 9 uur de tandarts in mijn agenda", "herinner me morgen om 8 aan de vuilnisbak",
                  "dinner with Priya friday at 8pm", "Zahnarzt morgen um 9", "dîner avec priya vendredi à 20h chez noma",
                  "dentista mañana a las 9", "boodschappen: melk, brood, kaas", "hoe laat is het in Tokio?", "😀 hoi", ""]
    for z in zinnen {
      let s = VormStand()
      s.tekst(z, nu: nu)
      check(kern(s.vorm) == kern(Vormen.herken(z, nu: nu)), "kort meteen gelijk aan herken: \(z.debugDescription)", "\(kern(s.vorm)) ≠ \(kern(Vormen.herken(z, nu: nu)))")
      await s.rust()
      check(kern(s.vorm) == kern(Vormen.herken(z, nu: nu)) && s.herkend == 0, "kort na rust gelijk, herkend 0: \(z.debugDescription)", "herkend \(s.herkend)")
    }
    // De kaart-zin moet echt een kaart geven, anders toetst het hieronder niets.
    check(Vormen.herken(kaartZin, nu: nu) != nil, "\"\(kaartZin)\" geeft een kaart")

    // uit en uitBij.
    do {
      let s = VormStand()
      s.tekst(kaartZin, uitBij: { _ in true }, nu: nu)
      check(s.vorm == nil && !s.palet, "uitBij true: geen kaart")
      s.tekst(kaartZin, uitBij: { _ in false }, nu: nu)
      check(s.vorm != nil, "uitBij false: kaart", kern(s.vorm))
      s.tekst(kaartZin, uitBij: { $0.contains("tandarts") }, nu: nu)
      check(s.vorm == nil, "uitBij kijkt naar de tekst: geen kaart")
      s.tekst(kaartZin, uit: true, uitBij: { _ in false }, nu: nu)
      check(s.vorm == nil, "uit true wint van uitBij false")
      s.tekst(kaartZin, uitBij: nil, nu: nu)
      check(s.vorm != nil, "uitBij nil: kaart")
      await s.rust()
      check(s.vorm != nil && s.herkend == 0, "kaart blijft na rust")
    }
    // "/" alleen het palet.
    do {
      let s = VormStand()
      s.tekst("/", nu: nu)
      check(s.palet && s.vorm == nil, "\"/\": palet, geen kaart")
      s.tekst(" / ", nu: nu)
      check(s.palet, "\" / \": palet")
      s.tekst("/", uit: true, nu: nu)
      check(!s.palet, "\"/\" met uit: geen palet")
      s.tekst("/", nu: nu)
      s.tekst("/", uitBij: { _ in true }, nu: nu)
      check(!s.palet && s.vorm == nil, "\"/\" met uitBij true: geen palet")
      s.tekst("/x", nu: nu)
      check(!s.palet, "\"/x\": geen palet")
      s.tekst("/", nu: nu)
      s.tekst(t100k, nu: nu)
      await s.rust()
      check(!s.palet && s.vorm == nil, "\"/\" dan 100k: geen palet, geen kaart")
    }
    // Lange tekst na een korte zin met kaart: na rust geen kaart.
    for lang in [t100k, kaartZin + " " + t100k, kaartZin + "\n" + String(repeating: "x", count: 1_000)] {
      let s = VormStand()
      s.tekst(kaartZin, nu: nu)
      check(s.vorm != nil, "eerst een kaart")
      s.tekst(lang, nu: nu)
      await s.rust()
      check(s.vorm == nil && !s.palet, "lang (\(lang.utf8.count) bytes) na kaart: geen kaart na rust", kern(s.vorm))
      check(s.herkend >= 1, "lang: zware herkenning draaide", "herkend \(s.herkend)")
      // En dan weer kort: meteen weer de kaart.
      s.tekst(kaartZin, nu: nu)
      check(s.vorm != nil, "daarna kort: meteen weer de kaart")
      await s.rust()
      check(s.vorm != nil, "daarna kort: kaart blijft na rust")
    }
    // Kort na lang binnen de wachttijd: meteen de kaart, de lange haalt hem niet weg.
    do {
      let s = VormStand()
      s.tekst(t100k, nu: nu)
      s.tekst(kaartZin, nu: nu)
      check(s.vorm != nil, "kort na lang: meteen de kaart")
      await s.rust()
      check(s.vorm != nil, "kort na lang: de lange haalt de kaart niet weg", kern(s.vorm))
    }
    // Leeg na lang: meteen leeg.
    do {
      let s = VormStand()
      s.tekst(kaartZin, nu: nu); s.tekst(t100k, nu: nu); s.tekst("", nu: nu)
      check(s.vorm == nil && !s.palet, "leeg na lang: meteen geen kaart")
      await s.rust()
      check(s.vorm == nil, "leeg na lang: na rust geen kaart")
    }
    // Grens 999 / 1000 bytes: kort meteen, lang na rust; uitkomst zoals Vormen.herken.
    do {
      let kort = kaartZin + " " + String(repeating: "a", count: 999 - kaartZin.utf8.count - 1)
      let lang = kort + "a"
      check(kort.utf8.count == 999 && lang.utf8.count == 1_000, "grenzen kloppen")
      let s = VormStand()
      s.tekst(kort, nu: nu)
      check(kern(s.vorm) == kern(Vormen.herken(kort, nu: nu)) && s.herkend == 0, "999 bytes: meteen zoals herken")
      let u = VormStand()
      u.tekst(lang, nu: nu)
      await u.rust()
      check(kern(u.vorm) == kern(Vormen.herken(lang, nu: nu)) && u.herkend == 1, "1000 bytes: na rust zoals herken, herkend 1", "herkend \(u.herkend)")
    }

    // (c) 50 snelle wijzigingen met lange tekst.
    do {
      let s = VormStand(), teller = Teller()
      var t = t100k
      let t0 = DispatchTime.now().uptimeNanoseconds
      for i in 0..<50 {
        t.append(Character(UnicodeScalar(UInt8(97 + i % 26))))
        s.tekst(t, uitBij: { x in teller.zie(x); return false }, nu: nu)
      }
      let lus = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
      check(lus < 200, "50 aanroepen binnen de wachttijd", String(format: "%.0f ms", lus))
      await s.rust()
      check((1...2).contains(s.herkend), "50 wijzigingen: herkend hooguit 2 (en minstens 1)", "herkend \(s.herkend)")
      check(teller.keer >= 1 && teller.laatst == t, "uitBij zag de laatste tekst")
      check(teller.opHoofd == 0, "uitBij bij lange tekst niet op de hoofddraad", "\(teller.opHoofd) van \(teller.keer) op de hoofddraad")
      check(s.vorm == nil, "50 wijzigingen: geen kaart")
    }

    // (b) De aanroep zelf met 100k en een zware controle (40 ms) blijft onder 8 ms.
    do {
      let s = VormStand()
      let zwaar: @Sendable (String) -> Bool = { x in usleep(40_000); return x.contains("noodgeval") }
      var beste = Double.infinity
      for i in 0..<5 {
        let x = t100k + String(repeating: "b", count: i)
        let t0 = DispatchTime.now().uptimeNanoseconds
        s.tekst(x, uitBij: zwaar, nu: nu)
        beste = min(beste, Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
        await s.rust()
      }
      U.tijd("VormStand.tekst(100k, uitBij: zwaar), de aanroep zelf", beste)
      let kaal = VormStand()
      var b2 = Double.infinity
      for i in 0..<5 {
        let x = t100k + String(repeating: "c", count: i)
        let t0 = DispatchTime.now().uptimeNanoseconds
        kaal.tekst(x, nu: nu)
        b2 = min(b2, Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
        await kaal.rust()
      }
      U.tijd("VormStand.tekst(100k), de aanroep zelf", b2)
    }
  }
}

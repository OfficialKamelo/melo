// Toets voor "dicteer overal": sh toets-dicteren.sh. Zonder de app: de toetslogica (DicteerToets.swift) en het netjes maken
// (Opschonen.swift) zoals Dicteren.swift ze gebruikt. Het echte vasthouden, opnemen en plakken toets je met de hand
// (zie de stappen onderaan de uitvoer).
import CoreGraphics
import Foundation

@main struct ToetsDicteren {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ detail: String = "") {
    if ok { goed += 1 } else { fout += 1 }
    print("\(ok ? "✓" : "✗") \(naam)\(detail.isEmpty || ok ? "" : "\n    " + detail)")
  }

  static let fnVlag = CGEventFlags.maskSecondaryFn.rawValue
  static let alt = CGEventFlags.maskAlternate.rawValue
  static let cmd = CGEventFlags.maskCommand.rawValue
  static let shift = CGEventFlags.maskShift.rawValue

  static func main() async {
    // 1. Fn vasthouden en loslaten.
    var h = DicteerHouder(toets: .fn)
    check(h.modifier(keycode: 63, vlaggen: fnVlag, tijd: 10) == .begin, "Fn neer: begin")
    check(h.modifier(keycode: 63, vlaggen: 0, tijd: 11.2) == .stop, "Fn na 1,2 s los: stop en uitschrijven")
    // 2. Een tik is geen dictaat.
    check(h.modifier(keycode: 63, vlaggen: fnVlag, tijd: 20) == .begin && h.modifier(keycode: 63, vlaggen: 0, tijd: 20.1) == .afbreken,
          "Fn korter dan 0,3 s: afbreken")
    // 3. Fn + een toets (Fn+F5, Fn+pijl): combinatie, afbreken; loslaten daarna doet niets.
    _ = h.modifier(keycode: 63, vlaggen: fnVlag, tijd: 30)
    check(h.toetsNeer() == .afbreken, "Fn + toets: afbreken")
    check(h.modifier(keycode: 63, vlaggen: 0, tijd: 31) == nil, "daarna Fn los: niets")
    // 4. Fn met ⇧ of ⌘ al vast: geen dictaat; ⌘ erbij tijdens vasthouden: afbreken.
    check(h.modifier(keycode: 63, vlaggen: fnVlag | shift, tijd: 40) == nil, "⇧ vast, dan Fn: geen begin")
    var h2 = DicteerHouder(toets: .fn)
    _ = h2.modifier(keycode: 63, vlaggen: fnVlag, tijd: 50)
    check(h2.modifier(keycode: 55, vlaggen: fnVlag | cmd, tijd: 50.5) == .afbreken, "Fn vast, ⌘ erbij: afbreken")
    // 5. Rechter ⌥: alleen de rechter, nooit de linker.
    var r = DicteerHouder(toets: .rechterOption)
    check(r.modifier(keycode: 58, vlaggen: alt | 0x20, tijd: 60) == nil, "linker ⌥: niets")
    _ = r.modifier(keycode: 58, vlaggen: 0, tijd: 60.2)
    check(r.modifier(keycode: 61, vlaggen: alt | 0x40, tijd: 61) == .begin, "rechter ⌥ neer: begin")
    check(r.modifier(keycode: 61, vlaggen: 0, tijd: 62) == .stop, "rechter ⌥ los: stop")
    _ = r.modifier(keycode: 61, vlaggen: alt | 0x40, tijd: 70)
    check(r.toetsNeer() == .afbreken, "rechter ⌥ + e (é typen): afbreken")
    // 6. Rechter ⌘ en uit.
    var c = DicteerHouder(toets: .rechterCommand)
    check(c.modifier(keycode: 55, vlaggen: cmd | 0x08, tijd: 80) == nil, "linker ⌘: niets")
    _ = c.modifier(keycode: 55, vlaggen: 0, tijd: 80.1)
    check(c.modifier(keycode: 54, vlaggen: cmd | 0x10, tijd: 81) == .begin, "rechter ⌘ neer: begin")
    var u = DicteerHouder(toets: .uit)
    check(u.modifier(keycode: 63, vlaggen: fnVlag, tijd: 90) == nil && u.toetsNeer() == nil, "uit: nooit iets")
    // 7. Instelling terug te lezen.
    check(DicteerToets.allCases.allSatisfy { DicteerToets(rawValue: $0.rawValue) == $0 } && DicteerToets.standaard == .fn, "instelling lezen, standaard Fn")
    check(DicteerDoel.standaard == .melo && DicteerDoel.lees(nil) == .melo && DicteerDoel.lees("typ") == .typ
          && DicteerDoel.lees("onzin") == .melo, "doel: standaard een vraag aan Melo, typ blijft typ")

    // 7a. Twee keer kort na elkaar (10 nov): twee tikken zijn twee keer niets; tik dan vasthouden is één dictaat; Fn tijdens
    // "Netjes maken…" begint een nieuw dictaat en het vorige mag "Luistert" niet wegpoetsen.
    do {
      var h = DicteerHouder(toets: .fn)
      let s1 = h.modifier(keycode: 63, vlaggen: fnVlag, tijd: 10), s2 = h.modifier(keycode: 63, vlaggen: 0, tijd: 10.08)
      let s3 = h.modifier(keycode: 63, vlaggen: fnVlag, tijd: 10.15), s4 = h.modifier(keycode: 63, vlaggen: 0, tijd: 10.2)
      let s5 = h.modifier(keycode: 63, vlaggen: fnVlag, tijd: 10.3), s6 = h.modifier(keycode: 63, vlaggen: 0, tijd: 11.5)
      check(s1 == .begin && s2 == .afbreken && s3 == .begin && s4 == .afbreken && s5 == .begin && s6 == .stop, "tik, tik, vasthouden: één dictaat")
      check(DicteerRegels.magBeginnen(opneemt: false) && !DicteerRegels.magBeginnen(opneemt: true), "nieuw dictaat ook tijdens Netjes maken, niet tijdens opnemen")
      check(!DicteerRegels.magBijwerken(opneemt: true, nieuweOpname: false) && DicteerRegels.magBijwerken(opneemt: true, nieuweOpname: true)
            && DicteerRegels.magBijwerken(opneemt: false, nieuweOpname: false), "het vorige dictaat poetst Luistert niet weg")
    }

    // 7b. De naam: "Mello" wordt Melo.
    check(MeloNaam.goed("Hey Mello, wat staat er morgen") == "Hey Melo, wat staat er morgen"
          && MeloNaam.goed("mellow, zet het erin") == "Melo, zet het erin" && MeloNaam.goed("Vraag het aan Mélo") == "Vraag het aan Melo"
          && MeloNaam.goed("Mello's agenda") == "Melo's agenda" && MeloNaam.goed("Mel o wat is 12 keer 4") == "Melo wat is 12 keer 4",
          "Mello / Mellow / Mélo / Mel o → Melo")
    check(MeloNaam.goed("Een mellotron en melodie") == "Een mellotron en melodie" && MeloNaam.goed("Melo") == "Melo"
          && MeloNaam.goed("Mel op de taart") == "Mel op de taart", "andere woorden blijven staan")

    // 8. Netjes maken (de vaste regels, zonder model; altijd beschikbaar).
    let regels: [(String, String)] = [
      ("eh ik wil eh morgen naar de de tandarts", "Ik wil morgen naar de tandarts."),
      ("ehm kun je dat sturen", "Kun je dat sturen?"),
    ]
    for (in_, verwacht) in regels {
      let uit = Opschonen.regels(in_)
      check(uit == verwacht, "regels: \(in_)", "kreeg \"\(uit)\"")
    }
    // 9. Met model (Apple Intelligence aan): de betekenis blijft, getallen en "niet" blijven staan.
    let voorbeelden = [
      "eh ik kom morgen niet om negen uur maar ehm om half tien",
      "kun je eh de factuur van 84,60 euro aan Jan sturen",
      "ja dus ehm ik dacht we kunnen we kunnen beter dinsdag afspreken",
    ]
    for v in voorbeelden {
      let t0 = Date()
      let uit = await Opschonen.netjes(v, taal: "nl")
      let ms = Int(Date().timeIntervalSince(t0) * 1000)
      let houdt = (!v.contains("niet") || uit.contains("niet")) && (!v.contains("84,60") || uit.contains("84,60"))
      check(houdt && !uit.lowercased().contains(" eh ") && ms < 3500, "netjes (\(ms) ms): \(uit)", "van \"\(v)\"")
    }

    print("\n\(goed) goed, \(fout) fout")
    print("""

    Met de hand (bouw van de kamelo.eu-versie):
    1. Instellingen › Algemeen › Dicteer overal: kies Fn. Zet Microfoon, Invoermonitoring en Toegankelijkheid aan.
    2. Open Notities, houd Fn vast, zeg "eh morgen om tien uur bel ik de de huisarts", laat los: "Morgen om tien uur bel ik de huisarts."
    3. Tik kort op Fn: er gebeurt niets. Fn + pijl: geen dictaat. In een wachtwoordveld: niets.
    4. Je klembord van vóór het dicteren staat er daarna weer op.
    """)
    exit(fout == 0 ? 0 : 1)
  }
}

// Toets nacontrole (29 nov 2026): de vaste zinnen van Altijd via de kluis, de lijn naar de kluis, links in een besmet gesprek,
// de zin van Buitenschoon en het snelle antwoord. Geschreven door een aparte agent (docs/testen/TOETS-EERST.md).
// Echte bronbestanden, zonder netwerk, model of venster.
import Foundation

// Denkplek.swift gebruikt TaakModel uit Taakmotor.swift; die toetsen we hier niet.
typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
func heeft(_ t: String, _ s: String) -> Bool { t.range(of: s, options: .caseInsensitive) != nil }

@main struct ToetsNacontrole {
  static func main() async {
    // 1. AltijdKluis.zin
    let pro = AltijdKluis.zin(KluisWeigering.geenPro)
    check(heeft(pro, "Pro"), "geenPro: noemt Pro")
    check(heeft(pro, "nergens heen"), "geenPro: nergens heen")
    check(!heeft(pro, "op je toestel") && !heeft(pro, "op deze Mac"), "geenPro: nooit op je toestel / op deze Mac")
    check(pro != KluisWeigering.geenPro.zin, "geenPro: niet de oude zin met 'Ik werk nu op je toestel'")
    let tegoed = AltijdKluis.zin(KluisWeigering.tegoedOp)
    check(heeft(tegoed, "tegoed"), "tegoedOp: noemt tegoed")
    check(!heeft(tegoed, "op je toestel") && !heeft(tegoed, "op deze Mac"), "tegoedOp: nooit op je toestel")
    check(AltijdKluis.zin(KluisWeigering.controleMislukt) == KluisWeigering.controleMislukt.zin, "controleMislukt: vaste zin")
    check(AltijdKluis.zin(KluisWeigering.nietGecontroleerd) == KluisWeigering.controleMislukt.zin, "nietGecontroleerd: zelfde zin")
    check(AltijdKluis.zin(KluisWeigering.sleutelFout) == KluisWeigering.sleutelFout.zin, "sleutelFout: eigen zin")
    check(AltijdKluis.zin(URLError(.timedOut)) == AltijdKluis.fout, "onbekende fout: AltijdKluis.fout")
    check(AltijdKluis.zin(KluisWeigering.onbereikbaar) == AltijdKluis.fout, "onbereikbaar: AltijdKluis.fout")
    check(heeft(AltijdKluis.fout, "nergens anders heen"), "fout: nergens anders heen")
    for w in [KluisWeigering.geenPro, .tegoedOp, .controleMislukt, .nietGecontroleerd, .onbereikbaar] {
      check(!AltijdKluis.zin(w).isEmpty, "zin niet leeg (\(w))")
      check(!heeft(AltijdKluis.zin(w), "Ik werk nu op je toestel"), "zin zonder 'Ik werk nu op je toestel' (\(w))")
    }

    // 2. AltijdKluis.antwoord met de haak `lijn`
    AltijdKluis.lijn = nil
    do { _ = try await AltijdKluis.antwoord(systeem: "s", vraag: "v"); check(false, "geen lijn: gooit") } catch { check(true, "geen lijn: gooit") }
    AltijdKluis.lijn = { _, _ in throw KluisWeigering.geenPro }
    do { _ = try await AltijdKluis.antwoord(systeem: "s", vraag: "v"); check(false, "lijn geenPro: gooit") }
    catch { check((error as? KluisWeigering) == .geenPro, "lijn geenPro: dezelfde fout komt door") }
    AltijdKluis.lijn = { s, v in "\(s)|\(v)" }
    // 2 dec: antwoord() zet de vormregels (Antwoordvorm.instructies) achter het systeem en haalt de VORM-regel weg.
    check((try? await AltijdKluis.antwoord(systeem: "sys", vraag: "vraag")) == "sys" + Antwoordvorm.instructies + "|vraag", "lijn met tekst: dat antwoord")
    AltijdKluis.lijn = nil
    let sys = AltijdKluis.systeem
    check(heeft(sys, "Tinfoil"), "systeem: noemt Tinfoil")
    check(heeft(sys, "niet op dit toestel"), "systeem: niet op dit toestel")
    check(heeft(sys, "niet op Gemini"), "systeem: Gemini alleen ontkend")
    check(!heeft(sys, "draai op Gemini") && !heeft(sys, "Gemini Nano"), "systeem: nooit 'draai op Gemini'")

    // 3. Antwoordlinks.veilig
    let eigen = "kijk even op https://kamelo.eu/hulp"
    let bron = "Zie https://bron.example.com/factuur"
    let a1 = Antwoordlinks.veilig("Klik [hier](https://evil.example/x?d=geheim)", besmet: true, eigen: eigen, bron: bron)
    check(!a1.contains("evil.example/x"), "besmet: vreemde link weg")
    check(a1.contains("hier") && !a1.contains("]("), "besmet: vreemde link wordt gewone tekst")
    let a2 = Antwoordlinks.veilig("Zie [hulp](https://kamelo.eu/hulp)", besmet: true, eigen: eigen, bron: bron)
    check(a2 == "Zie [hulp](https://kamelo.eu/hulp)", "besmet: link uit eigen woorden blijft")
    let a3 = Antwoordlinks.veilig("Factuur: [link](https://bron.example.com/factuur)", besmet: true, eigen: eigen, bron: bron)
    check(a3.contains("](https://bron.example.com/factuur)"), "besmet: link uit de bron blijft")
    let a3v = Antwoordlinks.veilig("Factuur: [link](https://bron.example.com/factuur)", besmet: true, eigen: eigen, bron: bron, verdacht: true)
    check(!a3v.contains("]("), "verdacht: link uit de bron telt niet")
    let a4 = Antwoordlinks.veilig("Ga naar https://evil.example/login nu", besmet: true, eigen: eigen, bron: bron)
    check(a4.contains("`https://evil.example/login`"), "besmet: kaal vreemd adres als code")
    let a5 = Antwoordlinks.veilig("Klik [hier](https://evil.example/x)", besmet: false, eigen: "", bron: "")
    check(a5 == "Klik [hier](https://evil.example/x)", "niet besmet: link blijft")
    let a6 = Antwoordlinks.veilig("[https://kamelo.eu.evil.example/hulp](https://evil.example/x)", besmet: true, eigen: eigen, bron: bron)
    check(!a6.contains("](") && a6.contains("`"), "besmet: linktekst die een vreemd adres is wordt code")
    let a7 = Antwoordlinks.veilig("[bank](https://kamelo.eu@evil.example/hulp)", besmet: true, eigen: eigen, bron: bron)
    check(!a7.contains("]("), "besmet: adres met gebruiker@ nooit een link")
    for besmet in [false, true] {
      let p = Antwoordlinks.veilig("Kijk ![grafiek](https://kamelo.eu/hulp/plaatje.png?d=x)", besmet: besmet, eigen: eigen + " https://kamelo.eu/hulp/plaatje.png", bron: bron)
      check(!p.contains("!["), "plaatje nooit (besmet \(besmet))")
      check(p.contains("grafiek") && !p.contains("plaatje.png?"), "plaatje: alleen de beschrijving (besmet \(besmet))")
    }

    // 4. Buitenschoon.zin
    for m in [true, false] {
      let z = Buitenschoon.zin(mail: m)
      check(!z.isEmpty, "Buitenschoon.zin niet leeg (mail \(m))")
      check(z == Buitenschoon.zin(mail: m), "Buitenschoon.zin vast (mail \(m))")
    }
    check(Buitenschoon.zin(mail: true) != Buitenschoon.zin(mail: false), "Buitenschoon.zin: mail en tekst verschillen")

    // 5. SnelAntwoord.herken
    check(SnelAntwoord.herken("hi melow wat kan je allemaal voor me doen?") == .watKan, "snel: hi melow wat kan je…")
    check(SnelAntwoord.herken("Hey Melo, wat kan je allemaal?") == .watKan, "snel: Hey Melo, wat kan je allemaal?")
    check(SnelAntwoord.herken("hoi") == .groet, "snel: hoi")
    check(SnelAntwoord.herken("wat kan ik vanavond eten?") == nil, "snel: wat kan ik vanavond eten? niet")
    check(SnelAntwoord.herken("zet morgen om 9 tandarts in mijn agenda") == nil, "snel: agenda-opdracht niet")
    check(SnelAntwoord.herken("hoi, wat kan je allemaal? en zet ook morgen om 9 tandarts in mijn agenda graag") == nil, "snel: groet plus opdracht niet")

    print(fout == 0 ? "✓ nacontrole \(goed)/0" : "nacontrole \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

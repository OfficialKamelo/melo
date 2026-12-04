// Toets: elk antwoord blijft bij zijn eigen vraag (ronde 1, 8 nov; 7 nov: "Book a tabel…" kreeg een antwoord over de
// agenda). Zonder model: een nep-AI met vertraging, zodat volgorde, stoppen en late antwoorden te sturen zijn.
//   sh toets-beurt.sh
import Foundation

/// Nep-AI: wacht `duur` seconden (zonder op stoppen te letten, zoals een model dat nog even doorloopt) en geeft dan `antwoord`.
@MainActor final class NepAI: EigenAI {
  var antwoorden: [String: (String, Double)] = [:]
  func stroom(_ vraag: String, deel: @escaping @MainActor (String) -> Bool) async throws -> String {
    let sleutel = antwoorden.keys.first { vraag.hasPrefix($0) } ?? ""
    let (a, duur) = antwoorden[sleutel] ?? ("?", 0.05)
    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
      DispatchQueue.global().asyncAfter(deadline: .now() + duur) { c.resume() }
    }
    _ = deel(a)
    return a
  }
  func vergeet() {}
}

@main @MainActor struct ToetsBeurt {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)") }
  }
  static func wacht(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
  static func wachtTot(_ g: Gesprek, max: Double = 3) async { var n = 0.0; while g.bezig && n < max { await wacht(0.02); n += 0.02 } }

  static func main() async {
    // 1. Een nieuw verzoek dat met een bevestigend woord begint, is geen "ja" op de vorige planvraag.
    for t in ["yes", "ok", "doe maar", "ja, zet erin", "i confirm everything add the reminder", "ja graag", "prima, om 15:00",
              "ja, morgen om 9 uur", "yes please add it to my calendar", "Ja bitte, trag es ein", "klopt"] {
      kijk(Plannen.isBevestiging(t), "bevestiging: \(t)")
    }
    for t in ["Please book a table for two at Troef Amsterdam", "please book a tabel for two at troef amsterdam",
              "Graag een tafel voor twee bij Troef", "ok wat is het weer morgen", "ja maar hoe laat gaat de trein naar Utrecht",
              "sure, what's the capital of France", "Ja, en zoek ook een hotel in Barcelona", "Bitte buche einen Tisch für zwei"] {
      kijk(!Plannen.isBevestiging(t), "geen bevestiging: \(t)")
    }

    // 2. Een tweede vraag terwijl Melo nog schrijft, wordt niet gesteld (geen twee antwoorden door elkaar).
    let ai = NepAI()
    ai.antwoorden = ["Wat heb ik morgen": ("Morgen heb je de tandarts om 9:00.", 0.4), "Book a tabel": ("Ik zet een tafel bij Troef klaar.", 0.05)]
    let g = Gesprek(instructies: "", eigen: ai)
    kijk(g.stel("Wat heb ik morgen in mijn agenda?"), "eerste vraag gesteld")
    kijk(!g.stel("Book a tabel for two at troef amsterdam"), "tweede vraag geweigerd terwijl Melo schrijft")
    await wachtTot(g)
    kijk(g.berichten.count == 2, "twee berichten, niet drie of vier (\(g.berichten.count))")
    kijk(g.berichten.last?.tekst.contains("tandarts") == true, "antwoord hoort bij de agendavraag")
    kijk(g.stel("Book a tabel for two at troef amsterdam"), "daarna wel gesteld")
    await wachtTot(g)
    kijk(g.berichten.count == 4 && g.berichten[2].tekst.hasPrefix("Book a tabel") && g.berichten[3].tekst.contains("Troef")
         && !g.berichten[3].tekst.contains("tandarts"), "het tafelverzoek kreeg zijn eigen antwoord")
    kijk(g.berichten[1].tekst.contains("tandarts"), "het eerste antwoord bleef staan")

    // 3. Stoppen, dan een nieuwe vraag: het late antwoord op de gestopte vraag komt nergens terecht.
    let ai2 = NepAI()
    ai2.antwoorden = ["Plan mijn week": ("LAAT: je week zit vol.", 0.4), "Wat is 2+2": ("Vier.", 0.05)]
    let g2 = Gesprek(instructies: "", eigen: ai2)
    g2.stel("Plan mijn week")
    await wacht(0.1)
    g2.stop()
    kijk(g2.stel("Wat is 2+2"), "na stoppen een nieuwe vraag")
    await wacht(0.6)
    kijk(!g2.berichten.contains { $0.tekst.contains("LAAT") }, "laat antwoord van de gestopte vraag nergens")
    kijk(g2.berichten.last?.tekst == "Vier.", "nieuwe vraag houdt haar eigen antwoord")

    // 4. Een ander gesprek geopend terwijl Melo schreef: het antwoord komt niet in dat andere gesprek.
    let ai3 = NepAI()
    ai3.antwoorden = ["Schrijf een brief": ("LAAT: Beste huisbaas…", 0.3)]
    let g3 = Gesprek(instructies: "", eigen: ai3)
    g3.stel("Schrijf een brief aan mijn huisbaas")
    await wacht(0.05)
    g3.berichten = [MeloBericht(ik: true, tekst: "Oud gesprek: hoe laat is het?"), MeloBericht(ik: false, tekst: "Het is 14:00.")]
    await wacht(0.5)
    kijk(g3.berichten[1].tekst == "Het is 14:00.", "geopend gesprek onaangetast")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

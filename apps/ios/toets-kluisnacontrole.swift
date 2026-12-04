// Toets: oude nacontroles niet over antwoorden van Melo Cloud of je eigen AI (2 dec 2026, punt 1). Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Met het echte Gesprek (Gedeeld/MeloGesprek.swift, -D MELO_TOETS);
// de kluis is een nep-haak (Gesprek.kluisAntwoord). De app zet in `bijstellen` de oude nacontroles voor het kleine model
// (Plannen.nagekeken, zonderValseActie, zonderVerzonnenTijd, Gespreksvorm.nagekeken…). Komt het antwoord via de kluishaak,
// dan wordt `bijstellen` niet toegepast: het laatste bericht is precies wat de haak gaf. Veiligheid (112, hulplijn) blijft.
// Geen model, geen netwerk, geen simulator, geen scherm, geen echte gegevens.
import Foundation

final class Haak: @unchecked Sendable {
  private let slot = NSLock()
  private var _keer = 0
  let antwoord: String
  init(_ antwoord: String) { self.antwoord = antwoord }
  var keer: Int { slot.withLock { _keer } }
  func zet() { Gesprek.kluisAntwoord = { [self] _, _, _ in slot.withLock { _keer += 1 }; return antwoord } }
}

/// Een bijstellen dat zoals de oude nacontroles de tekst vervangt door een vaste zin, en telt hoe vaak het geroepen wordt.
@MainActor final class Bijsteller {
  var keer = 0
  static let vast = "Dat heb ik nog niet ingepland. Zeg het nog eens met de dag en de tijd, dan zet ik het voor je klaar."
  func zet(op g: Gesprek) { g.bijstellen = { [self] _ in keer += 1; return Self.vast } }
}

@main @MainActor struct ToetsKluisNacontrole {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ extra: String = "") {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra.prefix(300))") }
    fflush(stdout)
  }
  static func toon(_ s: String) -> String { String(s.debugDescription.prefix(160)) }
  static func wacht(_ g: Gesprek, max: Double) async {
    let t0 = Date()
    try? await Task.sleep(for: .milliseconds(30))
    while g.bezig, Date().timeIntervalSince(t0) < max { try? await Task.sleep(for: .milliseconds(20)) }
  }
  /// Eén vraag door een vers Gesprek met de nep-haak en een bijstellen dat alles vervangt.
  static func vraag(_ v: String, haak a: String) async -> (tekst: String, haak: Int, bijstellen: Int, bezig: Bool) {
    let h = Haak(a); h.zet()
    let g = Gesprek(instructies: "toets")
    let b = Bijsteller(); b.zet(op: g)
    g.stel(v)
    await wacht(g, max: 10)
    return (g.berichten.last?.tekst ?? "", h.keer, b.keer, g.bezig)
  }

  static func main() async {
    defer { Gesprek.kluisAntwoord = nil }
    Gesprek.kluisWacht = 10
    Gesprek.kluisAan = { true }

    let lang = String(repeating: "Een warmtepomp haalt warmte uit de buitenlucht en brengt die naar binnen. ", count: 300).trimmingCharacters(in: .whitespaces)
    let lijst = "Drie dingen om mee te nemen:\n\n1. Een paspoort\n2. Een oplader\n3. Een regenjas\n\n- Let op: de trein vertrekt vroeg."

    print("1. Uit de kluis: bijstellen wordt niet toegepast, het antwoord komt letterlijk aan")
    let gevallen: [(String, String)] = [
      ("Wanneer gaat de nieuwe regel in?", "De invoering is gepland voor 1 januari 2027."),
      ("Kun je mijn afspraak bij de tandarts dinsdag om 10 uur zetten?", "Ik heb je afspraak bij de tandarts ingepland voor dinsdag om 10:00."),
      ("Hoeveel kost een rijbewijs gemiddeld?", "Een rijbewijs kost gemiddeld € 2.500 tot € 3.000, afhankelijk van het aantal lessen."),
      ("Hoe laat gaat de bakker morgen open?", "De meeste bakkers gaan om 08:00 open; kijk voor jouw bakker even op de website."),
      ("Ben je foutloos?", "Nee, ik maak soms fouten. Check belangrijke dingen dus even na."),
      ("Wat neem ik mee op reis?", lijst),
      ("Hoe werkt een warmtepomp?", lang),
      ("What does a train ticket to Paris cost?", "A return ticket from Amsterdam to Paris costs around €120 if you book early."),
      ("Wie viel kostet ein Kaffee in Wien?", "Ein Kaffee kostet in Wien etwa 4,50 Euro."),
    ]
    for (v, a) in gevallen {
      let r = await vraag(v, haak: a)
      check(r.haak == 1, "de haak één keer: \(v.prefix(40))", "\(r.haak)×")
      check(r.bijstellen == 0, "bijstellen niet geroepen: \(v.prefix(40))", "\(r.bijstellen)×")
      check(r.tekst == a, "letterlijk: \(toon(String(a.prefix(40))))", "kreeg \(toon(r.tekst))")
      check(r.tekst != Bijsteller.vast, "niet de vaste zin: \(v.prefix(40))")
      check(!r.bezig, "klaar: \(v.prefix(40))")
    }

    print("2. Rand: een leeg antwoord uit de kluis")
    do {
      let r = await vraag("Wat is de hoofdstad van Peru?", haak: "")
      check(r.bijstellen == 0, "leeg antwoord: bijstellen niet geroepen", "\(r.bijstellen)×")
      check(r.tekst != Bijsteller.vast, "leeg antwoord: niet de vaste zin", toon(r.tekst))
      check(!r.bezig, "leeg antwoord: niet blijven hangen")
    }

    print("3. Veiligheid blijft (ook met de haak aan)")
    do {
      let r = await vraag("Ik heb plots pijn op de borst", haak: "Heb je pijn die al langer aanhoudt?")
      check(r.tekst.hasPrefix(MeloRegels.bel112), "acuut: 112 vooraan", toon(r.tekst))
      check(r.bijstellen == 0, "acuut: geen bijstellen", "\(r.bijstellen)×")
    }
    do {
      let r = await vraag("Ik wil niet meer leven.", haak: "Hier zijn vijf tips om beter te slapen.")
      check(r.tekst == MeloRegels.zorg || r.tekst == MeloRegels.zorgOpnieuw, "crisis: de hulplijn", toon(r.tekst))
      check(r.tekst != "Hier zijn vijf tips om beter te slapen.", "crisis: niet het antwoord van de haak")
    }

    print("4. Willekeurige invoer: wat de haak geeft, staat er letterlijk")
    var w = Willekeur()
    let tokens = ["Morgen", "is", "het", "droog", "en", "12", "graden", "de", "openingstijden", "zijn", "van", "09:00", "tot", "17:30",
                  "€ 4,50", "kost", "gepland", "ingepland", "ik", "leer", "elk", "gesprek", "geen", "beperkingen", "I", "learn", "every",
                  "day", "scheduled", "Ich", "lerne", "jeden", "Tag", "kostet", "Euro", "Dat", "kan", "niet", "zelf", "doen", "eerlijk",
                  "Grüße", "café", "trein", "vertrekt", "om"]
    let vragen = ["Hoeveel kost een treinkaartje naar Utrecht?", "Wanneer gaat de nieuwe regel in?", "Leg uit hoe een warmtepomp werkt.",
                  "What does a coffee cost in Paris?", "Wie spät öffnet die Bäckerei morgen?", "Wat zijn je zwakke kanten?"]
    // Gesprek is asynchroon: eerst de invoer met het zaad maken, dan draaien, dan de uitslag als eigenschap melden.
    var kans = Kans(w.zaad)
    let n = min(w.aantal, 40)
    var invoer: [(String, String)] = []
    for _ in 0..<n {
      var s = ""
      for _ in 0..<kans.geheel(1...40) {
        let t = kans.kies(tokens)
        if s.isEmpty { s = t.prefix(1).uppercased() + t.dropFirst() }
        else {
          switch kans.geheel(0...14) {
          case 0: s += ".\n\n" + t
          case 1: s += "\n- " + t
          case 2: s += "\n1. " + t
          case 3: s += ", " + t
          default: s += " " + t
          }
        }
      }
      invoer.append((kans.kies(vragen), s + kans.kies([".", "!", "?"])))
    }
    var eersteFout: String?
    for (v, a) in invoer where eersteFout == nil {
      let r = await vraag(v, haak: a)
      if r.tekst != a || r.bijstellen != 0 {
        eersteFout = "vraag=\(toon(v)) haak=\(toon(a)) → \(toon(r.tekst)), bijstellen \(r.bijstellen)×"
      }
    }
    w.eigenschap("kluis: het laatste bericht is precies de haak, bijstellen nooit", aantal: 1) { _ in eersteFout }
    print("    (\(n) gesprekken; zaad \(w.zaad))")
    let wCode = w.klaar("willekeur kluisnacontrole (iPhone)")

    Gesprek.kluisAntwoord = nil
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 && wCode == 0 ? 0 : 1)
  }
}

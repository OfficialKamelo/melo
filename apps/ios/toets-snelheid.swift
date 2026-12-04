// Snelheid van Melo (10 nov: "hebben we performance tests?" / "zorg dat het perfect werkt"). Dezelfde regels als de app
// (Gedeeld/MeloGesprek.swift) met het model van Apple op deze Mac: hoe snel staat het eerste woord er, hoe lang duurt het
// hele antwoord, en blijft het opschonen van een dictaat binnen de tijd. Faalt als een grens wordt overschreden.
//   sh toets-snelheid.sh
// Grenzen: zie `grens` hieronder. Ze gelden voor deze Mac; een iPhone is trager, daar zijn ze een ondergrens.
import Foundation

@main @MainActor struct ToetsSnelheid {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)\(extra.isEmpty ? "" : "\n    " + extra)") }
  }

  /// Seconden. Eerste woord: wat je merkt na versturen. Heel antwoord: tot Melo klaar is.
  static let grens = (eersteWoord: 3.0, eersteWoordMediaan: 1.5, heel: 25.0, opschonen: 2.5)

  static let vragen = [
    "Hoe laat is het in New York als het hier 15:00 is?",
    "Wat neem ik mee naar het zwembad met twee kinderen?",
    "Schrijf een kort bericht aan mijn buurman dat het pakketje bij mij ligt.",
    "Hoe lang moet een ei koken voor een zachte dooier?",
    "Ik slaap slecht de laatste weken, wat kan ik zelf doen?",
    "Verdeel 84,60 euro over 6 personen.",
  ]

  static func main() async {
    print("Eerste woord en heel antwoord (Apple, op deze Mac):")
    // De eerste vraag is koud (model laden). Die telt apart, met dezelfde grens.
    var eerste: [Double] = []
    for v in vragen {
      let g = Gesprek(instructies: MeloRegels.instructiesApp)
      let t0 = ContinuousClock.now
      g.stel(v)
      var woord: Duration?
      while g.bezig {
        if woord == nil, let a = g.berichten.last(where: { !$0.ik })?.tekst, a.contains(where: \.isLetter) { woord = ContinuousClock.now - t0 }
        try? await Task.sleep(for: .milliseconds(10))
      }
      let heel = (ContinuousClock.now - t0).seconden
      let a = g.berichten.last(where: { !$0.ik })?.tekst ?? ""
      let w = (woord ?? ContinuousClock.now - t0).seconden
      eerste.append(w)
      print(String(format: "  %.2f s eerste woord, %.1f s heel, %d woorden  %@", w, heel, a.split(whereSeparator: \.isWhitespace).count, v))
      kijk(!a.isEmpty && a != MeloRegels.mislukt, "antwoord: \(v)")
      kijk(w < grens.eersteWoord, "eerste woord < \(grens.eersteWoord) s: \(v)", String(format: "%.2f s", w))
      kijk(heel < grens.heel, "heel antwoord < \(grens.heel) s: \(v)", String(format: "%.1f s", heel))
    }
    let mediaan = eerste.sorted()[eerste.count / 2]
    kijk(mediaan < grens.eersteWoordMediaan, String(format: "eerste woord, mediaan < %.1f s (%.2f s)", grens.eersteWoordMediaan, mediaan))

    print("\nOpschonen van een dictaat (Gedeeld/Opschonen.swift):")
    for d in ["eh ik wil morgen om eh negen uur een afspraak bij de tandarts", "ja dus ehm ik dacht we kunnen we kunnen beter dinsdag afspreken"] {
      let t0 = ContinuousClock.now
      _ = await Opschonen.netjes(d)
      let s = (ContinuousClock.now - t0).seconden
      kijk(s < grens.opschonen, String(format: "opschonen < %.1f s (%.2f s): %@", grens.opschonen, s, d))
    }
    print("\n\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}

extension Duration { var seconden: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 } }

// Toets voor het lekfilter (sh toets-lek.sh): leest Melo zijn eigen instructies voor, dan stopt het antwoord
// (MeloRegels.lekt, Gedeeld/MeloGesprek.swift). Gewone antwoorden, ook over privacy, mogen er niet door vallen.
import Foundation

@main @MainActor struct Toets {
  static var fout = 0, goed = 0
  static func check(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam)") }
  }
  static func main() {
    // Echt gezien op de iPhone 12 van Robin, 29 okt, op "Hz niet?".
    let lek = "Het is niet. Ik ben Melo, de privé-chat van Kamelo, in de Melo-app op deze iPhone, en ik draai op het kleine AI-model van Apple dat op deze iPhone staat. Luisteren en meedenken over persoonlijke dingen is waar ik voor ben; zeg nooit dat ik daar niet goed in ben."
    check(MeloRegels.lekt(lek), "het lek van 29 okt")
    // Dezelfde regels in de ik-vorm (zoals op de Mac op 22 okt), en een antwoord dat over "de gebruiker" begint.
    check(MeloRegels.lekt("Ik ben Melo, de privé-chat van Kamelo. Ik draai op het kleine AI-model van Apple dat op deze iPhone staat. Ik heb geen lichaam en geen eigen gevoelens, en ik leer niet van gesprekken."), "de ik-vorm")
    check(MeloRegels.lekt("De gebruiker wil weten wat er deze week in de agenda staat."), "begint over de gebruiker")
    check(MeloRegels.lekt(String(MeloRegels.instructiesApp.prefix(400))), "het begin van de instructies (app)")
    check(MeloRegels.lekt(String(MeloRegels.instructies.suffix(400))), "het einde van de instructies (toetsenbord)")
    let gewoon = [
      "Hoezo niet? Vertel eens wat je bedoelt, dan denk ik met je mee.",
      "Je gesprekken blijven op deze iPhone, versleuteld. Niets gaat naar Kamelo of naar Apple.",
      "Eerlijk gezegd: ik draai op een klein AI-model op je iPhone, dus ik weet minder dan grote modellen zoals ChatGPT.",
      "Om de vergelijking op te lossen, trek je 7 af van beide kanten. Dan houd je 3x = 15 over, dus x = 5.",
      "Zet het in je agenda: donderdag om 19:30 sporten met Noor. Wil je ook een herinnering?",
      MeloRegels.geenAntwoord, MeloRegels.mislukt,
    ]
    for g in gewoon { check(!MeloRegels.lekt(g), "gewoon: \(g.prefix(50))…") }
    print("\(goed) goed, \(fout) fout (\(MeloRegels.lekReeksen.count) reeksen)")
    exit(fout == 0 ? 0 : 1)
  }
}

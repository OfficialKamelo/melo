// Toetst welke stem voorleest (Stem.bron, 11 nov; "gebruik die beter stemmen als standaard"). Zonder stem.
//   sh toets-stemkeuze.sh
import Foundation

@main struct ToetsStemkeuze {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)") } }
  static func main() {
    typealias K = Stem.Kandidaat
    let premium = K(id: "nl.premium.Claire", taal: "nl-NL", kwaliteit: 3)
    let verbeterd = K(id: "nl.enhanced.Xander", taal: "nl-NL", kwaliteit: 2)
    let compact = K(id: "nl.compact.Xander", taal: "nl-NL", kwaliteit: 1)
    let siri = K(id: "nl.siri", taal: "nl-NL", kwaliteit: 3, persoonlijk: true)
    let gek = K(id: "nl.gek", taal: "nl-NL", kwaliteit: 3, gek: true)
    // De beste stem van Apple per toestel, zoals Stem.kies hem vindt (nooit persoonlijk of gek).
    func beste(_ k: [K]) -> Int? { Stem.kies(k, taal: "nl")?.kwaliteit }

    // Automatisch (keuze nil)
    kijk(Stem.bron(keuze: nil, besteApple: beste([premium, compact]), model: true, taalKan: true) == .apple, "Automatisch: Premium van Apple gaat vóór Supertonic")
    kijk(Stem.bron(keuze: nil, besteApple: beste([verbeterd, compact]), model: true, taalKan: true) == .apple, "Automatisch: Verbeterd van Apple gaat vóór Supertonic")
    kijk(Stem.bron(keuze: nil, besteApple: beste([compact]), model: true, taalKan: true) == .supertonic("M5"), "Automatisch: alleen compact, Supertonic opgehaald: M5")
    kijk(Stem.bron(keuze: nil, besteApple: beste([compact]), model: false, taalKan: true) == .apple, "Automatisch: alleen compact, geen Supertonic: compact van Apple")
    kijk(Stem.bron(keuze: nil, besteApple: beste([compact]), model: true, taalKan: false) == .apple, "Automatisch: taal die Supertonic niet kent: Apple")
    kijk(Stem.bron(keuze: nil, besteApple: nil, model: true, taalKan: true) == .supertonic("M5"), "Automatisch: geen stem van Apple, wel Supertonic: M5")
    kijk(beste([siri, gek, compact]) == 1, "Siri/Persoonlijke stem en gekke stemmen tellen niet als betere stem")
    kijk(Stem.bron(keuze: nil, besteApple: beste([siri, gek, compact]), model: true, taalKan: true) == .supertonic("M5"), "Automatisch: alleen Siri/gek/compact: Supertonic, niet de Siri-stem")
    // Jouw eigen keuze gaat altijd voor
    kijk(Stem.bron(keuze: "F3", besteApple: 3, model: true, taalKan: true) == .supertonic("F3"), "Eigen keuze F3 gaat vóór Premium van Apple")
    kijk(Stem.bron(keuze: "M5", besteApple: 3, model: true, taalKan: true) == .supertonic("M5"), "Eigen keuze M5 gaat vóór Premium van Apple")
    kijk(Stem.bron(keuze: "uit", besteApple: 1, model: true, taalKan: true) == .apple, "Eigen keuze: een stem van Apple, ook als die compact is")
    kijk(Stem.bron(keuze: "F3", besteApple: 1, model: false, taalKan: true) == .apple, "Eigen keuze F3 maar model weg: terug naar Apple")
    kijk(Stem.bron(keuze: "F3", besteApple: 1, model: true, taalKan: false) == .apple, "Eigen keuze F3, taal die Supertonic niet kent: Apple")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

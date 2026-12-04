// Toets Kluis-melding (30 nov 2026): de melding bij het openen van Melo als iets niet open kon.
// - naamVoor: elk bestand een eigen naam (over-jou, geschiedenis, buitengeheugen, wa-*), onbekend → "een deel van je gegevens".
// - melding: elke naam één keer (twee wa-*.kamelo → één keer "wat Melo voor WhatsApp bijhoudt"), geenSleutel en kapot apart.
// - alleenGeenSleutel: alleen waar als opSlot niet leeg is, alles .geenSleutel is en de apart-vlag niet staat.
// Geschreven door een aparte toetsschrijver (docs/testen/TOETS-EERST.md). De vlag staat in de UserDefaults van dit
// toetsprogramma (niet die van Melo) en wordt na afloop weggehaald.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
func tel(_ hooiberg: String, _ naald: String) -> Int { hooiberg.components(separatedBy: naald).count - 1 }

struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
  mutating func tot(_ n: Int) -> Int { Int(volgende() % UInt64(n)) }
  mutating func kies<T>(_ a: [T]) -> T { a[tot(a.count)] }
}

@main struct ToetsKluismelding {
  static func zet(_ o: [String: Kluis.Reden], apart: Bool = false) {
    Kluis.opSlot = o
    if apart { UserDefaults.standard.set(true, forKey: Kluis.apartNaam) } else { UserDefaults.standard.removeObject(forKey: Kluis.apartNaam) }
  }

  static func main() {
    defer { UserDefaults.standard.removeObject(forKey: Kluis.apartNaam) }
    // naamVoor
    let namen: [(String, String)] = [("gesprekken.kamelo", "je gesprekken"), ("mappen.kamelo", "je mappen"), ("taken.kamelo", "je taken"),
      ("over-jou.kamelo", "Over jou"), ("geschiedenis.kamelo", "wat je goedkeurde"), ("buitengeheugen.kamelo", "wat Melo van buiten onthoudt"),
      ("wa-gesprekken.kamelo", "wat Melo voor WhatsApp bijhoudt"), ("wa-contacten.kamelo", "wat Melo voor WhatsApp bijhoudt"), ("iets.kamelo", "een deel van je gegevens")]
    for (b, n) in namen { check(Kluis.naamVoor(b) == n, "naamVoor(\(b)) = '\(n)' (\(Kluis.naamVoor(b)))") }
    let eigen = ["gesprekken.kamelo", "mappen.kamelo", "taken.kamelo", "over-jou.kamelo", "geschiedenis.kamelo", "buitengeheugen.kamelo", "wa-x.kamelo"].map(Kluis.naamVoor)
    check(Set(eigen).count == eigen.count, "naamVoor: zeven soorten bestanden, zeven verschillende namen")
    check(!eigen.contains("een deel van je gegevens"), "naamVoor: over-jou, geschiedenis en buitengeheugen vallen niet in 'een deel van je gegevens'")

    // melding: niets aan de hand
    zet([:]); check(Kluis.melding == nil, "melding: niets op slot → nil")
    check(!Kluis.alleenGeenSleutel, "alleenGeenSleutel: opSlot leeg → onwaar")
    // twee WhatsApp-bestanden → één keer
    zet(["wa-gesprekken.kamelo": .geenSleutel, "wa-contacten.kamelo": .geenSleutel])
    let m1 = Kluis.melding ?? ""
    check(tel(m1, "wat Melo voor WhatsApp bijhoudt") == 1, "melding: twee wa-*.kamelo → één keer 'wat Melo voor WhatsApp bijhoudt' (\(m1))")
    check(!m1.contains(" en wat Melo voor WhatsApp"), "melding: geen 'X en X'")
    check(Kluis.alleenGeenSleutel, "alleenGeenSleutel: alleen geenSleutel → waar")
    // drie verschillende → elk één keer, met "en"
    zet(["over-jou.kamelo": .geenSleutel, "geschiedenis.kamelo": .geenSleutel, "buitengeheugen.kamelo": .geenSleutel, "wa-a.kamelo": .geenSleutel, "wa-b.kamelo": .geenSleutel])
    let m2 = Kluis.melding ?? ""
    for n in ["Over jou", "wat je goedkeurde", "wat Melo van buiten onthoudt", "wat Melo voor WhatsApp bijhoudt"] { check(tel(m2, n) == 1, "melding: '\(n)' precies één keer (\(m2))") }
    check(!m2.contains("een deel van je gegevens"), "melding: geen 'een deel van je gegevens' als elk bestand een naam heeft")
    check(m2.hasPrefix("Melo kon ") && m2.contains("nu niet openen"), "melding: geenSleutel-zin ('nu niet openen')")
    check(!m2.contains("niet lezen"), "melding: zonder kapot geen kapot-zin")
    // twee onbekende bestanden → "een deel van je gegevens" één keer
    zet(["a.kamelo": .geenSleutel, "b.kamelo": .geenSleutel])
    check(tel(Kluis.melding ?? "", "een deel van je gegevens") == 1, "melding: twee onbekende bestanden → 'een deel van je gegevens' één keer")
    // gemengd: geenSleutel en kapot elk een eigen zin; alleenGeenSleutel onwaar
    zet(["over-jou.kamelo": .geenSleutel, "gesprekken.kamelo": .kapot, "wa-a.kamelo": .kapot, "wa-b.kamelo": .kapot])
    let m3 = Kluis.melding ?? ""
    check(m3.contains("nu niet openen") && m3.contains("niet lezen"), "melding: geenSleutel en kapot elk een zin (\(m3))")
    check(tel(m3, "wat Melo voor WhatsApp bijhoudt") == 1 && tel(m3, "Over jou") == 1 && tel(m3, "je gesprekken") == 1, "melding gemengd: elke naam één keer")
    check(!Kluis.alleenGeenSleutel, "alleenGeenSleutel: met een kapot bestand → onwaar")
    // apart-vlag
    zet(["over-jou.kamelo": .geenSleutel], apart: true)
    check(!Kluis.alleenGeenSleutel, "alleenGeenSleutel: apart-vlag staat → onwaar")
    check((Kluis.melding ?? "").contains("onleesbaar"), "melding: apart-vlag → zin over 'onleesbaar'")
    zet([:], apart: true)
    check(!Kluis.alleenGeenSleutel, "alleenGeenSleutel: alleen de apart-vlag, opSlot leeg → onwaar")
    check(Kluis.melding != nil && !(Kluis.melding ?? "").contains("nu niet openen"), "melding: alleen apart-vlag → alleen de onleesbaar-zin")
    zet(["x.kamelo": .kapot])
    check(!Kluis.alleenGeenSleutel, "alleenGeenSleutel: alleen kapot → onwaar")

    // Willekeurig: 3000 keer een mengsel; de regels blijven.
    var r = Zaadreeks(s: 1130)
    let bestanden = ["gesprekken.kamelo", "mappen.kamelo", "taken.kamelo", "over-jou.kamelo", "geschiedenis.kamelo", "buitengeheugen.kamelo",
                     "wa-1.kamelo", "wa-2.kamelo", "wa-3.kamelo", "iets.kamelo", "anders.kamelo"]
    var schendingen: [String] = []
    for _ in 0..<3000 {
      var o: [String: Kluis.Reden] = [:]
      for _ in 0..<r.tot(7) { o[r.kies(bestanden)] = r.kies([.geenSleutel, .kapot]) }
      let apart = r.tot(4) == 0
      zet(o, apart: apart)
      let verwacht = !o.isEmpty && o.values.allSatisfy { $0 == .geenSleutel } && !apart
      if Kluis.alleenGeenSleutel != verwacht { schendingen.append("alleenGeenSleutel \(o) apart \(apart)") }
      let m = Kluis.melding
      if (m == nil) != (o.isEmpty && !apart) { schendingen.append("melding nil bij \(o) apart \(apart)") }
      for zin in (m ?? "").components(separatedBy: "\n\n") {
        for n in Set(bestanden.map(Kluis.naamVoor)) where tel(zin, n) > 1 { schendingen.append("'\(n)' \(tel(zin, n))× in: \(zin)") }
      }
      for b in o.keys where !(m ?? "").contains(Kluis.naamVoor(b)) { schendingen.append("\(b) ontbreekt in de melding") }
    }
    check(schendingen.isEmpty, "willekeurig: 3000 mengsels binnen de regels (\(schendingen.count), bv. \(schendingen.prefix(2)))")
    zet([:])
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

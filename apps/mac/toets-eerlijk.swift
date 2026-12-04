// Toets Eerlijk (30 nov 2026): wat Melo over zichzelf zegt klopt voor Melo Cloud (Melo.swift Chat.kluisOverMelo, AltijdKluis.swift).
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md), zonder de app-code aan te passen.
// - kluisOverMelo(.wie/.zwak/.sterk/.leren): geen "Apple", "op je Mac staat", "kan niets opzoeken", "verlaat je Mac niet";
//   wel de modelnaam (AltijdKluis.modelNaam). .vergelijk en .vorig → nil.
// - AltijdKluis.privacy en AltijdKluis.eerlijk(Chat.watIkKan) zonder "Alles blijft op deze Mac".
// - vraagtBenchmark/vraagtWeb staan sinds 30 nov in toets-kluisvragen.sh (Mac en iPhone samen).
// Draait in nl (L geeft nl, zie Talen.swift) en met -AppleLanguages (en) voor Engels; elke modelkeuze uit Denkplek één keer.
// Compileren: toets-eerlijk.sh (de gedeelde lijst uit toets-lijst.sh + Denkplek.swift, DenkplekMelder.swift, EigenServer.swift).
import Foundation

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static var grens: [String] = []
  @MainActor static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }

  static let verboden = ["Apple", "op je Mac staat", "on your Mac", "kan niets opzoeken", "can't look anything up", "can’t look anything up",
                         "verlaat je Mac niet", "never leaves your Mac", "doesn't leave your Mac", "doesn’t leave your Mac",
                         "Alles blijft op deze Mac", "Everything stays on this Mac"]

  @MainActor static func overMelo(_ label: String) {
    let m = AltijdKluis.modelNaam
    check(!m.isEmpty, "\(label): modelNaam is leeg")
    let gevallen: [(Chat.OverMelo, String)] = [(.wie, "wie"), (.zwak, "zwak"), (.sterk, "sterk"), (.leren, "leren")]
    for (o, n) in gevallen {
      guard let t = Chat.kluisOverMelo(o) else { check(false, "\(label): kluisOverMelo(.\(n)) gaf nil"); continue }
      for v in verboden { check(!t.contains(v), "\(label): kluisOverMelo(.\(n)) bevat \"\(v)\": \(t)") }
      check(t.contains(m), "\(label): kluisOverMelo(.\(n)) noemt de modelnaam \"\(m)\" niet: \(t)")
      check(t.contains("Tinfoil"), "\(label): kluisOverMelo(.\(n)) zegt niet dat het via Tinfoil gaat")
    }
    check(Chat.kluisOverMelo(.vergelijk) == nil, "\(label): kluisOverMelo(.vergelijk) hoort nil")
    check(Chat.kluisOverMelo(.vorig) == nil, "\(label): kluisOverMelo(.vorig) hoort nil")

    let p = AltijdKluis.privacy
    for v in verboden where v != "Apple" { check(!p.contains(v), "\(label): AltijdKluis.privacy bevat \"\(v)\"") }
    check(p.contains(m), "\(label): AltijdKluis.privacy noemt de modelnaam niet")

    let e = AltijdKluis.eerlijk(Chat.watIkKan)
    check(!e.contains("Alles blijft op deze Mac") && !e.contains("Everything stays on this Mac"), "\(label): eerlijk(watIkKan) bevat nog 'Alles blijft op deze Mac': \(e)")
    check(e.contains("Tinfoil"), "\(label): eerlijk(watIkKan) zegt niet dat vragen naar Tinfoil gaan")
    if e.contains("op deze Mac") || e.contains("on this Mac") {
      grens.append("\(label): eerlijk(watIkKan) zegt nog 'dan maak ik dat bestand op deze Mac' (klopt: het bestand wordt hier gemaakt), en belooft 'plaatjes maken' en 'afbeeldingen lezen' zonder te zeggen dat dat nu via de kluis gaat")
    }
    // eerlijk() moet ook werken op de Engelse en iPhone-zinnen.
    for z in ["Alles blijft op deze Mac.", "Everything stays on this Mac.", "Alles blijft op deze iPhone.", "Everything stays on this iPhone."] {
      let u = AltijdKluis.eerlijk("Begin. " + z)
      check(!u.contains(z), "\(label): eerlijk() vervangt \"\(z)\" niet")
    }
    let zonderPunt = AltijdKluis.eerlijk("Alles blijft op deze Mac")
    if zonderPunt.contains("Alles blijft op deze Mac") { grens.append("eerlijk(): zonder punt erachter ('Alles blijft op deze Mac') blijft de zin staan; het vervangt alleen de zin mét punt") }
  }

  @MainActor static func main() {
    let taal = Locale.preferredLanguages.first ?? "?"
    let d = UserDefaults.standard
    let oud = (d.string(forKey: DenkplekKeuze.sleutel), d.string(forKey: DenkplekKeuze.modelSleutel))
    // Elke modelkeuze één keer (de echte modelnamen uit KluisModel.alle).
    var keuzes: [(String, String?)] = KluisModel.alle.map { ("kluis", $0.id) } + [("eigenTinfoil", KluisModel.alle.first?.id)]
    keuzes.insert((oud.0 ?? "kluis", oud.1), at: 0)
    for (s, m) in keuzes {
      d.set(s, forKey: DenkplekKeuze.sleutel); if let m { d.set(m, forKey: DenkplekKeuze.modelSleutel) }
      overMelo("[\(taal)] \(s)/\(m ?? "-") (\(AltijdKluis.modelNaam))")
    }
    // Terug zoals het was.
    d.set(oud.0, forKey: DenkplekKeuze.sleutel); d.set(oud.1, forKey: DenkplekKeuze.modelSleutel)
    if !grens.isEmpty { print("\n⚠ grensgevallen (vastgelegd zoals het nu werkt):"); for g in Set(grens).sorted() { print("  - \(g)") } }
    print("\nEerlijk [\(taal)]: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

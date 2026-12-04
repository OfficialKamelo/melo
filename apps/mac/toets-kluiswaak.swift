// Toets punt 4 (2 dec 2026): de waakhond zegt nooit "de AI op deze Mac gaf geen antwoord" als het antwoord uit Melo Cloud of
// je eigen AI moest komen. Aparte toetsschrijver (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht.
// Gebouwd met de echte Chat (Melo.swift en de rest via toets-lijst.sh), -D TOETS. Geen model, geen netwerk, geen venster,
// geen echte gegevens. De keuze in UserDefaults (DenkplekKeuze.sleutel) wordt bewaard en aan het eind teruggezet.
// Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>. Draai met -AppleLanguages "(nl)" en "(en)".
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

/// De oude zin, letterlijk overgenomen uit de opdracht (niet uit de app gelezen).
let oudNl = "De AI op deze Mac gaf geen antwoord (je Mac is misschien erg druk). Probeer het opnieuw."
let oudEn = "The AI on this Mac didn’t answer (your Mac may be very busy). Please try again."

/// Eigen weergave van de keuze, los van de app.
enum Soort: CaseIterable { case cloud, eigenTinfoil, eigenServer, toestel }

@MainActor func zet(_ s: Soort, model: String = "m", poort: Int = 11434) {
  switch s {
  case .cloud: DenkplekKeuze.huidig = .meloKluis(model: model)
  case .eigenTinfoil: DenkplekKeuze.huidig = .eigenTinfoil(model: model)
  case .eigenServer: DenkplekKeuze.huidig = .eigenServer(adres: URL(string: "http://127.0.0.1:\(poort)")!, model: model)
  case .toestel: DenkplekKeuze.huidig = .toestel
  }
}
/// Klopt wat de app nu leest met wat ik zette? (Anders toetst de rest niets.)
@MainActor func leestTerug(_ s: Soort) -> Bool {
  switch (s, DenkplekKeuze.huidig) {
  case (.cloud, .meloKluis), (.eigenTinfoil, .eigenTinfoil), (.eigenServer, .eigenServer), (.toestel, .toestel): true
  default: false
  }
}
/// Mijn eigen verwachting uit de opdracht: welke zin hoort erbij.
@MainActor func verwacht(_ s: Soort, toets: Bool, en: Bool) -> String {
  guard toets, s != .toestel else { return en ? oudEn : oudNl }
  return s == .eigenServer ? EigenServer.Fout.geenAntwoord.zin : AltijdKluis.zin(KluisWeigering.traag)
}
func noemtMac(_ t: String) -> Bool {
  let k = t.lowercased(); return k.contains("deze mac") || k.contains("this mac") || k.contains("je mac") || k.contains("your mac")
}

@main struct ToetsKluiswaak {
  @MainActor static func main() async {
    let d = UserDefaults.standard
    let oud = [DenkplekKeuze.sleutel, DenkplekKeuze.modelSleutel, DenkplekKeuze.serverSleutel].map { ($0, d.object(forKey: $0)) }
    func herstel() { for (k, v) in oud { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } }; AltijdKluis.toets = false }
    let en = (Locale.preferredLanguages.first ?? "nl").lowercased().hasPrefix("en")
    print("Taal: \(en ? "en" : "nl")")

    print("\nPunt 4: de zin bij een vastgelopen antwoord")
    // Positief: Melo Cloud en eigen Tinfoil-sleutel → de zin van de kluis (traag).
    AltijdKluis.toets = true
    for s in [Soort.cloud, .eigenTinfoil] {
      zet(s)
      kijk(leestTerug(s) && AltijdKluis.aan, "\(s): AltijdKluis.aan (opzet klopt)")
      kijk(Chat.vastZin == AltijdKluis.zin(KluisWeigering.traag), "\(s): vastZin = de zin van de kluis (traag)", Chat.vastZin.debugDescription)
      kijk(!noemtMac(Chat.vastZin), "\(s): geen \"deze Mac\"/\"this Mac\"", Chat.vastZin.debugDescription)
      kijk(Chat.vastZin != oudNl && Chat.vastZin != oudEn, "\(s): niet de oude zin")
    }
    // Eigen server → de zin van EigenServer.
    zet(.eigenServer, model: "llama-proef")
    kijk(leestTerug(.eigenServer) && AltijdKluis.aan, "eigen server: AltijdKluis.aan (opzet klopt)")
    kijk(Chat.vastZin == EigenServer.Fout.geenAntwoord.zin, "eigen server: vastZin = EigenServer.Fout.geenAntwoord.zin", Chat.vastZin.debugDescription)
    kijk(Chat.vastZin != AltijdKluis.zin(KluisWeigering.traag), "eigen server: niet de zin van de kluis")
    kijk(!noemtMac(Chat.vastZin), "eigen server: geen \"deze Mac\"", Chat.vastZin.debugDescription)
    // Negatief: op dit toestel gekozen → de oude zin, letterlijk.
    zet(.toestel)
    kijk(leestTerug(.toestel) && !AltijdKluis.aan, "toestel: AltijdKluis uit (opzet klopt)")
    kijk(Chat.vastZin == (en ? oudEn : oudNl), "toestel: de oude zin, ongewijzigd", Chat.vastZin.debugDescription)
    // Negatief: toets uit (losse toets zonder app-bundel) → oude zin, ook met Melo Cloud gekozen.
    AltijdKluis.toets = false
    zet(.cloud)
    kijk(!AltijdKluis.aan, "toets uit: AltijdKluis uit (opzet klopt)")
    kijk(Chat.vastZin == (en ? oudEn : oudNl), "toets uit + Melo Cloud: de oude zin", Chat.vastZin.debugDescription)

    print("\nRandgevallen")
    AltijdKluis.toets = true
    // Wisselen heen en terug: vastZin wordt telkens opnieuw berekend (geen vaste `let` die de eerste stand onthoudt).
    zet(.toestel); let a = Chat.vastZin
    zet(.cloud); let b = Chat.vastZin
    zet(.toestel); let c = Chat.vastZin
    kijk(a == c && a != b, "toestel → Cloud → toestel: de zin volgt de keuze", "\(a.debugDescription) / \(b.debugDescription)")
    // Niets bewaard (nieuwe gebruiker): de standaard is Melo Cloud → de zin van de kluis.
    for k in [DenkplekKeuze.sleutel, DenkplekKeuze.modelSleutel, DenkplekKeuze.serverSleutel] { d.removeObject(forKey: k) }
    kijk(Chat.vastZin == AltijdKluis.zin(KluisWeigering.traag), "niets bewaard (standaard Melo Cloud): zin van de kluis", Chat.vastZin.debugDescription)
    // Onzin bewaard: nooit minder privé, dus ook Melo Cloud.
    d.set("iets-onbekends", forKey: DenkplekKeuze.sleutel)
    kijk(Chat.vastZin == AltijdKluis.zin(KluisWeigering.traag), "onbekende keuze bewaard: zin van de kluis")
    // Eigen server zonder model (half): de app valt terug op Melo Cloud → zin van de kluis, niet die van de server.
    d.set("eigenServer", forKey: DenkplekKeuze.sleutel); d.set("", forKey: DenkplekKeuze.modelSleutel); d.set("http://127.0.0.1:1234", forKey: DenkplekKeuze.serverSleutel)
    kijk(Chat.vastZin == AltijdKluis.zin(KluisWeigering.traag), "eigen server zonder model: zin van de kluis")
    // Een heel lange modelnaam bij eigen Tinfoil verandert niets aan de zin.
    zet(.eigenTinfoil, model: String(repeating: "x", count: 5000))
    kijk(Chat.vastZin == AltijdKluis.zin(KluisWeigering.traag), "eigen Tinfoil met heel lange modelnaam: zin van de kluis")
    // Taal: de zin staat in de taal van Melo (nl of en), niet in de andere.
    zet(.cloud)
    let z = Chat.vastZin.lowercased()
    kijk(en ? z.contains("vault") && !z.contains("kluis") : z.contains("kluis") && !z.contains("vault"),
         "Melo Cloud: de zin in de taal van Melo (\(en ? "en" : "nl"))", Chat.vastZin.debugDescription)

    print("\nEigenschap met willekeurige invoer")
    var w = Willekeur()
    w.eigenschap("vastZin volgt de keuze en de schakelaar; met AltijdKluis.aan nooit \"Mac\"") { g in
      let s = g.kies(Soort.allCases)
      let t = g.ja(0.8)
      let model = g.tekst("abcdefghijklmnopqrstuvwxyz0123456789-.", 1...40)
      AltijdKluis.toets = t
      zet(s, model: model, poort: g.geheel(1...65535))
      guard leestTerug(s) else { return "opzet: \(s) niet teruggelezen (model \(model))" }
      let moet = verwacht(s, toets: t, en: en)
      if Chat.vastZin != moet { return "\(s), toets \(t), model \(model): \(Chat.vastZin.debugDescription), verwacht \(moet.debugDescription)" }
      let aanZelf = t && s != .toestel
      if aanZelf && noemtMac(Chat.vastZin) { return "\(s), toets aan: noemt de Mac: \(Chat.vastZin.debugDescription)" }
      return nil
    }
    let wf = w.klaar("kluiswaak-willekeur")
    herstel()

    print("\nkluiswaak (\(en ? "en" : "nl")): \(goed) goed, \(fout) fout")
    exit(fout == 0 && wf == 0 ? 0 : 1)
  }
}

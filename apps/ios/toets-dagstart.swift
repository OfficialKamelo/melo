// Toets: de dagstart is de enige ochtendfunctie (keuze 4 van Robin, 8 nov). Welke taak de dagstart wordt, de eenmalige
// omzetting van een oude taak "Je dag", de zin in Taken, en wanneer de dubbel-regel nog nodig is.
//   sh toets-dagstart.sh
import Foundation

@main struct ToetsDagstart {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)  \(uitleg())") }
  }

  static func main() {
    // Welke taak wordt de dagstart.
    kijk(Dagstart.wordtDagstart(overzicht: true, vanaf: 0, dagelijks: true), "Je dag (overzicht van vandaag, elke dag) wordt de dagstart")
    kijk(!Dagstart.wordtDagstart(overzicht: true, vanaf: 1, dagelijks: true), "Klaar voor morgen ('s avonds, vanaf 1) blijft een taak")
    kijk(!Dagstart.wordtDagstart(overzicht: true, vanaf: 0, dagelijks: false), "een overzicht één keer per week blijft een taak")
    kijk(!Dagstart.wordtDagstart(overzicht: false, vanaf: 0, dagelijks: true), "een vaste vraag (recept) blijft een taak")

    // De omzetting.
    let jeDag = UUID(), morgen = UUID(), sport = UUID(), tweede = UUID()
    let taken = [Dagstart.TaakKort(id: sport, overzicht: false, vanaf: 1, dagelijks: false, uur: 18, minuut: 0),
                 Dagstart.TaakKort(id: jeDag, overzicht: true, vanaf: 0, dagelijks: true, uur: 8, minuut: 15),
                 Dagstart.TaakKort(id: morgen, overzicht: true, vanaf: 1, dagelijks: true, uur: 21, minuut: 0)]
    let o = Dagstart.omzetting(taken, dagstartAan: false, uur: 7, minuut: 30)
    kijk(o?.weg == [jeDag], "alleen Je dag gaat weg", "\(String(describing: o?.weg))")
    kijk(o?.uur == 8 && o?.minuut == 15 && o?.wasAl == false, "dagstart aan op de tijd van de taak (08:15)")
    kijk(Dagstart.omzetting(taken.filter { $0.id != jeDag }, dagstartAan: false, uur: 7, minuut: 30) == nil, "zonder Je dag: niets om te zetten")
    kijk(Dagstart.omzetting([], dagstartAan: true, uur: 7, minuut: 30) == nil, "geen taken: niets")
    let al = Dagstart.omzetting(taken, dagstartAan: true, uur: 7, minuut: 0)
    kijk(al?.weg == [jeDag] && al?.uur == 7 && al?.minuut == 0 && al?.wasAl == true, "dagstart stond al aan: taak weg, zijn eigen tijd blijft")
    let twee = Dagstart.omzetting(taken + [Dagstart.TaakKort(id: tweede, overzicht: true, vanaf: 0, dagelijks: true, uur: 6, minuut: 45)], dagstartAan: false, uur: 7, minuut: 30)
    kijk(Set(twee?.weg ?? []) == [jeDag, tweede] && twee?.uur == 6 && twee?.minuut == 45, "twee Je dag-taken: beide weg, de vroegste tijd")

    // De zin in Taken.
    if let o {
      let z = Dagstart.omzetBericht(o)
      kijk(z.contains("08:15") && z.contains("dagstart") && z.contains("Instellingen › Meldingen"), "zin noemt tijd, dagstart en waar je hem aanpast", z)
      kijk(!z.contains("—") && !z.contains("–"), "zin zonder gedachtestreepje")
    }
    if let al { kijk(Dagstart.omzetBericht(al).contains("07:00") && Dagstart.omzetBericht(al).contains("meldt je dag al"), "zin als de dagstart al aan stond", Dagstart.omzetBericht(al)) }

    // De dubbel-regel blijft voor een overzicht dat een taak bleef (wekelijks op maandag om 07:30 naast de dagstart).
    kijk(Dagstart.taakIsDubbel(overzicht: true, vanaf: 0, uur: 7, minuut: 30, dagstartAan: true, dagstartUur: 7, dagstartMinuut: 30), "wekelijks overzicht om 07:30 naast de dagstart: één melding")
    kijk(!Dagstart.taakIsDubbel(overzicht: true, vanaf: 1, uur: 21, minuut: 0, dagstartAan: true, dagstartUur: 7, dagstartMinuut: 30), "Klaar voor morgen houdt zijn melding")
    kijk(Dagstart.hhmmKlok(7, 5) == "07:05", "tijd als 07:05")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

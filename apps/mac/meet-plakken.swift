// Meting (2 dec 2026: "lange tekst in Melo plakken maakt het laggy"): het werk dat het vraagveld (App.swift ChatView) bij
// één toets op de hoofddraad deed, vóór en na Invoerrust, met 1k, 10k, 50k en 100k tekens. Draaien: sh meet-plakken.sh (-O).
// Vóór = wat de vier .onChange(of: input) deden: Veldinvoer.wijzig, PadInTekst.scheid (bij een "/"), de zorgcheck en de
// typkaart (VormStand.tekst). Na = ChatView.opTekst (Vraagveld.swift): licht, het zware deel ontdubbeld op de achtergrond.
import Foundation

@main struct Meet {
  static func voorbeeld(_ n: Int) -> String {
    let alinea = """
    Artikel 4. Huurprijs en betaling. De huurder betaalt vóór de 1/1 en daarna elke maand een huurprijs van € 1.250,00 \
    op rekening van de verhuurder. Bij te late betaling is de huurder na een schriftelijke aanmaning de wettelijke rente \
    verschuldigd. Afspraken over onderhoud staan in de bijlage; de verhuurder laat de cv-ketel elk jaar in oktober nakijken.

    """
    var s = "", i = 0
    while s.utf16.count < n { i += 1; s += "\(i). " + alinea }
    return String(s.prefix(n))
  }
  static func ms(_ blok: () -> Void) -> Double {
    var beste = Double.infinity
    for _ in 0..<3 { let t0 = DispatchTime.now().uptimeNanoseconds; blok(); beste = min(beste, Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6) }
    return beste
  }
  static func zorg(_ t: String) -> Bool { Chat.crisis.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  @MainActor static func main() async {
    setvbuf(stdout, nil, _IONBF, 0)
    print("lengte\tvóór per toets (ms)\t— zorg\tkaart\tpaden\tveldinvoer\tna per toets (ms)\tklaar op achtergrond (ms)")
    for n in [1_000, 10_000, 50_000, 100_000] {
      let t = voorbeeld(n), t2 = t + "a"
      let oudStand = VormStand()
      var veld = Veldinvoer()
      let a = ms { _ = zorg(t2) }
      let b = ms { _ = Vormen.herken(t2) }
      let c = ms { if t2.contains("/") { _ = PadInTekst.scheid(t2) } }
      let d = ms { veld.wijzig(oud: t, nieuw: t2) }
      let stand = VormStand()
      let na = ms {
        let wit = Invoerrust.leeg(t2)
        if wit || Startpoort.geplakt(oud: t, nieuw: t2) != nil { veld.wijzig(oud: t, nieuw: t2) }
        if PadInTekst.magPad(t2) { _ = PadInTekst.scheid(t2) }
        stand.tekst(t2, uit: false, uitBij: Chat.needsCare)
      }
      let t0 = DispatchTime.now().uptimeNanoseconds
      stand.tekst(t + "b", uit: false, uitBij: Chat.needsCare); await stand.rust()
      let achter = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
      _ = oudStand
      print(String(format: "%d\t%.1f\t%.1f\t%.1f\t%.1f\t%.2f\t%.2f\t%.0f", n, a + b + c + d, a, b, c, d, na, achter))
    }
  }
}

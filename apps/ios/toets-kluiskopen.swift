// Toets punt 8 (2 dec 2026): kopen en herstellen buiten de onboarding (App Review 3.1.1). Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Dit deel: AltijdKluis.vraagtAbonnement(_:), de knop "Kies je plan"
// onder een bericht in de chat. Waar als de tekst de geen-Pro-zin of de zin "TestFlight-proef voorbij" bevat; onwaar voor elke
// andere zin (tegoed op, storing, te druk, gewone antwoorden, leeg). Gebouwd met de echte AltijdKluis.swift, Denkplek.swift,
// DenkplekMelder.swift, EigenServer.swift en Talen.swift (toets-kluiskopen.sh). Geen netwerk, geen StoreKit, geen venster.
// Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

let alle: [KluisWeigering] = [.nietGecontroleerd, .controleMislukt, .tegoedOp, .geenPro, .onbereikbaar, .sleutelFout, .kimiOp, .leeg,
                              .proefVol, .proefVoorbij, .modelNietInAbonnement, .teGroot, .teDruk, .storing, .traag]
/// Eigen lijst uit de opdracht: alleen deze twee vragen om een abonnement.
let abonnementEigen: Set<String> = ["geenPro", "proefVoorbij"]

/// Willekeurige tekst eromheen: letters, cijfers, leestekens, regels, emoji, ook een andere zin van de app.
func ruis(_ k: inout Kans, andere: [String]) -> String {
  switch k.geheel(0...4) {
  case 0: return ""
  case 1: return k.tekst("abcdefghijklmnopqrstuvwxyz ABCXYZ0123456789.,:;!?-\n", 0...120)
  case 2: return k.kies(["\n\n", " ", "Melo: ", "**", "> ", "\u{2014} ", "🙂 ", "\t"])
  case 3: return k.kies(andere)
  default: return k.tekst("éèëïöüçñßøå€£¥ 日本語한국어 中文 ", 1...40)
  }
}

@main struct ToetsKluiskopen {
  static func main() async {
    var w = Willekeur()
    for taal in [MeloTaal.nl, .en, .de] {
      await MeloTaal.$vraag.withValue(taal) {
        print("\(taal.rawValue): vraagtAbonnement")
        let geenPro = AltijdKluis.zin(KluisWeigering.geenPro), voorbij = AltijdKluis.zin(KluisWeigering.proefVoorbij)
        kijk(!geenPro.isEmpty && !voorbij.isEmpty && geenPro != voorbij, "de twee zinnen bestaan en verschillen")

        // Positief: precies de zin.
        kijk(AltijdKluis.vraagtAbonnement(geenPro), "de geen-Pro-zin: waar", geenPro.debugDescription)
        kijk(AltijdKluis.vraagtAbonnement(voorbij), "de zin proef voorbij: waar", voorbij.debugDescription)
        // Positief: de zin in een langer bericht.
        kijk(AltijdKluis.vraagtAbonnement("Hoi!\n\n" + geenPro + "\n\nTot zo."), "geen-Pro-zin midden in een bericht: waar")
        kijk(AltijdKluis.vraagtAbonnement(voorbij + " " + String(repeating: "x", count: 5000)), "zin proef voorbij met 5000 tekens erachter: waar")

        // Negatief: elke andere weigering, eigen lijst.
        for wg in alle where !abonnementEigen.contains("\(wg)") {
          let z = AltijdKluis.zin(wg)
          kijk(!AltijdKluis.vraagtAbonnement(z), "\(wg): onwaar", z.debugDescription)
        }
        for wg in alle where abonnementEigen.contains("\(wg)") {
          kijk(AltijdKluis.vraagtAbonnement(AltijdKluis.zin(wg)), "\(wg) (eigen lijst): waar")
        }
        // De algemene foutzin (geen KluisWeigering).
        struct Anders: Error {}
        kijk(!AltijdKluis.vraagtAbonnement(AltijdKluis.zin(Anders())), "algemene foutzin: onwaar")
        // Gewone antwoorden en randgevallen.
        for t in ["", " ", "\n\n", "Amsterdam is de hoofdstad van Nederland.", "Your plan renews on 1 January.",
                  "Pro, Ultra en Family zijn de abonnementen van Melo.", "Kies je plan in Instellingen.", "abonnement", "subscription",
                  String(repeating: "Melo Cloud ", count: 2000)] {
          kijk(!AltijdKluis.vraagtAbonnement(t), "gewone tekst: onwaar", String(t.prefix(40)).debugDescription)
        }
        // Een half stuk van de zin is de zin niet.
        let half = String(geenPro.prefix(geenPro.count / 2)), staart = String(voorbij.suffix(voorbij.count / 2))
        kijk(!AltijdKluis.vraagtAbonnement(half), "halve geen-Pro-zin: onwaar", half.debugDescription)
        kijk(!AltijdKluis.vraagtAbonnement(staart), "tweede helft van de zin proef voorbij: onwaar", staart.debugDescription)

        // Eigenschap: willekeurige tekst eromheen verandert de uitkomst niet.
        let anderen = alle.filter { !abonnementEigen.contains("\($0)") }.map { AltijdKluis.zin($0) } + ["Gewoon een antwoord."]
        w.eigenschap("\(taal.rawValue): zin + willekeurige tekst eromheen blijft waar") { k in
          let z = k.ja() ? geenPro : voorbij
          let t = ruis(&k, andere: anderen) + z + ruis(&k, andere: anderen)
          return AltijdKluis.vraagtAbonnement(t) ? nil : "onwaar voor \(t.debugDescription)"
        }
        w.eigenschap("\(taal.rawValue): willekeurige tekst zonder de zin blijft onwaar") { k in
          let t = (0..<k.geheel(0...4)).map { _ in ruis(&k, andere: anderen) }.joined()
          if t.contains(geenPro) || t.contains(voorbij) { return nil }
          return AltijdKluis.vraagtAbonnement(t) ? "waar voor \(t.debugDescription)" : nil
        }
      }
    }
    print("\nvraagtAbonnement: \(goed) goed, \(fout) fout")
    let r = w.klaar("kluiskopen (willekeurig)")
    exit(fout == 0 && r == 0 ? 0 : 1)
  }
}

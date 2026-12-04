// Samenhang vullen (29 nov 2026, Laya-idee "dingen koppelen"): na elke ronde van Voorstellen (dezelfde wekker, elke 15 min)
// gaan de mail (onderwerp + afzender) en de afspraken van de komende 48 uur (titel + genodigden) als Ding naar
// SamenhangOpslag. Nooit de inhoud van een mail; alles blijft op deze Mac. De geheugenkaart leest SamenhangOpslag.kaart().
import Foundation

enum SamenhangVullen {
  @MainActor static func zetAan() {
    Voorstellen.naMail = { rijen, nu in
      let dingen = rijen.map { r in
        Samenhang.ding(id: "mail:" + r.id, soort: .mail, titel: String(r.onderwerp.prefix(120)), tekst: "", datum: nu, adressen: [r.afzender])
      }
      await MainActor.run { SamenhangOpslag.gedeeld.voegToe(dingen) }
    }
    Voorstellen.naAgenda = { afspraken in
      let dingen = afspraken.map { a in
        Samenhang.ding(id: "agenda:" + a.id, soort: .afspraak, titel: String(a.titel.prefix(120)), tekst: "", datum: a.start, adressen: a.adressen)
      }
      await MainActor.run { SamenhangOpslag.gedeeld.voegToe(dingen) }
    }
  }
}

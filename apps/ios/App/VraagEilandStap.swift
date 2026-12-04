// De stappen van Melo in het Dynamic Island van Vraag Melo (3 dec 2026; Widget/VraagEiland.swift). MeloStappen meldt elke echte
// stap aan één haak (MeloStappen.live, die zet de chat bij het opstarten). VraagEilandHaak zet daar één keer een haak voor:
// eerst de chat zoals altijd, daarna het eiland van de vraag die nu loopt. Rechts in het compacte eiland past één woord.
import Foundation

extension MeloStap {
  /// De stap in één woord, voor rechts in het compacte eiland. Geen modelnaam: denken is "Denkt".
  var eilandKort: String {
    switch soort {
    case .zoekt: L("Zoekt", "Searching", "Sucht")
    case .agenda: L("Agenda", "Calendar", "Kalender")
    case .mail: L("Mail", "Mail", "Mail")
    case .mappen: L("Mappen", "Folders", "Ordner")
    case .kluis: L("Kluis", "Vault", "Tresor")
    case .denkt: L("Denkt", "Thinking", "Denkt")
    case .afspraak: L("Afspraak", "Event", "Termin")
    case .herinnering: L("Herinnert", "Reminder", "Erinnert")
    case .opnieuw: L("Opnieuw", "Retrying", "Erneut")
    case .taak: L("Taak", "Task", "Aufgabe")
    }
  }
}

/// Stuurt de stappen van MeloStappen door naar het eiland van de vraag die nu loopt. Eén vraag tegelijk.
@MainActor enum VraagEilandHaak {
  private static var gezet = false
  private(set) static var huidig: VraagEiland?

  /// Het eiland van deze vraag krijgt vanaf nu de stappen; de chat krijgt ze ook nog (de haak die er al stond).
  static func volg(_ e: VraagEiland) {
    if !gezet {
      gezet = true
      let chat = MeloStappen.live
      MeloStappen.live = { s in
        chat?(s)
        Task { @MainActor in await VraagEilandHaak.huidig?.stap(s.tekst, kort: s.eilandKort, icoon: s.icoon) }
      }
    }
    huidig = e
  }

  /// Klaar met deze vraag: geen stappen meer naar dit eiland.
  static func laat(_ e: VraagEiland) { if huidig === e { huidig = nil } }
}

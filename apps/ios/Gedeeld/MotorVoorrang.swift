// Wat de app zelf kan, gaat vóór de takenmotor (basis-toets 15 nov 2026, harnas/basis/). De motor staat standaard aan en kwam
// vóór alle andere wegen: dan sorteerde EmbeddingGemma en koos Gemma 4 E4B eerst (10–40 s), ook bij "Zet mails die niet
// belangrijk zijn naar spam", "Schuif al mijn taken van vandaag naar morgen", "Wat staat er in mijn Dropbox?", een treinvraag
// of "bedankt". Kiest Gemma daar toch een taak, dan kreeg je een afspraak of herinnering in plaats van de kaart met vinkjes
// en Zet terug. Alleen herkenners in code, geen model; een echte opdracht ("zet morgen om 14:00 een afspraak met Sanne",
// "herinner me vrijdag aan de huur") herkent geen van deze en blijft bij de motor.
// Alleen in de app (niet in het toetsenbord, Delen of de widget: daar zitten Connectors en de acties niet in).
import Foundation

enum MotorVoorrang {
  /// De weg die de app zelf neemt, of nil (dan mag de motor kiezen). `vorigAntwoord`: Melo's laatste antwoord (voor "bedankt").
  static func zelf(_ t: String, vorigAntwoord: String? = nil, nu: Date = Date()) -> String? {
    if TerugVraag.is(t) { return "terug" }
    if MailActies.herken(t, nu: nu) != nil { return "mail-ordenen" }
    if Outlook.herken(t, nu: nu) != nil { return "mail" }
    if AgendaActies.herkenUitnodiging(t, nu: nu) != nil { return "uitnodiging" }
    if AgendaActies.herkenVrij(t, nu: nu) != nil { return "vrij-moment" }
    if TakenActies.herken(t, nu: nu) != nil { return "taken-ordenen" }
    if GitHubActies.herken(t, nu: nu) != nil || CodeWerk.herken(t) { return "github" }
    if BestandActies.herken(t, nu: nu) != nil || ConnectorBestanden.herken(t) != nil { return "bestanden" }
    if NS.herken(t) != nil, Reizen.herken(t, nu: nu) == nil { return "ns" }
    if Koppelingen.leesDag(t) { return "dagoverzicht" }
    // "Ik ben allergisch voor noten": dat gaat naar Over jou (Allergie), geen notitie en geen zoektocht op internet (Gemma-run
    // basis-toets 15 nov). Wel de motor als je er zelf een opdracht van maakt ("zet in mijn notities dat …").
    if !Allergie.herken(t).allergie.isEmpty, NotitieOpdracht.verzoek(t) == nil,
       t.range(of: #"\b(zet|noteer|notitie|herinner|stuur|mail|app|remind|note|send|schreib|notier)\b"#, options: [.regularExpression, .caseInsensitive]) == nil { return "allergie" }
    // Muziek ("zet wat muziek van Bach op"): de app speelt het zelf, nooit een herinnering (Gemma-run 15 nov).
    if Muziek.verzoek(Herkenning.naarEngels(t)) != nil { return "muziek" }
    if Gespreksvorm.vasteReactie(t, vorigAntwoord: vorigAntwoord, taal: "nl") != nil { return "praatje" }
    return nil
  }
}

/// Getypt of gezegd "Zet terug", "zet het terug", "maak ongedaan", "undo", "terug" (basis-run 15 nov: dat werd een muziekvraag).
/// Alleen de hele zin: "zet de mail terug in mijn inbox" is mail ordenen, "ik kom terug" is geen opdracht.
enum TerugVraag {
  static func `is`(_ t: String) -> Bool {
    // Ook de vormen van Ongedaan (Gedeeld/Herkomst.swift, mail-fix 15 nov): "kun je ze terugzetten", "put back", "rückgängig".
    // Eén weg in Chat (zetTerug): echt terugzetten, of eerlijk dat er niets is.
    Ongedaan.vraag(t) || t.trimmingCharacters(in: .whitespacesAndNewlines).range(of: #"(?i)^(zet (dat |dit |het |alles |ze |hem )?(maar )?(weer )?terug|terug ?zetten|terug|draai (dat |dit |het )?terug|terugdraaien|maak (dat |dit |het )?ongedaan|ongedaan maken|undo( that| it)?|put (it|that|them) back|revert( that| it)?|rückgängig( machen)?|mach (das )?rückgängig)[.!]?$"#, options: .regularExpression) != nil
  }
  static var niets: String { L("Er is hier niets om terug te zetten.", "There's nothing here to undo.", "Hier gibt es nichts rückgängig zu machen.") }
}

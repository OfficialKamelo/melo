// Een gedeelde mail als brief (13 nov 2026): dezelfde weg als een PDF-brief in App/BijlageLezen.swift (rekening, geld terug,
// "ons rekeningnummer is gewijzigd", de zin uit de brief onder de kop), zodat Betalen en Termijnen ook bij een mail werken.
// BijlageLezen.swift zelf is niet aangeraakt (de draad screenshot-oplichting werkt daarin); dit is dezelfde opbouw.
// Gebruikt door het deelvenster (Delen/MailDelen.swift) en de app (App/MailLezen.swift). Niet in het toetsenbord en de widget.
import Foundation

enum MailBrief {
  static func document(_ m: EmlMail) -> GelezenDocument {
    GelezenDocument(naam: m.onderwerp.isEmpty ? "Mail" : m.onderwerp, paginas: [m.tekst], miniatuur: nil)
  }

  /// Wat met de vraag mee naar het model gaat (kader + mail binnen het budget + rekeninggegevens), de kop die de app zelf
  /// boven het antwoord zet, en het document voor Betalen.naAntwoord in de chat.
  static func voorChat(_ m: EmlMail, budget: Int) async -> (tekst: String, kop: String?, document: GelezenDocument) {
    let doc = document(m)
    let (tekst, samengevat) = await Documenten.binnenBudget(doc, budget: budget)
    let taal = MeloTaal.nu.rawValue   // niet L("nl", "en", "de"): dat gaf "en" in de andere talen (16 nov)
    let rekening = doc.medisch ? nil : Betalen.lees(doc.tekst)
    let terug = doc.medisch || rekening != nil ? nil : Betalen.teruggave(doc.tekst)
    let waarschuwing = Betalen.waarschuwing(doc.tekst, taal: taal)
    let kop = [waarschuwing, rekening.map { Betalen.kop($0, taal: taal) + "\n" + BronZin.onderKop(doc.tekst, bedrag: $0.bedrag, termijn: $0.termijn, taal: taal) },
               terug.map { Betalen.kopTeruggave($0, taal: taal) },
               rekening == nil && terug == nil && !doc.medisch ? BronZin.teDoenKop(doc.tekst, taal: taal) : nil]
      .compactMap { $0 }.joined(separator: "\n\n")
    let model = Eml.kader(m) + Documenten.voorModel(doc, tekst: tekst, samengevat: samengevat)
      + (rekening.map { "\n" + Betalen.voorModel($0, taal: taal) } ?? "")
      + (terug.map { "\n" + Betalen.voorModelTeruggave($0, taal: taal) } ?? "")
      + (waarschuwing == nil ? "" : "\n" + Betalen.waarschuwingVoorModel(taal: taal))
    return (model, kop.isEmpty ? nil : kop, doc)
  }

  /// De vraag die Melo stelt als jij niets typt.
  static var standaardVraag: String {
    L("Vat deze mail samen. Is er iets te betalen, een afspraak of een deadline?", "Summarize this email. Is there anything to pay, an appointment or a deadline?", "Fass diese Mail zusammen. Gibt es etwas zu bezahlen, einen Termin oder eine Frist?")
  }
}

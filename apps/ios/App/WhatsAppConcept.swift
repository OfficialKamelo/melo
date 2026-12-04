// "Antwoord in WhatsApp" onder een antwoord over een gedeeld gesprek (13 nov 2026, WhatsApp de eerlijke route). Opent
// WhatsApp met het antwoord als concept (wa.me, Gedeeld/WhatsAppExport.swift); jij tikt daar zelf op Verstuur. Met het nummer
// uit Contacten als de naam uit de export precies één persoon is, anders kies je het gesprek in WhatsApp zelf.
import SwiftUI

struct WhatsAppConceptKnop: View {
  let naam: String
  /// Het gesprek (de nieuwste berichten), niet het antwoord van Melo: dat is een samenvatting, geen bericht aan je contact
  /// (review 13 nov). Het concept is een antwoordvoorstel zoals bij Schrijf een antwoord (Gedeeld/Antwoord.swift).
  let gesprek: String
  @Environment(\.openURL) private var open
  @State private var bezig = false

  var body: some View {
    Button {
      bezig = true
      Task {
        let nummer = await Self.nummer(naam)
        let voorstel = (try? await Antwoord.opties(String(gesprek.suffix(3000))))?.first ?? ""
        if let u = WhatsAppExport.waMe(nummer: nummer, tekst: Antwoord.plakklaar(voorstel)) { open(u) }
        bezig = false
      }
    } label: {
      HStack(spacing: 8) {
        KaartKnop.grijs(L("Antwoord in WhatsApp", "Reply in WhatsApp", "In WhatsApp antworten"), "arrowshape.turn.up.left")
        if bezig { ProgressView() }
      }
    }
    .buttonStyle(.plain).disabled(bezig)
    .accessibilityHint(L("Opent WhatsApp met dit antwoord als concept. Je verstuurt het zelf.", "Opens WhatsApp with this reply as a draft. You send it yourself.", "Öffnet WhatsApp mit dieser Antwort als Entwurf. Du sendest sie selbst."))
    .accessibilityIdentifier("whatsappConcept")
  }

  /// Het nummer van precies één persoon met die naam in Contacten (pas na jouw tik; Contacten uit: geen nummer).
  static func nummer(_ naam: String) async -> String? {
    guard !naam.isEmpty, KoppelSchakel.aan("contacten"), let mensen = await Koppelingen.leesContacten() else { return nil }
    let t = Koppelingen.vind(naam, in: mensen)
    guard !t.dubbel, t.mensen.count == 1, let n = t.mensen[0].telefoon.first else { return nil }
    return Koppelingen.whatsAppNummer(n)
  }
}

// Een mail (.eml) in de app (13 nov 2026, Mail de eerlijke route). Kies hem met + in de chat: Melo leest hem zoals een brief
// (Gedeeld/MailBrief.swift: rekening, termijn, waarschuwing bovenaan) en onder het antwoord staat "Antwoord als concept":
// het opstelscherm van Mail (App/MailConcept.swift) met de afzender, "Re: …" en een antwoordvoorstel. Melo verstuurt niets.
import SwiftUI
import UniformTypeIdentifiers

extension Notification.Name {
  /// Een gekozen .eml (App/Bijlage.swift); object: EmlMail.
  static let meloMail = Notification.Name("meloMail")
}

enum MailLezen {
  /// De soorten die het bestandsvenster toelaat.
  static var soorten: [UTType] { [UTType("public.email-message"), UTType("com.apple.mail.email"), UTType(filenameExtension: "eml")].compactMap { $0 } }
  static func isMail(_ u: URL) -> Bool {
    u.pathExtension.lowercased() == "eml" || UTType(filenameExtension: u.pathExtension).map { t in soorten.contains { t.conforms(to: $0) } } == true
  }
}

/// Wat de knop nodig heeft: aan wie (de From-kop), het onderwerp en de mail zelf (voor het voorstel).
struct MailAntwoordGegevens: Equatable {
  var van: String
  var onderwerp: String
  var tekst: String
}

struct MailConceptKnop: View {
  let g: MailAntwoordGegevens
  @State private var bezig = false
  @State private var geen = false

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Button {
        bezig = true
        Task {
          // Een antwoordvoorstel zoals bij Schrijf een antwoord (Gedeeld/Antwoord.swift); lukt dat niet, een leeg concept.
          let voorstel = (try? await Antwoord.opties(String(g.tekst.prefix(3000))))?.first ?? ""
          if let c = AntwoordRegels.concept(op: g.van, onderwerp: g.onderwerp, tekst: voorstel, van: "") { MailConceptOpener.gedeeld.concept = c } else { geen = true }
          bezig = false
        }
      } label: {
        HStack(spacing: 8) {
          KaartKnop.grijs(L("Antwoord als concept", "Reply as draft", "Als Entwurf antworten"), "arrowshape.turn.up.left")
          if bezig { ProgressView() }
        }
      }
      .buttonStyle(.plain).disabled(bezig)
      .accessibilityHint(L("Opent Mail met een antwoord als concept. Je verstuurt het zelf.", "Opens Mail with a draft reply. You send it yourself.", "Öffnet Mail mit einem Antwortentwurf. Du sendest ihn selbst."))
      .accessibilityIdentifier("mailConcept")
      if geen {
        Text(L("Deze mail komt van een systeemadres; daar kun je niet op antwoorden.", "This email comes from a no-reply address; you can't reply to it.", "Diese Mail kommt von einer No-Reply-Adresse; darauf kannst du nicht antworten."))
          .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      }
    }
  }
}

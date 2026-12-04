// Een antwoord als concept in Mail (8 nov 2026: "maak de antwoordvoorstellen gelijk voor Outlook, Gmail en iCloud Mail;
// de gebruiker verstuurt altijd zelf"). Gmail (alleen lezen) en iCloud (IMAP, alleen lezen) kunnen geen concept op de server
// zetten. Ja op het voorstel (MailVoorstellen.swift) of "Antwoord in Mail" op een mailkaart in de chat (ActieKaarten.swift)
// opent het opstelscherm van Mail: ontvanger, "Re: …", het antwoord, en je gekoppelde adres als afzender als dat account in
// Mail staat (setPreferredSendingEmailAddress). Melo verstuurt niets: dat doe jij in dat scherm. Zonder Mail-account op de
// iPhone: een blad met het concept, "Open in je mail-app" (mailto:, ook Gmail of Outlook als die je standaard is) en Kopieer.
import SwiftUI
import MessageUI
import UIKit

@MainActor final class MailConceptOpener: ObservableObject {
  static let gedeeld = MailConceptOpener()
  @Published var concept: MailConcept?
}

/// Het opstelscherm van Mail zelf.
struct MailOpsteller: UIViewControllerRepresentable {
  let concept: MailConcept
  let klaar: () -> Void

  func makeUIViewController(context: Context) -> MFMailComposeViewController {
    let vc = MFMailComposeViewController()
    vc.mailComposeDelegate = context.coordinator
    vc.setToRecipients([concept.aan])
    vc.setSubject(concept.onderwerp)
    vc.setMessageBody(concept.tekst, isHTML: false)
    if !concept.van.isEmpty { vc.setPreferredSendingEmailAddress(concept.van) }
    return vc
  }
  func updateUIViewController(_ vc: MFMailComposeViewController, context: Context) {}
  func makeCoordinator() -> Coordinator { Coordinator(klaar: klaar) }

  final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
    let klaar: () -> Void
    init(klaar: @escaping () -> Void) { self.klaar = klaar }
    func mailComposeController(_ c: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) { klaar() }
  }
}

/// Zonder Mail-account: het concept, met Open in je mail-app en Kopieer.
struct ConceptBlad: View {
  let concept: MailConcept
  let klaar: () -> Void
  @Environment(\.openURL) private var open
  @State private var gekopieerd = false

  var body: some View {
    NavigationStack {
      List {
        Section {
          LabeledContent(L("Aan", "To", "An"), value: concept.aan)
          if !concept.van.isEmpty { LabeledContent(L("Van", "From", "Von"), value: concept.van) }
          LabeledContent(L("Onderwerp", "Subject", "Betreff"), value: concept.onderwerp)
        }
        Section { Text(concept.tekst).font(.system(size: meeschalend(16))).textSelection(.enabled) }
        Section {
          if let u = concept.mailto {
            Button { open(u); klaar() } label: { Label(L("Open in je mail-app", "Open in your mail app", "In deiner Mail-App öffnen"), systemImage: "envelope") }
              .accessibilityIdentifier("concept.open")
          }
          Button { UIPasteboard.general.string = concept.tekst; gekopieerd = true } label: {
            Label(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer de tekst", "Copy the text", "Text kopieren"), systemImage: "doc.on.doc")
          }
        } footer: {
          Text(L("Melo verstuurt niets. Je leest het na en verstuurt het zelf.", "Melo sends nothing. You check it and send it yourself.", "Melo sendet nichts. Du liest es und sendest es selbst."))
        }
      }
      .navigationTitle(L("Concept", "Draft", "Entwurf"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Sluit", "Close", "Schließen")) { klaar() } } }
    }
    .accessibilityIdentifier("conceptBlad")
  }
}

/// Op de chat: als er een concept klaarstaat, het opstelscherm van Mail (of het blad).
struct MailConceptOpenen: ViewModifier {
  @ObservedObject private var opener = MailConceptOpener.gedeeld
  func body(content: Content) -> some View {
    content.sheet(item: $opener.concept) { c in
      if MFMailComposeViewController.canSendMail() {
        MailOpsteller(concept: c) { opener.concept = nil }.ignoresSafeArea()
      } else {
        ConceptBlad(concept: c) { opener.concept = nil }
      }
    }
  }
}

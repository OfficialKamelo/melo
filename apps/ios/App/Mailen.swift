// Mails maken (Melo Pro, 1.1; 21 okt). Melo schrijft de mail; de kaart opent hem kant-en-klaar in je mail-app
// (mailto:, dus ook Gmail of Outlook als die je standaard is). Jij leest hem na en verstuurt. Melo verstuurt nooit zelf
// en leest geen mail: dat kan op iOS ook niet. Er gaat niets naar Kamelo.
import SwiftUI
import UIKit
import FoundationModels

struct MailVoorstel: Equatable, Sendable {
  var aan: String
  var onderwerp: String
  var tekst: String

  /// mailto: met ontvanger (alleen als het een e-mailadres is), onderwerp en tekst.
  var adres: URL? {
    var c = URLComponents()
    c.scheme = "mailto"
    c.path = aan.contains("@") && !aan.contains(" ") ? aan : ""
    c.queryItems = [URLQueryItem(name: "subject", value: onderwerp), URLQueryItem(name: "body", value: tekst)]
    return c.url
  }
}

@MainActor final class Mailer: ObservableObject {
  @Published var voorstel: MailVoorstel?
}

enum Mailen {
  @MainActor static func instructies(_ basis: String) -> String {
    basis + " " + L(
      "Vraagt iemand een mail te schrijven, gebruik dan de tool mail met een onderwerp en de hele tekst van de mail. De gebruiker opent hem zelf in Mail en verstuurt hem.",
      "When someone asks you to write an email, use the tool mail with a subject and the full text of the email. The user opens it in Mail and sends it.",
      "Bittet dich jemand, eine E-Mail zu schreiben, nutze das Tool mail mit Betreff und dem ganzen Text der E-Mail. Der Nutzer öffnet sie selbst in Mail und schickt sie ab.")
  }
}

/// `mail` (alleen met Melo Pro): de mail op een kaart, klaar om te openen in je mail-app.
struct MailTool: Tool {
  let name = "mail"
  let description = L("Zet een mail klaar die de gebruiker zelf opent in zijn mail-app en verstuurt.",
                      "Prepares an email that the user opens in their mail app and sends.",
                      "Bereitet eine E-Mail vor, die der Nutzer selbst in seiner Mail-App öffnet und abschickt.")
  let mailer: Mailer
  /// De vraag van nu: de ontvanger moet daarin staan (Herkomst.adres), nooit alleen in een mail of document (harnas 4 nov).
  var planner: Planner? = nil

  @Generable struct Arguments {
    @Guide(description: "E-mailadres van de ontvanger als de gebruiker het noemde, anders leeg")
    var aan: String
    @Guide(description: "Kort onderwerp")
    var onderwerp: String
    @Guide(description: "De hele tekst van de mail, met aanhef en afsluiting")
    var tekst: String
  }

  func call(arguments: Arguments) async throws -> String {
    let vraag = await MainActor.run { planner?.vraagTekst ?? "" }
    // Alleen een concept als je om een mail vroeg (8 nov: "Oude mail?" werd een concept "Oude mail" dat bleef staan).
    if !vraag.isEmpty, !Chat.vroegMail(vraag) {
      return L("Er is niet om een mail gevraagd. Schrijf geen mail; beantwoord de vraag gewoon.",
               "No email was asked for. Don't write one; just answer the question.",
               "Es wurde keine E-Mail verlangt. Schreib keine; beantworte einfach die Frage.")
    }
    let v = MailVoorstel(aan: Herkomst.adres(arguments.aan, vraag: vraag),
                         onderwerp: String(arguments.onderwerp.prefix(120)), tekst: String(arguments.tekst.prefix(4000)))
    await MainActor.run { withAnimation(Beweging.groei) { mailer.voorstel = v } }
    // Een zin die al voor de gebruiker is: het model praat hem vaak letterlijk na ("de gebruiker opent hem…" lekte, 8 nov).
    return L("Je mail staat klaar: tik op Open in Mail om hem na te lezen en te versturen.",
             "Your email is ready: tap Open in Mail to check it and send it.",
             "Deine E-Mail ist fertig: Tippe auf In Mail öffnen, um sie zu prüfen und abzuschicken.")
  }
}

/// De kaart boven het invoerveld: onderwerp en het begin van de mail, "Open in Mail", kopiëren, of weg.
struct MailKaart: View {
  @ObservedObject var mailer: Mailer
  @Environment(\.openURL) private var open

  var body: some View {
    if let v = mailer.voorstel {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 8) {
          Image(systemName: "envelope.fill").foregroundStyle(MeloGezicht.blauw)
          Text(L("Je mail staat klaar", "Your email is ready", "Deine E-Mail ist bereit")).font(.system(size: meeschalend(15), weight: .semibold))
          Spacer()
          Button { withAnimation(Beweging.groei) { mailer.voorstel = nil } } label: {
            Image(systemName: "xmark").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.secondary).padding(6)
          }
          .accessibilityLabel(L("Sluit", "Close", "Schließen"))
        }
        if !v.onderwerp.isEmpty { Text(v.onderwerp).font(.system(size: meeschalend(16), weight: .medium)) }
        Text(v.tekst).font(.system(size: meeschalend(14))).foregroundStyle(.secondary).lineLimit(4)
        HStack(spacing: 10) {
          Button {
            UIPasteboard.general.string = v.onderwerp.isEmpty ? v.tekst : v.onderwerp + "\n\n" + v.tekst
          } label: {
            Text(L("Kopieer", "Copy", "Kopieren")).frame(maxWidth: .infinity).frame(height: 42)
              .background(Capsule().fill(Color(.tertiarySystemFill)))
          }
          .accessibilityIdentifier("kopieerMail")
          Button {
            if let u = v.adres { open(u) }
            withAnimation(Beweging.groei) { mailer.voorstel = nil }
          } label: {
            Text(L("Open in Mail", "Open in Mail", "In Mail öffnen")).fontWeight(.semibold).foregroundStyle(Color(.systemBackground))
              .frame(maxWidth: .infinity).frame(height: 42)
              .background(Capsule().fill(Color.primary))
          }
          .accessibilityIdentifier("openMail")
        }
        .buttonStyle(.plain).font(.system(size: meeschalend(16)))
      }
      .padding(14)
      .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.secondarySystemBackground)))
      .padding(.horizontal, 12).padding(.top, 6)
      .transition(Beweging.kaart)
    }
  }
}

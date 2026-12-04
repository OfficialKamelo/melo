// Inbox tot wat telt in de app (28 nov 2026, Muse-functies stap 7), bovenaan de Feed. Alleen lezen: Outlook (de laatste 40
// in je inbox) of Mail.app (vandaag, alleen als Mail draait en Melo hem al mocht besturen). Opruimen gaat via het gesprek:
// "Ruim mijn mail op" geeft de bestaande kaart met jouw Ja en Zet terug (MailActies, MailOrdenenMac).
import SwiftUI
import AppKit

@MainActor final class InboxLader: ObservableObject {
  static let gedeeld = InboxLader()
  @Published private(set) var stand = InboxStand(rijen: [], stil: 0, verdacht: 0)
  @Published private(set) var bron: String?
  private var bezig = false

  func laad(nu: Date = Date()) async {
    guard !bezig else { return }
    bezig = true; defer { bezig = false }
    if ConnectorDienst.outlook.aan {
      guard let inbox = try? await Microsoft.haal("/me/mailFolders/inbox/messages?$select=\(Outlook.selectie)&$orderby=receivedDateTime%20desc&$top=40") else { return }
      let weg = (try? await Microsoft.haal("/me/mailFolders/sentitems/messages?$select=conversationId,sentDateTime&$orderby=sentDateTime%20desc&$top=60")).map(Outlook.verstuurd(uit:)) ?? [:]
      let mails = Outlook.mails(uit: inbox).map { m in
        InboxMail(id: m.id, van: m.van, onderwerp: m.onderwerp, stukje: m.stukje, datum: m.datum, gelezen: m.gelezen, label: m.label.rawValue,
                  beantwoord: !m.gesprek.isEmpty && (weg[m.gesprek] ?? .distantPast) > m.datum)
      }
      stand = InboxTelt.stand(mails, nu: nu); bron = "Outlook"
    } else if KoppelSchakel.aan("mail"), NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").first != nil, StartReizen.mailMag() {
      let berichten = await Task.detached(priority: .utility) { () -> [MailAppBericht] in
        guard let u = AppleNotities.voer(MailApp.vandaag()).uit else { return [] }
        return MailApp.berichten(u)
      }.value
      let mails = berichten.map { b in
        InboxMail(id: b.id, van: b.van, onderwerp: b.onderwerp, stukje: String(b.tekst.prefix(180)), datum: nu,
                  label: MailRegels.label(afzender: b.van, onderwerp: b.onderwerp, stukje: String(b.tekst.prefix(180)), belangrijk: false).rawValue)
      }
      stand = InboxTelt.stand(mails, nu: nu); bron = "Mail"
    } else { stand = InboxStand(rijen: [], stil: 0, verdacht: 0); bron = nil }
  }
}

struct InboxSectie: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var lader = InboxLader.gedeeld
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      MuseKop(titel: L("Mail die telt", "Mail that matters"))
      if lader.bron == nil {
        MuseLeeg(tekst: L("Koppel Outlook of Mail om hier je belangrijkste mail te zien.", "Connect Outlook or Mail to see your most important mail here."))
      } else if lader.stand.rijen.isEmpty {
        MuseLeeg(tekst: L("Niets dat op je wacht.", "Nothing waiting for you."))
      }
      ForEach(lader.stand.rijen) { r in
        MuseRij(titel: r.mail.onderwerp, regel: r.mail.van + " · " + r.waarom) {
          MuseKnop(titel: L("Bespreek", "Discuss")) {
            melo.nieuw()
            melo.huidig?.concept = L("Help me antwoorden op de mail van \(r.mail.van) over \"\(r.mail.onderwerp)\"", "Help me reply to the email from \(r.mail.van) about \"\(r.mail.onderwerp)\"")
          }
        }
      }
      if !lader.stand.regel.isEmpty {
        HStack(spacing: Ruimte.bij) {
          Text(lader.stand.regel).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs)
          Spacer()
          if lader.stand.stil > 0 {
            // Via het gesprek: dezelfde kaart met jouw Ja en Zet terug als altijd.
            MuseKnop(titel: L("Ruim op", "Clean up")) { melo.nieuw(); melo.huidig?.send(MailActies.ruimOpTitel) }
          }
        }
        .padding(.top, Ruimte.bij)
      }
    }
    .task { await lader.laad() }
  }
}

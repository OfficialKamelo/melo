// De betaalkaart op de iPhone (28 nov 2026, kaart-betalen-ios): elke betaling met je kaart een eigen vraag, als blad over de
// kassa. Winkel en domein, de schermafbeelding van de kassa, het totaal, aangevinkte extra's, hoe je betaalt (Apple Pay eerst,
// dan iDEAL/Wero/Bancontact, dan je kaart; Klarna alleen als jij hem kiest), "Betalen kan niet terug", Weiger en "Vul mijn kaart in · € X".
// Alleen hier ontstaat de toestemming voor een betaling (Poort.naTik, gekeurd door toets-poort-plekken.sh); daarna vraagt iOS
// Face ID als Melo de kaart uit de Sleutelhanger haalt. Twee minuten niemand: Weiger.
// Plus Instellingen › Melo doet › Je kaart: je kaart toevoegen of weghalen en het maximum (sinds 29 nov geen schakelaar meer:
// zonder kaart gebeurt er niets).
import SwiftUI

@MainActor final class BetaalVraag: ObservableObject {
  static let gedeeld = BetaalVraag()
  struct Open: Identifiable { let v: BetaalVoorstel; var id: String { v.domein + "\(v.totaal)" } }
  @Published private(set) var voorstel: BetaalVoorstel?
  /// Wat jij kiest; voorgekozen de eerste in de volgorde van de veiligheidscheck (B), nooit Klarna.
  @Published var methode: Betaalmethode = .kaart
  private var wacht: CheckedContinuation<(Betaalmethode, Toestemming)?, Never>?

  func vraag(_ v: BetaalVoorstel) async -> (Betaalmethode, Toestemming)? {
    await withCheckedContinuation { c in
      wacht?.resume(returning: nil)
      wacht = c; voorstel = v; methode = Betaalmethode.voorkeur(v.methodes) ?? .kaart
      Task { @MainActor in try? await Task.sleep(for: .seconds(120)); if self.voorstel == v { self.antwoord(false) } }
    }
  }
  func antwoord(_ ja: Bool) {
    let v = voorstel, c = wacht
    voorstel = nil; wacht = nil
    let m = methode
    c?.resume(returning: ja ? v.map { (m, Poort.naTik($0.handeling)) } : nil)
  }
}

struct BetaalKaart: View {
  @ObservedObject private var vraag = BetaalVraag.gedeeld
  var body: some View {
    if let v = vraag.voorstel {
      NavigationStack {
        List {
          Section {
            VStack(alignment: .leading, spacing: 4) {
              Text(v.winkel).font(.system(size: meeschalend(22), weight: .semibold))
              Text(v.domein).font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
            }
            if let d = v.schermafbeelding, let b = UIImage(data: d) {
              Image(uiImage: b).resizable().scaledToFit().frame(maxHeight: 220).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
          }
          Section {
            HStack {
              Text(L("Totaal, met bezorging", "Total, with delivery", "Gesamt, mit Versand")).font(.system(size: meeschalend(17), weight: .semibold))
              Spacer()
              Text(Centen.tekst(v.totaal)).font(.system(size: meeschalend(17), weight: .semibold)).monospacedDigit()
            }
            ForEach(v.extras, id: \.self) { e in
              Text(L("Staat aangevinkt op de kassa: ", "Ticked at checkout: ", "An der Kasse angehakt: ") + e).font(.system(size: meeschalend(15)))
            }
          } footer: { Text(BetaalVoorstel.prijsInclBtw) }
          // Hoe je betaalt (B): Apple Pay > iDEAL/Wero/Bancontact > kaart. Klarna alleen als jij hem kiest.
          Section {
            Picker(L("Betalen met", "Pay with", "Bezahlen mit"), selection: $vraag.methode) {
              ForEach(v.methodes, id: \.self) { m in Text(m == .kaart ? v.kaart : m.naam).tag(m) }
            }
            .pickerStyle(.inline).labelsHidden()
          } header: { Text(L("Betalen met", "Pay with", "Bezahlen mit")) } footer: { Text(vraag.methode.uitleg) }
          Section { } footer: { Text(BetaalVoorstel.nietTerug) }
        }
        .navigationTitle(L("Kaart invullen?", "Fill in your card?", "Karte eintragen?")).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
          HStack(spacing: 8) {
            Button { vraag.antwoord(false) } label: {
              Text(L("Weiger", "Decline", "Ablehnen")).font(.system(size: meeschalend(17), weight: .semibold)).frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(Color(.secondarySystemBackground)))
            }
            Button { vraag.antwoord(true) } label: {
              Text(v.betaalKnop).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity, minHeight: 48).background(Capsule().fill(Color.primary))
            }
          }
          .buttonStyle(.plain).padding(16).background(.bar)
        }
      }
    }
  }
}

/// Instellingen › Melo doet › Betalen.
struct InstBetalen: View {
  @AppStorage(Kaartregels.maxSleutel) private var max = Kaartregels.maxStandaard
  @State private var label = Betaalkaart.label()
  @State private var nummer = ""
  @State private var maand = ""
  @State private var jaar = ""
  @State private var naam = ""
  @State private var fout: String?
  var body: some View {
    Form {
      Section {
        Stepper(value: $max, in: 500...100_000, step: 500) {
          Text(L("Hooguit per betaling: \(Centen.tekst(max))", "At most per payment: \(Centen.tekst(max))", "Höchstens pro Zahlung: \(Centen.tekst(max))"))
        }
      } footer: {
        Text(L("Melo betaalt nooit. Zeg \"reken af op\" en de winkel: in de kassa in Melo vult Melo je kaart in, pas na jouw ja en Face ID, elke keer opnieuw. Op Betalen druk jij. Nooit bij banken, PayPal, DigiD, crypto of cadeaukaarten.",
               "Melo never pays. Say \"check out at\" and the shop: in Melo's checkout window Melo fills in your card, only after your yes and Face ID, every time. You press Pay. Never at banks, PayPal, DigiD, crypto or gift cards.",
               "Melo bezahlt nie. Melo trägt deine Karte ein, erst nach deinem Ja und Face ID. Auf Bezahlen drückst du."))
      }
      Section {
        if let l = label {
          Text(l.tekst)
          Button(L("Haal weg", "Remove", "Entfernen"), role: .destructive) { Betaalkaart.wis(); label = nil }
        } else {
          TextField(L("Kaartnummer", "Card number", "Kartennummer"), text: $nummer).textContentType(.creditCardNumber).keyboardType(.numberPad)
          HStack {
            TextField(L("Maand (MM)", "Month (MM)", "Monat (MM)"), text: $maand).keyboardType(.numberPad)
            TextField(L("Jaar (JJ)", "Year (YY)", "Jahr (JJ)"), text: $jaar).keyboardType(.numberPad)
          }
          TextField(L("Naam op de kaart", "Name on card", "Name auf der Karte"), text: $naam).textContentType(.creditCardName)
          Button(L("Bewaar kaart", "Save card", "Karte sichern")) { bewaar() }
          if let fout { Text(fout).foregroundStyle(MeloKleur.rood) }
        }
      } header: { Text(L("Je kaart", "Your card", "Deine Karte")) } footer: {
        Text(L("In de Sleutelhanger van deze iPhone, achter Face ID, zonder CVC: die typ je op de kassa. Niet in iCloud. Melo's AI ziet hem nooit.",
               "In this iPhone's keychain, behind Face ID, without CVC: you type that at checkout. Not in iCloud. Melo's AI never sees it.",
               "Im Schlüsselbund dieses iPhone, hinter Face ID, ohne CVC. Nicht in iCloud."))
      }
    }
    .navigationTitle(L("Je kaart", "Your card", "Deine Karte")).navigationBarTitleDisplayMode(.inline)
  }
  func bewaar() {
    // De CVC vraagt Melo niet en bewaart hij nooit (veiligheidscheck A).
    let k = KaartGegevens(nummer: nummer, maand: Int(maand) ?? 0, jaar: Int(jaar) ?? 0, naam: naam)
    guard Betaalkaart.bewaar(k) else { fout = L("Dat klopt niet: kijk nummer en datum na. Een toegangscode op je iPhone is nodig.", "That's not right: check the number and date. Your iPhone needs a passcode.", "Das stimmt nicht."); return }
    nummer = ""; maand = ""; jaar = ""; naam = ""; fout = nil
    label = Betaalkaart.label()
  }
}

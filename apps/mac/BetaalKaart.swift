// De betaalkaart (28 nov 2026): elke betaling met je kaart een eigen vraag, bovenop het venster van Melo. Winkel en domein, de
// schermafbeelding van de kassa, wat erin zit, het totaal, "•••• 1234", "Betalen kan niet terug", Weiger en "Betaal € X".
// Alleen hier ontstaat de toestemming voor een betaling (Poort.naTik, gekeurd door toets-poort-plekken.sh); daarna vraagt macOS
// Touch ID als Melo de kaart uit de Sleutelhanger haalt. Twee minuten niemand: Weiger.
// Plus Instellingen › Betalen: je kaart toevoegen of weghalen en het maximum (sinds 29 nov geen schakelaar: zonder kaart niets).
import SwiftUI
import AppKit

@MainActor final class BetaalVraag: ObservableObject {
  static let gedeeld = BetaalVraag()
  @Published private(set) var voorstel: BetaalVoorstel?
  /// Wat jij kiest op de kaart; voorgekozen de eerste in de volgorde van de veiligheidscheck (B), nooit Klarna.
  @Published var methode: Betaalmethode = .kaart
  private var wacht: CheckedContinuation<(Betaalmethode, Toestemming)?, Never>?

  func vraag(_ v: BetaalVoorstel) async -> (Betaalmethode, Toestemming)? {
    guard !ZonderVenster.aan else { return nil }
    return await withCheckedContinuation { c in
      wacht?.resume(returning: nil)
      wacht = c; voorstel = v; methode = Betaalmethode.voorkeur(v.methodes) ?? .kaart
      NSApp.activate()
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

struct BetaalKaartLaag: View {
  @ObservedObject private var vraag = BetaalVraag.gedeeld
  var body: some View {
    if let v = vraag.voorstel {
      ZStack {
        Color.black.opacity(0.25).ignoresSafeArea()
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(v.winkel).font(.system(size: 22, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
            Text(v.domein).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs)
          }
          if let d = v.schermafbeelding, let b = NSImage(data: d) {
            Image(nsImage: b).resizable().scaledToFit().frame(maxHeight: 220).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
              .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(MeloKleur.lijn, lineWidth: 0.5))
          }
          VStack(spacing: 0) {
            ForEach(v.regels, id: \.self) { r in MuseRij(titel: r) }
            MuseRij(titel: L("Totaal, met bezorging", "Total, with delivery"), vet: true) {
              Text(Centen.tekst(v.totaal)).font(.system(size: 15, weight: .semibold)).monospacedDigit()
            }
            ForEach(v.extras, id: \.self) { e in MuseRij(titel: L("Staat aangevinkt op de kassa: ", "Ticked at checkout: ") + e) }
          }
          // Hoe je betaalt (B): Apple Pay > iDEAL/Wero/Bancontact > kaart. Klarna alleen als jij hem kiest.
          Picker(L("Betalen met", "Pay with"), selection: $vraag.methode) {
            ForEach(v.methodes, id: \.self) { m in Text(m == .kaart ? v.kaart : m.naam).tag(m) }
          }
          .pickerStyle(.radioGroup)
          Text(vraag.methode.uitleg).font(.system(size: 13)).foregroundStyle(vraag.methode == .klarna ? MeloKleur.tekst : MeloKleur.grijs)
          Text(BetaalVoorstel.prijsInclBtw).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs)
          Text(BetaalVoorstel.nietTerug).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs)
          HStack(spacing: Ruimte.bij) {
            Spacer()
            MuseKnop(titel: L("Weiger", "Decline")) { vraag.antwoord(false) }.keyboardShortcut(.cancelAction)
            // Geen standaardknop: Return betaalt nooit.
            MuseKnop(titel: v.betaalKnop, hoofd: true) { vraag.antwoord(true) }
          }
        }
        .padding(32).frame(width: 460)
        .background(MeloKleur.kaart, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 24, y: 8)
      }
      .transition(.opacity)
    }
  }
}

/// Instellingen › Betalen.
struct InstBetalen: View {
  @AppStorage(Kaartregels.maxSleutel) private var max = Kaartregels.maxStandaard
  @State private var label = Betaalkaart.label()
  @State private var nummer = ""
  @State private var maand = ""
  @State private var jaar = ""
  @State private var naam = ""
  @State private var fout: String?
  var body: some View {
    InstVorm {
      Section {
        Text(L("Melo betaalt nooit. Bij de kassa van de winkel van je klus vult Melo je kaart in, pas na jouw ja en Touch ID, elke keer opnieuw; op Betalen druk jij. Nooit bij banken, PayPal, DigiD, crypto of cadeaukaarten.",
               "Melo never pays. At the checkout of the shop for your task, Melo fills in your card, only after your yes and Touch ID, every time; you press Pay. Never at banks, PayPal, DigiD, crypto or gift cards."))
          .font(.system(size: 13)).foregroundStyle(.secondary)
        Stepper(value: $max, in: 500...100_000, step: 500) {
          Text(L("Hooguit per betaling: \(Centen.tekst(max))", "At most per payment: \(Centen.tekst(max))"))
        }
      } header: { Text(L("Betalen", "Payments")) }
      Section {
        if let l = label {
          InstRij(titel: l.tekst, uitleg: L("In de Sleutelhanger van deze Mac, achter Touch ID, zonder CVC. Melo's AI ziet hem nooit.", "In this Mac's Keychain, behind Touch ID. Melo's AI never sees it.")) {
            Button(L("Haal weg", "Remove"), role: .destructive) { Betaalkaart.wis(); label = nil }
          }
        } else {
          TextField(L("Kaartnummer", "Card number"), text: $nummer).textContentType(.creditCardNumber)
          HStack {
            TextField(L("Maand (MM)", "Month (MM)"), text: $maand)
            TextField(L("Jaar (JJ)", "Year (YY)"), text: $jaar)
          }
          TextField(L("Naam op de kaart", "Name on card"), text: $naam)
          HStack {
            Button(L("Bewaar kaart", "Save card")) { bewaar() }
            if let fout { Text(fout).font(.system(size: 13)).foregroundStyle(.red) }
          }
        }
      } header: { Text(L("Je kaart", "Your card")) }
    }
  }
  func bewaar() {
    // De CVC vraagt Melo niet en bewaart hij nooit: die typ je op de kassa (veiligheidscheck A).
    let k = KaartGegevens(nummer: nummer, maand: Int(maand) ?? 0, jaar: Int(jaar) ?? 0, naam: naam)
    guard Betaalkaart.bewaar(k) else { fout = L("Dat klopt niet: kijk nummer en datum na.", "That's not right: check the number and date."); return }
    nummer = ""; maand = ""; jaar = ""; naam = ""; fout = nil
    label = Betaalkaart.label()
  }
}

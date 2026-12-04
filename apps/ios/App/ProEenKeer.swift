// ProEenKeer.swift — Melo Pro, één keer aan het eind van de onboarding.
// Jaar standaard met het echte bedrag groot (€59,99 eerste jaar = introprijs uit ASC; 22 nov: niet meer "€5 / mnd").
// Maand €9,99, 7 dagen gratis.
// Kruisje en "Niet nu" doen hetzelfde. Prijzen uit StoreKit.
// Alleen als Plus.teKoop (vlag MELO_PLUS, App/Plus.swift): 1.1 gaat zonder Pro en slaat dit scherm over.

import StoreKit
import SwiftUI

struct ProEenKeer: View {
  var klaar: () -> Void
  // 2 dec: plus.* is weg uit App Store Connect; geen jaarabonnement meer.
  static let jaarID = Plus.jaarID
  static let maandID = Plus.maandID
  @AppStorage(EersteStartOpslag.proGetoondSleutel) private var getoond = false
  @State private var jaar: Product?
  @State private var maand: Product?
  @State private var keuze = ProEenKeer.maandID
  @State private var bezig = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Spacer()
        Button { sluit() } label: {
          Image(systemName: "xmark").font(.body.weight(.semibold))
            .frame(width: 44, height: 44)
            .background(Color(.systemGray6), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Sluiten", "Close", "Schließen"))
      }
      VStack(alignment: .leading, spacing: Ruimte.sectie) {
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          MeloOrb(stand: .rust, grootte: 56)
          Text("Melo Pro").font(.title.bold())
        }
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          voordeel("clock.arrow.circlepath", L("Vaste klusjes doet Melo vanzelf", "Melo does your regular chores by itself", "Melo erledigt feste Aufgaben von selbst"))
          voordeel("doc.text", L("Zoveel brieven als je wilt", "As many letters as you like", "So viele Briefe, wie du willst"))
          voordeel("square.stack.3d.up", L("Grote klussen in één keer", "Big jobs in one go", "Große Aufgaben auf einmal"))
        }
        VStack(spacing: Ruimte.groep) {
          // Het echte bedrag staat groot (Apple 3.1.2, simpel-mockup 20 nov): niet meer "€5 / mnd" bij een jaarbedrag.
          // 29 nov (canvas v146): bij de start alleen per maand; het jaarproduct blijft in App Store Connect.
          plan(id: Self.maandID, titel: L("Per maand", "Monthly", "Monatlich"), onder: L("7 dagen gratis", "7 days free", "7 Tage gratis"),
               prijs: maand?.displayPrice ?? "€9,99")
        }
      }
      .padding(.top, Ruimte.groep)
      Spacer(minLength: Ruimte.sectie)
      VStack(spacing: Ruimte.bij) {
        HoofdKnop(titel: bezig ? L("Even geduld…", "One moment…", "Einen Moment…") : L("Neem Pro", "Get Pro", "Pro holen")) { Task { await koop() } }
          .disabled(bezig)
        Button(L("Niet nu", "Not now", "Nicht jetzt")) { sluit() }.font(.body.weight(.medium)).padding(Ruimte.bij)
        Text(L("Verlengt vanzelf. Opzeggen kan altijd.", "Renews automatically. Cancel anytime.", "Verlängert sich automatisch. Jederzeit kündbar.")).font(.caption).foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity)
    }
    .padding(.horizontal, Ruimte.groep)
    .padding(.vertical, Ruimte.sectie)
    .task { await laad() }
    .onAppear { getoond = true }
  }

  /// Een betaald introductieaanbod (eerste jaar): dat bedrag groot, de gewone jaarprijs eronder.
  private var intro: Product.SubscriptionOffer? {
    guard let i = jaar?.subscription?.introductoryOffer, i.paymentMode == .payUpFront else { return nil }
    return i
  }
  private var jaarPrijs: String { intro?.displayPrice ?? jaar?.displayPrice ?? "€59,99" }
  private var jaarOnder: String {
    guard let jaar else { return L("eerste jaar", "first year", "erstes Jahr") }
    if intro != nil { return L("eerste jaar, daarna \(jaar.displayPrice) per jaar", "first year, then \(jaar.displayPrice) a year", "erstes Jahr, danach \(jaar.displayPrice) pro Jahr") }
    return L("per jaar", "a year", "pro Jahr")
  }

  private func voordeel(_ symbool: String, _ tekst: String) -> some View {
    Label { Text(tekst) } icon: {
      Image(systemName: symbool).foregroundStyle(Color(red: 0.04, green: 0.37, blue: 0.84))
    }
    .labelStyle(VoordeelStijl())
  }

  private func plan(id: String, titel: String, onder: String, prijs: String) -> some View {
    let aan = keuze == id
    return Button { keuze = id } label: {
      HStack(spacing: Ruimte.groep) {
        Circle()
          .strokeBorder(aan ? Color.primary : Color(.systemGray3), lineWidth: aan ? 7 : 2)
          .frame(width: 22, height: 22)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(titel).font(.body.weight(.semibold))
          Text(onder).font(.subheadline).foregroundStyle(.secondary)
        }
        Spacer()
        Text(prijs).font(.body.weight(.semibold))
      }
      .padding(Ruimte.groep)
      .background(RoundedRectangle(cornerRadius: 20).strokeBorder(aan ? Color.primary : Color(.systemGray4), lineWidth: aan ? 2 : 1))
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .animation(Beweging.snel, value: keuze)
    .accessibilityAddTraits(aan ? .isSelected : [])
  }

  private func laad() async {
    guard let lijst = try? await Product.products(for: [Self.jaarID, Self.maandID]) else { return }
    jaar = lijst.first { $0.id == Self.jaarID }
    maand = lijst.first { $0.id == Self.maandID }
  }

  private func koop() async {
    guard let product = (keuze == Self.jaarID ? jaar : maand) else { return }
    bezig = true
    defer { bezig = false }
    if case .success(.verified(let t)) = try? await product.purchase() {
      await t.finish()
      await Plus.gedeeld.ververs()   // Pro meteen aan in de rest van de app
      sluit()
    }
  }

  private func sluit() {
    getoond = true
    klaar()
  }
}

private struct VoordeelStijl: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: Ruimte.groep) {
      configuration.icon.frame(width: 24)
      configuration.title
    }
  }
}

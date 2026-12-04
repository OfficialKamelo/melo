// ProEenKeer.swift — Melo Pro, één keer aan het eind van de eerste start (port van melo-ios `onboarding`, 17 nov 2026).
// Alleen met MELO_PLUS: de Mac verkoopt Pro nog niet (Plus.swift), dus zonder die vlag bestaat dit scherm niet.
// Jaar standaard ("€5 / mnd", €59,99 het eerste jaar), maand €9,99 met 7 dagen gratis. Kruisje en "Niet nu" doen hetzelfde.
#if MELO_PLUS
import StoreKit
import SwiftUI

struct ProEenKeer: View {
  var klaar: () -> Void
  static let jaarID = "eu.kamelo.melo.pro.jaar-bestaat-niet"   // 2 dec: geen jaarabonnement meer
  static let maandID = "eu.kamelo.melo.pro.maand"   // 2 dec: plus.* is weg uit App Store Connect
  @State private var jaar: Product?
  @State private var maand: Product?
  @State private var keuze = ProEenKeer.jaarID
  @State private var bezig = false

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.sectie) {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          MeloOrb(stand: .rust, grootte: 56)
          Text("Melo Pro").font(.system(size: 26, weight: .bold))
        }
        Spacer()
        Button { sluit() } label: {
          Image(systemName: "xmark").font(.system(size: 13, weight: .semibold))
            .frame(width: 32, height: 32)
            .background(Color(nsColor: .quaternarySystemFill), in: .circle)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.cancelAction)
        .accessibilityLabel(L("Sluiten", "Close"))
      }
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        voordeel("doc.text", L("Onbeperkt papieren", "Unlimited papers"))
        voordeel("shippingbox", L("Pakketten volgen", "Track parcels"))
        voordeel("clock.arrow.circlepath", L("Onbeperkt vaste taken", "Unlimited recurring tasks"))
        voordeel("iphone", L("Ook op je iPhone", "On your iPhone too"))
        voordeel("star", L("Nieuwe functies als eerste", "New features first"))
      }
      VStack(spacing: Ruimte.groep) {
        plan(id: Self.jaarID, titel: L("Jaar", "Year"), onder: jaarOnder, prijs: jaarPerMaand)
        plan(id: Self.maandID, titel: L("Maand", "Month"), onder: L("7 dagen gratis", "7 days free"),
             prijs: maand.map { "\($0.displayPrice) / " + L("mnd", "mo") } ?? "€9,99 / " + L("mnd", "mo"))
      }
      VStack(spacing: Ruimte.bij) {
        HoofdKnop(titel: bezig ? L("Even geduld…", "One moment…") : L("Neem Pro", "Get Pro")) { Task { await koop() } }
          .disabled(bezig)
        Button(L("Niet nu", "Not now")) { sluit() }.buttonStyle(.plain).font(.system(size: 13, weight: .medium)).padding(Ruimte.bij)
        Text(L("Verlengt vanzelf. Opzeggen kan altijd.", "Renews automatically. Cancel anytime.")).font(.system(size: 11)).foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity)
    }
    .padding(Ruimte.sectie)
    .frame(width: 480)
    .task { await laad() }
    .onAppear { EersteStartOpslag.zet(EersteStartOpslag.proGetoondSleutel, true) }
  }

  private var jaarOnder: String {
    guard let jaar else { return L("€59,99 het eerste jaar", "€59.99 the first year") }
    if let intro = jaar.subscription?.introductoryOffer, intro.paymentMode == .payUpFront {
      return L("\(intro.displayPrice) het eerste jaar", "\(intro.displayPrice) the first year")
    }
    return L("\(jaar.displayPrice) per jaar", "\(jaar.displayPrice) per year")
  }

  private var jaarPerMaand: String {
    guard let jaar else { return "€5 / " + L("mnd", "mo") }
    let basis: Decimal
    if let intro = jaar.subscription?.introductoryOffer, intro.paymentMode == .payUpFront { basis = intro.price } else { basis = jaar.price }
    let perMaand = (basis / 12 as NSDecimalNumber).doubleValue.rounded()
    return jaar.priceFormatStyle.precision(.fractionLength(0)).format(Decimal(perMaand)) + " / " + L("mnd", "mo")
  }

  private func voordeel(_ symbool: String, _ tekst: String) -> some View {
    HStack(spacing: Ruimte.groep) {
      Image(systemName: symbool).foregroundStyle(Color(red: 0.04, green: 0.37, blue: 0.84)).frame(width: 24)
      Text(tekst)
    }
  }

  private func plan(id: String, titel: String, onder: String, prijs: String) -> some View {
    let aan = keuze == id
    return Button { keuze = id } label: {
      HStack(spacing: Ruimte.groep) {
        Circle()
          .strokeBorder(aan ? Color.primary : Color.secondary.opacity(0.5), lineWidth: aan ? 7 : 2)
          .frame(width: 22, height: 22)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(titel).font(.system(size: 14, weight: .semibold))
          Text(onder).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        Spacer()
        Text(prijs).font(.system(size: 14, weight: .semibold))
      }
      .padding(Ruimte.groep)
      .background(RoundedRectangle(cornerRadius: 16).strokeBorder(aan ? Color.primary : Color.secondary.opacity(0.3), lineWidth: aan ? 2 : 1))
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
      Plus.gedeeld.ververs()
      sluit()
    }
  }

  private func sluit() {
    EersteStartOpslag.zet(EersteStartOpslag.proGetoondSleutel, true)
    klaar()
  }
}
#endif

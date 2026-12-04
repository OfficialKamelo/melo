// Melo Pro (1.1; 21 okt: "we doen dit bij Plus", "en gratis krijgt Wikipedia", "plannen doen we ook bij gratis").
// Een abonnement via de App Store (StoreKit 2). Plus geeft:
// - mails maken: Melo schrijft de mail en zet hem klaar in je mail-app, jij verstuurt (Mailen.swift);
// - Mijn papieren: brieven, uitslagen en rekeningen bewaren op deze iPhone, en Melo zoekt erin (Papieren.swift, 22 okt).
// Plannen in Apple Agenda en Herinneringen kan ook zonder Plus (Plannen.swift).
// Zoeken met Brave hoorde tot 26 okt bij Plus; sinds dan is het gratis voor iedereen (Zoeken.swift, zoek-relay/), en de
// aankoop gaat niet meer mee naar zoek.kamelo.eu. Alles blijft op de iPhone. Geen account, geen naam.
// Producten in App Store Connect (abonnementsgroep "Melo Pro"), prijzen van 15 nov:
// - eu.kamelo.melo.plus.maand: € 9,99 per maand, 7 dagen gratis.
// - eu.kamelo.melo.plus.jaar: € 99,99 per jaar vooruit; ook Apples "Monthly with 12-Month Commitment" à € 8,99 per maand
//   (iOS 26.4+, niet in de VS en Singapore). Het eerste jaar is een introductieaanbod per betaalplan: € 59,99 vooruit
//   voor 1 jaar, of € 5,49 per maand voor 12 maanden. Geen gratis proef op het jaarproduct.
// Het scherm leest alle prijzen en aanbiedingen uit StoreKit (per betaalplan via PricingTerms op iOS 26.4+, anders
// subscription.introductoryOffer voor vooruit). Zonder recht op het aanbod staan de gewone prijzen er.
// Melo.storekit heeft het 12-maandenplan nog niet: de editor van Xcode 26.5 kent het wel (Billing Plan, "Monthly with
// 12-Month Commitment"), maar de precieze JSON-sleutels zijn niet gedocumenteerd. Voeg het toe in Xcode (Melo.storekit ›
// Melo Pro jaar › Billing Plans, met het aanbod van € 5,49) om de rij in de simulator te zien. Zonder dat plan: jaar en maand.
// Proef: `-plus` doet alsof Plus aan staat (voor screenshots en de simulator).
import SwiftUI
import StoreKit

@MainActor final class Plus: ObservableObject {
  static let gedeeld = Plus()
  /// 2 dec: plus.maand en plus.jaar zijn uit App Store Connect verwijderd. Nu dezelfde drie als Melo Cloud (KluisToegang).
  static let producten = KluisToegang.producten
  /// Is Plus te koop in deze build? Alleen met de vlag MELO_PLUS (project.yml), als de abonnementen in App Store Connect staan.
  /// 1.1 gaat zonder (22 okt: "Nu gratis, Plus later"): geen Plus-scherm, Mijn papieren, taken of tips over Plus.
#if MELO_PLUS
  nonisolated static let teKoop = true
#else
  nonisolated static let teKoop = false
#endif

  @Published private(set) var actief = false
  /// melo://pro (App.swift): het koopscherm openen. De QR-code bij Remote control op de Mac wijst hierheen (31 okt).
  @Published var toonScherm = false
  @Published private(set) var aanbod: [Product] = []
  /// De keuzes op het koopscherm (jaar, 12 maanden, maand), met prijzen uit StoreKit. Leeg tot het aanbod geladen is.
  @Published private(set) var opties: [Optie] = []
  enum Keuze { case jaar, jaarPerMaand, maand }
  struct Optie: Identifiable, Equatable {
    let keuze: Keuze
    let product: Product
    var id: Keuze { keuze }
    /// Grote prijs rechts: "€ 59,99 het eerste jaar" met introductieprijs, anders "€ 99,99 per jaar".
    let prijs: String
    /// Kleine regel eronder: "daarna € 99,99 per jaar", "≈ € 8 per maand", "€ 107,88 in totaal" of niets.
    let onder: String?
    /// "1 week gratis" als dit Apple-account recht heeft op een gratis proef van deze keuze.
    let proef: String?
    /// Er staat een eerste prijs (geen proef) die lager is dan de gewone prijs.
    let intro: Bool
  }
  @Published private(set) var bezig = false
  /// Het aanbod laden lukte niet (geen netwerk, App Store niet bereikbaar): het scherm toont dan "Opnieuw proberen".
  @Published private(set) var laadFout = false
  @Published var melding: String?
  private var jws: String?
  private var luisteraar: Task<Void, Never>?

  private init() {
    // Aankopen die buiten de app gebeuren (verlengen, opzeggen, terugbetalen, Delen met gezin) komen hier binnen.
    luisteraar = Task { [weak self] in
      for await u in StoreKit.Transaction.updates {
        if case .verified(let t) = u { await t.finish() }
        await self?.ververs()
      }
    }
    Task { await ververs() }
  }

  /// Kijkt bij de App Store wat er nu loopt. Alleen een door Apple bevestigde, niet terugbetaalde aankoop telt.
  /// Geen eigen check op de vervaldatum: currentEntitlements laat verlopen abonnementen al weg, maar houdt wie in de
  /// respijtperiode van Apple zit (betaling mislukt, Apple probeert opnieuw). Die houdt Plus, zoals Apple vraagt.
  func ververs() async {
    var gevonden: String?
    for await r in StoreKit.Transaction.currentEntitlements {
      guard case .verified(let t) = r, Self.producten.contains(t.productID), t.revocationDate == nil else { continue }
      gevonden = r.jwsRepresentation
    }
    jws = gevonden
    actief = gevonden != nil
#if DEBUG
    // Proef: doen alsof Plus aan staat. Alleen in Debug; een release-build kent dit argument niet (App Store 2.5.19).
    if Proef.args.contains("-plus") { actief = true }
#endif
  }

  /// De aankoop zoals Apple hem tekende, of nil zonder Plus (WhatsApp.swift: meer vragen per dag).
  func aankoop() async -> String? {
    await ververs()
    return jws
  }

  func laadAanbod() async {
    guard aanbod.isEmpty else { return }
    laadFout = false
    let p = (try? await Product.products(for: Self.producten)) ?? []
    // Niets terug: geen lege lijst onthouden (dan bleef het scherm eeuwig "Even laden…"), maar een knop om het opnieuw te proberen.
    guard !p.isEmpty else { laadFout = true; return }
    // 29 nov (canvas v146): alleen het maandabonnement aanbieden; een gekocht jaarabonnement telt nog wel (producten).
    aanbod = p.filter { $0.id != Self.jaarID }.sorted { $0.price < $1.price }
    // Apple kijkt per abonnementsgroep: wie al eens een introductieaanbod in "Melo Pro" had, krijgt er geen meer.
    let mag = await p.first?.subscription?.isEligibleForIntroOffer ?? false
    var o: [Optie] = []
    if let jaar = aanbod.first(where: { $0.id == Self.jaarID }), let s = jaar.subscription {
      var vooruit = s.introductoryOffer
      var perMaand: (termijn: String, totaal: String, aanbod: Product.SubscriptionOffer?)?
      if #available(iOS 26.4, *) {
        // Per betaalplan een eigen introductieaanbod (PricingTerms.subscript(offers:)).
        if let t = s.pricingTerms.first(where: { $0.billingPlanType == .upFront }) { vooruit = t[offers: .introductory].first }
        if let t = s.pricingTerms.first(where: { $0.billingPlanType == .monthly }) {
          perMaand = (t.billingDisplayPrice, t.commitmentInfo.displayPrice, t[offers: .introductory].first)
        }
      }
      o.append(Self.optie(.jaar, jaar, gewoon: jaar.displayPrice, periode: s.subscriptionPeriod,
                          zonder: Self.perMaandOngeveer(jaar), aanbod: mag ? vooruit : nil))
      if let m = perMaand {
        o.append(Self.optie(.jaarPerMaand, jaar, gewoon: m.termijn, periode: .monthly,
                            zonder: m.totaal + L(" in totaal", " in total", " insgesamt"), aanbod: mag ? m.aanbod : nil))
      }
    }
    if let maand = aanbod.first(where: { $0.id == Self.maandID }), let s = maand.subscription {
      o.append(Self.optie(.maand, maand, gewoon: maand.displayPrice, periode: s.subscriptionPeriod,
                          zonder: nil, aanbod: mag ? s.introductoryOffer : nil))
    }
    opties = o
  }

  /// Eén keuze opbouwen. Met een betaald introductieaanbod staat die prijs groot en de gewone prijs klein ("daarna …");
  /// met een gratis proef blijft de gewone prijs groot en komt de proef in blauw erbij.
  private static func optie(_ k: Keuze, _ p: Product, gewoon: String, periode: Product.SubscriptionPeriod,
                            zonder: String?, aanbod: Product.SubscriptionOffer?) -> Optie {
    let gewoonTekst = gewoon + periodeTekst(periode)
    guard let a = aanbod else { return Optie(keuze: k, product: p, prijs: gewoonTekst, onder: zonder, proef: nil, intro: false) }
    switch a.paymentMode {
    case .freeTrial:
      return Optie(keuze: k, product: p, prijs: gewoonTekst, onder: zonder, proef: proefTekst(a), intro: false)
    case .payUpFront:
      return Optie(keuze: k, product: p, prijs: a.displayPrice + " " + eerste(a.period, a.periodCount),
                   onder: L("daarna ", "then ", "danach ") + gewoonTekst, proef: nil, intro: true)
    case .payAsYouGo:
      return Optie(keuze: k, product: p, prijs: a.displayPrice + periodeTekst(a.period) + " " + eerste(a.period, a.periodCount),
                   onder: L("daarna ", "then ", "danach ") + gewoonTekst, proef: nil, intro: true)
    default:
      return Optie(keuze: k, product: p, prijs: gewoonTekst, onder: zonder, proef: nil, intro: false)
    }
  }

  /// "het eerste jaar", "de eerste 3 maanden": hoe lang de eerste prijs geldt.
  static func eerste(_ periode: Product.SubscriptionPeriod, _ aantal: Int) -> String {
    let n = periode.value * max(aantal, 1)
    switch periode.unit {
    case .year where n == 1, .month where n == 12:
      return L("het eerste jaar", "the first year", "im ersten Jahr")
    case .year: return L("de eerste \(n) jaar", "the first \(n) years", "in den ersten \(n) Jahren")
    case .month where n == 1: return L("de eerste maand", "the first month", "im ersten Monat")
    case .month: return L("de eerste \(n) maanden", "the first \(n) months", "in den ersten \(n) Monaten")
    case .week: return L("de eerste \(n) weken", "the first \(n) weeks", "in den ersten \(n) Wochen")
    default: return L("de eerste \(n) dagen", "the first \(n) days", "in den ersten \(n) Tagen")
    }
  }

  static let maandID = "eu.kamelo.melo.pro.maand"
  /// Er is geen jaarabonnement meer (2 dec); het id bestaat niet, dus de jaarrij blijft weg.
  static let jaarID = "eu.kamelo.melo.pro.jaar-bestaat-niet"

  /// `perMaand`: het jaarproduct kopen met maandelijkse betaling en 12 maanden vast (Product.PurchaseOption.billingPlanType).
  func koop(_ p: Product, perMaand: Bool = false) async {
    bezig = true
    defer { bezig = false }
    var opties: Set<Product.PurchaseOption> = []
    if perMaand, #available(iOS 26.4, *) { opties.insert(.billingPlanType(.monthly)) }
    do {
      switch try await p.purchase(options: opties) {
      case .success(let r):
        if case .verified(let t) = r { await t.finish() }
        await ververs()
        _ = await KluisToegang.zorg(dwing: true)   // 2 dec: meteen Melo Cloud
      case .pending:
        melding = L("Je aankoop wacht nog op goedkeuring.", "Your purchase is waiting for approval.", "Dein Kauf wartet noch auf Bestätigung.")
      case .userCancelled:
        break
      @unknown default:
        break
      }
    } catch {
      melding = L("Kopen lukte niet. Probeer het later nog eens.", "The purchase didn’t work. Please try again later.", "Der Kauf hat nicht geklappt. Versuch es später noch einmal.")
    }
  }

  /// "Aankopen herstellen" (verplicht voor App Review): op een nieuwe iPhone of na opnieuw installeren.
  func herstel() async {
    bezig = true
    defer { bezig = false }
    try? await AppStore.sync()
    await ververs()
    if !actief {
      melding = L("Geen Melo Pro gevonden bij dit Apple-account.", "No Melo Pro found for this Apple Account.", "Kein Melo Pro für diesen Apple Account gefunden.")
    }
  }

  /// "1 week gratis", bij een gratis proefperiode.
  static func proefTekst(_ o: Product.SubscriptionOffer) -> String {
    let n = o.period.value
    switch o.period.unit {
    case .day where n == 14: return L("2 weken gratis", "2 weeks free", "2 Wochen gratis")
    case .day: return n == 7 ? L("1 week gratis", "1 week free", "1 Woche gratis") : L("\(n) dagen gratis", "\(n) days free", "\(n) Tage gratis")
    case .week: return n == 1 ? L("1 week gratis", "1 week free", "1 Woche gratis") : L("\(n) weken gratis", "\(n) weeks free", "\(n) Wochen gratis")
    case .month: return n == 1 ? L("1 maand gratis", "1 month free", "1 Monat gratis") : L("\(n) maanden gratis", "\(n) months free", "\(n) Monate gratis")
    default: return L("Eerst gratis", "Free at first", "Zuerst gratis")
    }
  }

  /// "≈ € 5 per maand" onder de jaarprijs, uit de prijs van de App Store (nooit vast in de code).
  static func perMaandOngeveer(_ p: Product) -> String {
    "≈ " + (p.price / 12).formatted(p.priceFormatStyle.precision(.fractionLength(0))) + L(" per maand", " per month", " pro Monat")
  }

  /// " per maand" of " per jaar", achter een prijs.
  static func periodeTekst(_ p: Product.SubscriptionPeriod) -> String {
    switch p.unit {
    case .year: return L(" per jaar", " per year", " pro Jahr")
    case .month: return L(" per maand", " per month", " pro Monat")
    case .week: return L(" per week", " per week", " pro Woche")
    default: return ""
    }
  }
}

/// Het scherm van Melo Pro (vanuit Over jou, en vanuit een kaart als iets alleen met Plus kan).
/// De teksten zijn een voorstel: marketing, eerst langs de maker.
struct PlusScherm: View {
  @ObservedObject private var plus = Plus.gedeeld
  @Environment(\.dismiss) private var dismiss
  @State private var beheren = false
  /// Jaar staat standaard aan (15 nov).
  @State private var gekozen: Plus.Keuze = .jaar
  private var gekozenOptie: Plus.Optie? { plus.opties.first { $0.keuze == gekozen } }

  /// Eén keuze: titel, proef in blauw, prijs rechts, een kleine regel eronder. Tik = kiezen, de knop eronder koopt.
  private func keuzeRij(_ o: Plus.Optie) -> some View {
    let k = o.keuze
    let titel: String
    switch k {
    case .jaar: titel = L("Jaar", "Year", "Jahr")
    case .jaarPerMaand: titel = L("12 maanden", "12 months", "12 Monate")
    case .maand: titel = L("Maand", "Month", "Monat")
    }
    return Button { gekozen = k } label: {
      HStack(spacing: Ruimte.groep) {
        Image(systemName: gekozen == k ? "checkmark.circle.fill" : "circle")
          .font(.system(size: meeschalend(20))).foregroundStyle(gekozen == k ? MeloGezicht.blauw : Color.secondary)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(titel).foregroundStyle(Color.primary)
          if let proef = o.proef {
            Text(proef).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloGezicht.blauw)
          }
        }
        Spacer()
        VStack(alignment: .trailing, spacing: Ruimte.tegen) {
          Text(o.prijs).fontWeight(.semibold).foregroundStyle(Color.primary).multilineTextAlignment(.trailing)
          if let onder = o.onder {
            Text(onder).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
          }
        }
      }
    }
    .disabled(plus.bezig)
    .accessibilityAddTraits(gekozen == k ? .isSelected : [])
  }

  private var privacy: URL { URL(string: L("https://kamelo.eu/nl/privacy", "https://kamelo.eu/privacy", "https://kamelo.eu/de/privacy"))! }
  /// De standaard gebruiksvoorwaarden van Apple (EULA), zoals App Review vraagt bij een abonnement.
  private let voorwaarden = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

  var body: some View {
    NavigationStack {
      List {
        Section {
          VStack(alignment: .leading, spacing: Ruimte.bij) {
            Text("Melo Pro").font(.system(size: meeschalend(30), weight: .bold))
            Text(L("Meer dingen voor je regelen, en het blijft van jou.", "More done for you, and it stays yours.", "Mehr für dich erledigt, und es bleibt deins."))
              .foregroundStyle(.secondary)
          }
          .padding(.vertical, Ruimte.bij)
        }
        Section {
          PlusRegel(teken: "envelope.fill", titel: L("Mails maken", "Write emails", "E-Mails schreiben"),
                    tekst: L("Melo schrijft de mail en zet hem klaar in je mail-app. Jij leest hem na en verstuurt.",
                             "Melo writes the email and opens it in your mail app. You check it and send it.",
                             "Melo schreibt die E-Mail und öffnet sie in deiner Mail-App. Du liest sie und schickst sie ab."))
          PlusRegel(teken: "tray.full.fill", titel: L("Mijn papieren", "My papers", "Meine Papiere"),
                    tekst: L("Bewaar brieven, uitslagen en rekeningen op je iPhone. Melo zoekt erin als je ernaar vraagt.",
                             "Keep letters, results and bills on your iPhone. Melo searches them when you ask.",
                             "Speichere Briefe, Befunde und Rechnungen auf deinem iPhone. Melo sucht darin, wenn du fragst."))
#if MELO_WHATSAPP
          PlusRegel(teken: "laptopcomputer.and.iphone", titel: "Remote control",
                    tekst: L("Je Mac thuis doet het werk, jij appt Melo in WhatsApp wat er moet gebeuren.",
                             "Your Mac at home does the work, you tell Melo what to do in WhatsApp.",
                             "Dein Mac zu Hause erledigt die Arbeit, du sagst Melo in WhatsApp, was zu tun ist."))
#endif
          PlusRegel(teken: "calendar", titel: L("Plannen", "Planning", "Planen"),
                    tekst: L("Afspraken en herinneringen in Apple Agenda. Dit kan ook zonder Pro.",
                             "Events and reminders in Apple Calendar. Also without Pro.",
                             "Termine und Erinnerungen im Apple Kalender. Geht auch ohne Pro."))
        } footer: {
          Text(L("Je gesprekken en Over jou blijven op je iPhone, ook met Pro.", "Your chats and About you stay on your iPhone, also with Pro.", "Deine Gespräche und Über dich bleiben auf deinem iPhone, auch mit Pro."))
        }

        if plus.actief {
          Section {
            Label(L("Melo Pro staat aan", "Melo Pro is on", "Melo Pro ist aktiv"), systemImage: "checkmark.seal.fill").foregroundStyle(MeloGezicht.blauw)
            Button(L("Abonnement beheren", "Manage subscription", "Abo verwalten")) { beheren = true }
          }
        } else {
          Section {
            if plus.aanbod.isEmpty && plus.laadFout {
              Text(L("Melo Pro kon niet laden. Kijk of je internet hebt.", "Melo Pro couldn’t load. Check your internet connection.", "Melo Pro konnte nicht laden. Prüf deine Internetverbindung."))
                .foregroundStyle(.secondary)
              Button(L("Opnieuw proberen", "Try again", "Erneut versuchen")) { Task { await plus.laadAanbod() } }
            } else if plus.aanbod.isEmpty {
              HStack { ProgressView(); Text(L("Even laden…", "Loading…", "Wird geladen…")).foregroundStyle(.secondary) }
            }
            ForEach(plus.opties) { keuzeRij($0) }
            if let o = gekozenOptie {
              Button {
                Task { await plus.koop(o.product, perMaand: o.keuze == .jaarPerMaand) }
              } label: {
                Text(o.proef != nil ? L("Probeer gratis", "Try for free", "Gratis testen") : L("Doorgaan", "Continue", "Weiter"))
                  .fontWeight(.semibold).frame(maxWidth: .infinity)
              }
              .disabled(plus.bezig)
              .accessibilityIdentifier("koop-\(o.product.id)\(o.keuze == .jaarPerMaand ? "-12mnd" : "")")
            }
            Button(L("Aankopen herstellen", "Restore purchases", "Käufe wiederherstellen")) { Task { await plus.herstel() } }
              .disabled(plus.bezig)
          } footer: {
            Text((!plus.opties.contains { $0.keuze == .jaarPerMaand } ? "" : L("12 maanden: je betaalt elke maand en zit een jaar vast. ",
                                                     "12 months: you pay every month and commit for a year. ",
                                                     "12 Monate: du zahlst monatlich und bindest dich für ein Jahr. "))
                 + (!plus.opties.contains { $0.intro } ? "" : L("De prijs van het eerste jaar geldt één keer per Apple-account. Daarna betaal je de gewone prijs. ",
                                                              "The first-year price applies once per Apple Account. After that you pay the regular price. ",
                                                              "Der Preis im ersten Jahr gilt einmal pro Apple Account. Danach zahlst du den normalen Preis. "))
                 + (!plus.opties.contains { $0.proef != nil } ? "" : L("Na de gratis periode begint het abonnement vanzelf, tenzij je eerder opzegt. ",
                                              "After the free period the subscription starts by itself, unless you cancel before. ",
                                              "Nach der Gratiszeit beginnt das Abo von selbst, außer du kündigst vorher. "))
                 + L("Het abonnement verlengt automatisch tot je het opzegt, uiterlijk 24 uur voor het einde van de periode. Opzeggen kan in Instellingen › je naam › Abonnementen.",
                   "The subscription renews automatically until you cancel, at least 24 hours before the end of the period. Cancel anytime in Settings › your name › Subscriptions.",
                   "Das Abo verlängert sich automatisch, bis du es kündigst, spätestens 24 Stunden vor Ende des Zeitraums. Kündigen kannst du in Einstellungen › dein Name › Abonnements."))
          }
        }


        Section {
          Link(L("Gebruiksvoorwaarden (EULA)", "Terms of Use (EULA)", "Nutzungsbedingungen (EULA)"), destination: voorwaarden)
          Link(L("Privacybeleid", "Privacy policy", "Datenschutzerklärung"), destination: privacy)
        }
      }
      .listStyle(.insetGrouped)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { dismiss() }.fontWeight(.semibold) }
      }
      .task { await plus.laadAanbod(); await plus.ververs() }
      .manageSubscriptionsSheet(isPresented: $beheren)
      .alert(plus.melding ?? "", isPresented: Binding(get: { plus.melding != nil }, set: { if !$0 { plus.melding = nil } })) {
        Button("OK", role: .cancel) {}
      }
    }
  }
}

private struct PlusRegel: View {
  let teken: String, titel: String, tekst: String
  var body: some View {
    HStack(alignment: .top, spacing: Ruimte.groep) {
      Image(systemName: teken).font(.system(size: meeschalend(20))).foregroundStyle(MeloGezicht.blauw).frame(width: 28)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(titel).font(.system(size: meeschalend(17), weight: .semibold))
        Text(tekst).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      }
    }
    .padding(.vertical, Ruimte.tegen)
  }
}

extension ProGrens {
  /// Telt als Pro voor de grenzen (ProGrens.swift, 17 nov): Pro gekocht, of een bouw waarin Pro niet te koop is (dan geen grens).
  @MainActor static var nu: Bool { !Plus.teKoop || Plus.gedeeld.actief }
}

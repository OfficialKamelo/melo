// De kaart "Zal ik dit elke ochtend doen?" onder het antwoord (29 nov 2026, canvas Melo strakker v109, bord 13). De regels staan
// in Gedeeld/Automatiseren.swift; hier alleen wie de klus aanzet (KlusAanzetter) en hoe de kaart eruitziet.
// - Ja zet een bestaande automatisering aan die al gekeurd is: Netjes houden (mail naar Archief in Outlook, Poort.netjesHouden,
//   met Zet terug), Je dag (de dagstart) of Je nieuws (App/JeNieuws.swift). Melo verstuurt, wist, betaalt en zegt nooit
//   vanzelf iets op.
// - Zet terug: elke sleutel terug op zijn oude waarde.
import SwiftUI

/// Zet de klussen echt aan en terug, met de schakelaars die er al zijn.
@MainActor struct KlusAanzetter: KlusUitvoerder {
  private var d: UserDefaults { .standard }

  func kan(_ k: Klus) -> Bool {
    switch k {
    // Netjes houden kan alleen in Outlook, met schrijfrechten (MailVoorstellen.opruimenAan zonder de schakelaar).
    case .mailOpruimen: d.bool(forKey: Microsoft.schrijfSleutel) && ConnectorDienst.outlook.aan
    case .jeDag: true
#if MELO_ZOEKEN
    case .nieuws: OchtendNieuws.gedeeld.keuze.gekozen
#else
    case .nieuws: false
#endif
    }
  }

  func staatAan(_ k: Klus) -> Bool {
    switch k {
    case .mailOpruimen: MailVoorstellen.opruimenAan
    case .jeDag: d.bool(forKey: ProactiefInstelling.dagstart)
#if MELO_ZOEKEN
    case .nieuws: OchtendNieuws.aan
#else
    case .nieuws: false
#endif
    }
  }

  /// De sleutels die bij een klus horen: wat Ja verandert en Zet terug terugzet.
  private func sleutels(_ k: Klus) -> [String] {
    switch k {
    case .mailOpruimen: [MailVoorstellen.opruimSleutel, MailVoorstellen.opruimTijdSleutel]
    case .jeDag: [ProactiefInstelling.dagstart, ProactiefInstelling.uur, ProactiefInstelling.minuut]
    case .nieuws: [OchtendNieuwsSleutel.aan, OchtendNieuwsSleutel.minuut]
    }
  }

  private func waarde(_ s: String) -> Int? {
    guard let o = d.object(forKey: s) else { return nil }
    if let b = o as? Bool { return b ? 1 : 0 }
    return o as? Int
  }

  func zetAan(_ k: Klus, minuut: Int) async -> KlusVoorheen {
    var oud: [String: Int?] = [:]
    for s in sleutels(k) { oud[s] = waarde(s) }
    switch k {
    case .mailOpruimen:
      d.set(true, forKey: MailVoorstellen.opruimSleutel); d.set(minuut, forKey: MailVoorstellen.opruimTijdSleutel)
      TakenLijst.gedeeld.plan()
    case .jeDag:
      await TakenLijst.gedeeld.zetDagstart(uur: minuut / 60, minuut: minuut % 60)
    case .nieuws:
#if MELO_ZOEKEN
      await OchtendNieuws.gedeeld.zetAan(minuut: minuut)
#endif
    }
    return KlusVoorheen(klus: k, waarden: oud)
  }

  func zetTerug(_ v: KlusVoorheen) async {
    for (s, w) in v.waarden {
      if let w {
        // De aan-schakelaars waren Bool; de tijden Int.
        if s == MailVoorstellen.opruimSleutel || s == ProactiefInstelling.dagstart || s == OchtendNieuwsSleutel.aan { d.set(w == 1, forKey: s) }
        else { d.set(w, forKey: s) }
      } else { d.removeObject(forKey: s) }
    }
    TakenLijst.gedeeld.objectWillChange.send()
    TakenLijst.gedeeld.plan()
  }
}

/// De kaart onder het laatste antwoord (bord 13): vraag, uitleg, Ja en Nee. Na Ja één regel met Zet terug; na Nee één zin.
struct AutomatiseerKaart: View {
  @ObservedObject private var a = Automatiseren.gedeeld
  /// Bekijk op de klaar-kaart: Gepland openen (Chat zet takenOpen).
  var bekijk: (() -> Void)? = nil

  /// De foto bij een klus (30 nov, canvas: klus als fotokaart).
  static func foto(_ k: Klus) -> String {
    switch k { case .mailOpruimen: "TegelMail"; case .jeDag: "TegelWeek"; case .nieuws: "TegelTekst" }
  }
  private func fotoVak(_ k: Klus) -> some View {
    StrakFotoVoorraad.beeld(Self.foto(k)).resizable().scaledToFill().frame(width: 56, height: 56)
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
  }

  var body: some View {
    Group {
      switch a.stand {
      case .voorstel(let v)?:
        VStack(alignment: .leading, spacing: Spacing.m16) {
          HStack(alignment: .top, spacing: Spacing.m16) {
          fotoVak(v.klus)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(v.vraag).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
            Text(v.uitleg).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
          }
          }
          HStack(spacing: Ruimte.bij) {
            Button { Task { await a.ja() } } label: {
              Text(v.jaKnop).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.opHoofd)
                .frame(maxWidth: .infinity).frame(height: 44).background(MeloKleur.hoofd, in: Capsule())
            }
            .buttonStyle(KaalKnop()).accessibilityIdentifier("automatiseerJa")
            Button { withAnimation(Beweging.snel) { a.nee() } } label: {
              Text(L("Nee", "No", "Nein")).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
                .padding(.horizontal, Spacing.l24).frame(height: 44).background(MeloKleur.knop, in: Capsule())
            }
            .buttonStyle(KaalKnop()).accessibilityIdentifier("automatiseerNee")
          }
        }
        .padding(Spacing.m16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(MeloKleur.vlak))
        .transition(Beweging.komt(.opacity.combined(with: .move(edge: .bottom))))
      case .gepland(let v)?:
        HStack(spacing: Spacing.m16) {
          fotoVak(v.klus)
            .overlay(alignment: .bottomTrailing) {
              Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(MeloKleur.opHoofd)
                .frame(width: 20, height: 20).background(MeloKleur.hoofd, in: Circle()).offset(x: 4, y: 4).accessibilityHidden(true)
            }
          VStack(alignment: .leading, spacing: Spacing.xs4) {
            Text(v.gepland).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
            Text(v.klus.uitzetten)
              .font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          VStack(spacing: Spacing.s8) {
          if let bekijk {
            Button(action: bekijk) {
              Text(L("Bekijk", "View", "Ansehen")).font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(MeloKleur.opHoofd)
                .padding(.horizontal, Spacing.m16).frame(height: 32).background(MeloKleur.hoofd, in: Capsule())
            }
            .buttonStyle(KaalKnop()).accessibilityIdentifier("automatiseerBekijk")
          }
          Button { Task { await a.zetTerug() } } label: {
            Text(L("Zet terug", "Undo", "Rückgängig")).font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
              .padding(.horizontal, Spacing.m16).frame(height: 32).background(MeloKleur.knop, in: Capsule())
          }
          .buttonStyle(KaalKnop()).accessibilityIdentifier("automatiseerTerug")
          }
        }
        .padding(Spacing.m16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(MeloKleur.vlak))
        .accessibilityElement(children: .contain)
      case .nee?:
        Text(L("Goed. Ik vraag het niet meer.", "OK. I won't ask again.", "Gut. Ich frage nicht mehr."))
          .font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs)
      case nil:
        EmptyView()
      }
    }
    .onAppear { if a.uitvoerder == nil { a.uitvoerder = KlusAanzetter() } }
  }
}

/// Je nieuws vanuit plekken die ook zonder MELO_ZOEKEN bouwen (achtergrond, melding, menu, wissen).
@MainActor enum NieuwsKijk {
  static func kijk() async {
#if MELO_ZOEKEN
    await OchtendNieuws.gedeeld.kijk()
#endif
  }
  nonisolated static func volgende() -> Date? {
#if MELO_ZOEKEN
    OchtendNieuws.volgende()
#else
    nil
#endif
  }
  static func open() {
#if MELO_ZOEKEN
    NieuwsOpener.gedeeld.open = true
#endif
  }
  static func wis() {
#if MELO_ZOEKEN
    OchtendNieuws.gedeeld.wis()
#endif
  }
}

#if !MELO_ZOEKEN
enum OchtendNieuwsSleutel { static let aan = "ochtendnieuws.aan", minuut = "ochtendnieuws.minuut" }
#endif

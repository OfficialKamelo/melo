// De kaart "Zal ik dit elke ochtend doen?" onder het antwoord (29 nov 2026, canvas Melo strakker v109, bord 13). De regels staan
// in Gedeeld/Automatiseren.swift; hier alleen wie de klus aanzet (KlusAanzetter) en hoe de kaart eruitziet.
// - Ja zet een bestaande automatisering aan die al gekeurd is: Netjes houden (mail naar Archief in Outlook, Poort.netjesHouden,
//   met Zet terug), Je dag (de dagstart) of Je nieuws (App/JeNieuws.swift). Melo verstuurt, wist, betaalt en zegt nooit
//   vanzelf iets op.
// - Zet terug: elke sleutel terug op zijn oude waarde.
import SwiftUI

private func meeschalend(_ s: CGFloat) -> CGFloat { (s * 0.9).rounded() }

/// Zet de klussen echt aan en terug, met de schakelaars die er al zijn.
@MainActor struct KlusAanzetter: KlusUitvoerder {
  private var d: UserDefaults { .standard }

  func kan(_ k: Klus) -> Bool {
    switch k {
    // Op de Mac ruimt Netjes houden op in Apple Mail, alleen in de versie van kamelo.eu (MELO_DIRECT).
#if MELO_DIRECT
    case .mailOpruimen: true
#else
    case .mailOpruimen: false
#endif
    // Je ochtend is op de Mac een pagina, geen melding op een tijd: daar valt niets aan te zetten.
    case .jeDag: false
    case .nieuws: OchtendNieuws.gedeeld.keuze.gekozen
    }
  }

  func staatAan(_ k: Klus) -> Bool {
    switch k {
    case .mailOpruimen: d.bool(forKey: Voorstellen.opruimAanSleutel)
    case .jeDag: false
    case .nieuws: OchtendNieuws.aan
    }
  }

  /// De sleutels die bij een klus horen: wat Ja verandert en Zet terug terugzet.
  private func sleutels(_ k: Klus) -> [String] {
    switch k {
    case .mailOpruimen: [Voorstellen.opruimAanSleutel, Voorstellen.opruimTijdSleutel]
    case .jeDag: []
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
      d.set(true, forKey: Voorstellen.opruimAanSleutel); d.set(minuut, forKey: Voorstellen.opruimTijdSleutel)
      Voorstellen.gedeeld.kijkNu()
    case .jeDag: break
    case .nieuws:
      await OchtendNieuws.gedeeld.zetAan(minuut: minuut)
    }
    return KlusVoorheen(klus: k, waarden: oud)
  }

  func zetTerug(_ v: KlusVoorheen) async {
    for (s, w) in v.waarden {
      if let w {
        // De aan-schakelaars waren Bool; de tijden Int.
        if s == Voorstellen.opruimAanSleutel || s == OchtendNieuwsSleutel.aan { d.set(w == 1, forKey: s) }
        else { d.set(w, forKey: s) }
      } else { d.removeObject(forKey: s) }
    }
    OchtendNieuws.gedeeld.objectWillChange.send()
  }
}

/// De kaart onder het laatste antwoord (bord 13): vraag, uitleg, Ja en Nee. Na Ja één regel met Zet terug; na Nee één zin.
struct AutomatiseerKaart: View {
  @ObservedObject private var a = Automatiseren.gedeeld

  var body: some View {
    Group {
      switch a.stand {
      case .voorstel(let v)?:
        VStack(alignment: .leading, spacing: 14) {
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(v.vraag).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
            Text(v.uitleg).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
          }
          HStack(spacing: Ruimte.bij) {
            Button { Task { await a.ja() } } label: {
              Text(v.jaKnop).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.opHoofd)
                .frame(maxWidth: .infinity).frame(height: 44).background(MeloKleur.hoofd, in: Capsule())
            }
            .buttonStyle(KaalKnop()).accessibilityIdentifier("automatiseerJa")
            Button { withAnimation(Beweging.snel) { a.nee() } } label: {
              Text(L("Nee", "No", "Nein")).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
                .padding(.horizontal, 20).frame(height: 44).background(MeloKleur.knop, in: Capsule())
            }
            .buttonStyle(KaalKnop()).accessibilityIdentifier("automatiseerNee")
          }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(MeloKleur.vlak))
        .transition(Beweging.komt(.opacity.combined(with: .move(edge: .bottom))))
      case .gepland(let v)?:
        HStack(spacing: 12) {
          Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy)).foregroundStyle(MeloKleur.opHoofd)
            .frame(width: 24, height: 24).background(MeloKleur.hoofd, in: Circle()).accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 2) {
            Text(v.gepland).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
            Text(v.klus.uitzetten)
              .font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          Button { Task { await a.zetTerug() } } label: {
            Text(L("Zet terug", "Undo", "Rückgängig")).font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
              .padding(.horizontal, 12).frame(height: 32).background(MeloKleur.knop, in: Capsule())
          }
          .buttonStyle(KaalKnop()).accessibilityIdentifier("automatiseerTerug")
        }
        .padding(18)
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

/// Je nieuws op de Mac: elke 5 minuten kijken of het tijd is (de app draait op de Mac door, ook met het venster dicht).
@MainActor enum NieuwsKijk {
  private static var loopt = false
  static func start() {
    guard !loopt else { return }
    loopt = true
    Task { while true { await OchtendNieuws.gedeeld.kijk(); try? await Task.sleep(for: .seconds(300)) } }
  }
}

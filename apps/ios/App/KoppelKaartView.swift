// De kaart "Koppel <connector>" in de chat (17 nov 2026, mockup goedgekeurd: borden 5 en 6). Logo, titel, één zin, Niet nu
// en Koppel (48 hoog). Ruimte 4/8/16/32. Groeit in met een veer van ~0,35 s, zonder beweging bij Beweging verminderen.
// Zonder UIKit-kleuren, zodat de toets hem zonder venster kan tekenen (ImageRenderer). De stand en de stroom: Gedeeld/KoppelKaart.swift. De chat (App/Chat.swift, koppelBij) zet hem en doet wat de knoppen vragen.
import SwiftUI

struct KoppelKaart: View {
  let k: KoppelKaartGegevens
  let koppel: () -> Void
  let nietNu: () -> Void
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  var body: some View {
    Group {
      if k.stand == .gekoppeld {
        // Na koppelen: één korte regel; daaronder komt het antwoord op je vraag.
        Label {
          Text(k.gekoppeld).font(.system(size: meeschalend(15), weight: .medium))
        } icon: {
          Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        }
        .accessibilityIdentifier("koppelGekoppeld")
      } else {
        kaart
      }
    }
    .frame(maxWidth: 360, alignment: .leading)
    .transition(minderBeweging ? .opacity : .scale(scale: 0.94, anchor: .topLeading).combined(with: .opacity))
    .animation(Beweging.groei, value: k.stand)
  }

  private var kaart: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      HStack(spacing: Ruimte.groep) {
        logo
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(k.titel).font(.system(size: meeschalend(17), weight: .semibold))
          Text(k.regel).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
        }
      }
      if k.stand == .mislukt {
        Text(KoppelKaartGegevens.mislukt).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      }
      HStack(spacing: Ruimte.bij) {
        Button(action: nietNu) {
          Text(KoppelKaartGegevens.nietNu).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary)
            .frame(maxWidth: .infinity).frame(height: 48)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.07)))
        }
        .buttonStyle(.plain).accessibilityIdentifier("koppelNietNu")
        Button(action: koppel) {
          ZStack {
            if k.stand == .bezig { ProgressView().controlSize(.small) }
            else { Text(k.knop).font(.system(size: meeschalend(16), weight: .semibold)) }
          }
          .foregroundStyle(.background)
          .frame(maxWidth: .infinity).frame(height: 48)
          .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary))
        }
        .buttonStyle(.plain).disabled(k.stand == .bezig).accessibilityIdentifier("koppelKnop")
      }
    }
    .padding(Ruimte.groep)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .accessibilityElement(children: .contain)
  }

  @ViewBuilder private var logo: some View {
    switch k.doel {
    case .dienst(let d): ConnectorTegel(dienst: d, maat: 40)
    default:
      let teken: String = { if case .systeem(let s) = k.doel { return s.icoon }; return k.doel == .notities ? "note.text" : k.doel == .pakketten ? "shippingbox.fill" : k.doel == .muziek ? "music.note" : "envelope.fill" }()
      Image(systemName: teken).font(.system(size: 18, weight: .semibold)).foregroundStyle(MeloGezicht.blauw)
        .frame(width: 40, height: 40)
        .background(RoundedRectangle(cornerRadius: 40 * 0.24, style: .continuous).fill(MeloGezicht.blauw.opacity(0.12)))
        .accessibilityHidden(true)
    }
  }
}

#if os(iOS)
/// De bestaande koppeling van een connector, voor de knop Koppel (gelijk aan ConnectorStaat.verbind, maar af te wachten).
/// iCloud Mail, GitHub en "je mail" gaan via de lijst Connectors (KoppelStroom.viaConnectors).
enum KoppelVerbind {
  @MainActor static func echt(_ doel: ConnectorDoel) async throws {
    switch doel {
    case .notities: KoppelSchakel.zet("notities", true)
    case .pakketten: KoppelSchakel.zet("pakketten", true)
    // Apple Music (17 nov): de schakelaar aan en pas nu, na jouw tik, de vraag van iOS. Nee: de kaart blijft (mislukt).
    case .muziek:
      KoppelSchakel.zet("muziek", true)
      guard await AppleMuziek.vraagToegang() == .toegestaan else { throw ConnectorFout.nietGeregistreerd }
    case .eenMailbox: throw ConnectorFout.nietGeregistreerd
    // Agenda, Herinneringen, Contacten, Foto's (2 dec): pas nu, na jouw tik, de vraag van iOS. Nee: de kaart blijft en wijst
    // daarna naar Instellingen (Chat.koppelKlaar).
    case .systeem(let s):
      guard await s.vraag() else { throw ConnectorFout.afgebroken }
    case .dienst(let d):
      guard d.klaar else { throw ConnectorFout.nietGeregistreerd }
      switch d {
      case .dropbox: try await Dropbox.verbind()
      case .googleAgenda, .googleDrive: try await Google.verbind(d)   // zoals ConnectorStaat.verbind
      case .ns: UserDefaults.standard.set(true, forKey: "connector.ns")
      case .icloud, .gmail, .github: throw ConnectorFout.nietGeregistreerd   // Gmail en iCloud: adres en app-wachtwoord bij Koppelingen
      case .outlook, .agenda, .onedrive, .todo:
        // Ook zonder bewaard adres opnieuw inloggen (14 nov), zoals ConnectorStaat.verbind.
        if !Sleutelhanger.echtIngelogd(.microsoft) { try await Microsoft.verbind() }
        for x in d.delen { ConnectorStand.zet(x, true) }
      }
    }
  }
}

/// Eerder nee gezegd: de instellingen van Melo in Instellingen (2 dec).
enum ToegangInstellingen {
  @MainActor static func open() {
    guard let u = URL(string: UIApplication.openSettingsURLString) else { return }
    UIApplication.shared.open(u)
  }
}
#endif

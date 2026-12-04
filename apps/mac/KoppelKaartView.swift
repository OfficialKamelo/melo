// De kaart "Koppel <connector>" in de chat (17 nov 2026, mockup goedgekeurd: borden 5 en 6). Logo, titel, één zin, Niet nu
// en Koppel (48 hoog). Ruimte 4/8/16/32. Groeit in met een veer van ~0,35 s, zonder beweging bij Beweging verminderen.
// Zonder platformkleuren, zodat de toets hem zonder venster kan tekenen (ImageRenderer). De stand en de stroom: Gedeeld/KoppelKaart.swift. De chat (App/Chat.swift, koppelBij) zet hem en doet wat de knoppen vragen.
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
          Text(k.gekoppeld).font(.system(size: 15, weight: .medium))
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
          Text(k.titel).font(.system(size: 17, weight: .semibold))
          Text(k.regel).font(.system(size: 15)).foregroundStyle(.secondary)
        }
      }
      if k.stand == .mislukt {
        Text(KoppelKaartGegevens.mislukt).font(.system(size: 13)).foregroundStyle(.secondary)
      }
      HStack(spacing: Ruimte.bij) {
        Button(action: nietNu) {
          Text(KoppelKaartGegevens.nietNu).font(.system(size: 16, weight: .medium)).foregroundStyle(.primary)
            .frame(maxWidth: .infinity).frame(height: 48)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.07)))
        }
        .buttonStyle(.plain).contentShape(Rectangle()).accessibilityIdentifier("koppelNietNu")
        Button(action: koppel) {
          ZStack {
            if k.stand == .bezig { ProgressView().controlSize(.small) }
            else { Text(k.knop).font(.system(size: 16, weight: .semibold)) }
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
      let teken: String = { if case .systeem(let s) = k.doel { return s.icoon }; return k.doel == .notities ? "note.text" : k.doel == .muziek ? "music.note" : "envelope.fill" }()
      Image(systemName: teken).font(.system(size: 18, weight: .semibold)).foregroundStyle(Color(hex: 0x1A8CFF))
        .frame(width: 40, height: 40)
        .background(RoundedRectangle(cornerRadius: 40 * 0.24, style: .continuous).fill(Color(hex: 0x1A8CFF).opacity(0.12)))
        .accessibilityHidden(true)
    }
  }
}

#if !TOETS
// Niet in de swiftc-toetsen: KoppelSchakel staat in Koppelingen.swift (de toets bootst de koppeling na).
/// De bestaande koppeling van een connector, voor de knop Koppel (gelijk aan ConnectorsOverzicht.verbind, maar af te wachten).
/// GitHub en "je mail" gaan via de pagina Connectors (KoppelStroom.viaConnectors).
enum KoppelVerbind {
  @MainActor static func echt(_ doel: ConnectorDoel) async throws {
    switch doel {
    case .notities: KoppelSchakel.zet("notities", true)
    // Apple Music (17 nov): de schakelaar Muziek aan (AppleScript werkt dan meteen) en pas nu, na jouw tik, de vraag van
    // macOS voor MusicKit. Nee daarop: de app Muziek blijft werken zoals eerst.
    case .muziek:
      KoppelSchakel.zet("muziek", true)
      _ = await AppleMuziek.vraagToegang()
    case .eenMailbox: throw ConnectorFout.nietGeregistreerd
    // Agenda, Herinneringen, Contacten, Foto's (2 dec): pas nu, na jouw tik, de vraag van macOS. Nee: de kaart blijft en wijst
    // daarna naar Instellingen (Chat.koppelKlaar).
    case .systeem(let s):
      guard await s.vraag() else { throw ConnectorFout.afgebroken }
    case .dienst(let d):
      guard d.klaar else { throw ConnectorFout.nietGeregistreerd }
      switch d {
      case .dropbox: try await Dropbox.verbind()
      case .ns: UserDefaults.standard.set(true, forKey: "connector.ns")
      case .github: throw ConnectorFout.nietGeregistreerd
      case .googleAgenda, .googleDrive: try await Google.verbind(d)   // zoals ConnectorsOverzicht.verbind
      case .outlook, .agenda, .onedrive, .todo:
        // Ook zonder bewaard adres opnieuw inloggen (14 nov), zoals ConnectorsOverzicht.verbind.
        if (Sleutelhanger.lees(.microsoft)?.account ?? "").isEmpty { try await Microsoft.verbind() }
        UserDefaults.standard.set(true, forKey: "connector.\(d.rawValue)")
      }
    }
  }
}

/// Eerder nee gezegd: het paneel in Systeeminstellingen › Privacy en beveiliging (2 dec).
enum ToegangInstellingen {
  @MainActor static func open(_ d: ConnectorDoel) {
    guard case .systeem(let s) = d, let u = s.instellingen else { return }
    NSWorkspace.shared.open(u)
  }
}
#else
/// In de swiftc-toetsen: Melo.swift noemt KoppelVerbind; de toets koppelt niets echt.
enum KoppelVerbind { @MainActor static func echt(_ doel: ConnectorDoel) async throws {} }
enum ToegangInstellingen { @MainActor static func open(_ d: ConnectorDoel) {} }
#endif

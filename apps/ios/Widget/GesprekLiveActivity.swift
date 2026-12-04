// Hoe de Live Activity van het spraakgesprek eruitziet (af-schermuit, 8 nov 2026): toegangsscherm en Dynamic Island. Een
// icoon in Melo-blauw, wat Melo doet, en een stopknop (StopGesprekIntent in GesprekActiviteit.swift). Geen tekst uit het
// gesprek: het toegangsscherm is voor iedereen te zien.
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct GesprekLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: GesprekAttributen.self) { ctx in
      GesprekSlotWeergave(stand: ctx.state.stand)
        .activityBackgroundTint(Color(.systemBackground).opacity(0.9))
        .activitySystemActionForegroundColor(.primary)
    } dynamicIsland: { ctx in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          GesprekIcoon(stand: ctx.state.stand, maat: 40).padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.center) {
          VStack(alignment: .leading, spacing: 2) {
            Text(GesprekTekst.titel(ctx.state.stand)).font(.headline)
            Text(GesprekTekst.uitleg).font(.caption).foregroundStyle(.secondary)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        DynamicIslandExpandedRegion(.trailing) {
          GesprekStopKnop().padding(.trailing, 4)
        }
      } compactLeading: {
        Image(systemName: GesprekTekst.icoon(ctx.state.stand)).foregroundStyle(MeloGezicht.blauw)
      } compactTrailing: {
        Text(GesprekTekst.kort(ctx.state.stand)).font(.caption2.weight(.semibold))
      } minimal: {
        Image(systemName: GesprekTekst.icoon(ctx.state.stand)).foregroundStyle(MeloGezicht.blauw)
      }
      .keylineTint(MeloGezicht.blauw)
    }
  }
}

private struct GesprekSlotWeergave: View {
  let stand: GesprekAttributen.Stand
  var body: some View {
    HStack(spacing: 12) {
      GesprekIcoon(stand: stand, maat: 44)
      VStack(alignment: .leading, spacing: 2) {
        Text(GesprekTekst.titel(stand)).font(.system(size: 17, weight: .semibold))
        Text(GesprekTekst.uitleg).font(.system(size: 14)).foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      GesprekStopKnop()
    }
    .padding(16)
  }
}

private struct GesprekIcoon: View {
  let stand: GesprekAttributen.Stand
  let maat: CGFloat
  var body: some View {
    Image(systemName: GesprekTekst.icoon(stand))
      .font(.system(size: maat * 0.42, weight: .semibold))
      .foregroundStyle(.white)
      .frame(width: maat, height: maat)
      .background(Circle().fill(MeloGezicht.blauw))
      .accessibilityHidden(true)
  }
}

private struct GesprekStopKnop: View {
  var body: some View {
    Button(intent: StopGesprekIntent()) {
      Label(L("Stop", "Stop", "Stopp"), systemImage: "xmark")
        .font(.system(size: 15, weight: .semibold))
        .padding(.horizontal, 14).frame(minHeight: 44)
    }
    .buttonStyle(.borderedProminent)
    .tint(.primary)
    .foregroundStyle(Color(.systemBackground))
    .clipShape(Capsule())
    .accessibilityLabel(L("Stop het gesprek", "End the conversation", "Gespräch beenden"))
  }
}

enum GesprekTekst {
  static func titel(_ s: GesprekAttributen.Stand) -> String {
    switch s {
    case .luistert: L("Melo luistert", "Melo is listening", "Melo hört zu")
    case .denkt: L("Melo denkt na", "Melo is thinking", "Melo denkt nach")
    case .spreekt: L("Melo spreekt", "Melo is speaking", "Melo spricht")
    case .wachtOpKaart: L("Zeg ja of nee", "Say yes or no", "Sag ja oder nein")
    }
  }
  static func kort(_ s: GesprekAttributen.Stand) -> String {
    switch s {
    case .luistert: L("Luistert", "Listening", "Hört zu")
    case .denkt: L("Denkt", "Thinking", "Denkt")
    case .spreekt: L("Spreekt", "Speaking", "Spricht")
    case .wachtOpKaart: L("Ja of nee", "Yes or no", "Ja oder nein")
    }
  }
  static var uitleg: String { L("Zeg stop of tik op Stop", "Say stop or tap Stop", "Sag stopp oder tippe auf Stopp") }
  static func icoon(_ s: GesprekAttributen.Stand) -> String {
    switch s {
    case .luistert: "waveform"
    case .denkt: "ellipsis"
    case .spreekt: "speaker.wave.2.fill"
    case .wachtOpKaart: "hand.tap"
    }
  }
}

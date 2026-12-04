// Hoe Vraag Melo eruitziet in het Dynamic Island en op het toegangsscherm (3 dec 2026; verloop in VraagEiland.swift).
// Compact: links de orb, rechts de stap in één woord of een vinkje. Minimaal: de orb. Uitgeklapt: de vraag, en daaronder wat
// Melo nu doet, of na het antwoord "Klaar" met de eerste regel. Een tik opent het gesprek in Melo (melo://verder).
import ActivityKit
import SwiftUI
import WidgetKit

struct VraagLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: VraagAttributen.self) { ctx in
      VraagSlotWeergave(vraag: ctx.attributes.vraag, stand: ctx.state)
        .activityBackgroundTint(Color(.systemBackground).opacity(0.9))
        .activitySystemActionForegroundColor(.primary)
        .widgetURL(ctx.attributes.adres.flatMap(URL.init(string:)))
    } dynamicIsland: { ctx in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          VraagOrb(klaar: ctx.state.klaar, maat: 36).padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.center) {
          Text(verbatim: ctx.attributes.vraag).font(.headline).lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        DynamicIslandExpandedRegion(.trailing) {
          if ctx.state.klaar {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 22, weight: .semibold))
              .foregroundStyle(ctx.state.gedaan ? .green : MeloGezicht.blauw).padding(.trailing, 4)
              .accessibilityLabel(VraagEiland.klaarTitel)
          }
        }
        DynamicIslandExpandedRegion(.bottom) {
          VraagRegel(stand: ctx.state).padding(.horizontal, 4)
        }
      } compactLeading: {
        VraagOrb(klaar: ctx.state.klaar, maat: 20)
      } compactTrailing: {
        if ctx.state.klaar {
          Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(ctx.state.gedaan ? .green : MeloGezicht.blauw)
            .accessibilityLabel(VraagEiland.klaarTitel)
        } else {
          Text(verbatim: ctx.state.kort ?? VraagEiland.bezigKort).font(.caption2.weight(.semibold)).lineLimit(1)
            .frame(maxWidth: 64)
        }
      } minimal: {
        VraagOrb(klaar: ctx.state.klaar, maat: 20)
      }
      .widgetURL(ctx.attributes.adres.flatMap(URL.init(string:)))
      .keylineTint(MeloGezicht.blauw)
    }
  }
}

/// Wat Melo doet, of na het antwoord de eerste regel.
private struct VraagRegel: View {
  let stand: VraagEilandStand
  var body: some View {
    if stand.klaar {
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: stand.regel ?? VraagEiland.klaarTitel).font(.system(size: 15)).lineLimit(2).privacySensitive()
        Text(verbatim: VraagEiland.openInMelo).font(.caption).foregroundStyle(.secondary).lineLimit(1)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    } else {
      HStack(spacing: 8) {
        Image(systemName: stand.icoon).font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary)
          .accessibilityHidden(true)
        Text(verbatim: stand.stap ?? VraagEiland.bezig).font(.system(size: 15)).foregroundStyle(.secondary).lineLimit(1)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .combine)
    }
  }
}

private struct VraagSlotWeergave: View {
  let vraag: String
  let stand: VraagEilandStand
  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VraagOrb(klaar: stand.klaar, maat: 40)
      VStack(alignment: .leading, spacing: 4) {
        Text(verbatim: vraag).font(.system(size: 16, weight: .semibold)).lineLimit(1).privacySensitive()
        VraagRegel(stand: stand)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(16)
  }
}

/// De orb van Melo. In een Live Activity loopt geen animatie: een stilstaand beeld in de kleur van de stand.
private struct VraagOrb: View {
  let klaar: Bool
  let maat: CGFloat
  var body: some View {
    MeloOrb(stand: klaar ? .klaar : .denkt, grootte: maat, zuinig: true)
      .accessibilityHidden(true)
  }
}

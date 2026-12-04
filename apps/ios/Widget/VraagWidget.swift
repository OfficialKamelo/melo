// Widget "Vraag Melo" (1.1; 21 okt): op het beginscherm en op het toegangsscherm. Eén tik opent de chat met het veld
// open (melo://vraag, App.swift). De widget toont niets uit je gesprekken of Over jou: alleen Melo en "Vraag Melo".
import WidgetKit
import SwiftUI

struct VraagMoment: TimelineEntry { let date: Date }

struct VraagAanbieder: TimelineProvider {
  func placeholder(in context: Context) -> VraagMoment { VraagMoment(date: .now) }
  func getSnapshot(in context: Context, completion: @escaping (VraagMoment) -> Void) { completion(VraagMoment(date: .now)) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<VraagMoment>) -> Void) {
    completion(Timeline(entries: [VraagMoment(date: .now)], policy: .never))
  }
}

struct VraagWeergave: View {
  @Environment(\.widgetFamily) private var soort
  private let vraag = L("Vraag Melo", "Ask Melo", "Frag Melo")

  var body: some View {
    switch soort {
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        Image(systemName: "bubble.left.fill").font(.system(size: 20, weight: .semibold))
      }
      .accessibilityLabel(vraag)
    case .accessoryRectangular:
      HStack(spacing: 8) {
        Image(systemName: "bubble.left.fill").font(.system(size: 18, weight: .semibold))
        VStack(alignment: .leading, spacing: 1) {
          Text(vraag).font(.headline)
          Text(L("Blijft op je iPhone", "Stays on your iPhone", "Bleibt auf deinem iPhone")).font(.caption)
        }
      }
    case .accessoryInline:
      Label(vraag, systemImage: "bubble.left.fill")
    default:
      VStack(alignment: .leading, spacing: 6) {
        MeloGezicht(stemming: .neutraal, grootte: 46, levend: false)
        Spacer(minLength: 0)
        Text(vraag).font(.system(size: 18, weight: .semibold))
        Label(L("Op je iPhone", "On your iPhone", "Auf deinem iPhone"), systemImage: "lock.fill")
          .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
  }
}

struct VraagWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "VraagMelo", provider: VraagAanbieder()) { _ in
      VraagWeergave()
        .containerBackground(.fill.tertiary, for: .widget)
        .widgetURL(URL(string: "melo://vraag"))
    }
    .configurationDisplayName(L("Vraag Melo", "Ask Melo", "Frag Melo"))
    .description(L("Eén tik en je vraagt Melo iets. Alles blijft op je iPhone.", "One tap to ask Melo something. Everything stays on your iPhone.", "Ein Tippen und du fragst Melo etwas. Alles bleibt auf deinem iPhone."))
    .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
  }
}

@main struct MeloWidgets: WidgetBundle {
  var body: some Widget {
    VraagWidget()
    // Bediening "Vraag Melo" (top 5, 22 okt): bedieningspaneel, toegangsscherm en actieknop (VraagControl.swift). De enige
    // bediening: "Praat met Melo" is eruit (3 dec), zodat de Actieknop alleen Vraag Melo toont.
    VraagControl()
    // Vraag Melo in het Dynamic Island (3 dec, VraagLiveActivity.swift): wat Melo doet, daarna kort het antwoord.
    VraagLiveActivity()
    // Het spraakgesprek met het scherm uit (8 nov): toegangsscherm en Dynamic Island, met een stopknop.
    GesprekLiveActivity()
  }
}

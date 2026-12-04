// De complicatie en de Smart Stack van Melo op de Watch (Pro): de volgende kaart, of hoe lang tot je weg moet. Leest de stand
// die de Watch-app bewaart (app-groep group.eu.kamelo.melo.watch); de Watch-app ververst hem als er iets verandert.
import WidgetKit
import SwiftUI

struct MeloMoment: TimelineEntry {
  var date: Date
  var stand: WatchStand?
}

struct MeloAanbieder: TimelineProvider {
  static func lees() -> WatchStand? {
    guard let d = UserDefaults(suiteName: "group.eu.kamelo.melo.watch")?.data(forKey: WatchStand.sleutel) else { return nil }
    return WatchStand([WatchStand.sleutel: d])
  }
  func placeholder(in context: Context) -> MeloMoment {
    MeloMoment(date: Date(), stand: WatchStand(pro: true, kaarten: [WatchKaart(id: "x", titel: L("Etentje met Priya", "Dinner with Priya", "Abendessen mit Priya"), regel: "20:00", icoon: "calendar")]))
  }
  func getSnapshot(in context: Context, completion: @escaping (MeloMoment) -> Void) {
    completion(context.isPreview ? placeholder(in: context) : MeloMoment(date: Date(), stand: Self.lees()))
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<MeloMoment>) -> Void) {
    let s = Self.lees()
    // Na het vertrek opnieuw kijken; anders over een kwartier.
    let volgende = s?.vertrek.map { max($0, Date().addingTimeInterval(60)) } ?? Date().addingTimeInterval(15 * 60)
    completion(Timeline(entries: [MeloMoment(date: Date(), stand: s)], policy: .after(volgende)))
  }
}

private let blauw = Color(red: 0.10, green: 0.55, blue: 1.0)

struct MeloComplicatieWeergave: View {
  @Environment(\.widgetFamily) private var soort
  let m: MeloMoment

  var vertrek: (String, Date)? {
    guard let s = m.stand, s.pro, let t = s.vertrekTitel, let d = s.vertrek, d > m.date else { return nil }
    return (t, d)
  }
  var kaart: WatchKaart? { m.stand?.pro == true ? m.stand?.kaarten.first : nil }

  var body: some View {
    switch soort {
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        if let (_, d) = vertrek { Text(d, style: .timer).font(.system(size: 12).monospacedDigit()).multilineTextAlignment(.center).padding(4) }
        else { VStack(spacing: 0) { Image(systemName: "sparkles"); Text("\(m.stand?.pro == true ? m.stand?.kaarten.count ?? 0 : 0)").font(.headline) } }
      }
    case .accessoryInline:
      if let (t, d) = vertrek { Text("\(t) · \(d, style: .timer)") }
      else if let k = kaart { Text(k.titel) } else { Text("Melo") }
    default:
      VStack(alignment: .leading, spacing: 2) {
        if let (t, d) = vertrek {
          Label(L("Vertrek", "Leave", "Los"), systemImage: "car.fill").font(.caption).foregroundStyle(blauw)
          Text(t).font(.headline).lineLimit(1)
          Text(d, style: .timer).font(.caption.monospacedDigit())
        } else if let k = kaart {
          Label("Melo", systemImage: k.icoon).font(.caption).foregroundStyle(blauw)
          Text(k.titel).font(.headline).lineLimit(1)
          Text(k.regel).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        } else {
          Label("Melo", systemImage: "sparkles").font(.caption).foregroundStyle(blauw)
          Text(m.stand?.pro == false ? L("Hoort bij Pro", "Part of Pro", "Gehört zu Pro") : L("Geen open kaarten", "No open cards", "Keine offenen Karten")).font(.headline).lineLimit(2)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

@main struct MeloComplicatie: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "eu.kamelo.melo.watch", provider: MeloAanbieder()) { m in
      MeloComplicatieWeergave(m: m).containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Melo")
    .description(L("Je volgende kaart of wanneer je weg moet.", "Your next card or when to leave.", "Deine nächste Karte oder wann du los musst."))
    .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
  }
}

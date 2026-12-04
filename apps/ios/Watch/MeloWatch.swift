// Melo op de Apple Watch (Pro, 28 okt 2026; de berichten staan in Gedeeld/WatchBericht.swift, de iPhone-kant in
// App/WatchBrug.swift). Dicteer iets en de iPhone zet het meteen in Agenda of Herinneringen, met Terugdraaien hier (Meteen,
// 11 nov: de maker "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt"). Taken die in de app startten en op jou
// wachten staan als kaart met Zet erin / Niet doen. Zonder Pro één scherm. Geen aankoop op de Watch zelf.
import SwiftUI
import WatchConnectivity
import WidgetKit

@main struct MeloWatchApp: App {
  @StateObject private var v = WatchVerbinding.gedeeld
  var body: some Scene {
    WindowGroup { WatchHoofd().environmentObject(v) }
  }
}

/// De verbinding met de iPhone. De stand komt als applicationContext; vragen gaan als bericht met antwoord.
@MainActor final class WatchVerbinding: NSObject, ObservableObject, WCSessionDelegate {
  static let gedeeld = WatchVerbinding()
  /// Gedeeld met de complicatie (WatchWidget/), zodat die de volgende kaart of het vertrek kan tonen.
  static let groep = UserDefaults(suiteName: "group.eu.kamelo.melo.watch")
  @Published private(set) var stand: WatchStand?
  @Published var melding: String?

  override init() {
    super.init()
    if let d = Self.groep?.data(forKey: WatchStand.sleutel), let s = WatchStand([WatchStand.sleutel: d]) { stand = s }
#if DEBUG
    // Proef in de Watch-simulator (zonder iPhone): -proefPro en -proefZonderPro zetten een voorbeeldstand.
    if CommandLine.arguments.contains("-proefPro") || CommandLine.arguments.contains("-proefZonderPro") {
      let pro = CommandLine.arguments.contains("-proefPro")
      zet(WatchStand(pro: pro, kaarten: [
        WatchKaart(id: "a", titel: L("Etentje met Priya", "Dinner with Priya", "Abendessen mit Priya"), regel: L("vrijdag 20:00 · Agenda", "Friday 20:00 · Calendar", "Freitag 20:00 · Kalender"), icoon: "calendar"),
        WatchKaart(id: "taak:b", titel: L("Sporten inplannen", "Schedule workouts", "Sport einplanen"), regel: L("maandag · 18:00", "Monday · 18:00", "Montag · 18:00"), icoon: "checklist"),
      ]))
      return
    }
#endif
    if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
  }

  func zet(_ s: WatchStand) {
    stand = s
    if let d = s.woordenboek()[WatchStand.sleutel] as? Data { Self.groep?.set(d, forKey: WatchStand.sleutel) }
    WidgetCenter.shared.reloadAllTimelines()
  }

  /// Een vraag aan de iPhone. Nil als de iPhone niet bereikbaar is.
  func vraag(_ v: WatchVraag) async -> WatchAntwoord? {
    guard WCSession.isSupported(), WCSession.default.isReachable else { return nil }
    let w = v.woordenboek()
    return await withCheckedContinuation { k in
      let eenKeer = EenAntwoord(k)
      WCSession.default.sendMessage(w, replyHandler: { eenKeer.geef(WatchAntwoord($0)) }, errorHandler: { _ in eenKeer.geef(nil) })
    }
  }

  nonisolated func session(_ s: WCSession, activationDidCompleteWith a: WCSessionActivationState, error: Error?) {
    let c = s.receivedApplicationContext
    if let st = WatchStand(c) { Task { @MainActor in WatchVerbinding.gedeeld.zet(st) } }
  }
  nonisolated func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) {
    if let st = WatchStand(c) { Task { @MainActor in WatchVerbinding.gedeeld.zet(st) } }
  }
}

private final class EenAntwoord: @unchecked Sendable {
  private var k: CheckedContinuation<WatchAntwoord?, Never>?
  private let slot = NSLock()
  init(_ k: CheckedContinuation<WatchAntwoord?, Never>) { self.k = k }
  func geef(_ a: WatchAntwoord?) { slot.lock(); let x = k; k = nil; slot.unlock(); x?.resume(returning: a) }
}

private let blauw = Color(red: 0.10, green: 0.55, blue: 1.0)

struct WatchHoofd: View {
  @EnvironmentObject private var v: WatchVerbinding
  var body: some View {
    NavigationStack {
      if let s = v.stand {
        if s.pro { KaartenLijst(stand: s) } else { ZonderPro() }
      } else {
        VStack(spacing: 8) {
          Image(systemName: "iphone").font(.title2).foregroundStyle(blauw)
          Text(L("Open Melo op je iPhone", "Open Melo on your iPhone", "Öffne Melo auf deinem iPhone")).multilineTextAlignment(.center)
        }
      }
    }
  }
}

/// Zonder Pro: één scherm, en een knop die het op de iPhone laat regelen (een melding daar). Geen aankoop op de Watch.
struct ZonderPro: View {
  @EnvironmentObject private var v: WatchVerbinding
  var body: some View {
    ScrollView {
      VStack(spacing: 10) {
        Image(systemName: "applewatch").font(.system(size: 30)).foregroundStyle(blauw)
        Text(L("Melo op je pols hoort bij Pro", "Melo on your wrist is part of Pro", "Melo am Handgelenk gehört zu Pro"))
          .font(.headline).multilineTextAlignment(.center)
        Text(L("Meldingen met Zet erin komen gewoon op je Watch.", "Notifications with Add still show on your Watch.", "Mitteilungen mit Eintragen kommen trotzdem auf deine Watch."))
          .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        Button(L("Regel het op je iPhone", "Set it up on your iPhone", "Auf dem iPhone einrichten")) {
          Task { v.melding = await v.vraag(.pro)?.tekst ?? L("Je iPhone is niet in de buurt.", "Your iPhone isn’t nearby.", "Dein iPhone ist nicht in der Nähe.") }
        }
        .tint(blauw)
        if let m = v.melding { Text(m).font(.footnote).foregroundStyle(.secondary) }
      }
    }
  }
}

struct KaartenLijst: View {
  let stand: WatchStand
  @EnvironmentObject private var v: WatchVerbinding
  @State private var nieuw: WatchKaart?
  @State private var gedaan: Gedaan?
  @State private var bezig = false

  var body: some View {
    List {
      if let d = stand.vertrek, let t = stand.vertrekTitel, d > Date() {
        HStack {
          Image(systemName: "car.fill").foregroundStyle(blauw)
          VStack(alignment: .leading) {
            Text(t).font(.headline).lineLimit(1)
            Text(timerInterval: Date()...d, countsDown: true).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
          }
        }
      }
      TextFieldLink(prompt: Text(L("Zeg het Melo", "Tell Melo", "Sag es Melo"))) {
        Label(L("Vraag Melo", "Ask Melo", "Frag Melo"), systemImage: "mic.fill").foregroundStyle(blauw)
      } onSubmit: { t in
        bezig = true
        Task {
          let a = await v.vraag(.zin(t))
          bezig = false
          if let k = a?.kaart { nieuw = k }
          else if let a, let terug = a.terug { v.melding = nil; gedaan = Gedaan(tekst: a.tekst, terug: terug) }
          else { v.melding = a?.tekst ?? nietInDeBuurt }
        }
      }
      if bezig { ProgressView() }
      if let m = v.melding { Text(m).font(.footnote).foregroundStyle(.secondary) }
      if stand.kaarten.isEmpty {
        Text(L("Geen open kaarten", "No open cards", "Keine offenen Karten")).foregroundStyle(.secondary)
      }
      ForEach(stand.kaarten) { k in
        NavigationLink { KaartScherm(kaart: k) } label: { KaartRegel(kaart: k) }
      }
    }
    .navigationTitle("Melo")
    .navigationDestination(item: $nieuw) { k in KaartScherm(kaart: k) }
    .navigationDestination(item: $gedaan) { g in GedaanScherm(gedaan: g) }
#if DEBUG
    // Proef: -proefKaart opent meteen de eerste kaart, -proefGedaan het scherm na een dictaat (screenshot zonder tikken).
    .onAppear {
      if CommandLine.arguments.contains("-proefKaart") { nieuw = stand.kaarten.first }
      if CommandLine.arguments.contains("-proefGedaan") {
        gedaan = Gedaan(tekst: L("Staat in Agenda: Tandarts, morgen om 10:00.\nJe hebt dan al Padel, 09:30–10:30.", "Added to Calendar: Dentist, tomorrow at 10:00.\nYou already have Padel, 09:30–10:30.", "Im Kalender: Zahnarzt, morgen um 10:00.\nDu hast dann schon Padel, 09:30–10:30."), terug: "proef")
      }
    }
#endif
  }
}

let nietInDeBuurt = L("Je iPhone is niet in de buurt.", "Your iPhone isn’t nearby.", "Dein iPhone ist nicht in der Nähe.")

/// Wat een dictaat meteen deed, met de id om het terug te draaien.
struct Gedaan: Hashable, Identifiable {
  var tekst: String
  var terug: String
  var id: String { terug }
}

/// Na een dictaat: wat erin staat en Terugdraaien. De iPhone haalt het weg.
struct GedaanScherm: View {
  let gedaan: Gedaan
  @EnvironmentObject private var v: WatchVerbinding
  @State private var uitkomst: String?
  @State private var bezig = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 10) {
        Label { Text(gedaan.tekst).font(.system(size: 15)) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
        if let u = uitkomst {
          Label(u, systemImage: "arrow.uturn.backward.circle.fill").font(.footnote).foregroundStyle(.secondary)
        } else {
          Button {
            bezig = true
            Task { let a = await v.vraag(.terug(gedaan.terug)); bezig = false; uitkomst = a?.tekst ?? nietInDeBuurt }
          } label: {
            Label(L("Terugdraaien", "Undo", "Rückgängig"), systemImage: "arrow.uturn.backward").frame(maxWidth: .infinity)
          }
          .disabled(bezig)
        }
      }
    }
  }
}

struct KaartRegel: View {
  let kaart: WatchKaart
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: kaart.icoon).foregroundStyle(blauw).frame(width: 22)
      VStack(alignment: .leading, spacing: 1) {
        Text(kaart.titel).font(.system(size: 15, weight: .semibold)).lineLimit(2)
        Text(kaart.regel).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
      }
    }
  }
}

/// Eén kaart: Zet erin of Niet doen. De iPhone voert het uit.
struct KaartScherm: View {
  let kaart: WatchKaart
  @EnvironmentObject private var v: WatchVerbinding
  @Environment(\.dismiss) private var weg
  @State private var uitkomst: String?
  @State private var bezig = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 10) {
        KaartRegel(kaart: kaart)
        if let u = uitkomst {
          Label(u, systemImage: "checkmark.circle.fill").font(.footnote).foregroundStyle(.secondary)
        } else {
          Button { stuur(.ja(kaart.id)) } label: { Text(L("Zet erin", "Add", "Eintragen")).fontWeight(.semibold).frame(maxWidth: .infinity) }
            .tint(blauw).disabled(bezig)
          Button(role: .cancel) { stuur(.nee(kaart.id)) } label: { Text(L("Niet doen", "Don’t", "Nicht tun")).frame(maxWidth: .infinity) }
            .disabled(bezig)
        }
      }
    }
  }

  func stuur(_ vraag: WatchVraag) {
    bezig = true
    Task {
      let a = await v.vraag(vraag)
      bezig = false
      uitkomst = a?.tekst ?? nietInDeBuurt
    }
  }
}

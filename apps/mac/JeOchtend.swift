// Je ochtend op de Mac (18 nov 2026: "ja top." op de mockup https://claude.ai/artifact/Pb4seGpugz1wb5zVV4UoJD, bord
// "Mac · Je ochtend"). Een eigen scherm, bovenaan in de zijbalk. Titel en datum, daaronder twee kolommen met de groepen
// Agenda, Belangrijke mail en Weer. Een groep zonder iets erin staat er niet. Alles is alleen lezen.
// Anders dan op de iPhone (melo-ios App/JeOchtend.swift):
// - Geen Pakketten: die onthoudt alleen de iPhone (de Mac heeft geen pakketlijst).
// - Geen ochtendmelding: de Mac heeft geen Dagstart. Een melding elke ochtend kan al met de taak "Je dag"
//   (NieuweAutomatisering.swift), dus hier alleen het scherm.
// - Mail en weer komen uit dezelfde ophaalronde als het beginscherm (StartReizen, StartLader in StartWidgets.swift): niets
//   dubbel. De agenda leest dit scherm zelf uit EventKit (lokaal), omdat het beginscherm na 18:00 morgen toont en geen plek heeft.
// - Mail: Outlook (wat op jouw antwoord wacht, 7 dagen) of Mail.app (vandaag), via Ochtend.kiesMail.
// - Welke delen erin staan: Instellingen › Algemeen › Je ochtend (Ochtend.Deel, dezelfde sleutels als de iPhone).
// Ruimte (Ruimte.swift): 8 tussen kop en kaart, 16 binnenmarge en tussen rijen, 48 tussen groepen, 32 tussen de kolommen.
// Geen verloop, weinig tekst.
import SwiftUI
import EventKit

struct OchtendAfspraak: Sendable, Equatable {
  var titel: String
  var begin: Date
  var eind: Date
  var heleDag: Bool
  var plek: String
}

@MainActor final class OchtendLader: ObservableObject {
  @Published private(set) var afspraken: [OchtendAfspraak] = []
  @Published private(set) var geladen = false

  func laad(nu: Date = Date()) async {
    if Ochtend.aan(.agenda), KoppelSchakel.aan("agenda"), EKEventStore.authorizationStatus(for: .event) == .fullAccess {
      let k = Calendar.current
      let van = k.startOfDay(for: nu), tot = k.date(byAdding: .day, value: 1, to: van)!
      afspraken = await Task.detached(priority: .userInitiated) {
        let winkel = EKEventStore()
        return winkel.events(matching: winkel.predicateForEvents(withStart: van, end: tot, calendars: nil))
          .sorted { ($0.isAllDay ? 0 : 1, $0.startDate) < ($1.isAllDay ? 0 : 1, $1.startDate) }
          .map { OchtendAfspraak(titel: $0.title ?? "", begin: $0.startDate, eind: $0.endDate, heleDag: $0.isAllDay,
                                 plek: ($0.location ?? "").components(separatedBy: "\n").first ?? "") }
      }.value
    } else { afspraken = [] }
    geladen = true
  }
}

/// Van het startscherm na 18:00: Je ochtend met de agenda van morgen. Van de zijbalk altijd vandaag.
@MainActor final class OchtendDag: ObservableObject { static let gedeeld = OchtendDag(); @Published var morgen = false }

struct JeOchtendPagina: View {
  /// Een klik op een kaartje onderaan (StartMeer) stelt die vraag.
  let vraag: (String) -> Void
  @ObservedObject private var welke = OchtendDag.gedeeld
  private var dag: Date { welke.morgen ? Calendar.current.date(byAdding: .day, value: 1, to: Date())! : Date() }
  @StateObject private var lader = OchtendLader()
  @ObservedObject private var start = StartLader.gedeeld
  @ObservedObject private var reizen = StartReizen.gedeeld
  @Environment(\.openURL) private var open

  private var mail: [Ochtend.Mail] {
    guard Ochtend.aan(.mail), let m = reizen.mail else { return [] }
    return Ochtend.kiesMail(m.alle, nu: Date())
  }
  private var weer: StartWeer? { Ochtend.aan(.weer) ? start.g.weer : nil }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Ruimte.sectie) {
        kop
        let groepen = zichtbaar
        if groepen.isEmpty {
          if lader.geladen {
            Text(L("Niets voor vandaag.", "Nothing for today.", "Nichts für heute.")).font(.system(size: 15)).foregroundStyle(.secondary)
          }
        } else {
          LazyVGrid(columns: [GridItem(.flexible(), spacing: 32, alignment: .top), GridItem(.flexible(), alignment: .top)],
                    alignment: .leading, spacing: Ruimte.sectie) {
            ForEach(groepen, id: \.self) { g in groep(g) }
          }
        }
        StartMeer(vraag: vraag).frame(maxWidth: 560)
        KrantSchakelaar()   // 28 nov: elke ochtend een krant als pdf (FeedPagina.swift)
      }
      .frame(maxWidth: 880, alignment: .leading)
      .padding(.horizontal, Ruimte.sectie).padding(.top, Ruimte.groep).padding(.bottom, Ruimte.sectie)
      .frame(maxWidth: .infinity, alignment: .leading)
      .animation(Beweging.groei, value: lader.afspraken)
      .animation(Beweging.groei, value: reizen.mail)
      .animation(Beweging.groei, value: start.g.weer)
    }
    .task(id: welke.morgen) {
      await lader.laad(nu: dag)
      await start.laad()
      await reizen.laad()
    }
    .accessibilityIdentifier("jeOchtend")
  }

  private enum Groep: Hashable { case agenda, mail, weer }
  private var zichtbaar: [Groep] {
    var r: [Groep] = []
    if !lader.afspraken.isEmpty { r.append(.agenda) }
    if !mail.isEmpty { r.append(.mail) }
    if weer != nil { r.append(.weer) }
    return r
  }

  private var kop: some View {
    VStack(alignment: .leading, spacing: Ruimte.tegen) {
      Text(welke.morgen ? L("Morgen", "Tomorrow", "Morgen") : L("Je ochtend", "Your morning", "Dein Morgen")).font(.system(size: 28, weight: .bold)).tracking(-0.6)
        .accessibilityAddTraits(.isHeader)
      Text(dag.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(MeloTaal.nu.locale)))
        .font(.system(size: 15)).foregroundStyle(.secondary)
    }
  }

  @ViewBuilder private func groep(_ g: Groep) -> some View {
    switch g {
    case .agenda: agenda(lader.afspraken)
    case .mail: mailGroep(mail)
    case .weer: if let w = weer { weerGroep(w) }
    }
  }

  private func vak<Inhoud: View>(_ titel: String, @ViewBuilder _ inhoud: () -> Inhoud) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      Text(titel).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
        .accessibilityAddTraits(.isHeader)
      VStack(alignment: .leading, spacing: Ruimte.groep) { inhoud() }
        .padding(Ruimte.groep)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StartKleur.kaart))
    }
  }

  private func agenda(_ a: [OchtendAfspraak]) -> some View {
    vak(L("Agenda · \(a.count)", "Calendar · \(a.count)", "Kalender · \(a.count)")) {
      ForEach(Array(a.prefix(6).enumerated()), id: \.offset) { _, e in
        HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
          Text(e.heleDag ? L("Hele dag", "All day", "Ganztägig") : StartRegels.hhmm(e.begin))
            .font(.system(size: 13, weight: .semibold)).monospacedDigit()
            .frame(minWidth: 56, alignment: .leading)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(e.titel).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            if !e.plek.isEmpty { Text(Ochtend.kort(e.plek, 40)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1) }
          }
        }
        .opacity(!e.heleDag && e.eind < Date() ? 0.45 : 1)
      }
    }
    .contentShape(Rectangle())
    .onTapGesture { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calendar.app")) }
    .help(L("Open Agenda", "Open Calendar", "Kalender öffnen"))
  }

  private func mailGroep(_ m: [Ochtend.Mail]) -> some View {
    let metTijd = reizen.mail?.bron == "outlook"
    return vak(L("Belangrijke mail · \(m.count)", "Important mail · \(m.count)", "Wichtige Mails · \(m.count)")) {
      ForEach(Array(m.prefix(3).enumerated()), id: \.offset) { _, r in
        HStack(alignment: .center, spacing: Ruimte.groep) {
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(r.van).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            Text(r.onderwerp).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
          }
          Spacer(minLength: 0)
          if metTijd { Text(wanneer(r.datum)).font(.system(size: 12)).foregroundStyle(.secondary) }
        }
      }
    }
  }

  private func wanneer(_ d: Date) -> String {
    let k = Calendar.current
    if k.isDateInToday(d) { return StartRegels.hhmm(d) }
    if k.isDateInYesterday(d) { return L("gisteren", "yesterday", "gestern") }
    return d.formatted(.dateTime.weekday(.abbreviated).locale(MeloTaal.nu.locale))
  }

  private func weerGroep(_ w: StartWeer) -> some View {
    vak(w.plaats.map { L("Weer · \($0)", "Weather · \($0)", "Wetter · \($0)") } ?? L("Weer", "Weather", "Wetter")) {
      HStack(spacing: Ruimte.groep) {
        Image(systemName: w.symbool).symbolRenderingMode(.multicolor).font(.system(size: 28)).frame(width: 40)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(w.regel).font(.system(size: 14, weight: .semibold)).lineLimit(2)
          Text("\(w.laag)° " + L("tot", "to", "bis") + " \(w.hoog)°").font(.system(size: 12)).foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
        Text("\(w.temp)°").font(.system(size: 26, weight: .semibold)).monospacedDigit()
      }
      WeerMerk(bron: start.weerBron)
    }
  }
}

/// Instellingen › Algemeen › Je ochtend: welke groepen het scherm toont. Dezelfde sleutels als de iPhone (Ochtend.Deel).
/// Alleen de delen die de Mac toont: geen pakketten, herinneringen of reizen.
struct OchtendSchakelaars: View {
  @State private var stand: [Ochtend.Deel: Bool] = [:]
  private let delen: [Ochtend.Deel] = [.agenda, .mail, .weer]
  var body: some View {
    ForEach(delen, id: \.self) { d in
      Toggle(isOn: Binding(get: { stand[d] ?? Ochtend.aan(d) }, set: { stand[d] = $0; UserDefaults.standard.set($0, forKey: d.sleutel) })) {
        Text(d.naam)
      }
      .toggleStyle(RijSchakel())
    }
  }
}

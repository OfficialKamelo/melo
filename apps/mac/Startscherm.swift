// Het startscherm van een leeg gesprek (24 okt 2026: "dit design moet beter", na onderzoek naar ChatGPT, Claude, Gemini,
// Perplexity, Raycast en de ontwerpregels van Apple voor AI). Elk onderdeel start iets: een persoonlijke begroeting, de
// invoer in het midden (ChatView), vier kaarten met wat Melo echt kan (een klik vult de invoer, verstuurt niets), en een
// strook Vandaag uit je eigen agenda, alleen als er iets staat en alleen als Melo de agenda al mocht lezen.
import SwiftUI
import EventKit

/// De verlopen van Kamelo (brand/2-huisstijl.md), voor een beetje kleur (26 okt: "gebruik eens wat kleur",
/// "de gradients van kamelo"). Elke map en elk gesprek krijgt vast een kleur uit het kameleonverloop.
enum KameloKleur {
  static let blauw: [Color] = [Color(hex: 0x1559D6), Color(hex: 0x1A8CFF), Color(hex: 0x4FC3E8), Color(hex: 0x9BE7E2)]
  static let kameleon: [Color] = [Color(hex: 0x1A8CFF), Color(hex: 0x13B3A5), Color(hex: 0x6CC24A), Color(hex: 0xF7C948), Color(hex: 0xF2814F), Color(hex: 0xE9467A)]
  /// Altijd dezelfde kleur voor hetzelfde id (niet hashValue: die verschilt per keer dat de app start).
  static func voor(_ id: UUID) -> Color { kameleon[Int(id.uuid.0) % kameleon.count] }
  /// Twee buren uit het kameleonverloop, als verloop voor een tegeltje.
  static func verloop(_ i: Int) -> LinearGradient {
    LinearGradient(colors: [kameleon[i % kameleon.count], kameleon[(i + 1) % kameleon.count]], startPoint: .topLeading, endPoint: .bottomTrailing)
  }
}

/// Een glanzende bol in het blauwe verloop van Kamelo, vooraan in de invoer (zoals de bol bij ElevenLabs). Draait langzaam
/// terwijl Melo denkt; stil bij "minder beweging".
struct MeloBol: View {
  var grootte: CGFloat = 30
  var bezig = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  var body: some View {
    TimelineView(.animation(paused: !bezig || minderBeweging)) { t in
      let hoek = bezig && !minderBeweging ? t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6 * 360 : 210
      ZStack {
        Circle().fill(AngularGradient(colors: [Color(hex: 0x1559D6), Color(hex: 0x1A8CFF), Color(hex: 0x4FC3E8), Color(hex: 0x13B3A5), Color(hex: 0x1A8CFF), Color(hex: 0x1559D6)], center: .center, angle: .degrees(hoek)))
          .blur(radius: grootte * 0.12)
        Circle().fill(RadialGradient(colors: [.white.opacity(0.7), .white.opacity(0)], center: UnitPoint(x: 0.32, y: 0.26), startRadius: 0, endRadius: grootte * 0.36))
        Circle().fill(RadialGradient(colors: [.clear, Color(hex: 0x1559D6).opacity(0.35)], center: .center, startRadius: grootte * 0.28, endRadius: grootte * 0.56))
      }
      .frame(width: grootte, height: grootte).clipShape(Circle())
      .shadow(color: Color(hex: 0x1A8CFF).opacity(0.25), radius: 3, y: 1)
    }
    .accessibilityHidden(true)
  }
}

/// In een leeg gesprek (29 okt, zoals ChatGPT; was 26 okt zoals ElevenLabs): één vraag in het midden, groot en rustig.
struct Begroeting: View {
  let naam: String
  let stemming: Stemming
  var body: some View {
    Text(vraag).font(.system(size: 28, weight: .medium)).tracking(-0.4).lineLimit(1).minimumScaleFactor(0.7)
  }
  var vraag: String {
    let voornaam = naam.split(separator: " ").first.map(String.init) ?? ""
    return voornaam.isEmpty ? L("Waar kan ik je mee helpen?", "What can I help with?") : L("Waar kan ik je mee helpen, \(voornaam)?", "What can I help with, \(voornaam)?")
  }
}

/// Je laatste drie gesprekken onder de invoer (zoals "Past chats" bij ElevenLabs). Zonder gesprekken: niets.
struct RecenteGesprekken: View {
  @EnvironmentObject var melo: Melo
  var aantal = 3
  var kop = true
  var body: some View {
    let lijst = Array(melo.gesprekken.filter { !$0.msgs.isEmpty }.sorted { $0.bijgewerkt > $1.bijgewerkt }.prefix(aantal))
    if !lijst.isEmpty {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        if kop { Text(L("Recente gesprekken", "Recent chats")).font(.system(size: 12.5)).foregroundStyle(.secondary).padding(.leading, Ruimte.tegen).padding(.bottom, Ruimte.bij) }
        ForEach(lijst) { c in RecentRij(chat: c) }
      }
    }
  }
}

/// Een paneel op het brede startscherm (27 okt: "meer gebruik maken van de space eromheen"): kop, inhoud, een rustige rand.
struct StartPaneel<Inhoud: View>: View {
  let titel: String
  var icoon: String? = nil
  @ViewBuilder var inhoud: Inhoud
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(spacing: Ruimte.bij) {
        if let icoon { Image(systemName: icoon).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary) }
        Text(titel).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.secondary)
      }
      .padding(.leading, Ruimte.tegen)
      inhoud
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
  }
}

/// Vandaag op het brede startscherm: je afspraken van vandaag, open herinneringen en rekeningen die eraan komen, uit je eigen
/// agenda (alleen als Melo die al mocht lezen; hier vraagt Melo nooit om toegang). Een klik vraagt Melo ernaar.
struct VandaagPaneel: View {
  let kies: (String) -> Void
  @State private var rijen: [(tijd: String, wat: String)] = []
  @State private var geladen = false
  var body: some View {
    StartPaneel(titel: L("Vandaag", "Today"), icoon: "sun.max") {
      if rijen.isEmpty {
        Text(geladen ? L("Niets meer gepland voor vandaag.", "Nothing else planned for today.") : " ").font(.system(size: 13)).foregroundStyle(.secondary).padding(.leading, Ruimte.tegen)
        Button { kies(L("Help me mijn dag te plannen.", "Help me plan my day.")) } label: {
          Label(L("Plan je dag met Melo", "Plan your day with Melo"), systemImage: "calendar.badge.plus").font(.system(size: 12.5, weight: .medium))
        }
        .buttonStyle(.plain).foregroundStyle(Color.meloBlauw).padding(.leading, Ruimte.tegen).padding(.top, Ruimte.tegen)
      } else {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          ForEach(Array(rijen.prefix(5).enumerated()), id: \.offset) { _, r in
            Button { kies(L("Wat moet ik weten over \(r.wat)?", "What should I know about \(r.wat)?")) } label: {
              HStack(spacing: Ruimte.groep) {
                Text(r.tijd).font(.system(size: 12.5, weight: .medium)).monospacedDigit().foregroundStyle(.secondary).frame(width: 48, alignment: .leading)
                Text(r.wat).font(.system(size: 13.5)).lineLimit(1)
                Spacer(minLength: 0)
              }
              .padding(.horizontal, Ruimte.tegen).padding(.vertical, Ruimte.bij).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
    .task { rijen = await Self.laad(extra: VandaagStrook.rekeningen()); geladen = true }
  }

  nonisolated static func laad(extra: [String]) async -> [(tijd: String, wat: String)] {
    var uit: [(String, String)] = []
    let k = Calendar.current, nu = Date(), eind = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!
    let winkel = EKEventStore(), uur = DateFormatter(); uur.dateFormat = "HH:mm"
    if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
      for e in winkel.events(matching: winkel.predicateForEvents(withStart: nu, end: eind, calendars: nil)).sorted(by: { ($0.startDate ?? nu) < ($1.startDate ?? nu) }) {
        uit.append((e.isAllDay ? L("hele dag", "all day") : uur.string(from: e.startDate ?? nu), e.title ?? ""))
      }
    }
    if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess {
      let p = winkel.predicateForIncompleteReminders(withDueDateStarting: nil, ending: eind, calendars: nil)
      let titels: [String] = await withCheckedContinuation { c in winkel.fetchReminders(matching: p) { c.resume(returning: ($0 ?? []).compactMap(\.title)) } }
      uit += titels.prefix(3).map { ("✓", $0) }
    }
    uit += extra.prefix(2).map { ("€", $0) }
    return uit
  }
}

struct RecentRij: View {
  @ObservedObject var chat: Chat
  @EnvironmentObject var melo: Melo
  @State private var boven = false
  var body: some View {
    Button { melo.keuze = .gesprek(chat.id) } label: {
      HStack(spacing: Ruimte.groep) {
        let kleur = chat.map.map(KameloKleur.voor) ?? KameloKleur.voor(chat.id)
        Image(systemName: chat.map == nil ? "text.bubble.fill" : "folder.fill").font(.system(size: 13)).foregroundStyle(kleur)
          .frame(width: 34, height: 34).background(kleur.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        Text(chat.titel).font(.system(size: 13.5, weight: .medium)).lineLimit(1)
        Spacer(minLength: Ruimte.groep)
        Text(chat.bijgewerkt, format: .relative(presentation: .named)).font(.system(size: 12)).foregroundStyle(.secondary)
      }
      .padding(.horizontal, Ruimte.tegen).padding(.vertical, Ruimte.bij)
      .background(boven ? Color.primary.opacity(0.04) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { boven = $0 }
  }
}

/// Vier knopjes met wat Melo echt kan (29 okt, zoals ChatGPT; de maker koos die stijl voor iPhone, iPad en Mac): kort, één
/// regel, geen kaarten. `kies` vult de invoer; `bestand` opent de bestandskiezer (rekening of brief).
struct StartKnopjes: View {
  let kies: (String) -> Void
  let bestand: () -> Void
  var body: some View {
    HStack(spacing: Ruimte.bij) {
      StartKnopje(kleur: 0, icoon: "calendar", titel: L("Plan mijn week", "Plan my week")) {
        kies(L("Wat staat er deze week in mijn agenda, en wanneer heb ik tijd?", "What’s in my calendar this week, and when do I have time?"))
      }
      StartKnopje(kleur: 4, icoon: "doc.text.magnifyingglass", titel: L("Lees een brief", "Read a letter")) {
        kies(L("Wat moet ik met deze brief, en vóór wanneer?", "What do I need to do with this letter, and by when?")); bestand()
      }
      StartKnopje(kleur: 2, icoon: "checklist", titel: L("Maak een taak", "Make a task")) {
        kies(L("Zet elke ochtend om 7:30 mijn dag klaar.", "Prepare my day every morning at 7:30."))
      }
      StartKnopje(kleur: 5, icoon: "square.and.pencil", titel: L("Schrijf een antwoord", "Write a reply")) {
        kies(L("Schrijf een antwoord op dit bericht:\n", "Write a reply to this message:\n"))
      }
    }
    .frame(maxWidth: .infinity)
  }
}

struct StartKnopje: View {
  var kleur = 0
  let icoon: String, titel: String
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      HStack(spacing: 6) {
        Image(systemName: icoon).font(.system(size: 12, weight: .medium)).foregroundStyle(KameloKleur.verloop(kleur))
        Text(titel).font(.system(size: 13)).foregroundStyle(.primary).lineLimit(1)
      }
      .padding(.horizontal, 12).frame(height: 32)
      .background(Color.primary.opacity(boven ? 0.04 : 0), in: Capsule())
      .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1)))
      .contentShape(Capsule())
    }
    .buttonStyle(.plain).onHover { boven = $0 }
  }
}

/// "Vandaag · 15:00 Tandarts · 2 herinneringen": alleen als er iets staat, en alleen als Melo je agenda al mocht lezen
/// (hier vraagt Melo nooit om toegang). Een klik vult de invoer.
struct VandaagStrook: View {
  let kies: (String) -> Void
  @State private var regel: String?
  var body: some View {
    Group {
      if let regel {
        Button { kies(L("Wat staat er vandaag op mijn planning?", "What’s on my plan today?")) } label: {
          HStack(spacing: Ruimte.bij) {
            Image(systemName: "sun.max.fill").foregroundStyle(.orange)
            Text(L("Vandaag", "Today")).font(.system(size: 12, weight: .semibold))
            Text(regel).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: Ruimte.bij)
            Text(L("Vraag Melo", "Ask Melo")).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.meloBlauw)
          }
          .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.bij)
          .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
    .task { regel = await Self.laad(extra: Self.rekeningen()) }
  }

  @MainActor static func rekeningen() -> [String] {
#if MELO_WHATSAPP
    let k = Calendar.current, vandaag = k.startOfDay(for: Date())
    return WhatsAppZelf.gedeeld.rekeningen.filter { (k.dateComponents([.day], from: vandaag, to: $0.vervalt).day ?? 99) <= 7 }
      .map { L("rekening \($0.titel)", "bill \($0.titel)") }
#else
    return []
#endif
  }

  nonisolated static func laad(extra: [String]) async -> String? {
    var delen: [String] = []
    let k = Calendar.current, nu = Date(), eind = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!
    let winkel = EKEventStore(), uur = DateFormatter(); uur.dateFormat = "HH:mm"
    if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
      let komend = winkel.events(matching: winkel.predicateForEvents(withStart: nu, end: eind, calendars: nil))
        .filter { !$0.isAllDay && ($0.startDate ?? nu) >= nu }.sorted { ($0.startDate ?? nu) < ($1.startDate ?? nu) }
      if let e = komend.first, let s = e.startDate { delen.append("\(uur.string(from: s)) \(e.title ?? "")") }
      if komend.count > 1 { delen.append(L("nog \(komend.count - 1) afspraken", "\(komend.count - 1) more")) }
    }
    if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess {
      let p = winkel.predicateForIncompleteReminders(withDueDateStarting: nil, ending: eind, calendars: nil)
      let n = await withCheckedContinuation { c in winkel.fetchReminders(matching: p) { c.resume(returning: $0?.count ?? 0) } }
      if n > 0 { delen.append(n == 1 ? L("1 herinnering", "1 reminder") : L("\(n) herinneringen", "\(n) reminders")) }
    }
    delen += extra.prefix(2)
    return delen.isEmpty ? nil : delen.joined(separator: " · ")
  }
}


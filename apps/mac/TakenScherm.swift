// Taken in beeld (Melo Plus), zoals App/TakenScherm.swift van de iPhone: de kaart in de chat (een nieuwe taak starten, of een
// voorstel goedkeuren), de pagina Taken met per taak "Wat Melo deed", en het menu in de menubalk. Kaal, zoals Over jou.
import SwiftUI
import UserNotifications

/// Boven het invoerveld: een nieuwe taak (Start / Niet doen), of een taak die op jou wacht (Zet erin / Niet doen).
/// `gemeld`: de uitkomst als bericht van Melo in de chat.
struct TaakKaart: View {
  @ObservedObject var lijst: TakenLijst
  let chat: UUID
  let gemeld: (String) -> Void

  private var wacht: Taak? { lijst.taken.first { $0.stand == .wachtOpJou && !$0.voorstel.isEmpty } }

  var body: some View {
    if let t = lijst.concept, lijst.conceptChat == chat {
      kaart(icoon: "checklist", kop: L("Nieuwe taak", "New task", "Neue Aufgabe")) {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(t.titel).font(.system(size: 14, weight: .medium))
          Text(Taken.wanneer(t)).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          ForEach(Array(Taken.stappen(t).enumerated()), id: \.offset) { i, s in
            HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
              Text("\(i + 1)").font(.system(size: 11, weight: .semibold).monospacedDigit()).foregroundStyle(MeloGezicht.huid).frame(width: 12)
              Text(s).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2)
            }
          }
        }
        knoppen(nee: { withAnimation(Beweging.groei) { lijst.concept = nil }; gemeld(L("Oké, geen taak.", "Okay, no task.", "Okay, keine Aufgabe.")) },
                ja: L("Start", "Start", "Starten")) {
          withAnimation(Beweging.groei) { lijst.concept = nil }
          Task {
            await lijst.voegToe(t)
            if t.herhaling != .eenmalig {
              gemeld(L("Afgesproken. \(Taken.wanneer(t)) doe ik dit en stuur ik je een melding.", "Deal. \(Taken.wanneer(t)) I’ll do this and send you a notification.", "Abgemacht. \(Taken.wanneer(t)) mache ich das und schicke dir eine Mitteilung."))
            } else if let u = lijst.taak(t.id), u.stand != .wachtOpJou, let uit = u.uitkomst { gemeld(uit) }
          }
        }
      }
    } else if let t = wacht {
      kaart(icoon: "calendar.badge.plus", kop: L("Melo wil dit inplannen", "Melo wants to schedule this", "Melo möchte das einplanen")) {
        ForEach(t.voorstel) { m in
          HStack(alignment: .top, spacing: Ruimte.bij) {
            Image(systemName: "calendar").foregroundStyle(.secondary).frame(width: 18)
            VStack(alignment: .leading, spacing: Ruimte.tegen) {
              Text(m.titel).font(.system(size: 14, weight: .medium))
              Text(Self.wanneer(m)).font(.system(size: 12)).foregroundStyle(.secondary)
            }
          }
        }
        Text(L("Het komt in Apple Agenda op deze Mac. Daarna kijkt Melo na of het erin staat.",
               "It goes into Apple Calendar on this Mac. Then Melo checks it’s there.",
               "Es kommt in den Apple-Kalender auf diesem Mac. Danach prüft Melo, ob es drinsteht."))
          .font(.system(size: 11)).foregroundStyle(.secondary)
        knoppen(nee: { Task { await lijst.antwoord(t.id, ja: false); gemeld(L("Oké, ik heb niets ingepland.", "Okay, I didn’t schedule anything.", "Okay, ich habe nichts eingeplant.")) } },
                ja: L("Zet erin", "Add", "Eintragen")) {
          Task { await lijst.antwoord(t.id, ja: true); if let u = lijst.taak(t.id)?.uitkomst { gemeld(u) } }
        }
      }
    }
  }

  static func wanneer(_ m: Moment) -> String {
    let d = DateFormatter(); d.locale = MeloTaal.nu.locale; d.dateFormat = "EEE d MMM, HH:mm"
    return d.string(from: m.begin) + " · \(m.minuten) min"
  }

  /// Zelfde vorm als PlanKaart (Plannen.swift).
  private func kaart<C: View>(icoon: String, kop: String, @ViewBuilder _ inhoud: () -> C) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(spacing: Ruimte.bij) {
        Image(systemName: icoon).foregroundStyle(MeloGezicht.huid)
        Text(kop).font(.system(size: 14, weight: .semibold))
      }
      inhoud()
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .frame(maxWidth: 720).padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.bij)
    .transition(Beweging.kaart)
  }

  private func knoppen(nee: @escaping () -> Void, ja: String, doe: @escaping () -> Void) -> some View {
    HStack(spacing: Ruimte.bij) {
      Button(action: nee) {
        Text(L("Niet doen", "Don’t", "Lieber nicht")).frame(maxWidth: .infinity).frame(height: 32)
          .background(Color.primary.opacity(0.08), in: Capsule()).contentShape(Capsule())
      }
      .keyboardShortcut(.cancelAction)
      Button(action: doe) {
        Text(ja).fontWeight(.semibold).foregroundStyle(Color(nsColor: .textBackgroundColor))
          .frame(maxWidth: .infinity).frame(height: 32)
          .background(Color.primary, in: Capsule()).contentShape(Capsule())
      }
      .keyboardShortcut(.defaultAction)
    }
    .buttonStyle(.plain).font(.system(size: 13))
  }
}

/// De pagina Taken in het hoofdvenster (zijbalk → Taken), ingedeeld zoals Gepland in ChatGPT (6 nov: "dit is hoe
/// gepland eruit ziet bij chatgpt, zorg dat we het zo hebben", met "houd wel de thema van melo hoe het nu is"). Links een
/// kolom met de taken en Nieuwe taak; rechts de gekozen taak, of zonder keuze "Een taak plannen" met zes kaarten.
struct TakenPagina: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject var lijst = TakenLijst.gedeeld
  @State private var gekozen: UUID?
  /// Het blad met de stappen voor een nieuwe taak; `begin` is de kaart waarmee je begon (nil = Nieuwe taak, stap 1).
  @State private var nieuw = false
  @State private var begin: String?
  @State private var zoekt = false
  @State private var zoek = ""
  @State private var filter: Filter = .alles
  @FocusState private var zoekFocus: Bool
  /// Meldingen voor Melo staan uit in Systeeminstellingen: dan zie je de uitkomst en "Zet erin" alleen hier.
  @State private var meldingenUit = false

  enum Filter: CaseIterable { case alles, wacht, mislukt
    var naam: String {
      switch self {
      case .alles: L("Alle taken", "All tasks", "Alle Aufgaben")
      case .wacht: L("Wacht op jou", "Waiting for you", "Wartet auf dich")
      case .mislukt: L("Niet gelukt", "Didn’t work", "Nicht geklappt")
      }
    }
  }

  private var zichtbaar: [Taak] {
    lijst.taken.filter { t in
      (filter == .alles || (filter == .wacht && t.stand == .wachtOpJou) || (filter == .mislukt && t.stand == .mislukt))
        && (zoek.isEmpty || t.titel.localizedCaseInsensitiveContains(zoek) || t.doel.localizedCaseInsensitiveContains(zoek))
    }
  }

  private func start(_ keuze: String?) { begin = keuze; nieuw = true }

  var body: some View {
    HStack(spacing: 0) {
      kolom.frame(width: 248)
      Divider().ignoresSafeArea()
      Group {
        if let id = gekozen, lijst.taak(id) != nil {
          ScrollView {
            TaakDetail(lijst: lijst, id: id, terugKnop: false) { withAnimation(Beweging.snel) { gekozen = nil } }
              .padding(.horizontal, 32).padding(.top, Ruimte.groep).padding(.bottom, 32)
              .frame(maxWidth: 640).frame(maxWidth: .infinity)
          }
          .id(id)
          .transition(Groei.pagina)
        } else {
          TaakPlannen(kies: start).transition(Groei.pagina)
        }
      }
      // Groeien (15 nov, Groei.swift): een taak groeit zacht op in het rechterdeel in plaats van te verspringen.
      .animation(Groei.veer, value: gekozen)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .sheet(isPresented: $nieuw) {
      NieuweAutomatisering(begin: begin) { nieuw = false }.frame(width: 560, height: 640).padding(.top, 8)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Annuleer", "Cancel", "Abbrechen")) { nieuw = false } } }
    }
    .onAppear { if let id = lijst.toon { gekozen = id; lijst.toon = nil } }
    // Zonder app-bundel (voorbeeld.sh) bestaat het meldingencentrum niet.
    .task { if Bundle.main.bundleIdentifier != nil { meldingenUit = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied } }
    .onChange(of: lijst.toon) { if let id = lijst.toon { gekozen = id; lijst.toon = nil } }
    .onChange(of: lijst.taken.map(\.id)) { oud, nu in
      // Net een taak gemaakt: die meteen rechts tonen.
      if let n = nu.first(where: { !oud.contains($0) }) { gekozen = n }
    }
  }

  // MARK: links: de kolom

  private var kolom: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: Ruimte.tegen) {
        Text(L("Taken", "Tasks", "Aufgaben")).font(.system(size: 17, weight: .semibold))
        Spacer()
        Menu {
          Picker(L("Toon", "Show", "Zeigen"), selection: $filter) {
            ForEach(Filter.allCases, id: \.self) { Text($0.naam).tag($0) }
          }
          .pickerStyle(.inline)
        } label: {
          Image(systemName: "line.3.horizontal.decrease").font(.system(size: 13, weight: .medium))
            .foregroundStyle(filter == .alles ? Color.secondary : Color.meloBlauw).frame(width: 26, height: 26)
        }
        .menuStyle(.button).buttonStyle(.borderless).menuIndicator(.hidden).fixedSize()
        .help(L("Filter", "Filter", "Filter"))
        Button {
          withAnimation(Beweging.snel) { zoekt.toggle() }
          if zoekt { zoekFocus = true } else { zoek = "" }
        } label: {
          Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary).frame(width: 26, height: 26)
        }
        .buttonStyle(.borderless).help(L("Zoek in taken", "Search tasks", "Aufgaben durchsuchen"))
      }
      .padding(.leading, 16).padding(.trailing, 10).frame(height: 36)

      if zoekt {
        TextField(L("Zoek", "Search", "Suchen"), text: $zoek).textFieldStyle(.plain).font(.system(size: 13)).focused($zoekFocus)
          .padding(.horizontal, 10).frame(height: 28)
          .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
          .padding(.horizontal, Ruimte.bij).padding(.bottom, Ruimte.bij)
          .onExitCommand { withAnimation(Beweging.snel) { zoekt = false; zoek = "" } }
      }

      KolomRij(gekozen: false) {
        Image(systemName: "plus").font(.system(size: 13, weight: .medium)).frame(width: 18)
        Text(L("Nieuwe taak", "New task", "Neue Aufgabe")).font(.system(size: 13))
      } doe: { start(nil) }
      .nieuwTip(.taakPlannen, pijl: .leading)   // Nieuw in Melo 1.2 (MELO_TAAKPLANNEN)
      .padding(.top, Ruimte.tegen)

      ScrollView {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          if zichtbaar.isEmpty {
            Text(lijst.taken.isEmpty ? L("Nog geen taken", "No tasks yet", "Noch keine Aufgaben")
                                     : L("Niets gevonden", "Nothing found", "Nichts gefunden"))
              .font(.system(size: 13)).foregroundStyle(.secondary).padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.groep)
          }
          ForEach(zichtbaar) { t in
            KolomRij(gekozen: gekozen == t.id) {
              VStack(alignment: .leading, spacing: Ruimte.tegen) {
                Text(t.titel).font(.system(size: 13)).lineLimit(1)
                Text(Taken.wanneer(t)).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
              }
              Spacer(minLength: Ruimte.tegen)
              if t.stand == .wachtOpJou || t.stand == .mislukt || t.stand == .bezig {
                Circle().fill(t.stand == .mislukt ? Color.red : Color.meloBlauw).frame(width: 7, height: 7)
                  .help(TaakDetail.stand(t) ?? "")
              }
            } doe: { withAnimation(Beweging.snel) { gekozen = t.id } }
          }
        }
        .padding(.top, Ruimte.bij)
      }
      .scrollIndicators(.never)

      VStack(alignment: .leading, spacing: Ruimte.bij) {
        if meldingenUit {
          Label(L("Meldingen staan uit voor Melo. Aanzetten kan in Systeeminstellingen › Meldingen › Melo.",
                  "Notifications are off for Melo. Turn them on in System Settings › Notifications › Melo.",
                  "Mitteilungen sind für Melo aus. Einschalten in Systemeinstellungen › Mitteilungen › Melo."),
                systemImage: "bell.slash")
            .font(.system(size: 11)).fixedSize(horizontal: false, vertical: true)
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.meloBlauw.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        Text(L("Taken draaien op deze Mac, zolang Melo loopt. Er gaat niets naar Kamelo.", "Tasks run on this Mac while Melo is running. Nothing goes to Kamelo.", "Aufgaben laufen auf diesem Mac, solange Melo läuft. Nichts geht an Kamelo."))
          .font(.system(size: 11)).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.groep)
    }
  }
}

/// Een regel in de kolom van Taken, zoals de gesprekken in de zijbalk: grijs vlak bij aanwijzen of als hij gekozen is.
private struct KolomRij<Inhoud: View>: View {
  let gekozen: Bool
  @ViewBuilder let inhoud: () -> Inhoud
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      HStack(spacing: Ruimte.bij) { inhoud() }
        .padding(.horizontal, Ruimte.bij).padding(.vertical, Ruimte.bij)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(gekozen ? Color.primary.opacity(0.08) : boven ? Color.primary.opacity(0.04) : .clear,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { boven = $0 }
    .padding(.horizontal, Ruimte.bij)
  }
}

/// Rechts zonder gekozen taak: een klok, "Een taak plannen", één regel uitleg en zes kaarten in twee kolommen. Een klik op een
/// kaart opent de stappen bij die keuze (NieuweAutomatisering, begin).
struct TaakPlannen: View {
  let kies: (String) -> Void

  /// Zes van de tien keuzes uit NieuweAutomatisering, met een titel en een zin die zeggen wat je ervan merkt.
  struct Voorstel: Identifiable { let id: String, icoon: String, titel: String, zin: String }
  /// Twee tinten per kaart (boven licht, onder donker), gelijk aan de iPhone (melo-ios App/TakenScherm.swift, TaakPlannen.kleuren).
  /// 17 nov: "dit moet ook meer zoals op de iphone".
  static let kleuren: [String: (UInt32, UInt32)] = [
    "dag": (0xFFC93C, 0xFF9500), "week": (0xFF6B6B, 0xE5303A), "sport": (0x5BD97A, 0x22A846),
    "eten": (0xFFA05C, 0xF2661F), "morgen": (0x8E7CFF, 0x5440D9), "weekend": (0xFF7AC3, 0xE0399A),
  ]
  static var voorstellen: [Voorstel] { [
    .init(id: "dag", icoon: "sun.max.fill", titel: L("Je dag, elke ochtend", "Your day, every morning", "Dein Tag, jeden Morgen"),
          zin: L("Je afspraken van vandaag en waar je nog tijd vrij hebt.", "Today’s plans and where you still have free time.", "Deine Termine von heute und wo du noch Zeit hast.")),
    .init(id: "week", icoon: "calendar", titel: L("Je week vooruit", "Your week ahead", "Deine Woche voraus"),
          zin: L("Elke zondag wat er komt en welke dagen rustig zijn.", "Every Sunday what’s coming and which days are quiet.", "Jeden Sonntag, was kommt und welche Tage ruhig sind.")),
    .init(id: "sport", icoon: "figure.run", titel: L("Sporten inplannen", "Plan workouts", "Sport einplanen"),
          zin: L("Melo zoekt elke week tijd om te sporten en vraagt eerst of het goed is.", "Melo finds time to work out each week and asks first.", "Melo sucht jede Woche Zeit für Sport und fragt vorher.")),
    .init(id: "eten", icoon: "fork.knife", titel: L("Recept voor vanavond", "Recipe for tonight", "Rezept für heute Abend"),
          zin: L("Elke middag één recept, met de boodschappen en de stappen.", "One recipe every afternoon, with the shopping and the steps.", "Jeden Nachmittag ein Rezept, mit Einkauf und Schritten.")),
    .init(id: "morgen", icoon: "moon.fill", titel: L("Klaar voor morgen", "Ready for tomorrow", "Bereit für morgen"),
          zin: L("Elke avond je afspraken van morgen, zodat je niets vergeet.", "Every evening tomorrow’s plans, so you forget nothing.", "Jeden Abend deine Termine von morgen, damit du nichts vergisst.")),
    .init(id: "weekend", icoon: "sparkles", titel: L("Ideeën voor je weekend", "Ideas for your weekend", "Ideen für dein Wochenende"),
          zin: L("Elke vrijdag drie dingen om te doen, zoals jij het graag hebt.", "Every Friday three things to do, the way you like it.", "Jeden Freitag drei Dinge zu tun, so wie du es magst.")),
  ] }

  var body: some View {
    GeometryReader { g in
    ScrollView {
      VStack(spacing: 0) {
        Image(systemName: "clock").font(.system(size: 30, weight: .regular)).foregroundStyle(.primary)
          .frame(width: 64, height: 64)
          .background(Color(nsColor: .textBackgroundColor), in: Circle())
          .overlay(Circle().strokeBorder(Color.primary.opacity(0.08)))
          .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
          .padding(.bottom, Ruimte.groep)
        Text(L("Een taak plannen", "Plan a task", "Eine Aufgabe planen")).font(.system(size: 22, weight: .semibold))
          .padding(.bottom, Ruimte.bij)
        Text(L("Melo kan doorlopende taken uitvoeren, zodat jij dat niet hoeft te doen.",
               "Melo can take care of recurring tasks, so you don’t have to.",
               "Melo kann wiederkehrende Aufgaben übernehmen, damit du es nicht musst."))
          .font(.system(size: 15)).foregroundStyle(.secondary).multilineTextAlignment(.center)
          .padding(.bottom, 32)
        // Twee kolommen; in een smal venster één (de kaarten werden anders te smal voor hun titel).
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: Ruimte.groep)], spacing: Ruimte.groep) {
          ForEach(Self.voorstellen) { v in VoorstelKaart(v: v) { kies(v.id) } }
        }
      }
      .padding(.horizontal, 32).padding(.vertical, Ruimte.los)
      .frame(maxWidth: 760)
      // In het midden als het past; anders van boven af scrollen (de klok bleef anders half buiten beeld).
      .frame(maxWidth: .infinity, minHeight: g.size.height)
    }
    .scrollIndicators(.never)
    }
  }
}

/// Een kaart van Een taak plannen, zoals de iPhone (17 nov): links het gekleurde icoon, titel en twee regels uitleg; vlak, haarlijn, zachte schaduw.
private struct VoorstelKaart: View {
  let v: TaakPlannen.Voorstel
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      HStack(alignment: .top, spacing: Ruimte.groep) {
        VoorstelTegel(icoon: v.icoon, kleur: TaakPlannen.kleuren[v.id] ?? (0x4DA8FF, 0x0C88FE))
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(v.titel).font(.system(size: 16, weight: .medium))
          Text(v.zin).font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
      }
      .padding(Ruimte.groep)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(boven ? 0.14 : 0.08)))
      .shadow(color: .black.opacity(boven ? 0.08 : 0.04), radius: boven ? 14 : 10, y: 3)
      .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    .buttonStyle(.plain)
    .onHover { h in withAnimation(Beweging.snel) { boven = h } }
    .accessibilityHint(L("Begin een nieuwe taak", "Start a new task", "Neue Aufgabe beginnen"))
  }
}

/// Het icoon van een voorstel als app-icoon: verloop van licht naar donker, wit teken (gelijk aan de iPhone, 17 nov).
private struct VoorstelTegel: View {
  let icoon: String
  let kleur: (UInt32, UInt32)
  var maat: CGFloat = 40
  var body: some View {
    let vorm = RoundedRectangle(cornerRadius: maat * 0.24, style: .continuous)
    Image(systemName: icoon).font(.system(size: maat * 0.46, weight: .semibold)).foregroundStyle(.white)
      .shadow(color: .black.opacity(0.12), radius: 1, y: 0.5)
      .frame(width: maat, height: maat)
      .background(vorm.fill(LinearGradient(colors: [Color(hex: kleur.0), Color(hex: kleur.1)], startPoint: .top, endPoint: .bottom)))
      .overlay(vorm.strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
      .accessibilityHidden(true)
  }
}

/// Het teken van een taak: een blauw blokje met het icoon van de soort, zoals de tegel van Melo.
struct TaakTeken: View {
  let soort: TaakSoort
  var grootte: CGFloat = 32
  static func icoon(_ s: TaakSoort) -> String {
    switch s {
    case .overzicht: "sun.max"
    case .inplannen: "calendar.badge.plus"
    case .terugblik: "calendar"
    case .vraag: "text.bubble"
    }
  }
  var body: some View {
    Image(systemName: Self.icoon(soort)).font(.system(size: grootte * 0.45, weight: .semibold)).foregroundStyle(MeloGezicht.huid)
      .frame(width: grootte, height: grootte)
      .background(MeloGezicht.huid.opacity(0.12), in: RoundedRectangle(cornerRadius: grootte * 0.28, style: .continuous))
  }
}

/// De stand als klein label: alleen als er iets te zien is (wacht op jou, bezig, niet gelukt, gedaan).
struct StandLabel: View {
  let t: Taak
  var body: some View {
    if let s = TaakDetail.stand(t) {
      let kleur: Color = t.stand == .mislukt ? .red : t.stand == .wachtOpJou || t.stand == .bezig ? MeloGezicht.huid : .green
      Text(s).font(.system(size: 11, weight: .medium)).foregroundStyle(kleur)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(kleur.opacity(0.12), in: Capsule())
    }
  }
}

/// Eén taak: kop met teken en wanneer, de laatste uitkomst als bericht van Melo, en "Wat Melo deed" als tijdlijn.
struct TaakDetail: View {
  @ObservedObject var lijst: TakenLijst
  let id: UUID
  /// In de kolom van de pagina Taken staat de lijst al links; dan geen "‹ Taken" (6 nov).
  var terugKnop = true
  let terug: () -> Void
  @State private var vraagWis = false

  static func stand(_ t: Taak) -> String? {
    switch t.stand {
    case .bezig: L("bezig", "working", "läuft")
    case .wachtOpJou: L("wacht op jou", "waiting for you", "wartet auf dich")
    case .mislukt: L("niet gelukt", "didn’t work", "nicht geklappt")
    case .klaar: t.herhaling == .eenmalig ? L("gedaan", "done", "erledigt") : nil
    case .gepland: nil
    }
  }

  static func tijd(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale
    f.dateFormat = Calendar.current.isDateInToday(d) ? "HH:mm" : "EEE d MMM, HH:mm"
    return f.string(from: d)
  }

  private static func icoon(_ s: Logregel.Soort) -> (String, Color) {
    switch s {
    case .gedaan: ("checkmark", .secondary)
    case .wacht: ("hand.raised.fill", MeloGezicht.huid)
    case .mislukt: ("exclamationmark", .red)
    case .nagekeken: ("checkmark.seal.fill", .green)
    }
  }

  private func kop(_ t: String) -> some View {
    Text(t).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
  }

  var body: some View {
    if let t = lijst.taak(id) {
      VStack(alignment: .leading, spacing: Ruimte.sectie) {
        HStack {
          if terugKnop {
            Button(action: terug) { Label(L("Taken", "Tasks", "Aufgaben"), systemImage: "chevron.left").font(.system(size: 13)) }
              .buttonStyle(.borderless).foregroundStyle(MeloGezicht.huid)
          }
          Spacer()
          Menu {
            Button(L("Wis taak", "Delete task", "Aufgabe löschen"), role: .destructive) { vraagWis = true }
          } label: { Image(systemName: "ellipsis").font(.system(size: 13, weight: .semibold)).frame(width: 28, height: 24) }
            .menuStyle(.button).buttonStyle(.borderless).menuIndicator(.hidden).foregroundStyle(.secondary).fixedSize()
        }

        // Kop: teken, titel, wanneer; rechts Nu doen.
        HStack(alignment: .center, spacing: Ruimte.groep) {
          TaakTeken(soort: t.soort, grootte: 48)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            HStack(spacing: Ruimte.bij) {
              Text(t.titel).font(.system(size: 22, weight: .semibold))
              StandLabel(t: t)
            }
            Text(Taken.wanneer(t) + (t.volgende.map { " · " + L("volgende ", "next ", "nächste ") + Self.tijd($0) } ?? ""))
              .font(.system(size: 13)).foregroundStyle(.secondary)
          }
          Spacer(minLength: Ruimte.groep)
          Button { Task { await lijst.doe(id, bron: .app) } } label: {
            Text(L("Nu doen", "Do it now", "Jetzt erledigen")).fontWeight(.semibold).foregroundStyle(Color(nsColor: .textBackgroundColor))
              .padding(.horizontal, 16).frame(height: 30)
              .background(Color.primary, in: Capsule()).contentShape(Capsule())
          }
          .buttonStyle(.plain).font(.system(size: 13))
          .disabled(t.stand == .bezig || t.stand == .wachtOpJou).opacity(t.stand == .bezig || t.stand == .wachtOpJou ? 0.35 : 1)
        }

        // Wat je vroeg, in je eigen woorden.
        Text("“\(t.doel)”").font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          .padding(.leading, Ruimte.groep)
          .overlay(alignment: .leading) { Capsule().fill(Color.primary.opacity(0.12)).frame(width: 2.5) }

        if t.stand == .wachtOpJou && !t.voorstel.isEmpty { voorstel(t) }
        else if let u = t.uitkomst { uitkomst(u, t) }

        VStack(alignment: .leading, spacing: Ruimte.groep) {
          kop(L("Wat Melo deed", "What Melo did", "Was Melo getan hat"))
          let regels = Array(t.log.reversed())
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(regels.enumerated()), id: \.element.id) { i, r in stap(r, laatste: i == regels.count - 1) }
          }
        }
      }
      .alert(L("Deze taak wissen?", "Delete this task?", "Diese Aufgabe löschen?"), isPresented: $vraagWis) {
        Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
        Button(L("Wis taak", "Delete task", "Aufgabe löschen"), role: .destructive) { terug(); lijst.wis(id) }
      } message: {
        Text(L("Melo doet hem dan niet meer. Wat al in je agenda staat, blijft staan.", "Melo won’t do it anymore. Anything already in your calendar stays.", "Melo erledigt sie dann nicht mehr. Was schon im Kalender steht, bleibt."))
      }
    }
  }

  /// De laatste uitkomst als bericht van Melo, zoals in de chat.
  private func uitkomst(_ u: String, _ t: Taak) -> some View {
    HStack(alignment: .top, spacing: Ruimte.groep) {
      MeloGezicht(stemming: t.stand == .mislukt ? .bezorgd : .blij, grootte: 28, levend: false)
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        Text(L("Laatste uitkomst", "Latest result", "Letztes Ergebnis") + (t.log.last.map { " · " + Self.tijd($0.tijd) } ?? ""))
          .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
        Text(u).font(.system(size: 15)).lineSpacing(3).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
    }
    .padding(Ruimte.groep)
    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
  }

  /// Wacht op jou: de momenten met Zet erin / Niet doen, zoals de kaart in de chat.
  private func voorstel(_ t: Taak) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      kop(L("Melo wil dit inplannen", "Melo wants to schedule this", "Melo möchte das einplanen"))
      ForEach(t.voorstel) { m in
        HStack(spacing: Ruimte.bij) {
          Image(systemName: "calendar").foregroundStyle(.secondary).frame(width: 18)
          Text(m.titel).font(.system(size: 14, weight: .medium))
          Text(TaakKaart.wanneer(m)).font(.system(size: 13)).foregroundStyle(.secondary)
        }
      }
      HStack(spacing: Ruimte.bij) {
        Button { Task { await lijst.antwoord(id, ja: false) } } label: {
          Text(L("Niet doen", "Don’t", "Lieber nicht")).frame(maxWidth: .infinity).frame(height: 32)
            .background(Color.primary.opacity(0.08), in: Capsule()).contentShape(Capsule())
        }
        Button { Task { await lijst.antwoord(id, ja: true) } } label: {
          Text(L("Zet erin", "Add", "Eintragen")).fontWeight(.semibold).foregroundStyle(Color(nsColor: .textBackgroundColor))
            .frame(maxWidth: .infinity).frame(height: 32)
            .background(Color.primary, in: Capsule()).contentShape(Capsule())
        }
      }
      .buttonStyle(.plain).font(.system(size: 13))
    }
    .padding(Ruimte.groep)
    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MeloGezicht.huid.opacity(0.35)))
  }

  /// Eén stap in de tijdlijn: een rondje met het teken, een lijntje naar de vorige stap, de tekst en rechts de tijd.
  private func stap(_ r: Logregel, laatste: Bool) -> some View {
    let (naam, kleur) = Self.icoon(r.soort)
    return HStack(alignment: .top, spacing: Ruimte.groep) {
      VStack(spacing: 0) {
        Image(systemName: naam).font(.system(size: 10, weight: .bold)).foregroundStyle(kleur)
          .frame(width: 22, height: 22).background(kleur.opacity(0.13), in: Circle())
        if !laatste { Rectangle().fill(Color.primary.opacity(0.1)).frame(width: 1.5).frame(maxHeight: .infinity) }
      }
      Text(r.tekst).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true).padding(.top, Ruimte.tegen).padding(.bottom, laatste ? 0 : Ruimte.groep)
      Spacer(minLength: Ruimte.groep)
      Text(Self.tijd(r.tijd)).font(.system(size: 11).monospacedDigit()).foregroundStyle(.tertiary).padding(.top, Ruimte.tegen)
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}

/// Het menu in de menubalk, zolang er taken zijn (MeloApp): wat op jou wacht, wat er komt, Open Melo. Met dit menu blijft
/// Melo lopen als je het venster sluit, zodat een taak op tijd draait.
struct TakenMenu: View {
  @ObservedObject var lijst = TakenLijst.gedeeld
  @Environment(\.openWindow) private var openWindow

  var body: some View {
    if let t = lijst.taken.first(where: { $0.stand == .wachtOpJou }) {
      Button(L("Wacht op jou: ", "Waiting for you: ", "Wartet auf dich: ") + t.titel) { open(t.id) }
    }
    if let v = lijst.komend {
      Text(L("Volgende: ", "Next: ", "Als Nächstes: ") + TaakDetail.tijd(v))
    }
    Divider()
    Button(L("Taken…", "Tasks…", "Aufgaben…")) { open(nil) }
    Button(L("Open Melo", "Open Melo", "Melo öffnen")) { openWindow(id: "melo"); NSApp.activate() }
    Divider()
    Button(L("Stop Melo", "Quit Melo", "Melo beenden")) { NSApp.terminate(nil) }.keyboardShortcut("q")
  }

  private func open(_ id: UUID?) {
    lijst.toon = id
    NSWorkspace.shared.open(URL(string: "melo://taken")!)
  }
}

// Taken in beeld (Melo Pro): de kaart in de chat (een nieuwe taak starten, of een voorstel goedkeuren) en het scherm Taken
// met per taak "Wat Melo deed". Kaal, zoals Over jou (memory 16 okt): kop, een lijst, één knop per taak.
import SwiftUI
import UserNotifications

/// Boven het invoerveld: een nieuwe taak (Start / Niet doen), of een taak die op jou wacht (Zet erin / Niet doen).
/// `gemeld`: de uitkomst als bericht van Melo in de chat.
struct TaakKaart: View {
  @ObservedObject var lijst: TakenLijst
  let gemeld: (String) -> Void

  private var wacht: Taak? { lijst.taken.first { $0.stand == .wachtOpJou && !$0.voorstel.isEmpty } }

  var body: some View {
    if let t = lijst.concept {
      kaart(icoon: "checklist", kop: L("Nieuwe taak", "New task", "Neue Aufgabe")) {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(t.titel).font(.system(size: meeschalend(16), weight: .medium))
          Text(Taken.wanneer(t)).font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
        }
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          ForEach(Array(Taken.stappen(t).enumerated()), id: \.offset) { i, s in
            HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
              Text("\(i + 1)").font(.system(size: meeschalend(15), weight: .semibold).monospacedDigit()).foregroundStyle(MeloGezicht.blauw).frame(width: 14)
              Text(s).font(.system(size: meeschalend(14))).foregroundStyle(.secondary).lineLimit(2)
            }
          }
        }
        knoppen(nee: { withAnimation(Beweging.groei) { lijst.concept = nil }; gemeld(L("Oké, geen taak.", "Okay, no task.", "Okay, keine Aufgabe.")) },
                ja: L("Start", "Start", "Starten"), id: "startTaak") {
          withAnimation(Beweging.groei) { lijst.concept = nil }
          Task {
            await lijst.voegToe(t)
            if Dagstart.wordtDagstart(overzicht: t.soort == .overzicht, vanaf: t.vanaf, dagelijks: t.herhaling == .dagelijks) {
              // Geen taak: de dagstart (keuze 4, 8 nov).
              gemeld(L("Je dagstart staat aan: elke ochtend om \(Dagstart.hhmmKlok(t.uur, t.minuut)) één melding met je dag. Aanpassen kan bij Instellingen › Meldingen.",
                       "Your morning summary is on: one notification every morning at \(Dagstart.hhmmKlok(t.uur, t.minuut)) with your day. Change it in Settings › Notifications.",
                       "Dein Tagesstart ist an: jeden Morgen um \(Dagstart.hhmmKlok(t.uur, t.minuut)) eine Mitteilung mit deinem Tag. Ändern unter Einstellungen › Mitteilungen."))
            } else if t.herhaling != .eenmalig {
              gemeld(L("Afgesproken. \(Taken.wanneer(t)) doe ik dit en stuur ik je een melding.", "Deal. \(Taken.wanneer(t)) I’ll do this and send you a notification.", "Abgemacht. \(Taken.wanneer(t)) mache ich das und schicke dir eine Mitteilung."))
            } else if let u = lijst.taak(t.id), u.stand != .wachtOpJou, let uit = u.uitkomst { gemeld(uit) }
          }
        }
      }
    } else if let t = wacht {
      kaart(icoon: "calendar.badge.plus", kop: L("Melo wil dit inplannen", "Melo wants to schedule this", "Melo möchte das einplanen")) {
        ForEach(t.voorstel) { m in
          HStack(alignment: .top, spacing: Ruimte.bij) {
            Image(systemName: "calendar").foregroundStyle(.secondary).frame(width: 20)
            VStack(alignment: .leading, spacing: Ruimte.tegen) {
              Text(m.titel).font(.system(size: meeschalend(16), weight: .medium))
              Text(Self.wanneer(m)).font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
            }
          }
        }
        knoppen(nee: { Task { await lijst.antwoord(t.id, ja: false); gemeld(L("Oké, ik heb niets ingepland.", "Okay, I didn’t schedule anything.", "Okay, ich habe nichts eingeplant.")) } },
                ja: L("Zet erin", "Add", "Eintragen"), id: "zetTaakErin") {
          Task { await lijst.antwoord(t.id, ja: true); if let u = lijst.taak(t.id)?.uitkomst { gemeld(u) } }
        }
      }
    }
  }

  static func wanneer(_ m: Moment) -> String {
    let d = DateFormatter(); d.locale = MeloTaal.nu.locale; d.dateFormat = "EEE d MMM, HH:mm"
    return d.string(from: m.begin) + " · \(m.minuten) min"
  }

  private func kaart<C: View>(icoon: String, kop: String, @ViewBuilder _ inhoud: () -> C) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(spacing: Ruimte.bij) {
        Image(systemName: icoon).foregroundStyle(MeloGezicht.blauw)
        Text(kop).font(.system(size: meeschalend(15), weight: .semibold))
      }
      inhoud()
    }
    .padding(Ruimte.groep)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.secondarySystemBackground)))
    .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij)
    .transition(Beweging.kaart)
  }

  private func knoppen(nee: @escaping () -> Void, ja: String, id: String, doe: @escaping () -> Void) -> some View {
    HStack(spacing: Ruimte.bij) {
      Button(action: nee) {
        Text(L("Niet doen", "Don’t", "Lieber nicht")).frame(maxWidth: .infinity).frame(height: 42)
          .background(Capsule().fill(Color(.tertiarySystemFill)))
      }
      Button(action: doe) {
        Text(ja).fontWeight(.semibold).foregroundStyle(Color(.systemBackground))
          .frame(maxWidth: .infinity).frame(height: 42)
          .background(Capsule().fill(Color.primary))
      }
      .accessibilityIdentifier(id)
    }
    .buttonStyle(.plain).font(.system(size: meeschalend(16)))
  }
}

/// Het scherm Taken: elke taak met wanneer en hoe het ging; tik voor "Wat Melo deed".
/// Een automatisering in drie stappen (31 okt: "als ik op automations klik, dan moet er een onboarding komen voor alle
/// automations die we kunnen maken", "veel cleaner… met stappen", "elke onboarding van elke automation moet uniek zijn en een
/// perfecte automation geven"): wat, dan per keuze alleen de vragen die erbij horen, dan wat Melo precies gaat doen.
/// De taak wordt hier zelf samengesteld (geen zin die Taken.maak moet raden). Ook om te wijzigen (`vervang`).
struct NieuweAutomatisering: View {
  @ObservedObject var lijst = TakenLijst.gedeeld
  var vervang: Taak?
  /// Begin bij deze keuze (een kaart op de pagina Taken, 6 nov, zoals de Mac): meteen de vragen van stap 2.
  var begin: String?
  var klaar: () -> Void = {}
  @State private var stap = 0
  @State private var keuze: Keuze?
  @State private var herhaling: Herhaling = .dagelijks
  @State private var tijd = Calendar.current.date(bySettingHour: 7, minute: 30, second: 0, of: Date())!
  @State private var weekdag = 1
  @State private var aantal = 3
  @State private var minuten = 60
  @State private var activiteit = ""
  @State private var opties: Set<String> = []
  @State private var personen = 2
  @State private var elkeWeek = true
  @State private var vraag = ""
  @State private var schema = ""
  /// Wat je zelf toevoegde met + (31 okt: "een + ding neerzetten dat je zelf ook iets kan neerzetten"), per groep.
  @State private var eigen: [String: [String]] = [:]
  @State private var nieuwIn: String?
  @State private var nieuwTekst = ""
  @State private var bezig = false

  /// Wat je kunt kiezen. Elk is een van de vier soorten die Taken draait, met een eigen begin en eigen vragen.
  struct Keuze: Identifiable, Equatable {
    let id: String, icoon: String, titel: String, soort: TaakSoort
    var uur = 8, minuut = 0, weekdag = 1, aantal = 3, minuten = 60, activiteit = ""
  }
  private static var keuzes: [Keuze] { [
    Keuze(id: "dag", icoon: "sun.max", titel: L("Je dag", "Your day", "Dein Tag"), soort: .overzicht, uur: 7, minuut: 30),
    Keuze(id: "week", icoon: "calendar", titel: L("Je week", "Your week", "Deine Woche"), soort: .terugblik, uur: 19, weekdag: 1),
    Keuze(id: "sport", icoon: "figure.run", titel: L("Sporten", "Workouts", "Sport"), soort: .inplannen, aantal: 3, minuten: 60, activiteit: L("Sporten", "Workout", "Sport")),
    Keuze(id: "studie", icoon: "book", titel: L("Studeren", "Studying", "Lernen"), soort: .inplannen, aantal: 4, minuten: 90, activiteit: L("Studeren", "Study", "Lernen")),
    Keuze(id: "rust", icoon: "leaf", titel: L("Tijd voor jezelf", "Time for yourself", "Zeit für dich"), soort: .inplannen, aantal: 2, minuten: 60, activiteit: L("Wandelen", "Walk", "Spazieren")),
    Keuze(id: "eten", icoon: "fork.knife", titel: L("Avondeten", "Dinner", "Abendessen"), soort: .vraag, uur: 16, minuut: 30),
    Keuze(id: "morgen", icoon: "moon", titel: L("Klaar voor morgen", "Ready for tomorrow", "Bereit für morgen"), soort: .overzicht, uur: 21),
    Keuze(id: "weekend", icoon: "sparkles", titel: L("Je weekend", "Your weekend", "Dein Wochenende"), soort: .vraag, uur: 17, weekdag: 6),
    Keuze(id: "plan", icoon: "calendar.badge.plus", titel: L("Iets anders inplannen", "Plan something else", "Etwas anderes einplanen"), soort: .inplannen, aantal: 2, minuten: 60),
    Keuze(id: "vraag", icoon: "bubble.left", titel: L("Eigen vraag", "Your own question", "Eigene Frage"), soort: .vraag, uur: 8),
  ] }

  var body: some View {
    VStack(spacing: 0) {
      // Stap 1, 2 of 3 (15 nov: de balken over de hele breedte "niet mooi"): drie korte streepjes in het midden.
      // Gedaan en nu zwart, de rest grijs. Voor VoiceOver één element "Stap 2 van 3".
      HStack(spacing: Ruimte.tegen) {
        ForEach(0..<3) { i in Capsule().fill(i <= stap ? Color.primary : Color(.systemGray5)).frame(width: 24, height: 4) }
      }
      .frame(maxWidth: .infinity)
      .animation(Beweging.groei, value: stap)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(L("Stap \(stap + 1) van 3", "Step \(stap + 1) of 3", "Schritt \(stap + 1) von 3"))
      // 24 en niet 16 of 32: het sleephandvat van het blad (presentationDragIndicator) staat bovenin; met 24 staan de
      // streepjes er net vrij onder, zonder een gat te laten. De enige maat buiten de schaal in dit blad.
      .padding(.top, 24)
      Group {
        switch stap {
        case 0: wat
        case 1: ScrollView { vragen.padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.groep) }.scrollIndicators(.never).scrollDismissesKeyboard(.interactively)
        default: ScrollView { kloptDit.padding(.horizontal, Ruimte.groep) }.scrollIndicators(.never)
        }
      }
      .frame(maxHeight: .infinity, alignment: .top)
      .transition(Beweging.komt(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity)))
      HStack(spacing: Ruimte.groep) {
        if stap > 0 {
          Button { withAnimation(Beweging.groei) { stap -= 1 } } label: {
            Image(systemName: "chevron.left").font(.system(size: meeschalend(17), weight: .semibold))
              .frame(width: 52, height: 52).background(Circle().fill(Color(.systemGray6)))
          }
          .buttonStyle(.plain).accessibilityLabel(L("Terug", "Back", "Zurück"))
        }
        Button(action: verder) {
          Group {
            if bezig { ProgressView().tint(Color(.systemBackground)) }
            else { Text(stap < 2 ? L("Verder", "Next", "Weiter") : vervang == nil ? L("Zet aan", "Turn on", "Einschalten") : L("Bewaar", "Save", "Sichern")) }
          }
          .font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(Color(.systemBackground))
          .frame(maxWidth: .infinity).frame(height: 52).background(Capsule().fill(Color.primary))
        }
        .buttonStyle(.plain).disabled(!kanVerder || bezig).opacity(kanVerder ? 1 : 0.3)
      }
      .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.groep)
    }
    .onAppear(perform: vulIn)
    .alert(nieuwIn == "schema" ? L("Je eigen schema", "Your own split", "Dein eigener Split") : L("Zelf toevoegen", "Add your own", "Selbst hinzufügen"),
           isPresented: Binding(get: { nieuwIn != nil }, set: { if !$0 { nieuwIn = nil } })) {
      TextField(nieuwIn == "schema" ? "Push, Pull, Legs" : L("Bijvoorbeeld…", "For example…", "Zum Beispiel…"), text: $nieuwTekst)
      Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
      Button(L("Voeg toe", "Add", "Hinzufügen")) { if let g = nieuwIn { voegToe(nieuwTekst, in: g) } }
    } message: {
      if nieuwIn == "schema" { Text(L("Met komma's ertussen. Melo zet ze om de beurt in je agenda.", "With commas in between. Melo puts them in your calendar in turn.", "Mit Kommas dazwischen. Melo trägt sie abwechselnd in deinen Kalender ein.")) }
    }
  }

  // MARK: stap 1: wat

  private func kop(_ t: String, _ onder: String? = nil) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      Text(t).font(.system(size: meeschalend(26), weight: .semibold))
      if let onder { Text(onder).font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
    }
    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, Ruimte.groep).padding(.bottom, Ruimte.groep)   // 16 onder de streepjes
  }

  private var wat: some View {
    ScrollView {
      kop(L("Wat moet Melo doen?", "What should Melo do?", "Was soll Melo tun?"))
      LazyVGrid(columns: [GridItem(.flexible(), spacing: Ruimte.groep), GridItem(.flexible(), spacing: Ruimte.groep)], spacing: Ruimte.groep) {
        ForEach(Self.keuzes) { k in
          Button { withAnimation(Beweging.groei) { kies(k); stap = 1 } } label: {
            VStack(alignment: .leading, spacing: Ruimte.groep) {
              Image(systemName: k.icoon).font(.system(size: meeschalend(21), weight: .medium))
              Text(k.titel).font(.system(size: meeschalend(16), weight: .medium)).multilineTextAlignment(.leading)
            }
            .padding(Ruimte.groep).frame(maxWidth: .infinity, minHeight: 100, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
              .strokeBorder(keuze == k ? Color.primary : Color(.separator).opacity(0.5), lineWidth: keuze == k ? 2 : 0.5))
          }
          .buttonStyle(.plain)
        }
      }
      .padding(.bottom, Ruimte.groep)
    }
    .scrollIndicators(.never)
    .padding(.horizontal, Ruimte.groep)
  }

  // MARK: stap 2: per keuze eigen vragen

  @ViewBuilder private var vragen: some View {
    switch keuze?.id {
    case "dag":
      kop(L("Hoe laat wil je je dag zien?", "When do you want to see your day?", "Wann willst du deinen Tag sehen?"),
          L("Melo leest je agenda en stuurt je elke ochtend wat er staat en waar je tijd vrij hebt.", "Melo reads your calendar and sends you what's on and when you're free, every morning.", "Melo liest deinen Kalender und schickt dir jeden Morgen, was ansteht und wann du frei hast."))
      rij { tijdRij(L("Om", "At", "Um")) }
    case "morgen":
      kop(L("Hoe laat wil je morgen al zien?", "When do you want to see tomorrow?", "Wann willst du morgen schon sehen?"),
          L("Elke avond je afspraken van morgen, zodat je niets vergeet.", "Every evening your plans for tomorrow, so you forget nothing.", "Jeden Abend deine Termine von morgen, damit du nichts vergisst."))
      rij { tijdRij(L("Om", "At", "Um")) }
    case "week":
      kop(L("Wanneer kijk je vooruit?", "When do you look ahead?", "Wann schaust du voraus?"),
          L("Melo zet de week die komt voor je op een rij: wat er staat en welke dagen rustig zijn.", "Melo lines up the coming week: what's on and which days are quiet.", "Melo zeigt dir die kommende Woche: was ansteht und welche Tage ruhig sind."))
      VStack(spacing: Ruimte.bij) { rij { tijdRij(L("Om", "At", "Um")) }; rij { dagRij } }
    case "sport", "studie", "rust", "plan":
      kop(keuze?.id == "plan" ? L("Wat wil je inplannen?", "What do you want to plan?", "Was willst du einplanen?")
                               : L("Hoe ziet je week eruit?", "What does your week look like?", "Wie sieht deine Woche aus?"),
          L("Melo zoekt vrije tijd in je agenda en vraagt eerst voordat er iets in komt.", "Melo finds free time in your calendar and asks before adding anything.", "Melo sucht freie Zeit in deinem Kalender und fragt, bevor etwas hineinkommt."))
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        if keuze?.id == "plan" {
          veld { TextField(L("Bijvoorbeeld gitaar spelen", "For example guitar practice", "Zum Beispiel Gitarre üben"), text: $activiteit).font(.system(size: meeschalend(17))) }
        } else if let soorten = activiteiten {
          groep(L("Wat", "What", "Was")) { chips(soorten, gekozen: [activiteit], groep: "wat") { activiteit = $0 } }
        }
        if keuze?.id == "sport" {
          // Je trainingsschema (31 okt). Het aantal volgt het schema.
          groep(L("Je schema", "Your split", "Dein Split")) {
            // Alleen de knopjes (31 okt: het tekstveld eronder "weg halen").
            chips(Self.schemas.map(\.0), gekozen: [Self.schemas.first { $0.1 == schema }?.0 ?? schema], groep: "schema") { naam in
              schema = Self.schemas.first { $0.0 == naam }?.1 ?? naam
              let n = schemaLijst.count; if n > 0 { aantal = min(max(n, aantal), 5) }
            }
          }
        }
        groep(L("Hoe vaak per week", "How often a week", "Wie oft pro Woche")) {
          chips((1...5).map(String.init), gekozen: [String(aantal)]) { aantal = Int($0) ?? aantal }
        }
        groep(L("Hoe lang", "How long", "Wie lange")) {
          chips(duren.map { "\($0) min" }, gekozen: ["\(minuten) min"]) { minuten = Int($0.split(separator: " ")[0]) ?? minuten }
        }
        rij { Toggle(L("Elke week opnieuw", "Every week again", "Jede Woche neu"), isOn: $elkeWeek).tint(MeloGezicht.blauw) }
        if elkeWeek {
          Text(L("Op zondagavond plant Melo de week die komt.", "On Sunday evening Melo plans the coming week.", "Am Sonntagabend plant Melo die kommende Woche."))
            .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).padding(.horizontal, Ruimte.tegen)
        }
      }
    case "eten":
      kop(L("Wat eet je graag?", "What do you like to eat?", "Was isst du gern?"),
          L("Elke dag één recept voor vanavond, met de ingrediënten en de stappen.", "One recipe for tonight every day, with the ingredients and the steps.", "Jeden Tag ein Rezept für heute Abend, mit Zutaten und Schritten."))
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        chips(Self.eetOpties, gekozen: opties, meer: true, groep: "eten") { o in if opties.contains(o) { opties.remove(o) } else { opties.insert(o) } }
        groep(L("Voor hoeveel personen", "For how many people", "Für wie viele Personen")) {
          chips((1...6).map(String.init), gekozen: [String(personen)]) { personen = Int($0) ?? personen }
        }
        rij { tijdRij(L("Recept om", "Recipe at", "Rezept um")) }
      }
    case "weekend":
      kop(L("Wat voor weekend?", "What kind of weekend?", "Was für ein Wochenende?"),
          L("Elke week drie ideeën voor je weekend, op het moment dat jij kiest.", "Three ideas for your weekend every week, when you choose.", "Jede Woche drei Ideen für dein Wochenende, wann du willst."))
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        chips(Self.weekendOpties, gekozen: opties, meer: true, groep: "weekend") { o in if opties.contains(o) { opties.remove(o) } else { opties.insert(o) } }
        VStack(spacing: Ruimte.bij) { rij { tijdRij(L("Om", "At", "Um")) }; rij { dagRij } }
      }
    default:
      kop(L("Wat moet Melo je vragen?", "What should Melo answer?", "Was soll Melo beantworten?"))
      VStack(spacing: Ruimte.groep) {
        veld { TextField(L("Je vraag", "Your question", "Deine Frage"), text: $vraag, axis: .vertical).lineLimit(1...3).font(.system(size: meeschalend(17))) }
        Picker("", selection: $herhaling) {
          Text(L("Elke dag", "Every day", "Jeden Tag")).tag(Herhaling.dagelijks)
          Text(L("Elke week", "Every week", "Jede Woche")).tag(Herhaling.wekelijks)
          Text(L("Eén keer", "Once", "Einmal")).tag(Herhaling.eenmalig)
        }
        .pickerStyle(.segmented)
        rij { tijdRij(L("Om", "At", "Um")) }
        if herhaling == .wekelijks { rij { dagRij } }
      }
    }
  }

  private var activiteiten: [String]? {
    switch keuze?.id {
    case "sport": [L("Sporten", "Workout", "Sport"), L("Hardlopen", "Running", "Laufen"), L("Fietsen", "Cycling", "Radfahren"), L("Zwemmen", "Swimming", "Schwimmen"), "Yoga", "Gym"]
    case "rust": [L("Wandelen", "Walk", "Spazieren"), L("Lezen", "Reading", "Lesen"), L("Niks doen", "Do nothing", "Nichts tun"), L("Iemand bellen", "Call someone", "Jemanden anrufen")]
    case "studie": [L("Studeren", "Study", "Lernen"), L("Huiswerk", "Homework", "Hausaufgaben"), L("Tentamen leren", "Exam prep", "Prüfungsvorbereitung"), L("Lezen", "Reading", "Lesen")]
    default: nil
    }
  }
  private static var schemas: [(String, String)] { [
    (L("Geen", "None", "Keiner"), ""), ("Push / Pull / Legs", "Push, Pull, Legs"), ("Upper / Lower", "Upper, Lower"),
    ("Full body", "Full body"), (L("Bro split", "Bro split", "Bro Split"), L("Borst, Rug, Benen, Schouders, Armen", "Chest, Back, Legs, Shoulders, Arms", "Brust, Rücken, Beine, Schultern, Arme")),
  ] }
  private var schemaLijst: [String] { schema.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
  private var duren: [Int] { keuze?.id == "studie" ? [45, 60, 90, 120] : [30, 45, 60, 90] }
  private static var eetOpties: [String] { [L("Snel klaar", "Quick", "Schnell"), L("Vegetarisch", "Vegetarian", "Vegetarisch"), L("Gezond", "Healthy", "Gesund"), L("Goedkoop", "Cheap", "Günstig"), L("Voor kinderen", "Kid-friendly", "Für Kinder")] }
  private static var weekendOpties: [String] { [L("Buiten", "Outdoors", "Draußen"), L("Met de kinderen", "With the kids", "Mit den Kindern"), L("Rustig", "Quiet", "Ruhig"), L("Uitgaan", "Going out", "Ausgehen"), L("Cultuur", "Culture", "Kultur"), L("Sporten", "Sports", "Sport")] }

  // MARK: stap 3: wat Melo gaat doen

  /// Je dag is de dagstart (keuze 4, 8 nov): dan staat er wat de dagstart doet, niet de stappen van een taak.
  private var stappen: [String] {
    guard keuze?.id == "dag" else { return Taken.stappen(taak) }
    let c = Calendar.current.dateComponents([.hour, .minute], from: tijd)
    let t = Dagstart.hhmmKlok(c.hour ?? 7, c.minute ?? 30)
    return [L("Elke ochtend om \(t) één melding met je afspraken, herinneringen en het weer", "One notification every morning at \(t) with your events, reminders and the weather", "Jeden Morgen um \(t) eine Mitteilung mit Terminen, Erinnerungen und Wetter"),
            L("Niets te melden: geen melding", "Nothing to report: no notification", "Nichts los: keine Mitteilung"),
            L("Een tik opent je dag in Melo", "A tap opens your day in Melo", "Ein Tipp öffnet deinen Tag in Melo"),
            L("Aanpassen of uitzetten: Instellingen › Meldingen", "Change or turn off: Settings › Notifications", "Ändern oder ausschalten: Einstellungen › Mitteilungen")]
  }

  private var kloptDit: some View {
    let t = taak
    return VStack(alignment: .leading, spacing: 0) {
      kop(L("Zo gaat het", "Here's how it goes", "So läuft es"))
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        HStack(spacing: Ruimte.groep) {
          Image(systemName: keuze?.icoon ?? "bell").font(.system(size: meeschalend(20), weight: .medium))
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(t.titel).font(.system(size: meeschalend(19), weight: .semibold))
            Text(Taken.wanneer(t)).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
          }
        }
        Divider()
        ForEach(Array(stappen.enumerated()), id: \.offset) { i, s in
          HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
            Text("\(i + 1)").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.secondary).frame(width: 18)
            Text(s).font(.system(size: meeschalend(16))).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      .padding(Ruimte.groep).frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
      .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color(.separator).opacity(0.5), lineWidth: 0.5))
    }
  }

  // MARK: bouwstenen

  /// Een rij zonder vlak eromheen, gelijk met de knopjes erboven (31 okt: "niet mooi opgelijnd").
  private func rij<V: View>(@ViewBuilder _ inhoud: () -> V) -> some View {
    inhoud().frame(minHeight: 52)
  }

  /// Een tekstveld met een grijs vlak, zodat je ziet dat je kunt typen.
  private func veld<V: View>(@ViewBuilder _ inhoud: () -> V) -> some View {
    inhoud().padding(.horizontal, 16).frame(minHeight: 52)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.tertiarySystemFill)))
  }

  private func groep<V: View>(_ titel: String, @ViewBuilder _ inhoud: () -> V) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      Text(titel).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary).padding(.horizontal, Ruimte.tegen)
      inhoud()
    }
  }

  /// Knopjes naast elkaar die doorlopen naar de volgende regel. `meer`: je mag er meer kiezen. `groep`: met een + aan het
  /// eind om zelf iets toe te voegen; dat komt erbij en is meteen gekozen.
  private func chips(_ waarden: [String], gekozen: Set<String>, meer: Bool = false, groep: String? = nil, kies: @escaping (String) -> Void) -> some View {
    StroomLayout(ruimte: 8) {
      ForEach(waarden + (groep.map { eigen[$0] ?? [] } ?? []), id: \.self) { w in
        let aan = gekozen.contains(w)
        Button { withAnimation(Beweging.snel) { kies(w) } } label: {
          Text(w).font(.system(size: meeschalend(15), weight: aan ? .semibold : .regular))
            .foregroundStyle(aan ? Color(.systemBackground) : Color.primary)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(aan ? Color.primary : Color(.tertiarySystemFill)))
        }
        .buttonStyle(.plain)
      }
      if let groep {
        Button { nieuwTekst = ""; nieuwIn = groep } label: {
          // Zelfde maat als de knopjes: dezelfde letter en marges.
          Text(verbatim: "+").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(Color.primary)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(Color(.tertiarySystemFill)))
        }
        .buttonStyle(.plain).accessibilityLabel(L("Zelf toevoegen", "Add your own", "Selbst hinzufügen"))
      }
    }
  }

  /// Na het venster van +: erbij zetten en kiezen.
  private func voegToe(_ tekst: String, in groep: String) {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return }
    switch groep {
    case "schema":
      schema = t
      let n = schemaLijst.count; if n > 0 { aantal = min(max(n, aantal), 5) }
      eigen[groep] = [t]
    case "wat": eigen[groep, default: []].append(t); activiteit = t
    default: eigen[groep, default: []].append(t); opties.insert(t)
    }
  }

  private func tijdRij(_ label: String) -> some View {
    DatePicker(label, selection: $tijd, displayedComponents: .hourAndMinute)
  }

  /// Zoals de tijd: links het woord, rechts een grijs pilletje (31 okt: "dag ------ selectiemenu").
  private var dagRij: some View {
    HStack {
      Text(L("Dag", "Day", "Tag"))
      Spacer()
      Menu {
        Picker(L("Dag", "Day", "Tag"), selection: $weekdag) {
          ForEach(1...7, id: \.self) { d in Text(Self.dagNaam(d).capitalized).tag(d) }
        }
      } label: {
        Text(Self.dagNaam(weekdag).capitalized).foregroundStyle(Color.primary)
          .padding(.horizontal, 12).padding(.vertical, 7)
          .background(Capsule().fill(Color(.tertiarySystemFill)))
      }
    }
  }

  private static func dagNaam(_ d: Int) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale
    return f.weekdaySymbols[d - 1].lowercased()
  }

  // MARK: de taak zelf

  /// De taak, met alles al ingevuld: soort, moment, aantal, duur, de vraag. De app rekent het volgende moment uit.
  private var taak: Taak {
    let k = keuze ?? Self.keuzes[0]
    let c = Calendar.current.dateComponents([.hour, .minute], from: tijd)
    var t = Taak(doel: "", titel: k.titel, soort: k.soort, herhaling: .dagelijks, uur: c.hour ?? 8, minuut: c.minute ?? 0, weekdag: weekdag)
    switch k.id {
    case "dag":
      t.titel = L("Je dag", "Your day", "Dein Tag")
    case "morgen":
      t.titel = L("Klaar voor morgen", "Ready for tomorrow", "Bereit für morgen"); t.vanaf = 1
    case "week":
      t.herhaling = .wekelijks; t.vanaf = weekdag == 1 ? 1 : 0; t.dagen = 7
      t.titel = L("Je week vooruit", "Your week ahead", "Deine Woche voraus")
    case "sport", "studie", "rust", "plan":
      let a = activiteit.trimmingCharacters(in: .whitespacesAndNewlines)
      t.activiteit = a.prefix(1).uppercased() + a.dropFirst()
      t.aantal = aantal; t.minuten = minuten
      t.titel = t.activiteit + " " + L("inplannen", "scheduling", "einplanen")
      if k.id == "sport", !schemaLijst.isEmpty { t.schema = schemaLijst; t.titel = schemaLijst.joined(separator: " / ") }
      // Elke week opnieuw: op zondag om 18:00 de week die komt. Anders nu, voor de komende 7 dagen.
      if elkeWeek { t.herhaling = .wekelijks; t.weekdag = 1; t.uur = 18; t.minuut = 0; t.vanaf = 1; t.dagen = 7 }
      else { t.herhaling = .eenmalig; t.vanaf = 0; t.dagen = 7 }
    case "eten":
      let wens = Array(opties).sorted().joined(separator: ", ").lowercased()
      t.vraag = L("Geef me één recept voor vanavond voor \(personen) \(personen == 1 ? "persoon" : "personen")\(wens.isEmpty ? "" : " (\(wens))"), met de ingrediënten en de stappen",
                  "Give me one recipe for tonight for \(personen) \(personen == 1 ? "person" : "people")\(wens.isEmpty ? "" : " (\(wens))"), with the ingredients and the steps",
                  "Gib mir ein Rezept für heute Abend für \(personen) \(personen == 1 ? "Person" : "Personen")\(wens.isEmpty ? "" : " (\(wens))"), mit den Zutaten und den Schritten")
      t.titel = L("Recept voor vanavond", "Recipe for tonight", "Rezept für heute Abend")
    case "weekend":
      t.herhaling = .wekelijks
      let wens = Array(opties).sorted().joined(separator: ", ").lowercased()
      t.vraag = L("Geef me drie ideeën voor dit weekend\(wens.isEmpty ? "" : " (\(wens))"). Per idee één zin.",
                  "Give me three ideas for this weekend\(wens.isEmpty ? "" : " (\(wens))"). One sentence per idea.",
                  "Gib mir drei Ideen für dieses Wochenende\(wens.isEmpty ? "" : " (\(wens))"). Ein Satz pro Idee.")
      t.titel = L("Ideeën voor je weekend", "Ideas for your weekend", "Ideen für dein Wochenende")
    default:
      t.herhaling = herhaling
      t.vraag = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
      t.titel = String(t.vraag.prefix(32))
    }
    t.doel = t.vraag.isEmpty ? t.titel + " · " + Taken.wanneer(t) : t.vraag
    t.keuze = k.id; t.opties = opties.isEmpty ? nil : Array(opties)
    t.volgende = Taken.volgende(t, na: Date())
    return t
  }

  private var kanVerder: Bool {
    switch stap {
    case 0: keuze != nil
    case 1:
      switch keuze?.id {
      case "vraag": !vraag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      case "plan": !activiteit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      default: true
      }
    default: true
    }
  }

  private func kies(_ k: Keuze) {
    keuze = k; weekdag = k.weekdag; aantal = k.aantal; minuten = k.minuten; activiteit = k.activiteit
    opties = []; vraag = ""; schema = ""; herhaling = .dagelijks; elkeWeek = true
    tijd = Calendar.current.date(bySettingHour: k.uur, minute: k.minuut, second: 0, of: Date())!
  }

  private func verder() {
    guard stap == 2 else { withAnimation(Beweging.groei) { stap += 1 }; return }
    bezig = true
    let t = taak
    Task {
      if let vervang { lijst.wis(vervang.id) }
      await lijst.voegToe(t)
      bezig = false; klaar()
    }
  }

  /// Wijzigen: de keuzes van de automatisering zelf.
  private func vulIn() {
#if DEBUG
    // Proef: `-autoStap 1|2 [-autoKeuze id]` toont die stap (screenshots zonder tikken).
    if let i = Proef.args.firstIndex(of: "-autoStap"), i + 1 < Proef.args.count, let n = Int(Proef.args[i + 1]) {
      let k = Proef.args.firstIndex(of: "-autoKeuze").flatMap { j in Self.keuzes.first { j + 1 < Proef.args.count && $0.id == Proef.args[j + 1] } }
      kies(k ?? Self.keuzes[0]); stap = n
    }
#endif
    if vervang == nil, let b = begin, let k = Self.keuzes.first(where: { $0.id == b }) { kies(k); stap = 1; return }
    guard let t = vervang else { return }
    let k = Self.keuzes.first { $0.id == t.keuze } ?? Self.keuzes.first { $0.soort == t.soort && $0.id != "morgen" } ?? Self.keuzes[0]
    kies(k)
    weekdag = t.weekdag; aantal = t.aantal; minuten = t.minuten; herhaling = t.herhaling
    if !t.activiteit.isEmpty { activiteit = t.activiteit }
    if k.id == "vraag" { vraag = t.vraag }
    opties = Set(t.opties ?? [])
    schema = (t.schema ?? []).joined(separator: ", ")
    // Wat je eerder zelf toevoegde, weer als knopje.
    let vast = Set(Self.eetOpties + Self.weekendOpties)
    let los = opties.filter { !vast.contains($0) }
    if !los.isEmpty { eigen[k.id == "weekend" ? "weekend" : "eten"] = Array(los) }
    if !schema.isEmpty, !Self.schemas.contains(where: { $0.1 == schema }) { eigen["schema"] = [schema] }
    if let a = activiteiten, !activiteit.isEmpty, !a.contains(activiteit) { eigen["wat"] = [activiteit] }
    elkeWeek = t.herhaling == .wekelijks
    if k.soort != .inplannen { tijd = Calendar.current.date(bySettingHour: t.uur, minute: t.minuut, second: 0, of: Date()) ?? tijd }
    stap = 1
  }
}

/// Knopjes naast elkaar, die doorlopen naar de volgende regel.
struct StroomLayout: Layout {
  var ruimte: CGFloat = 8
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let breed = proposal.width ?? .infinity
    var x: CGFloat = 0, y: CGFloat = 0, regel: CGFloat = 0, max: CGFloat = 0
    for s in subviews {
      let m = s.sizeThatFits(.unspecified)
      if x > 0 && x + m.width > breed { x = 0; y += regel + ruimte; regel = 0 }
      x += m.width + ruimte; regel = Swift.max(regel, m.height); max = Swift.max(max, x - ruimte)
    }
    return CGSize(width: proposal.width ?? max, height: y + regel)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var x = bounds.minX, y = bounds.minY, regel: CGFloat = 0
    for s in subviews {
      let m = s.sizeThatFits(.unspecified)
      if x > bounds.minX && x + m.width > bounds.maxX { x = bounds.minX; y += regel + ruimte; regel = 0 }
      s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(m))
      x += m.width + ruimte; regel = Swift.max(regel, m.height)
    }
  }
}

/// De pagina Taken, zoals Melo voor Mac sinds 6 nov (TakenScherm.swift op branch gepland: Gepland in ChatGPT, in het thema
/// van Melo; 6 nov: "artefacten op mac zijn beter, die moeten ook op telefoon en de taken ook"). Bovenaan Taken met
/// filter, zoeken en +; dan je taken; dan "Een taak plannen" met zes kaarten die meteen de vragen bij die keuze openen. Zonder
/// taken staat "Een taak plannen" groot, met de klok. Een tik op een taak: de taak met "Wat Melo deed" als tijdlijn.
struct TakenScherm: View {
  @ObservedObject var lijst = TakenLijst.gedeeld
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei
  @Environment(\.dismiss) private var weg
  @State private var pad: [UUID] = []
  /// Het blad met de stappen; `begin` is de kaart waarmee je begon (nil = +, stap 1).
  @State private var nieuw = false
  @State private var begin: String?
  @State private var zoekt = false
  @State private var zoek = ""
  @State private var filter: Filter = .alles
  @FocusState private var zoekFocus: Bool
  /// Meldingen voor Melo staan uit: dan zie je de uitkomst en "Zet erin" alleen hier.
  @State private var meldingenUit = false
  @ObservedObject private var wekkers = Wekkers.gedeeld
  /// De dagstart (App/Proactief.swift): sinds keuze 4 (8 nov) de enige ochtendfunctie; hier als rij naar Instellingen › Meldingen.
  @AppStorage(ProactiefInstelling.dagstart) private var dagstart = false
  @AppStorage(ProactiefInstelling.uur) private var dagUur = 7
  @AppStorage(ProactiefInstelling.minuut) private var dagMinuut = 30
  /// Eén keer na de omzetting van een oude taak "Je dag" (TakenLijst.zetJeDagOm): wat er gebeurde.
  @AppStorage(TakenLijst.omzetBerichtSleutel) private var omzetBericht = ""

  enum Filter: CaseIterable { case alles, wacht, mislukt
    var naam: String {
      switch self {
      case .alles: L("Alle taken", "All tasks", "Alle Aufgaben")
      case .wacht: L("Wacht op jou", "Waiting for you", "Wartet auf dich")
      case .mislukt: L("Niet gelukt", "Didn’t work", "Nicht geklappt")
      }
    }
  }

  /// Zelfde filter als de Mac (TakenPagina.zichtbaar).
  static func zichtbaar(_ taken: [Taak], filter: Filter, zoek: String) -> [Taak] {
    taken.filter { t in
      (filter == .alles || (filter == .wacht && t.stand == .wachtOpJou) || (filter == .mislukt && t.stand == .mislukt))
        && (zoek.isEmpty || t.titel.localizedCaseInsensitiveContains(zoek) || t.doel.localizedCaseInsensitiveContains(zoek))
    }
  }

  private func start(_ keuze: String?) { begin = keuze; nieuw = true }

  var body: some View {
    NavigationStack(path: $pad) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          kop
          if lijst.taken.isEmpty && wekkers.lijst.isEmpty && !dagstart {
            TaakPlannen(groot: true, kies: start).padding(.top, Ruimte.sectie)
          } else {
            if !wekkers.lijst.isEmpty { wekkerBlok.padding(.bottom, Ruimte.sectie) }
            if dagstart { dagstartRij.padding(.bottom, lijst.taken.isEmpty ? 36 : 0) }
            if !lijst.taken.isEmpty { takenBlok.padding(.bottom, Ruimte.sectie) }
            TaakPlannen(groot: false, zonder: dagstart ? ["dag"] : [], kies: start)
          }
          onder.padding(.top, Ruimte.sectie)
        }
        .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.tegen).padding(.bottom, Ruimte.sectie)
        .leesbreed()
      }
      .scrollIndicators(.never)
      .scrollDismissesKeyboard(.interactively)
      .background(Color(.systemBackground))
      .navigationTitle("")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("Klaar", "Done", "Fertig")) { weg() }.fontWeight(.semibold) } }
      .sheet(isPresented: $nieuw) {
        NieuweAutomatisering(begin: begin) { nieuw = false }
          .id(begin ?? "")
          .groeitUit(begin == nil ? "nieuw" : nil, in: groei)
          .presentationDetents([.large]).presentationDragIndicator(.visible)
      }
      .navigationDestination(for: UUID.self) { id in TaakDetail(lijst: lijst, id: id).groeitUit(id, in: groei) }
    }
    .accessibilityIdentifier("takenScherm")
    .onAppear {
      wekkers.ververs(); if let id = lijst.toon { pad = [id]; lijst.toon = nil }
#if DEBUG
      // `-taakBegin sport`: alsof je op die kaart tikte (screenshot van de vragen bij die keuze).
      if let b = Proef.waarde("-taakBegin") { Task { try? await Task.sleep(for: .seconds(0.6)); start(b) } }
#endif
    }
    .onChange(of: lijst.toon) { if let id = lijst.toon { pad = [id]; lijst.toon = nil } }
    .onChange(of: lijst.taken.map(\.id)) { oud, nu in
      // Net een taak gemaakt: die meteen tonen (zoals de Mac hem rechts zet).
      if let n = nu.first(where: { !oud.contains($0) }), !nieuw { pad = [n] }
      else if let n = nu.first(where: { !oud.contains($0) }) { Task { try? await Task.sleep(for: .milliseconds(450)); pad = [n] } }
    }
    .task { meldingenUit = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied }
  }

  // MARK: bovenaan

  private var kop: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: Ruimte.bij) {
        Text(L("Taken", "Tasks", "Aufgaben")).font(.system(size: meeschalend(30), weight: .semibold))
        Spacer(minLength: Ruimte.bij)
        if !lijst.taken.isEmpty {
          Menu {
            Picker(L("Toon", "Show", "Zeigen"), selection: $filter) {
              ForEach(Filter.allCases, id: \.self) { Text($0.naam).tag($0) }
            }
          } label: { TaakRondKnop.vorm(icoon: "line.3.horizontal.decrease", aan: filter != .alles) }
          .accessibilityLabel(L("Filter", "Filter", "Filter"))
          TaakRondKnop(icoon: "magnifyingglass", naam: L("Zoek in taken", "Search tasks", "Aufgaben durchsuchen"), aan: zoekt) {
            withAnimation(Beweging.snel) { zoekt.toggle() }
            if zoekt { zoekFocus = true } else { zoek = "" }
          }
        }
        TaakRondKnop(icoon: "plus", naam: L("Nieuwe taak", "New task", "Neue Aufgabe")) { start(nil) }
          .accessibilityIdentifier("nieuweTaak")
          .groeiBron("nieuw", in: groei, hoek: 22)
      }
      if zoekt {
        HStack(spacing: Ruimte.bij) {
          Image(systemName: "magnifyingglass").foregroundStyle(.tertiary)
          TextField(L("Zoek in taken", "Search tasks", "Aufgaben durchsuchen"), text: $zoek).focused($zoekFocus).submitLabel(.search)
          if !zoek.isEmpty {
            Button { zoek = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain).foregroundStyle(.tertiary)
              .accessibilityLabel(L("Wis", "Clear", "Löschen"))
          }
        }
        .font(.system(size: meeschalend(17)))
        .padding(.horizontal, 14).frame(height: 44)
        .background(Capsule().fill(Color(.tertiarySystemFill)))
        .padding(.top, Ruimte.groep)
        .transition(Beweging.komt(.opacity.combined(with: .move(edge: .top))))
      }
      if !omzetBericht.isEmpty {
        HStack(alignment: .top, spacing: Ruimte.bij) {
          Label(omzetBericht, systemImage: "sun.max")
            .font(.system(size: meeschalend(14))).fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
          Button(L("OK", "OK", "OK")) { withAnimation(Beweging.groei) { omzetBericht = "" } }
            .font(.system(size: meeschalend(14), weight: .semibold)).frame(minWidth: 44, minHeight: 44)
            .accessibilityIdentifier("omzetOK")
        }
        .padding(.leading, 14).padding(.trailing, 4).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
        .background(MeloGezicht.blauw.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.top, Ruimte.groep)
        .accessibilityIdentifier("omzetBericht")
      }
      if meldingenUit {
        Label(L("Meldingen staan uit voor Melo. Aanzetten kan in Instellingen › Apps › Melo › Meldingen.",
                "Notifications are off for Melo. Turn them on in Settings › Apps › Melo › Notifications.",
                "Mitteilungen sind für Melo aus. Einschalten in Einstellungen › Apps › Melo › Mitteilungen."),
              systemImage: "bell.slash")
          .font(.system(size: meeschalend(14))).fixedSize(horizontal: false, vertical: true)
          .padding(Ruimte.groep).frame(maxWidth: .infinity, alignment: .leading)
          .background(MeloGezicht.blauw.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
          .padding(.top, Ruimte.groep)
      }
    }
    .padding(.bottom, Ruimte.groep)
  }

  // MARK: je taken

  private var takenBlok: some View {
    let zicht = Self.zichtbaar(lijst.taken, filter: filter, zoek: zoek)
    return VStack(alignment: .leading, spacing: 0) {
      if zicht.isEmpty {
        Text(L("Niets gevonden", "Nothing found", "Nichts gefunden")).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
          .padding(.vertical, Ruimte.groep)
      }
      ForEach(zicht) { t in
        NavigationLink(value: t.id) { TaakRegel(t: t) }.buttonStyle(.plain).groeiBron(t.id, in: groei, hoek: 12)
        if t.id != zicht.last?.id { Divider().padding(.leading, 42 + Ruimte.groep) }   // waar de tekst begint: TaakTeken (42) plus de ruimte
      }
    }
  }

  /// De dagstart als rij, bovenaan (keuze 4, 8 nov): een tik opent Instellingen › Meldingen, waar je tijd en aan/uit zet.
  private var dagstartRij: some View {
    NavigationLink {
      ScrollView { MeldingenTab().padding(.horizontal, Ruimte.groep) }
        .navigationTitle(L("Meldingen", "Notifications", "Mitteilungen")).navigationBarTitleDisplayMode(.inline)
        .groeitUit("dagstart", in: groei)
    } label: {
      HStack(spacing: Ruimte.groep) {
        TaakTeken(soort: .overzicht)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(L("Je dag", "Your day", "Dein Tag")).font(.system(size: meeschalend(17), weight: .medium)).lineLimit(1)
          Text(L("Dagstart · elke ochtend om \(Dagstart.hhmmKlok(dagUur, dagMinuut))", "Morning summary · every morning at \(Dagstart.hhmmKlok(dagUur, dagMinuut))", "Tagesstart · jeden Morgen um \(Dagstart.hhmmKlok(dagUur, dagMinuut))"))
            .font(.system(size: meeschalend(14))).foregroundStyle(.secondary).lineLimit(1)
        }
        Spacer(minLength: Ruimte.bij)
        Image(systemName: "chevron.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.tertiary)
      }
      .padding(.vertical, Ruimte.bij)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("dagstartRij")
    .groeiBron("dagstart", in: groei, hoek: 12)
  }

  /// Wekkers die Melo zette (Wekker.swift). Apple zet ze niet in Klok, dus hier (31 okt).
  private var wekkerBlok: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(L("Wekkers", "Alarms", "Wecker")).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary).padding(.bottom, Ruimte.tegen)
      ForEach(wekkers.lijst) { w in
        let zin = Wekker.zin(w.op, nu: Date())
        HStack(spacing: Ruimte.groep) {
          Image(systemName: "alarm").font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(MeloGezicht.blauw)
            .frame(width: 42, height: 42).background(MeloGezicht.blauw.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
          Text(zin.prefix(1).uppercased() + zin.dropFirst()).font(.system(size: meeschalend(17), weight: .medium))
          Spacer()
          Button { withAnimation(Beweging.snel) { wekkers.weg(w.id) } } label: { Image(systemName: "xmark.circle.fill").font(.system(size: meeschalend(20))).foregroundStyle(.tertiary) }
            .buttonStyle(.plain).accessibilityLabel(L("Wekker weghalen", "Remove alarm", "Wecker entfernen"))
        }
        .padding(.vertical, Ruimte.bij)
      }
      Text(L("Wekkers van Melo staan niet in Klok. Ze gaan wel af zoals een gewone wekker.", "Melo's alarms aren't in Clock. They still go off like a normal alarm.",
             "Melos Wecker stehen nicht in der Uhr. Sie klingeln trotzdem wie ein normaler Wecker."))
        .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).padding(.top, Ruimte.tegen)
    }
  }

  // MARK: onderaan

  /// Precies op tijd, of bij thuiskomst: een automatisering in Opdrachten met "Doe mijn Melo-taken" (TakenIntents.swift).
  private var onder: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      if !lijst.taken.isEmpty {
        Button { if let u = URL(string: "shortcuts://") { UIApplication.shared.open(u) } } label: {
          Label(L("Koppel aan een moment of plek", "Link to a time or place", "Mit Zeit oder Ort verknüpfen"), systemImage: "clock.badge.checkmark")
            .font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary)
            .padding(.horizontal, 16).frame(height: 44)
            .background(Capsule().fill(Color(.tertiarySystemFill)))
        }
        .buttonStyle(.plain)
        Text(L("Opdrachten › Automatisering › + › kies een tijd of plek › Doe mijn Melo-taken.", "Shortcuts › Automation › + › pick a time or place › Do my Melo tasks.", "Kurzbefehle › Automation › + › Zeit oder Ort wählen › Erledige meine Melo-Aufgaben."))
          .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      Text(L("Taken draaien op je iPhone. Er gaat niets naar Kamelo.", "Tasks run on your iPhone. Nothing goes to Kamelo.", "Aufgaben laufen auf deinem iPhone. Nichts geht an Kamelo."))
        .font(.system(size: meeschalend(15))).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: lijst.taken.isEmpty ? .center : .leading)
    }
  }
}

/// Ronde knop bovenaan Taken, zoals in het menu (Menu.swift). `aan`: zwart vlak, wit teken.
private struct TaakRondKnop: View {
  let icoon: String, naam: String
  var aan = false
  let doe: () -> Void
  var body: some View {
    Button(action: doe) { Self.vorm(icoon: icoon, aan: aan) }.buttonStyle(.plain).accessibilityLabel(naam)
  }
  static func vorm(icoon: String, aan: Bool) -> some View {
    Image(systemName: icoon).font(.system(size: meeschalend(16), weight: .medium))
      .foregroundStyle(aan ? Color(.systemBackground) : Color.primary)
      .frame(width: 42, height: 42)
      .background(Circle().fill(aan ? Color.primary : Color(.systemBackground)))
      .overlay(Circle().strokeBorder(Color.primary.opacity(aan ? 0 : 0.1)))
      .shadow(color: .black.opacity(0.06), radius: 4, y: 1)
      .contentShape(Circle())
  }
}

/// "Een taak plannen": zonder taken groot, met een klok en één regel uitleg; met taken als kopje boven de kaarten. Zes kaarten
/// van de tien keuzes uit NieuweAutomatisering; een tik opent de vragen bij die keuze. Zelfde zes, kleuren en zinnen als de Mac.
struct TaakPlannen: View {
  let groot: Bool
  /// Kaarten die hier niet horen: "dag" als de dagstart al aan staat (die staat dan als rij bovenaan).
  var zonder: Set<String> = []
  let kies: (String) -> Void

  struct Voorstel: Identifiable { let id: String, icoon: String, titel: String, zin: String }
  /// Twee tinten per kaart (boven licht, onder donker), zoals de app-iconen bij Koppelingen (6 nov: "clean en kleurtjes").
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
    VStack(alignment: groot ? .center : .leading, spacing: 0) {
      if groot {
        Image(systemName: "clock").font(.system(size: meeschalend(28), weight: .regular)).foregroundStyle(.primary)
          .frame(width: 64, height: 64)
          .background(Color(.systemBackground), in: Circle())
          .overlay(Circle().strokeBorder(Color.primary.opacity(0.08)))
          .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
          .padding(.bottom, Ruimte.groep)
        Text(L("Een taak plannen", "Plan a task", "Eine Aufgabe planen")).font(.system(size: meeschalend(22), weight: .semibold))
          .padding(.bottom, Ruimte.bij)
        Text(L("Melo kan doorlopende taken uitvoeren, zodat jij dat niet hoeft te doen.",
               "Melo can take care of recurring tasks, so you don’t have to.",
               "Melo kann wiederkehrende Aufgaben übernehmen, damit du es nicht musst."))
          .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.sectie)
      } else {
        Text(L("Een taak plannen", "Plan a task", "Eine Aufgabe planen")).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
          .padding(.bottom, Ruimte.groep)
      }
      // Eén kolom op de iPhone, twee op de iPad (zoals de Mac op een smal en een breed venster).
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: Ruimte.groep)], spacing: Ruimte.groep) {
        ForEach(Self.voorstellen.filter { !zonder.contains($0.id) }) { v in VoorstelKaart(v: v) { kies(v.id) } }
      }
    }
    .frame(maxWidth: .infinity)
  }
}

/// Een kaart van Een taak plannen: links het gekleurde icoon, titel en twee regels uitleg; wit vlak, haarlijn, zachte schaduw.
private struct VoorstelKaart: View {
  let v: TaakPlannen.Voorstel
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      HStack(alignment: .top, spacing: Ruimte.groep) {
        VoorstelTegel(icoon: v.icoon, kleur: TaakPlannen.kleuren[v.id] ?? (0x4DA8FF, 0x0C88FE))
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(v.titel).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary)
          Text(v.zin).font(.system(size: meeschalend(14))).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
      }
      .padding(Ruimte.groep)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
      .shadow(color: .black.opacity(0.04), radius: 10, y: 3)
      .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Begin een nieuwe taak", "Start a new task", "Neue Aufgabe beginnen"))
    .accessibilityIdentifier("plan-" + v.id)
  }
}

/// Het icoon van een voorstel als app-icoon: verloop van licht naar donker, wit teken (zoals de Mac).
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

/// Het teken van een taak: een blauw blokje met het icoon van de soort, zoals de tegel van Melo (zoals de Mac).
struct TaakTeken: View {
  let soort: TaakSoort
  var grootte: CGFloat = 42
  static func icoon(_ s: TaakSoort) -> String {
    switch s {
    case .overzicht: "sun.max"
    case .inplannen: "calendar.badge.plus"
    case .terugblik: "calendar"
    case .vraag: "text.bubble"
    }
  }
  var body: some View {
    Image(systemName: Self.icoon(soort)).font(.system(size: grootte * 0.42, weight: .semibold)).foregroundStyle(MeloGezicht.blauw)
      .frame(width: grootte, height: grootte)
      .background(MeloGezicht.blauw.opacity(0.12), in: RoundedRectangle(cornerRadius: grootte * 0.26, style: .continuous))
      .accessibilityHidden(true)
  }
}

/// De stand als klein label: alleen als er iets te zien is (wacht op jou, bezig, niet gelukt, gedaan).
struct StandLabel: View {
  let t: Taak
  var body: some View {
    if let s = TaakDetail.stand(t) {
      let kleur: Color = t.stand == .mislukt ? .red : t.stand == .wachtOpJou || t.stand == .bezig ? MeloGezicht.blauw : .green
      Text(s).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(kleur)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(kleur.opacity(0.12), in: Capsule())
    }
  }
}

/// Een taak in de lijst: teken, titel, wanneer en rechts een stip als er iets is (wacht op jou, bezig, niet gelukt).
private struct TaakRegel: View {
  let t: Taak
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      TaakTeken(soort: t.soort)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(t.titel).font(.system(size: meeschalend(17), weight: .medium)).lineLimit(1)
        HStack(spacing: Ruimte.bij) {
          Text(Taken.wanneer(t))
          if let s = TaakDetail.stand(t) { Text("·"); Text(s).foregroundStyle(t.stand == .mislukt ? .red : t.stand == .wachtOpJou ? MeloGezicht.blauw : .secondary) }
        }
        .font(.system(size: meeschalend(14))).foregroundStyle(.secondary).lineLimit(1)
      }
      Spacer(minLength: Ruimte.bij)
      if t.stand == .wachtOpJou || t.stand == .mislukt || t.stand == .bezig {
        Circle().fill(t.stand == .mislukt ? Color.red : MeloGezicht.blauw).frame(width: 8, height: 8).accessibilityHidden(true)
      }
      Image(systemName: "chevron.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.tertiary)
    }
    .padding(.vertical, Ruimte.bij)
    .contentShape(Rectangle())
  }
}

/// Eén taak, zoals de Mac: kop met teken, titel en stand, wanneer en de volgende keer; Nu doen en Wijzig; wat je vroeg; de
/// laatste uitkomst als bericht van Melo (of de momenten met Zet erin als hij op jou wacht); "Wat Melo deed" als tijdlijn.
struct TaakDetail: View {
  @ObservedObject var lijst: TakenLijst
  let id: UUID
  @Environment(\.dismiss) private var weg
  @State private var wijzig = false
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

  /// Een uitkomst met opmaak: "* " en "- " aan het begin van een regel worden "• ", en **vet** wordt vet.
  static func opgemaakt(_ t: String) -> AttributedString {
    let regels = t.components(separatedBy: "\n").map { r -> String in
      let k = r.trimmingCharacters(in: .whitespaces)
      for teken in ["* ", "- "] where k.hasPrefix(teken) { return "• " + k.dropFirst(teken.count) }
      return r
    }.joined(separator: "\n").replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
    return (try? AttributedString(markdown: regels, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(regels)
  }

  private static func icoon(_ s: Logregel.Soort) -> (String, Color) {
    switch s {
    case .gedaan: ("checkmark", .secondary)
    case .wacht: ("hand.raised.fill", MeloGezicht.blauw)
    case .mislukt: ("exclamationmark", .red)
    case .nagekeken: ("checkmark.seal.fill", .green)
    }
  }

  private func kopje(_ t: String) -> some View {
    Text(t).font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(.secondary)
  }

  var body: some View {
    if let t = lijst.taak(id) {
      ScrollView {
        VStack(alignment: .leading, spacing: Ruimte.sectie) {
          // Kop: teken, titel met stand, wanneer.
          VStack(alignment: .leading, spacing: Ruimte.groep) {
            TaakTeken(soort: t.soort, grootte: 52)
            VStack(alignment: .leading, spacing: Ruimte.bij) {
              Text(t.titel).font(.system(size: meeschalend(26), weight: .semibold)).fixedSize(horizontal: false, vertical: true)
              StandLabel(t: t)
              Text(Taken.wanneer(t) + (t.volgende.map { " · " + L("volgende ", "next ", "nächste ") + Self.tijd($0) } ?? ""))
                .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
            }
            HStack(spacing: Ruimte.bij) {
              // Een vraag (recept, antwoord) gaat naar de chat, ook als hij op de achtergrond nog bezig is (18 nov).
              let inChat = t.soort == .vraag
              let kanNu = inChat || !(t.stand == .bezig || t.stand == .wachtOpJou)
              Button { if inChat { lijst.vraagInChat(id) } else { Task { await lijst.doe(id, bron: .app) } } } label: {
                Group {
                  if !kanNu && t.stand == .bezig {
                    HStack(spacing: Ruimte.bij) { ProgressView().tint(Color(.systemBackground)); Text(L("Melo is bezig", "Melo is working", "Melo arbeitet")) }
                  } else {
                    Text(L("Nu doen", "Do it now", "Jetzt erledigen"))
                  }
                }
                .fontWeight(.semibold).foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity).frame(height: 46).background(Capsule().fill(Color.primary))
              }
              .disabled(!kanNu).opacity(kanNu || t.stand == .bezig ? 1 : 0.35)
              .accessibilityIdentifier("taakNu")
              Button { wijzig = true } label: {
                Text(L("Wijzig", "Change", "Ändern")).frame(maxWidth: .infinity).frame(height: 46)
                  .background(Capsule().fill(Color(.tertiarySystemFill)))
              }
            }
            .buttonStyle(.plain).font(.system(size: meeschalend(16)))
          }

          // Wat je vroeg, in je eigen woorden.
          Text("“\(t.doel)”").font(.system(size: meeschalend(15))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            .padding(.leading, Ruimte.groep)
            .overlay(alignment: .leading) { Capsule().fill(Color.primary.opacity(0.12)).frame(width: 2.5) }

          if t.stand == .wachtOpJou && !t.voorstel.isEmpty { voorstel(t) }
          else if let u = t.uitkomst { uitkomst(u, t) }

          if !t.log.isEmpty {
            VStack(alignment: .leading, spacing: Ruimte.groep) {
              kopje(L("Wat Melo deed", "What Melo did", "Was Melo getan hat"))
              let regels = Array(t.log.reversed())
              VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(regels.enumerated()), id: \.element.id) { i, r in stap(r, laatste: i == regels.count - 1) }
              }
            }
          }
        }
        .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij).padding(.bottom, Ruimte.sectie)
        .leesbreed()
      }
      .scrollIndicators(.never)
      .navigationTitle("")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Menu {
            Button { wijzig = true } label: { Label(L("Wijzig", "Change", "Ändern"), systemImage: "slider.horizontal.3") }
            Button(role: .destructive) { vraagWis = true } label: { Label(L("Wis taak", "Delete task", "Aufgabe löschen"), systemImage: "trash") }
          } label: { Image(systemName: "ellipsis") }
          .accessibilityLabel(L("Meer", "More", "Mehr"))
        }
      }
      .alert(L("Deze taak wissen?", "Delete this task?", "Diese Aufgabe löschen?"), isPresented: $vraagWis) {
        Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
        Button(L("Wis taak", "Delete task", "Aufgabe löschen"), role: .destructive) { weg(); lijst.wis(id) }
      } message: {
        Text(L("Melo doet hem dan niet meer. Wat al in je agenda staat, blijft staan.", "Melo won’t do it anymore. Anything already in your calendar stays.", "Melo erledigt sie dann nicht mehr. Was schon im Kalender steht, bleibt."))
      }
      // Wijzigen: de keuzes van de automatisering zelf; Melo maakt de taak opnieuw.
      .sheet(isPresented: $wijzig) { NieuweAutomatisering(vervang: t) { wijzig = false; weg() } }
    }
  }

  /// De laatste uitkomst als bericht van Melo, zoals in de chat.
  private func uitkomst(_ u: String, _ t: Taak) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(spacing: Ruimte.bij) {
        MeloGezicht(stemming: t.stand == .mislukt ? .bezorgd : .lachend, grootte: 28, levend: false)
        Text(L("Laatste uitkomst", "Latest result", "Letztes Ergebnis") + (t.log.last.map { " · " + Self.tijd($0.tijd) } ?? ""))
          .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
      }
      // Met opmaak, zoals in de chat: vet in plaats van **, en • in plaats van * (5 nov).
      Text(Self.opgemaakt(u)).font(.system(size: meeschalend(16))).lineSpacing(3).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
  }

  /// Wacht op jou: de momenten met Zet erin / Niet doen, zoals de kaart in de chat.
  private func voorstel(_ t: Taak) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      kopje(L("Melo wil dit inplannen", "Melo wants to schedule this", "Melo möchte das einplanen"))
      ForEach(t.voorstel) { m in
        HStack(alignment: .top, spacing: Ruimte.bij) {
          Image(systemName: "calendar").foregroundStyle(.secondary).frame(width: 20)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(m.titel).font(.system(size: meeschalend(16), weight: .medium))
            Text(TaakKaart.wanneer(m)).font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
          }
        }
      }
      HStack(spacing: Ruimte.bij) {
        Button { Task { await lijst.antwoord(id, ja: false) } } label: {
          Text(L("Niet doen", "Don’t", "Lieber nicht")).frame(maxWidth: .infinity).frame(height: 42)
            .background(Capsule().fill(Color(.tertiarySystemFill)))
        }
        Button { Task { await lijst.antwoord(id, ja: true) } } label: {
          Text(L("Zet erin", "Add", "Eintragen")).fontWeight(.semibold).foregroundStyle(Color(.systemBackground))
            .frame(maxWidth: .infinity).frame(height: 42).background(Capsule().fill(Color.primary))
        }
        .accessibilityIdentifier("zetTaakErinDetail")
      }
      .buttonStyle(.plain).font(.system(size: meeschalend(16)))
    }
    .padding(Ruimte.groep)
    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(MeloGezicht.blauw.opacity(0.35)))
  }

  /// Eén stap in de tijdlijn: een rondje met het teken, een lijntje naar de vorige stap, de tekst en de tijd eronder.
  private func stap(_ r: Logregel, laatste: Bool) -> some View {
    let (naam, kleur) = Self.icoon(r.soort)
    return HStack(alignment: .top, spacing: Ruimte.groep) {
      VStack(spacing: 0) {
        Image(systemName: naam).font(.system(size: meeschalend(15), weight: .bold)).foregroundStyle(kleur)
          .frame(width: 26, height: 26).background(kleur.opacity(0.13), in: Circle())
        if !laatste { Rectangle().fill(Color.primary.opacity(0.1)).frame(width: 1.5).frame(maxHeight: .infinity) }
      }
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(r.tekst).font(.system(size: meeschalend(15))).fixedSize(horizontal: false, vertical: true)
        Text(Self.tijd(r.tijd)).font(.system(size: meeschalend(15)).monospacedDigit()).foregroundStyle(.tertiary)
      }
      .padding(.top, Ruimte.tegen).padding(.bottom, laatste ? 0 : Ruimte.groep)
      Spacer(minLength: 0)
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}

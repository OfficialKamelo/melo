// Een nieuwe taak in drie stappen, zoals op de iPhone (5 nov, screenshot van de lege pagina Taken op de Mac: "maak dit
// meer zoals op de iphone taken"). Overgenomen uit App/TakenScherm.swift van melo-ios (NieuweAutomatisering, 31 okt): wat Melo
// moet doen (tien kaarten), de vragen bij die keuze, en "Klopt dit?". Alleen de kleuren en maten zijn voor de Mac.
import SwiftUI

/// Maten van de iPhone, iets kleiner voor de Mac.
private func meeschalend(_ s: CGFloat) -> CGFloat { (s * 0.85).rounded() }

struct NieuweAutomatisering: View {
  @ObservedObject var lijst = TakenLijst.gedeeld
  var vervang: Taak?
  /// Begin bij deze keuze (een kaart op de pagina Taken, 6 nov): meteen de vragen van stap 2.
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
  static var keuzes: [Keuze] { [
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
      HStack(spacing: 6) {
        ForEach(0..<3) { i in Capsule().fill(i <= stap ? Color.primary : Color.primary.opacity(0.1)).frame(height: 4) }
      }
      .padding(.horizontal, 20).padding(.top, 8)
      Group {
        switch stap {
        case 0: wat
        case 1: ScrollView { vragen.padding(.horizontal, 20).padding(.bottom, 12) }.scrollIndicators(.never)
        default: ScrollView { kloptDit.padding(.horizontal, 20) }.scrollIndicators(.never)
        }
      }
      .frame(maxHeight: .infinity, alignment: .top)
      .transition(Beweging.komt(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity)))
      HStack(spacing: 12) {
        if stap > 0 {
          Button { withAnimation(Beweging.groei) { stap -= 1 } } label: {
            Image(systemName: "chevron.left").font(.system(size: meeschalend(17), weight: .semibold))
              .frame(width: 52, height: 52).background(Circle().fill(Color.primary.opacity(0.06)))
          }
          .buttonStyle(.plain).accessibilityLabel(L("Terug", "Back", "Zurück"))
        }
        Button(action: verder) {
          Group {
            if bezig { ProgressView().tint(Color(nsColor: .windowBackgroundColor)) }
            else { Text(stap < 2 ? L("Verder", "Next", "Weiter") : vervang == nil ? L("Zet aan", "Turn on", "Einschalten") : L("Bewaar", "Save", "Sichern")) }
          }
          .font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(Color(nsColor: .windowBackgroundColor))
          .frame(maxWidth: .infinity).frame(height: 52).background(Capsule().fill(Color.primary))
        }
        .buttonStyle(.plain).disabled(!kanVerder || bezig).opacity(kanVerder ? 1 : 0.3)
      }
      .padding(.horizontal, 20).padding(.bottom, 12)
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
    VStack(alignment: .leading, spacing: 6) {
      Text(t).font(.system(size: meeschalend(26), weight: .semibold))
      if let onder { Text(onder).font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
    }
    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 28).padding(.bottom, 20)
  }

  private var wat: some View {
    ScrollView {
      kop(L("Wat moet Melo doen?", "What should Melo do?", "Was soll Melo tun?"))
      LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
        ForEach(Self.keuzes) { k in
          Button { withAnimation(Beweging.groei) { kies(k); stap = 1 } } label: {
            VStack(alignment: .leading, spacing: 14) {
              Image(systemName: k.icoon).font(.system(size: meeschalend(21), weight: .medium))
              Text(k.titel).font(.system(size: meeschalend(16), weight: .medium)).multilineTextAlignment(.leading)
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 100, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.primary.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
              .strokeBorder(keuze == k ? Color.primary : Color.primary.opacity(0.25).opacity(0.5), lineWidth: keuze == k ? 2 : 0.5))
          }
          .buttonStyle(.plain)
        }
      }
      .padding(.bottom, 12)
    }
    .scrollIndicators(.never)
    .padding(.horizontal, 20)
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
      VStack(spacing: 10) { rij { tijdRij(L("Om", "At", "Um")) }; rij { dagRij } }
    case "sport", "studie", "rust", "plan":
      kop(keuze?.id == "plan" ? L("Wat wil je inplannen?", "What do you want to plan?", "Was willst du einplanen?")
                               : L("Hoe ziet je week eruit?", "What does your week look like?", "Wie sieht deine Woche aus?"),
          L("Melo zoekt vrije tijd in je agenda en vraagt eerst voordat er iets in komt.", "Melo finds free time in your calendar and asks before adding anything.", "Melo sucht freie Zeit in deinem Kalender und fragt, bevor etwas hineinkommt."))
      VStack(alignment: .leading, spacing: 18) {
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
        rij { Toggle(L("Elke week opnieuw", "Every week again", "Jede Woche neu"), isOn: $elkeWeek).tint(Color.meloBlauw) }
        if elkeWeek {
          Text(L("Op zondagavond plant Melo de week die komt.", "On Sunday evening Melo plans the coming week.", "Am Sonntagabend plant Melo die kommende Woche."))
            .font(.system(size: meeschalend(13))).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
      }
    case "eten":
      kop(L("Wat eet je graag?", "What do you like to eat?", "Was isst du gern?"),
          L("Elke dag één recept voor vanavond, met de ingrediënten en de stappen.", "One recipe for tonight every day, with the ingredients and the steps.", "Jeden Tag ein Rezept für heute Abend, mit Zutaten und Schritten."))
      VStack(alignment: .leading, spacing: 18) {
        chips(Self.eetOpties, gekozen: opties, meer: true, groep: "eten") { o in if opties.contains(o) { opties.remove(o) } else { opties.insert(o) } }
        groep(L("Voor hoeveel personen", "For how many people", "Für wie viele Personen")) {
          chips((1...6).map(String.init), gekozen: [String(personen)]) { personen = Int($0) ?? personen }
        }
        rij { tijdRij(L("Recept om", "Recipe at", "Rezept um")) }
      }
    case "weekend":
      kop(L("Wat voor weekend?", "What kind of weekend?", "Was für ein Wochenende?"),
          L("Elke week drie ideeën voor je weekend, op het moment dat jij kiest.", "Three ideas for your weekend every week, when you choose.", "Jede Woche drei Ideen für dein Wochenende, wann du willst."))
      VStack(alignment: .leading, spacing: 18) {
        chips(Self.weekendOpties, gekozen: opties, meer: true, groep: "weekend") { o in if opties.contains(o) { opties.remove(o) } else { opties.insert(o) } }
        VStack(spacing: 10) { rij { tijdRij(L("Om", "At", "Um")) }; rij { dagRij } }
      }
    default:
      kop(L("Wat moet Melo je vragen?", "What should Melo answer?", "Was soll Melo beantworten?"))
      VStack(spacing: 14) {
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

  private var kloptDit: some View {
    let t = taak
    return VStack(alignment: .leading, spacing: 0) {
      kop(L("Zo gaat het", "Here's how it goes", "So läuft es"))
      VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 12) {
          Image(systemName: keuze?.icoon ?? "bell").font(.system(size: meeschalend(20), weight: .medium))
          VStack(alignment: .leading, spacing: 2) {
            Text(t.titel).font(.system(size: meeschalend(19), weight: .semibold))
            Text(Taken.wanneer(t)).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
          }
        }
        Divider()
        ForEach(Array(Taken.stappen(t).enumerated()), id: \.offset) { i, s in
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(i + 1)").font(.system(size: meeschalend(13), weight: .semibold)).foregroundStyle(.secondary).frame(width: 18)
            Text(s).font(.system(size: meeschalend(16))).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      .padding(20).frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.primary.opacity(0.045)))
      .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.primary.opacity(0.25).opacity(0.5), lineWidth: 0.5))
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
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.07)))
  }

  private func groep<V: View>(_ titel: String, @ViewBuilder _ inhoud: () -> V) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(titel).font(.system(size: meeschalend(13), weight: .medium)).foregroundStyle(.secondary).padding(.horizontal, 4)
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
            .foregroundStyle(aan ? Color(nsColor: .windowBackgroundColor) : Color.primary)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(aan ? Color.primary : Color.primary.opacity(0.07)))
        }
        .buttonStyle(.plain)
      }
      if let groep {
        Button { nieuwTekst = ""; nieuwIn = groep } label: {
          // Zelfde maat als de knopjes: dezelfde letter en marges.
          Text(verbatim: "+").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(Color.primary)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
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
          .background(Capsule().fill(Color.primary.opacity(0.07)))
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

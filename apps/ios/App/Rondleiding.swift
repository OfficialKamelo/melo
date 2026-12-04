// De eerste start als rondleiding van glas over de echte app (9 nov 2026 avond). De maker: "gebruik liquid glass of iets anders
// om transparant voor een user de eerste keer alles uit te kunnen leggen", daarna (22:04) "minder tekst in de vakken en heel
// duidelijk", "in de settings moet je meteen ervoor zorgen dat diegene precies de goede settings heeft om te beginnen",
// "overslaan is niet mogelijk" en (22:05) "alles highlighten en de rest donkerder maken als je ergens over praat".
//
// De rest van het scherm wordt donker (zwart, 60%); één knop tegelijk staat licht met een gloed eromheen, en een bel van
// Liquid Glass (iOS 26 glassEffect, ouder ultraThinMaterial) legt hem uit: een kop van 1-3 woorden en hooguit één korte regel.
// Eerst de chat (veld, plus, praten), dan opent Instellingen vanzelf en zet je daar meteen goed: Gesprekken bewaren, Je dag
// en de stem. Die knoppen kun je in de stap zelf gebruiken. Daarna terug naar de chat met "Probeer: plan mijn week".
// Geen Overslaan: Volgende of ergens tikken.
// Motor: TipKit. De rondleiding staat er zolang WelkomTip mag (App/Tips.swift); klaar = WelkomTip, VraagTip en PlusTip weg, en
// de functietips van wat hier al uitgelegd is ook (FunctieTips.swift). -welkom en -tipsReset beginnen opnieuw.
// Minder beweging: geen veer. Minder transparantie: dicht donker zonder waas. VoiceOver leest elke stap.
import SwiftUI
import TipKit
import AVFoundation
import EventKit
import CoreLocation
import UserNotifications
import Contacts

/// Een plek die de rondleiding aanwijst.
enum RondleidingDoel: Hashable {
  case ai, veld, plus, praat, suggesties, menu, zonderOverJou, bewaren, jeDag, stem

  /// Het icoon in de bel (11 nov: "perfect laat zien wat wat is"): elke stap heeft er een, in dezelfde blauwe cirkel,
  /// zodat de koppen op één lijn staan en je ziet over welke knop het gaat.
  var icoon: String {
    switch self {
    case .ai: "sparkles"
    case .veld: "text.cursor"
    case .plus: "plus"
    case .praat: "waveform"
    case .suggesties: "list.bullet"
    case .menu: "line.3.horizontal"
    case .zonderOverJou: "person.crop.circle.dashed"
    case .bewaren: "lock.fill"
    case .jeDag: "sun.max.fill"
    case .stem: "speaker.wave.2.fill"
    }
  }
}

/// Het scherm waar een stap staat: de chat of Instellingen (een blad over de chat).
enum RondleidingFase: Hashable { case chat, instellingen }

struct RondleidingDoelen: PreferenceKey {
  static let defaultValue: [RondleidingDoel: Anchor<CGRect>] = [:]
  static func reduce(value: inout [RondleidingDoel: Anchor<CGRect>], nextValue: () -> [RondleidingDoel: Anchor<CGRect>]) {
    value.merge(nextValue()) { $1 }
  }
}

struct RondleidingStap: Identifiable, Equatable {
  let id: Int
  let doel: RondleidingDoel?
  let fase: RondleidingFase
  let kop: String
  let zin: String?
  /// De knop in de uitsparing werkt in deze stap (Instellingen: zet het meteen goed). In de chat niet: een tik gaat verder.
  var bedien = false
  /// Een stap die om toegang vraagt (9 nov: "toegang voor alles moet gevraagd worden in die tipkit"). App Review 5.1.1:
  /// één neutrale regel, één knop Doorgaan, en dan meteen de vraag van iOS; wat je ook kiest, de rondleiding gaat door.
  var toegang: RondleidingToegang? = nil
}

/// Waar de rondleiding om vraagt, elk als eigen stap. Alleen als iOS het nog nooit vroeg.
enum RondleidingToegang: Equatable {
  case camera, microfoon, agenda, herinneringen, contacten, locatie, meldingen

  var icoon: String {
    switch self {
    case .camera: "camera.fill"
    case .microfoon: "mic.fill"
    case .agenda: "calendar"
    case .herinneringen: "checklist"
    case .contacten: "person.crop.circle.fill"
    case .locatie: "location.fill"
    case .meldingen: "bell.fill"
    }
  }

  @MainActor var nogNietGevraagd: Bool {
    get async {
      switch self {
      case .camera: return AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined
      case .microfoon: return AVAudioApplication.shared.recordPermission == .undetermined
      case .agenda: return await Voorvraag.nogNietGevraagd(.agenda)
      case .herinneringen: return await Voorvraag.nogNietGevraagd(.herinneringen)
      case .contacten: return await Voorvraag.nogNietGevraagd(.contacten)
      case .locatie: return await Voorvraag.nogNietGevraagd(.locatie)
      case .meldingen: return await Voorvraag.nogNietGevraagd(.meldingen)
      }
    }
  }

  /// De vraag van iOS, meteen na Doorgaan. Wacht tot je antwoordde.
  @MainActor func vraag() async {
    switch self {
    case .camera: _ = await AVCaptureDevice.requestAccess(for: .video)
    case .microfoon: _ = await Spraak.microfoon()
    case .agenda: _ = try? await EKEventStore().requestFullAccessToEvents()
    case .herinneringen: _ = try? await EKEventStore().requestFullAccessToReminders()
    case .contacten: _ = try? await CNContactStore().requestAccess(for: .contacts)
    case .meldingen: _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    case .locatie:
      let m = Koppelingen.locatie ?? CLLocationManager(); Koppelingen.locatie = m
      m.requestWhenInUseAuthorization()
      // iOS meldt het antwoord via de delegate; kijken is genoeg (hooguit een minuut).
      for _ in 0..<300 where m.authorizationStatus == .notDetermined { try? await Task.sleep(for: .milliseconds(200)) }
    }
  }
}

/// Waar de rondleiding is; gedeeld door de chat en Instellingen.
@MainActor final class RondleidingStand: ObservableObject {
  static let gedeeld = RondleidingStand()
  @Published private(set) var bezig = false
  @Published private(set) var plek = 0
  @Published private(set) var stappen: [RondleidingStap] = []
  /// De doelen die de chat nu laat zien: een stap waarvan de knop er niet is (iPad, AI al klaar), valt weg.
  var chatDoelen: Set<RondleidingDoel> = []

  var stap: RondleidingStap? { bezig && stappen.indices.contains(plek) ? stappen[plek] : nil }
  var fase: RondleidingFase? { stap?.fase }
  var laatste: Bool { plek >= stappen.count - 1 }

  private static var toestel: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }

  /// Alle stappen. Kort: kop 1-3 woorden, hooguit één regel van een paar woorden. Toegang alleen als iOS het nog niet vroeg.
  /// De eerste start zoals de maker wil (11 nov, naar de onboarding van Muse op de Mac): kaal en rustig. Eén welkomscherm
  /// (logo, titel, één regel, één knop), dan per toegang die iOS nog nooit vroeg één scherm met alleen Doorgaan (App Review
  /// 5.1.1). Geen rondleiding over de chat meer: de chat, plus, praten, Instellingen en de rest leggen de tips in de app uit
  /// (App/Tips.swift, App/FunctieTips.swift), vanaf de volgende start.
  private static var alle: [RondleidingStap] { [
    RondleidingStap(id: 0, doel: nil, fase: .chat, kop: L("Welkom bij Melo", "Welcome to Melo", "Willkommen bei Melo"),
                    zin: L("Jouw AI, alleen op je \(toestel).", "Your AI, only on your \(toestel).", "Deine KI, nur auf deinem \(toestel).")),
    RondleidingStap(id: 4, doel: nil, fase: .chat, kop: L("Je camera", "Your camera", "Deine Kamera"),
                    zin: L("Voor foto's van brieven.", "For photos of letters.", "Für Fotos von Briefen."), toegang: .camera),
    RondleidingStap(id: 6, doel: nil, fase: .chat, kop: L("Je microfoon", "Your microphone", "Dein Mikrofon"),
                    zin: L("Om met Melo te praten.", "To talk with Melo.", "Um mit Melo zu sprechen."), toegang: .microfoon),
    RondleidingStap(id: 7, doel: nil, fase: .chat, kop: L("Je agenda", "Your calendar", "Dein Kalender"),
                    zin: L("Om je week te plannen.", "To plan your week.", "Um deine Woche zu planen."), toegang: .agenda),
    RondleidingStap(id: 8, doel: nil, fase: .chat, kop: L("Je herinneringen", "Your reminders", "Deine Erinnerungen"),
                    zin: L("Voor je taken en lijstjes.", "For your tasks and lists.", "Für Aufgaben und Listen."), toegang: .herinneringen),
    RondleidingStap(id: 9, doel: nil, fase: .chat, kop: L("Je contacten", "Your contacts", "Deine Kontakte"),
                    zin: L("Om te vinden wie je noemt.", "To find who you mention.", "Um zu finden, wen du nennst."), toegang: .contacten),
    RondleidingStap(id: 10, doel: nil, fase: .chat, kop: L("Je locatie", "Your location", "Dein Standort"),
                    zin: L("Voor treinen, weer en wat dichtbij is.", "For trains, weather and what’s nearby.", "Für Züge, Wetter und was in der Nähe ist."), toegang: .locatie),
    RondleidingStap(id: 12, doel: nil, fase: .chat, kop: L("Meldingen", "Notifications", "Mitteilungen"),
                    zin: L("Voor Je dag en je taken.", "For Your day and your tasks.", "Für Dein Tag und Aufgaben."), toegang: .meldingen),
  ] }

  /// Even bezig met een vraag van iOS: geen tweede tik.
  @Published private(set) var vraagt = false

  func begin() async {
    guard !bezig else { return }
    var lijst: [RondleidingStap] = []
    for var s in Self.alle {
      if let t = s.toegang {
        guard await t.nogNietGevraagd else { continue }
        // Toegang wordt altijd gevraagd, ook als de knop er hier niet is (iPad, geen AI): dan in het midden.
        if s.fase == .chat, let d = s.doel, !chatDoelen.contains(d) { s = RondleidingStap(id: s.id, doel: nil, fase: s.fase, kop: s.kop, zin: s.zin, toegang: t) }
      } else if s.fase == .chat, let d = s.doel, !chatDoelen.contains(d) { continue }
      lijst.append(s)
    }
    guard !bezig else { return }
    stappen = lijst
    plek = 0
#if DEBUG
    // Screenshots: meteen naar stap N (-rondleidingStap 5).
    if let n = Proef.waarde("-rondleidingStap").flatMap(Int.init), let i = stappen.firstIndex(where: { $0.id == n }) { plek = i }
#endif
    bezig = true
  }

  /// Doorgaan op een toegangsstap: de vraag van iOS, daarna (wat je ook koos) de volgende stap.
  func vraagToegang(_ t: RondleidingToegang, dan: @escaping () -> Void) {
    guard !vraagt else { return }
    vraagt = true
    Task {
      await t.vraag()
      vraagt = false
      dan()
    }
  }

  func verder() {
    guard !laatste else { return }
    plek += 1
    UIAccessibility.post(notification: .screenChanged, argument: nil)
  }

  /// Klaar: de tips van de eerste start die hier al uitgelegd zijn, weg.
  func klaar() {
    bezig = false
    UserDefaults.standard.set(true, forKey: MeloTips.rondleidingKlaarSleutel)
    // Alleen de welkomtip: het veld, plus, praten en Instellingen leggen hun eigen tips uit (vanaf de volgende start).
    WelkomTip().invalidate(reason: .actionPerformed)
    UIAccessibility.post(notification: .screenChanged, argument: nil)
  }
}

extension View {
  /// Deze knop is een stap van de rondleiding.
  func rondleidingDoel(_ d: RondleidingDoel) -> some View {
    // transform, niet anchorPreference: die zette de doelen van knoppen erbinnen weg (plus en praat zitten in het veld).
    transformAnchorPreference(key: RondleidingDoelen.self, value: .bounds) { $0[d] = $1 }
  }
  /// De rondleiding over deze view. Op de chat (App.swift) met `probeer`: de laatste knop zet die vraag in het veld.
  func rondleiding(_ fase: RondleidingFase, probeer: ((String) -> Void)? = nil) -> some View {
    overlayPreferenceValue(RondleidingDoelen.self) { a in
      // Over de hele schermhoogte: anders lagen de uitsparingen een veiligheidsmarge te hoog.
      GeometryReader { p in Rondleiding(fase: fase, doelen: a.mapValues { p[$0] }, probeer: probeer) }.ignoresSafeArea()
    }
  }
}

struct Rondleiding: View {
  let fase: RondleidingFase
  let doelen: [RondleidingDoel: CGRect]
  let probeer: ((String) -> Void)?
  @ObservedObject private var stand = RondleidingStand.gedeeld
  @Namespace private var glas
  /// De echte hoogte van de bel (groter bij grote tekst), om hem naast de knop te zetten zonder overlap.
  @State private var belHoogte: CGFloat = 140
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  @Environment(\.accessibilityReduceTransparency) private var minderTransparant

  private var veer: Animation { Beweging.groei(minderBeweging) }
  /// De stap als hij op dit scherm staat (en zijn knop hier te zien is).
  private var stap: RondleidingStap? {
    guard let s = stand.stap, s.fase == fase else { return nil }
    if let d = s.doel, doelen[d] == nil { return nil }
    return s
  }
  /// Het lichte vak om de knop: 8 punten ruimte eromheen, maar altijd binnen het scherm (de rij voorbeelden loopt rechts
  /// van het scherm af; zonder grens viel de rechterkant van de gloed weg, 11 nov).
  @State private var scherm: CGSize = .zero
  private var gat: CGRect? {
    guard let r = stap?.doel.flatMap({ doelen[$0] })?.insetBy(dx: -8, dy: -8) else { return nil }
    guard scherm.width > 0 else { return r }
    let binnen = r.intersection(CGRect(origin: .zero, size: scherm).insetBy(dx: 6, dy: 6))
    return binnen.isNull || binnen.isEmpty ? r : binnen
  }
  private var hoek: CGFloat { min(26, (gat?.height ?? 0) / 2) }
  /// Ruimte tussen bel en vak; het pijltje vult die ruimte, zodat de bel altijd naar zijn knop wijst.
  private static let pijlHoogte: CGFloat = 10
  private static let afstand: CGFloat = 18

  var body: some View {
    GeometryReader { p in
      if let stap, stap.doel == nil {
        // De eerste start: een eigen, kaal scherm (zie pagina).
        pagina(stap)
      } else if let stap {
        ZStack {
          // Een stap waarin je zelf iets instelt: de knop in het lichte vak moet werken, dus de donkere laag vangt dan geen
          // tikken (een uitsparing in de tikvorm liet de schakelaar niet door, simulator 10 nov); verder met Volgende.
          donker
            .contentShape(Rectangle())
            .onTapGesture { verder() }
            .allowsHitTesting(!stap.bedien)
            .accessibilityHidden(true)
          if let gat { gloed(gat) }
          if let gat { pijl(naar: gat, in: p.size) }
          bel(stap, in: p.size)
        }
        .transition(.opacity)
      } else if fase == .chat && eersteKeer {
        // Tot het welkomscherm er staat: geen flits van de chat.
        Color(.systemBackground)
      }
    }
    .ignoresSafeArea()
    // Na ignoresSafeArea: de hele schermhoogte, net als de doelen.
    .onGeometryChange(for: CGSize.self) { $0.size } action: { scherm = $0 }
    .animation(Beweging.groei, value: stap == nil)
    .task {
      // Meteen bij de eerste start (niet wachten op TipKit): de schermen hebben geen knoppen van de chat nodig.
      guard fase == .chat, eersteKeer else { return }
      await stand.begin()
    }
    .onChange(of: Set(doelen.keys), initial: true) { _, d in if fase == .chat { stand.chatDoelen = d } }
  }

  private var eersteKeer: Bool { !UserDefaults.standard.bool(forKey: MeloTips.rondleidingKlaarSleutel) }

  /// Een scherm van de eerste start: het logo (of het icoon van de toegang) in het midden, een titel, één regel en één grote
  /// knop onderaan. Verder niets: geen teller, geen Overslaan, geen Later (App Review 5.1.1).
  private func pagina(_ stap: RondleidingStap) -> some View {
    VStack(spacing: 0) {
      Spacer()
      Group {
        if let t = stap.toegang {
          Image(systemName: t.icoon).font(.system(size: meeschalend(38), weight: .semibold)).foregroundStyle(.white)
            .frame(width: 88, height: 88).background(Circle().fill(MeloGezicht.blauw))
        } else {
          MeloLogo(grootte: 88)
        }
      }
      .accessibilityHidden(true)
      .padding(.bottom, 28)
      VStack(spacing: 10) {
        Text(verbatim: stap.kop).font(.system(size: meeschalend(30), weight: .bold))
        if let zin = stap.zin {
          Text(verbatim: zin).font(.system(size: meeschalend(17))).foregroundStyle(.secondary)
        }
      }
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
      Spacer()
      Spacer()
      Button { verder() } label: {
        Text(verbatim: stap.toegang != nil ? Voorvraag.Soort.doorgaan : L("Begin", "Get started", "Los geht’s"))
          .font(.system(size: meeschalend(17), weight: .semibold))
          .foregroundStyle(.white)
          .frame(maxWidth: 360, minHeight: 54)
          .background(MeloGezicht.blauw, in: Capsule())
          .contentShape(Capsule())
      }
      .buttonStyle(.plain)
      .disabled(stand.vraagt)
      .accessibilityIdentifier("rondleidingVolgende")
      .padding(.bottom, 56)
    }
    .padding(.horizontal, 28)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(.systemBackground))
    .id(stap.id)
    .transition(.opacity)
    .animation(Beweging.groei, value: stand.plek)
    .accessibilityAddTraits(.isModal)
  }

  /// De rest van het scherm donker, met een waas; de knop van deze stap blijft licht.
  private var donker: some View {
    // Geen waas van materiaal: die maakte de chat onleesbaar (simulator 9 nov). Donker genoeg dat de knop eruit springt,
    // licht genoeg dat je de app eronder herkent.
    Rectangle().fill(Color.black.opacity(minderTransparant ? 0.78 : 0.6))
    .mask { GatVorm(gat: gat, hoek: hoek).fill(style: FillStyle(eoFill: true)) }
    .animation(veer, value: stand.plek)
  }

  /// Een witte rand met een blauwe gloed om de knop.
  private func gloed(_ gat: CGRect) -> some View {
    RoundedRectangle(cornerRadius: hoek, style: .continuous)
      .strokeBorder(Color.white, lineWidth: 2)
      .shadow(color: MeloGezicht.blauw.opacity(0.9), radius: 10)
      .shadow(color: MeloGezicht.blauw.opacity(0.6), radius: 22)
      .frame(width: gat.width, height: gat.height)
      .position(x: gat.midX, y: gat.midY)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
      .animation(veer, value: stand.plek)
  }

  @ViewBuilder private func bel(_ stap: RondleidingStap, in maat: CGSize) -> some View {
    let breed = min(maat.width - 32, 380)
    let inhoud = VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .center, spacing: 12) {
        // Altijd een icoon van 44 punten: toegang (camera, agenda…), anders de knop waar het over gaat, anders Melo zelf.
        if let icoon = stap.toegang?.icoon ?? stap.doel?.icoon {
          Image(systemName: icoon).font(.system(size: meeschalend(20), weight: .semibold)).foregroundStyle(.white)
            .frame(width: 44, height: 44).background(Circle().fill(MeloGezicht.blauw)).accessibilityHidden(true)
        } else { MeloLogo(grootte: 44).accessibilityHidden(true) }
        VStack(alignment: .leading, spacing: 3) {
          Text(verbatim: stap.kop).font(.system(size: meeschalend(22), weight: .bold))
          if let zin = stap.zin {
            Text(verbatim: zin).font(.system(size: meeschalend(16))).foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
      HStack(spacing: 10) {
        Text(verbatim: "\(stand.plek + 1)/\(stand.stappen.count)").font(.system(size: meeschalend(15), weight: .medium))
          .foregroundStyle(.tertiary).monospacedDigit()
          .accessibilityHidden(true)
        Spacer(minLength: 0)
        knop(stap.toegang != nil ? Voorvraag.Soort.doorgaan
             : stand.laatste ? L("Probeer: plan mijn week", "Try: plan my week", "Probier: plane meine Woche") : L("Volgende", "Next", "Weiter")) { verder() }
          .disabled(stand.vraagt)
      }
    }
    .padding(20)
    .frame(width: breed, alignment: .leading)
    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { belHoogte = $0 }

    Group {
      if #available(iOS 26, *), !minderTransparant {
        GlassEffectContainer {
          inhoud
            // Een dichte ondergrond onder het glas: anders schemerde de tekst van Instellingen door de bel (simulator 9 nov).
            .background(Color(.systemBackground).opacity(0.72), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: 28))
            .glassEffectID(stap.id, in: glas)
        }
      } else {
        inhoud
          .background(minderTransparant ? AnyShapeStyle(Color(.systemBackground)) : AnyShapeStyle(.regularMaterial),
                      in: RoundedRectangle(cornerRadius: 28, style: .continuous))
          .shadow(color: .black.opacity(0.2), radius: 20, y: 8)
      }
    }
    .position(x: maat.width / 2, y: belY(maat, hoogte: belHoogte))
    .animation(veer, value: stand.plek)
    .accessibilityElement(children: .contain)
    .accessibilityAddTraits(.isModal)
  }

  /// Boven de knop als die in de onderste helft staat, anders eronder; zonder knop in het midden.
  private func belY(_ maat: CGSize, hoogte: CGFloat) -> CGFloat {
    guard let gat else { return maat.height * 0.36 }
    if belBoven(gat, maat) { return max(hoogte / 2 + 60, gat.minY - Self.afstand - hoogte / 2) }
    return min(maat.height - hoogte / 2 - 40, gat.maxY + Self.afstand + hoogte / 2)
  }

  private func belBoven(_ gat: CGRect, _ maat: CGSize) -> Bool { gat.midY > maat.height / 2 }

  /// Een klein pijltje van de bel naar het midden van de knop, in de kleur van de bel (zoals een popover van iOS).
  private func pijl(naar gat: CGRect, in maat: CGSize) -> some View {
    let breed = min(maat.width - 32, 380)
    let links = (maat.width - breed) / 2
    // Niet in de ronde hoek van de bel.
    let x = min(max(gat.midX, links + 34), links + breed - 34)
    let boven = belBoven(gat, maat)
    let y = boven ? gat.minY - Self.afstand + Self.pijlHoogte / 2 - 1 : gat.maxY + Self.afstand - Self.pijlHoogte / 2 + 1
    return PijlVorm(omlaag: boven)
      .fill(minderTransparant ? AnyShapeStyle(Color(.systemBackground)) : AnyShapeStyle(Color(.systemBackground).opacity(0.94)))
      .frame(width: 22, height: Self.pijlHoogte)
      .position(x: x, y: y)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
      .animation(veer, value: stand.plek)
  }

  @ViewBuilder private func knop(_ titel: String, doe: @escaping () -> Void) -> some View {
    if #available(iOS 26, *) {
      Button(titel, action: doe).buttonStyle(.glassProminent).tint(MeloGezicht.blauw)
        .font(.system(size: meeschalend(16), weight: .semibold))
        .accessibilityIdentifier("rondleidingVolgende")
    } else {
      Button(titel, action: doe).buttonStyle(.borderedProminent).tint(MeloGezicht.blauw)
        .font(.system(size: meeschalend(16), weight: .semibold))
        .accessibilityIdentifier("rondleidingVolgende")
    }
  }

  private func verder() {
    // Toegang: Doorgaan (of ergens tikken) = meteen de vraag van iOS, daarna de volgende stap (App Review 5.1.1).
    if let t = stand.stap?.toegang {
      stand.vraagToegang(t) {
        if stand.laatste { withAnimation(Beweging.groei) { stand.klaar() } } else { withAnimation(veer) { stand.verder() } }
      }
      return
    }
    if stand.laatste {
      withAnimation(Beweging.groei) { stand.klaar() }
      return
    }
    withAnimation(veer) { stand.verder() }
  }
}

/// Op de chat: de rondleiding opent Instellingen voor de stappen daar, en sluit het weer voor de laatste stap.
struct RondleidingOpent: ViewModifier {
  @Binding var instellingen: Bool
  @Binding var gesprekken: Bool
  @ObservedObject private var stand = RondleidingStand.gedeeld
  func body(content: Content) -> some View {
    content.onChange(of: stand.fase) { _, f in
      guard stand.bezig else { return }
      if f == .instellingen && !instellingen {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        gesprekken = false; instellingen = true
      }
      if f == .chat && instellingen { instellingen = false }
    }
  }
}

/// Het pijltje onder (omlaag) of boven de bel.
struct PijlVorm: Shape {
  var omlaag: Bool
  func path(in r: CGRect) -> Path {
    var p = Path()
    if omlaag {
      p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
    } else {
      p.move(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
    }
    p.closeSubpath()
    return p
  }
}

/// Het hele scherm met een gat (afgeronde rechthoek) erin; met eoFill valt het gat erbuiten.
struct GatVorm: Shape {
  var gat: CGRect?
  var hoek: CGFloat
  func path(in rect: CGRect) -> Path {
    var p = Path(rect)
    if let gat { p.addRoundedRect(in: gat, cornerSize: CGSize(width: hoek, height: hoek), style: .continuous) }
    return p
  }
}

/// Alle tips in dezelfde stijl als de rondleiding: groot en duidelijk, één klein blauw icoon, geen grote blauwe blokken.
/// Popovers zijn op iOS 26 zelf al van glas; een TipView in de pagina krijgt hier zijn glas (glasTip()).
struct GlasTipStijl: TipViewStyle {
  func makeBody(configuration: Configuration) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .center, spacing: 12) {
        configuration.image?
          .font(.system(size: 22, weight: .medium)).foregroundStyle(MeloGezicht.blauw).frame(width: 28)
        VStack(alignment: .leading, spacing: 2) {
          configuration.title?.font(.system(size: meeschalend(18), weight: .bold))
          configuration.message?.font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        Button { configuration.tip.invalidate(reason: .tipClosed) } label: {
          Image(systemName: "xmark").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.secondary)
            .frame(width: 28, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Sluit tip", "Close tip", "Tipp schließen"))
      }
      if !configuration.actions.isEmpty {
        HStack(spacing: 14) {
          ForEach(configuration.actions) { a in
            Button(action: a.handler) { a.label().font(.system(size: meeschalend(15), weight: .semibold)) }
              .buttonStyle(.plain).foregroundStyle(MeloGezicht.blauw)
          }
        }
        .padding(.leading, 40)
      }
    }
    .padding(14)
  }
}

/// Een tip onder een kaart: één smalle regel, klein icoon, kop en zin achter elkaar (testerfeedback 17 nov: "this notification
/// at the bottom also needs resizing since it's filling up the whole screen"). Ongeveer 44 punten hoog in plaats van 80.
struct KleineTipStijl: TipViewStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(alignment: .center, spacing: 8) {
      configuration.image?
        .font(.system(size: meeschalend(14), weight: .medium)).foregroundStyle(MeloGezicht.blauw).frame(width: 18)
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        configuration.title?.font(.system(size: meeschalend(14), weight: .semibold))
        configuration.message?.font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
      }
      .lineLimit(1).minimumScaleFactor(0.85)
      Spacer(minLength: 0)
      Button { configuration.tip.invalidate(reason: .tipClosed) } label: {
        Image(systemName: "xmark").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.secondary)
          .frame(width: 32, height: 32).contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(L("Sluit tip", "Close tip", "Tipp schließen"))
    }
    .padding(.leading, 12).padding(.trailing, 4).padding(.vertical, 4)
  }
}

extension View {
  /// Een TipView in de pagina op glas (zoals de rondleiding).
  @ViewBuilder func glasTip(hoek: CGFloat = 22) -> some View {
    if #available(iOS 26, *) {
      self.tipBackground(Color.clear).glassEffect(.regular, in: .rect(cornerRadius: hoek))
    } else {
      self.tipBackground(Color.clear).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: hoek, style: .continuous))
    }
  }
}

// MARK: functietips: even de rest donker, de knop licht

/// De knop waar nu een functietip op staat (in schermcoördinaten). De laag (tipFocusLaag) maakt de rest even donker.
@MainActor final class TipFocus: ObservableObject {
  static let gedeeld = TipFocus()
  @Published var gat: CGRect?
  @Published var donker = false
  private var wacht: Task<Void, Never>?
  func toon(_ r: CGRect) {
    gat = r
    withAnimation(Beweging.groei) { donker = true }
    wacht?.cancel()
    // Kort: daarna blijft alleen de gloed om de knop, zodat je gewoon verder kunt.
    wacht = Task { try? await Task.sleep(for: .seconds(2.5)); guard !Task.isCancelled else { return }; withAnimation(Beweging.groei) { donker = false } }
  }
  func weg(_ r: CGRect?) {
    guard r == nil || gat == r else { return }
    wacht?.cancel()
    withAnimation(Beweging.snel) { donker = false }
  }
}

extension View {
  /// Over een scherm (chat, Instellingen): even donker met een gat rond de knop van de functietip. Tikken gaat er dwars door.
  func tipFocusLaag() -> some View { overlay { TipFocusLaag().ignoresSafeArea() } }
}

private struct TipFocusLaag: View {
  @ObservedObject private var focus = TipFocus.gedeeld
  @ObservedObject private var rondleiding = RondleidingStand.gedeeld
  @Environment(\.accessibilityReduceTransparency) private var minderTransparant
  var body: some View {
    GeometryReader { p in
      let o = p.frame(in: .global).origin
      if focus.donker, !rondleiding.bezig, let g = focus.gat?.offsetBy(dx: -o.x, dy: -o.y).insetBy(dx: -6, dy: -6) {
        Rectangle().fill(Color.black.opacity(minderTransparant ? 0.7 : 0.5))
          .mask { GatVorm(gat: g, hoek: min(22, g.height / 2)).fill(style: FillStyle(eoFill: true)) }
          .transition(.opacity)
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

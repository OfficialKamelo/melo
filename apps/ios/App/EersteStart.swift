// EersteStart.swift — onboarding (15 nov 2026, nieuw 22 nov volgens de mockup "Melo onboarding nieuw" van 20 nov).
// Hoi (orb: tik en praat) -> Op weg naar offline (eerst het model laden, alleen waar E4B past) -> Je bent offline ->
// Jij kiest (alles uit, een tik vraagt één recht) -> Wat zal ik doen? -> de taak loopt in het echte gesprek
// (bevestigkaart met vinkjes + "Doe het", "Zet terug") -> "Gelukt." -> Pro één keer. "Geef Melo alles in één keer" is weg.
// Ruimte alleen via Ruimte.* (4/8/16/32/48). Tik groeit uit tot het volgende scherm.
// Vervangt de rondleiding van 11 nov (App/Rondleiding.swift) als eerste start; App.swift toont dit als fullScreenCover.

import SwiftUI
import TipKit
import AVFoundation

enum EersteTaak: String, Sendable {
  case planMorgen, leesBrief, herinnering
  var titel: String {
    switch self {
    case .planMorgen: L("Plan morgen", "Plan tomorrow", "Plane morgen")
    case .leesBrief: L("Lees een brief", "Read a letter", "Lies einen Brief")
    case .herinnering: L("Herinner me ergens aan", "Remind me about something", "Erinnere mich an etwas")
    }
  }
  var toegang: Toegang {
    switch self {
    case .planMorgen: .agenda
    case .leesBrief: .camera
    case .herinnering: .taken
    }
  }
  var symbool: String {
    switch self {
    case .planMorgen: "calendar"
    case .leesBrief: "doc.text"
    case .herinnering: "bell"
    }
  }
  var tint: Color {
    switch self {
    case .planMorgen: Color(red: 0.92, green: 0.95, blue: 1.0)
    case .leesBrief: Color(red: 1.0, green: 0.95, blue: 0.88)
    case .herinnering: Color(red: 0.89, green: 0.97, blue: 0.94)
    }
  }
  var kleur: Color {
    switch self {
    case .planMorgen: Color(red: 0.04, green: 0.37, blue: 0.84)
    case .leesBrief: Color(red: 0.72, green: 0.37, blue: 0.07)
    case .herinnering: Color(red: 0.05, green: 0.50, blue: 0.40)
    }
  }
  /// De regel onder "Gelukt." na de eerste bevestigde actie.
  var geluktRegel: String {
    switch self {
    case .planMorgen: L("Staat in je agenda.", "It’s in your calendar.", "Steht in deinem Kalender.")
    case .leesBrief: ""
    case .herinnering: L("Ik herinner je eraan.", "I’ll remind you.", "Ich erinnere dich daran.")
    }
  }
}

enum EersteStartOpslag {
  static let klaarSleutel = "eersteStart.klaar"
  static let proGetoondSleutel = "eersteStart.proGetoond"
  static let taakLooptSleutel = "eersteStart.taakLoopt"
  /// Welke taak loopt (rawValue van EersteTaak), voor de regel onder "Gelukt.".
  static let taakSleutel = "eersteStart.taak"

  /// Moet de eerste start komen? Niet als hij al klaar is, niet na de oude rondleiding (een update is geen nieuwe gebruiker),
  /// en niet bij winkel-screenshots (-schermafdruk zet rondleidingKlaar, App/Tips.swift).
  @MainActor static var nodig: Bool {
#if DEBUG
    // -welkom (proef): altijd de eerste start, ook als Melo al ingesteld is en ook met -droog. Samen met -droog schrijft de
    // eerste taak niets echt weg (Planner.zetErin hieronder doet dan alsof).
    if welkomProef { return true }
#endif
    let d = UserDefaults.standard
    return !d.bool(forKey: klaarSleutel) && !d.bool(forKey: MeloTips.rondleidingKlaarSleutel) && !Droog.aan
  }

  /// Klaar: ook de oude rondleiding en de welkomtip als gedaan, zodat de tips in de app vanaf de volgende start mogen.
  @MainActor static func afronden() {
    UserDefaults.standard.set(true, forKey: MeloTips.rondleidingKlaarSleutel)
    WelkomTip().invalidate(reason: .actionPerformed)
  }

#if DEBUG
  static var welkomProef: Bool { ProcessInfo.processInfo.arguments.contains("-welkom") }
#endif
  /// -ladenProef (alleen Debug, met -welkom): de stap Op weg naar offline nagespeeld, ook als het model er al is (23 nov:
  /// "laat me dat op weg naar offline in de onboarding zien"). Er wordt niets opgehaald.
  static var ladenProef: Bool {
#if DEBUG
    ProcessInfo.processInfo.arguments.contains("-ladenProef")
#else
    false
#endif
  }

  /// De taak die loopt, voor de regel onder "Gelukt.".
  static var taak: EersteTaak? { UserDefaults.standard.string(forKey: taakSleutel).flatMap(EersteTaak.init(rawValue:)) }

#if DEBUG
  /// -welkom (App/Tips.swift): de eerste start opnieuw.
  static func opnieuw() {
    for k in [klaarSleutel, proGetoondSleutel, taakLooptSleutel, taakSleutel] { UserDefaults.standard.removeObject(forKey: k) }
  }
#endif
}

/// Van EersteStart (App.swift) naar de chat: welke taak, of nil = zelf iets vragen. Een eigen id, zodat nil ook aankomt.
struct EersteStartVerzoek: Equatable {
  let taak: EersteTaak?
  let id = UUID()
}

/// In de chat: de gekozen taak starten, "Gelukt." onder de eerste klaar-kaart, en daarna Pro één keer.
/// Een eigen modifier, zodat de body van Chat niet nog langer wordt (de type-checker gaf daar eerder op).
struct EersteTaakHaak: ViewModifier {
  @Binding var verzoek: EersteStartVerzoek?
  /// De berichten met een klaar-kaart (Chat.klaarBij): een nieuwe is de eerste bevestigde actie.
  let klaar: Set<UUID>
  let begin: (EersteTaak?) -> Void
  @Binding var gelukt: UUID?
  @Binding var pro: Bool

  func body(content: Content) -> some View {
    content
      .onChange(of: verzoek) { _, v in
        guard let v else { return }
        verzoek = nil
        begin(v.taak)
      }
      .onChange(of: klaar) { oud, nieuw in
        guard UserDefaults.standard.bool(forKey: EersteStartOpslag.taakLooptSleutel), gelukt == nil,
              let id = nieuw.subtracting(oud).first else { return }
        withAnimation(Beweging.groei) { gelukt = id }
      }
      .sheet(isPresented: $pro) { ProEenKeer { pro = false } }
  }

  /// Verder op "Gelukt.": de taak is klaar; Pro één keer, alleen als Pro te koop is en je het nog niet hebt.
  @MainActor static func verder(gelukt: inout UUID?, pro: inout Bool, plusActief: Bool) {
    UserDefaults.standard.set(false, forKey: EersteStartOpslag.taakLooptSleutel)
    gelukt = nil
    if Plus.teKoop, !plusActief, !UserDefaults.standard.bool(forKey: EersteStartOpslag.proGetoondSleutel) { pro = true }
  }
}

/// Hele flow als fullScreenCover boven het gesprek (nieuw 22 nov, mockup "Melo onboarding nieuw", 20 nov):
/// Hoi (blauw, orb: tik en praat) -> Op weg naar offline (model laden) -> Je bent offline -> Jij kiest (alles uit) -> Wat zal ik doen?
/// De kameleon staat klein rechtsboven op elk scherm. Op elk scherm start een tik op de orb het spraakgesprek.
struct EersteStart: View {
  /// Aangeroepen als de gebruiker een taak koos. Nil = zelf iets vragen.
  var begin: (EersteTaak?) -> Void
  @AppStorage(EersteStartOpslag.klaarSleutel) private var klaar = false
  @AppStorage(EersteStartOpslag.taakLooptSleutel) private var taakLoopt = false
  @AppStorage(EersteStartOpslag.taakSleutel) private var taakNaam = ""
  @AppStorage("eersteStart.geluid") private var geluid = true
  @State private var stap: Stap = .hoi
  @StateObject private var stem = OnboardingStem()
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  enum Stap: Hashable { case hoi, laden, offline, kiezen, begin }

  var body: some View {
    ZStack {
      // Blauw bij Hoi, wit daarna: het blauw vloeit in 1,2 s over in wit (23 nov: "als je van stap 1 naar stap 2 gaat dat er
      // dan een smooth overgang is naar het witte scherm"). Minder beweging: een korte overvloeier.
      (stap == .hoi ? MeloGezicht.blauw : Color(.systemBackground)).ignoresSafeArea()
        .animation(Beweging.achtergrond, value: stap)
      switch stap {
      case .hoi: Hoi(geluid: $geluid, laadt: EersteStartOpslag.ladenProef || KleinModel.past && !KleinModel.opgehaald, zeg: { if geluid { stem.zeg($0) } }) { stem.stil(); stap = EersteStartOpslag.ladenProef || KleinModel.past && !KleinModel.opgehaald ? .laden : .kiezen }
      case .laden: Laden { stap = .offline }
      case .offline: Offline { stap = .kiezen }
      case .kiezen: Kiezen { stap = .begin }
      case .begin: Begin(kies: { afronden($0) }, zelf: { afronden(nil) })
      }
    }
    .animation(Beweging.groei, value: stap)
    .onAppear {
      // Je begon al met ophalen en sloot Melo (23 nov): verder waar je was. Het ophalen begint pas na een tik op de knop met de
      // grootte (toets-downloads).
      if KleinModel.past, KleinModel.halverwege, stap == .hoi { stap = .laden; return }
      if geluid { stem.zeg(L("Hoi! Ik ben Melo. Tik op mij en praat.", "Hi! I’m Melo. Tap me and talk.", "Hallo! Ich bin Melo. Tippe mich an und sprich.")) }
    }
    .onChange(of: stap) { _, s in
      guard geluid else { return }
      if s == .offline { stem.zeg(L("Je bent offline. Ik werk nu ook zonder internet.", "You’re offline. I now work without the internet too.", "Du bist offline. Ich funktioniere jetzt auch ohne Internet.")) }
    }
    .interactiveDismissDisabled()
    .onReceive(NotificationCenter.default.publisher(for: .meloPraatNu)) { _ in afronden(nil) }
  }

  private func afronden(_ taak: EersteTaak?) {
    stem.stil()
    klaar = true
    taakLoopt = taak != nil
    taakNaam = taak?.rawValue ?? ""
    begin(taak)
  }
}

/// Melo zegt de zinnen van de onboarding hardop, met de stem van de iPhone (werkt meteen, ook voor het laden).
@MainActor final class OnboardingStem: ObservableObject {
  private let synth = AVSpeechSynthesizer()
  func zeg(_ tekst: String) {
    synth.stopSpeaking(at: .immediate)
    let u = AVSpeechUtterance(string: tekst)
    u.voice = AVSpeechSynthesisVoice(language: MeloTaal.toestel.locale.identifier)
    synth.speak(u)
  }
  func stil() { synth.stopSpeaking(at: .immediate) }
}

/// De kameleon klein rechtsboven (op elk scherm), wit op blauw, blauw op wit.
private struct Kameleon: View {
  var wit = false
  var body: some View {
    Image("MeloLogoWit").renderingMode(.template).resizable().scaledToFit()
      .foregroundStyle(wit ? Color.white : MeloGezicht.blauw)
      .frame(width: 32, height: 28)
      .accessibilityLabel("Melo")
  }
}

extension Notification.Name {
  /// Tik op de orb in de eerste start: de eerste start dicht, de chat begint het spraakgesprek.
  static let meloPraatNu = Notification.Name("meloPraatNu")
}

/// De orb als knop: een tik start het spraakgesprek met Melo (pas dan vraagt Apple om de microfoon), nog een tik stopt het.
private struct PraatOrb: View {
  var grootte: CGFloat
  var stand: OrbStand? = nil
  @ObservedObject private var praat = Spraakgesprek.gedeeld
  var body: some View {
    let aan = praat.stand != .uit
    Button {
      UIImpactFeedbackGenerator(style: .soft).impactOccurred()
      // 23 nov: "nu tik ik op em en dan praat ie maar er gebeurd niks". Het spraakgesprek hoort bij de chat (oor en mond,
      // App/Chat.swift koppelGesprek); boven de chat liep het niet. Nu sluit de tik de eerste start en begint de chat het gesprek.
      if aan { praat.stop() } else { NotificationCenter.default.post(name: .meloPraatNu, object: nil) }
    } label: {
      MeloOrb(stand: stand ?? (aan ? .luistert : .rust), grootte: grootte)
        .scaleEffect(aan && !Beweging.rustig ? 1.08 : 1)
        .animation(Beweging.groei, value: aan)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(aan ? L("Stop met praten", "Stop talking", "Aufhören zu sprechen") : L("Praat met Melo", "Talk to Melo", "Mit Melo sprechen"))
  }
}

private struct Hoi: View {
  @Binding var geluid: Bool
  /// Begin haalt meteen Melo zelf op (App Review 4.2.3(ii): de grootte staat bij de knop, ophalen pas na een tik).
  var laadt = false
  /// Melo zegt iets hardop (de stem van de iPhone).
  var zeg: (String) -> Void = { _ in }
  var verder: () -> Void
  @ObservedObject private var taal = TaalRegioStand.gedeeld
  @ObservedObject private var spraak = Spraak.gedeeld
  /// Wat Melo hoorde na je tik op de orb (mockup "Tik, praat, offline", 23 nov: "ok").
  @State private var gehoord: String?

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Button { geluid.toggle() } label: {
          Image(systemName: geluid ? "speaker.wave.2" : "speaker.slash")
            .font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
            .frame(width: 44, height: 44).background(.white.opacity(0.18), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(geluid ? L("Geluid uit", "Sound off", "Ton aus") : L("Geluid aan", "Sound on", "Ton an"))
        Spacer()
        Kameleon(wit: true)
      }
      Spacer()
      VStack(spacing: Ruimte.sectie) {
        VStack(spacing: Ruimte.groep) {
          // Het wolkje (23 nov, bord "Hoi"): wat je doet, bij de orb. Weg zodra Melo luistert; de plek blijft.
          Wolkje(tekst: L("Tik op mij en praat", "Tap me and talk", "Tippe mich an und sprich"))
            .opacity(gehoord == nil && !spraak.luistert && !spraak.start ? 1 : 0)
            .animation(Beweging.snel, value: spraak.luistert || spraak.start)
            .accessibilityHidden(true)
          orb
        }
        VStack(spacing: Ruimte.groep) {
          if let gehoord {
            Text("“\(gehoord)”").font(.system(size: 26, weight: .bold)).lineLimit(3)
            Text(laadt ? L("Leuk. Ik haal je nu offline.", "Nice. I’m taking you offline now.", "Schön. Ich bringe dich jetzt offline.")
                       : L("Leuk. Ik ben er klaar voor.", "Nice. I’m ready.", "Schön. Ich bin bereit.")).font(.system(size: 21))
            // De grootte vóór het ophalen (App Review 4.2.3), klein: het ophalen begint pas na deze zin.
            if laadt { Text(L("\(KleinModel.grootte), via wifi", "\(KleinModel.grootte), over Wi-Fi", "\(KleinModel.grootte), über WLAN")).font(.system(size: 15)).opacity(0.75) }
          } else if spraak.luistert || spraak.start {
            Text(L("Ik luister…", "I’m listening…", "Ich höre zu…")).font(.system(size: 17, weight: .semibold)).opacity(0.85)
            Text(spraak.tekst.isEmpty ? L("Zeg maar iets.", "Say something.", "Sag einfach etwas.") : spraak.tekst)
              .font(.system(size: 24, weight: .bold)).lineLimit(3)
          } else {
            Text(L("Hoi! Ik ben Melo.", "Hi! I’m Melo.", "Hallo! Ich bin Melo.")).font(.system(size: 40, weight: .bold))
          }
        }
        .multilineTextAlignment(.center)
        .frame(minHeight: 120, alignment: .top)
        .animation(Beweging.snel, value: gehoord)
      }
      .id(taal.versie)
      Spacer()
      VStack(spacing: Ruimte.groep) {
        // Alleen de orb (23 nov: "alle rode dingen weghalen, maak er alleen een orb van"): geen voorbeeldzin, geen taalknop,
        // geen regel over de grootte. Taal en land staan in Instellingen. Alleen zonder microfoon: Verder zonder praten.
        if gehoord == nil, spraak.fout != nil {
          Text(spraak.fout ?? "").font(.system(size: 15)).opacity(0.85).multilineTextAlignment(.center)
          Button(action: begin) {
            Text(L("Verder zonder praten", "Continue without talking", "Ohne Sprechen weiter")).font(.system(size: 18, weight: .semibold))
              .frame(maxWidth: .infinity, minHeight: 52).foregroundStyle(.black)
              .background(.white, in: .rect(cornerRadius: 16))
          }
          .buttonStyle(.plain)
        }
      }
      .frame(minHeight: 140, alignment: .bottom)
    }
    .foregroundStyle(.white)
    .padding(.horizontal, Ruimte.sectie)
    .padding(.top, Ruimte.groep)
    .padding(.bottom, Ruimte.los)
    .onDisappear { spraak.breekAf() }
  }

  /// Tik op de orb: Melo luistert (de microfoon op het toestel, Spraak), laat zien wat hij hoorde, zegt "Ik haal je nu offline"
  /// en gaat dan zelf door; het blauw vloeit over in wit (EersteStart). Nog een tik terwijl hij luistert: stoppen.
  private var orb: some View {
    let bezig = spraak.luistert || spraak.start
    return Button {
      UIImpactFeedbackGenerator(style: .soft).impactOccurred()
      guard gehoord == nil else { return }
      spraak.tik { tekst in
        gehoord = tekst
        zeg(laadt ? L("Leuk. Ik haal je nu offline.", "Nice. I’m taking you offline now.", "Schön. Ich bringe dich jetzt offline.")
                  : L("Leuk. Ik ben er klaar voor.", "Nice. I’m ready.", "Schön. Ich bin bereit."))
        Task { try? await Task.sleep(for: .seconds(2.2)); begin() }
      }
    } label: {
      MeloOrb(stand: bezig ? .luistert : (gehoord != nil ? .klaar : .rust), grootte: 220)
        .scaleEffect(bezig && !Beweging.rustig ? 1.08 : 1)
        .animation(Beweging.groei, value: bezig)
        // De ring (bord "Hoi"): hier kun je tikken.
        .modifier(TikRing())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(bezig ? L("Stop met praten", "Stop talking", "Aufhören zu sprechen") : L("Praat met Melo", "Talk to Melo", "Mit Melo sprechen"))
  }

  private func begin() {
    spraak.breekAf()
    if laadt, !EersteStartOpslag.ladenProef { KleinModel.gedeeld.haalOp() }   // de grootte staat hierboven (App Review 4.2.3)
    verder()
  }
}

private struct Laden: View {
  var verder: () -> Void
  @ObservedObject private var model = KleinModel.gedeeld
  @State private var zin = 0
  @State private var proefDeel = 0.0
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  /// 23 nov: "tijdens het laden moet deze smooth andere kleuren worden.. laadbalkje mag dan weg en die text beneden moet bij
  /// op weg naar offline transitionen". Eerst de wifi-zin, dan de drie beloftes, zacht in elkaar over.
  private let zinnen = [
    L("Via wifi. Een paar minuten.", "Over Wi-Fi. A few minutes.", "Über WLAN. Ein paar Minuten."),
    L("Wat ik zie, blijft op je telefoon.", "What I see stays on your phone.", "Was ich sehe, bleibt auf deinem Handy."),
    L("Ik doe niets zonder jouw ja.", "I do nothing without your yes.", "Ich tue nichts ohne dein Ja."),
    L("Jij kiest wat ik mag zien.", "You choose what I may see.", "Du wählst, was ich sehen darf."),
  ]
  private var deel: Double {
    if EersteStartOpslag.ladenProef { return proefDeel }
    switch model.staat {
    case .ophalen(let d): return d
    case .laden, .klaar: return 1
    default: return 0
    }
  }
  private var fout: String? { if !EersteStartOpslag.ladenProef, case .fout(let t) = model.staat { t } else { nil } }
  private var klaar: Bool { EersteStartOpslag.ladenProef ? proefDeel >= 1 : KleinModel.opgehaald }

  var body: some View {
    VStack(spacing: 0) {
      HStack { Spacer(); Kameleon() }.frame(height: 44)
      Spacer()
      VStack(spacing: Ruimte.los) {
        // De orb is de voortgang: hij kleurt van blauw via turquoise en groen naar paars mee met het laden.
        PraatOrb(grootte: 200, stand: Spraakgesprek.gedeeld.stand == .uit ? .laden(deel) : nil)
          .hueRotation(.degrees(deel * 260))
          .animation(Beweging.loopt(0.4), value: deel)
          .accessibilityValue("\(Int(deel * 100))%")
        VStack(spacing: Ruimte.groep) {
          Text(L("Op weg naar offline.", "On the way to offline.", "Auf dem Weg nach offline.")).font(.system(size: 34, weight: .bold))
          Text(fout ?? zinnen[zin]).font(.system(size: 19)).foregroundStyle(.secondary)
            .id(fout ?? zinnen[zin])
            .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
        }
        .multilineTextAlignment(.center)
        .frame(minHeight: 110, alignment: .top)
      }
      Spacer()
      if klaar {
        HoofdKnop(titel: L("Verder", "Continue", "Weiter"), actie: verder)
      } else if !EersteStartOpslag.ladenProef, model.staat == .nietOpgehaald {
        Button(action: { model.haalOp() }) { Text(L("Ga verder (\(KleinModel.grootte))", "Continue (\(KleinModel.grootte))", "Weiter (\(KleinModel.grootte))")).font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 56).foregroundStyle(Color(.systemBackground)).background(Color.primary, in: .capsule) }.buttonStyle(.plain)
      } else if fout != nil {
        VStack(spacing: Ruimte.bij) {
          Button(action: { model.haalOp() }) { Text(L("Probeer opnieuw", "Try again", "Nochmal versuchen")).font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 56).foregroundStyle(Color(.systemBackground)).background(Color.primary, in: .capsule) }.buttonStyle(.plain)
          Button(L("Later", "Later", "Später"), action: verder).font(.body.weight(.medium)).frame(minHeight: 44)
        }
      } else {
        // Alleen als iOS het ophalen echt laat doorlopen (App/Doorwerken.swift); anders moet Melo even open blijven.
        Text(model.looptDoor || EersteStartOpslag.ladenProef
             ? L("Je mag de app sluiten.\nIk meld me als ik klaar ben.", "You can close the app.\nI’ll let you know when I’m ready.", "Du kannst die App schließen.\nIch melde mich, wenn ich fertig bin.")
             : L("Laat Melo even open.", "Keep Melo open for a moment.", "Lass Melo kurz offen."))
          .font(.system(size: 15)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(minHeight: 60)
      }
    }
    .padding(.horizontal, Ruimte.sectie)
    .padding(.top, Ruimte.groep)
    .padding(.bottom, Ruimte.los)
    .task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(4))
        withAnimation(Beweging.snel) { zin = (zin + 1) % zinnen.count }
      }
    }
    .onChange(of: model.staat) { _, s in if !EersteStartOpslag.ladenProef, s == .klaar || s == .laden, KleinModel.opgehaald { verder() } }
    // Proef: in 30 seconden van 0 naar 1, dan vanzelf verder.
    .task {
      guard EersteStartOpslag.ladenProef else { return }
      while proefDeel < 1, !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(300))
        proefDeel = min(1, proefDeel + 0.01)
      }
      try? await Task.sleep(for: .seconds(1)); verder()
    }
  }
}

private struct Offline: View {
  var verder: () -> Void
  var body: some View {
    VStack(spacing: 0) {
      HStack { Spacer(); Kameleon() }.frame(height: 44)
      Spacer()
      VStack(spacing: Ruimte.los) {
        PraatOrb(grootte: 200, stand: Spraakgesprek.gedeeld.stand == .uit ? .klaar : nil)
        VStack(spacing: Ruimte.groep) {
          Text(L("Je bent offline.", "You’re offline.", "Du bist offline.")).font(.system(size: 36, weight: .bold))
          Text(L("Ik werk nu ook zonder internet.", "I now work without the internet too.", "Ich funktioniere jetzt auch ohne Internet.")).font(.system(size: 21)).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
      }
      Spacer()
      HoofdKnop(titel: L("Verder", "Continue", "Weiter"), actie: verder)
    }
    .padding(.horizontal, Ruimte.sectie)
    .padding(.top, Ruimte.groep)
    .padding(.bottom, Ruimte.los)
  }
}

/// Jij kiest (23 nov, bord "Jij kiest"): een lijst, elke rij een icoon, een naam, één reden en een schakelaar. Alles staat uit;
/// een schakelaar aan vraagt meteen de melding van Apple, alleen voor die ene. Niets gekozen: "Later".
private struct Kiezen: View {
  var verder: () -> Void
  @ObservedObject private var toegang = MeloToegang.gedeeld
  private var iets: Bool { KiesRij.alle.contains { toegang.stand[$0.toegang] == .aan } }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack { Spacer(); Kameleon() }.frame(height: 44).padding(.horizontal, Ruimte.groep)
      ScrollView {
        KiesLijst(aan: { toegang.stand[$0] == .aan }, bezig: toegang.bezig) { t, aan in zet(t, aan) }
          .padding(.top, Ruimte.sectie).padding(.bottom, Ruimte.groep)
      }
      .scrollBounceBehavior(.basedOnSize)
      HoofdKnop(titel: iets ? L("Verder", "Continue", "Weiter") : L("Later", "Later", "Später"), actie: verder)
        .padding(.horizontal, Ruimte.groep)
    }
    .padding(.horizontal, Ruimte.groep)
    .padding(.top, Ruimte.groep)
    .padding(.bottom, Ruimte.los)
    .animation(Beweging.snel, value: iets)
    .task { await toegang.ververs() }
    // Terug uit Instellingen van iOS: de schakelaars meteen goed.
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in Task { await toegang.ververs() } }
  }

  /// Aan: de vraag van Apple. Al eens geweigerd, of weer uit: dat kan alleen in Instellingen.
  private func zet(_ t: Toegang, _ aan: Bool) {
    Beweging.klik()
    guard aan, toegang.stand[t] != .uit else { MeloToegang.openInstellingen(); return }
    Task { _ = await toegang.nodig(t) }
  }
}

/// Wat zal ik doen? Drie grote knoppen en de vraagbalk, gelijk aan het beginscherm van "Melo simpel".
private struct Begin: View {
  var kies: (EersteTaak) -> Void
  var zelf: () -> Void
  var body: some View {
    VStack(spacing: Ruimte.bij) {
      HStack { Spacer(); Kameleon() }.frame(height: 44)
      Spacer()
      VStack(spacing: Ruimte.groep) {
        PraatOrb(grootte: 120)
        Text(L("Wat zal ik doen?", "What shall I do?", "Was soll ich tun?")).font(.system(size: 30, weight: .bold))
      }
      Spacer()
      knop(.planMorgen); knop(.leesBrief); knop(.herinnering)
      Button(action: zelf) {
        HStack {
          Text(L("Vraag Melo", "Ask Melo", "Frag Melo")).font(.system(size: 19)).foregroundStyle(.secondary)
          Spacer()
        }
        .padding(.horizontal, Ruimte.sectie).frame(minHeight: 56)
        .background(Color(.secondarySystemBackground), in: .capsule)
      }
      .buttonStyle(.plain)
      .padding(.top, Ruimte.bij)
    }
    .padding(.horizontal, Ruimte.sectie)
    .padding(.top, Ruimte.groep)
    .padding(.bottom, Ruimte.sectie)
  }
  private func knop(_ t: EersteTaak) -> some View {
    Button {
      UIImpactFeedbackGenerator(style: .soft).impactOccurred()
      Task { _ = await MeloToegang.gedeeld.nodig(t.toegang); kies(t) }
    } label: {
      Text(t.titel).font(.system(size: 19, weight: .semibold)).foregroundStyle(.primary)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading).padding(.horizontal, Ruimte.sectie)
        .background(MeloGezicht.blauw.opacity(0.1), in: .rect(cornerRadius: 18))
    }
    .buttonStyle(.plain)
  }
}

struct GeefToegang: View {
  /// In Instellingen (rij Toestemmingen): wat uit staat krijgt een regel met Zet aan, en de knop heet Klaar als alles gevraagd is.
  var vanInstellingen = false
  var klaar: () -> Void
  @ObservedObject private var toegang = MeloToegang.gedeeld
  @State private var loopt = false

  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: Ruimte.los) {
        VStack(spacing: Ruimte.groep) {
          MeloOrb(stand: .rust, grootte: 56)
          Text(L("Geef Melo toegang", "Give Melo access", "Gib Melo Zugriff")).font(.title.bold())
        }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Ruimte.groep), count: 4), spacing: Ruimte.sectie) {
          ForEach(Toegang.allCases) { tegel($0) }
        }
        VStack(spacing: Ruimte.tegen) {
          Text(L("Zo kan Melo je meteen helpen.", "So Melo can help you right away.", "So kann Melo dir gleich helfen."))
          Label(L("Wij kunnen niet lezen wat je vraagt.", "We can’t read what you ask.", "Wir können nicht lesen, was du fragst."), systemImage: "lock")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
      }
      if vanInstellingen {
        let uit = Toegang.allCases.filter { toegang.stand[$0] == .uit }
        if !uit.isEmpty {
          VStack(spacing: Ruimte.bij) { ForEach(uit) { ToegangUitRegel(toegang: $0) } }
            .padding(.top, Ruimte.sectie)
        }
      }
      Spacer()
      // Alleen Doorgaan, geen Later (Apple 5.1.1). Daarna direct de meldingen van Apple.
      HoofdKnop(titel: vanInstellingen && toegang.allesGevraagd ? "Klaar" : "Doorgaan") {
        guard !loopt else { return }
        if toegang.allesGevraagd { klaar(); return }
        loopt = true
        Task {
          await toegang.vraagAlles()
          loopt = false
          klaar()
        }
      }
    }
    .padding(.horizontal, Ruimte.groep)
    .padding(.top, Ruimte.los)
    .padding(.bottom, Ruimte.los)
    .task { await toegang.ververs() }
    // Terug uit Instellingen van iOS: de tegels meteen goed.
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in Task { await toegang.ververs() } }
  }

  private func tegel(_ t: Toegang) -> some View {
    let stand = toegang.stand[t] ?? .nooitGevraagd
    let nu = toegang.bezig == t
    return VStack(spacing: Ruimte.bij) {
      ZStack(alignment: .topTrailing) {
        Image(systemName: t.symbool)
          .font(.title2)
          .foregroundStyle(stand == .aan ? .white : (nu ? t.kleur : Color.secondary))
          .frame(width: 72, height: 72)
          .background(stand == .aan ? t.kleur : (nu ? t.kleur.opacity(0.12) : Color(.systemGray6)), in: .rect(cornerRadius: 22))
          .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(nu ? t.kleur : .clear, lineWidth: 2))
        if stand == .aan {
          Image(systemName: "checkmark")
            .font(.caption2.weight(.heavy))
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(.black, in: .circle)
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .offset(x: Ruimte.tegen, y: -Ruimte.tegen)
            .transition(Beweging.komt(.scale.combined(with: .opacity)))
        }
      }
      Text(t.naam)
        .font(.caption.weight(nu ? .semibold : .medium))
        .foregroundStyle(nu ? .primary : .secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
    .animation(Beweging.groei, value: stand)
    .animation(Beweging.groei, value: nu)
    .accessibilityElement(children: .combine)
    .accessibilityValue(stand == .aan ? "Aan" : "Uit")
  }
}

/// Onder het antwoord van de eerste taak zodra "Doe het" gelukt is. Verder opent Pro (één keer).
struct EersteTaakGelukt: View {
  /// Bijv. "Staat in je agenda." of "Ik herinner je eraan." Leeg = alleen "Gelukt."
  var regel: String = ""
  var verder: () -> Void
  var body: some View {
    VStack(spacing: Ruimte.sectie) {
      VStack(spacing: Ruimte.tegen) {
        Text(L("Gelukt.", "Done.", "Erledigt.")).font(.title2.bold())
        if !regel.isEmpty { Text(regel).font(.subheadline).foregroundStyle(.secondary) }
      }
      HoofdKnop(titel: L("Verder", "Continue", "Weiter"), actie: verder)
    }
    .padding(.horizontal, Ruimte.bij)
    .padding(.bottom, Ruimte.groep)
  }
}

struct HoofdKnop: View {
  var titel: String
  var actie: () -> Void
  var body: some View {
    Button(action: actie) {
      Text(titel)
        .font(.body.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: 56)
        .foregroundStyle(Color(.systemBackground))
        .background(Color.primary, in: .capsule)
    }
    .buttonStyle(.plain)
  }
}

import SwiftUI
import AVFoundation
import AppKit

/// De onboarding uit het canvas "Melo strakker" (Mac 1–5, 29 nov; "zet dit live dat ik het kan uittesten").
/// Hele venster, wit: 1 Welkom (naam) → 2 Kennismaken (twee dingen over mij, Ik begrijp het, mail koppelen) →
/// 3 Wat mag ik gebruiken? → 4 Abonnement → 5 Betalen (de video duwt de betaalkant weg, dan Je bent Pro).
/// Voorlopig alleen in de proef (-welkom): betalen doet alsof. Mail koppelen is echt (2 dec, OnbKennis.kies).
struct MacOnboarding: View {
  var klaar: () -> Void
  enum Stap: Int { case welkom, kennis, koppel, abonnement, betalen, intro, ai, plan, lokaal, verbonden, gezin, wie, foto, inloggen, gratis, info }
  @State private var dienst = ""
  @State private var planKeus = 0
  /// -onbStap 3 (proef): meteen naar een scherm, om het te bekijken.
  @State private var stap: Stap = UserDefaults.standard.object(forKey: "onbStap") == nil ? .intro : (Stap(rawValue: UserDefaults.standard.integer(forKey: "onbStap")) ?? .intro)
  @State private var naam = ""
  @Environment(\.accessibilityReduceMotion) private var rustig
  @State private var orbReis = false
  @State private var orbPlek: CGRect?
  /// Family gekozen: de gezinsonboarding komt vóór betalen (canvas v173).
  @State private var gezinEerst = false
  /// Na Kies je plan (2 dec): wat "Je bent Pro" echt zegt, en een melding als kopen niet lukte (naarBetalen).
  @State private var klaarTekst: (kop: String, regel: String, klein: String?)?
  @State private var betaalMelding: String?
  @State private var betaalt = false
  /// Waar je vandaan kwam, voor de terugknop linksonder.
  @State private var terugLijst: [Stap] = []
  /// Alleen Intro → Welkom loopt zonder overgang door (de film eindigt op de orb); terug naar Welkom vervaagt gewoon (30 nov).
  @State private var vanIntro = false

  var body: some View {
    ZStack {
      MeloKleur.paar(0xFFFFFF, 0x000000).ignoresSafeArea()
      Group {
        switch stap {
        // 2 dec ("hij doet nogsteeds een scherm cut"): aan het eind van de film zegt de Intro waar de orb in de film
        // staat (OnbOrbPlek). De ene orb hieronder komt daar zacht op, over de stilstaande film heen, en neemt het over: op
        // Welkom veert diezelfde orb naar zijn plek. Er wisselt dus nooit een beeld in één keer.
        case .intro: OnbIntro(verder: { if rustig { naar(.welkom) } else { terugLijst.append(.intro); vanIntro = true; withAnimation(Beweging.inUit(0.3)) { stap = .welkom } } }, inloggen: { naar(.inloggen) })
        case .inloggen: StrakInloggen(mac: true, klaar: { klaar() }, nieuw: { naar(.welkom) })
        case .welkom: OnbWelkom(naam: $naam) {
          MeloNaamKeuze.zet(naam)
          if rustig { naar(.kennis); return }
          // Eerst zeggen dat Welkom en Kennismaken zonder vervagen wisselen, dan in één veer naar de plek van de orb op scherm 2.
          orbReis = true
          DispatchQueue.main.async { terugLijst.append(.welkom); stap = .kennis }
        }
        case .kennis: OnbKennis(naam: naam.isEmpty ? "Melo" : naam, naReis: orbReis) { orbReis = false; naar(.koppel) }
        case .koppel: OnbKoppel { naar(.foto) }
        // Kies je foto (canvas v123), na Koppelen; de balk heeft nu 5 streepjes.
        case .foto: StrakKiesJeFoto(mac: true) { naar(.ai) }
        // 29 nov (canvas v107): Jouw AI, dan Abonnement zoals Notion. Met een eigen AI geen abonnement.
        case .ai: StrakAIKeuze(naam: MeloNaamKeuze.naam, mac: true, proef: EersteStartOpslag.welkomProef) { lokaal in naar(lokaal ? .lokaal : .abonnement) }
        // Je eigen AI koppelen (canvas v109): Ollama, LM Studio of een ander adres, dan meteen naar Start.
        case .lokaal: StrakLokaal(naam: MeloNaamKeuze.naam, mac: true, proef: EersteStartOpslag.welkomProef, verbonden: { d in dienst = d; naar(.verbonden) }) { klaar() }
        case .verbonden: StrakKlaar(kop: L("Je AI is verbonden.", "Your AI is connected."), regel: L("\(MeloNaamKeuze.naam) denkt nu na met \(dienst).", "\(MeloNaamKeuze.naam) now thinks with \(dienst)."),
                                    knop: L("Naar \(MeloNaamKeuze.naam)", "Go to \(MeloNaamKeuze.naam)"), mac: true) { klaar() }
        // 29 nov (canvas v108): Kies je plan met drie tegels, dan Abonnement met dat plan al gekozen.
        case .plan: StrakPlanTegels(mac: true) { i in planKeus = i; naar(.abonnement) }
        // Canvas v177: na een tik eerst wat je krijgt (featurescherm), dan Ga verder.
        case .abonnement: StrakPlanKeuze(mac: true, begin: planKeus, gezin: { naam, prijs, per in kies(naam, prijs, per); naar(.info) }) { naam, prijs, per in
          kies(naam, prijs, per); naar(.info)
        }
        case .info: StrakPlanInfo(plan: OnbAbonnement.gekozen.0, prijs: OnbAbonnement.gekozen.1, mac: true) {
          // Family (canvas v173): eerst wie erbij hoort, betalen daarna.
          if OnbAbonnement.gekozen.0 == "Family" { gezinEerst = true; naar(.gezin) } else { naarBetalen() }
        }
        // Admin of TestFlight (29 nov): betalen overslaan, meteen hetzelfde scherm als na betalen.
        // 2 dec: ook na een echte aankoop in de App Store; de tekst komt uit wat er echt gebeurde (naarBetalen).
        case .gratis: StrakKlaar(kop: klaarTekst?.kop ?? L("Je bent \(OnbAbonnement.gekozen.0).", "You’re \(OnbAbonnement.gekozen.0)."), regel: klaarTekst?.regel ?? L("Je gratis week is begonnen.", "Your free week has started."),
                                 klein: klaarTekst.map { $0.klein } ?? StrakGratis.waarom, knop: L("Naar \(MeloNaamKeuze.naam)", "Go to \(MeloNaamKeuze.naam)"), mac: true, kopMaat: 48) { klaar() }
        case .betalen: OnbBetalen(klaar: klaar, gezin: { if gezinEerst { klaar() } else { naar(.gezin) } })
        // Family (canvas v114): wie hoort erbij, en daarna hoe Wie ben jij? eruitziet op een gedeelde Mac.
        case .gezin: StrakGezin(jouwNaam: "", mac: true) { if StrakGezinStand.leden.count > 1 { naar(.wie) } else if gezinEerst { naarBetalen() } else { klaar() } }
        case .wie: StrakWieBenJij(leden: StrakGezinStand.leden, mac: true) { if gezinEerst { naarBetalen() } else { klaar() } }
        }
      }
      .id(stap)
      // Intro → Welkom is één beweging (29 nov): de orb van Welkom staat precies waar de film eindigt. De Intro vervaagt
      // (2 dec), Welkom zelf komt zonder overgang; de orb en de vraag komen daarboven zacht op.
      .transition(Beweging.komt(stap == .intro ? .asymmetric(insertion: .identity, removal: .opacity) : (stap == .welkom && vanIntro && !rustig) || (orbReis && stap == .kennis) || StrakScherven.gedeeld.actief ? .identity : rustig ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .opacity)))
      // Bij Betalen tekent de betaalkant de strepen zelf, zodat ze met die kant wegschuiven.
      // Canvas v127: alleen bij Kennismaken, Koppelen, Kies je foto en Jouw AI; niet bij plan, abonnement, betalen of lokaal.
      if [Stap.kennis, .koppel, .foto, .ai].contains(stap) { voortgang.allowsHitTesting(false) }
    }
    // Eén orb boven Welkom en Kennismaken (29 nov: "de orb moet precies eindigen op waar scherm 2 begint"): elk scherm
    // zegt alleen waar hij hoort (OnbOrbPlek); deze ene orb veert daarheen. Geen twee orbs die in- en uitfaden.
    // Tussen twee schermen is er even geen plek: dan blijft de orb waar hij was (orbPlek), zodat er nooit twee zijn.
    .onPreferenceChange(OnbOrbPlekSleutel.self) { r in
      guard let r, r.width > 0 else { return }
      // De eerste keer (aan het eind van de film) komt de orb zacht op, over de stilstaande film heen.
      if orbPlek == nil { withAnimation(Beweging.inUit(rustig ? 0.3 : 0.45)) { orbPlek = r } } else if rustig { orbPlek = r } else { withAnimation(Beweging.veer(0.75 * OnbTraag.f, 0.12)) { orbPlek = r } }
    }
    .overlay(alignment: .topLeading) {
      if let r = orbPlek, stap == .intro || stap == .welkom || stap == .kennis {
        OnbOrb(grootte: r.width, vrij: true)
          .frame(width: r.width, height: r.height)
          .offset(x: r.minX, y: r.minY)
          .allowsHitTesting(false)
          .transition(.opacity)
      }
    }
    // Canvas v180: de stukken van de wolktegel over beide schermen heen, in de echte grootte van het venster.
    .overlay { StrakSchervenLaag() }
#if DEBUG
    // -scherfProef: elke 40 ms een plaatje van het eigen venster naar MELO_ORB_MAP (geen schermopname).
    .task {
      guard ProcessInfo.processInfo.arguments.contains("-scherfProef"), let map = ProcessInfo.processInfo.environment["MELO_ORB_MAP"] else { return }
      try? await Task.sleep(for: .seconds(1.8))
      for i in 0..<60 {
        try? await Task.sleep(for: .milliseconds(40))
        guard let v = NSApp.windows.first(where: { $0.isVisible })?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: map).appendingPathComponent(String(format: "s%03d.png", i)))
      }
      NSApp.terminate(nil)
    }
#endif
    .background(GeometryReader { g in Color.clear.onAppear { StrakScherven.gedeeld.maat = g.size }.onChange(of: g.size) { _, m in StrakScherven.gedeeld.maat = m } })
    .coordinateSpace(name: StrakScherven.ruimte)
    .coordinateSpace(name: "onb")
    // Kopen lukte niet of wacht op goedkeuring (2 dec): één zin onderaan, je blijft op het plan.
    .overlay(alignment: .bottom) {
      if let m = betaalMelding, stap == .info || stap == .gezin || stap == .wie {
        Text(m).font(.system(size: 13)).foregroundStyle(OnbKleur.tekst).multilineTextAlignment(.center)
          .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.s8)
          .background(Capsule().fill(Color.white.opacity(0.95)))
          .padding(.bottom, Spacing.l24).transition(.opacity)
      }
    }
    // De ronde terugknop linksonder (canvas v177), op elk scherm behalve het eerste.
    .overlay(alignment: .bottomLeading) {
      if !terugLijst.isEmpty, stap != .intro {
        StrakTerugKnop { terug() }.padding(.leading, Spacing.l24).padding(.bottom, Spacing.l24).transition(.opacity)
      }
    }
    .environment(\.colorScheme, .light)
    .foregroundStyle(OnbKleur.tekst)
  }

  private var voortgang: some View {
    let n = [Stap.kennis: 1, .koppel: 2, .foto: 3, .ai: 4][stap] ?? 0   // canvas v127: 4 streepjes
    let half = false
    return GeometryReader { g in
      HStack(spacing: Spacing.s8) {
        ForEach(0..<4, id: \.self) { i in
          Capsule().fill(i < n ? OnbKleur.tekst : OnbKleur.lijn).frame(width: 48, height: 4)
        }
      }
      .frame(width: half ? g.size.width / 2 : g.size.width)
      .offset(x: half ? g.size.width / 2 : 0, y: 24)
    }
    .accessibilityHidden(true)
  }

  private func kies(_ naam: String, _ prijs: String, _ per: String) {
    OnbAbonnement.gekozen = (naam, prijs, per)
    if !EersteStartOpslag.welkomProef { UserDefaults.standard.set(naam.lowercased(), forKey: "melo.plan"); UserDefaults.standard.set(per, forKey: "melo.duur") }
  }

  /// Na Kies je plan (2 dec; een tester kreeg "Your free week has started" en bij de eerste vraag "this device doesn't have Pro
  /// yet"). Admin of TestFlight (StrakGratis): de TestFlight-proef bij de relay, en het scherm zegt hoe die staat. App Store-bouw:
  /// het aankoopvenster van Apple voor het gekozen plan, dan het bewijs (KluisToegang.koop). De kamelo.eu-bouw (MELO_DIRECT) kan
  /// geen App Store-aankoop doen: daar blijft het betaalscherm van Stripe (nog niet aangesloten op de relay).
  private func naarBetalen() {
    guard !betaalt else { return }
    if !StrakGratis.mag {
#if MELO_DIRECT
      naar(.betalen); return
#endif
    }
    betaalt = true; betaalMelding = nil
    Task { @MainActor in
      defer { betaalt = false }
      let plan = OnbAbonnement.gekozen.0
      if StrakGratis.mag {
        let s = await KluisToegang.zorg()
        var t = KluisToegang.klaarTekst(s, plan: plan, testFlight: true)
        if s == .ok { t.klein = StrakGratis.waarom }
        klaarTekst = t
        naar(.gratis)
        return
      }
      switch await KluisToegang.koop(plan: plan) {
      case .klaar: klaarTekst = KluisToegang.klaarTekst(.ok, plan: plan, testFlight: false); naar(.gratis)
      case .geannuleerd: break
      case .wacht: betaalMelding = L("Je aankoop wacht op goedkeuring. Melo Cloud gaat aan zodra Apple hem doorzet.", "Your purchase is waiting for approval. Melo Cloud turns on as soon as Apple completes it.")
      case .mislukt(let m): betaalMelding = m
      }
    }
  }

  private func naar(_ s: Stap) {
    if s != stap { terugLijst.append(stap) }
    vanIntro = false
    withAnimation(rustig ? Beweging.inUit(0.3) : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.45)) { stap = s }
  }
  /// Een scherm terug, met dezelfde zachte overgang. Terug naar Kies je plan haalt Family-eerst weg.
  private func terug() {
    guard let vorige = terugLijst.popLast() else { return }
    if vorige == .abonnement || vorige == .info { gezinEerst = false }
    orbReis = false
    vanIntro = false
    // Terug naar de Intro: de orb weg, die komt pas weer aan het eind van de film.
    if vorige == .intro { orbPlek = nil }
    withAnimation(rustig ? Beweging.inUit(0.3) : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.45)) { stap = vorige }
  }
}

enum OnbKleur {
  static let tekst = MeloKleur.paar(0x1D1D1F, 0xF5F5F7)
  static let grijs = MeloKleur.paar(0x6E6E73, 0xA1A1A6)
  static let lichtgrijs = MeloKleur.paar(0x8E8E93, 0x8E8E93)
  static let lijn = MeloKleur.paar(0xE5E5EA, 0x38383A)
  static let rand = MeloKleur.paar(0xC7C7CC, 0x636366)
  static let bel = MeloKleur.paar(0xF0F0F2, 0x2C2C2E)
  static let mij = MeloKleur.paar(0xDCEBFF, 0x1E3A5F)
  static let knopLicht = MeloKleur.paar(0xF5F5F7, 0x1C1C1E)
  static let blauw = Color(red: 0x0A / 255, green: 0x6C / 255, blue: 0xD6 / 255)
}

/// Beeld uit de map Onboarding in de app.
enum OnbBeeld {
  static func plaatje(_ naam: String) -> NSImage? {
    guard let url = Bundle.main.url(forResource: naam, withExtension: nil, subdirectory: "Onboarding")
      ?? Bundle.main.url(forResource: naam, withExtension: nil) else { return nil }
    return NSImage(contentsOf: url)
  }
  static func film(_ naam: String) -> URL? {
    Bundle.main.url(forResource: naam, withExtension: nil, subdirectory: "Onboarding") ?? Bundle.main.url(forResource: naam, withExtension: nil)
  }
}

/// -orbProef (Debug): de reis van de orb zes keer zo traag, zodat de plaatjes van het eigen venster elke stap laten zien.
enum OnbTraag {
#if DEBUG
  static let f: Double = CommandLine.arguments.contains("-orbProef") ? 6 : 1
#else
  static let f: Double = 1
#endif
}

/// Waar de orb op dit scherm hoort; de orb zelf tekent MacOnboarding er één keer overheen.
struct OnbOrbPlekSleutel: PreferenceKey {
  static let defaultValue: CGRect? = nil
  static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}
struct OnbOrbPlek: View {
  var maat: CGFloat
  var body: some View {
    Color.clear.frame(width: maat, height: maat)
      .background(GeometryReader { g in Color.clear.preference(key: OnbOrbPlekSleutel.self, value: g.frame(in: .named("onb"))) })
      .accessibilityHidden(true)
  }
}

struct OnbOrb: View {
  static let beeld = OnbBeeld.plaatje("orb.png")
  var grootte: CGFloat
  /// Zonder eigen maat: de maat komt van buiten (één orb die van Welkom naar Kennismaken beweegt, matchedGeometryEffect).
  var vrij = false
  @Environment(\.accessibilityReduceMotion) private var rustig
  @State private var adem = false
  var body: some View {
    Group {
      // Eén keer geladen (29 nov): een nieuw plaatje bij elke tekening liet SwiftUI tijdens de reis twee orbs in elkaar laten overvloeien.
      if let p = Self.beeld { Image(nsImage: p).resizable().scaledToFit() }
      else { MeloOrb(stand: .rust, grootte: grootte) }
    }
    .frame(width: vrij ? nil : grootte, height: vrij ? nil : grootte)
    .scaleEffect(adem ? 1.04 : 1)
    // Het ademen begint pas als de orb er staat: tijdens het opkomen over de film moet hij precies even groot zijn.
    .onAppear { if !rustig { withAnimation(Beweging.adem(1.5).delay(0.8)) { adem = true } } }
    .accessibilityHidden(true)
  }
}

struct OnbKnop: View {
  var titel: String
  var zwart = true
  var pijl = false
  var breed = false
  var actie: () -> Void
  var body: some View {
    Button(action: actie) {
      HStack(spacing: Spacing.s8) {
        Text(titel).font(.system(size: 17, weight: .semibold))
        if pijl { Image(systemName: "arrow.right").font(.system(size: 15, weight: .semibold)) }
      }
      .foregroundStyle(zwart ? MeloKleur.paar(0xFFFFFF, 0x1D1D1F) : OnbKleur.tekst)
      .padding(.horizontal, Spacing.xl32)
      .frame(maxWidth: breed ? .infinity : nil, minHeight: 56)
      .background(zwart ? OnbKleur.tekst : OnbKleur.knopLicht, in: .capsule)
      .contentShape(.capsule)
    }
    .buttonStyle(.plain)
  }
}

// MARK: 1 · Welkom

struct OnbWelkom: View {
  @Binding var naam: String
  var verder: () -> Void
  @State private var klaar = false
  @State private var uit = false
  @State private var voorbeeld = "Melo"
  /// 29 nov ("hij cut gwn heel hard"): de orb staat er meteen; de vraag en het veld komen daarna zacht op.
  @State private var tekstZicht = false
  @FocusState private var focus: Bool
  @Environment(\.accessibilityReduceMotion) private var rustig
  private let namen = ["Melo", "Robin", "Max", "Nova", "Sam"]

  var body: some View {
    VStack(spacing: 0) {
      Spacer()
      if !klaar {
        VStack(spacing: Spacing.xl32) {
          OnbOrbPlek(maat: 160)
          VStack(spacing: 0) {
            // 29 nov (canvas v106): de vraag boven het veld; na Enter blijft "Hoi! Ik ben <naam>."
            Text(L("Hoe wil je me noemen?", "What do you want to call me?")).font(.system(size: 40, weight: .semibold)).tracking(-0.8)
              .padding(.bottom, Spacing.s8).accessibilityAddTraits(.isHeader)
            ZStack {
              if naam.isEmpty {
                Text(voorbeeld).foregroundStyle(OnbKleur.rand)
                .font(.system(size: 64, weight: .semibold)).tracking(-1.6)
                .allowsHitTesting(false)
              }
              TextField("", text: $naam)
                .textFieldStyle(.plain)
                .font(.system(size: 64, weight: .semibold)).tracking(-1.6)
                .multilineTextAlignment(.center)
                .focused($focus)
                .accessibilityLabel(L("Hoe wil je me noemen?", "What do you want to call me?"))
                .onChange(of: naam) { _, n in if n.count > 20 { naam = String(n.prefix(20)) } }
                .onSubmit { door() }
            }
            .frame(width: 560, height: 72)
          }
          .opacity(tekstZicht ? 1 : 0).offset(y: tekstZicht || rustig ? 0 : 6)
        }
        .transition(.opacity)
      } else {
        VStack(spacing: Spacing.xl32) {
          // De orb blijft staan als de tekst weggaat, en vliegt dan naar zijn plek op Kennismaken.
          OnbOrbPlek(maat: rustig ? 160 : 176)
          VStack(spacing: Spacing.m16) {
            Text(L("Hoi! Ik ben \(naam.trimmingCharacters(in: .whitespaces)).", "Hi! I’m \(naam.trimmingCharacters(in: .whitespaces)).")).font(.system(size: 64, weight: .semibold)).tracking(-1.6)
            Text(L("Jouw privé AI-agent.", "Your private AI agent.")).font(.system(size: 22)).foregroundStyle(OnbKleur.grijs)
          }
          .opacity(uit ? 0 : 1)
          .offset(y: uit ? -16 : 0)
        }
        .transition(Beweging.komt(.opacity.combined(with: .scale(scale: 0.96))))
      }
      Spacer()
      // De regel over de voorwaarden staat sinds 29 nov (canvas v104) alleen op Intro. De orb staat zo precies in het
      // midden min 80 punten, waar de film van de Intro eindigt.
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .task {
      try? await Task.sleep(for: .milliseconds(rustig ? 0 : 150))
      withAnimation(Beweging.uit(rustig ? 0.25 : 0.35)) { tekstZicht = true }
      try? await Task.sleep(for: .milliseconds(350))
      focus = true
#if DEBUG
      // -orbProef: zelf een naam en Enter, om de overgang naar Kennismaken op te nemen (alleen de testbouw).
      if CommandLine.arguments.contains("-orbProef") {
        try? await Task.sleep(for: .seconds(2)); naam = "Robin"; door()
        // Elke 40 ms een plaatje van het eigen venster (geen schermopname), naar MELO_ORB_MAP.
        if let map = ProcessInfo.processInfo.environment["MELO_ORB_MAP"] {
          for i in 0..<110 {
            try? await Task.sleep(for: .milliseconds(40))
            guard let v = NSApp.windows.first(where: { $0.isVisible })?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
            v.cacheDisplay(in: v.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: map).appendingPathComponent(String(format: "f%03d.png", i)))
          }
          NSApp.terminate(nil)
        }
        return
      }
#endif
      guard !rustig else { return }
      var i = 0, n = 4, weg = false, wacht = 6
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(110))
        if !naam.isEmpty || klaar { continue }
        let woord = Array(namen[i])
        if wacht > 0 { wacht -= 1; continue }
        if !weg { n += 1; if n >= woord.count + 2 { n = woord.count; weg = true; wacht = 10 } }
        else { n -= 1; if n <= 0 { n = 0; weg = false; i = (i + 1) % namen.count; wacht = 2 } }
        voorbeeld = String(woord.prefix(min(n, woord.count)))
      }
    }
  }

  private func door() {
    guard !naam.trimmingCharacters(in: .whitespaces).isEmpty, !klaar else { return }
    withAnimation(rustig ? Beweging.inUit(0.2) : Beweging.veer(0.6, 0.3)) { klaar = true }
    Task {
      try? await Task.sleep(for: .milliseconds(1600))
      withAnimation(Beweging.inUit(0.4)) { uit = true }
      try? await Task.sleep(for: .milliseconds(rustig ? 0 : 400))
      verder()
    }
  }
}

// MARK: 2 · Kennismaken

struct OnbKennis: View {
  var naam: String
  /// Kwam de orb net van Welkom: dan komt de rest pas op als hij geland is.
  var naReis = false
  var verder: () -> Void
  @State private var stap = 0
  @State private var zicht = false
  @Environment(\.accessibilityReduceMotion) private var rustig
  @State private var dienst = ""
  /// Het koppelen na een tik (2 dec): bezig, en daarna wat Melo zegt.
  @State private var bezig = false
  @State private var gelukt = false
  @State private var zin = ""
  /// Waar de extra knop heen gaat als het niet lukte: Internetaccounts (geen account in Mail) of Automatisering (geen toestemming).
  @State private var instelling: URL?

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      HStack(spacing: Spacing.m16) {
        OnbOrbPlek(maat: 56)
        Text(naam).font(.system(size: 17, weight: .semibold)).opacity(zicht ? 1 : 0)
      }
      ScrollView {
        VStack(alignment: .leading, spacing: Spacing.m16) {
          bel(Text(L("Hoi! Ik ben \(naam), je privé AI-agent. Ik kan allerlei dingen voor je doen. Laten we beginnen.",
                     "Hi! I’m \(naam), your private AI agent. I can do all sorts of things for you. Let’s get started.")))
          bel(VStack(alignment: .leading, spacing: Spacing.m16) {
            Text(L("Twee dingen over mij:", "Two things about me:"))
            punt("lock", L("Wij kunnen niet lezen wat je vraagt.", "We can’t read what you ask."),
                 L("Alles gaat versleuteld naar een kluis die niemand kan openen.", "Everything goes encrypted into a vault nobody can open."))
            punt("checkmark.shield", L("Ik doe niets zonder jouw ja.", "I do nothing without your yes."),
                 L("En wat ik doe, kun je terugzetten.", "And what I do, you can undo."))
          })
          if stap >= 1 {
            mij(L("Ik begrijp het", "I understand"))
            bel(VStack(alignment: .leading, spacing: Spacing.m16) {
              Text(L("Zullen we eerst je mail koppelen?", "Shall we connect your mail first?"))
              VStack(spacing: 0) {
                ForEach(["Gmail", "Outlook", "iCloud Mail"], id: \.self) { d in
                  if d != "Gmail" { Divider().overlay(OnbKleur.lijn) }
                  Button { kies(d) } label: {
                    HStack(spacing: Spacing.m16) {
                      Image(systemName: "envelope").font(.system(size: 18))
                      Text(d).font(.system(size: 17, weight: .semibold))
                      Spacer()
                      Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(OnbKleur.rand)
                    }
                    .padding(.horizontal, Spacing.m16).frame(minHeight: 56).contentShape(.rect)
                  }
                  .buttonStyle(.plain)
                  .disabled(stap >= 2)
                }
              }
              .background(MeloKleur.paar(0xFFFFFF, 0x1C1C1E), in: .rect(cornerRadius: 16))
              .overlay(RoundedRectangle(cornerRadius: 16).stroke(OnbKleur.lijn))
            }, breedte: 560)
            .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
          }
          if stap >= 2 {
            mij(dienst)
            if bezig {
              bel(HStack(spacing: Spacing.s8) {
                ProgressView().controlSize(.small)
                Text(dienst == "Outlook" ? L("Log in bij Microsoft in het venster dat opengaat.", "Sign in to Microsoft in the window that opens.")
                                         : L("Ik vraag Mail op deze Mac om toegang.", "I’m asking Mail on this Mac for access."))
              })
              .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
            } else if !zin.isEmpty {
              bel(Text(zin))
              .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .defaultScrollAnchor(.bottom)
      .opacity(zicht ? 1 : 0).offset(y: zicht || rustig ? 0 : 8)
      HStack(spacing: Spacing.m16) {
        Spacer()
        if stap == 0 { OnbKnop(titel: L("Ik begrijp het", "I understand")) { withAnimation(Beweging.uit(0.35)) { stap = 1 } } }
        if stap == 1 { OnbKnop(titel: L("Later", "Later"), zwart: false, actie: verder) }
        if stap >= 2, !bezig {
          if let instelling { OnbKnop(titel: L("Open instellingen", "Open settings"), zwart: false) { NSWorkspace.shared.open(instelling) } }
          if !gelukt { OnbKnop(titel: L("Andere kiezen", "Choose another"), zwart: false) { opnieuw() } }
          OnbKnop(titel: L("Verder", "Continue"), pijl: true, actie: verder)
        }
      }
      .opacity(zicht ? 1 : 0)
    }
    .frame(width: 720)
    .padding(.top, 80).padding(.bottom, Spacing.xxl48)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    // De tekst pas als de orb geland is (de veer van 0,75 s); zonder reis of met minder beweging meteen.
    .task {
      if naReis, !rustig { try? await Task.sleep(for: .milliseconds(Int(700 * OnbTraag.f))) }
      withAnimation(Beweging.uit(rustig ? 0.2 : 0.35)) { zicht = true }
    }
  }

  /// Echt koppelen (2 dec; tot dan deed dit scherm alsof). Outlook: de Microsoft-login van Koppelingen (KoppelVerbind.echt).
  /// Gmail en iCloud Mail leest de Mac via Mail op deze Mac (MailMac.swift, Google.swift heeft geen Gmail op de Mac): de
  /// schakelaar Mail aan, macOS vraagt toestemming, en Melo kijkt of dat adres in Mail staat.
  private func kies(_ d: String) {
    dienst = d; zin = ""; instelling = nil; gelukt = false; bezig = true
    withAnimation(Beweging.uit(0.35)) { stap = 2 }
    Task { @MainActor in
      guard let u = d == "Outlook" ? await outlook() : await viaMail(d) else { opnieuw(); return }   // afgebroken: terug naar de keuze
      withAnimation(Beweging.uit(0.35)) { zin = u.zin; gelukt = u.gelukt; instelling = u.instelling; bezig = false }
    }
  }

  private func opnieuw() {
    withAnimation(Beweging.uit(0.35)) { stap = 1; bezig = false; zin = ""; instelling = nil; gelukt = false }
  }

  /// Nil: je sloot het venster van Microsoft.
  private func outlook() async -> (zin: String, gelukt: Bool, instelling: URL?)? {
    do {
      try await KoppelVerbind.echt(.dienst(.outlook))
      let a = Sleutelhanger.lees(.microsoft)?.account ?? ""
      return (a.isEmpty ? L("Klaar. Ik lees nu je Outlook-mail.", "Done. I can read your Outlook mail now.")
                        : L("Klaar. Ik lees nu de mail van \(a).", "Done. I can read the mail of \(a) now."), true, nil)
    } catch ConnectorFout.afgebroken {
      return nil
    } catch ConnectorFout.nietGeregistreerd {
      return (L("Outlook koppelen komt in een volgende versie.", "Connecting Outlook is coming in a later version."), false, nil)
    } catch {
      return (L("Koppelen lukte niet. Probeer het nog eens.", "Couldn’t connect. Please try again."), false, nil)
    }
  }

  private func viaMail(_ d: String) async -> (zin: String, gelukt: Bool, instelling: URL?) {
    KoppelSchakel.zet("mail", true)
    let script = """
    tell application "Mail"
      set AppleScript's text item delimiters to " "
      set uit to ""
      repeat with a in accounts
        set uit to uit & ((email addresses of a) as text) & " "
      end repeat
      return uit
    end tell
    """
    let r = await Task.detached { AppleNotities.voer(script) }.value
    if r.geenToestemming {
      return (L("Melo mag Mail nog niet lezen. Zet het aan bij Privacy en beveiliging › Automatisering › Melo › Mail.",
                "Melo isn’t allowed to read Mail yet. Turn it on in Privacy & Security › Automation › Melo › Mail."),
              false, URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"))
    }
    guard let uit = r.uit else {
      return (L("Mail op deze Mac gaf geen antwoord. Probeer het nog eens.", "Mail on this Mac didn’t answer. Please try again."), false, nil)
    }
    if Self.inMail(d, uit) {
      return (L("Klaar. Ik lees je \(d) via Mail op deze Mac.", "Done. I read your \(d) through Mail on this Mac."), true, nil)
    }
    return (L("\(d) staat nog niet in Mail op deze Mac. Voeg het toe bij Internetaccounts, dan lees ik het.",
              "\(d) isn’t in Mail on this Mac yet. Add it in Internet Accounts and I’ll read it."),
            false, URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension"))
  }

  /// Staat er een adres van die dienst tussen de adressen van Mail? Een eigen domein (Google Workspace) herkent dit niet.
  static func inMail(_ d: String, _ adressen: String) -> Bool {
    let a = adressen.lowercased()
    let domeinen = d == "Gmail" ? ["@gmail.", "@googlemail."] : ["@icloud.com", "@me.com", "@mac.com"]
    return domeinen.contains { a.contains($0) }
  }

  private func bel<V: View>(_ v: V, breedte: CGFloat? = nil) -> some View {
    v.font(.system(size: 20)).lineSpacing(4)
      .padding(.horizontal, Spacing.l24).padding(.vertical, Spacing.m16)
      .frame(width: breedte, alignment: .leading)
      .frame(maxWidth: 560, alignment: .leading)
      .background(OnbKleur.bel, in: .rect(cornerRadius: 24))
  }

  private func mij(_ t: String) -> some View {
    HStack {
      Spacer()
      Text(t).font(.system(size: 20)).padding(.horizontal, Spacing.l24).padding(.vertical, Spacing.m16)
        .background(OnbKleur.mij, in: .rect(cornerRadius: 24))
    }
    .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
  }

  private func punt(_ icoon: String, _ kop: String, _ uitleg: String) -> some View {
    HStack(alignment: .top, spacing: Spacing.m16) {
      Image(systemName: icoon).font(.system(size: 20)).frame(width: 22).padding(.top, Spacing.xs4)
      VStack(alignment: .leading, spacing: Spacing.xs4) {
        Text(kop).fontWeight(.semibold)
        Text(uitleg).font(.system(size: 17)).foregroundStyle(OnbKleur.grijs)
      }
    }
  }
}

// MARK: 3 · Koppelen

struct OnbKoppel: View {
  var verder: () -> Void
  @State private var aan: Set<String> = ["mail", "agenda"]
  // 29 nov (canvas Mac 3): grote fototegels zoals op het startscherm, met een witte cirkel die een vinkje krijgt.
  private let tegels: [(id: String, foto: String, kleur: UInt32, titel: String, sub: String)] = [
    ("mail", "KoppelMail", 0xE35549, L("Mail", "Mail"), L("Opruimen en antwoorden", "Tidy up and reply")),
    ("agenda", "KoppelAgenda", 0x5194E2, L("Agenda", "Calendar"), L("Afspraken zien en plannen", "See and plan appointments")),
    ("best", "KoppelBestanden", 0x8978D4, L("Bestanden", "Files"), L("Brieven en pdf's lezen", "Read letters and PDFs")),
    ("noti", "KoppelNotities", 0xE9AF31, L("Notities", "Notes"), L("Lijstjes en ideeën", "Lists and ideas")),
  ]

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.xxl48) {
      VStack(alignment: .leading, spacing: Spacing.m16) {
        Text(L("Wat mag ik gebruiken?", "What may I use?")).font(.system(size: 48, weight: .semibold)).tracking(-1.2)
        Text(L("Kies er één of meer. Je kunt het later altijd aanpassen.", "Pick one or more. You can always change it later."))
          .font(.system(size: 20)).foregroundStyle(OnbKleur.grijs)
      }
      LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.m16), GridItem(.flexible(), spacing: Spacing.m16)], spacing: Spacing.m16) {
        ForEach(tegels, id: \.id) { t in tegel(t) }
      }
      Spacer()
      HStack {
        OnbKnop(titel: L("Later", "Later"), zwart: false, actie: verder)
        Spacer()
        OnbKnop(titel: aan.isEmpty ? L("Verder", "Continue") : (aan.count == 1 ? L("Koppel 1 app", "Connect 1 app") : L("Koppel \(aan.count) apps", "Connect \(aan.count) apps")), pijl: true, actie: verder)
      }
    }
    .frame(width: 880)
    .padding(.top, 128).padding(.bottom, Spacing.xxl48)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func tegel(_ t: (id: String, foto: String, kleur: UInt32, titel: String, sub: String)) -> some View {
    let gekozen = aan.contains(t.id)
    return Button {
      withAnimation(Beweging.snap(0.15)) { if gekozen { aan.remove(t.id) } else { aan.insert(t.id) } }
    } label: {
      ZStack(alignment: .bottomLeading) {
        Color(hex: t.kleur)
        GeometryReader { g in
          Image(t.foto).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height, alignment: .trailing)
        }
        .clipped().accessibilityHidden(true)
        VStack(alignment: .leading, spacing: Spacing.xs4) {
          Text(t.titel).font(.system(size: 24, weight: .semibold)).tracking(-0.3)
          Text(t.sub).font(.system(size: 15)).opacity(0.88)
        }
        .foregroundStyle(.white).frame(maxWidth: 220, alignment: .leading)
        .padding(.leading, Spacing.l24).padding(.bottom, Spacing.l24)
      }
      .frame(height: 176).frame(maxWidth: .infinity)
      .clipShape(.rect(cornerRadius: 20, style: .continuous))
      .overlay(alignment: .topLeading) {
        ZStack {
          Circle().fill(gekozen ? Color.white : Color.primary.opacity(0.12))
          Circle().strokeBorder(MeloKleur.paar(0xFFFFFF, 0x1C1C1E), lineWidth: 2)
          if gekozen { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(OnbKleur.tekst) }
        }
        .frame(width: 28, height: 28).padding(.top, Spacing.m16).padding(.leading, Spacing.l24)
      }
      .contentShape(.rect(cornerRadius: 20))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(t.titel)
    .accessibilityAddTraits(gekozen ? .isSelected : [])
  }
}

// MARK: 4 · Abonnement

struct OnbAbonnement: View {
  /// Het gekozen abonnement voor Betalen (alleen in het geheugen): naam, prijs, "per maand" of "per jaar".
  nonisolated(unsafe) static var gekozen = ("Pro", "€9,99", L("per maand", "per month"))
  /// Over zoveel dagen, als "6 december" (29 nov: de eerste betaling na 7 dagen, de herinnering een dag eerder).
  static func dag(_ n: Int, vanaf: Date = Date()) -> String {
    let d = Calendar.current.date(byAdding: .day, value: n, to: vanaf) ?? vanaf
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("dMMMM")
    return f.string(from: d)
  }
  var verder: () -> Void
  @State private var plan = "pro"
  @State private var jaar = false
  // 29 nov (canvas v101): Kies je abonnement, Maand of Jaar, drie kaarten in het midden en één knop onderaan.
  // De jaarprijzen van Ultra en Family zijn nog een voorstel: alleen in deze testversie.
  private let plannen: [(id: String, naam: String, sub: String, maand: String, jaar: String, perMaand: String, vinken: [String])] = [
    ("pro", "Pro", L("Voor alles wat je elke dag doet.", "For everything you do every day."), "€9,99", "€99,99", "€8,33",
     [L("Mail, agenda en bestanden", "Mail, calendar and files"), L("Melo doet taken voor je", "Melo does tasks for you"), L("Wij kunnen niet lezen wat je vraagt", "We can’t read what you ask")]),
    ("ultra", "Ultra", L("Meer taken en de slimste AI.", "More tasks and the smartest AI."), "€24,99", "€249,99", "€20,83",
     [L("Alles van Pro", "Everything in Pro"), L("Ongeveer 3 keer zoveel taken", "About 3 times as many tasks"), L("De slimste AI voor moeilijke vragen", "The smartest AI for hard questions")]),
    ("family", "Family", L("Private AI voor het hele gezin.", "Private AI for the whole family."), "€49,99", "€499,99", "€41,66",
     [L("Alles van Pro, voor iedereen thuis", "Everything in Pro, for everyone at home"), L("Iedereen een eigen profiel", "Everyone their own profile"), L("Melo Junior voor kinderen", "Melo Junior for kids")]),
  ]
  private var per: String { jaar ? L("per jaar", "per year") : L("per maand", "per month") }
  private var gekozenPlan: (id: String, naam: String, sub: String, maand: String, jaar: String, perMaand: String, vinken: [String]) {
    plannen.first { $0.id == plan } ?? plannen[0]
  }

  var body: some View {
    VStack(spacing: 0) {
      Text(L("Kies je abonnement", "Choose your plan")).font(.system(size: 40, weight: .semibold)).tracking(-0.8).accessibilityAddTraits(.isHeader)
      Text(L("De eerste 7 dagen zijn gratis. Vandaag betaal je niets.", "The first 7 days are free. You pay nothing today."))
        .font(.system(size: 17)).foregroundStyle(OnbKleur.grijs).padding(.top, Spacing.s8)
      // 30 nov: alleen per maand (geen jaarabonnement; de relay kent ook geen jaar meer). De tabs Maand/Jaar zijn weg.
      Color.clear.frame(height: 0)
      HStack(alignment: .top, spacing: Spacing.m16) { ForEach(plannen, id: \.id) { kaart($0) } }.padding(.top, Spacing.xl32)
      Spacer(minLength: 16)
      Button {
        let g = gekozenPlan
        OnbAbonnement.gekozen = (g.naam, jaar ? g.jaar : g.maand, per)
        verder()
      } label: {
        Text(L("Begin 7 dagen gratis", "Start 7 days free")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .frame(width: 320, height: 52)
          .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(OnbKleur.tekst))
          .contentShape(.rect(cornerRadius: 12))
      }
      .buttonStyle(.plain).keyboardShortcut(.defaultAction)
      HStack(spacing: Spacing.l24) {
        Text(L("Voorwaarden", "Terms")); Text("Privacy"); Text(L("Herstel aankoop", "Restore purchase")); Text(L("Eigen AI gebruiken", "Use your own AI"))
      }
      .font(.system(size: 13)).foregroundStyle(OnbKleur.grijs).padding(.top, Spacing.m16)
    }
    .padding(.horizontal, Spacing.xxxl64).padding(.top, Spacing.xxxl64).padding(.bottom, Spacing.xl32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func tab(_ titel: String, extra: String? = nil, aan: Bool, _ kies: @escaping () -> Void) -> some View {
    Button { withAnimation(Beweging.snap(0.15)) { kies() } } label: {
      HStack(spacing: Spacing.s8) {
        Text(titel).font(.system(size: 17, weight: aan ? .semibold : .regular))
        if let extra { Text(extra).font(.system(size: 13, weight: .semibold)).foregroundStyle(OnbKleur.blauw) }
      }
      .frame(width: 200, height: 44)
      .overlay(alignment: .bottom) { Rectangle().fill(aan ? OnbKleur.tekst : .clear).frame(height: 2) }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(aan ? .isSelected : [])
  }

  private func kaart(_ p: (id: String, naam: String, sub: String, maand: String, jaar: String, perMaand: String, vinken: [String])) -> some View {
    let gekozen = plan == p.id
    return VStack(spacing: Spacing.s8) {
      Text(p.naam).font(.system(size: 24, weight: .semibold))
      Text(p.sub).font(.system(size: 15)).foregroundStyle(OnbKleur.grijs)
      HStack(alignment: .firstTextBaseline, spacing: Spacing.s8) {
        Text(jaar ? p.jaar : p.maand).font(.system(size: 40, weight: .semibold)).tracking(-0.5)
        Text(per).font(.system(size: 15)).foregroundStyle(OnbKleur.grijs)
      }
      .padding(.top, Spacing.s8)
      Text(jaar ? L("Dat is \(p.perMaand) per maand", "That’s \(p.perMaand) a month") : " ").font(.system(size: 13)).foregroundStyle(OnbKleur.grijs)
      Rectangle().fill(MeloKleur.paar(0xEDEDF0, 0x38383A)).frame(height: 1).padding(.vertical, Spacing.xs4)
      VStack(alignment: .leading, spacing: Spacing.m16) {
        ForEach(p.vinken, id: \.self) { v in
          HStack(alignment: .top, spacing: Spacing.s8) {
            Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).padding(.top, Spacing.xs4)
            Text(v).font(.system(size: 15))
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.horizontal, Spacing.xl32).padding(.vertical, Spacing.xl32)
    .frame(maxWidth: .infinity)
    .background(MeloKleur.paar(0xFFFFFF, 0x1C1C1E), in: .rect(cornerRadius: 16))
    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(gekozen ? OnbKleur.tekst : OnbKleur.lijn, lineWidth: gekozen ? 2 : 1))
    .contentShape(.rect(cornerRadius: 16))
    .onTapGesture { withAnimation(Beweging.snap(0.15)) { plan = p.id } }
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(gekozen ? [.isButton, .isSelected] : .isButton)
  }
}

// MARK: 5 · Betalen

struct OnbBetalen: View {
  var klaar: () -> Void
  /// Na Family: Zet je gezin klaar (canvas v114).
  var gezin: (() -> Void)? = nil
  @State private var methode = ""
  @State private var betaald = false
  @State private var proZicht = false
  @State private var kaart = ""
  @State private var geldig = ""
  @State private var cvc = ""
  @State private var postcode = ""
  @State private var mail = ""
  @State private var land = "Nederland"
  @Environment(\.accessibilityReduceMotion) private var rustig
  private let landen = ["Nederland", "België", "Duitsland", "Frankrijk", "Luxemburg", "Oostenrijk", "Spanje", "Italië", "Portugal",
                        "Ierland", "Denemarken", "Zweden", "Noorwegen", "Finland", "Polen", "Zwitserland", "Verenigd Koninkrijk",
                        "Verenigde Staten", "Canada", "Australië"]

  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .topLeading) {
        betaalKant
          .frame(width: g.size.width / 2, height: g.size.height)
          .offset(x: g.size.width / 2)
        // 29 nov ("dit miss weg en gwn die andere houden"): dezelfde foto als bij Abonnement, geen film.
        // Canvas v163: de betaalfoto (munten, briefje, pas, telefoon en een slot op blauw), gevuld en in het midden.
        Color(red: 0x4A / 255, green: 0x92 / 255, blue: 0xDA / 255)
          .overlay { StrakFotoVoorraad.beeld("BetaalFoto").resizable().scaledToFill() }
          .clipped()
          .frame(width: g.size.width / 2, height: g.size.height)
        // Canvas v157: na betalen vervaagt een wit scherm over de betaalpagina, zoals "Je AI is verbonden".
        if betaald {
          let plan = OnbAbonnement.gekozen.0
          StrakKlaar(kop: L("Je bent \(plan).", "You’re \(plan)."), regel: L("Je gratis week is begonnen.", "Your free week has started."),
                     klein: L("Testversie: er is niets afgeschreven.", "Test version: nothing was charged."),
                     knop: plan == "Family" && gezin != nil ? L("Zet je gezin klaar", "Set up your family") : L("Naar \(MeloNaamKeuze.naam)", "Go to \(MeloNaamKeuze.naam)"),
                     mac: true, kopMaat: 48) { if plan == "Family", let gezin { gezin() } else { klaar() } }
            .frame(width: g.size.width, height: g.size.height)
            .background(MeloKleur.paar(0xFFFFFF, 0x000000))
            .transition(.opacity)
        }
      }
    }
    .ignoresSafeArea()
    .onAppear {
      // -onbBetaal (proef): na 2 s vanzelf op Begin 7 dagen gratis, om de overgang te bekijken.
      if UserDefaults.standard.bool(forKey: "onbBetaal") { Task { try? await Task.sleep(for: .seconds(2)); betaal() } }
    }
  }

  // Canvas v153-v156 ("op mac sws buiten de appstore gwn op de site"): Kies hoe je betaalt, met Apple Pay, PayPal en
  // Kaart. Alles via Stripe: de kaartgegevens gaan rechtstreeks naar Stripe (Payment Element of het Apple Pay-blad), nooit
  // door Melo, de logs of onze server. Daarom hier geen eigen kaartvelden. TESTVERSIE: er wordt niets afgeschreven.
  private var betaalKant: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      Text(L("Kies hoe je betaalt", "Choose how to pay")).font(.system(size: 40, weight: .semibold)).tracking(-1)
      Text(L("\(OnbAbonnement.gekozen.0). 7 dagen gratis, daarna \(OnbAbonnement.gekozen.1) per maand.", "\(OnbAbonnement.gekozen.0). 7 days free, then \(OnbAbonnement.gekozen.1) a month."))
        .font(.system(size: 17)).foregroundStyle(OnbKleur.grijs).padding(.top, -6)
      VStack(spacing: 0) {
        betaalRij("apple", L("Apple Pay", "Apple Pay")) { Image(systemName: "apple.logo").font(.system(size: 17)) }
        Divider().overlay(OnbKleur.lijn)
        betaalRij("paypal", "PayPal") { merk("PayPal", 0x003087) }
        Divider().overlay(OnbKleur.lijn)
        betaalRij("kaart", L("Kaart", "Card")) { HStack(spacing: Spacing.xs4) { merk("VISA", 0x1A1F71); merk("MC", 0xEB001B); merk("AMEX", 0x2E77BC) } }
        if methode == "kaart" {
          Divider().overlay(OnbKleur.lijn)
          // Hier komt het kaartformulier van Stripe (Payment Element); Melo ziet het kaartnummer nooit.
          VStack(spacing: Spacing.s8) {
            Image(systemName: "creditcard").font(.system(size: 20)).foregroundStyle(OnbKleur.grijs)
            Text(L("Testversie: hier komt het kaartformulier van Stripe.", "Test version: Stripe’s card form goes here.")).font(.system(size: 13)).foregroundStyle(OnbKleur.grijs)
          }
          .frame(maxWidth: .infinity).frame(height: 120).background(OnbKleur.knopLicht)
          .transition(.opacity)
        }
      }
      .background(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)).clipShape(.rect(cornerRadius: 12))
      .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(OnbKleur.lijn))
      HStack(spacing: Spacing.s8) {
        Image(systemName: "lock").font(.system(size: 13))
        Text(L("Je betaalt veilig via Stripe. Melo ziet je kaartnummer niet.", "You pay securely through Stripe. Melo never sees your card number."))
      }
      .font(.system(size: 13)).foregroundStyle(OnbKleur.grijs)
      Spacer(minLength: 0)
      betaalKnop
      Text(L("Testversie: er wordt niets afgeschreven.", "Test version: nothing is charged.")).font(.system(size: 12)).foregroundStyle(OnbKleur.lichtgrijs).frame(maxWidth: .infinity)
    }
    .padding(.top, 80).padding(.horizontal, 80).padding(.bottom, Spacing.xxl48)
    .background(MeloKleur.paar(0xFFFFFF, 0x1C1C1E))
  }

  @ViewBuilder private var betaalKnop: some View {
    let titel = methode == "apple" ? L("Betaal met Apple Pay", "Pay with Apple Pay") : methode == "paypal" ? L("Betaal met PayPal", "Pay with PayPal") : L("Begin 7 dagen gratis", "Start 7 days free")
    Button { betaal() } label: {
      HStack(spacing: Spacing.s8) {
        if methode == "apple" { Image(systemName: "apple.logo") }
        Text(titel)
      }
      .font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
      .frame(maxWidth: .infinity).frame(height: 52)
      .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(OnbKleur.tekst.opacity(methode.isEmpty ? 0.3 : 1)))
      .contentShape(.rect(cornerRadius: 12))
    }
    .buttonStyle(.plain).disabled(methode.isEmpty).keyboardShortcut(.defaultAction)
  }

  private func betaalRij<Merk: View>(_ id: String, _ titel: String, @ViewBuilder merk: () -> Merk) -> some View {
    Button { withAnimation(Beweging.uit(0.25)) { methode = id } } label: {
      HStack(spacing: Spacing.m16) {
        Image(systemName: methode == id ? "largecircle.fill.circle" : "circle").font(.system(size: 18)).foregroundStyle(methode == id ? OnbKleur.tekst : OnbKleur.lichtgrijs)
        Text(titel).font(.system(size: 17))
        Spacer()
        merk()
      }
      .padding(.horizontal, Spacing.m16).frame(height: 52).contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(methode == id ? [.isButton, .isSelected] : .isButton)
  }

  private func merk(_ t: String, _ kleur: UInt32) -> some View {
    Text(t).font(.system(size: 10, weight: .heavy)).foregroundStyle(.white).padding(.horizontal, Spacing.s8).frame(height: 20)
      .background(RoundedRectangle(cornerRadius: 4).fill(Color(red: Double((kleur >> 16) & 0xFF) / 255, green: Double((kleur >> 8) & 0xFF) / 255, blue: Double(kleur & 0xFF) / 255)))
      .accessibilityHidden(true)
  }

  private var tijdlijn: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: Spacing.m16) {
        VStack(spacing: Spacing.xs4) { Circle().fill(OnbKleur.tekst).frame(width: 12, height: 12); Rectangle().fill(OnbKleur.lijn).frame(width: 2) }.padding(.top, Spacing.xs4)
        regel(L("Vandaag", "Today"), L("7 dagen gratis \(OnbAbonnement.gekozen.0)", "7 days of \(OnbAbonnement.gekozen.0) free"), "€0,00").padding(.bottom, Spacing.m16)
      }
      .fixedSize(horizontal: false, vertical: true)
      HStack(alignment: .top, spacing: Spacing.m16) {
        Circle().strokeBorder(OnbKleur.tekst, lineWidth: 2).frame(width: 12, height: 12).padding(.top, Spacing.xs4)
        regel(OnbAbonnement.dag(7), L("Daarna elke maand", "Then every month"), OnbAbonnement.gekozen.1)
      }
      Divider().overlay(OnbKleur.lijn).padding(.top, Spacing.m16).padding(.bottom, Spacing.m16)
      HStack(spacing: Spacing.s8) {
        Image(systemName: "bell").font(.system(size: 13))
        Text(L("Op \(OnbAbonnement.dag(6)) krijg je een herinnering.", "You’ll get a reminder on \(OnbAbonnement.dag(6))."))
      }
      .font(.system(size: 13)).foregroundStyle(OnbKleur.grijs)
    }
    .padding(.horizontal, Spacing.l24).padding(.vertical, Spacing.m16)
    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(OnbKleur.lijn))
  }

  private func regel(_ kop: String, _ sub: String, _ bedrag: String) -> some View {
    HStack(alignment: .top) {
      VStack(alignment: .leading, spacing: 0) {
        Text(kop).font(.system(size: 15, weight: .semibold))
        Text(sub).font(.system(size: 13)).foregroundStyle(OnbKleur.grijs)
      }
      Spacer()
      Text(bedrag).font(.system(size: 15, weight: .semibold))
    }
  }

  private func methodeKnop(_ id: String, _ titel: String) -> some View {
    let gekozen = methode == id
    return Button { withAnimation(Beweging.snap(0.2)) { methode = id } } label: {
      HStack(spacing: Spacing.m16) {
        Circle().strokeBorder(gekozen ? OnbKleur.tekst : OnbKleur.rand, lineWidth: gekozen ? 6 : 2).frame(width: 20, height: 20)
        Text(titel).font(.system(size: 17, weight: .semibold))
        Spacer()
      }
      .padding(.horizontal, Spacing.m16).frame(maxWidth: .infinity, minHeight: 56)
      .background(MeloKleur.paar(0xFFFFFF, 0x1C1C1E), in: .rect(cornerRadius: 12))
      .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(gekozen ? OnbKleur.tekst : OnbKleur.lijn, lineWidth: gekozen ? 2 : 1))
      .contentShape(.rect(cornerRadius: 12))
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(gekozen ? .isSelected : [])
  }

  private func veld(_ titel: String, _ tekst: Binding<String>) -> some View {
    TextField(titel, text: tekst)
      .textFieldStyle(.plain).font(.system(size: 17))
      .padding(.horizontal, Spacing.m16).frame(maxWidth: .infinity, minHeight: 48)
  }

  private var proKaart: some View {
    VStack(spacing: Spacing.l24) {
      Image(systemName: "checkmark").font(.system(size: 30, weight: .bold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
        .frame(width: 72, height: 72).background(OnbKleur.tekst, in: .circle)
      VStack(spacing: Spacing.s8) {
        Text(L("Je gratis week is begonnen.", "Your free week has started.")).font(.system(size: 44, weight: .semibold)).tracking(-1.1)
        Text(L("Testversie: er is niets afgeschreven.", "Test version: nothing was charged.")).font(.system(size: 17)).foregroundStyle(OnbKleur.grijs)
      }
      if OnbAbonnement.gekozen.0 == "Family", let gezin {
        OnbKnop(titel: L("Zet je gezin klaar", "Set up your family"), pijl: true) { gezin() }.frame(minWidth: 240)
      } else {
        OnbKnop(titel: L("Verder", "Continue"), pijl: true) { klaar() }.frame(minWidth: 240)
      }
    }
    .padding(.top, Spacing.xxl48).padding(.horizontal, Spacing.xxxl64).padding(.bottom, Spacing.xxl48)
    .background(MeloKleur.paar(0xFFFFFF, 0x1C1C1E))
    .shadow(color: .black.opacity(0.18), radius: 32, y: 24)
  }

  private func betaal() {
    // Proef: er wordt niets betaald, opgeslagen of verstuurd. De velden blijven alleen in dit scherm.
    guard !betaald else { return }
    withAnimation(Beweging.uit(0.35)) { betaald = true }
  }
}

// MARK: 0 · Intro (canvas Mac 0, 29 nov): film over het hele venster, de kameleon met Melo, Inloggen en Account maken.
// In de testversie gaan beide knoppen naar het welkom: er zijn nog geen accounts.

struct OnbIntro: View {
  var verder: () -> Void
  /// Canvas v148: Inloggen gaat naar Welkom terug, zonder de film.
  var inloggen: () -> Void = {}
  @State private var zicht = false
  @State private var weg = false
  @State private var morph = false
  @State private var eind = false
  @State private var land = false
  @State private var film = OnbSpeler(naam: "kamelo-naar-melo.mp4", herhaal: false)
  @Environment(\.accessibilityReduceMotion) private var rustig
  // 29 nov (canvas v99-v106): wit, de blauwe kameleon van Kamelo en Melo in gewone letters. Na Inloggen of Account maken
  // vervagen knoppen en tekst (0,3 s); dan speelt kamelo-naar-melo (de kameleon wordt de orb, 2,9 s) en schuift die film naar
  // de plek van de orb op Welkom (midden min 80, 160 punten, in een kader van 212). Met minder beweging meteen naar Welkom.
  private let logoMidden: CGFloat = 298
  var body: some View {
    // Welkom staat binnen de veilige ruimte (onder de titelbalk), de Intro over het hele venster. Het doel van de film rekent
    // die titelbalk mee (2 dec: anders stond de film hoger dan de orb van Welkom, met een sprong bij de wissel).
    GeometryReader { buiten in
    let boven = buiten.safeAreaInsets.top
    GeometryReader { g in
      let start = CGRect(x: g.size.width / 2 - 69.75, y: logoMidden - 69.75, width: 139.5, height: 139.5)
      let doel = CGRect(x: g.size.width / 2 - 106, y: boven + buiten.size.height / 2 - 80 - 106, width: 212, height: 212)
      let r = eind ? doel : start
      ZStack {
        MeloKleur.paar(0xFFFFFF, 0x000000)
        VStack(spacing: Spacing.l24) {
          Group {
            if let p = OnbBeeld.plaatje("kameleon.png") { Image(nsImage: p).resizable().scaledToFit() } else { OnbOrb(grootte: 96) }
          }
          .frame(width: 96, height: 96).accessibilityLabel("Kamelo")
          Text(verbatim: "Melo").font(.system(size: 40, weight: .semibold)).tracking(-0.5).foregroundStyle(OnbKleur.tekst)
        }
        .position(x: g.size.width / 2, y: logoMidden + 32)
        .opacity(zicht && !weg ? 1 : 0).offset(y: zicht ? 0 : 10)
        VStack(spacing: Spacing.l24) {
          HStack(spacing: Spacing.m16) {
            knop(L("Inloggen", "Log in"), zwart: false, actie: { withAnimation(Beweging.uit(0.3)) { weg = true }; Task { try? await Task.sleep(for: .milliseconds(300)); inloggen() } })
            knop(L("Account maken", "Create account"), zwart: true)
          }
          Text(LocalizedStringKey(L("Als je verdergaat, ga je akkoord met de [voorwaarden](https://kamelo.eu/terms) en het [privacybeleid](https://kamelo.eu/privacy).",
                                    "By continuing, you agree to the [terms](https://kamelo.eu/terms) and the [privacy policy](https://kamelo.eu/privacy).")))
            .tint(OnbKleur.tekst)
            .font(.system(size: 13)).foregroundStyle(MeloKleur.paar(0x86868B, 0x98989D)).multilineTextAlignment(.center)
        }
        .frame(width: 480)
        .position(x: g.size.width / 2, y: g.size.height - 48 - 46)
        .opacity(zicht && !weg ? 1 : 0).offset(y: zicht ? 0 : 10)
        // De film staat er vanaf het begin onzichtbaar op de plek van het logo, zodat het eerste beeld klaar is (geen knip).
        OnbVideo(speler: film.speler)
          .frame(width: r.width, height: r.height)
          .position(x: r.midX, y: r.midY)
          .opacity(morph ? 1 : 0)
          .allowsHitTesting(false).accessibilityHidden(true)
        // Aan het eind: de plek van de orb in de film. In het laatste beeld is de bol 0,589 van het kader (212 → 125 punten),
        // in orb.png 0,781 (160 → 125). MacOnboarding tekent de echte orb hier, precies over de bol in de film.
        if land { OnbOrbPlek(maat: 160).position(x: doel.midX, y: doel.midY) }
      }
    }
    .ignoresSafeArea()
    }
    .onAppear { film.klaarzetten(); withAnimation(rustig ? nil : Beweging.uit(0.6).delay(0.2)) { zicht = true } }
    .onDisappear { film.stop() }
#if DEBUG
    // -introProef: na 2 s zelf op Account maken, om de overgang naar Welkom op te nemen (alleen de testbouw).
    .task {
      guard CommandLine.arguments.contains("-introProef") else { return }
      try? await Task.sleep(for: .seconds(2)); ga()
      // Elke 40 ms een plaatje van het eigen venster (geen schermopname), naar MELO_ORB_MAP; de film zelf staat er niet op.
      guard let map = ProcessInfo.processInfo.environment["MELO_ORB_MAP"] else { return }
      try? await Task.sleep(for: .milliseconds(2500))
      for i in 0..<45 {
        try? await Task.sleep(for: .milliseconds(40))
        guard let v = NSApp.windows.first(where: { $0.isVisible })?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: map).appendingPathComponent(String(format: "i%03d.png", i)))
      }
      NSApp.terminate(nil)
    }
#endif
  }
  private func ga() {
    guard !weg else { return }
    withAnimation(Beweging.uit(0.3)) { weg = true }
    // Met minder beweging vervagen in plaats van de film, nooit een harde overgang (29 nov: "nu is het een harde cut").
    if rustig { Task { try? await Task.sleep(for: .milliseconds(300)); verder() }; return }
    morph = true
    film.speel(vanafBegin: true)
    Task {
      try? await Task.sleep(for: .milliseconds(60))
      withAnimation(Beweging.kromme(0.65, 0, 0.35, 1, 2.6)) { eind = true }
      try? await Task.sleep(for: .milliseconds(2840))
      land = true
      // Eerst de orb over de film laten opkomen (0,45 s), dan pas Welkom.
      try? await Task.sleep(for: .milliseconds(500))
      verder()
    }
  }
  private func knop(_ titel: String, zwart: Bool, actie: (() -> Void)? = nil) -> some View {
    Button(action: actie ?? ga) {
      Text(titel).font(.system(size: 17, weight: .semibold)).foregroundStyle(zwart ? MeloKleur.paar(0xFFFFFF, 0x1D1D1F) : OnbKleur.tekst)
        .frame(maxWidth: .infinity).frame(height: 52)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(zwart ? OnbKleur.tekst : OnbKleur.knopLicht))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(zwart ? OnbKleur.tekst : OnbKleur.lijn))
        .contentShape(.rect(cornerRadius: 12))
    }
    .buttonStyle(.plain)
  }
}

/// Een speler voor één film uit de map Onboarding, zonder knoppen, geluid uit.
@MainActor final class OnbSpeler {
  let speler: AVQueuePlayer
  private var lus: AVPlayerLooper?
  init(naam: String, herhaal: Bool) {
    speler = AVQueuePlayer()
    speler.isMuted = true
    speler.actionAtItemEnd = herhaal ? .advance : .pause
    guard let url = OnbBeeld.film(naam) else { return }
    let item = AVPlayerItem(url: url)
    if herhaal { lus = AVPlayerLooper(player: speler, templateItem: item) } else { speler.insert(item, after: nil) }
  }
  func klaarzetten() { speler.pause(); speler.seek(to: .zero) }
  func speel(vanafBegin: Bool = false) {
    if vanafBegin { speler.seek(to: .zero) }
    if !Beweging.rustig || vanafBegin { speler.play() }
  }
  func stop() { speler.pause() }
}

struct OnbVideo: NSViewRepresentable {
  var speler: AVPlayer
  func makeNSView(context: Context) -> VideoView { let v = VideoView(); v.laag.player = speler; return v }
  func updateNSView(_ v: VideoView, context: Context) { v.laag.player = speler }
  /// De AVPlayerLayer is de laag van de view zelf, met masksToBounds: een losse sublaag tekende buiten het kader.
  final class VideoView: NSView {
    let laag = AVPlayerLayer()
    override init(frame: NSRect) {
      super.init(frame: frame)
      laag.videoGravity = .resizeAspectFill
      laag.masksToBounds = true
      layer = laag
      wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override func makeBackingLayer() -> CALayer { laag }
  }
}

// Strakker op de iPhone (29 nov 2026, canvas "Melo strakker", borden 1 Welkom, 2 Kennismaken, 5 Abonnement en 6 Start;
// De maker: "zet dit live dat ik het kan uittesten"). Gelijk met MacOnboarding.swift en StartTegels.swift op de Mac.
// Alleen met -welkom (Debug) vervangt dit de eerste start; zonder -welkom blijft EersteStart zoals hij was.
// Testversie: er wordt niets gekocht en niets bewaard behalve de naam die je Melo gaf (in de proef niet). Mail koppelen op
// Kennismaken is wel echt (2 dec, StrakKennis.kies).
import SwiftUI
import AVFoundation

enum StrakKleur {
  static let inkt = MeloKleur.paar(0x1D1D1F, 0xF5F5F7)
  static let grijs = MeloKleur.paar(0x6E6E73, 0xA1A1A6)
  static let zacht = MeloKleur.paar(0x8E8E93, 0x8E8E93)
  static let lijn = MeloKleur.paar(0xE5E5EA, 0x38383A)
  static let dun = MeloKleur.paar(0xEDEDF0, 0x38383A)
  static let bel = MeloKleur.paar(0xF0F0F2, 0x2C2C2E)
  static let mij = MeloKleur.paar(0xDCEBFF, 0x1E3A5F)
  static let licht = MeloKleur.paar(0xF5F5F7, 0x1C1C1E)
  static let leeg = MeloKleur.paar(0xC7C7CC, 0x636366)
}

enum StrakOpslag {
  static let naamSleutel = "strakker.meloNaam"
  nonisolated(unsafe) static var proefNaam = ""
  /// De proef (-welkom) bestaat alleen in Debug; daar wordt niets echt bewaard.
  static var proef: Bool {
#if DEBUG
    EersteStartOpslag.welkomProef
#else
    false
#endif
  }
  /// Klaar met de nieuwe eerste start: de vlaggen zoals bij EersteStart, behalve in de proef.
  @MainActor static func klaar() {
    guard !proef else { return }
    EersteStartOpslag.afronden()
    UserDefaults.standard.set(true, forKey: "strakker.getoond.v163")
  }
  static var nogTonen: Bool { !UserDefaults.standard.bool(forKey: "strakker.getoond.v163") }
  static var meloNaam: String {
    get { proef ? proefNaam : (UserDefaults.standard.string(forKey: naamSleutel) ?? "") }
    set { if proef { proefNaam = newValue } else { UserDefaults.standard.set(newValue, forKey: naamSleutel) }; NotificationCenter.default.post(name: .meloNaamVeranderd, object: nil) }
  }
  /// Altijd met een hoofdletter (canvas v132): "sam" wordt "Sam".
  static var naam: String { meloNaam.isEmpty ? "Melo" : meloNaam.prefix(1).uppercased() + meloNaam.dropFirst() }
}

/// De zwarte en de lichte ronde knop, en het lichte keuzeknopje (chip) van het canvas.
private struct StrakKnop: View {
  let titel: String
  var zwart = true
  var hoog: CGFloat = 48
  var breed = true
  let actie: () -> Void
  var body: some View {
    Button(action: actie) {
      Text(titel).font(.system(size: 17, weight: .semibold))
        .foregroundStyle(zwart ? MeloKleur.paar(0xFFFFFF, 0x1D1D1F) : StrakKleur.inkt)
        .padding(.horizontal, Spacing.l24).frame(height: hoog).frame(maxWidth: breed ? .infinity : nil)
        .background(Capsule().fill(zwart ? StrakKleur.inkt : StrakKleur.licht))
        .contentShape(Capsule())
    }
    .buttonStyle(.plain)
  }
}

private struct StrakChip: View {
  let titel: String
  var zwart = false
  let actie: () -> Void
  var body: some View {
    Button(action: actie) {
      Text(titel).font(.system(size: 15, weight: .semibold)).foregroundStyle(zwart ? MeloKleur.paar(0xFFFFFF, 0x1D1D1F) : StrakKleur.inkt)
        .padding(.horizontal, Spacing.l24).frame(height: 44).background(Capsule().fill(zwart ? StrakKleur.inkt : StrakKleur.licht)).contentShape(Capsule())
    }
    .buttonStyle(.plain)
  }
}

// MARK: - De eerste start

struct StrakkerStart: View {
  enum Stap { case intro, inloggen, welkom, kennis, koppel, foto, ai, lokaal, verbonden, plan, abonnement, pro, gezin, wie, info }
  @State private var planKeus = 0
  @State private var dienst = ""
  @State private var gekocht = ("Pro", "", "")
  var klaar: () -> Void
  @State private var stap: Stap = .intro
  @State private var orbPlek: CGRect?
  /// Family gekozen: het gezin komt vóór betalen (canvas v173).
  @State private var gezinEerst = false
  /// Na Kies je plan (2 dec): wat het scherm "Je bent Pro" echt zegt, en een melding als kopen niet lukte.
  @State private var klaarTekst: (kop: String, regel: String, klein: String?)?
  @State private var betaalMelding: String?
  @State private var betaalt = false
  @State private var terugLijst: [Stap] = []
  @State private var vanIntro = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  var body: some View {
    ZStack {
      MeloKleur.paar(0xFFFFFF, 0x000000).ignoresSafeArea()
      switch stap {
      // Intro en Welkom zijn één beweging (29 nov): geen kruisvervaging, de orb van Welkom staat precies waar de film eindigt.
      // 2 dec ("hij doet nogsteeds een scherm cut"): aan het eind van de film zegt de Intro waar de orb in de film staat
      // (StrakOrbPlek). De ene orb hieronder komt daar zacht op, over de stilstaande film heen, en neemt het over: op Welkom
      // veert diezelfde orb naar zijn plek. Er wisselt nooit een beeld in één keer.
      case .intro: StrakIntro(verder: { terugLijst.append(.intro); vanIntro = true; withAnimation(Beweging.inUit(0.3)) { stap = .welkom } }, inloggen: { naar(.inloggen) })
        .transition(.asymmetric(insertion: .identity, removal: .opacity))
      case .inloggen: StrakInloggen(klaar: { klaar() }, nieuw: { naar(.welkom) }).transition(.opacity)
      // Alleen vanuit de Intro zonder overgang (de film eindigt op de orb); terug naar Welkom vervaagt gewoon (30 nov).
      case .welkom: StrakWelkom { naar(.kennis) }.transition(vanIntro ? .asymmetric(insertion: .identity, removal: .opacity) : pagina)
      case .kennis: StrakKennis { naar(.koppel) }.transition(minderBeweging ? .opacity : .asymmetric(insertion: .identity, removal: .opacity))
      case .koppel: StrakKoppel { naar(.foto) }.transition(pagina)
      // Kies je foto (canvas v123), na Koppelen.
      case .foto: StrakKiesJeFoto { naar(.ai) }.transition(pagina)
      // 29 nov (canvas v107): Jouw AI, dan Abonnement zoals Notion. Met een eigen AI geen abonnement.
      case .ai: StrakAIKeuze(naam: StrakOpslag.naam, proef: StrakOpslag.proef) { lokaal in naar(lokaal ? .lokaal : .abonnement) }.transition(StrakScherven.gedeeld.actief ? .identity : pagina)
      // Je eigen AI koppelen (canvas v109): Ollama, LM Studio of een ander adres, dan meteen naar Start.
      case .lokaal: StrakLokaal(naam: StrakOpslag.naam, proef: StrakOpslag.proef, verbonden: { d in dienst = d; naar(.verbonden) }) { klaar() }.transition(pagina)
      case .verbonden: StrakKlaar(kop: L("Je AI is verbonden.", "Your AI is connected."), regel: L("\(StrakOpslag.naam) denkt nu na met \(dienst).", "\(StrakOpslag.naam) now thinks with \(dienst)."),
                                  knop: gekocht.0 == "Family" && !gezinEerst ? L("Zet je gezin klaar", "Set up your family") : L("Naar \(StrakOpslag.naam)", "Go to \(StrakOpslag.naam)")) {
        if gekocht.0 == "Family" && !gezinEerst { naar(.gezin) } else { klaar() }
      }.transition(pagina)
      // Family (canvas v114): wie hoort erbij, en daarna hoe Wie ben jij? eruitziet op een gedeelde iPad.
      case .gezin: StrakGezin(jouwNaam: "") { if StrakGezinStand.leden.count > 1 { naar(.wie) } else if gezinEerst { naarPro() } else { klaar() } }.transition(pagina)
      case .wie: StrakWieBenJij(leden: StrakGezinStand.leden) { if gezinEerst { naarPro() } else { klaar() } }.transition(pagina)
      // 29 nov (canvas v108): Kies je plan met drie tegels, dan Abonnement met dat plan al gekozen.
      case .plan: StrakPlanTegels { i in planKeus = i; naar(.abonnement) }.transition(pagina)
      // Na Begin 7 dagen gratis: in de echte app het aankoopblad van Apple (StoreKit), in deze testversie niets (canvas v113).
      // Canvas v173: één tik op een tegel. Pro en Ultra meteen naar betalen; Family eerst wie erbij hoort, betalen daarna.
      // Canvas v177: na een tik eerst wat je krijgt, dan Ga verder.
      case .abonnement: StrakPlanKeuze(begin: planKeus, sluit: klaar, gezin: { naam, prijs, per in kies(naam, prijs, per); naar(.info) }) { naam, prijs, per in
        kies(naam, prijs, per); naar(.info)
      }.transition(StrakScherven.gedeeld.actief ? .identity : pagina)
      case .info: StrakPlanInfo(plan: gekocht.0, prijs: gekocht.1) {
        if gekocht.0 == "Family" { gezinEerst = true; naar(.gezin) } else { naarPro() }
      }.transition(pagina)
      // Canvas v157: zoals "Je AI is verbonden"; bij Family meteen Zet je gezin klaar.
      // 2 dec: de tekst komt uit wat er echt gebeurde (naarPro): gekocht, de TestFlight-proef, of waarom nog niet.
      case .pro: StrakKlaar(kop: klaarTekst?.kop ?? L("Je bent \(gekocht.0).", "You’re \(gekocht.0)."), regel: klaarTekst?.regel ?? L("Je gratis week is begonnen.", "Your free week has started."),
                            klein: klaarTekst.map { $0.klein } ?? (StrakGratis.mag ? StrakGratis.waarom : nil),
                            knop: gekocht.0 == "Family" ? L("Zet je gezin klaar", "Set up your family") : L("Naar \(StrakOpslag.naam)", "Go to \(StrakOpslag.naam)")) {
        if gekocht.0 == "Family" { naar(.gezin) } else { klaar() }
      }.transition(pagina)
      }
    }
    // Eén orb boven Welkom en Kennismaken (29 nov: "de orb moet precies eindigen op waar scherm 2 begint"): elk scherm
    // zegt waar hij hoort (StrakOrbPlek), deze ene orb veert daarheen. Tussen twee schermen blijft hij waar hij was.
    .onPreferenceChange(StrakOrbPlekSleutel.self) { r in
      guard let r, r.width > 0 else { return }
      // De eerste keer (aan het eind van de film) komt de orb zacht op, over de stilstaande film heen.
      if orbPlek == nil { withAnimation(Beweging.inUit(minderBeweging ? 0.3 : 0.45)) { orbPlek = r } } else if minderBeweging { orbPlek = r } else { withAnimation(Beweging.veer(0.75, 0.12)) { orbPlek = r } }
    }
    .overlay(alignment: .topLeading) {
      if let r = orbPlek, stap == .intro || stap == .welkom || stap == .kennis {
        // 2 dec ("op telefoon gebruikt ie voor scherm 2 een geheel andere bol"): hetzelfde plaatje als het laatste beeld
        // van de film (OnbOrb, gelijk aan orb.png op de Mac), niet de getekende MeloOrb. Op 96 punten is de bol 75 punten,
        // net als in de film op 127 punten.
        StrakOnbOrb()
          .frame(width: r.width, height: r.height)
          .offset(x: r.minX, y: r.minY)
          .allowsHitTesting(false).accessibilityHidden(true)
          .transition(.opacity)
      }
    }
    // Kopen lukte niet of wacht op goedkeuring (2 dec): één zin onderaan, je blijft op het plan.
    .overlay(alignment: .bottom) {
      if let m = betaalMelding, stap == .info || stap == .gezin || stap == .wie {
        Text(m).font(.system(size: 13)).foregroundStyle(StrakKleur.inkt).multilineTextAlignment(.center)
          .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.s8)
          .background(Capsule().fill(Color.white.opacity(0.95)))
          .padding(.horizontal, 64).padding(.bottom, Spacing.l24)
          .transition(.opacity).accessibilityAddTraits(.updatesFrequently)
      }
    }
    // Canvas v180: de stukken van de wolktegel over beide schermen heen.
    .overlay { StrakSchervenLaag() }
    .background(GeometryReader { g in Color.clear.onAppear { StrakScherven.gedeeld.maat = g.size }.onChange(of: g.size) { _, m in StrakScherven.gedeeld.maat = m } })
    .coordinateSpace(name: StrakScherven.ruimte)
    .coordinateSpace(name: "strak")
    // De ronde terugknop linksonder (canvas v177/v178), op elk scherm behalve het eerste.
    .overlay(alignment: .bottomLeading) {
      if !terugLijst.isEmpty, stap != .intro {
        StrakTerugKnop { terug() }.padding(.leading, Spacing.m16).padding(.bottom, Spacing.m16).transition(.opacity)
      }
    }
    .foregroundStyle(StrakKleur.inkt)
    .environment(\.colorScheme, .light)
  }

  // Elk scherm komt zacht op en schuift 10 punten omhoog in 0,45 s (canvas v109; 29 nov: "alle overgangen van schermen
  // moeten trouwens heel smooth zijn"). Welkom niet: dat loopt door uit de film van de Intro. Met minder beweging alleen vervagen.
  private var pagina: AnyTransition {
    minderBeweging ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .opacity)
  }
  private func kies(_ naam: String, _ prijs: String, _ per: String) {
    gekocht = (naam, prijs, per)
    if !StrakOpslag.proef { UserDefaults.standard.set(naam.lowercased(), forKey: "melo.plan"); UserDefaults.standard.set(per, forKey: "melo.duur") }
  }
  private func terug() {
    guard let vorige = terugLijst.popLast() else { return }
    if vorige == .abonnement || vorige == .info { gezinEerst = false }
    vanIntro = false
    // Terug naar de Intro: de orb weg, die komt pas weer aan het eind van de film.
    if vorige == .intro { orbPlek = nil }
    withAnimation(minderBeweging ? Beweging.inUit(0.3) : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.45)) { stap = vorige }
  }
  /// Naar "Je bent Pro" pas als het zo is (2 dec; een tester kreeg "Your free week has started" en bij de eerste vraag "this device
  /// doesn't have Pro yet"). App Store: het aankoopblad van Apple voor het gekozen plan, dan het bewijs van de relay
  /// (KluisToegang.koop). TestFlight en de testbouw (StrakGratis): de TestFlight-proef bij de relay, en het scherm zegt hoe die staat.
  private func naarPro() {
    guard !betaalt else { return }
    betaalt = true; betaalMelding = nil
    Task { @MainActor in
      defer { betaalt = false }
      if StrakGratis.mag {
        let s = await KluisToegang.zorg()
        // 2 dec ("als je het abonnement hebt afgesloten kom je altijd gwn op deze pagina"): gelukt = meteen het
        // beginscherm. Alleen als het niet lukte het scherm met de uitleg waarom.
        if s == .ok { klaar(); return }
        klaarTekst = KluisToegang.klaarTekst(s, plan: gekocht.0, testFlight: true)
        naar(.pro)
        return
      }
      switch await KluisToegang.koop(plan: gekocht.0) {
      case .klaar: klaar()
      case .geannuleerd: break
      case .wacht: betaalMelding = L("Je aankoop wacht op goedkeuring. Melo Cloud gaat aan zodra Apple hem doorzet.", "Your purchase is waiting for approval. Melo Cloud turns on as soon as Apple completes it.")
      case .mislukt(let m): betaalMelding = m
      }
    }
  }

  private func naar(_ s: Stap) {
    if s != stap { terugLijst.append(stap) }
    vanIntro = false
    withAnimation(minderBeweging ? Beweging.inUit(0.3) : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.45)) { stap = s } }
}

// MARK: 0. Intro (canvas 0 · Intro, 29 nov): film over het hele scherm, de kameleon met Melo, Inloggen en Account maken.
// In de testversie gaan beide knoppen naar het welkom: er zijn nog geen accounts.

private final class StrakFilmView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }
  var laag: AVPlayerLayer { layer as! AVPlayerLayer }
}
private struct StrakFilm: UIViewRepresentable {
  let speler: AVPlayer
  func makeUIView(context: Context) -> StrakFilmView {
    let v = StrakFilmView(); v.laag.videoGravity = .resizeAspect; v.laag.player = speler; v.backgroundColor = .clear; return v
  }
  func updateUIView(_ v: StrakFilmView, context: Context) {}
}

private struct StrakIntro: View {
  var verder: () -> Void
  /// Canvas v148: Inloggen gaat naar Welkom terug, zonder de film.
  var inloggen: () -> Void = {}
  @State private var zicht = false
  @State private var weg = false
  @State private var morph = false
  @State private var eind = false
  @State private var land = false
  @State private var speler = AVPlayer()
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  // 29 nov (canvas v99-v106): wit, de blauwe kameleon van Kamelo en Melo in gewone letters. Na Inloggen of Account maken
  // vervagen knoppen en tekst (0,3 s); dan speelt kamelo-naar-melo (de kameleon wordt de orb, 2,9 s) en schuift de film naar
  // de plek van de orb op Welkom. Met minder beweging meteen naar Welkom.
  private let logoMidden: CGFloat = 290
  var body: some View {
    GeometryReader { g in
      // Het kader van de film: het logo (80) beslaat 80/116 ervan, de orb op Welkom (96) 96/127.
      let start = CGRect(x: g.size.width / 2 - 58.1, y: logoMidden - 58.1, width: 116.25, height: 116.25)
      let doel = CGRect(x: g.size.width / 2 - 63.6, y: g.size.height * StrakWelkom.orbHoogte - 63.6, width: 127.2, height: 127.2)
      let r = eind ? doel : start
      ZStack(alignment: .topLeading) {
        MeloKleur.paar(0xFFFFFF, 0x000000)
        VStack(spacing: Spacing.l24) {
          Group {
            if let u = Bundle.main.url(forResource: "kameleon", withExtension: "png"), let p = UIImage(contentsOfFile: u.path) {
              Image(uiImage: p).resizable().scaledToFit()
            } else { MeloOrb(stand: .rust, grootte: 80) }
          }
          .frame(width: 80, height: 80).accessibilityLabel("Kamelo")
          Text(verbatim: "Melo").font(.system(size: 32, weight: .semibold)).tracking(-0.5).foregroundStyle(StrakKleur.inkt)
        }
        .position(x: g.size.width / 2, y: logoMidden + 26)
        .opacity(zicht && !weg ? 1 : 0)
        VStack(spacing: Spacing.l24) {
          HStack(spacing: Spacing.s8) {
            knop(L("Inloggen", "Log in"), zwart: false, actie: { withAnimation(Beweging.uit(0.3)) { weg = true }; Task { try? await Task.sleep(for: .milliseconds(300)); inloggen() } })
            knop(L("Account maken", "Create account"), zwart: true)
          }
          Text(LocalizedStringKey(L("Als je verdergaat, ga je akkoord met de [voorwaarden](https://kamelo.eu/terms) en het [privacybeleid](https://kamelo.eu/privacy).",
                                    "By continuing, you agree to the [terms](https://kamelo.eu/terms) and the [privacy policy](https://kamelo.eu/privacy).")))
            .tint(StrakKleur.inkt)
            .font(.system(size: 13)).foregroundStyle(MeloKleur.paar(0x86868B, 0x98989D)).multilineTextAlignment(.center)
        }
        .padding(.horizontal, Spacing.l24)
        .frame(width: g.size.width)
        .position(x: g.size.width / 2, y: g.size.height - 44 - 46)
        .opacity(zicht && !weg ? 1 : 0)
        // De film staat er vanaf het begin onzichtbaar, op exact de plek van het logo: bij de tik is het eerste beeld al klaar
        // en is er nooit een leeg of wit beeld (29 nov: "hij cut gwn heel hard").
        StrakFilm(speler: speler)
          .frame(width: r.width, height: r.height)
          .position(x: r.midX, y: r.midY)
          .opacity(morph ? 1 : 0)
          .allowsHitTesting(false).accessibilityHidden(true)
        // Aan het eind: de plek van de bol in de film. In het laatste beeld is de bol 0,589 van het kader (127 → 75 punten),
        // in het plaatje OnbOrb 0,781 (96 → 75). StrakkerStart tekent de echte orb hier, precies over de bol in de film.
        if land { StrakOrbPlek(maat: 96).position(x: doel.midX, y: doel.midY) }
      }
    }
    .ignoresSafeArea()
    .onAppear {
      if let u = Bundle.main.url(forResource: "kamelo-naar-melo", withExtension: "mp4") { speler.replaceCurrentItem(with: AVPlayerItem(url: u)); speler.isMuted = true }
      withAnimation(minderBeweging ? nil : Beweging.uit(0.6).delay(0.2)) { zicht = true }
    }
    .onDisappear { speler.pause() }
  }
  private func ga() {
    guard !weg else { return }
    withAnimation(Beweging.uit(0.3)) { weg = true }
    if minderBeweging {
      Task { try? await Task.sleep(for: .milliseconds(300)); verder() }
      return
    }
    morph = true
    speler.seek(to: .zero); speler.play()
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
      Text(titel).font(.system(size: 17, weight: .semibold)).foregroundStyle(zwart ? MeloKleur.paar(0xFFFFFF, 0x1D1D1F) : StrakKleur.inkt)
        .frame(maxWidth: .infinity).frame(height: 50)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(zwart ? StrakKleur.inkt : StrakKleur.licht))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(zwart ? StrakKleur.inkt : StrakKleur.lijn))
        .contentShape(.rect(cornerRadius: 12))
    }
    .buttonStyle(.plain)
  }
}

/// De orb van de onboarding: het plaatje uit de film, licht ademend zoals op de Mac.
private struct StrakOnbOrb: View {
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  @State private var adem = false
  var body: some View {
    Image("OnbOrb").resizable().scaledToFit()
      .scaleEffect(adem ? 1.04 : 1)
      // Pas ademen als hij er staat: tijdens het opkomen over de film moet hij precies even groot zijn.
      .onAppear { if !minderBeweging { withAnimation(Beweging.adem(1.5).delay(0.8)) { adem = true } } }
  }
}

// MARK: 1. Welkom

struct StrakWelkom: View {
  var verder: () -> Void
  @State private var naam = ""
  @State private var klaar = false
  @State private var weg = false
  @State private var voorbeeld = "Melo"
  /// 29 nov ("hij cut gwn heel hard"): de orb staat er meteen (de film eindigt precies daar); de vraag en het veld komen
  /// pas daarna zacht op, en dan pas het toetsenbord.
  @State private var tekstZicht = false
  @FocusState private var veld: Bool
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  private let namen = ["Melo", "Juno", "Max", "Nova", "Sam"]
  private let kop = Font.system(size: 34, weight: .semibold)

  /// Waar het midden van de orb staat (deel van de hoogte): de film van de Intro eindigt precies hier.
  static let orbHoogte: CGFloat = 0.30

  var body: some View {
    GeometryReader { g in
    ZStack(alignment: .top) {
    VStack(spacing: Spacing.m16) {
      if !klaar {
        VStack(spacing: Spacing.m16) {
          StrakOrbPlek(maat: 96)
          // 29 nov (canvas v106): de vraag boven het veld; na Ga blijft "Hoi! Ik ben <naam>."
          VStack(spacing: Spacing.m16) {
          Text(L("Hoe wil je me noemen?", "What will you call me?")).font(.system(size: 26, weight: .semibold)).tracking(-0.5)
            .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
          // 29 nov ("dit ziet er niet goed uit die text wnr je moet schrijven"): geen eigen cursor en geen tweede
          // plaatshouder meer. Alleen de lopende voorbeeldnaam in grijs zolang het veld leeg is; typ je, dan is hij weg.
          ZStack {
            if naam.isEmpty {
              Text(voorbeeld).font(kop).foregroundStyle(StrakKleur.leeg)
                .accessibilityHidden(true).allowsHitTesting(false)
            }
            TextField("", text: $naam)
              .labelsHidden().font(kop).multilineTextAlignment(.center)
              .foregroundStyle(StrakKleur.inkt)
              .tint(Color(hex: 0x0A6CD6))
              .textInputAutocapitalization(.words).autocorrectionDisabled()
              .submitLabel(.go).focused($veld).onSubmit(door)
              .onChange(of: naam) { if naam.count > 20 { naam = String(naam.prefix(20)) } }
              .accessibilityLabel(L("Hoe wil je me noemen?", "What will you call me?"))
          }
          .frame(width: 280, height: 44)
          }
          .opacity(tekstZicht ? 1 : 0).offset(y: tekstZicht || minderBeweging ? 0 : 6)
        }
        .transition(.opacity)
      } else {
        VStack(spacing: Spacing.m16) {
          StrakOrbPlek(maat: minderBeweging ? 96 : 106)
          VStack(spacing: Spacing.m16) {
            Text(L("Hoi! Ik ben \(schoon).", "Hi! I’m \(schoon).")).font(kop).tracking(-0.6).multilineTextAlignment(.center)
            Text(L("Jouw privé AI-agent.", "Your private AI agent.")).font(.system(size: 17)).foregroundStyle(StrakKleur.grijs)
          }
          .opacity(weg ? 0 : 1).offset(y: weg ? -16 : 0)
        }
        // De orb (StrakOrbPlek) blijft staan als de tekst weggaat, en vliegt dan naar zijn plek op Kennismaken.
        .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
      }
      // De regel over de voorwaarden staat sinds 29 nov (canvas v104) alleen op Intro.
    }
    .frame(width: g.size.width)
    .padding(.top, g.size.height * StrakWelkom.orbHoogte - 48)
    HStack { Spacer(); TaalRegioKnop() }.padding(.horizontal, Spacing.m16).padding(.top, Spacing.xxxl64)
    }
    }
    .ignoresSafeArea()
    // Het toetsenbord schuift niets omhoog: de orb blijft precies waar de film eindigde.
    .ignoresSafeArea(.keyboard)
    .onAppear {
      Task {
        try? await Task.sleep(for: .milliseconds(minderBeweging ? 0 : 150))
        withAnimation(Beweging.uit(minderBeweging ? 0.25 : 0.35)) { tekstZicht = true }
        try? await Task.sleep(for: .milliseconds(400))
        veld = true
      }
    }
    .task {
      guard !minderBeweging else { return }
      var i = 0, n = 4, terug = false, wacht = 6
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(110))
        if !naam.isEmpty || klaar { continue }
        let woord = namen[i]
        if wacht > 0 { wacht -= 1; continue }
        if !terug { n += 1; if n >= woord.count { n = woord.count; terug = true; wacht = 10 } }
        else { n -= 1; if n <= 0 { n = 0; terug = false; i = (i + 1) % namen.count; wacht = 2 } }
        voorbeeld = String(namen[i].prefix(n))
      }
    }
  }

  private var schoon: String { naam.trimmingCharacters(in: .whitespacesAndNewlines) }

  private func door() {
    guard !schoon.isEmpty, !klaar else { veld = true; return }
    StrakOpslag.meloNaam = schoon
    veld = false
    withAnimation(minderBeweging ? nil : Beweging.veer(0.5, 0.3)) { klaar = true }
    Task {
      try? await Task.sleep(for: .milliseconds(1600))
      withAnimation(Beweging.uit(0.4)) { weg = true }
      try? await Task.sleep(for: .milliseconds(minderBeweging ? 0 : 400))
      verder()
    }
  }
}

// MARK: 2. Kennismaken

private struct StrakBel<Inhoud: View>: View {
  var mij = false
  @ViewBuilder var inhoud: Inhoud
  var body: some View {
    inhoud
      .font(.system(size: 17)).lineSpacing(3)
      .padding(.horizontal, Spacing.m16).padding(.vertical, mij ? Spacing.s8 : Spacing.m16)
      .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(mij ? StrakKleur.mij : StrakKleur.bel))
      .frame(maxWidth: mij ? 280 : 300, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: mij ? .trailing : .leading)
      .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
  }
}

private struct StrakKennis: View {
  var verder: () -> Void
  @State private var stap = 0
  @State private var dienst = ""
  /// Het koppelen na een tik (2 dec): bezig, en daarna wat Melo zegt.
  @State private var bezig = false
  @State private var gelukt = false
  @State private var zin = ""
  /// iCloud Mail vraagt je adres en een app-specifiek wachtwoord: het blad van Connectors (ICloudInlog).
  @State private var icloudBlad = false
  /// De rest pas als de orb van Welkom geland is (0,75 s veer).
  @State private var zicht = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  var body: some View {
    VStack(spacing: Spacing.m16) {
      VStack(spacing: Spacing.xs4) {
        StrakOrbPlek(maat: 64)
        Text(StrakOpslag.naam).font(.system(size: 15, weight: .semibold))
          .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.xs4)
          .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)).shadow(color: .black.opacity(0.08), radius: 6, y: 2))
          .opacity(zicht ? 1 : 0)
      }
      ScrollView {
        VStack(spacing: Spacing.s8) {
          StrakBel { Text(L("Hoi! Ik ben \(StrakOpslag.naam), je privé AI-agent. Ik kan allerlei dingen voor je doen. Laten we beginnen.",
                            "Hi! I’m \(StrakOpslag.naam), your private AI agent. I can do all sorts of things for you. Let’s start.")) }
          StrakBel {
            VStack(alignment: .leading, spacing: Spacing.m16) {
              Text(L("Twee dingen over mij:", "Two things about me:"))
              punt("lock", L("Wij kunnen niet lezen wat je vraagt.", "We can’t read what you ask."),
                   L("Alles gaat versleuteld naar een kluis die niemand kan openen.", "Everything goes encrypted to a vault nobody can open."))
              punt("checkmark.circle", L("Ik doe niets zonder jouw ja.", "I do nothing without your yes."),
                   L("En wat ik doe, kun je terugzetten.", "And what I do, you can undo."))
            }
          }
          // 1 dec ("links onder overlapt met de terug button"): de knoppen rechts, waar jouw antwoord komt; de terugknop blijft links.
          if stap == 0 { HStack { Spacer(); StrakChip(titel: L("Ik begrijp het", "Got it"), zwart: true) { zet(1) } } }
          if stap >= 1 {
            StrakBel(mij: true) { Text(L("Ik begrijp het", "Got it")) }
            StrakBel {
              VStack(alignment: .leading, spacing: Spacing.m16) {
                Text(L("Zullen we eerst je mail koppelen?", "Shall we connect your mail first?"))
                VStack(spacing: 0) {
                  ForEach(Array(["Gmail", "Outlook", "iCloud Mail"].enumerated()), id: \.offset) { i, d in
                    if i > 0 { Rectangle().fill(StrakKleur.dun).frame(height: 1) }
                    Button { kies(d) } label: {
                      HStack(spacing: Spacing.m16) {
                        Image(systemName: "envelope").font(.system(size: 17))
                        Text(d).font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(StrakKleur.leeg)
                      }
                      .padding(.horizontal, Spacing.m16).frame(minHeight: 48).contentShape(.rect)
                    }
                    .buttonStyle(.plain).disabled(stap >= 2)
                  }
                }
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
              }
            }
            if stap == 1 { HStack { Spacer(); StrakChip(titel: L("Later", "Later"), actie: verder) } }
          }
          if stap >= 2 {
            StrakBel(mij: true) { Text(dienst) }
            if bezig {
              StrakBel {
                HStack(spacing: Spacing.s8) {
                  ProgressView()
                  Text(dienst == "iCloud Mail" ? L("Vul je adres en een app-specifiek wachtwoord in.", "Enter your address and an app-specific password.")
                                               : L("Log in in het venster dat opengaat.", "Sign in in the window that opens."))
                }
              }
            } else if !zin.isEmpty {
              StrakBel { Text(zin) }
            }
            if !bezig {
              HStack(spacing: Spacing.s8) {
                Spacer()
                if !gelukt { StrakChip(titel: L("Andere kiezen", "Choose another")) { opnieuw() } }
                StrakChip(titel: L("Verder", "Continue"), zwart: true, actie: verder)
              }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .bottom)
      }
      .scrollIndicators(.never)
      .defaultScrollAnchor(.bottom)
      .safeAreaPadding(.bottom, 56 + Spacing.m16)   // de terugknop (56) linksonder
      .opacity(zicht ? 1 : 0).offset(y: zicht || minderBeweging ? 0 : 8)
    }
    // 1 dec ("het melo orb zit onder het floating island"): de eerste start ligt over het hele scherm (ignoresSafeArea in
    // App.swift), dus hier zelf onder het eiland en de statusbalk blijven. Onderaan ruimte voor de terugknop linksonder.
    .padding(.horizontal, Spacing.m16).padding(.top, Spacing.s8 + StrakVeilig.boven).padding(.bottom, Spacing.m16)
    // Dicht zonder Verbind: terug naar de keuze. Na Verbind zet icloudKlaar `bezig` al uit.
    // 3 dec ("bizar onduidelijk", "zijkant niet clutterd"): alleen de drie stappen van ICloudInlog, met ruime zijmarges.
    // Een blad blijft vanzelf onder het Dynamic Island. Gmail (via IMAP, 3 dec) gebruikt hetzelfde blad.
    .sheet(isPresented: $icloudBlad, onDismiss: { if bezig { opnieuw() } }) {
      NavigationStack {
        ScrollView {
          ICloudInlog(gmail: dienst == "Gmail") { icloudKlaar() }
            .padding(.horizontal, Spacing.l24).padding(.vertical, Spacing.m16)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(dienst == "Gmail" ? "Gmail" : "iCloud Mail").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Annuleer", "Cancel")) { icloudBlad = false } } }
      }
      .presentationDetents([.large])
    }
    .task {
      if !minderBeweging { try? await Task.sleep(for: .milliseconds(700)) }
      withAnimation(Beweging.uit(minderBeweging ? 0.2 : 0.35)) { zicht = true }
    }
  }

  private func zet(_ s: Int) { withAnimation(Beweging.uit(0.35)) { stap = s } }

  /// Echt koppelen (2 dec; tot dan deed dit scherm alsof). Gmail en Outlook: dezelfde login als de knop Koppel
  /// (KoppelVerbind.echt). iCloud Mail: het blad met adres en app-specifiek wachtwoord, zoals in Connectors.
  private func kies(_ d: String) {
    dienst = d; zin = ""; gelukt = false; bezig = true
    zet(2)
    // Gmail en iCloud Mail: het blad met adres en app-wachtwoord (Gmail via IMAP sinds 3 dec: de Google-login is geblokkeerd).
    if d == "iCloud Mail" || d == "Gmail" { icloudBlad = true; return }
    let c: ConnectorDienst = d == "Gmail" ? .gmail : .outlook
    Task { @MainActor in
      do {
        try await KoppelVerbind.echt(.dienst(c))
        let a = c.plek.flatMap { Sleutelhanger.lees($0) }?.account ?? ""
        klaar(a.isEmpty ? L("Klaar. Ik lees nu je \(d).", "Done. I can read your \(d) now.")
                        : L("Klaar. Ik lees nu de mail van \(a).", "Done. I can read the mail of \(a) now."), gelukt: true)
      } catch ConnectorFout.afgebroken {
        opnieuw()
      } catch ConnectorFout.nietGeregistreerd {
        klaar(ConnectorDienst.komtEraan(c), gelukt: false)
      } catch {
        klaar(Connectors.foutZin(c, fout: error), gelukt: false)
      }
    }
  }

  private func icloudKlaar() {
    icloudBlad = false
    let a = MailBron(rawValue: dienst == "Gmail" ? "gmail" : "icloud")?.adres ?? ""
    klaar(a.isEmpty ? L("Klaar. Ik lees nu je \(dienst).", "Done. I can read your \(dienst) now.")
                    : L("Klaar. Ik lees nu de mail van \(a).", "Done. I can read the mail of \(a) now."), gelukt: true)
  }

  private func klaar(_ z: String, gelukt g: Bool) {
    withAnimation(Beweging.uit(0.35)) { zin = z; gelukt = g; bezig = false }
  }

  private func opnieuw() {
    withAnimation(Beweging.uit(0.35)) { stap = 1; bezig = false; zin = ""; gelukt = false }
  }

  private func punt(_ icoon: String, _ kop: String, _ uitleg: String) -> some View {
    HStack(alignment: .top, spacing: Spacing.m16) {
      Image(systemName: icoon).font(.system(size: 16, weight: .medium)).frame(width: 20).padding(.top, Spacing.xs4)
      VStack(alignment: .leading, spacing: 0) {
        Text(kop).fontWeight(.semibold)
        Text(uitleg).font(.system(size: 15)).foregroundStyle(StrakKleur.grijs)
      }
    }
  }
}

/// De ruimte boven (statusbalk en eiland) en onder, van het venster zelf: de eerste start negeert de safe area.
enum StrakVeilig {
  @MainActor static var boven: CGFloat {
    (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first { $0.isKeyWindow })?.safeAreaInsets.top ?? 0
  }
}

// MARK: 3. Koppelen (29 nov, zoals Mac 3: grote fototegels met een witte cirkel die een vinkje krijgt)

private struct StrakKoppel: View {
  var verder: () -> Void
  @State private var aan: Set<Int> = [0, 1]
  private var tegels: [(String, UInt32, String)] {
    [("KoppelMail", 0xE35549, L("Mail", "Mail")),
     ("KoppelAgenda", 0x5194E2, L("Agenda", "Calendar")),
     ("KoppelBestanden", 0x8978D4, L("Bestanden", "Files")),
     ("KoppelNotities", 0xE9AF31, L("Notities", "Notes"))]
  }
  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.l24) {
      VStack(alignment: .leading, spacing: Spacing.s8) {
        Text(L("Wat mag ik gebruiken?", "What may I use?")).font(.system(size: 34, weight: .semibold)).tracking(-0.4)
          .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        Text(L("Kies er één of meer. Je kunt het later altijd aanpassen.", "Pick one or more. You can always change it later."))
          .font(.system(size: 17)).foregroundStyle(StrakKleur.grijs)
      }
      .padding(.top, Spacing.xl32)
      LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s8), GridItem(.flexible(), spacing: Spacing.s8)], spacing: Spacing.s8) {
        ForEach(0..<4, id: \.self) { tegel($0) }
      }
      Spacer()
      HStack(spacing: Spacing.m16) {
        StrakKnop(titel: L("Later", "Later"), zwart: false, actie: verder)
        StrakKnop(titel: aan.isEmpty ? L("Verder", "Continue") : L("Koppel \(aan.count)", "Connect \(aan.count)"), actie: verder)
      }
    }
    .padding(.horizontal, Spacing.m16).padding(.top, Spacing.s8).padding(.bottom, Spacing.m16)
  }
  private func tegel(_ i: Int) -> some View {
    let t = tegels[i], gekozen = aan.contains(i)
    return Button { withAnimation(Beweging.uit(0.15)) { if gekozen { aan.remove(i) } else { aan.insert(i) } } } label: {
      ZStack(alignment: .bottomLeading) {
        Color(hex: t.1)
        GeometryReader { g in Image(t.0).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height, alignment: .trailing) }
          .clipped().accessibilityHidden(true)
        // 2 dec (screenshot): alleen de naam, geen regel eronder.
        Text(t.2).font(.system(size: 20, weight: .semibold)).tracking(-0.3)
          .foregroundStyle(.white).padding(.leading, Spacing.m16).padding(.bottom, Spacing.m16)
      }
      .frame(height: 168).frame(maxWidth: .infinity)
      .clipShape(.rect(cornerRadius: 20, style: .continuous))
      .overlay(alignment: .topLeading) {
        ZStack {
          Circle().fill(gekozen ? Color.white : Color.primary.opacity(0.12))
          Circle().strokeBorder(MeloKleur.paar(0xFFFFFF, 0x1C1C1E), lineWidth: 2)
          if gekozen { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(StrakKleur.inkt) }
        }
        .frame(width: 26, height: 26).padding(Spacing.m16)
      }
      .contentShape(.rect(cornerRadius: 20))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(t.2)
    .accessibilityAddTraits(gekozen ? .isSelected : [])
  }
}

// MARK: 5. Abonnement

private struct StrakAbonnement: View {
  var klaar: () -> Void
  @State private var plan = 0
  @State private var jaar = false
  // 29 nov (canvas v101): Maand of Jaar. De jaarprijzen van Ultra en Family zijn nog een voorstel: alleen in deze testversie.
  private var plannen: [(String, String, String)] {
    [("Pro", L("Voor alles wat je elke dag doet", "For everything you do every day"), jaar ? "€99,99" : "€9,99"),
     ("Ultra", L("Meer taken en de slimste AI", "More tasks and the smartest AI"), jaar ? "€249,99" : "€24,99"),
     ("Family", L("Private AI voor het hele gezin", "Private AI for the whole family"), jaar ? "€499,99" : "€49,99")]
  }
  private var per: String { jaar ? L("per jaar", "per year") : L("per maand", "per month") }

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      HStack {
        Button(action: klaar) {
          Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).frame(width: 44, height: 44)
            .background(Circle().fill(StrakKleur.licht))
        }
        .buttonStyle(.plain).accessibilityLabel(L("Sluiten", "Close"))
        Spacer()
        Text(L("Herstel", "Restore")).font(.system(size: 15, weight: .semibold)).foregroundStyle(StrakKleur.grijs)
      }
      VStack(alignment: .leading, spacing: Spacing.s8) {
        Text(L("Kies je abonnement", "Choose your plan")).font(.system(size: 34, weight: .semibold)).tracking(-0.4)
          .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        Text(L("De eerste 7 dagen zijn gratis.", "The first 7 days are free.")).font(.system(size: 17)).foregroundStyle(StrakKleur.grijs)
      }
      .padding(.top, Spacing.m16)
      Spacer()
      // 30 nov: alleen per maand (geen jaarabonnement; de relay kent ook geen jaar meer). De tabs Maand/Jaar zijn weg.
      VStack(spacing: Spacing.s8) { ForEach(0..<3, id: \.self) { rij($0) } }
      // 29 nov (canvas v100): de drie vinkjes van het gekozen abonnement onder de lijst.
      VStack(alignment: .leading, spacing: Spacing.s8) {
        ForEach(vinken[plan], id: \.self) { v in
          HStack(alignment: .top, spacing: Spacing.s8) {
            Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).padding(.top, Spacing.xs4)
            Text(v).font(.system(size: 15))
          }
        }
      }
      .padding(.top, Spacing.m16).padding(.horizontal, Spacing.xs4)
      Spacer().frame(height: 12)
      Button(action: klaar) {
        Text(L("Begin 7 dagen gratis", "Start 7 days free")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .frame(maxWidth: .infinity).frame(height: 50)
          .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(StrakKleur.inkt))
          .contentShape(.rect(cornerRadius: 12))
      }
      .buttonStyle(.plain)
      Text(L("Testversie: er wordt niets gekocht.", "Test version: nothing is bought."))
        .font(.system(size: 12)).foregroundStyle(StrakKleur.zacht).frame(maxWidth: .infinity)
      HStack(spacing: Spacing.l24) {
        Text(L("Voorwaarden", "Terms")); Text("Privacy"); Text(L("Eigen AI gebruiken", "Use your own AI"))
      }
      .font(.system(size: 13)).foregroundStyle(StrakKleur.grijs).frame(maxWidth: .infinity)
    }
    .padding(.horizontal, Spacing.m16).padding(.top, Spacing.s8).padding(.bottom, Spacing.m16)
  }

  private var vinken: [[String]] {
    [[L("Mail, agenda en bestanden", "Mail, calendar and files"), L("Melo doet taken voor je", "Melo does tasks for you"), L("Wij kunnen niet lezen wat je vraagt", "We can’t read what you ask")],
     [L("Alles van Pro", "Everything in Pro"), L("Ongeveer 3 keer zoveel taken", "About 3 times as many tasks"), L("De slimste AI voor moeilijke vragen", "The smartest AI for hard questions")],
     [L("Alles van Pro, voor iedereen thuis", "Everything in Pro, for everyone at home"), L("Iedereen een eigen profiel", "Everyone their own profile"), L("Melo Junior voor kinderen", "Melo Junior for kids")]]
  }

  private func tab(_ titel: String, extra: String? = nil, aan: Bool, _ kies: @escaping () -> Void) -> some View {
    Button { withAnimation(Beweging.uit(0.15)) { kies() } } label: {
      HStack(spacing: Spacing.xs4) {
        Text(titel).font(.system(size: 17, weight: aan ? .semibold : .regular))
        if let extra { Text(extra).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color(hex: 0x0A6CD6)) }
      }
      .frame(maxWidth: .infinity).frame(height: 44)
      .overlay(alignment: .bottom) { Rectangle().fill(aan ? StrakKleur.inkt : .clear).frame(height: 2) }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(aan ? .isSelected : [])
  }

  private func rij(_ i: Int) -> some View {
    let p = plannen[i], aan = plan == i
    return Button { withAnimation(Beweging.uit(0.15)) { plan = i } } label: {
      HStack(spacing: Spacing.m16) {
        Circle().strokeBorder(aan ? StrakKleur.inkt : StrakKleur.leeg, lineWidth: aan ? 6 : 2).frame(width: 20, height: 20)
        VStack(alignment: .leading, spacing: 0) {
          Text(p.0).font(.system(size: 17, weight: .semibold))
          Text(p.1).font(.system(size: 13)).foregroundStyle(StrakKleur.grijs)
        }
        Spacer()
        VStack(alignment: .trailing, spacing: 0) {
          Text(p.2).font(.system(size: 17, weight: .semibold))
          Text(per).font(.system(size: 12)).foregroundStyle(StrakKleur.zacht)
        }
      }
      .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16).frame(minHeight: 68)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(aan ? StrakKleur.inkt : StrakKleur.lijn, lineWidth: aan ? 2 : 1))
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(aan ? .isSelected : [])
  }
}

// MARK: - Startscherm met zes fototegels (bord 6 · Start)

struct StrakTegels: View {
  let naam: String
  var nu = Date()
  let vraag: (String) -> Void
  let vul: (String) -> Void

  private struct Tegel { let titel: String; let foto: String; let kleur: UInt32; let doe: () -> Void }
  private var tegels: [Tegel] {
    [Tegel(titel: L("Ruim mail op", "Tidy up mail"), foto: "TegelMail", kleur: 0xE35549) { vraag(L("Ruim mijn mail op", "Tidy up my mail")) },
     Tegel(titel: L("Plan mijn week", "Plan my week"), foto: "TegelWeek", kleur: 0x5194E2) {
       vraag(L("Wat staat er deze week in mijn agenda, en wanneer heb ik tijd?", "What’s in my calendar this week, and when do I have time?")) },
     Tegel(titel: L("Zoek iets uit", "Look something up"), foto: "TegelZoek", kleur: 0x8978D4) { vul(L("Zoek voor me uit: ", "Find out for me: ")) },
     Tegel(titel: L("Schrijf een tekst", "Write a text"), foto: "TegelTekst", kleur: 0xE9AF31) { vul(L("Schrijf een tekst over ", "Write a text about ")) },
     Tegel(titel: L("Wat kost me geld", "What costs me money"), foto: "TegelGeld", kleur: 0x3AAD9C) { vraag(L("Welke abonnementen heb ik?", "Which subscriptions do I have?")) },
     Tegel(titel: L("Iets anders", "Something else"), foto: "TegelAnders", kleur: 0xF48848) { vul("") }]
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.l24) {
      VStack(alignment: .leading, spacing: Spacing.xs4) {
        Text(groet).font(.system(size: 28, weight: .semibold)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
        Text(L("Wat kan ik voor je doen?", "What can I do for you?")).font(.system(size: 17)).foregroundStyle(.secondary)
      }
      LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s8), GridItem(.flexible(), spacing: Spacing.s8)], spacing: Spacing.s8) {
        ForEach(Array(tegels.enumerated()), id: \.offset) { _, t in
          Button(action: t.doe) {
            ZStack(alignment: .bottomLeading) {
              Color(hex: t.kleur)
              GeometryReader { g in
                Image(t.foto).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height, alignment: .trailing)
              }
              .clipped().accessibilityHidden(true)
              Text(t.titel).font(.system(size: 17, weight: .semibold)).tracking(-0.3).foregroundStyle(.white)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 120, alignment: .leading).padding(.leading, Spacing.m16).padding(.bottom, Spacing.m16)
            }
            .frame(height: 148).frame(maxWidth: .infinity)
            .clipShape(.rect(cornerRadius: 20, style: .continuous))
            .contentShape(.rect(cornerRadius: 20))
          }
          .buttonStyle(StrakIndruk())
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var groet: String {
    let u = Calendar.current.component(.hour, from: nu)
    let v = naam.split(separator: " ").first.map(String.init) ?? ""
    let g = u < 6 ? L("Goedenacht", "Good night") : u < 12 ? L("Goedemorgen", "Good morning") : u < 18 ? L("Goedemiddag", "Good afternoon") : L("Goedenavond", "Good evening")
    return v.isEmpty ? g : "\(g), \(v)"
  }
}

private struct StrakIndruk: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.scaleEffect(configuration.isPressed && !minderBeweging ? 0.97 : 1).animation(Beweging.uit(0.15), value: configuration.isPressed)
  }
}

extension Notification.Name { static let meloNaamVeranderd = Notification.Name("meloNaamVeranderd") }

/// De naam van Melo als tekst: wat je in het welkom invulde, anders Melo (29 nov: "als je een andere naam als melo hebt
/// ingevuld moet dat wel worden aangepast hierboven").
struct MeloNaamTekst: View {
  @State private var naam = StrakOpslag.naam
  var body: some View {
    Text(verbatim: naam).onReceive(NotificationCenter.default.publisher(for: .meloNaamVeranderd)) { _ in naam = StrakOpslag.naam }
  }
}


/// Waar de orb op dit scherm hoort; StrakkerStart tekent er één orb overheen (29 nov).
struct StrakOrbPlekSleutel: PreferenceKey {
  static let defaultValue: CGRect? = nil
  static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}
struct StrakOrbPlek: View {
  var maat: CGFloat
  var body: some View {
    Color.clear.frame(width: maat, height: maat)
      .background(GeometryReader { g in Color.clear.preference(key: StrakOrbPlekSleutel.self, value: g.frame(in: .named("strak"))) })
      .accessibilityHidden(true)
  }
}

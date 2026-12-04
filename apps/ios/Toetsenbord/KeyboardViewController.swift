// Het toetsenbord in iOS: zet de toetsen (ToetsenVlak.swift) in het toetsenbordvak en geeft ze de tekst van het veld. Boven
// de toetsen een strook, zoals op iOS: de suggestiebalk (Suggesties.swift), of Melo's balk als iets gevoelig klinkt (op de
// plek van de suggesties, het toetsenbord springt dus niet; 21 okt). Melo's balk (SwiftUI, Toetsen.swift)
// komt er pas bij als hij nodig is; het emojipaneel (EmojiVlak.swift) ook.
import UIKit
import SwiftUI
import Combine
import os

/// Opstarttijd meten (proef 17 okt: het toetsenbord kwam traag bij de eerste tik). Zie Console / `log stream`, "[Melo-toetsenbord]".
/// Telt vanaf het moment dat iOS het toetsenbord opstartte (de start van het proces), niet pas vanaf onze eigen code.
let toetsenbordBegin: Double = {
  var info = kinfo_proc(), maat = MemoryLayout<kinfo_proc>.stride, mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
  guard sysctl(&mib, 4, &info, &maat, nil, 0) == 0 else { return Date().timeIntervalSince1970 }
  let t = info.kp_proc.p_starttime
  return Double(t.tv_sec) + Double(t.tv_usec) / 1e6
}()
/// Met het geheugen dat het toetsenbord nog over heeft: iOS stopt een toetsenbord dat te veel gebruikt (de grens ligt rond
/// 50–70 MB), en met de AI van Apple erin is dat op een echte iPhone nog niet gemeten (21 okt, test vóór App Review).
/// Alleen in een proefbuild (DEBUG, of MEET in SWIFT_ACTIVE_COMPILATION_CONDITIONS): de App Store-build logt niets
/// (doorlichting 22 okt). De tekst wordt dan ook niet gemaakt (@autoclosure).
func meet(_ wat: @autoclosure () -> String) {
  #if DEBUG || MEET
  let regel = String(format: "%@ na %.0f ms, nog %ld MB vrij", wat(), (Date().timeIntervalSince1970 - toetsenbordBegin) * 1000,
                     os_proc_available_memory() / 1_048_576)
  NSLog("[Melo-toetsenbord] %@", regel)
  // Ook in een bestandje in het eigen vak van het toetsenbord (Library/Caches/meting.txt), op te halen met devicectl.
  meetRij.async {
    guard let map = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
    let u = map.appendingPathComponent("meting.txt"), d = Data((regel + "\n").utf8)
    if let h = try? FileHandle(forWritingTo: u) { h.seekToEndOfFile(); h.write(d); try? h.close() } else { try? d.write(to: u) }
  }
  #endif
}
#if DEBUG || MEET
private let meetRij = DispatchQueue(label: "eu.kamelo.melo.meet", qos: .background)
#endif

final class KeyboardViewController: UIInputViewController {
  private let m: Toetsenbord = { _ = toetsenbordBegin; meet("start"); let t = Toetsenbord(); meet("model klaar"); return t }()
  private var balkAan = false, liggend = false
  private var toetsen: ToetsenVlak!
  /// Ruimt iOS het toetsenbord echt op als het weggaat? (Meting 21 okt: het vrije geheugen zakte bij elke keer openen.)
  deinit { meet("toetsenbord opgeruimd") }
  private let suggesties = SuggestieBalk()
  private var emoji: EmojiVlak?
  private var zoekBalk: EmojiZoekBalk?
  private var boven: UIHostingController<ToetsenbordWeergave>?
  private var luister: Set<AnyCancellable> = []

  // Maten zoals iOS: staand een strook van 46 boven de toetsen; liggend alles lager. De ruimte onder de toetsen hoort bij de
  // toetsen zelf (ToetsenVlak.Maat.onder), zodat een tik daar de onderste rij nog raakt.
  private var strook: CGFloat { liggend ? 40 : 50 }
  /// Het emojipaneel is iets hoger dan de letters, zoals bij Apple (grotere emoji, vier rijen van ~50 punt).
  private var emojiExtra: CGFloat { liggend ? 0 : 24 }
  private var totaal: CGFloat {
    toetsen.maat.hoogte + strook + (m.emojiZoek != nil ? EmojiZoekBalk.rijHoogte : 0)
      + (m.emojiOpen && m.emojiZoek == nil ? emojiExtra : 0)
  }

  private lazy var hoogte: NSLayoutConstraint = {
    let c = view.heightAnchor.constraint(equalToConstant: ToetsenVlak.Maat.staand.hoogte + 50)
    c.priority = .defaultHigh + 1
    return c
  }()
  private var toetsHoogte: NSLayoutConstraint!, strookHoogte: NSLayoutConstraint!

  private func zetHoogte(animeer: Bool = true) {
    if balkAan && boven == nil { maakBoven() }
    // Melo's balk staat op de plek van de suggesties; daaronder mag de suggestiebalk niets opvangen.
    // Emoji (paneel of zoeken) gaat voor: dan geen Melo-balk en geen suggesties in de strook.
    let emojiStand = m.emojiOpen || m.emojiZoek != nil
    let melo = balkAan && !emojiStand
    boven?.view.isUserInteractionEnabled = melo
    boven?.view.isHidden = emojiStand
    suggesties.isUserInteractionEnabled = !melo && !emojiStand
    hoogte.constant = totaal
    let alfa: CGFloat = melo || emojiStand ? 0 : 1
    // Zelfde veer en duur als de melding erboven (Toetsenbord.meldingAnimatie): de suggesties wijken iets terug terwijl
    // Melo verschijnt, en komen zo weer terug.
    let vorm: CGAffineTransform = alfa == 0 ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity
    if animeer {
      UIView.animate(springDuration: Toetsenbord.meldingTijd, bounce: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
        self.suggesties.alpha = alfa; self.suggesties.transform = vorm; self.view.superview?.layoutIfNeeded()
      }
    } else {
      suggesties.alpha = alfa; suggesties.transform = vorm
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    meet("viewDidLoad")
    defer { meet("viewDidLoad klaar") }
    m.invoegen = { [weak self] in self?.textDocumentProxy.insertText($0) }
    m.wissen = { [weak self] in self?.textDocumentProxy.deleteBackward() }
    m.tekstVoor = { [weak self] in self?.textDocumentProxy.documentContextBeforeInput ?? "" }
    m.tekstNa = { [weak self] in self?.textDocumentProxy.documentContextAfterInput ?? "" }
    m.selectie = { [weak self] in !(self?.textDocumentProxy.selectedText ?? "").isEmpty }
    m.document = { [weak self] in self?.textDocumentProxy.documentIdentifier }
    m.schuif = { [weak self] n in
      guard let self else { return }
      self.textDocumentProxy.adjustTextPosition(byCharacterOffset: n)
    }
    m.balk = { [weak self] aan in self?.balkAan = aan; self?.zetHoogte() }

    // De toetsen rechtstreeks in UIKit, zonder SwiftUI eromheen: SwiftUI opbouwen kostte bij elke opstart tijd, en zolang het
    // toetsenbord niet klaar is vallen je eerste tikken weg (17 okt: "fix dat het toetsenbord al werkt").
    leesVeld()
    toetsen = ToetsenVlak(m: m, wereldbol: needsInputModeSwitchKey) { [weak self] v, e in self?.handleInputModeList(from: v, with: e) }
    // Meer vingers tegelijk: bij snel typen raak je de volgende toets al voor je de vorige loslaat. Met één vinger tegelijk
    // (de standaard) viel die aanslag weg en voelde typen stroef (17 okt).
    view.isMultipleTouchEnabled = true
    suggesties.translatesAutoresizingMaskIntoConstraints = false
    suggesties.kies = { [weak self] s in self?.m.kies(s) }
    view.addSubview(suggesties)
    toetsen.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(toetsen)
    toetsHoogte = toetsen.heightAnchor.constraint(equalToConstant: toetsen.maat.hoogte)
    strookHoogte = suggesties.heightAnchor.constraint(equalToConstant: strook)
    // Binnen de veilige zone: liggend op een iPhone met Face ID niet onder de ronde hoeken of de inkeping.
    let zone = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      toetsen.leadingAnchor.constraint(equalTo: zone.leadingAnchor), toetsen.trailingAnchor.constraint(equalTo: zone.trailingAnchor),
      toetsen.bottomAnchor.constraint(equalTo: view.bottomAnchor), toetsHoogte,
      suggesties.leadingAnchor.constraint(equalTo: zone.leadingAnchor), suggesties.trailingAnchor.constraint(equalTo: zone.trailingAnchor),
      suggesties.bottomAnchor.constraint(equalTo: toetsen.topAnchor), strookHoogte,
      hoogte,
    ])
    hoogte.constant = totaal

    m.suggesties.removeDuplicates().sink { [weak self] l in self?.suggesties.toon(l) }.store(in: &luister)
    m.$emojiOpen.dropFirst().removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.toonEmoji() } }.store(in: &luister)
    // Zoeken in emoji: aan/uit verandert de indeling; elke letter werkt de gevonden emoji bij.
    m.$emojiZoek.dropFirst().removeDuplicates().sink { [weak self] q in
      DispatchQueue.main.async {
        guard let self else { return }
        if let q, self.zoekBalk?.isHidden == false { self.zoekBalk?.toon(q) } else { self.toonEmoji() }
      }
    }.store(in: &luister)
  }

  /// Melo's balk boven de toetsen (SwiftUI): pas de eerste keer dat Melo iets laat zien. Onder de toetsen in de
  /// stapel, zodat de letterballon van de bovenste rij erboven blijft.
  private func maakBoven() {
    let host = UIHostingController(rootView: ToetsenbordWeergave(m: m))
    host.view.backgroundColor = .clear
    // Geen veilige zone binnen het toetsenbord: Melo's balk loopt tot de bovenrand (geen grijze strook erboven).
    host.safeAreaRegions = []
    host.view.translatesAutoresizingMaskIntoConstraints = false
    addChild(host)
    view.insertSubview(host.view, belowSubview: emoji ?? toetsen)
    host.didMove(toParent: self)
    NSLayoutConstraint.activate([
      host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor), host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      host.view.topAnchor.constraint(equalTo: view.topAnchor), host.view.bottomAnchor.constraint(equalTo: toetsen.topAnchor),
    ])
    view.layoutIfNeeded()
    boven = host
  }

  /// Emoji zoals iOS: het paneel staat op de plek van de strook en de letters (met "Zoek emoji" in de strook). Zoeken: de
  /// letters komen terug, met erboven de gevonden emoji en het zoekveld (EmojiZoekBalk), en het toetsenbord wordt even hoger.
  private func toonEmoji() {
    let zoekt = m.emojiZoek != nil, paneel = m.emojiOpen && !zoekt
    if paneel && emoji == nil {
      let e = EmojiVlak(m: m)
      e.strook = strook; e.rijen = liggend ? 3 : 4
      e.translatesAutoresizingMaskIntoConstraints = false
      view.insertSubview(e, belowSubview: toetsen)
      NSLayoutConstraint.activate([
        e.leadingAnchor.constraint(equalTo: toetsen.leadingAnchor), e.trailingAnchor.constraint(equalTo: toetsen.trailingAnchor),
        e.topAnchor.constraint(equalTo: view.topAnchor), e.bottomAnchor.constraint(equalTo: toetsen.bottomAnchor),
      ])
      view.layoutIfNeeded()
      emoji = e
    }
    if zoekt && zoekBalk == nil {
      let z = EmojiZoekBalk(m: m)
      z.translatesAutoresizingMaskIntoConstraints = false
      view.insertSubview(z, belowSubview: toetsen)
      NSLayoutConstraint.activate([
        z.leadingAnchor.constraint(equalTo: toetsen.leadingAnchor), z.trailingAnchor.constraint(equalTo: toetsen.trailingAnchor),
        z.bottomAnchor.constraint(equalTo: toetsen.topAnchor), z.topAnchor.constraint(equalTo: view.topAnchor),
      ])
      zoekBalk = z
    }
    if paneel, emoji?.isHidden != false { emoji?.vernieuw() }
    emoji?.isHidden = !paneel
    zoekBalk?.isHidden = !zoekt
    if zoekt { zoekBalk?.toon(m.emojiZoek ?? "") }
    toetsen.isHidden = paneel
    zetHoogte()
  }

  /// Wat het veld van de app vraagt: soort toetsenbord, hoofdletters, autocorrectie, aanhalingstekens, de returntoets.
  private func leesVeld() {
    let p = textDocumentProxy
    var v = Toetsenbord.Veld()
    let soort = p.keyboardType ?? .default
    v.indeling = switch soort {
    case .emailAddress: .email
    case .URL: .url
    case .webSearch: .zoeken
    case .twitter: .twitter
    case .numberPad, .asciiCapableNumberPad: .getallen
    case .decimalPad: .decimaal
    case .phonePad: .telefoon
    case .numbersAndPunctuation: .cijfersEerst
    default: .gewoon
    }
    let adres = v.indeling == .email || v.indeling == .url
    switch p.autocapitalizationType ?? .sentences {
    case .none: v.hoofd = .geen
    case .words: v.hoofd = .woorden
    case .allCharacters: v.hoofd = .alles
    default: v.hoofd = .zinnen
    }
    if adres { v.hoofd = .geen }
    v.correctie = p.autocorrectionType != .no && !adres && !v.indeling.blok && p.isSecureTextEntry != true
    v.slimAanhaling = p.smartQuotesType != .no && !adres
    v.slimStreep = p.smartDashesType != .no && !adres
    (v.terugLabel, v.terugBlauw) = Self.terug(p.returnKeyType ?? .default)
    v.terugAuto = p.enablesReturnKeyAutomatically ?? false
    m.heeftTekst = p.hasText
    if v != m.veld {
      let nieuweSoort = v.indeling != m.veld.indeling
      m.veld = v
      if nieuweSoort {
        // Ander soort veld: terug naar de letters (of 123 bij cijfers en leestekens), zoals iOS.
        m.laag = v.indeling == .cijfersEerst ? .cijfers : .letters
        m.capsLock = false
        if m.emojiOpen { m.emojiOpen = false }
        if m.emojiZoek != nil { m.emojiZoek = nil }
      }
    }
  }

  /// Het label van de returntoets per soort veld, in de taal van Melo, en of hij blauw is (zoals iOS).
  private static func terug(_ t: UIReturnKeyType) -> (String?, Bool) {
    switch t {
    case .go: return (L("ga", "go", "Öffnen"), true)
    case .google, .yahoo, .search: return (L("zoek", "search", "Suchen"), true)
    case .join: return (L("doe mee", "join", "Beitreten"), true)
    case .next: return (L("volgende", "next", "Weiter"), false)
    case .route: return (L("route", "route", "Route"), true)
    case .send: return (L("stuur", "send", "Senden"), true)
    case .done: return (L("klaar", "done", "Fertig"), true)
    case .emergencyCall: return (L("noodoproep", "emergency call", "Notruf"), true)
    case .continue: return (L("ga door", "continue", "Weiter"), true)
    default: return (nil, false)
    }
  }

  /// Staand of liggend: liggend lagere toetsen en een kleinere strook, zoals iOS.
  override func viewWillLayoutSubviews() {
    super.viewWillLayoutSubviews()
    let nu: Bool
    if let scherm = view.window?.windowScene?.screen.bounds.size { nu = scherm.width > scherm.height }
    else { nu = traitCollection.verticalSizeClass == .compact }
    guard nu != liggend else { return }
    liggend = nu
    toetsen.maat = nu ? .liggend : .staand
    toetsen.ruimteBoven = strook
    toetsHoogte.constant = toetsen.maat.hoogte
    strookHoogte.constant = strook
    m.strook = strook
    emoji?.strook = strook; emoji?.rijen = nu ? 3 : 4
    zetHoogte(animeer: false)
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    leesVeld()
    toetsen.wereldbol = needsInputModeSwitchKey
    m.opnieuwInBeeld()
    m.veranderd(opnieuw: true)
    meet("viewWillAppear")
  }
  /// De grijze rand boven het toetsenbord (21 okt: "dat kleine grijze stuk moet weg en daar moet de melding perfect
  /// op lijnen"). iOS 26 laat boven het vak van een eigen toetsenbord ~16 punt van zijn glazen achtergrond vrij. Zoek die
  /// ruimte: de eerste laag boven ons die hoger begint (het glas), en of niets daartussen ons afknipt. Lukt dat, dan loopt
  /// Melo's balk erin door (Toetsen.swift, bovenRuimte); anders blijft alles zoals het was. Alles in de meting.
  private func meetRuimteBoven() {
    guard let venster = view.window else { return }
    let mijnTop = view.convert(CGPoint.zero, to: venster).y
    var ruimte: CGFloat = 0, tussen: [UIView] = [], v = view.superview
    while let laag = v, laag !== venster {
      let top = laag.convert(CGPoint.zero, to: venster).y
      if mijnTop - top >= 4 { ruimte = min(mijnTop - top, 30); break }
      tussen.append(laag)
      v = laag.superview
    }
    // Op Robin's iPhone (21 okt) liep Melo's balk er niet in door: die rand tekent iOS buiten het toetsenbord. Alleen nog meten.
    meet(String(format: "ruimte boven het toetsenbord in ons venster: %.0f punt (%ld lagen)", ruimte, tussen.count))
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    meetRuimteBoven()
    // iOS houdt een aanraking aan de rand van het scherm even vast, voor zijn eigen veeggebaren. Daardoor kwamen q, a, p, l en
    // de onderste rij later binnen dan de rest; het toetsenbord van iOS heeft dat niet (17 okt: "niet zo smooth").
    // Ook de gebaren van de lagen boven ons (iOS 26 zet ze niet altijd op het venster): geen vertraging bij het neerzetten.
    var laag: UIView? = view
    while let l = laag { l.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false; $0.delaysTouchesEnded = false }; laag = l.superview }
    view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false; $0.delaysTouchesEnded = false }
    meet("viewDidAppear (in beeld)")
    m.inBeeld()
    // 123 (en terug) alvast klaarzetten, zodat wisselen midden in het typen niets hoeft op te bouwen.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.toetsen.bouwVooruit() }
    // Spelling en tekstvervangingen pas nu, als het toetsenbord al typt: de woordenboeken van iOS inlezen kost even tijd.
    if m.spelling == nil {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
        guard let self, self.m.spelling == nil else { return }
        let s = Spelling(eerst: MeloTaal.nu.rawValue)
        self.m.spelling = s
        Task { [weak self] in
          guard let l = await self?.requestSupplementaryLexicon() else { return }
          s.lexicon(l.entries.map { ($0.userInput, $0.documentText) })
          self?.m.veranderd(opnieuw: true)
        }
        self.m.veranderd(opnieuw: true)
      }
    }
  }
  override func textDidChange(_ textInput: (any UITextInput)?) { super.textDidChange(textInput); leesVeld(); m.veranderd() }
  override func selectionDidChange(_ textInput: (any UITextInput)?) { super.selectionDidChange(textInput); m.veranderd() }
}

/// Het tikgeluid van iOS (UIDevice.playInputClick) klinkt alleen als het toetsenbordvak zegt dat het klikken wil; het volgt
/// de schakelaar Instellingen → Geluiden → Toetsenbordklikken.
extension UIInputView: @retroactive UIInputViewAudioFeedback {
  public var enableInputClicksWhenVisible: Bool { true }
}

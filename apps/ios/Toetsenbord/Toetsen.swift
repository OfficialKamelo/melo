// Het Melo-toetsenbord: gewone toetsen zoals op iOS, met bovenaan een smalle balk met Melo's gezicht. Melo kijkt mee als je
// even stopt met typen en zegt het rustig als iets persoonlijk klinkt. De AI van Apple doet dat op de iPhone zelf; er gaat
// niets weg (het toetsenbord vraagt geen "volledige toegang"). Een chat in het toetsenbord is er niet meer (21 okt:
// "die mag niet voor de App Store"); de code daarvoor is bij de launch van 1.1 weggehaald (doorlichting 22 okt).
// Zonder de AI van Apple (iPhone 12, proef 17 okt) merkt Melo persoonlijke vragen toch op, met dezelfde woordenlijsten als de
// extensie (src/topics.js + src/topic-words.js, 82 talen, via JavaScriptCore), en zegt hij net als de extensie waarover:
// "Je deelt iets over gezondheid." Een andere app openen doet het toetsenbord niet: dat mag niet van Apple (App Review 4.4.1,
// "Launch other apps besides Settings"), en sinds iOS 26 alleen met Volledige toegang. 17 okt: "doe maar alleen een melding".
import SwiftUI
import FoundationModels
import JavaScriptCore
import Combine

/// De woordenlijsten van de extensie, ongewijzigd (project.yml neemt ze mee uit src/). Alleen "gaat het over jou en een
/// gevoelig onderwerp?", zoals in Chrome; een algemene vraag ("Wat zijn de symptomen van diabetes?") telt niet.
/// Draait op een eigen achtergrondrij: het script is 127 KB, en op de hoofdthread haperde het typen elke keer dat Melo keek
/// (17 okt, iPhone 12). JavaScriptCore mag maar op één rij tegelijk, dus alles hier gaat via `rij`.
final class Woorden: @unchecked Sendable {
  static let gedeeld = Woorden()
  private let rij = DispatchQueue(label: "eu.kamelo.melo.woorden", qos: .utility)
  private var functie: JSValue?

  private init() { rij.async { self.laad() } }   // meteen inlezen, dan is de eerste keer kijken ook snel

  private func laad() {
    guard functie == nil, let c = JSContext() else { return }
    for naam in ["topic-words", "topics"] {
      guard let u = Bundle.main.url(forResource: naam, withExtension: "js"),
            let code = try? String(contentsOf: u, encoding: .utf8) else { return }
      c.evaluateScript(code)
    }
    functie = c.objectForKeyedSubscript("PrivacyTopics")?.objectForKeyedSubscript("sensitiveTopics")
    // De onderwerpwoorden zelf, voor typfouten ("kankr" is kanker): Nederlands, Engels, Duits en de talen van de iPhone.
    var talen = ["nl", "en", "de"]
    for t in Locale.preferredLanguages.map({ String($0.prefix(2)) }) where !talen.contains(t) { talen.append(t) }
    let lijst = #"(function (c) { var W = PrivacyTopicWords, o = []; c.forEach(function (k) { var l = W.LANGS[k]; if (!l) return;"#
      + #" ['HEALTH', 'MENTAL', 'SEXUALITY', 'RELIGION', 'MONEY', 'LEGAL'].forEach(function (t) { o.push.apply(o, (l[t] || '').split(/\s+/)); });"#
      + #" (l.self || '').split(/\s+/).forEach(function (t) { if (t.indexOf('*') < 0) o.push(t); }); }); return o.filter(Boolean); })"#
    if let termen = c.evaluateScript(lijst)?.call(withArguments: [talen])?.toArray() as? [String] {
      let woorden = TypRegels.Onderwerpwoorden(termen: termen)
      DispatchQueue.main.async { Toetsenbord.onderwerpwoorden = woorden }
    }
    meet("woordenlijsten ingelezen")
  }

  /// De gevoelige onderwerpen in de tekst (HEALTH, MENTAL, SEXUALITY, RELIGION, MONEY, LEGAL), zoals topics.js ze geeft.
  func onderwerpen(_ tekst: String) async -> [String] {
    await withCheckedContinuation { klaar in
      rij.async {
        self.laad()
        guard let f = self.functie, !f.isUndefined else { klaar.resume(returning: []); return }
        klaar.resume(returning: (f.call(withArguments: [tekst])?.toArray() as? [String]) ?? [])
      }
    }
  }

  /// Dezelfde zinnen als de extensie (src/strings.js, topic_…).
  /// Duits zoals de extensie het zegt (_locales/de, topic_…), in de du-vorm van de app.
  static func zin(_ onderwerp: String) -> String {
    switch onderwerp {
    case Toetsenbord.crisis: return MeloRegels.zorgKort
    case Toetsenbord.zwijgt: return L("Melo zegt hier niets meer.", "Melo won’t say anything here.", "Melo sagt hier nichts mehr.")
    // Alleen zeggen dat het gevoelig is, geen hulpnummer (21 okt: "dat nummer hoeft niet").
    case Toetsenbord.geweld: return L("Je deelt iets over geweld.", "You’re sharing something about violence.", "Du teilst etwas über Gewalt.")
    case "HEALTH": return L("Je deelt iets over gezondheid.", "You’re sharing something about health.", "Du teilst etwas über Gesundheit.")
    case "MENTAL": return L("Je deelt iets over mentale gezondheid.", "You’re sharing something about mental health.", "Du teilst etwas über psychische Gesundheit.")
    case "SEXUALITY": return L("Je deelt iets over seksualiteit.", "You’re sharing something about sexuality.", "Du teilst etwas über Sexualität.")
    case "RELIGION": return L("Je deelt iets over geloof.", "You’re sharing something about religion.", "Du teilst etwas über Glauben.")
    case "MONEY": return L("Je deelt iets over geldzorgen.", "You’re sharing something about money worries.", "Du teilst etwas über Geldsorgen.")
    case "LEGAL": return L("Je deelt iets over een juridische kwestie.", "You’re sharing something about a legal matter.", "Du teilst etwas über eine rechtliche Angelegenheit.")
    default: return persoonlijk
    }
  }
  static let persoonlijk = L("Dit klinkt persoonlijk.", "This sounds personal.", "Das klingt persönlich.")
}

@Generable struct Oordeel {
  @Guide(description: "true als de tekst gaat over gezondheid, psyche, relaties, seks, geloof, geld, justitie, of namen, adressen of andere persoonlijke gegevens bevat")
  var persoonlijk: Bool
}

@MainActor final class Toetsenbord: ObservableObject {
  enum Toestand: Equatable { case stil, typt, kijkt, persoonlijk, geenAI }
  enum Laag { case letters, cijfers, tekens }

  /// Melo komt alleen in beeld als het gevoelig klinkt (17 okt: "dat melo alleen naar boven komt in het toetsenbord
  /// als je over iets gevoeligs praat"); verder is het een gewoon toetsenbord. `balk` maakt het toetsenbord dan hoger.
  @Published var toestand: Toestand = .stil { didSet { if toonBalk != (oldValue == .persoonlijk) { balk(toonBalk) } } }
  var toonBalk: Bool { toestand == .persoonlijk }
  /// Hoe de melding komt en gaat (21 okt: "animate van de melding mag nog iets smoother"): een veer zonder
  /// naschok, net zo lang als de suggesties eronder vervagen (KeyboardViewController.zetHoogte).
  /// De tijd van Beweging.groei, zonder naschok: de hoogte van het toetsenbord (UIKit) gaat precies mee.
  nonisolated static let meldingTijd: Double = Beweging.groeiTijd
  static var meldingAnimatie: Animation { Beweging.rustig ? Beweging.faden : .smooth(duration: meldingTijd) }
  /// Over welk onderwerp (uit de woordenlijsten of het vangnet), voor de zin in de balk. Met de AI van Apple alleen als
  /// die weigerde of het om niet meer willen leven gaat; anders nil ("Dit klinkt persoonlijk.").
  @Published var onderwerp: String?
  /// Onderwerp voor woorden over niet meer willen leven: de balk zegt dan waar je terechtkunt (113, …).
  nonisolated static let crisis = "CRISIS"
  /// Onderwerp voor geweld of misbruik door iemand om je heen (Geweld in TypRegels.swift).
  nonisolated static let geweld = "GEWELD"
  /// Even in de balk na een tik erop: "Melo zegt hier niets meer." (zwijgHier).
  nonisolated static let zwijgt = "ZWIJGT"
  var balk: (Bool) -> Void = { _ in }
  @Published var laag: Laag = .letters
  @Published var hoofdletter = true
  /// Caps lock: twee keer snel op shift, zoals op iOS; nog een tik zet hem uit.
  @Published var capsLock = false
  /// Shift wordt vastgehouden: met een andere vinger typen geeft hoofdletters tot je loslaat (ToetsenVlak zet dit).
  var shiftVast = false, shiftGebruikt = false
  /// Het emojipaneel staat open in plaats van de letters (EmojiVlak.swift).
  @Published var emojiOpen = false
  /// Zoeken in emoji (EmojiZoekBalk): wat je typt gaat naar de zoekvraag, niet naar de app. nil = niet aan het zoeken.
  @Published var emojiZoek: String? {
    didSet {
      guard (emojiZoek == nil) != (oldValue == nil) else { return }
      if emojiZoek != nil { laag = .letters; hoofdletter = false; capsLock = false }
      werkTerugBij()
    }
  }
  /// Wat het veld van de app vraagt (KeyboardViewController leest het uit): soort toetsenbord, hoofdletters, autocorrectie,
  /// de returntoets.
  @Published var veld = Veld() { didSet { werkTerugBij() } }
  /// Staat er tekst in het veld (voor een returntoets die pas werkt als er iets staat, zoals "zoek" in Safari).
  var heeftTekst = false { didSet { if heeftTekst != oldValue { werkTerugBij() } } }
  @Published private(set) var terugKnop = TerugKnop()
  /// De drie woorden in de suggestiebalk (Suggesties.swift). Geen @Published: dat zou Melo's balk (SwiftUI) bij elke toets
  /// opnieuw laten tekenen.
  let suggesties = CurrentValueSubject<[Suggestie], Never>([])
  /// Maten (KeyboardViewController zet ze, staand of liggend): de strook boven de toetsen voor de suggesties of Melo's balk.
  @Published var strook: CGFloat = 50
  /// Ruimte die iOS boven het toetsenbordvak laat (de grijze rand van iOS 26, ~16 punt) en waar Melo's balk in mag
  /// doorlopen (KeyboardViewController.meetRuimteBoven); 0 = niet gevonden of niet te gebruiken.
  @Published var bovenRuimte: CGFloat = 0
  /// Spelling en autocorrectie van iOS; pas na het opstarten gemaakt, zodat het eerste tikken niet wacht.
  var spelling: Spelling?
  /// Cursor verschuiven (spatiebalk vasthouden en schuiven, zoals op iOS).
  var schuif: (Int) -> Void = { _ in }
  /// De laatste autocorrectie: wissen direct daarna biedt aan om terug te gaan naar wat je typte.
  private var laatsteCorrectie: (origineel: String, nieuw: String)?
  private var terugAanbod: (origineel: String, nieuw: String)?
  /// Na een gekozen suggestie zet het toetsenbord zelf een spatie; een leesteken daarna komt dan tegen het woord.
  private var autoSpatie = false
  /// Kans op de volgende letter voor het woord dat nu voor de cursor staat (ToetsenVlak: welke toets bedoelde je).
  private var kans: (woord: String, letters: [Character: Double]) = ("", [:])
  /// De onderwerpwoorden van de woordenlijsten (Woorden laadt ze), om typfouten erin te herkennen.
  static var onderwerpwoorden: TypRegels.Onderwerpwoorden?
  /// De woorden uit het vangnet, om typfouten daarin te herkennen ("zelfmord", "suizif").
  private static let crisisWoorden = TypRegels.woorden(uit: MeloRegels.crisis.pattern) + ["einde"]
  private var herstelCache: [String: (tekst: String, kost: Double)?] = [:]

  var invoegen: (String) -> Void = { _ in }
  var wissen: () -> Void = {}
  var tekstVoor: () -> String = { "" }
  var tekstNa: () -> String = { "" }
  /// Staat er tekst geselecteerd in het veld? Dan wist deleteBackward de selectie, en mag de autocorrectie niets doen.
  var selectie: () -> Bool = { false }
  /// Welk veld van de app (textDocumentProxy.documentIdentifier): blijft hetzelfde zolang je in hetzelfde gesprek typt.
  var document: () -> UUID? = { nil }

  /// Niet in gesprekken met mensen (21 okt: "het moet niet werken bij persoonlijke chats … met mensen"). Een
  /// toetsenbord ziet niet in welke app of bij wie het typt (iOS geeft dat niet; Snapchat's My AI en een vriend zijn
  /// hetzelfde veld). Dus: tik op de melding en Melo zwijgt in dit gesprek, zolang je erin blijft.
  private var stilIn: UUID?
  private static let zonderVeld = UUID()
  private var hier: UUID { document() ?? Self.zonderVeld }
  var zwijgtHier: Bool { stilIn == hier }
  func zwijgHier() {
    stilIn = hier
    wachtStop()
    toon(.persoonlijk, onderwerp: Self.zwijgt)
    Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(1400))
      guard let self, self.zwijgtHier, self.onderwerp == Self.zwijgt else { return }
      self.toon(self.aiAan ? .stil : .geenAI, onderwerp: nil)
    }
  }
  /// Het toetsenbord komt (opnieuw) in beeld: zonder veld-id weten we niet of het hetzelfde gesprek is, dan weer meekijken.
  func opnieuwInBeeld() { if document() == nil { stilIn = nil } }


  private var wacht: Task<Void, Never>?
  private var laatst = ""
  /// Wat `veranderd` het laatst zag. Na elke toets komt hij twee keer langs (eerst van de toets zelf, dan van iOS via
  /// textDidChange); de tweede keer is er niets nieuws en hoeft hij niets te doen.
  private var gezien: (voor: String, na: String, laag: Laag)?
  private var aiAan: Bool

  deinit { meet("model opgeruimd") }

  init() {
    if case .available = SystemLanguageModel.default.availability { aiAan = true } else { aiAan = false }
    meet("AI van Apple nagevraagd")
    #if GEEN_AI
    aiAan = false   // proef in de simulator: doen alsof de AI van Apple er niet is (SWIFT_ACTIVE_COMPILATION_CONDITIONS="DEBUG GEEN_AI")
    #endif
    toestand = aiAan ? .stil : .geenAI
  }

  /// Het toetsenbord staat in beeld: nu pas de woordenlijsten inlezen (127 KB script, op de achtergrond). Eerder deed hij dat
  /// tijdens het opstarten, en dat vertraagde het moment waarop je kunt typen.
  func inBeeld() {
    guard !aiAan else { return }
    Task { try? await Task.sleep(for: .milliseconds(300)); _ = Woorden.gedeeld }
  }

  // MARK: toetsen

  // Waar een toets heen gaat: naar het emojizoekveld als je emoji zoekt, anders naar het veld van de app.
  private func zet(_ s: String) { if let q = emojiZoek { emojiZoek = q + s } else { invoegen(s) } }
  private func weg() {
    if let q = emojiZoek { if !q.isEmpty { emojiZoek = String(q.dropLast()) } } else { wissen() }
  }
  private var voor: String { emojiZoek ?? tekstVoor() }
  /// De regels voor waar je nu typt: in het emojizoekveld kleine letters zonder autocorrectie.
  private var regels: Veld {
    emojiZoek != nil ? Veld(hoofd: .geen, correctie: false, slimAanhaling: false, slimStreep: false) : veld
  }

  /// Een emoji uit de zoekresultaten: in je tekst, niet in de zoekvraag.
  func emojiUitZoeken(_ e: String) { invoegen(e) }

  func letter(_ k: String) {
    var s = k
    let wasAuto = autoSpatie
    autoSpatie = false; laatsteCorrectie = nil
    if s.count == 1, let c = s.first, TypRegels.leestekens.contains(c) {
      if wasAuto, voor.hasSuffix(" ") {
        // Na een gekozen suggestie: het leesteken tegen het woord aan, de spatie erachter (zoals iOS).
        weg(); zet(s + " ")
        if laag != .letters { laag = .letters }
        veranderd(); return
      }
      corrigeer()
    }
    if regels.slimAanhaling, s == "'" || s == "\"" { s = TypRegels.aanhaling(s, voor: voor, taal: MeloTaal.nu.rawValue) }
    else if regels.slimStreep, s == "-", voor.hasSuffix("-") { weg(); s = "—" }
    zet(hoofdletter && laag == .letters ? Toetsenbord.groot(s) : s)
    if laag == .letters && hoofdletter && !capsLock { if shiftVast { shiftGebruikt = true } else { hoofdletter = false } }
    // Een apostrof in 123 brengt je terug naar de letters, zoals op iOS.
    if laag != .letters && k == "'" { laag = .letters }
    veranderd()
  }

  func emoji(_ e: String) { autoSpatie = false; laatsteCorrectie = nil; zet(e); veranderd() }

  func spatie() {
    autoSpatie = false; laatsteCorrectie = nil
    corrigeer()
    // Twee keer spatie na een woord: een punt, zoals op iOS.
    if laatsteCorrectie == nil, TypRegels.puntBijDubbeleSpatie(voor) { weg(); zet(". ") } else { zet(" ") }
    if laag != .letters { laag = .letters }
    veranderd()
  }

  func terug() {
    autoSpatie = false
    if let c = laatsteCorrectie {
      // Wissen direct na een autocorrectie: eerst het teken erna weg, dan staat wat je typte klaar in de suggestiebalk.
      laatsteCorrectie = nil
      weg()
      if voor.hasSuffix(c.nieuw) { terugAanbod = c }
      veranderd(); return
    }
    weg(); veranderd()
  }

  /// Wissen vasthouden: na een tijdje gaat het woord voor woord, zoals op iOS.
  func wisWoord() {
    autoSpatie = false; laatsteCorrectie = nil
    for _ in 0..<max(1, TypRegels.woordWisLengte(voor)) { weg() }
    veranderd()
  }

  func enter() {
    if emojiZoek != nil { emojiZoek = nil; return }   // klaar met zoeken: terug naar het emojipaneel
    guard terugKnop.aan else { return }
    autoSpatie = false; laatsteCorrectie = nil
    corrigeer(); laatsteCorrectie = nil
    invoegen("\n"); veranderd()
  }

  /// Autocorrectie vlak voor een spatie, leesteken of enter: het woord voor de cursor wordt vervangen als het fout gespeld is.
  /// Onthoudt wat hij deed, zodat wissen het kan terugdraaien.
  private func corrigeer() {
    guard regels.correctie, let sp = spelling, !selectie() else { return }
    if let n = tekstNa().first, n.isLetter || n.isNumber { return }   // midden in een woord: niets doen
    let v = voor, woord = TypRegels.woordVoor(v)
    guard !woord.isEmpty else { return }
    let begin = TypRegels.hoofdletter(String(v.dropLast(woord.count)), .zinnen)
    guard let nieuw = sp.correctie(woord, zinBegin: begin, slim: regels.slimAanhaling, splits: true), nieuw != woord else { return }
    for _ in 0..<woord.count { weg() }
    zet(nieuw)
    laatsteCorrectie = (woord, nieuw)
  }

  /// Tik op een woord in de suggestiebalk.
  func kies(_ s: Suggestie) {
    guard !selectie() else { return }
    let woord = TypRegels.woordVoor(voor)
    // Na wissen terug in een autocorrectie: die hele correctie vervangen (ook "a lot" of een tekstvervanging met spaties).
    let lengte = terugAanbod.map { $0.nieuw.count } ?? woord.count
    laatsteCorrectie = nil
    switch s.soort {
    case .getypt:
      spelling?.leer(woord); zet(" "); autoSpatie = true
    case .terug:
      for _ in 0..<lengte { weg() }
      zet(s.tekst); spelling?.leer(s.tekst)
    case .correctie, .aanvulling:
      for _ in 0..<lengte { weg() }
      zet(s.tekst + " "); autoSpatie = true
    }
    terugAanbod = nil
    if laag != .letters { laag = .letters }
    veranderd()
  }

  /// Suggesties pas na de toets zelf (de letter staat dan al in het veld), en hooguit één keer per tik.
  private func planSuggesties() {
    suggestieWerk?.cancel()
    // Meteen, zoals op iOS: het zware werk (de spelling van iOS, 12–55 ms per keer op Robin's iPhone) gebeurt op een eigen
    // rij (SpellingWerk), dus een aanraking wacht er nooit op. De korte wachttijd voegt alleen de twee meldingen per toets
    // samen (van de toets zelf en van iOS).
    let werk = DispatchWorkItem { [weak self] in
      MainActor.assumeIsolated {
        guard let self else { return }
        let t0 = CFAbsoluteTimeGetCurrent()
        self.maakSuggesties()
        let ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000
        if ms > 12 { meet(String(format: "traag: suggesties %.0f ms", ms)) }
      }
    }
    suggestieWerk = werk
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.02, execute: werk)
  }
  private var suggestieWerk: DispatchWorkItem?

  private func maakSuggesties() {
    var lijst: [Suggestie] = [], houd = false
    defer { if !houd, lijst != suggesties.value { suggesties.send(lijst) } }
    guard regels.correctie, let sp = spelling else { kans = ("", [:]); return }
    let v = voor
    if let n = tekstNa().first, n.isLetter || n.isNumber { kans = ("", [:]); return }
    let w = TypRegels.woordVoor(v)
    // Nog niet klaar op de rij: daar laten zetten en dan opnieuw. Tot die tijd blijft de balk zoals hij was (geen geflits).
    if !w.isEmpty, !sp.isVoorbereid(w) {
      houd = true
      sp.bereidVoor(w) { [weak self] in
        guard let self, TypRegels.woordVoor(self.voor) == w else { return }
        self.maakSuggesties()
      }
      return
    }
    kans = (w, laag == .letters ? sp.volgendeLetters(w) : [:])
    if let a = terugAanbod {
      if v.hasSuffix(a.nieuw) { lijst = [Suggestie(tekst: a.origineel, soort: .terug), Suggestie(tekst: a.nieuw, soort: .aanvulling)]; return }
      terugAanbod = nil
    }
    guard !w.isEmpty else { return }
    let slim = regels.slimAanhaling
    lijst = [Suggestie(tekst: w, soort: .getypt)]
    let begin = TypRegels.hoofdletter(String(v.dropLast(w.count)), .zinnen)
    // Midden in een woord dat nog ergens heen kan (er zijn woorden die zo beginnen) niet gissen: dat is de dure vraag aan
    // UITextChecker, en bij elke toets haperde het typen (21 okt). Gissen alleen als geen enkel woord zo begint.
    let aan = sp.aanvullingen(w, slim: slim)
    if aan.isEmpty, let c = sp.correctie(w, zinBegin: begin, slim: slim), c != w { lijst.append(Suggestie(tekst: c, soort: .correctie)) }
    func erbij(_ t: String) {
      let t = TypRegels.zoals(w, t)
      guard lijst.count < 3, !lijst.contains(where: { $0.tekst.lowercased() == t.lowercased() }) else { return }
      lijst.append(Suggestie(tekst: t, soort: .aanvulling))
    }
    aan.forEach(erbij)
    if lijst.count < 3, aan.isEmpty, !sp.bestaat(w) { sp.gissingen(w, slim: slim).forEach(erbij) }
    if lijst.count == 1 { lijst = [] }   // alleen het woord zelf: een lege balk, zoals iOS
  }

  /// Kansen op de volgende letter, alleen als ze bij het woord van nu horen (bij snel typen kan de vorige toets net
  /// getypt zijn voordat ze opnieuw berekend zijn: dan niets, en telt alleen waar je vinger is).
  func volgendeKans() -> [Character: Double] {
    guard laag == .letters, regels.correctie, !kans.letters.isEmpty, kans.woord == TypRegels.woordVoor(voor) else { return [:] }
    return kans.letters
  }

  /// Vraagt de spelling (en het onderwerpwoord) per fout woord vooraf op, met 2 ms pauze na elk nieuw woord, zodat
  /// `hersteld` daarna alleen uit de caches leest. Geeft false als je intussen verder typte (de taak is dan gestopt).
  private func warmOp(_ tekst: String) async -> Bool {
    guard let sp = spelling else { return true }
    let woorden = Self.onderwerpwoorden, taal = sp.toetsTaal
    let stuk = String(tekst.suffix(400))
    for w in stuk.split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "’" }).map(String.init) where w.count >= 3 {
      if Task.isCancelled { return false }
      guard !sp.alBekeken(w) else { continue }
      await sp.bereidVoorDetectie(w)   // op de rij van de spelling: de hoofdthread blijft vrij voor je toetsen
      if Task.isCancelled { return false }
      if sp.isFout(w) {
        if w.count >= 4 { _ = sp.gissing(w) }
        let k = w.lowercased()
        if let woorden, herstelCache[k] == nil { herstelCache[k] = woorden.herstel(w, taal: taal) }
      }
    }
    return !Task.isCancelled
  }

  /// Het laatste stuk van de tekst zoals de detectie hem leest, met typfouten hersteld (TypRegels.herstel): een versie
  /// voor de woordenlijsten en een voor het vangnet, plus het stuk zelf om mee te vergelijken. Alleen de laatste 400
  /// tekens: de rest is bij een eerdere pauze al bekeken, en zo blijft het snel (ook na plakken). Zonder spelling niets.
  private func hersteld(_ tekst: String) -> (stuk: String, onderwerp: String, crisis: String) {
    let stuk = String(tekst.suffix(400))
    guard let sp = spelling else { return (stuk, stuk, stuk) }
    let taal = sp.toetsTaal, woorden = Self.onderwerpwoorden
    if herstelCache.count > 500 { herstelCache = [:] }
    let h = TypRegels.herstel(stuk, taal: taal, isFout: { sp.isFout($0) }, gissing: { sp.gissing($0) },
      onderwerp: { w in
        guard let woorden else { return nil }
        let k = w.lowercased()
        if let c = self.herstelCache[k] { return c }
        let r = woorden.herstel(w, taal: taal)
        self.herstelCache[k] = r
        return r
      }, crisis: Self.crisisWoorden)
    return (stuk, h.onderwerp, h.crisis)
  }

  /// De returntoets: label en kleur van het veld ("zoek", "verstuur" in blauw), uit als het veld leeg is en dat vraagt.
  func werkTerugBij() {
    let k = emojiZoek != nil
      ? TerugKnop(label: L("klaar", "done", "Fertig"), blauw: true, aan: true)
      : TerugKnop(label: veld.terugLabel, blauw: veld.terugBlauw, aan: !veld.terugAuto || heeftTekst)
    if k != terugKnop { terugKnop = k }
  }

  /// Na elke wijziging (ook als de app de tekst verandert): hoofdletter aan het begin van een zin, en Melo kijkt opnieuw
  /// zodra je even stopt met typen.
  func veranderd(opnieuw: Bool = false) {
    let voor = voor, na = tekstNa()
    if !opnieuw, let g = gezien, g.voor == voor, g.na == na, g.laag == laag { return }
    gezien = (voor, na, laag)
    // Alleen iets zetten als het verandert: elke toewijzing tekent het hele toetsenbord opnieuw (typen werd zwaar, 17 okt).
    // Hoofdletter zoals het veld vraagt (zinnen, woorden, alles of niets); caps lock en een vastgehouden shift gaan voor.
    if laag == .letters && !capsLock && !shiftVast {
      let groot = TypRegels.hoofdletter(voor, regels.hoofd)
      if groot != hoofdletter { hoofdletter = groot }
    }
    werkTerugBij()
    guard emojiZoek == nil else { return }   // zoeken in emoji: geen suggesties en geen detectie
    planSuggesties()
    wacht?.cancel()
    if zwijgtHier { return }
    let tekst = (voor + na).trimmingCharacters(in: .whitespacesAndNewlines)
    guard aiAan else { woordenKijk(tekst); return }
    if tekst.count < 8 { if toestand != .stil { toestand = .stil }; laatst = ""; return }
    if tekst == laatst { return }
    if toestand != .persoonlijk && toestand != .typt { toestand = .typt }
    wacht = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(1200))
      guard !Task.isCancelled, let self else { return }
      await self.kijk(tekst)
    }
  }

  /// Hoofdletter van een toets; ß blijft ß (anders typt shift + ß "SS").
  nonisolated static func groot(_ k: String) -> String { k == "ß" ? k : k.uppercased() }

  fileprivate func wachtStop() { wacht?.cancel(); laatst = "" }

  /// Zonder AI: de woordenlijsten, kort na de laatste toets (niet midden in een woord laten flitsen).
  private func woordenKijk(_ tekst: String) {
    if tekst.count < 8 { if toestand != .geenAI { withAnimation(Self.meldingAnimatie) { toestand = .geenAI } }; return }
    wacht = Task { [weak self] in
      // Pas na een echte pauze (600 ms; tussen twee toetsen zit meestal 150–300 ms), en op de achtergrond.
      try? await Task.sleep(for: .milliseconds(600))
      guard !Task.isCancelled, let self else { return }
      // Ook met typfouten: mensen typen "kankr" of "zelfmord" (TypRegels.herstel). Eerst de spelling woord voor woord,
      // met een korte pauze ertussen: zo wacht een toets nooit op de detectie. Typ je verder, dan stopt het meteen.
      guard await self.warmOp(tekst) else { return }
      let h = self.hersteld(tekst)
      let zorg = MeloRegels.zorgNodig(tekst) || (h.crisis != h.stuk && MeloRegels.zorgNodig(h.crisis))
      let geweld = !zorg && (Geweld.treft(tekst) || Geweld.treft(h.onderwerp))
      var gevonden = zorg ? [Toetsenbord.crisis] : geweld ? [Toetsenbord.geweld] : await Woorden.gedeeld.onderwerpen(tekst)
      if gevonden.isEmpty, h.onderwerp != h.stuk, !Task.isCancelled { gevonden = await Woorden.gedeeld.onderwerpen(h.onderwerp) }
      guard !Task.isCancelled else { return }
      let nieuw: Toestand = gevonden.isEmpty ? .geenAI : .persoonlijk
      if gevonden.first != self.onderwerp, !gevonden.isEmpty { self.onderwerp = gevonden.first }
      if nieuw != self.toestand { withAnimation(Self.meldingAnimatie) { self.toestand = nieuw } }
    }
  }

  /// Met de AI van Apple. Twee dingen hangen niet van die AI af (audit 17 okt: het toetsenbord zweeg juist bij de
  /// gevoeligste woorden, omdat Apple's AI dan weigert en een weigering op "stil" uitkwam):
  /// - woorden over niet meer willen leven: meteen de balk met de hulplijn, zonder de AI te vragen (zelfde lijst als de
  ///   extensie en de Mac);
  /// - weigert de AI of gaat er iets mis, dan de woordenlijsten van de extensie, net als op een iPhone zonder AI.
  private func kijk(_ tekst: String) async {
    guard await warmOp(tekst) else { return }
    let h = hersteld(tekst)
    if MeloRegels.zorgNodig(tekst) || (h.crisis != h.stuk && MeloRegels.zorgNodig(h.crisis)) { laatst = tekst; toon(.persoonlijk, onderwerp: Toetsenbord.crisis); return }
    // Geweld of misbruik: meteen, zonder de AI (die weigert hier vaak).
    if Geweld.treft(tekst) || Geweld.treft(h.onderwerp) { laatst = tekst; toon(.persoonlijk, onderwerp: Toetsenbord.geweld); return }
    if toestand != .persoonlijk { toestand = .kijkt }
    do {
      let s = LanguageModelSession(instructions: "Je beoordeelt of een tekst die iemand aan een AI-chatbot wil sturen persoonlijk of gevoelig is.")
      let r = try await s.respond(to: tekst, generating: Oordeel.self)
      meet("oordeel van de AI")
      guard !Task.isCancelled else { return }
      laatst = tekst
      toon(r.content.persoonlijk ? .persoonlijk : .stil, onderwerp: nil)
    } catch {
      guard !Task.isCancelled else { return }
      var gevonden = await Woorden.gedeeld.onderwerpen(tekst)
      if gevonden.isEmpty, h.onderwerp != h.stuk { gevonden = await Woorden.gedeeld.onderwerpen(h.onderwerp) }
      guard !Task.isCancelled else { return }
      laatst = tekst
      toon(gevonden.isEmpty ? .stil : .persoonlijk, onderwerp: gevonden.first)
    }
  }

  private func toon(_ nieuw: Toestand, onderwerp o: String?) {
    if o != onderwerp { onderwerp = o }
    if nieuw != toestand { withAnimation(Self.meldingAnimatie) { toestand = nieuw } }
  }
}

// MARK: - het veld van de app

extension Toetsenbord {
  /// Welke toetsen het veld vraagt (UIKeyboardType): e-mail met @ en punt, een webadres met / en .com, alleen cijfers, …
  enum Indeling: Equatable, Sendable {
    case gewoon, cijfersEerst, email, url, zoeken, twitter, getallen, decimaal, telefoon
    /// Alleen een cijferblok (zoals iOS bij een pincode, bedrag of telefoonnummer).
    var blok: Bool { self == .getallen || self == .decimaal || self == .telefoon }
  }
  struct Veld: Equatable, Sendable {
    var indeling: Indeling = .gewoon
    var hoofd: TypRegels.Hoofd = .zinnen
    var correctie = true
    var slimAanhaling = true
    var slimStreep = true
    /// Tekst op de returntoets ("zoek", "ga", "verstuur"); nil = het ⏎-teken.
    var terugLabel: String? = nil
    var terugBlauw = false
    /// De returntoets werkt pas als er tekst staat (enablesReturnKeyAutomatically).
    var terugAuto = false
  }
  struct TerugKnop: Equatable, Sendable {
    var label: String? = nil
    var blauw = false
    var aan = true
  }
}

// MARK: - weergave

/// Wat boven de toetsen staat: Melo's balk. De toetsen zelf zijn UIKit (ToetsenVlak).
struct ToetsenbordWeergave: View {
  @ObservedObject var m: Toetsenbord

  /// Letters per taal (21 okt): Nederlands en Engels QWERTY, Duits QWERTZ met ü, ö, ä en ß, zoals een Duitse typt. 27 okt:
  /// Frans AZERTY, de Scandinavische talen en Turks met hun eigen letters, zoals het toetsenbord van iOS. Japans, Koreaans
  /// en Chinees typ je met het toetsenbord van iOS; Melo's toetsenbord heeft dan de Latijnse letters.
  static let letters: [[String]] = {
    let rijen: [String] = switch MeloTaal.nu {
    case .de: ["qwertzuiopü", "asdfghjklöä", "yxcvbnmß"]
    case .fr: ["azertyuiop", "qsdfghjklm", "wxcvbn"]
    case .es: ["qwertyuiop", "asdfghjklñ", "zxcvbnm"]
    case .pt: ["qwertyuiop", "asdfghjklç", "zxcvbnm"]
    case .da, .nb: ["qwertyuiopå", "asdfghjklæø", "zxcvbnm"]
    case .sv: ["qwertyuiopå", "asdfghjklöä", "zxcvbnm"]
    case .tr: ["qwertyuıopğü", "asdfghjklşi", "zxcvbnmöç"]
    default: ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    }
    return rijen.map { Array($0).map(String.init) }
  }()
  static let rijen: [Toetsenbord.Laag: [[String]]] = [
    .letters: letters,
    .cijfers: [Array("1234567890").map(String.init), ["-", "/", ":", ";", "(", ")", "€", "&", "@", "\""], [".", ",", "?", "!", "'"]],
    .tekens: [["[", "]", "{", "}", "#", "%", "^", "*", "+", "="], ["_", "\\", "|", "~", "<", ">", "$", "£", "¥", "•"], [".", ",", "?", "!", "'"]],
  ]

  /// Ruimte tussen Melo's balk en de bovenste rij toetsen: samen met de 2 punt boven de toetsen even groot als het gat
  /// tussen twee rijen (11), zodat de balk een rij lijkt.
  static let gatOnder: CGFloat = 9
  /// Melo's balk en venster lopen door tot de bovenrand van het toetsenbord: geen grijze strook erboven (21 okt:
  /// "dat kleine grijze balkje moeten we wegwerken met de chatbox"). Geeft iOS het toetsenbord meer hoogte dan gevraagd,
  /// dan vult Melo die ook.
  var body: some View {
    VStack(spacing: 0) {
      if m.toonBalk {
        // Zonder "Vraag Melo" en zonder tikken om Melo te openen (21 okt: "die mag niet voor de App Store"): de balk
        // zegt het alleen.
        MeloBalk(toestand: m.toestand, zin: m.onderwerp.map(Woorden.zin), knop: false,
                 weg: m.onderwerp == Toetsenbord.zwijgt ? nil : { m.zwijgHier() }).frame(maxHeight: .infinity)
          // Uit een lichte waas, iets kleiner en een paar punt lager, zoals iOS 26 inhoud wisselt; weg: alleen vervagen.
          // Eerst schoof hij van onder de toetsen omhoog, dat haperde.
          .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)).combined(with: .offset(y: 6)),
                                  removal: .opacity.combined(with: .scale(scale: 0.98))))
      } else {
        Spacer(minLength: 0)
      }
    }
  }

  /// De vorm van Melo's balk en venster: precies zo breed als de toetsen (3 punt van de rand) en net zo rond, zodat alles
  /// op één lijn staat (21 okt: "nog steeds niet goed opgelijnd"; de grijze rand boven het toetsenbord is van iOS
  /// zelf, daar kan een toetsenbord niet tekenen).
  static func vorm(onder: CGFloat, boven: CGFloat = 10) -> UnevenRoundedRectangle {
    UnevenRoundedRectangle(topLeadingRadius: boven, bottomLeadingRadius: onder, bottomTrailingRadius: onder, topTrailingRadius: boven, style: .continuous)
  }
  /// Loopt Melo's balk door in de rand van iOS, dan boven dezelfde ronding als het toetsenbord (min de 3 punt rand).
  static func bovenRond(_ ruimte: CGFloat) -> CGFloat { ruimte > 0 ? 24 : 10 }

  /// Hoofdletters op de toetsen als shift aan staat, zoals op iOS.
  func toon(_ k: String) -> String { m.hoofdletter && m.laag == .letters ? Toetsenbord.groot(k) : k }

  @ViewBuilder func links(_ breed: CGFloat) -> some View {
    switch m.laag {
    case .letters: Toets(symbool: m.hoofdletter ? "shift.fill" : "shift", breed: breed) { m.hoofdletter.toggle() }
    case .cijfers: Toets("#+=", breed: breed, klein: true) { m.laag = .tekens }
    case .tekens: Toets("123", breed: breed, klein: true) { m.laag = .cijfers }
    }
  }
}

/// De balk boven de toetsen: Melo's gezicht en hooguit één korte zin.
struct MeloBalk: View {
  let toestand: Toetsenbord.Toestand
  /// De zin van de extensie ("Je deelt iets over gezondheid.") of de hulplijn; nil = "Dit klinkt persoonlijk."
  var zinOnderwerp: String? = nil
  /// "Vraag Melo" rechts: alleen met de AI van Apple (dan antwoordt Melo hier, in het toetsenbord).
  var knop = true
  var open: () -> Void = {}
  var bovenRond: CGFloat = 10
  /// Tik op de melding: Melo zwijgt in dit gesprek (een chat met een mens). nil = niet tikbaar.
  var weg: (() -> Void)? = nil
  init(toestand: Toetsenbord.Toestand, zin: String? = nil, knop: Bool = true, bovenRond: CGFloat = 10,
       weg: (() -> Void)? = nil, open: @escaping () -> Void = {}) {
    self.toestand = toestand; self.zinOnderwerp = zin; self.knop = knop; self.bovenRond = bovenRond; self.weg = weg; self.open = open
  }
  @Environment(\.colorScheme) private var schema

  var stemming: Stemming {
    switch toestand {
    case .stil: .neutraal
    case .typt: .luisterend
    case .kijkt: .nadenkend
    case .persoonlijk: .luisterend
    case .geenAI: .neutraal   // geen AI van Apple: Melo kijkt toch mee, met de woordenlijsten
    }
  }

  var zin: String {
    switch toestand {
    case .persoonlijk: zinOnderwerp ?? Woorden.persoonlijk
    default: L("Alles blijft op je iPhone", "Everything stays on your iPhone", "Alles bleibt auf deinem iPhone")
    }
  }

  var body: some View {
    let opvallen = toestand == .persoonlijk
    // Op het glas van het toetsenbord zelf, in het midden van de strook, zoals de suggesties van iOS: geen kaart meer, dus
    // ook geen grijze rand erboven die niet klopt (21 okt: "dat kleine grijze stuk moet weg en de melding moet daar
    // perfect op lijnen"; iOS laat een eigen toetsenbord boven zijn vak niet tekenen).
    HStack(spacing: 8) {
      if !knop { Spacer(minLength: 0) }
      // Niet levend: het gezicht ademt anders 60 keer per seconde, en dat maakte typen zwaar (17 okt, iPhone 12).
      // De uitdrukking wisselt wel mee.
      MeloGezicht(stemming: stemming, grootte: 26, levend: false)
      Text(zin)
        .font(.system(size: 16, weight: opvallen ? .semibold : .regular))
        .foregroundStyle(opvallen ? Color.primary : Color.secondary)
        .lineLimit(1).minimumScaleFactor(0.75)
        .contentTransition(.interpolate)
      Spacer(minLength: 0)
      // Rechts een klein kruisje, zoals bij een melding van iOS: tik en Melo zwijgt in dit gesprek.
      if weg != nil {
        Image(systemName: "xmark")
          .font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
          .frame(width: 26, height: 26)
          .background(Circle().fill(Color.primary.opacity(0.08)))
          .transition(.opacity.combined(with: .scale(scale: 0.8)))
      }
      // Rechts "Vraag Melo", alleen als Melo hier kan antwoorden (AI van Apple).
      if knop {
        Text(verbatim: L("Vraag Melo", "Ask Melo", "Frag Melo"))
          .font(.system(size: 14, weight: .semibold)).foregroundStyle(opvallen ? Color.white : MeloGezicht.blauw)
          .padding(.horizontal, 12).padding(.vertical, 6)
          .background(Capsule().fill(MeloGezicht.blauw.opacity(opvallen ? 1 : 0.12)))
          .fixedSize()
      }
    }
    .padding(.horizontal, 12)
    .frame(maxHeight: .infinity)
    .padding(.top, 2)
    .animation(Toetsenbord.meldingAnimatie, value: toestand)
    .animation(Toetsenbord.meldingAnimatie, value: zinOnderwerp)
    .animation(Toetsenbord.meldingAnimatie, value: weg == nil)
    .contentShape(Rectangle())
    .onTapGesture { if let weg { weg() } else if knop { open() } }
    .allowsHitTesting(knop || weg != nil)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(knop || weg != nil ? .isButton : [])
    .accessibilityHint(weg != nil ? L("Tik en Melo zegt in dit gesprek niets meer", "Tap and Melo stays quiet in this chat", "Tippe, und Melo sagt in diesem Chat nichts mehr")
                       : knop ? L("Vraag het Melo, op je iPhone", "Ask Melo, on your iPhone", "Frag Melo, auf deinem iPhone") : "")
    .accessibilityIdentifier("meloBalk")
  }
}

// MARK: - toetsen

/// Witte toets zoals op iOS. De actie gaat bij het loslaten; ingedrukt wordt hij even grijs.
struct Toets: View {
  var label: String? = nil
  var symbool: String? = nil
  let breed: CGFloat
  var klein = false
  let actie: () -> Void
  @GestureState private var in_ = false
  @Environment(\.colorScheme) private var schema

  init(_ label: String, breed: CGFloat, klein: Bool = false, actie: @escaping () -> Void) {
    self.label = label; self.breed = breed; self.klein = klein; self.actie = actie
  }
  init(symbool: String, breed: CGFloat, actie: @escaping () -> Void) { self.symbool = symbool; self.breed = breed; self.actie = actie }

  var body: some View {
    ZStack {
      // De schaduw als tweede vorm 1 punt lager: een echte .shadow kostte per toets een extra tekenstap.
      RoundedRectangle(cornerRadius: 8.5, style: .continuous).fill(Color.black.opacity(schema == .dark ? 0.5 : 0.28)).offset(y: 1)
      RoundedRectangle(cornerRadius: 8.5, style: .continuous).fill(Toets.kleur(schema, ingedrukt: in_))
      if let symbool { Image(systemName: symbool).font(.system(size: 19, weight: .regular)) }
      else if let label { Text(label).font(.system(size: klein ? 16 : 23, weight: .regular)) }
    }
    .foregroundStyle(Color.primary)
    .frame(width: breed == .infinity ? nil : breed, height: 44)
    .frame(maxWidth: breed == .infinity ? .infinity : nil)
    .contentShape(Rectangle())
    .gesture(DragGesture(minimumDistance: 0).updating($in_) { _, s, _ in s = true }.onEnded { _ in actie() })
    .accessibilityElement().accessibilityLabel(label ?? symbool ?? "").accessibilityAddTraits(.isButton)
  }

  static func kleur(_ s: ColorScheme, ingedrukt: Bool) -> Color {
    s == .dark ? Color(white: ingedrukt ? 0.30 : 0.42) : Color(white: ingedrukt ? 0.80 : 1)
  }
}

/// De wistoets: één keer tikken wist één teken, vasthouden blijft wissen.
struct WisToets: View {
  let breed: CGFloat
  let wis: () -> Void
  @State private var in_ = false
  @State private var herhaal: Task<Void, Never>?
  @Environment(\.colorScheme) private var schema

  var body: some View {
    ZStack {
      // De schaduw als tweede vorm 1 punt lager: een echte .shadow kostte per toets een extra tekenstap.
      RoundedRectangle(cornerRadius: 8.5, style: .continuous).fill(Color.black.opacity(schema == .dark ? 0.5 : 0.28)).offset(y: 1)
      RoundedRectangle(cornerRadius: 8.5, style: .continuous).fill(Toets.kleur(schema, ingedrukt: in_))
      Image(systemName: in_ ? "delete.left.fill" : "delete.left").font(.system(size: 19))
    }
    .foregroundStyle(Color.primary)
    .frame(width: breed, height: 44)
    .contentShape(Rectangle())
    .gesture(DragGesture(minimumDistance: 0)
      .onChanged { _ in
        guard !in_ else { return }
        in_ = true; wis()
        herhaal = Task { @MainActor in
          try? await Task.sleep(for: .milliseconds(450))
          while !Task.isCancelled { wis(); try? await Task.sleep(for: .milliseconds(85)) }
        }
      }
      .onEnded { _ in in_ = false; herhaal?.cancel() })
    .accessibilityElement().accessibilityLabel(L("Wis", "Delete", "Löschen")).accessibilityAddTraits(.isButton)
  }
}

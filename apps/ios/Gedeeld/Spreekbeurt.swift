// Het spraakgesprek als toestanden, zonder microfoon (af-spraak, 8 nov 2026; FUNCTIES-8NOV groep 1: "geen echt spraakgesprek
// zoals ChatGPT Voice"). Eén knop start het gesprek. Melo luistert, hoort aan de stilte dat je klaar bent, stuurt je vraag
// door de gewone route van de chat, leest het antwoord voor en luistert weer. Praat je terwijl Melo spreekt, dan stopt Melo.
//
// Dit bestand beslist alleen: welke stand, en wat er moet gebeuren (Effect). Het geluid zelf (microfoon, herkenner, stem)
// zit in App/Spraakgesprek.swift. Zo is de beurtlogica te toetsen zonder microfoon: toets-spreekbeurt.sh.
//
// Vaste regels, met een toets per regel:
// - Een vraag gaat één keer weg. Alleen de overgang luistert → denkt stuurt, met een nieuw beurtnummer; een antwoord dat
//   niet bij de beurt van nu hoort, telt niet.
// - Een kaart die iets doet (in je agenda zetten, lampen) wacht op een tik of op een gesproken "ja" of "nee". Iets anders
//   zeggen voert niets uit. Een kaart die alleen met een tik kan (een mail of bericht versturen) krijgt nooit een "ja".
// - 30 seconden niets gehoord: het gesprek stopt met een zin.
// - Scherm op slot of Melo weg (af-schermuit, 8 nov, docs/melo-ios/SPRAAK-SCHERM-UIT.md): het gesprek loopt door
//   (UIBackgroundModes audio). Alleen stoppen, met een gesproken zin, als het niet kan: het kleine model (MLX gebruikt de
//   GPU, en die is in de achtergrond dicht), een kaart die een tik nodig heeft (een mail), of de microfoon was nog aan het
//   starten (een opname begint alleen in de voorgrond).
import Foundation

struct Spreekbeurt: Equatable {
  enum Stand: Equatable, Sendable { case uit, start, luistert, denkt, spreekt, wachtOpKaart }

  /// Wat er na het antwoord klaarstaat.
  enum Kaart: Equatable, Sendable {
    /// Plannen, lampen, een typkaart: doet pas iets na een tik of een gesproken "ja".
    case janee
    /// Een mail of bericht: alleen jij verstuurt, met een tik. Melo zegt het en luistert verder.
    case alleenTik
  }

  enum Reden: Equatable, Sendable {
    case knop, stilte, geenMicrofoon, geenTaal, herkennerWeg, onderbroken, startFout
    /// Scherm uit met het kleine model (MLX): de GPU is in de achtergrond dicht, Melo kan dan niet nadenken.
    case kleinModel
    /// Scherm uit terwijl er een kaart staat die alleen met een tik kan (een mail of bericht nakijken en versturen).
    case kaartTik
    /// De microfoon opnieuw aanzetten lukte niet (AirPods erin of eruit met het scherm uit), of hij was nog aan het starten.
    case herstartMislukt
    /// Je zei "stop" terwijl Melo luisterde (met het scherm uit de snelste manier).
    case gezegd

    /// Melo zegt de reden hardop. Met het scherm uit zie je de zin onder de invoer niet, en een gesprek dat zonder geluid
    /// ophoudt, voelt als een microfoon die nog openstaat.
    var gesproken: Bool {
      switch self {
      case .stilte, .kleinModel, .kaartTik, .herstartMislukt, .gezegd: true
      default: false
      }
    }
  }

  /// Wat Melo zelf zegt (de tekst per taal staat in App/Spraakgesprek.swift).
  enum Zin: Equatable, Sendable { case nietVerstuurd, teLang, zegJaNee, luisterVerder }

  enum Gebeurtenis: Equatable, Sendable {
    case begin(nu: Double)
    /// De microfoon (of in de proef de nep-microfoon) staat aan.
    case microAan(nu: Double)
    /// Wat er tot nu toe in deze beurt verstaan is (alles sinds het laatste wisGehoord).
    case gehoord(String, nu: Double)
    /// Elke paar honderd milliseconden: kijkt naar stiltes en time-outs.
    case klok(nu: Double)
    case antwoord(beurt: Int, tekst: String, kaart: Kaart?, nu: Double)
    /// De chat nam de vraag niet aan (bijvoorbeeld omdat er nog iets liep).
    case nietVerstuurd(beurt: Int, nu: Double)
    case klaarMetSpreken(nu: Double)
    /// Je tikte op de kaart, of hij verdween.
    case kaartWeg(nu: Double)
    /// AirPods of koptelefoon eruit: niet doorpraten via de luidspreker, microfoon opnieuw op de nieuwe route.
    case routeWeg(nu: Double)
    /// Scherm op slot of Melo weg. `kleinModel`: het antwoord komt van MLX (GPU). `tikNodig`: er staat een mail of bericht
    /// dat je zelf moet versturen. `zin`: de instelling "Zeg het bij vergrendelen" (standaard uit).
    case achtergrond(kleinModel: Bool, tikNodig: Bool, zin: Bool, nu: Double)
    case stop(Reden)
  }

  enum Effect: Equatable, Sendable {
    case startMicro
    case stopAlles(Reden)
    /// Stuur deze vraag door de chat (Chat.stuur), met het beurtnummer voor het antwoord.
    case stuur(String, beurt: Int)
    /// Voer de kaart uit (ja) of laat hem weg (nee), met het beurtnummer voor wat daarna komt.
    case kaart(ja: Bool, beurt: Int)
    case spreek(String)
    case zeg(Zin)
    case zwijg
    /// Begin een nieuwe beurt: wat de herkenner hiervoor hoorde, telt niet meer.
    case wisGehoord
    case herstartMicro
  }

  private(set) var stand: Stand = .uit
  /// Wat er in deze beurt verstaan is.
  private(set) var gehoord = ""
  private(set) var beurt = 0
  private(set) var kaart: Kaart?
  /// Wanneer `gehoord` voor het laatst veranderde.
  private(set) var laatsteGeluid = 0.0
  /// Wanneer de stand begon.
  private(set) var sinds = 0.0
  /// Wat Melo nu voorleest: wat de microfoon daarvan terughoort, is geen onderbreking.
  private(set) var voorgelezen = ""
  /// In wachtOpKaart al één keer gezegd: "Zeg ja of nee".
  private(set) var gevraagd = false
  /// "Ik luister verder" is in dit gesprek al gezegd (één keer per gesprek).
  private(set) var slotGezegd = false

  /// Zo lang niets horen en het gesprek stopt (Robin's opdracht: "na ~30 s niets").
  static let langeStilte = 30.0
  /// Zo lang mag een antwoord duren; daarna zegt Melo dat en luistert weer.
  static let denkLimiet = 90.0
  /// Een lange zin voorlezen mag; dit is alleen een vangnet als de stem nooit "klaar" meldt.
  static let spreekLimiet = 180.0

  mutating func verwerk(_ g: Gebeurtenis) -> [Effect] {
    switch g {
    case .begin(let nu):
      guard stand == .uit else { return [] }
      self = Spreekbeurt()
      stand = .start; sinds = nu
      return [.startMicro]

    case .microAan(let nu):
      guard stand == .start else { return [] }
      naar(.luistert, nu)
      return [.wisGehoord]

    case .gehoord(let t, let nu):
      let t = t.trimmingCharacters(in: .whitespacesAndNewlines)
      switch stand {
      case .luistert, .wachtOpKaart:
        if t != gehoord { gehoord = t; laatsteGeluid = nu }
        return []
      case .spreekt:
        guard Self.onderbreekt(t, voorgelezen: voorgelezen) else { return [] }
        // Je praat terwijl Melo spreekt: Melo stopt en luistert naar wat je zegt (dat telt al mee).
        naar(kaart == .janee ? .wachtOpKaart : .luistert, nu)
        if kaart != .janee { kaart = nil }
        // "Stop" terwijl Melo spreekt: alleen zwijgen. Het gesprek stopt pas als je het nog eens zegt terwijl Melo luistert.
        if Self.stopZin(t) { return [.zwijg, .wisGehoord] }
        gehoord = t; laatsteGeluid = nu
        return [.zwijg]
      default:
        return []
      }

    case .klok(let nu):
      switch stand {
      case .luistert:
        // "Stop", "stop maar", "doei": het gesprek stopt, ook met het scherm uit.
        if Self.stopZin(gehoord), nu - laatsteGeluid >= 1.3 { return stopNu(.gezegd) }
        if Self.bruikbaar(gehoord), nu - laatsteGeluid >= Self.drempel(gehoord) {
          beurt += 1
          let vraag = gehoord
          naar(.denkt, nu)
          return [.wisGehoord, .stuur(vraag, beurt: beurt)]
        }
        // Ruis die als een woordje verstaan werd ("eh", "hm"): weg na even stil, anders bleef het staan.
        if !gehoord.isEmpty, !Self.bruikbaar(gehoord), nu - laatsteGeluid >= 2.5 {
          gehoord = ""
          return [.wisGehoord]
        }
        if nu - max(sinds, laatsteGeluid) >= Self.langeStilte { return stopNu(.stilte) }
        return []
      case .wachtOpKaart:
        if !gehoord.isEmpty, nu - laatsteGeluid >= (Self.janee(gehoord) != nil ? 0.9 : Self.drempel(gehoord)) {
          if let ja = Self.janee(gehoord) {
            beurt += 1
            kaart = nil
            naar(.denkt, nu)
            return [.wisGehoord, .kaart(ja: ja, beurt: beurt)]
          }
          if Self.bruikbaar(gehoord), !gevraagd {
            // Iets anders dan ja of nee: niets uitvoeren, één keer vragen.
            gevraagd = true
            naar(.spreekt, nu)
            voorgelezen = ""
            return [.wisGehoord, .zeg(.zegJaNee)]
          }
          gehoord = ""
          return [.wisGehoord]
        }
        if nu - max(sinds, laatsteGeluid) >= Self.langeStilte { return stopNu(.stilte) }
        return []
      case .denkt:
        guard nu - sinds >= Self.denkLimiet else { return [] }
        beurt += 1   // een te laat antwoord op de vorige beurt telt niet meer
        naar(.spreekt, nu)
        return [.zeg(.teLang)]
      case .spreekt:
        guard nu - sinds >= Self.spreekLimiet else { return [] }
        return verwerk(.klaarMetSpreken(nu: nu))
      default:
        return []
      }

    case .antwoord(let b, let tekst, let k, let nu):
      guard stand == .denkt, b == beurt else { return [] }
      let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
      kaart = k
      if t.isEmpty {
        naar(k == .janee ? .wachtOpKaart : .luistert, nu)
        if k != .janee { kaart = nil }
        return [.wisGehoord]
      }
      naar(.spreekt, nu)
      voorgelezen = t
      return [.spreek(t)]

    case .nietVerstuurd(let b, let nu):
      guard stand == .denkt, b == beurt else { return [] }
      naar(.spreekt, nu)
      return [.zeg(.nietVerstuurd)]

    case .klaarMetSpreken(let nu):
      guard stand == .spreekt else { return [] }
      if kaart == .janee { naar(.wachtOpKaart, nu) } else { kaart = nil; naar(.luistert, nu) }
      return [.wisGehoord]

    case .kaartWeg(let nu):
      guard kaart != nil || stand == .wachtOpKaart else { return [] }
      kaart = nil
      switch stand {
      case .wachtOpKaart: naar(.luistert, nu); return [.wisGehoord]
      case .spreekt: naar(.luistert, nu); return [.zwijg, .wisGehoord]
      default: return []
      }

    case .routeWeg(let nu):
      switch stand {
      case .uit, .start: return []
      case .spreekt:
        naar(kaart == .janee ? .wachtOpKaart : .luistert, nu)
        if kaart != .janee { kaart = nil }
        return [.zwijg, .herstartMicro, .wisGehoord]
      default:
        return [.herstartMicro]
      }

    case .achtergrond(let klein, let tik, let zin, let nu):
      switch stand {
      case .uit: return []
      // De microfoon was nog niet aan: vanuit de achtergrond start iOS geen opname (SPRAAK-SCHERM-UIT.md, B4).
      case .start: return stopNu(.herstartMislukt)
      default: break
      }
      if klein { return stopNu(.kleinModel) }
      if tik || kaart == .alleenTik { return stopNu(.kaartTik) }
      // Doorgaan. Alleen als Melo stil luistert en je niets aan het zeggen bent: één korte zin, één keer per gesprek.
      guard zin, !slotGezegd, stand == .luistert, gehoord.isEmpty else { return [] }
      slotGezegd = true
      naar(.spreekt, nu)
      return [.wisGehoord, .zeg(.luisterVerder)]

    case .stop(let r):
      guard stand != .uit else { return [] }
      return stopNu(r)
    }
  }

  private mutating func naar(_ s: Stand, _ nu: Double) {
    stand = s; sinds = nu; laatsteGeluid = nu; gehoord = ""; voorgelezen = ""
    if s != .wachtOpKaart && s != .spreekt { gevraagd = false }
  }

  private mutating func stopNu(_ r: Reden) -> [Effect] {
    stand = .uit; kaart = nil; gehoord = ""; voorgelezen = ""
    return [.zwijg, .stopAlles(r)]
  }

  // MARK: woorden

  private static func woorden(_ t: String) -> [String] {
    t.lowercased()
      .replacingOccurrences(of: "’", with: "'")
      .components(separatedBy: CharacterSet.letters.union(CharacterSet(charactersIn: "'")).inverted)
      .filter { !$0.isEmpty }
  }

  /// Klanken die geen vraag zijn.
  private static let vulsels: Set<String> = ["eh", "ehm", "uh", "uhm", "um", "hm", "hmm", "mm", "mhm", "äh", "ähm", "öh", "ah", "oh"]

  /// Genoeg om te versturen: minstens twee letters en niet alleen "eh" of "hm".
  static func bruikbaar(_ t: String) -> Bool {
    let w = woorden(t)
    return w.joined().count >= 2 && w.contains { !vulsels.contains($0) }
  }

  /// Woorden waarna een zin nog niet af is: dan langer wachten voor Melo de beurt neemt.
  private static let hangwoorden: Set<String> = [
    // Niet "het", "dat", "aan", "op", "uit" of "je": daar eindigt een gewone zin vaak op ("hoe laat is het", "doe de lampen aan").
    "en", "maar", "of", "dus", "want", "omdat", "als", "de", "een", "van", "voor", "met", "naar", "om",
    "bij", "tot", "te", "mijn", "jouw", "is", "wat", "hoe", "wanneer", "waar", "welke", "eh", "ehm", "uhm",
    "and", "but", "or", "so", "because", "if", "that", "the", "a", "an", "of", "for", "with", "to", "at", "my", "your", "is", "what",
    "und", "aber", "oder", "weil", "wenn", "dass", "der", "die", "das", "ein", "eine", "mit", "für", "zu", "mein", "um", "äh", "ähm",
  ]

  /// Hoe lang stil voor Melo de beurt neemt. Rustig genoeg om even na te denken, kort genoeg om niet te wachten:
  /// 1,3 s na een afgeronde zin, 1,8 s na één woord, 2,4 s na een woord als "en", "maar" of "de".
  static func drempel(_ t: String) -> Double {
    let w = woorden(t)
    if let l = w.last, hangwoorden.contains(l) { return 2.4 }
    if w.count <= 1 { return 1.8 }
    return 1.3
  }

  /// Woorden die Melo altijd laten stoppen, ook als het er maar één is.
  private static let stopwoorden: Set<String> = ["stop", "wacht", "ho", "hou", "sorry", "nee", "no", "wait", "halt", "stopp", "moment", "melo"]

  /// Praat je terwijl Melo spreekt? Twee woorden of een stopwoord, en niet wat Melo zelf zegt (echo uit de luidspreker die
  /// de echo-onderdrukking miste).
  static func onderbreekt(_ t: String, voorgelezen: String) -> Bool {
    guard bruikbaar(t) else { return false }
    let w = woorden(t)
    guard w.count >= 2 || w.contains(where: stopwoorden.contains) else { return false }
    return !isEcho(t, van: voorgelezen)
  }

  /// Bijna alles wat gehoord is, staat ook in wat Melo voorleest: dan is het Melo zelf.
  static func isEcho(_ t: String, van voorgelezen: String) -> Bool {
    let gehoord = woorden(t), eigen = Set(woorden(voorgelezen))
    guard !gehoord.isEmpty, !eigen.isEmpty else { return false }
    let zelfde = gehoord.filter(eigen.contains).count
    return Double(zelfde) / Double(gehoord.count) >= 0.75
  }

  private static let stopKern: Set<String> = ["stop", "stoppen", "stopp", "doei", "bye", "goodbye", "tschüss", "ciao"]
  private static let stopRest: Set<String> = ["maar", "nu", "het", "gesprek", "ermee", "melo", "alsjeblieft", "graag", "oké", "ok", "okay", "hoor", "dan", "dank", "je", "bedankt",
                                              "please", "now", "the", "conversation", "talking", "thanks", "thank", "you",
                                              "bitte", "jetzt", "das", "gespräch", "danke"]
  /// Wil je het gesprek stoppen? Alleen als dat het hele antwoord is ("stop", "stop maar", "oké doei"). "Stop de wekker" of
  /// "hoe stop ik met roken" is een vraag.
  static func stopZin(_ t: String) -> Bool {
    let w = woorden(t)
    guard !w.isEmpty, w.count <= 4 else { return false }
    return w.contains(where: stopKern.contains) && w.allSatisfy(stopKern.union(stopRest).contains)
  }

  private static let jaKern: Set<String> = ["ja", "jawel", "jazeker", "jep", "graag", "prima", "oké", "oke", "ok", "okay", "okee", "goed", "yes", "yeah", "yep", "sure", "gerne", "klar", "bitte", "zeker", "natuurlijk", "doe"]
  private static let jaRest: Set<String> = ["ja", "graag", "maar", "het", "dat", "prima", "doe", "zet", "erin", "maar", "is", "goed", "please", "go", "ahead", "do", "it", "add", "sure", "bitte", "mach", "das", "es", "gerne", "trag", "ein", "dank", "je", "thanks", "zeker", "natuurlijk", "oké", "ok", "okay", "yes", "melo", "hoor", "dan"]
  private static let neeKern: Set<String> = ["nee", "neen", "niet", "no", "nope", "nah", "nein", "nicht", "don't", "dont", "laat", "hoeft", "annuleer", "cancel", "stop"]
  private static let neeRest: Set<String> = ["nee", "niet", "doen", "maar", "laat", "dank", "je", "u", "hoeft", "het", "dat", "no", "thanks", "thank", "you", "don't", "dont", "do", "it", "nein", "danke", "lieber", "nicht", "nee", "melo", "hoor", "liever", "toch", "annuleer", "cancel", "stop", "nope"]

  /// Een gesproken ja of nee op een kaart, alleen als dat het hele antwoord is ("ja", "doe maar", "nee laat maar"). "Ja maar
  /// hoe laat gaat de trein" is geen ja: dan nil.
  static func janee(_ t: String) -> Bool? {
    // Ja of nee in de andere talen ("sì", "はい", "không"; 17 nov, alle talen): alleen als hele antwoord.
    if Opdrachtwoord.isNee(t) { return false }
    if Opdrachtwoord.isJa(t) { return true }
    let w = woorden(t)
    guard !w.isEmpty, w.count <= 5 else { return nil }
    if w.contains(where: neeKern.contains), w.allSatisfy(neeRest.union(neeKern).contains) { return false }
    if w.contains(where: jaKern.contains), w.allSatisfy(jaRest.union(jaKern).contains), !w.contains(where: neeKern.contains) { return true }
    return nil
  }
}

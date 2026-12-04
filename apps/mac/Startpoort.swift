// De startpoort (17 nov 2026; de maker, idee uit Opensteer: "content die geplakt, gedeeld of doorgestuurd is kan nooit zelf een
// taak starten of goedkeuren"). Een harde regel in de code, niet in de prompt:
//   - Een taak start alleen op jouw eigen woorden: wat je typt of zegt. Tekst die je plakt, deelt (Deel met Melo), doorstuurt
//     (WhatsApp), of die uit een mail, webpagina of bestand komt, is informatie. Hij mag velden vullen, nooit een taak beginnen.
//   - Goedkeuren kan alleen met een tik op een kaart (Poort.naTik, Akkoord). Een getypt, geplakt of doorgestuurd "ja" niet.
//   - Staat er tekst van buiten in de beurt, dan moeten jouw eigen woorden zelf om een handeling vragen ("zet dit in mijn
//     agenda", "regel deze brief"). Alleen een vraag ("wat staat hierin?") of niets: dan geen taak, alleen een antwoord.
// Hoe het wordt afgedwongen: de beurt draagt zijn Invoer mee (Startpoort.beurt, een TaskLocal, dus ook in elke Task die de
// beurt start). De Poort (Gedeeld/Poort.swift) vraagt het bij elke handeling zonder tik (plannen, bericht aan jezelf): komt
// de beurt niet van jou, dan .nee. Staat er tekst van buiten in de beurt, dan ook .nee als jouw woorden er wel om vroegen
// (21 nov): dan altijd de kaart, en pas na jouw tik (een beurt `.kaartTik`) gebeurt het. De takenmotor kiest alleen op jouw
// eigen woorden (Taakmotor.doe(_: Invoer)).
// Alleen Foundation: hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac (gelijk houden). Toets: sh toets-startpoort.sh.
import Foundation

/// Waar een stuk tekst in de beurt vandaan komt.
enum Invoerbron: String, Codable, Sendable, CaseIterable {
  /// Jouw eigen woorden.
  case getypt, gesproken
  /// Een tik op een knop van een kaart (Doe het, Ja onder een voorstel).
  case kaartTik
  /// Tekst van buiten: informatie, nooit een opdracht.
  case geplakt, gedeeld, doorgestuurd, mail, web, bestand

  /// Van jou (woorden of tik), of van buiten.
  var vanJou: Bool { self == .getypt || self == .gesproken || self == .kaartTik }
}

struct Invoerstuk: Codable, Equatable, Sendable {
  var bron: Invoerbron
  var tekst: String
}

/// Alles wat in één beurt binnenkwam, met per stuk de bron.
struct Invoer: Codable, Equatable, Sendable {
  var stukken: [Invoerstuk]

  init(_ stukken: [Invoerstuk]) { self.stukken = stukken.filter { !$0.tekst.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || $0.bron == .kaartTik } }
  static func getypt(_ t: String) -> Invoer { Invoer([.init(bron: .getypt, tekst: t)]) }
  static func gesproken(_ t: String) -> Invoer { Invoer([.init(bron: .gesproken, tekst: t)]) }
  static func kaartTik(_ knop: String) -> Invoer { Invoer([.init(bron: .kaartTik, tekst: knop)]) }
  /// Je eigen woorden (mag leeg) plus tekst van buiten.
  static func met(eigen: String, buiten: String, bron: Invoerbron) -> Invoer {
    precondition(!bron.vanJou, "buiten moet een bron van buiten hebben")
    return Invoer([.init(bron: .getypt, tekst: eigen), .init(bron: bron, tekst: buiten)])
  }

  /// Wat je zelf typte of zei, in volgorde. Een tik op een kaart is geen tekst.
  var eigen: String {
    stukken.filter { $0.bron == .getypt || $0.bron == .gesproken }.map(\.tekst).joined(separator: " ")
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }
  /// Alle tekst van buiten.
  var buiten: String { stukken.filter { !$0.bron.vanJou }.map(\.tekst).joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines) }
  var heeftBuiten: Bool { stukken.contains { !$0.bron.vanJou } }
  var isKaartTik: Bool { stukken.contains { $0.bron == .kaartTik } }
  /// De eerste bron van buiten (voor de bijlage en het log).
  var buitenBron: Invoerbron? { stukken.first { !$0.bron.vanJou }?.bron }

  /// Het invoerveld: de tekst zoals hij verstuurd wordt, en de stukken die erin geplakt werden (in volgorde). Elk geplakt
  /// stuk gaat eruit en wordt een stuk van buiten; de rest is getypt.
  static func uitVeld(_ tekst: String, geplakt: [String]) -> Invoer {
    var rest = Substring(tekst), stukken: [Invoerstuk] = []
    for p in geplakt where !p.isEmpty {
      guard let r = rest.range(of: p) else { continue }
      stukken.append(.init(bron: .getypt, tekst: String(rest[..<r.lowerBound])))
      stukken.append(.init(bron: .geplakt, tekst: p))
      rest = rest[r.upperBound...]
    }
    stukken.append(.init(bron: .getypt, tekst: String(rest)))
    return Invoer(stukken)
  }
}

enum Startpoort {
  /// De beurt die nu loopt. Nil: geen beurt van de gebruiker (achtergrond, een proef): dan geldt wat de poort al deed.
  @TaskLocal static var beurt: Invoer?

  /// Mag deze beurt een taak starten, of iets doen zonder tik (plannen)?
  static func magStarten(_ i: Invoer) -> Bool {
    if i.isKaartTik && !i.heeftBuiten { return true }
    let eigen = i.eigen
    guard !eigen.isEmpty else { return false }
    // Alleen jouw woorden: zoals altijd, ook "tandarts dinsdag 10 uur" zonder werkwoord.
    guard i.heeftBuiten else { return true }
    // Met tekst van buiten moeten jouw woorden zelf om een handeling vragen.
    return vraagtHandeling(eigen)
  }

  /// Mag dit een voorstel goedkeuren? Alleen een tik op de kaart.
  static func magGoedkeuren(_ i: Invoer) -> Bool { i.isKaartTik && !i.heeftBuiten }

  /// Voor de poort: een handeling zonder tik mag alleen als de beurt van jou komt (of er geen beurt is).
  static func zonderTikToegestaan() -> Bool { beurt.map(magStarten) ?? true }

  /// Vragen jouw eigen woorden om iets te doen? Een vraag zonder werkwoord van een handeling niet ("wat staat hierin?").
  static func vraagtHandeling(_ eigen: String) -> Bool {
    let t = eigen.lowercased()
    guard t.range(of: handelWoord, options: .regularExpression) != nil else { return false }
    // "Wat moet ik hiermee?" of "Klopt deze datum?": een vraag, ook als er toevallig een handelwoord in een bijzin staat.
    // 21 nov: ook "Can I schedule a meeting with them?", "Mag ik dit in mijn agenda zetten?", "Kann ich das buchen?": jij vraagt
    // of iets kan of mag, niet dat Melo het doet.
    let geenVerzoek = t.range(of: verzoek, options: .regularExpression) == nil
    if geenVerzoek, t.range(of: vraagBegin, options: .regularExpression) != nil { return false }
    // "This email says I must pay, is that true?": een vraag die eindigt op een vraagstaart, ook al staat er een handelwoord in.
    if geenVerzoek, t.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?"),
       t.range(of: vraagStaart, options: .regularExpression) != nil { return false }
    return true
  }

  /// Een zin die zo begint is een vraag (nl, en, de), tenzij er ook een verzoek in staat ("kun je …").
  static let vraagBegin = #"^\s*(wat|hoe|hoeveel|wanneer|waar|waarom|welke|wie|klopt|is |zijn |moet ik|heb ik|kan ik|kun ik|mag ik|zal ik|zou ik|what|how|when|where|why|which|who|is it|does|do i|can i|could i|may i|should i|shall i|was |wie |wann|warum|welche|kann ich|darf ich|soll ich|sollte ich|muss ich|can we|could we|should we|may we|kunnen we|mogen we|moeten we|zullen we|können wir|sollen wir|dürfen wir)\b"#
  /// Een vraagstaart aan het eind ("…, is that true?", "…, klopt dat?", "…, stimmt das?").
  static let vraagStaart = #"(?<!\p{L})(is that (true|right|correct|real)|is this (true|right|real|legit)|klopt (dat|dit|het)|is dat (waar|echt|zo)|is dit (waar|echt)|stimmt (das|es|dies)|ist das (wahr|richtig|echt))\s*\?\s*$"#

  /// Werkwoorden en wendingen waarmee jij om een handeling vraagt (nl, en, de).
  static let handelWoord = #"(?<!\p{L})(zet|zetten|plan|inplannen|regel|regelen|boek|reserveer|herinner|mail|app|stuur|verstuur|bewaar|noteer|schrijf|maak|betaal|verzet|verplaats|hou|houd|bewaak|doe|voeg|agenda|kalender|herinnering|notitie|afhandelen|handel|put|add|schedule|plan|book|reserve|remind|email|e-mail|send|text|message|save|note|write|make|create|pay|move|track|do|handle|take care|leg|trag|plane|buch|erinner|schick|send|speicher|notier|schreib|mach|bezahl|verschieb|kümmer)(?!\p{L})"#
  /// Een vraag die eigenlijk een verzoek is ("kun je dit in mijn agenda zetten?").
  static let verzoek = #"(?<!\p{L})(kun je|kan je|kunt u|wil je|zou je|can you|could you|would you|will you|please|kannst du|könntest du|bitte)(?!\p{L})"#

  /// Het invoerveld: welk stuk kwam er in één keer bij? Een plaksel is lang (40 tekens of meer) of heeft een nieuwe regel en is
  /// minstens 12 tekens; typen en woordsuggesties zijn korter. Nil: getypt. Het veld roept dit aan bij elke wijziging, alleen
  /// als er iets op het klembord staat (UIPasteboard.hasStrings, zonder de tekst zelf te lezen).
  static func geplakt(oud: String, nieuw: String) -> String? {
    // Het gewone geval snel (2 dec, plakken soepel): iets erbij aan het eind, typen of plakken achter wat er stond. Dan is wat
    // erbij kwam precies het eind van nieuw, als oud daar op een hele letter ophoudt; anders zoals altijd, letter voor letter.
    if nieuw.utf8.count > oud.utf8.count, nieuw.utf8.starts(with: oud.utf8),
       let i = String.Index(nieuw.utf8.index(nieuw.startIndex, offsetBy: oud.utf8.count), within: nieuw) {
      return genoeg(String(nieuw[i...]))
    }
    guard nieuw.count > oud.count else { return nil }
    let o = Array(oud), n = Array(nieuw)
    var voor = 0
    while voor < o.count, o[voor] == n[voor] { voor += 1 }
    var na = 0
    while na < o.count - voor, o[o.count - 1 - na] == n[n.count - 1 - na] { na += 1 }
    return genoeg(String(n[voor..<(n.count - na)]))
  }
  /// Is wat erbij kwam een plaksel: 40 tekens of meer, of een nieuwe regel en 12 tekens of meer (zonder spaties eromheen)?
  private static func genoeg(_ erbij: String) -> String? {
    let schoon = erbij.trimmingCharacters(in: .whitespaces)
    if schoon.count >= 40 || (schoon.contains("\n") && schoon.count >= 12) { return erbij }
    return nil
  }

  // MARK: de zinnen (code, geen model)

  static var nietVanBuiten: String {
    L("Niet gedaan: dit stond in tekst die je plakte, deelde of doorstuurde. Zeg zelf wat ik moet doen.",
      "Not done: this came from text you pasted, shared or forwarded. Tell me yourself what to do.",
      "Nicht gemacht: Das stand in Text, den du eingefügt, geteilt oder weitergeleitet hast. Sag mir selbst, was ich tun soll.")
  }
  /// De beurt bevat tekst van buiten: dan gebeurt niets zonder jouw tik op de kaart, ook plannen niet (21 nov).
  static var tikNodig: String {
    L("Niet gedaan: in dit bericht staat tekst die je plakte, deelde of doorstuurde. Tik op de kaart om het te doen.",
      "Not done: this message contains text you pasted, shared or forwarded. Tap the card to do it.",
      "Nicht gemacht: Diese Nachricht enthält Text, den du eingefügt, geteilt oder weitergeleitet hast. Tippe auf die Karte, um es zu tun.")
  }
  static var watWilJe: String {
    L("Ik heb de tekst gelezen. Wat wil je dat ik ermee doe?",
      "I read the text. What would you like me to do with it?",
      "Ich habe den Text gelesen. Was soll ich damit machen?")
  }
}

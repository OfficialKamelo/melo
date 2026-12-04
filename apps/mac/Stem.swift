// De stem van Melo (af-spraak, 8 nov 2026, iPhone; op de Mac sinds stem-beter 9 nov: tot dan nam de Mac gewoon de
// standaardstem, ook als er een verbeterde stond). Alleen stemmen die iOS op het toestel
// heeft (AVSpeechSynthesisVoice): niets gaat het toestel af, niets kost geld. Vergelijking en metingen: docs/melo-ios/SPRAAK.md.
// - Kies per taal de beste die er staat: premium, dan verbeterd, dan compact. De juiste regio eerst (nl-NL vóór nl-BE).
// - Nooit een gekke stem (Bubbles, Zarvox) en nooit Persoonlijke stem (die is van jou, niet van Melo; iOS vraagt er apart
//   toestemming voor).
// - Alleen compact: een eerlijke tip in Instellingen om een betere stem te downloaden (Toegankelijkheid › Lezen en spreken ›
//   Stemmen; de namen komen uit iOS 26.5).
// Het tempo iets onder het standaardtempo en de toon iets lager: rustiger. Of dat goed klinkt, moet de maker met zijn oren horen.
import AVFoundation

enum Stem {
  /// Wat we van een stem nodig hebben om te kiezen (los van AVSpeechSynthesisVoice, zodat het te toetsen is).
  struct Kandidaat: Equatable {
    var id: String
    var taal: String        // "nl-NL"
    var kwaliteit: Int      // 1 compact, 2 verbeterd, 3 premium (AVSpeechSynthesisVoiceQuality.rawValue)
    var gek = false
    var persoonlijk = false
    /// 2 = een gewone stem van Apple (com.apple.voice…, Samantha, Xander), 0 = Eloquence of MacinTalk (Eddy, Fred, Kathy):
    /// die klinken als een computer uit de jaren negentig. Op 9 nov koos Melo in het Engels en Duits "Eddy" omdat die op
    /// naam vóór Samantha kwam; spraakherkenning verstond van Eddy bijna niets (docs/melo-ios/STEM.md).
    var soort = 2
    /// De stem die iOS zelf voor deze taal kiest: bij gelijke kwaliteit en soort de veiligste.
    var standaard = false
  }

  static func soort(_ id: String) -> Int {
    if id.contains(".eloquence.") || id.contains(".speech.synthesis.") { return 0 }
    if id.contains("super-compact") { return 1 }
    return 2
  }

  /// De voorkeursregio per taal: Nederlands uit Nederland, Engels uit de VS (zoals de meeste premium-stemmen), Duits uit Duitsland.
  static func regio(_ taal: String) -> String {
    switch taal {
    case "nl": "nl-NL"; case "en": "en-US"; case "de": "de-DE"; case "fr": "fr-FR"; case "es": "es-ES"; case "it": "it-IT"
    case "pt": "pt-BR"; case "da": "da-DK"; case "sv": "sv-SE"; case "nb": "nb-NO"; case "tr": "tr-TR"; case "ja": "ja-JP"
    case "ko": "ko-KR"; case "zh": "zh-CN"; case "vi": "vi-VN"; default: taal
    }
  }

  /// De beste kandidaat voor een taal ("nl" of "nl-NL"): hoogste kwaliteit, dan een gewone stem van Apple (geen Eloquence),
  /// dan de voorkeursregio, dan de standaardstem van iOS, dan op naam (vast).
  static func kies(_ alle: [Kandidaat], taal: String) -> Kandidaat? {
    let basis = String(taal.prefix(2))
    let voorkeur = taal.count > 2 ? taal : regio(basis)
    func r(_ k: Kandidaat) -> (Int, Int, Int, Int) { (k.kwaliteit, k.soort, k.taal == voorkeur ? 1 : 0, k.standaard ? 1 : 0) }
    return alle.filter { $0.taal.hasPrefix(basis) && !$0.gek && !$0.persoonlijk }
      .max { a, b in r(a) != r(b) ? r(a) < r(b) : a.id > b.id }
  }

  static func kandidaat(_ v: AVSpeechSynthesisVoice, standaard: String? = nil) -> Kandidaat {
    Kandidaat(id: v.identifier, taal: v.language, kwaliteit: v.quality.rawValue,
              gek: v.voiceTraits.contains(.isNoveltyVoice), persoonlijk: v.voiceTraits.contains(.isPersonalVoice),
              soort: soort(v.identifier), standaard: v.identifier == standaard)
  }

  /// De stem die Melo gebruikt voor deze taal; nil als het toestel er geen heeft (dan kiest iOS zelf).
  static func beste(_ taal: String) -> AVSpeechSynthesisVoice? {
    let basis = String(taal.prefix(2))
    if let v = gekozen[basis] { return v }
    // De stem die je in Instellingen › Stem koos (14 nov, zoals de iPhone), als hij er nog staat.
    if let id = keuze(basis), let v = AVSpeechSynthesisVoice(identifier: id) { gekozen[basis] = v; return v }
    let alle = AVSpeechSynthesisVoice.speechVoices()
    let std = AVSpeechSynthesisVoice(language: taal.count > 2 ? taal : regio(basis))?.identifier
    guard let k = kies(alle.map { kandidaat($0, standaard: std) }, taal: taal) else { return AVSpeechSynthesisVoice(language: taal) }
    let v = AVSpeechSynthesisVoice(identifier: k.id)
    gekozen[basis] = v
    return v
  }
  /// De lijst stemmen ophalen kost tientallen ms; per taal één keer. Leeg na een download (Instellingen, nieuwe stem):
  /// `vergeet()` bij terugkomen in de app.
  nonisolated(unsafe) private static var gekozen: [String: AVSpeechSynthesisVoice] = [:]
  static func vergeet() { gekozen = [:] }

  // MARK: zelf kiezen (Instellingen › Stem, 9 nov; "ik zie die stem niet in settings hoor..")

  private static func sleutel(_ basis: String) -> String { "stemKeuze." + basis }
  /// De stem die je zelf koos voor deze taal ("nl"), of nil: dan kiest Melo de beste.
  static func keuze(_ taal: String) -> String? { UserDefaults.standard.string(forKey: sleutel(String(taal.prefix(2)))) }
  static func kies(_ id: String?, taal: String) {
    let basis = String(taal.prefix(2))
    if let id { UserDefaults.standard.set(id, forKey: sleutel(basis)) } else { UserDefaults.standard.removeObject(forKey: sleutel(basis)) }
    gekozen[basis] = nil
  }

  /// Alle stemmen voor deze taal die Melo mag gebruiken, de beste eerst (zelfde volgorde als `kies`): geen gekke stemmen,
  /// geen persoonlijke stem.
  static func lijst(_ taal: String) -> [AVSpeechSynthesisVoice] {
    let basis = String(taal.prefix(2))
    let std = AVSpeechSynthesisVoice(language: taal.count > 2 ? taal : regio(basis))?.identifier
    var over = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(basis) }
      .map { (v: $0, k: kandidaat($0, standaard: std)) }.filter { !$0.k.gek && !$0.k.persoonlijk }
    var uit: [AVSpeechSynthesisVoice] = []
    while let k = kies(over.map(\.k), taal: taal), let i = over.firstIndex(where: { $0.k.id == k.id }) {
      uit.append(over[i].v); over.remove(at: i)
    }
    return uit
  }

  /// "Premium", "Verbeterd" of nil (compact): het label in de lijst.
  static func soortNaam(_ v: AVSpeechSynthesisVoice) -> String? {
    switch v.quality {
    case .premium: return "Premium"
    case .enhanced: return L("Verbeterd", "Enhanced", "Erweitert")
    default: return nil
    }
  }

  /// "Nederland", "België": het land van de stem, in de taal van Melo.
  static func land(_ v: AVSpeechSynthesisVoice) -> String {
    let regio = v.language.split(separator: "-").last.map(String.init) ?? ""
    return Locale(identifier: L("nl", "en", "de")).localizedString(forRegionCode: regio) ?? regio
  }

  /// Er staat geen verbeterde of premium stem voor deze taal: dan de weg naar de download onder de lijst.
  static func geenGoede(_ taal: String) -> Bool { !lijst(taal).contains { $0.quality != .default } }

  static var proefZin: String {
    L("Hoi, ik ben Melo. Zo klink ik als ik je antwoord voorlees.", "Hi, I'm Melo. This is how I sound when I read your answer aloud.",
      "Hallo, ich bin Melo. So klinge ich, wenn ich dir die Antwort vorlese.")
  }

  /// Een zin klaarmaken om voor te lezen: de beste stem, het eigen tempo en de eigen toon van die stem.
  /// Tot 9 nov stond hier tempo 0,94 en toon 0,97. Gemeten op de Mac: tempo 0,94 gaf met de compacte stem bitgewijs
  /// hetzelfde geluid als 1,0 (de stem kent maar een paar standen), en een lagere toon vervormt een opgenomen stem
  /// alleen maar. Rust komt nu uit de pauzes tussen kopje, alinea en lijstpunt (Voorlezen.swift).
  static func zin(_ tekst: String, taal: String, pauze: Double = 0) -> AVSpeechUtterance {
    let u = AVSpeechUtterance(string: tekst)
    u.voice = beste(taal)
    u.postUtteranceDelay = pauze
    return u
  }

  /// Een antwoord als uitingen, één per stuk (kopje, alinea, lijstpunt), met de pauze erna. Voor AVSpeechSynthesizer.speak.
  static func zinnen(_ stukken: [Voorlezen.Stuk], taal: String) -> [AVSpeechUtterance] {
    stukken.map { zin($0.tekst, taal: taal, pauze: $0.pauze) }
  }

  /// "Xander (verbeterd)": naam en kwaliteit, voor Instellingen.
  static func naam(_ taal: String) -> String {
    guard let v = beste(taal) else { return L("Geen stem", "No voice", "Keine Stimme") }
    switch v.quality {
    case .premium: return v.name + " (premium)"
    case .enhanced: return v.name + L(" (verbeterd)", " (enhanced)", " (erweitert)")
    default: return v.name
    }
  }

  /// Er staat alleen een compacte stem: dan kan het mooier, met een download van Apple (gratis, op het toestel).
  static func kanBeter(_ taal: String) -> Bool { (beste(taal)?.quality ?? .default) == .default }

  static var tip: String {
    L("Een mooiere stem: Systeeminstellingen › Toegankelijkheid › Gesproken materiaal › Systeemstem › Beheer stemmen › Nederlands. Download een verbeterde of premium stem; die blijft op je Mac.",
      "A nicer voice: System Settings › Accessibility › Spoken Content › System voice › Manage Voices › English. Download an Enhanced or Premium voice; it stays on your Mac.",
      "Eine schönere Stimme: Systemeinstellungen › Bedienungshilfen › Gesprochene Inhalte › Systemstimme › Stimmen verwalten › Deutsch. Lade eine erweiterte oder Premium-Stimme; sie bleibt auf deinem Mac.")
  }

  // MARK: welke stem leest voor (11 nov: "gebruik die beter stemmen als standaard")

  /// Waar het geluid vandaan komt: een stem van Apple (Stem.beste) of Supertonic ("M5", "F3").
  enum Bron: Equatable { case apple, supertonic(String) }

  /// De volgorde van Automatisch: 1) jouw eigen keuze in Instellingen › Stem; 2) een stem van Apple in Premium of Verbeterd
  /// (Claire Premium, Xander Verbeterd: nooit Siri, Persoonlijke stem of gekke stemmen, zie `kies`); 3) anders Supertonic M5
  /// als je die ophaalde en hij deze taal kent; 4) anders de compacte stem van Apple (met de tip om een betere te halen).
  /// `keuze`: nil = Automatisch, "M5" of "F3" = jij koos Supertonic, "uit" = jij koos een stem van Apple.
  /// `besteApple`: de kwaliteit van de beste stem van Apple voor deze taal (1 compact, 2 verbeterd, 3 premium), nil als er
  /// geen is. Los van AVSpeechSynthesizer, zodat het te toetsen is (toets-stemkeuze.sh).
  static func bron(keuze: String?, besteApple: Int?, model: Bool, taalKan: Bool) -> Bron {
    switch keuze {
    case "M5", "F3": return model && taalKan ? .supertonic(keuze!) : .apple
    case "uit": return .apple
    default:
      if (besteApple ?? 0) >= 2 { return .apple }
      return model && taalKan ? .supertonic("M5") : .apple
    }
  }
}

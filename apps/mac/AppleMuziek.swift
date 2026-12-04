// AppleMuziek.swift — Apple Music via MusicKit, alleen afspelen en kijken wat er speelt (17 nov 2026, coördinator na de maker
// "ja ga door"). "Speel Bløf", "wat luister ik?", "zet mijn playlist Hardlopen op".
// - Toestemming (Media en Apple Music) vraagt Melo alleen na jouw tik op de kaart "Koppel Apple Music" (ChatRoute .koppelEerst,
//   KoppelVerbind.echt). Nog niet gevraagd: geen venster van iOS, wel de kaart.
// - Afspelen is een lokale actie die je zelf terugdraait (pauze, volgende). Melo koopt niets en verandert niets in je
//   bibliotheek: geen nummers of playlists toevoegen, geen waarderingen.
// - Met een Apple Music-abonnement zoekt Melo in de catalogus; zonder alleen in je eigen bibliotheek.
// - iPhone: SystemMusicPlayer (speelt in de app Muziek, ook als Melo dicht is). Mac: ApplicationMusicPlayer (SystemMusicPlayer
//   bestaat niet op macOS); zolang je geen toestemming gaf, blijft de Mac de app Muziek besturen via AppleScript (Koppelingen.swift).
// Pauze, verder en volgende blijven in Muziek (Koppelingen.swift): die hebben geen catalogus nodig.
// Hetzelfde bestand in Melo voor iPhone (Gedeeld/AppleMuziek.swift) en Mac (AppleMuziek.swift). Toets: sh toets-applemuziek.sh
// (nagebootste MusicKit). In het ontwikkelaarsportaal moet de MusicKit-dienst aan staan voor eu.kamelo.melo (App ID › App Services).
import Foundation

enum MuziekToegang: Equatable, Sendable { case toegestaan, geweigerd, beperkt, nietGevraagd }

/// Wat MusicKit voor Melo doet; in de toets nagebootst. Nooit kopen, nooit iets in de bibliotheek zetten.
protocol MuziekTransport: Sendable {
  func toegang() -> MuziekToegang
  /// Mag dit account de catalogus afspelen (een Apple Music-abonnement).
  func abonnement() async -> Bool
  /// Zoek in de catalogus en speel; wat er speelt ("Bløf – Zoutelande"), of nil als er niets is.
  func speelCatalogus(_ term: String) async -> String?
  /// Zoek in je eigen bibliotheek (titel of artiest) en speel.
  func speelBibliotheek(_ term: String) async -> String?
  /// Een playlist uit je bibliotheek op naam; de naam zoals hij heet, of nil.
  func speelPlaylist(_ naam: String) async -> String?
  /// Wat er nu speelt, of nil als er niets speelt.
  func nuBezig() async -> String?
}

enum AppleMuziek {
  enum Verzoek: Equatable, Sendable { case speel(String), playlist(String), watLuisterIk }
  enum Uitkomst: Equatable, Sendable {
    /// Nog geen toestemming gevraagd: de kaart "Koppel Apple Music" (ChatRoute .koppelEerst). Melo vraagt het niet zelf.
    case koppelEerst
    case tekst(String)
  }
  static let naam = "Apple Music"

  // MARK: herkennen

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  private static func groep(_ r: NSRegularExpression, _ t: String, _ n: Int = 1) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), m.range(at: n).location != NSNotFound,
          let g = Range(m.range(at: n), in: t) else { return nil }
    return String(t[g]).trimmingCharacters(in: .whitespaces)
  }

  static let werkwoord = #"(?:speel|draai|zet|start|play|put on|spiel|spiele|starte?|leg)"#
  static let mijn = #"(?:mijn|m'n|mn|my|meine?n?|de|het|the|die)"#
  static let lijstWoord = #"(?:playlist|play list|afspeellijst|wiedergabeliste)"#
  static let opAf = #"(?:\s+(?:op|af|aan|on|ab|an|auf))?"#
  /// "Zet mijn playlist Hardlopen op", "play my playlist Focus", "spiel meine Wiedergabeliste Sport".
  static let playlistNa = rx("^" + werkwoord + #"\s+(?:"# + mijn + #"\s+)?"# + lijstWoord + #"\s+(.{1,60}?)"# + opAf + "$")
  /// "Zet mijn Hardlopen-playlist op", "play my Focus playlist".
  static let playlistVoor = rx("^" + werkwoord + #"\s+"# + mijn + #"\s+(.{1,40}?)[\s-]+"# + lijstWoord + opAf + "$")
  /// "Wat luister ik?", "welk nummer is dit", "what am I listening to", "was höre ich gerade".
  static let watLuister = [
    rx(#"^(?:wat|welk\w*)\b.{0,25}\b(?:luister|hoor)\s+ik\b"#),
    rx(#"^wat\s+(?:speelt|draait)\s+er\b"#),
    rx(#"^welk\w*\s+(?:nummer|liedje|song)\s+(?:is dit|is dat|speelt er|hoor ik|draait er)\b"#),
    rx(#"^what(?:'s| is| am i)\b.{0,15}\b(?:playing|listening to)\b"#),
    rx(#"^(?:which|what)\s+song\s+is\s+(?:this|playing)\b"#),
    rx(#"^(?:was|welch\w*)\b.{0,20}\b(?:höre ich|hoere ich|läuft gerade|laeuft gerade|spielt gerade|läuft da)\b"#),
  ]
  /// "Wat luister ik het beste om te slapen?", "what am I listening to in this podcast about" … : advies, geen speler.
  static let advies = rx(#"\b(beste|best|moet|should|zou|kan ik|aanrad\w*|recommend\w*|empfehl\w*|om te|to help|tips?|sollte)\b"#)
  /// "Speel Coldplay", "draai Bløf af", "play some jazz", "spiel etwas von Queen", "zet muziek van Adele op".
  static let speel = rx("^" + werkwoord + #"\s+(?:(?:wat|een|iets|some|something|etwas)\s+)?(?:(?:muziek|music|musik|nummers|songs|liedjes|lieder)\s+)?(?:(?:van|by|von)\s+)?(.{2,60}?)"# + opAf + "$")
  /// Een muziekwoord: zonder zo'n woord is "zet …" of "draai …" alleen muziek met op/af erachter.
  static let muziekWoord = rx(#"(?<!\p{L})(muziek|music|musik|nummer|nummers|nummertje|song|songs|liedje|liedjes|lied|lieder|album|albums|playlist|playlists|afspeellijst|artiest|artist|radio|apple music)(?!\p{L})"#)
  static let opAfAchter = rx(#"\s(op|af|on|ab|auf)\s*$"#)
  /// Een "speel" dat geen muziek is: spel, sport, instrument, wekker, agenda, mail, terugzetten.
  static let geenMuziek = rx(#"((?<!\p{L})(spel|spelletje\w*|game|games|schaak\w*|chess|schach|kaart\w*|cards|karten|tennis|voetbal|football|soccer|fußball|piano|gitaar|guitar|gitarre|klavier|viool|violin|geige|toneel|rol|role|rolle|wekker|alarm|timer|agenda|kalender|calendar|herinnering\w*|reminder\w*|lijst|list|liste|e-?mails?|mails?|spam|inbox|taken|taak|tasks?|to ?do|notitie\w*|notes?|bestand\w*|files?|ongedaan|undo|rückgängig|video|film|movie|serie|series|podcast\w*|youtube|netflix|spotify|lamp\w*|licht|lights?|verwarming|heating|thermostaat)(?!\p{L})|(?:ein|das|ein neues) spiel|in de |in mijn |in my |om \d|um \d|at \d|naar (de|het|mijn|m'n) |to (the|my) )"#)
  /// Uitleg over muziek ("leg muziektheorie uit", "wat is een playlist"): nooit de speler.
  static let uitleg = rx(#"\b(uitleg\w*|uitleggen|leg .{0,30}uit|explain\w*|erklär\w*|theorie|theory|wat is|what is|was ist|hoe (?!laat\b)\w+|how (do|can|to)|wie (?!spät\b)\w+ ich|waarom|why|warum|geschiedenis|history|geschichte)\b"#)

  /// Een verzoek aan Apple Music, of nil (geen muziek, een uitleg, of pauze/verder/volgende: die blijven in Muziek).
  static func verzoek(_ vraag: String) -> Verzoek? {
    var t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    while let l = t.last, ".!?".contains(l) { t.removeLast() }
    t = t.replacingOccurrences(of: #"^(?:hey |hoi |hé |he )?melo[,:]?\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
      .replacingOccurrences(of: #"^(?:kun je|kan je|kunt u|wil je|can you|could you|please|kannst du|bitte)\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
      .replacingOccurrences(of: #"\s+(?:alsjeblieft|aub|please|bitte|even)$"#, with: "", options: [.regularExpression, .caseInsensitive])
    guard t.count >= 4, t.count < 120 else { return nil }
    let l = t.lowercased()
    if watLuister.contains(where: { treft($0, l) }) { return treft(advies, l) ? nil : .watLuisterIk }
    if treft(uitleg, l) { return nil }
    if let n = groep(playlistNa, t) ?? groep(playlistVoor, t), n.count >= 1, !treft(geenMuziek, n.lowercased()) { return .playlist(n) }
    guard let w = groep(speel, t), !treft(geenMuziek, l) else { return nil }
    // Zet, draai, leg, start betekenen ook iets anders: alleen muziek met op/af erachter of een muziekwoord.
    if l.hasPrefix("zet ") || l.hasPrefix("draai ") || l.hasPrefix("leg ") || l.hasPrefix("start") {
      guard treft(muziekWoord, l) || treft(opAfAchter, l) else { return nil }
    }
    let wat = w.replacingOccurrences(of: #"\s+(?:terug|weer|again|nochmal)$"#, with: "", options: [.regularExpression, .caseInsensitive])
      .replacingOccurrences(of: #"\s+(?:in|op|on|auf|via|mit|with|met)\s+apple music$"#, with: "", options: [.regularExpression, .caseInsensitive])
    let kaal = wat.lowercased()
    // "Draai dat terug", "zet het terug", "zet terug": terugzetten, geen muziek (Chat zet het terug).
    // "Speel verder", "play on", "weiter": doorspelen is Muziek (Koppelingen.swift), geen nieuw verzoek.
    if ["dat", "dit", "het", "that", "this", "it", "das", "es", "terug", "back", "weer", "zurück", "verder", "door", "on", "weiter", "again"].contains(kaal) { return nil }
    guard wat.count >= 2, !["muziek", "music", "musik", "iets", "something", "etwas", "wat", "af", "op"].contains(kaal) else {
      // "Speel muziek", "zet wat muziek op": niets genoemd, dan wat je laatst hoorde is geen keuze van Melo: vraag het.
      return treft(muziekWoord, l) ? .speel("") : nil
    }
    return .speel(wat)
  }

  // MARK: doen

  /// Wat Melo doet. Vraagt nooit zelf om toestemming (dat doet alleen de kaart, na jouw tik).
  static func doe(_ v: Verzoek, via m: MuziekTransport) async -> Uitkomst {
    switch m.toegang() {
    case .nietGevraagd: return .koppelEerst
    case .geweigerd: return .tekst(geweigerd)
    case .beperkt: return .tekst(L("Apple Music is op dit apparaat afgeschermd (Schermtijd).", "Apple Music is restricted on this device (Screen Time).", "Apple Music ist auf diesem Gerät eingeschränkt (Bildschirmzeit)."))
    case .toegestaan: break
    }
    switch v {
    case .watLuisterIk:
      if let n = await m.nuBezig() { return .tekst(L("Nu speelt: \(n).", "Now playing: \(n).", "Gerade läuft: \(n).")) }
      return .tekst(L("Er speelt nu niets.", "Nothing is playing right now.", "Gerade läuft nichts."))
    case .playlist(let n):
      if let echt = await m.speelPlaylist(n) { return .tekst(L("Speelt je playlist \(echt).", "Playing your playlist \(echt).", "Spielt deine Playlist \(echt).")) }
      return .tekst(L("Ik vind geen playlist “\(n)” in je bibliotheek.", "I can't find a playlist “\(n)” in your library.", "Ich finde keine Playlist „\(n)“ in deiner Mediathek."))
    case .speel(let w):
      guard !w.isEmpty else { return .tekst(L("Wat wil je horen? Noem een artiest, nummer of playlist.", "What do you want to hear? Name an artist, song or playlist.", "Was möchtest du hören? Nenn einen Künstler, ein Lied oder eine Playlist.")) }
      let abo = await m.abonnement()
      if abo, let n = await m.speelCatalogus(w) { return .tekst(L("Speelt \(n).", "Playing \(n).", "Spielt \(n).")) }
      if let n = await m.speelBibliotheek(w) { return .tekst(L("Speelt \(n).", "Playing \(n).", "Spielt \(n).")) }
      if !abo {
        return .tekst(L("“\(w)” staat niet in je bibliotheek. Zonder Apple Music-abonnement kan ik niet in de catalogus zoeken.",
                        "“\(w)” isn't in your library. Without an Apple Music subscription I can't search the catalogue.",
                        "„\(w)“ ist nicht in deiner Mediathek. Ohne Apple-Music-Abo kann ich nicht im Katalog suchen."))
      }
      return .tekst(L("Ik vind “\(w)” niet in Apple Music.", "I can't find “\(w)” on Apple Music.", "Ich finde „\(w)“ nicht in Apple Music."))
    }
  }

  static var geweigerd: String {
    #if os(iOS)
    L("Melo mag niet bij Apple Music. Zet het aan bij Instellingen › Privacy en beveiliging › Media en Apple Music.",
      "Melo isn't allowed into Apple Music. Turn it on in Settings › Privacy & Security › Media & Apple Music.",
      "Melo darf nicht auf Apple Music zugreifen. Schalte es in Einstellungen › Datenschutz & Sicherheit › Medien & Apple Music ein.")
    #else
    L("Melo mag niet bij Apple Music. Zet het aan bij Systeeminstellingen › Privacy en beveiliging › Media en Apple Music.",
      "Melo isn't allowed into Apple Music. Turn it on in System Settings › Privacy & Security › Media & Apple Music.",
      "Melo darf nicht auf Apple Music zugreifen. Schalte es in Systemeinstellungen › Datenschutz & Sicherheit › Medien & Apple Music ein.")
    #endif
  }

  /// Eén vraag terug als de vraag geen nummer of playlist noemde.
  static var doorvraag: String {
    L("Wat wil je horen? Bijvoorbeeld \"speel Bløf\" of \"zet mijn playlist Hardlopen op\".",
      "What do you want to hear? For example \"play Coldplay\" or \"put on my playlist Running\".",
      "Was möchtest du hören? Zum Beispiel \"spiel Queen\" oder \"spiel meine Playlist Laufen\".")
  }

  // MARK: echt

  #if canImport(MusicKit) && !TOETS
  static var echt: MuziekTransport { MusicKitMuziek() }
  /// Alleen na jouw tik op Koppel (KoppelVerbind.echt).
  static func vraagToegang() async -> MuziekToegang { MusicKitMuziek.stand(await MusicAuthorization.request()) }
  #else
  static var echt: MuziekTransport { GeenMuziek() }
  static func vraagToegang() async -> MuziekToegang { .nietGevraagd }
  #endif
}

/// Zonder MusicKit (de swiftc-toetsen): nooit gevraagd, nooit iets.
struct GeenMuziek: MuziekTransport {
  func toegang() -> MuziekToegang { .nietGevraagd }
  func abonnement() async -> Bool { false }
  func speelCatalogus(_ term: String) async -> String? { nil }
  func speelBibliotheek(_ term: String) async -> String? { nil }
  func speelPlaylist(_ naam: String) async -> String? { nil }
  func nuBezig() async -> String? { nil }
}

#if canImport(MusicKit) && !TOETS
import MusicKit

/// MusicKit: catalogus en bibliotheek alleen lezen, de speler alleen afspelen.
struct MusicKitMuziek: MuziekTransport {
  static func stand(_ s: MusicAuthorization.Status) -> MuziekToegang {
    switch s {
    case .authorized: .toegestaan
    case .denied: .geweigerd
    case .restricted: .beperkt
    default: .nietGevraagd
    }
  }
  func toegang() -> MuziekToegang { Self.stand(MusicAuthorization.currentStatus) }
  func abonnement() async -> Bool { (try? await MusicSubscription.current)?.canPlayCatalogContent ?? false }

  private static func naam(_ s: Song) -> String { "\(s.artistName) – \(s.title)" }

  /// iPhone: in de app Muziek (blijft spelen als Melo dicht is). Mac: in Melo zelf.
  @MainActor private static func speel(_ songs: [Song]) async -> Bool {
    guard !songs.isEmpty else { return false }
    #if os(iOS)
    let speler = SystemMusicPlayer.shared
    speler.queue = SystemMusicPlayer.Queue(for: songs)
    #else
    let speler = ApplicationMusicPlayer.shared
    speler.queue = ApplicationMusicPlayer.Queue(for: songs)
    #endif
    do { try await speler.play(); return true } catch { return false }
  }
  @MainActor private static func speel(_ p: Playlist) async -> Bool {
    #if os(iOS)
    let speler = SystemMusicPlayer.shared
    speler.queue = [p]
    #else
    let speler = ApplicationMusicPlayer.shared
    speler.queue = [p]
    #endif
    do { try await speler.play(); return true } catch { return false }
  }

  func speelCatalogus(_ term: String) async -> String? {
    var r = MusicCatalogSearchRequest(term: term, types: [Song.self])
    r.limit = 25
    guard let res = try? await r.response(), let eerste = res.songs.first else { return nil }
    // Een artiest ("speel Bløf"): alle nummers van die artiest uit de treffers; anders het nummer en wat erop lijkt.
    let vanArtiest = res.songs.filter { $0.artistName.localizedCaseInsensitiveContains(term) }
    let lijst = vanArtiest.count >= 2 ? Array(vanArtiest) : Array(res.songs)
    guard await Self.speel(lijst) else { return nil }
    return vanArtiest.count >= 2 ? eerste.artistName : Self.naam(eerste)
  }

  func speelBibliotheek(_ term: String) async -> String? {
    var r = MusicLibraryRequest<Song>()
    r.filter(text: term)
    r.limit = 100
    guard let res = try? await r.response(), let eerste = res.items.first else { return nil }
    guard await Self.speel(Array(res.items)) else { return nil }
    return res.items.count > 1 && eerste.artistName.localizedCaseInsensitiveContains(term) ? eerste.artistName : Self.naam(eerste)
  }

  func speelPlaylist(_ naam: String) async -> String? {
    var r = MusicLibraryRequest<Playlist>()
    r.filter(text: naam)
    guard let res = try? await r.response() else { return nil }
    let p = res.items.first { $0.name.caseInsensitiveCompare(naam) == .orderedSame } ?? res.items.first
    guard let p, await Self.speel(p) else { return nil }
    return p.name
  }

  func nuBezig() async -> String? {
    await MainActor.run { () -> String? in
      #if os(iOS)
      let speler = SystemMusicPlayer.shared
      #else
      let speler = ApplicationMusicPlayer.shared
      #endif
      guard speler.state.playbackStatus == .playing, let e = speler.queue.currentEntry else { return nil }
      return e.subtitle.map { "\($0) – \(e.title)" } ?? e.title
    }
  }
}
#endif

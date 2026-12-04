// Bewaarde gesprekken. Sinds 24 okt 2026 voor iedereen ("laat gesprekken op de iPhone ook voor iedereen staan,
// versleuteld zoals op de Mac"; eerder alleen met Plus, KOERS 17 okt). Alleen op deze iPhone: één JSON-bestand per gesprek in
// de eigen map van de app, versleuteld door iOS zolang de iPhone op slot is (.completeFileProtection, net als over-jou.txt).
// Niets gaat naar Kamelo of iCloud (de map heeft isExcludedFromBackup). Uitzetten en alles wissen kan in Instellingen → Privacy (Instellingen.swift).
import SwiftUI
#if MELO_WHATSAPP
import CryptoKit
#endif

/// Eén vraag en antwoord in het venster van Vraag Melo (Intenties.swift).
struct ActieknopRonde: Equatable { var vraag: String; var antwoord: String
  /// De kaarten bij het antwoord (recepten, plekken; sinds 8 nov ook reizen, openingstijden en treinen), zodat ze in het gesprek staan.
  var recepten: [Recept] = []; var plekken: [Plek] = []
  var reizen: [ReisKaartGegevens] = []; var open: [OpenPlek] = []; var ritten: [NS.Reis] = [] }

struct BewaardGesprek: Codable, Identifiable, Equatable {
  struct Regel: Codable, Equatable { var ik: Bool; var tekst: String
    /// Gevonden foto's (localIdentifier in Foto's, sinds 28 okt): alleen de verwijzing, de foto blijft in Foto's.
    var fotos: [String]? = nil
    /// Recepten en plekken als kaarten (31 okt, Gedeeld/Vondsten.swift).
    var recepten: [Recept]? = nil
    var plekken: [Plek]? = nil
    /// Nieuwskaarten (3 dec).
    var nieuws: [NieuwsKaart]? = nil
    /// Treinen als kaart (4 nov, NS-connector).
    var ritten: [NS.Reis]? = nil
    /// Reiskaarten en openingstijden (7 nov). Zonder deze verdwenen ze als het gesprek opnieuw werd ingelezen (iPhone van Robin:
    /// "Albert Heijn openingstijden" gaf alleen de zin).
    var reizen: [ReisKaartGegevens]? = nil
    var open: [OpenPlek]? = nil
    /// De actiekaarten (contact, route, afspraken, links) en een uitgeschreven opname (7 nov: "fix dit bij alles"):
    /// ook die verdwenen bij het opnieuw openen van een gesprek.
    var contact: ContactKaartGegevens? = nil
    var route: RouteKaartGegevens? = nil
    var afspraken: [AfspraakKaartGegevens]? = nil
    var links: [LinkKaartGegevens]? = nil
    var uitgeschreven: String? = nil
    /// Bronnen uit Mijn mappen (11 nov): alleen pad en pagina.
    var mappenBronnen: [MappenBron]? = nil
    /// Wat Melo deed en hoe lang (12 nov, Gedeeld/Stappen.swift): toolnamen en korte details.
    var stappen: StappenVerslag? = nil
    /// Het id van het bericht (8 nov, ronde 1): zonder kreeg elk bericht bij het opnieuw openen een nieuw id, en hing er niets
    /// meer aan (bestand, plaatje, "Staat in Agenda").
    var id: UUID? = nil
    /// Een gemaakt bestand of plaatje (8 nov): de naam in de map van dit gesprek (BewaardBijlage). Stond eerst alleen in tmp en
    /// was na heropenen weg.
    var bestand: BewaardBijlage? = nil
    var plaatje: BewaardBijlage? = nil
    /// Wat Melo toen in Agenda of Herinneringen zette (8 nov). Een momentopname: na heropenen staat er "In Agenda gezet op …",
    /// niet "Staat in Agenda", want de afspraak kan sindsdien verplaatst of gewist zijn.
    var klaar: [BewaardKlaar]? = nil
    /// De vluchtkaart (8 nov): verdween bij heropenen. Het volgen zelf stond al apart bewaard.
    var vlucht: VluchtStand? = nil
    /// De taal van de vraag (8 nov, MeloBericht.taal): de kaarten van een heropend gesprek tekenen weer in die taal.
    var taal: String? = nil
    /// Een foto die je zelf meestuurde (8 nov, keuze van de maker): het kleine JPEG uit je ballon, in de map van dit gesprek,
    /// zoals een gemaakt bestand. Niet in Over jou en niet naar de cloud; weg als je het gesprek wist.
    var foto: BewaardBijlage? = nil }
  var id: UUID
  var datum: Date
  var titel: String
  var regels: [Regel]
  /// De map waar het gesprek in staat (sinds 26 okt, Mappen.swift); nil: los, onder de dagen.
  var map: UUID? = nil
  /// Vastgezet: bovenaan in zijn map, of onder Vastgezet.
  var vast: Bool? = nil
  /// Jij koos de map zelf (of haalde hem eruit): dan verplaatst Melo hem niet meer vanzelf.
  var mapZelf: Bool? = nil
  /// WhatsApp: de ID's van de enveloppen uit de postbus die hier al in staan, zodat een tweede levering niet dubbel komt (D-12).
  var postbus: [String]? = nil
}

/// Soepel lezen (D-02, Gedeeld/SoepelLezen.swift): een kapotte regel of kaart laat niet het hele gesprek verdwijnen.
extension BewaardGesprek {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(UUID.self, forKey: .id)
    datum = c.of(.datum, Date(timeIntervalSince1970: 0))
    regels = c.soepel(.regels) ?? []
    titel = c.of(.titel, regels.first(where: \.ik).map { String($0.tekst.prefix(60)) } ?? "")
    map = c.misschien(.map); vast = c.misschien(.vast); mapZelf = c.misschien(.mapZelf); postbus = c.misschien(.postbus)
  }
}
extension BewaardGesprek.Regel {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    ik = try c.decode(Bool.self, forKey: .ik)
    tekst = try c.decode(String.self, forKey: .tekst)
    fotos = c.soepel(.fotos); recepten = c.soepel(.recepten); plekken = c.soepel(.plekken); ritten = c.soepel(.ritten); nieuws = c.soepel(.nieuws)
    reizen = c.soepel(.reizen); open = c.soepel(.open)
    contact = try? c.decodeIfPresent(ContactKaartGegevens.self, forKey: .contact); route = try? c.decodeIfPresent(RouteKaartGegevens.self, forKey: .route)
    afspraken = c.soepel(.afspraken); links = c.soepel(.links); uitgeschreven = try? c.decodeIfPresent(String.self, forKey: .uitgeschreven)
    id = try? c.decodeIfPresent(UUID.self, forKey: .id)
    bestand = try? c.decodeIfPresent(BewaardBijlage.self, forKey: .bestand); plaatje = try? c.decodeIfPresent(BewaardBijlage.self, forKey: .plaatje)
    klaar = c.soepel(.klaar)
    mappenBronnen = c.soepel(.mappenBronnen)
    stappen = try? c.decodeIfPresent(StappenVerslag.self, forKey: .stappen)
    vlucht = try? c.decodeIfPresent(VluchtStand.self, forKey: .vlucht)
    taal = try? c.decodeIfPresent(String.self, forKey: .taal)
    foto = try? c.decodeIfPresent(BewaardBijlage.self, forKey: .foto)
  }
}

/// Een bestand of plaatje bij een bewaard antwoord. `naam`: in <Gesprekken>/<gesprek-id>.bestanden/. `soort`: Bestanden.Soort
/// (pdf, word, …) of "png"; `aantal`: pagina's, dia's of rijen; `onderwerp`/`stijl`: van een plaatje (PlaatjeVraag).
struct BewaardBijlage: Codable, Equatable {
  var naam: String
  var soort: String
  var aantal: Int = 0
  var onderwerp: String? = nil
  var stijl: String? = nil
}

/// Eén ding dat Melo in Agenda of Herinneringen zette, zoals het toen was (de Vorm van de klaar-kaart).
struct BewaardKlaar: Codable, Equatable {
  var soort: String
  var titel: String
  var dag: Date?
  var begin: Date?
  var tot: Date?
  var minuten: Int
  var plek: String
  var gezetOp: Date
}

@MainActor final class Bewaard: ObservableObject {
  static let gedeeld = Bewaard()
  /// De schakelaar in Instellingen → Privacy. Standaard aan.
  nonisolated static let instelling = "gesprekkenBewaren"
  @Published private(set) var lijst: [BewaardGesprek] = []
  /// De mappen (Mappen.swift), in de volgorde van de lijst: een nieuwe map bovenaan.
  @Published private(set) var mappen: [GesprekMap] = []
  /// Een nieuwe map: de lijst vraagt meteen om een naam.
  @Published var hernoemMap: UUID?
  /// "Verwijder alle gesprekken" in een map: het scherm vraagt het eerst (mapWissenVraag in Gesprekken.swift).
  @Published var wisVanMap: UUID?

  private let map: URL
  /// De gesprekken en mappen zijn gelezen (data-audit 5 nov, D-01). Start de app op de achtergrond terwijl de iPhone op slot
  /// is (Vraag Melo, een WhatsApp-push), dan zijn de bestanden versleuteld en is de lijst leeg. Zolang dit false is schrijft
  /// Melo niets: een lege lijst zou anders mappen en WhatsApp-gesprekken overschrijven. Zoals `geladen` in OverJou.swift.
  private(set) var geladen = false

  /// `map`: een andere map dan Gesprekken, voor toets-app.swift (zo raakt de toets je echte gesprekken niet).
  init(map: URL = URL.applicationSupportDirectory.appending(path: "Gesprekken", directoryHint: .isDirectory)) {
    var u = map
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    var w = URLResourceValues(); w.isExcludedFromBackup = true
    try? u.setResourceValues(w)
    self.map = u
    laad()
  }

  /// Een weer geopend gesprek: de laatste regels gaan één keer als achtergrond mee met de volgende vraag (Chat).
  private var eerder: String?
  func zetEerder(_ s: String?) { eerder = s }
  func neemEerder() -> String? { defer { eerder = nil }; return eerder }

  /// Bewaren gebeurt als de schakelaar aan staat (standaard aan, voor iedereen sinds 24 okt).
  var aan: Bool { UserDefaults.standard.object(forKey: Self.instelling) as? Bool ?? true }

  private func bestand(_ id: UUID) -> URL { map.appending(path: id.uuidString + ".json") }
  /// Naast de gesprekken, maar geen .json: laad() leest het dan niet als gesprek.
  var mappenBestand: URL { map.appending(path: "mappen.kamelo") }

  /// Alles opnieuw lezen. Is iets op slot, dan blijft de lijst zoals hij was en `geladen` ook. Een gesprek dat niet te
  /// lezen is (terwijl de iPhone open is) gaat naar <id>.json.kapot: zo staat het niet dubbel en wist Gegevens wissen het ook.
  func laad() {
    let d = JSONDecoder(), fm = FileManager.default
    var opSlot = false, nieuw: [BewaardGesprek] = []
    for u in (try? fm.contentsOfDirectory(at: map, includingPropertiesForKeys: nil)) ?? [] where u.pathExtension == "json" {
      guard let data = try? Data(contentsOf: u) else {
        if Opslag.open() { Opslag.zetApart(u, verplaats: true) } else { opSlot = true }
        continue
      }
      if let g = try? d.decode(BewaardGesprek.self, from: data) { nieuw.append(g) } else { Opslag.zetApart(u, verplaats: true) }
    }
    let (m, stand) = Opslag.lees(GesprekMap.self, uit: mappenBestand)
    guard !opSlot, stand.geladen else { print("[Bewaard] op slot: niet gelezen"); return }
    lijst = nieuw.sorted { $0.datum > $1.datum }
    mappen = m
    geladen = true
    ruimArchiefOp()
  }

  /// Was het op slot, dan nu opnieuw lezen (na ontgrendelen, Opslag.swift). Geeft terug of de lijst er is.
  @discardableResult func herlaadAlsNodig() -> Bool {
    if !geladen { laad() }
    return geladen
  }

  /// Na elk antwoord: het hele gesprek opnieuw wegschrijven (klein bestand). Zonder antwoord van Melo: niets.
  /// `bestanden`, `plaatjes`, `klaar`: wat er per bericht-id bij hoort (Chat). Een bestand of plaatje dat nog in tmp staat, gaat
  /// eerst naar de map van dit gesprek (bijlageMap), want tmp ruimt iOS op en Bestanden.ruimOp na een dag.
  func bewaar(id: UUID, berichten: [MeloBericht], bestanden: [UUID: (URL, BewaardBijlage)] = [:], plaatjes: [UUID: (URL, BewaardBijlage)] = [:], klaar: [UUID: [BewaardKlaar]] = [:]) {
    if Droog.nep { return }   // proef (-droog, 14 nov): geen 1000 gesprekken in je lijst
    Droog.noteer(.gesprek, id.uuidString)   // -opruimen: na het gesprek weer weg
    guard aan, herlaadAlsNodig() else { return }
    let regels = berichten.filter { !$0.tekst.isEmpty }.map { b -> BewaardGesprek.Regel in
      var r = Self.regel(b)
      r.id = b.id
      r.bestand = bestanden[b.id].flatMap { vastzetten($0.0, $0.1, gesprek: id) }
      r.plaatje = plaatjes[b.id].flatMap { vastzetten($0.0, $0.1, gesprek: id) }
      r.klaar = klaar[b.id].flatMap { $0.isEmpty ? nil : $0 }
      r.foto = b.beeld.flatMap { fotoVastzetten($0, bericht: b.id, gesprek: id) }
      return r
    }
    guard regels.contains(where: { !$0.ik }), let eerste = regels.first(where: \.ik) else { return }
    let titel = String(eerste.tekst.replacingOccurrences(of: "\n", with: " ").prefix(60))
    let was = lijst.first { $0.id == id }
    // Niets nieuws (een gesprek alleen geopend): niet opnieuw schrijven, anders schoof het bij openen bovenaan de lijst.
    if let was, was.regels == regels { return }
    let g = BewaardGesprek(id: id, datum: Date(), titel: titel, regels: regels, map: was?.map, vast: was?.vast, mapZelf: was?.mapZelf, postbus: was?.postbus)
    guard schrijf(g) else { return }
    lijst.removeAll { $0.id == id }
    lijst.insert(g, at: 0)
    ruimBijlagenOp(gesprek: g)
  }

  /// De map met bestanden en plaatjes van één gesprek. Naast de .json, dus ook versleuteld en niet in de back-up; laad() leest
  /// alleen .json, wis(_:) en wisAlles() halen hem mee weg.
  func bijlageMap(_ gesprek: UUID) -> URL { map.appending(path: gesprek.uuidString + ".bestanden", directoryHint: .isDirectory) }
  /// Waar een bewaarde bijlage staat, of nil als hij er niet meer is.
  func url(_ b: BewaardBijlage, gesprek: UUID) -> URL? {
    let u = bijlageMap(gesprek).appending(path: b.naam)
    return FileManager.default.fileExists(atPath: u.path) ? u : nil
  }
  /// Kopieert een bestand naar de map van het gesprek (als het daar nog niet staat). nil als dat niet lukt.
  private func vastzetten(_ bron: URL, _ b: BewaardBijlage, gesprek: UUID) -> BewaardBijlage? {
    if Droog.nep { return nil }
    let fm = FileManager.default
    let doel = bijlageMap(gesprek).appending(path: b.naam)
    if doel.standardizedFileURL == bron.standardizedFileURL || fm.fileExists(atPath: doel.path) { return fm.fileExists(atPath: doel.path) ? b : nil }
    guard fm.fileExists(atPath: bron.path), (try? fm.createDirectory(at: doel.deletingLastPathComponent(), withIntermediateDirectories: true)) != nil,
          let data = try? Data(contentsOf: bron), (try? data.write(to: doel, options: [.atomic, .completeFileProtection])) != nil else { return nil }
    return b
  }
  /// Je eigen foto (MeloBericht.beeld) naar <gesprek>.bestanden/<bericht>/foto.jpg, versleuteld zoals de rest. Staat hij er
  /// al, dan niet opnieuw schrijven. nil als schrijven niet lukt (dan staat de regel er zonder foto, zoals voor 8 nov).
  private func fotoVastzetten(_ data: Data, bericht: UUID, gesprek: UUID) -> BewaardBijlage? {
    if Droog.nep { return nil }
    let b = BewaardBijlage(naam: bericht.uuidString + "/foto.jpg", soort: "jpg")
    let doel = bijlageMap(gesprek).appending(path: b.naam), fm = FileManager.default
    if fm.fileExists(atPath: doel.path) { return b }
    guard (try? fm.createDirectory(at: doel.deletingLastPathComponent(), withIntermediateDirectories: true)) != nil,
          (try? data.write(to: doel, options: [.atomic, .completeFileProtection])) != nil else { return nil }
    return b
  }
  /// De bewaarde foto bij een regel, of nil (geen foto, of het bestand is weg).
  func foto(_ r: BewaardGesprek.Regel, gesprek: UUID) -> Data? {
    guard let f = r.foto, let u = url(f, gesprek: gesprek) else { return nil }
    return try? Data(contentsOf: u)
  }
  /// Bijlagen die bij geen enkel bericht meer horen (een nieuw antwoord, "opnieuw"): weg.
  private func ruimBijlagenOp(gesprek g: BewaardGesprek) {
    // `naam` is "<bericht-id>/<bestandsnaam>": per bericht een eigen map, zodat twee keer "Romeinen.pdf" elkaar niet overschrijft.
    let houd = Set(g.regels.flatMap { [$0.bestand?.naam, $0.plaatje?.naam, $0.foto?.naam].compactMap { $0?.split(separator: "/").first.map(String.init) } })
    let fm = FileManager.default
    for u in (try? fm.contentsOfDirectory(at: bijlageMap(g.id), includingPropertiesForKeys: nil)) ?? [] where !houd.contains(u.lastPathComponent) {
      try? fm.removeItem(at: u)
    }
  }

  /// Eén bericht als bewaarde regel, zonder bijlagen.
  static func regel(_ b: MeloBericht) -> BewaardGesprek.Regel {
    let x = [b].map { BewaardGesprek.Regel(ik: $0.ik, tekst: $0.tekst, fotos: $0.fotos.isEmpty ? nil : $0.fotos,
                                                                                     recepten: $0.recepten.isEmpty ? nil : $0.recepten, plekken: $0.plekken.isEmpty ? nil : $0.plekken,
                                                                                     ritten: $0.ritten.isEmpty ? nil : $0.ritten,
                                                                                     reizen: $0.reizen.isEmpty ? nil : $0.reizen, open: $0.open.isEmpty ? nil : $0.open,
                                                                                     contact: $0.contact, route: $0.route, afspraken: $0.afspraken.isEmpty ? nil : $0.afspraken,
                                                                                     links: $0.links.isEmpty ? nil : $0.links, uitgeschreven: $0.uitgeschreven) }
    var r = x[0]; r.vlucht = b.vlucht; r.nieuws = b.nieuws.isEmpty ? nil : b.nieuws
    r.mappenBronnen = b.mappenBronnen.isEmpty ? nil : b.mappenBronnen
    if StappenRegels.toon(b.stappen) { r.stappen = b.stappen }
    r.taal = b.taal?.rawValue
    return r
  }

  /// Vraag Melo met de actieknop, Opdrachten of Siri (Intenties.swift, 31 okt; "kunnen we het maken dat het dan als
  /// chat blijft op melo? in een map actieknop"): één gesprek per keer dat je Vraag Melo opent, met elke vraag en elk antwoord
  /// uit dat venster, in de map Actieknop. Die map maakt Melo zelf en deelt hij niet anders in. `open`: de iPhone is niet op
  /// slot. Op slot zijn de bestanden versleuteld: dan bewaart Melo niets, anders zou een leeg ingelezen lijst de mappen
  /// overschrijven.
  @discardableResult func bewaarUitActieknop(id: UUID, rondes: [ActieknopRonde], open: Bool) -> Bool {
    guard aan, open, let eerste = rondes.first else { return false }
    // Op de achtergrond gestart terwijl de iPhone op slot was: dan zijn de lijst en de mappen leeg ingelezen.
    laad()
    guard geladen else { return false }
    let m = mappen.first { $0.actieknop == true } ?? {
      var m = GesprekMap(naam: L("Actieknop", "Action button", "Aktionstaste")); m.actieknop = true
      mappen.insert(m, at: 0); bewaarMappen(); return m
    }()
    let was = lijst.first { $0.id == id }
    let g = BewaardGesprek(id: id, datum: Date(), titel: String(eerste.vraag.replacingOccurrences(of: "\n", with: " ").prefix(60)),
                           regels: rondes.flatMap { [.init(ik: true, tekst: $0.vraag), .init(ik: false, tekst: $0.antwoord, recepten: $0.recepten.isEmpty ? nil : $0.recepten, plekken: $0.plekken.isEmpty ? nil : $0.plekken,
                                                                                              ritten: $0.ritten.isEmpty ? nil : $0.ritten, reizen: $0.reizen.isEmpty ? nil : $0.reizen, open: $0.open.isEmpty ? nil : $0.open)] },
                           map: was?.map ?? m.id, vast: was?.vast, mapZelf: true)
    guard schrijf(g) else { return false }
    lijst.removeAll { $0.id == id }
    lijst.insert(g, at: 0)
    return true
  }

#if MELO_WHATSAPP
  /// Melo op WhatsApp (WhatsApp.swift): per dag één gesprek "WhatsApp", aangevuld met elke vraag en elk antwoord.
  /// Het ID volgt uit de dag, zodat een tweede vraag op dezelfde dag in hetzelfde gesprek komt.
  /// `postbus`: de ID van de envelop. Komt dezelfde envelop nog eens (/klaar mislukte), dan niet dubbel (D-12).
  /// Geeft terug of het stuk nu in Gesprekken staat; alleen dan mag de server het wissen.
  @discardableResult func voegToeUitWhatsApp(_ s: WhatsAppStuk, postbus: String? = nil) -> Bool {
    guard aan, herlaadAlsNodig() else { return false }
    if let postbus, lijst.contains(where: { $0.postbus?.contains(postbus) == true }) { return true }
    let datum = Date(timeIntervalSince1970: s.wanneer / 1000)
    let id = Self.whatsappID(datum)
    var g = lijst.first { $0.id == id }
      ?? BewaardGesprek(id: id, datum: datum, titel: "WhatsApp · " + datum.formatted(date: .abbreviated, time: .omitted), regels: [])
    g.regels += [.init(ik: true, tekst: s.vraag), .init(ik: false, tekst: s.antwoord)]
    g.datum = max(g.datum, datum)
    if let postbus { g.postbus = Array(((g.postbus ?? []) + [postbus]).suffix(500)) }
    guard schrijf(g) else { return false }
    lijst.removeAll { $0.id == id }
    lijst.append(g)
    lijst.sort { $0.datum > $1.datum }
    return true
  }

  /// Het gesprek van die dag, op de klok van deze iPhone (D-12). Tot 5 nov was de dag die van UTC: een bericht om 00:30
  /// kwam dan bij gisteren. Het ID blijft hash("whatsapp-jjjj-mm-dd"), dus een oud gesprek van UTC-dag X is nu het gesprek
  /// van dag X hier. Dat klopt voor alles behalve een bericht tussen middernacht en 01:00 of 02:00 van vóór deze bouw: dat
  /// blijft bij de dag ervoor staan (per regel is er geen tijd bewaard om het te verplaatsen).
  nonisolated static func whatsappID(_ datum: Date, tijdzone: TimeZone = .current) -> UUID {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.timeZone = tijdzone
    f.dateFormat = "yyyy-MM-dd"
    let h = Array(SHA256.hash(data: Data(("whatsapp-" + f.string(from: datum)).utf8)))
    return h.withUnsafeBufferPointer { NSUUID(uuidBytes: $0.baseAddress) as UUID }
  }
#endif

  /// Archief (29 nov: "hoezo kan ik geen threads verwijderen?"): een verwijderd gesprek gaat 30 dagen naar Archief
  /// (een map naast de gesprekken die laad() niet leest), met Zet terug. Na 30 dagen gaat het echt weg.
  var archief: URL { map.appending(path: "Archief", directoryHint: .isDirectory) }
  func archiveer(_ id: UUID) {
    if Droog.aan { return }   // proef: je gesprekken en het archief blijven zoals ze waren
    let fm = FileManager.default
    try? fm.createDirectory(at: archief, withIntermediateDirectories: true)
    for u in [bestand(id), bijlageMap(id)] where fm.fileExists(atPath: u.path) {
      let doel = archief.appending(path: u.lastPathComponent)
      try? fm.removeItem(at: doel)
      try? fm.moveItem(at: u, to: doel)
      try? fm.setAttributes([.modificationDate: Date()], ofItemAtPath: doel.path)
    }
    lijst.removeAll { $0.id == id }
  }
  func zetTerug(_ id: UUID) {
    if Droog.aan { return }
    let fm = FileManager.default
    for naam in [id.uuidString + ".json", id.uuidString + ".bestanden"] {
      let u = archief.appending(path: naam)
      if fm.fileExists(atPath: u.path) { try? fm.moveItem(at: u, to: map.appending(path: naam)) }
    }
    laad()
  }
  /// Wat langer dan 30 dagen in Archief staat, echt weg.
  func ruimArchiefOp(nu: Date = Date()) {
    if Droog.aan { return }
    let fm = FileManager.default
    for u in (try? fm.contentsOfDirectory(at: archief, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
      let d = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? nu
      if nu.timeIntervalSince(d) > 30 * 86_400 { try? fm.removeItem(at: u) }
    }
  }

  func wis(_ id: UUID) {
    try? FileManager.default.removeItem(at: bestand(id))
    try? FileManager.default.removeItem(at: bijlageMap(id))
    lijst.removeAll { $0.id == id }
  }

  /// Alle gesprekken weg, en de mappen ook (een lege map zonder gesprekken heeft geen zin, en de naam kan iets zeggen).
  /// De hele map gaat weg, ook wat niet in `lijst` stond (op slot ingelezen, of .kapot); daarna een lege map (D-01).
  func wisAlles() {
    let fm = FileManager.default
    for u in (try? fm.contentsOfDirectory(at: map, includingPropertiesForKeys: nil)) ?? [] { try? fm.removeItem(at: u) }
    try? fm.removeItem(at: map)
    try? fm.createDirectory(at: map, withIntermediateDirectories: true)
    Opslag.geenBackup(map)
    lijst = []; mappen = []
    geladen = true
  }

#if DEBUG
  /// `-mappenProef`: voorbeeldgesprekken en drie mappen, voor screenshots in de simulator. Wist eerst wat er stond.
  func vulProef() {
    wisAlles()
    let nu = Date()
    let noor = nieuweMap("Noor"), reis = nieuweMap(L("Vakantie Kreta", "Crete trip", "Urlaub Kreta")), geld = nieuweMap(L("Belasting", "Taxes", "Steuern"))
    mappen[mappen.firstIndex { $0.id == geld.id }!].open = false; bewaarMappen()
    let voorbeelden: [(String, String, Double, UUID?, Bool)] = [
      (L("Noor slaapt slecht sinds de vakantie", "Noor sleeps badly since the holiday", "Noor schläft schlecht seit dem Urlaub"), L("Dat komt vaak voor na een andere slaapplek.", "That often happens after sleeping somewhere else.", "Das kommt oft vor nach einem anderen Schlafplatz."), 0.2, noor.id, true),
      (L("Cadeau voor Noor, 6 jaar", "Gift for Noor, age 6", "Geschenk für Noor, 6 Jahre"), L("Een tekenset of een eerste fiets.", "A drawing set or a first bike.", "Ein Malset oder ein erstes Fahrrad."), 30, noor.id, false),
      (L("Maak een paklijst voor Kreta", "Make a packing list for Crete", "Mach eine Packliste für Kreta"), L("Voor een week Kreta:\n• Zonnebrand\n• Waterschoenen\n• Een trui voor de avond\n• Opladers en paspoort", "For a week in Crete:\n• Sunscreen\n• Water shoes\n• A sweater for the evening\n• Chargers and passport", "Für eine Woche Kreta:\n• Sonnencreme\n• Wasserschuhe\n• Ein Pulli für den Abend\n• Ladegeräte und Pass"), 3, reis.id, false),
      (L("Aangifte vóór 1 mei?", "File taxes before May 1?", "Steuererklärung vor dem 1. Mai?"), L("Ja, meestal vóór 1 mei.", "Yes, usually before May 1.", "Ja, meist vor dem 1. Mai."), 50, geld.id, false),
      (L("Plan mijn week", "Plan my week", "Plane meine Woche"), L("Dinsdag en donderdag heb je tijd.", "You have time on Tuesday and Thursday.", "Dienstag und Donnerstag hast du Zeit."), 1, nil, true),
      (L("Recept voor pompoensoep", "Pumpkin soup recipe", "Rezept für Kürbissuppe"), L("Met gember en kokosmelk.", "With ginger and coconut milk.", "Mit Ingwer und Kokosmilch."), 2, nil, false),
      (L("Schrijf een mail aan de verhuurder over de lekkende kraan", "Write an email to the landlord about the leaking tap", "Schreib eine Mail an den Vermieter wegen des tropfenden Hahns"), L("**Onderwerp: Lekkende kraan in de keuken**\n\nBeste meneer Jansen,\n\nDe kraan in de keuken lekt sinds een week. Kunt u iemand sturen om ernaar te kijken? Ik ben doordeweeks na 17:00 thuis.\n\nMet vriendelijke groet,\nRobin", "**Subject: Leaking kitchen tap**\n\nDear Mr Jansen,\n\nThe kitchen tap has been leaking for a week. Could you send someone to take a look? I'm home on weekdays after 5 pm.\n\nKind regards,\nRobin", "**Betreff: Tropfender Wasserhahn in der Küche**\n\nSehr geehrter Herr Jansen,\n\nder Wasserhahn in der Küche tropft seit einer Woche. Können Sie jemanden vorbeischicken? Ich bin werktags ab 17 Uhr zu Hause.\n\nMit freundlichen Grüßen\nRobin"), 26, nil, false),
      (L("Maak een presentatie over Melo voor school", "Make a presentation about Melo for school", "Mach eine Präsentation über Melo für die Schule"), L("**Dia 1: Wat is Melo**\n• Een AI op je iPhone\n• Kamelo kan niet meelezen\n**Dia 2: Wat het doet**\n• Agenda, lijstjes, brieven\n**Dia 3: Waarom lokaal**\n• Niemand leest mee\n**Dia 4: Zo begin je**\n• Download Melo\n• Stel je eerste vraag", "**Slide 1: What is Melo**\n• An AI on your iPhone\n• Kamelo can’t read along\n**Slide 2: What it does**\n• Calendar, lists, letters\n**Slide 3: Why local**\n• Nobody reads along\n**Slide 4: How to start**\n• Download Melo\n• Ask your first question", "**Folie 1: Was ist Melo**\n• Eine KI auf deinem iPhone\n• Kamelo kann nicht mitlesen\n**Folie 2: Was sie tut**\n• Kalender, Listen, Briefe\n**Folie 3: Warum lokal**\n• Niemand liest mit\n**Folie 4: So fängst du an**\n• Lade Melo\n• Stell deine erste Frage"), 5, nil, false),
      (L("Wat betekent mijn bloeduitslag?", "What does my blood test mean?", "Was bedeutet mein Blutbild?"), L("Je ijzer is wat laag.", "Your iron is a bit low.", "Dein Eisen ist etwas niedrig."), 24 * 4, nil, false),
    ]
    for (vraag, antwoord, uren, map, vast) in voorbeelden {
      let g = BewaardGesprek(id: UUID(), datum: nu.addingTimeInterval(-uren * 3600), titel: vraag, regels: [.init(ik: true, tekst: vraag), .init(ik: false, tekst: antwoord)],
                             map: map, vast: vast ? true : nil, mapZelf: map == nil ? nil : true)
      herschrijf(g); lijst.append(g)
    }
    lijst.sort { $0.datum > $1.datum }
  }
#endif

  // MARK: mappen (Mappen.swift)

  /// Vergeet alles in Over jou wist ook de mappen: een map kan heten naar iemand uit Over jou ("Noor").
  func wisMappen() {
    guard herlaadAlsNodig() else { try? FileManager.default.removeItem(at: mappenBestand); mappen = []; return }
    for i in lijst.indices where lijst[i].map != nil { lijst[i].map = nil; lijst[i].mapZelf = nil; herschrijf(lijst[i]) }
    mappen = []
    try? FileManager.default.removeItem(at: mappenBestand)
  }

  private func bewaarMappen() {
    if Droog.nep { return }   // proef (-droog, 14 nov): je gesprekkenlijst blijft zoals hij is
    guard herlaadAlsNodig() else { return }
    guard !mappen.isEmpty else { try? FileManager.default.removeItem(at: mappenBestand); return }
    Opslag.schrijf(mappen, naar: mappenBestand)
  }

  /// Een gesprek opnieuw wegschrijven zonder de datum te veranderen (map, vastzetten): het springt dan niet naar boven.
  private func herschrijf(_ g: BewaardGesprek) { schrijf(g) }

  /// Eén gesprek wegschrijven, alleen als de lijst gelezen is.
  @discardableResult private func schrijf(_ g: BewaardGesprek) -> Bool {
    guard herlaadAlsNodig(), let data = try? JSONEncoder().encode(g) else { return false }
    return Opslag.schrijf(data, naar: bestand(g.id))
  }

  private func werk(_ id: UUID, _ f: (inout BewaardGesprek) -> Void) {
    guard let i = lijst.firstIndex(where: { $0.id == id }) else { return }
    f(&lijst[i]); herschrijf(lijst[i])
  }

  /// Een nieuwe map bovenaan; geeft hem terug zodat de lijst meteen om een naam kan vragen.
  @discardableResult func nieuweMap(_ naam: String = L("Nieuwe map", "New folder", "Neuer Ordner")) -> GesprekMap {
    let m = GesprekMap(naam: String(naam.prefix(40)))
    mappen.insert(m, at: 0); bewaarMappen(); return m
  }

  func hernoem(map id: UUID, naar naam: String) {
    let t = naam.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty, let i = mappen.firstIndex(where: { $0.id == id }) else { return }
    mappen[i].naam = String(t.prefix(40)); bewaarMappen()
  }

  /// Map weg; de gesprekken erin blijven, los onder de dagen.
  func verwijder(map id: UUID) {
    if let m = mappen.first(where: { $0.id == id }), let o = Onderwerp.allCases.first(where: { $0.naam.localizedCaseInsensitiveCompare(m.naam) == .orderedSame }) {
      Self.geweigerd.insert(o.rawValue)
    }
    for g in lijst where g.map == id { werk(g.id) { $0.map = nil; $0.mapZelf = true } }
    mappen.removeAll { $0.id == id }; bewaarMappen()
  }

  /// Alle gesprekken in een map weg; de map blijft (31 okt: bij Actieknop "de chats allemaal kunnen verwijderen. niet
  /// de map zelf", en bij elke andere map ook).
  func wisGesprekken(in map: UUID) {
    for g in lijst where g.map == map { wis(g.id) }
  }

  func klap(map id: UUID) {
    guard let i = mappen.firstIndex(where: { $0.id == id }) else { return }
    mappen[i].open.toggle(); bewaarMappen()
  }

  func zetVast(_ id: UUID, _ aan: Bool) { werk(id) { $0.vast = aan ? true : nil } }

  /// Een gesprek in een map zetten (nil: eruit). Een dichte map gaat open, zodat je ziet waar het heen ging.
  /// `zelf`: jij deed het (menu, slepen); dan deelt Melo dit gesprek niet meer vanzelf in.
  func verplaats(_ id: UUID, naar map: UUID?, zelf: Bool = true) {
    if let map, !mappen.contains(where: { $0.id == map }) { return }
    werk(id) { g in g.map = map; if zelf { g.mapZelf = true } }
    if let map, let i = mappen.firstIndex(where: { $0.id == map }), !mappen[i].open { mappen[i].open = true; bewaarMappen() }
  }

  /// Wat Melo al probeerde in te delen, bij deze set mappen (een nieuwe of hernoemde map: opnieuw proberen).
  private var geprobeerd = Set<String>()
  private var sorteert = false
  /// Melo deelt losse gesprekken zelf in, op deze iPhone (MapKiezer). Eén gesprek per keer, hooguit `hooguit` per ronde;
  /// nooit een gesprek dat jij zelf verplaatste. `over`: de zinnen uit Over jou (leeg bij een gesprek zonder Over jou).
  func sorteer(over: [String], hooguit: Int = 8) async {
    guard !sorteert else { return }
    sorteert = true; defer { sorteert = false }
    herzienOpOnderwerp()
    for _ in 0..<hooguit {
      let teken = mappen.map { "\($0.id)\($0.naam)" }.joined()
      guard let g = lijst.prefix(40).first(where: { $0.map == nil && $0.mapZelf != true && !geprobeerd.contains("\($0.id)|\($0.regels.count)|\(teken)") }) else { return }
      geprobeerd.insert("\(g.id)|\(g.regels.count)|\(teken)")
      let tekst = MapKiezer.tekst(g)
      // Eerst jouw eigen mappen (naam in het gesprek, of het model van Apple).
      // Niet in de map Actieknop: daar komt alleen wat je met Vraag Melo vroeg.
      let eigen = mappen.filter { $0.actieknop != true }.map { ($0.id, $0.naam) }
      if !eigen.isEmpty, let id = await MapKiezer.kies(gesprek: tekst, uit: eigen, over: over) {
        // Intussen zelf verplaatst of de map weg: niets doen.
        guard let nu = lijst.first(where: { $0.id == g.id }), nu.map == nil, nu.mapZelf != true else { continue }
        verplaats(g.id, naar: id, zelf: false)
        continue
      }
      // Anders op onderwerp (31 okt), alleen op wat jij typte: staat die map er, dan erin; anders een nieuwe map zodra er
      // twee gesprekken over zijn.
      guard let o = await Onderwerp.van(Onderwerp.jouwWoorden(g)) else { continue }
      onderwerpVan[g.id] = o
      if let m = mappen.first(where: { $0.actieknop != true && $0.naam.localizedCaseInsensitiveCompare(o.naam) == .orderedSame }) {
        verplaats(g.id, naar: m.id, zelf: false)
      } else if !Self.geweigerd.contains(o.rawValue),
                let ander = lijst.first(where: { $0.id != g.id && $0.map == nil && $0.mapZelf != true && onderwerpVan[$0.id] == o }) {
        let m = nieuweMap(o.naam)
        verplaats(g.id, naar: m.id, zelf: false); verplaats(ander.id, naar: m.id, zelf: false)
      }
    }
  }
  /// Eén keer: wat Melo met de eerste, te losse regel in een onderwerpmap zette (31 okt: "Wat kan je allemaal?" onder
  /// Gezondheid) opnieuw bekijken met de strenge regel op woorden. Klopt het niet meer, dan eruit; Melo deelt het daarna
  /// opnieuw in. Wat jij zelf verplaatste blijft staan.
  private func herzienOpOnderwerp() {
    guard !UserDefaults.standard.bool(forKey: "onderwerpHerzien1") else { return }
    UserDefaults.standard.set(true, forKey: "onderwerpHerzien1")
    for g in lijst where g.mapZelf != true {
      guard let m = mappen.first(where: { $0.id == g.map }),
            let o = Onderwerp.allCases.first(where: { $0.naam.localizedCaseInsensitiveCompare(m.naam) == .orderedSame }) else { continue }
      if Onderwerp.opWoorden(Onderwerp.jouwWoorden(g)) != o { werk(g.id) { $0.map = nil } }
    }
    // Een onderwerpmap die zo leeg raakte: weg.
    for m in mappen where Onderwerp.allCases.contains(where: { $0.naam.localizedCaseInsensitiveCompare(m.naam) == .orderedSame }) && !lijst.contains(where: { $0.map == m.id }) {
      mappen.removeAll { $0.id == m.id }
    }
    bewaarMappen()
  }

  /// Het onderwerp van losse gesprekken, zolang de app open is (voor de tweede in dezelfde ronde of later).
  private var onderwerpVan: [UUID: Onderwerp] = [:]
  /// Onderwerpen waarvan je Melo's map weggooide: daar maakt Melo geen nieuwe meer voor.
  static var geweigerd: Set<String> {
    get { Set(UserDefaults.standard.stringArray(forKey: "onderwerpGeweigerd") ?? []) }
    set { UserDefaults.standard.set(Array(newValue), forKey: "onderwerpGeweigerd") }
  }

  /// Melo's instructies met bewaren aan: de zin "het gesprek bestaat alleen zolang dit venster open is" klopt dan niet.
  static func instructies(_ basis: String) -> String {
    let vervang = [
      ("Het gesprek bestaat alleen zolang dit venster open is. Zeg nooit dat je iets opslaat, bewaart of meeleest.",
       "Gesprekken worden bewaard, versleuteld en alleen op deze iPhone, en de gebruiker wist ze zelf. Zeg nooit dat je meeleest."),
      ("The chat only exists while this window is open. Never say you store, keep or read along with anything.",
       "Chats are kept, encrypted and only on this iPhone, and the user erases them themselves. Never say you read along."),
      ("Das Gespräch gibt es nur, solange dieses Fenster offen ist. Sag nie, dass du etwas speicherst, aufbewahrst oder mitliest.",
       "Gespräche werden gespeichert, verschlüsselt und nur auf diesem iPhone, und der Nutzer löscht sie selbst. Sag nie, dass du mitliest."),
    ]
    var r = basis
    for (oud, nieuw) in vervang { r = r.replacingOccurrences(of: oud, with: nieuw) }
    return r
  }

  /// Het vaste antwoord over privacy, met bewaren aan.
  static func bijgesteld(_ a: String) -> String {
    let vervang = [
      ("Dit gesprek bewaar ik niet: wat je hier typt blijft op je iPhone en is weg zodra je de app sluit.",
       "Ik bewaar je gesprekken en de foto's die je meestuurt, versleuteld en alleen op je iPhone. Je ziet en wist ze zelf onder Gesprekken."),
      ("I don’t keep this chat: what you type stays on your iPhone and is gone once you close the app.",
       "I keep your chats and the photos you send, encrypted and only on your iPhone. You see and erase them yourself under Chats."),
      ("Dieses Gespräch speichere ich nicht: Was du hier tippst, bleibt auf deinem iPhone und ist weg, sobald du die App schließt.",
       "Ich speichere deine Gespräche und die Fotos, die du mitschickst, verschlüsselt und nur auf deinem iPhone. Du siehst und löschst sie selbst unter Gespräche."),
    ]
    var r = a
    for (oud, nieuw) in vervang { r = r.replacingOccurrences(of: oud, with: nieuw) }
    return r
  }

  /// Voor een gesprek dat je weer opent: de laatste regels als achtergrond voor de AI (die ziet een verse sessie).
  static func samenvatting(_ g: BewaardGesprek) -> String {
    let laatste = g.regels.suffix(6).map { ($0.ik ? L("Gebruiker: ", "User: ", "Nutzer: ") : "Melo: ") + String($0.tekst.prefix(300)) }
    return L("Eerder in dit gesprek (alleen als achtergrond):\n", "Earlier in this chat (background only):\n", "Früher in diesem Gespräch (nur als Hintergrund):\n")
      + laatste.joined(separator: "\n")
  }
}

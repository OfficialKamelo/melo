// "Over jou": wat Melo over je weet. Wat je zelf schrijft, plus wat Melo vanzelf onthoudt uit wat je vertelt (alleen blijvende
// feiten over jou; sinds 16 okt zonder "Onthouden?"-vraag: "melo moet gwn automatisch een profiel maken"), versleuteld op deze Mac (AES-GCM; de sleutel
// blijft op deze Mac, zie `Sleutel` en SLEUTEL.md). Geen iCloud, geen server: Kamelo en Apple kunnen er niet bij. Het gesprek zelf wordt nog steeds
// sinds 24 okt bewaard in een eigen bestand (Gesprekken.swift), met dezelfde sleutel.
// Kort gehouden: de AI van Apple ziet maar ~4000 tokens tegelijk, dus het profiel mag niet meer dan een paar honderd zijn.
import Foundation
import CryptoKit
import Security
import FoundationModels

// L() staat in Talen.swift.

/// Eén onthouden feit. Sinds 22 okt (top 5, "Over jou die je kunt nakijken") met waar het vandaan komt (`Bron`) en of het
/// gevoelig is (gezondheid, relatie, geld, geloof, geaardheid): een gevoelig feit gaat alleen mee als je vraag erover gaat.
/// Zelfde velden als `Feit` op de iPhone (App/OverJou.swift). Oude profielen hebben beide velden niet: dan "gesprek" en
/// `gevoelig` volgens de woordenlijst (OverJouBron.swift), zodat een bestaand profiel gewoon opent.
struct Feit: Identifiable, Codable, Equatable {
  var id = UUID(); var tekst: String; var datum = Date()
  var bron: Bron = .gesprek
  var gevoelig: Bool
  /// Alleen in Eerder (14 nov, Vervangen.swift): door welk feit, wanneer en waarom dit niet meer geldt.
  var vervangenDoor: String? = nil
  var vervangenOp: Date? = nil
  var reden: Vervangen.Reden? = nil
  init(id: UUID = UUID(), tekst: String, datum: Date = Date(), bron: Bron = .gesprek, gevoelig: Bool? = nil) {
    self.id = id; self.tekst = tekst; self.datum = datum; self.bron = bron; self.gevoelig = gevoelig ?? Geheugen.gevoelig(tekst)
  }
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    id = try c.decode(UUID.self, forKey: .id); tekst = try c.decode(String.self, forKey: .tekst); datum = try c.decode(Date.self, forKey: .datum)
    // Een onbekende bron (uit een nieuwere versie) is geen reden om het hele profiel niet te openen.
    bron = (try? c.decodeIfPresent(Bron.self, forKey: .bron)) ?? .gesprek
    gevoelig = (try? c.decodeIfPresent(Bool.self, forKey: .gevoelig)) ?? Geheugen.gevoelig(tekst)
    vervangenDoor = try? c.decodeIfPresent(String.self, forKey: .vervangenDoor)
    vervangenOp = try? c.decodeIfPresent(Date.self, forKey: .vervangenOp)
    reden = (try? c.decodeIfPresent(Vervangen.Reden.self, forKey: .reden)) ?? nil
  }
}

struct Profiel: Codable, Equatable {
  var naam = ""     // eigen veld sinds 17 okt (de maker typte zijn naam in Over jou); gaat als "Ik heet …" mee naar de AI
  var overJou = ""
  var feiten: [Feit] = []
  var leert = true  // Melo leert je kennen: onthoudt na een bericht vanzelf wat blijvend is. Uit = er komt niets bij.
  /// Wat niet meer geldt (14 nov, Vervangen.swift): bewaard met het feit dat ervoor in de plaats kwam. Gaat nooit naar de AI.
  var eerder: [Feit] = []
  /// Feiten die deze versie niet kon lezen (17 nov: één kapot feit maakte heel Over jou onleesbaar). Ze staan niet in Over jou
  /// en gaan nooit naar de AI, maar blijven ongewijzigd in het bestand staan: een nieuwere Melo kan ze misschien wel lezen.
  var onleesbaar: [JSONWaarde] = []
  /// Welke vorm het bestand heeft (sinds 5 nov, data-audit D-02). Oudere profielen hebben het niet: dat is versie 0.
  static let versie = 1
  enum CodingKeys: String, CodingKey { case naam, overJou, feiten, leert = "voorstellen", versie, eerder }  // oude naam in bestaande profielen
  init(naam: String = "", overJou: String = "", feiten: [Feit] = [], leert: Bool = true, eerder: [Feit] = []) {
    self.naam = naam; self.overJou = overJou; self.feiten = feiten; self.leert = leert; self.eerder = eerder
  }
  /// Profielen van vóór 17 okt hebben geen naam: dan leeg (anders ging een bestaand profiel op slot).
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    naam = c.of(.naam, "")
    overJou = c.of(.overJou, "")
    leert = c.of(.leert, true)
    // Per feit (17 nov): een feit dat niet leest wordt overgeslagen en gelogd; de rest van Over jou blijft.
    let ruw = (try? c.decodeIfPresent([JSONWaarde].self, forKey: .feiten)) ?? []
    let los = (try? c.decodeIfPresent([Los<Feit>].self, forKey: .feiten)) ?? []
    if los.count == ruw.count {
      feiten = los.compactMap(\.waarde)
      onleesbaar = zip(los, ruw).filter { $0.0.waarde == nil }.map(\.1)
    } else {
      feiten = los.compactMap(\.waarde)
    }
    if !onleesbaar.isEmpty { print("[Over jou] \(onleesbaar.count) van \(ruw.count) feiten niet te lezen: overgeslagen, ze blijven in het bestand staan") }
    eerder = c.losseLijst(Feit.self, .eerder) ?? []
  }
  func encode(to e: Encoder) throws {
    var c = e.container(keyedBy: CodingKeys.self)
    try c.encode(naam, forKey: .naam); try c.encode(overJou, forKey: .overJou)
    // De feiten, en daarachter ongewijzigd wat deze versie niet kon lezen.
    var f = c.nestedUnkeyedContainer(forKey: .feiten)
    for x in feiten { try f.encode(x) }
    for x in onleesbaar { try f.encode(x) }
    try c.encode(leert, forKey: .leert); try c.encode(Self.versie, forKey: .versie)
    if !eerder.isEmpty { try c.encode(eerder, forKey: .eerder) }
  }
}

@MainActor final class Geheugen: ObservableObject {
  // Geen maximum op het aantal feiten (16 okt: "dit moet gwn onbeperkt worden"). Wel een budget per bericht: de AI van
  // Apple ziet maar ~4000 tokens tegelijk, dus er gaan hooguit `budget` tekens profiel mee (zie `achtergrond`, `stelVoor`).
  nonisolated static let maxOverJou = 600, maxNaam = 60, maxFeit = 120, budget = 1600, maxEerder = 200
  /// Bij een vraag over jezelf of je geheugen ("hoe wil ik dingen? kijk uit je geheugen"): het hele geheugen, tot 8000 tekens.
  /// Alleen dan: elke vraag het hele geheugen zou per bericht ~2000 tokens kosten (2 dec: "zo weinig mogelijk kost").
  nonisolated static let budgetAlles = 8000
  @Published private(set) var profiel: Profiel

  /// Het oude profiel kon na de overstap naar de nieuwe sleutel niet worden geopend (zie `Kluis.oudGewist`).
  @Published var oudGewist = false

  /// Er staat een "Over jou" op deze Mac, maar de sleutel opent hem niet (bijv. teruggezet op een andere Mac, of de chip weigert
  /// even). Dan bewaart Melo niets, anders overschreef de eerste klik het oude bestand voorgoed (onderzoek 17 okt). Vergeet alles
  /// begint opnieuw.
  @Published private(set) var opSlot = false

  init() {
    if let p = Kluis.lees() { profiel = Self.opgeruimd(p) } else { profiel = Profiel(); opSlot = Kluis.bestaat }
    oudGewist = Kluis.oudGewist
  }

  var leeg: Bool { (profiel.naam + profiel.overJou).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && profiel.feiten.isEmpty }

  func zetOverJou(_ t: String) { profiel.overJou = String(t.prefix(Self.maxOverJou)); bewaar() }
  func zetNaam(_ t: String) { profiel.naam = String(t.prefix(Self.maxNaam)); bewaar() }
  func zetLeert(_ aan: Bool) { profiel.leert = aan; bewaar() }

  /// Een feit onthouden. Een feit dat een ouder feit tegenspreekt (Vervangen.swift: zelfde soort zoals woonplaats of werk,
  /// zelfde lievelingsonderwerp, omgedraaid, rechtgezet, of volgens Gemma niet allebei waar: `ookVervangen`) zet het oude
  /// in Eerder. Dubbel = niets, maar het feit telt dan weer als net gezegd (zakt niet weg). Geen maximum. Geeft terug of er
  /// iets bijkwam.
  @discardableResult func onthoud(_ t: String, bron: Bron = .gesprek, ookVervangen: Set<UUID> = []) -> Bool {
    let tekst = String(t.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxFeit))
    guard !opSlot, !tekst.isEmpty else { return false }
    let weg = Self.vervangen(door: tekst, in: profiel.feiten, ook: ookVervangen)
    guard !weg.isEmpty || !Self.bekend(tekst, in: profiel) else { bevestig(tekst); return false }
    let nu = Date()
    Self.zetApart(weg, door: tekst, op: nu, in: &profiel)
    profiel.feiten.append(Feit(tekst: tekst, datum: nu, bron: bron))
    bewaar()
    return true
  }

  /// Welke feiten `tekst` vervangt, met de reden. `ook`: wat Gemma al als tegenspraak zag (zie `ookVervangen`).
  nonisolated static func vervangen(door tekst: String, in feiten: [Feit], ook: Set<UUID> = []) -> [(UUID, Vervangen.Reden)] {
    feiten.compactMap { f in
      if ook.contains(f.id) { return (f.id, .tegenspraak) }
      return Vervangen.vervangt(tekst, f.tekst, soort: eenmalig).map { (f.id, $0) }
    }
  }
  /// Zet de vervangen feiten in Eerder, met door wat, wanneer en waarom. Eerder houdt de nieuwste `maxEerder`.
  nonisolated static func zetApart(_ weg: [(UUID, Vervangen.Reden)], door tekst: String, op nu: Date, in p: inout Profiel) {
    for (id, reden) in weg {
      guard let i = p.feiten.firstIndex(where: { $0.id == id }) else { continue }
      var f = p.feiten.remove(at: i)
      f.vervangenDoor = tekst; f.vervangenOp = nu; f.reden = reden
      p.eerder.append(f)
    }
    if p.eerder.count > maxEerder { p.eerder.removeFirst(p.eerder.count - maxEerder) }
  }
  /// Weg uit Eerder: alles wat (via een keten) door een van deze teksten is vervangen. Wie een feit vergeet, vergeet ook
  /// wat eraan voorafging.
  nonisolated static func zonderKeten(_ teksten: Set<String>, in p: inout Profiel) {
    var weg = teksten
    while true {
      let nu = Set(p.eerder.filter { $0.vervangenDoor.map(weg.contains) ?? false }.map(\.tekst))
      p.eerder.removeAll { $0.vervangenDoor.map(weg.contains) ?? false }
      if nu.isEmpty { break }
      weg = nu
    }
  }
  /// Je zei iets opnieuw: het feit zakt dan niet meer weg (verval telt vanaf nu).
  private func bevestig(_ tekst: String) {
    let w = Self.woorden(tekst)
    guard let i = profiel.feiten.firstIndex(where: { Self.woorden($0.tekst) == w }), Date().timeIntervalSince(profiel.feiten[i].datum) > 3600 else { return }
    profiel.feiten[i].datum = Date(); bewaar()
  }

  /// Twijfelgevallen (zelfde begin of een gedeeld woord, maar geen regel) laat Melo Gemma 4 E4B beoordelen: "kunnen beide
  /// tegelijk waar zijn?" (Vervangen.oordeelVraag). Hooguit 3 kandidaten, die met de meeste gedeelde woorden eerst; nooit bij
  /// kinderen, familie of namen (Vervangen.magOordelen). Is Gemma niet geladen, dan blijft het bij de regels.
  /// `gelijkenis` wordt niet meer gebruikt (vectoren scheidden tegenspraak niet van verwant, VERVANGEN.md); blijft voor de aanroepers.
  func ookVervangen(door zin: String, gelijkenis: (String, [String]) async -> [Float]?) async -> Set<UUID> {
    let kern = Vervangen.kern(Vervangen.tekens(zin))
    let kandidaten = profiel.feiten
      .filter { Vervangen.vervangt(zin, $0.tekst, soort: Self.eenmalig) == nil && Vervangen.magOordelen(zin, $0.tekst) }
      .map { ($0, Vervangen.kern(Vervangen.tekens($0.tekst)).intersection(kern).count) }
      .sorted { $0.1 > $1.1 }.prefix(3).map(\.0)
    var weg = Set<UUID>()
    for f in kandidaten {
      let a = await Self.gemmaAntwoord(instructies: Vervangen.oordeelInstructies, vraag: Vervangen.oordeelVraag(oud: f.tekst, nieuw: zin))
      if let a, Vervangen.vervangtVolgensOordeel(a) { weg.insert(f.id) }
    }
    return weg
  }
  /// Eens per week (Samenvoegen.swift, idee uit MemLite): feiten uit gesprekken over dezelfde persoon worden één zin
  /// ("Mijn dochter heet Noor." + "Noor is 6 jaar." → "Mijn dochter Noor is 6 jaar."), alleen als Gemma al geladen is en de
  /// app de zin goedkeurt (Samenvoegen.klopt: alles erin, niets erbij). De losse feiten gaan naar Eerder ("samengevoegd").
  /// Wat je zelf liet onthouden en feiten met een vaste soort (woonplaats, werk) blijven los. Hooguit 3 groepen per keer.
  @discardableResult func voegSamen(nu: Date = Date(), altijd: Bool = false) async -> Int {
    let sleutel = "overJou.samengevoegdOp"
    if !altijd, let laatst = UserDefaults.standard.object(forKey: sleutel) as? Date, nu.timeIntervalSince(laatst) < Samenvoegen.elkeDagen * 86_400 { return 0 }
    guard !opSlot, profiel.feiten.count >= 2 else { return 0 }
    let feiten = profiel.feiten
    let stukken = feiten.map { Samenvoegen.Stuk(tekst: $0.tekst, magMee: $0.bron != .zelf && Self.eenmalig($0.tekst) == nil, gevoelig: $0.gevoelig) }
    var klaar = 0
    for g in Samenvoegen.groepen(stukken).prefix(3) where Set(g.map { feiten[$0].gevoelig }).count == 1 {
      let bronnen = g.map { feiten[$0].tekst }
      // Gemma niet geladen: niets doen en een volgende keer opnieuw proberen.
      guard let a = await Self.gemmaAntwoord(instructies: Samenvoegen.instructies, vraag: Samenvoegen.vraag(bronnen), maxTokens: 60) else { return klaar }
      let zin = a.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”")))
      let ids = g.map { feiten[$0].id }
      // Het profiel kan intussen veranderd zijn (vergeten, vervangen): dan deze groep overslaan.
      guard Samenvoegen.klopt(zin, bronnen: bronnen), ids.allSatisfy({ id in profiel.feiten.contains { $0.id == id } }) else { continue }
      Self.zetApart(ids.map { ($0, .samengevoegd) }, door: zin, op: nu, in: &profiel)
      profiel.feiten.append(Feit(tekst: zin, datum: g.map { feiten[$0].datum }.max() ?? nu, bron: feiten[g[0]].bron, gevoelig: feiten[g[0]].gevoelig))
      klaar += 1
    }
    UserDefaults.standard.set(nu, forKey: sleutel)
    if klaar > 0 { bewaar() }
    return klaar
  }
  /// Een kort antwoord van Gemma 4 E4B (temperatuur 0, standaard hooguit 3 tokens), alleen als Gemma al geladen is: nooit
  /// laden alleen hiervoor. Anders nil.
  nonisolated static func gemmaAntwoord(instructies: String, vraag: String, maxTokens: Int = 3) async -> String? {
#if canImport(MLXLLM)
    guard let c = await MainActor.run(body: { Gemma.gedeeld.staat == .klaar ? Gemma.gedeeld.container : nil }) else { return nil }
    return try? await GemmaSessie(c, instructies: instructies).antwoord(vraag, maxTokens: maxTokens, temperatuur: 0)
#else
    return nil
#endif
  }

  /// Dingen waar je er maar één van hebt. "Mijn dochter heet…" hoort er niet bij: je kunt twee dochters hebben.
  nonisolated static let eenmaligRe: [(String, NSRegularExpression)] = [
    // Alleen waar je woont, niet met wie: "Ik woon samen met Noor" vervangt "Ik woon in Breda" niet.
    ("woont", "^(ik woon|we wonen|wij wonen)(?! samen)( \\S+){0,3}? (in|op|te|aan)(?!\\p{L})|^(i|we)( \\S+)? live(?! with)( \\S+){0,2}? (in|at)(?!\\p{L})"), ("werk", "^(ik werk (als|bij)|ik ben (een )?(?!(zwaar|klaar|raar|ziek|moe)(?!\\p{L}))\\p{Ll}*(ster|aar|eur|ist|kundige|docent|arts|student|ondernemer|kok|agent|juf|meester)(?!\\p{L})|i work (as|at|for)|i'?m an? \\p{Ll}+(er|or|ist|ian|nurse|doctor))"),
    ("naam", "^(ik heet|mijn naam is|my name is|i'?m called|noem me|call me)(?!\\p{L})"), ("leeftijd", "^(ik ben|i'?m|i am) \\d{1,3}( jaar| years)?(?!\\p{L})"),
  ].map { ($0.0, try! NSRegularExpression(pattern: $0.1, options: [.caseInsensitive])) }
  nonisolated static func eenmalig(_ t: String) -> String? {
    eenmaligRe.first { $0.1.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }?.0
  }
  /// Feiten uit ChatGPT, Claude of Gemini (Overnemen.swift), in één keer: dezelfde regels als `onthoud` (dubbel = niets,
  /// een nieuwe woonplaats of baan vervangt de oude), maar één keer bewaren. Je naam alleen als er nog geen staat. Niet bij
  /// woorden over niet meer willen leven: dat is een moment, geen feit. Geeft terug hoeveel erbij kwamen.
  @discardableResult func neemOver(naam: String?, feiten: [String]) -> Int {
    guard !opSlot else { return 0 }
    if let naam, profiel.naam.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { profiel.naam = String(naam.prefix(Self.maxNaam)) }
    var erbij = 0
    // Alleen feiten van vóór het overnemen vervangen: twee regels over je woonplaats of werk in één plak waren eerst elkaars
    // vervanger, en de eerste verdween stil (doorlichting 22 okt).
    let oud = Set(profiel.feiten.map(\.id))
    for f in feiten {
      let tekst = String(f.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxFeit))
      guard !tekst.isEmpty, !Chat.needsCare(tekst) else { continue }
      let weg = Self.vervangen(door: tekst, in: profiel.feiten.filter { oud.contains($0.id) })
      guard !weg.isEmpty || !Self.bekend(tekst, in: profiel) else { continue }
      Self.zetApart(weg, door: tekst, op: Date(), in: &profiel)
      profiel.feiten.append(Feit(tekst: tekst, bron: .overnemen))
      erbij += 1
    }
    bewaar()
    return erbij
  }
  /// "Klopt dit nog?" (1 dec 2026, GeheugenRegels.vragen): zet een vervangen feit terug en haal weg wat ervoor in de plaats kwam.
  func zetTerugVervangen(_ id: UUID) {
    guard let i = profiel.eerder.firstIndex(where: { $0.id == id }) else { return }
    var f = profiel.eerder.remove(at: i)
    if let door = f.vervangenDoor { profiel.feiten.removeAll { $0.tekst == door } }
    f.vervangenDoor = nil; f.vervangenOp = nil; f.reden = nil
    profiel.feiten.append(f); bewaar()
    GeheugenBevestigd.voegToe(id)
  }

  func vergeet(_ id: UUID) {
    Self.zonderKeten(Set(profiel.feiten.filter { $0.id == id }.map(\.tekst)), in: &profiel)
    profiel.feiten.removeAll { $0.id == id }; bewaar()
  }
  /// Zelf kiezen of een feit gevoelig is (rechtsklik in de lijst): de woordenlijst raadt het, jij beslist.
  func zetGevoelig(_ id: UUID, _ aan: Bool) {
    guard let i = profiel.feiten.firstIndex(where: { $0.id == id }) else { return }
    profiel.feiten[i].gevoelig = aan; bewaar()
  }
  /// Alles wissen. "Melo leert je kennen" blijft zoals je hem zette (eerst ging hij na wissen stil weer aan; de iPhone deed
  /// het al goed). Staat leren uit, dan blijft alleen die keuze bewaard, zonder iets over jou.
  /// `ookKeuzes` (Delete data, GegevensWissen.swift): ook "Melo leert je kennen" terug naar aan.
  func vergeetAlles(ookKeuzes: Bool = false) {
    let leert = ookKeuzes ? Profiel().leert : profiel.leert
    profiel = Profiel(leert: leert); oudGewist = false; opSlot = false; Kluis.wis()
    if !leert { bewaar() }
    NotificationCenter.default.post(name: .meloVergeten, object: nil)
  }

  private func bewaar() { if !opSlot { Kluis.schrijf(profiel) } }

  /// iCloud-sync (ICloudSync.swift, alleen als jij die aanzette): de samengevoegde stand van Mac en iPhone. "Melo leert je
  /// kennen" blijft van deze Mac. Feiten die er al waren houden hun id (en je eigen keuze gevoelig ja/nee).
  func neemUitICloud(naam: String, overJou: String, feiten: [Feit]) {
    guard !opSlot else { return }
    let oud = Dictionary(profiel.feiten.map { (ICloudRegels.sleutel($0.tekst), $0) }, uniquingKeysWith: { a, _ in a })
    let nieuw = feiten.map { oud[ICloudRegels.sleutel($0.tekst)] ?? $0 }
    var p = profiel
    p.naam = String(naam.prefix(Self.maxNaam)); p.overJou = String(overJou.prefix(Self.maxOverJou)); p.feiten = nieuw
    p = Self.opgeruimd(p)
    guard p != profiel else { return }
    profiel = p; bewaar()
  }

  /// Staat (ongeveer) hetzelfde er al? Vergelijkt woorden, zodat "Mijn dochter heet Noor" en "mijn dochter heet Noor." één feit zijn.
  nonisolated static func bekend(_ t: String, in p: Profiel) -> Bool {
    let w = woorden(t)
    guard !w.isEmpty else { return true }
    let alles = p.feiten.map(\.tekst) + [p.overJou]
    return alles.contains { ander in
      let a = woorden(ander)
      // Getallen tellen nu mee ("Ik ben 34" is {ben, 34}), zodat een leeftijd wordt bijgewerkt (doorlichting 22 okt).
      // Eén woord: alleen precies gelijk ("Ik heet Bo" is niet bekend door "Mijn dochter heet Noor"). Twee woorden: deelverzameling.
      if w.count == 1 { return w == a }
      return w.isSubset(of: a) || Double(w.intersection(a).count) / Double(max(w.count, 1)) >= 0.8
    }
  }
  /// Woorden van 3+ letters, en elk woord met een cijfer (34, 2e, 1990): die tellen ook.
  nonisolated static func woorden(_ t: String) -> Set<String> {
    Set(t.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 2 || $0.contains(where: \.isNumber) })
  }

  /// Eén regel in Melo's instructies, alleen als er een profiel is. Het profiel zelf staat er níét in: met alles in de
  /// instructies haalde de AI van Apple er telkens alles bij ("Ik weet dat je Noor hebt, dat is ook niet makkelijk" op
  /// "ik ben kapot", toets 16 okt). Daarom krijgt elk bericht alleen de stukjes die erbij passen (`achtergrond`).
  nonisolated static func context(_ p: Profiel) -> String? {
    guard !stukjes(p).isEmpty else { return nil }
    return L("Onder een bericht staat soms tussen haakjes achtergrond over de gebruiker, uit Over jou. Gebruik die alleen als hij bij de vraag past, en zeg niet dat je iets 'weet' of 'onthouden' hebt. Je regels blijven gelden, ook 'kort' en 'eerst luisteren'.",
             "A message sometimes has background in brackets about the user, from About you. Use it only when it fits the question, and don't say you 'know' or 'remembered' something. Your rules still apply, including 'short' and 'listen first'.")
  }

  /// Over jou in losse zinnen, plus de onthouden feiten.
  nonisolated static func stukjes(_ p: Profiel) -> [String] {
    let n = p.naam.trimmingCharacters(in: .whitespacesAndNewlines)
    let naamZin = n.isEmpty ? [] : [L("Ik heet \(n).", "My name is \(n).")]
    let zinnen = naamZin + p.overJou.split(whereSeparator: { ".!?\n".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count > 2 }
    return zinnen + p.feiten.map(\.tekst)
  }
  nonisolated static let naam = try! NSRegularExpression(pattern: "(?<!\\p{L})(ik heet|ik ben \\p{Lu}|mijn naam|my name|i'm \\p{Lu}|i am \\p{Lu}|call me|noem me)", options: [])
  /// Een vraag over jezelf of over het geheugen: dan alles (binnen het budget). 2 dec ("hoe wil ik dingen? kijk uit je
  /// geheugen" gaf "ik heb geen geheugen"): ook geheugen, voorkeuren, "hoe wil ik", "wat vind ik", "ken je mij".
  nonisolated static let overMij = try! NSRegularExpression(pattern: "wie ben ik|wat weet je (nog )?(over|van) (mij|me)|ken je (me|mij)|weet je (nog )?wie|(uit|in|van) (je|jouw|het) geheugen|geheugen|wat (heb je|weet je) (onthouden|opgeslagen)|wat onthoud je|hoe wil ik|wat wil ik|wat vind ik|wat zijn mijn|mijn voorkeur|wat weet je (nog )?van mij|over mij|who am i|what do you know about me|do you remember me|your memory|my memory|from memory|what do i (like|want|prefer)|how do i (like|want)|my preferences|about me|weet je nog|wat is mijn|wat zijn mijn|wat heb ik (je |jou )?(verteld|gezegd)|zei ik|do you remember|what's my|what’s my|what is my|what are my|what did i (tell|say)|did i tell you|remember what i", options: [.caseInsensitive])
  /// Hoort dit feit bij "Zo wil je het" (GeheugenGroep.zo)? Die gaan bij elke vraag mee: hoe je geholpen wilt worden geldt altijd.
  /// De app zet dit bij het starten (App.swift); zo heeft dit bestand GeheugenGroepen.swift niet nodig (toets-lijst.txt).
  nonisolated(unsafe) static var isVoorkeur: @Sendable (String) -> Bool = { _ in false }
  /// Woorden die samen horen zonder op elkaar te lijken (eten ↔ diabetes, sporten ↔ knie).
  nonisolated static let groepen: [Set<String>] = [
    ["eten", "eet", "recept", "koken", "maaltijd", "snack", "ontbijt", "lunch", "diner", "avondeten", "food", "eat", "recipe", "meal", "cook",
     "diabetes", "allergie", "allergisch", "vegetarisch", "veganist", "vegan", "glutenvrij", "lactose", "dieet", "halal", "coeliakie", "diet", "vegetarian", "allergic"],
    ["sport", "sporten", "workout", "trainen", "training", "hardlopen", "fitness", "rennen", "exercise", "run", "running", "gym",
     "knie", "rug", "blessure", "astma", "hart", "zwanger", "knee", "back", "injury", "asthma", "heart", "pregnant"],
    ["slapen", "slaap", "moe", "sleep", "tired", "nachtdienst", "nachtdiensten", "dienst", "diensten", "shift", "shifts"],
  ]
  /// De stukjes die bij dit bericht passen: gedeelde woorden (ook "dienst" ↔ "nachtdiensten"), een groep, of je naam.
  /// "Wat weet je over mij?" krijgt alles.
  /// Past dit stukje bij het bericht? Gedeelde woorden (ook "dienst" ↔ "nachtdiensten"), een groep, of je naam.
  nonisolated static func past(_ stuk: String, bij bericht: String) -> Bool {
    if naam.firstMatch(in: stuk, range: NSRange(stuk.startIndex..., in: stuk)) != nil { return true }
    let b = woorden(bericht).filter { $0.count >= 4 }, f = woorden(stuk).filter { $0.count >= 4 }
    if f.contains(where: { w in b.contains { $0 == w || ($0.count >= 5 && w.contains($0)) || (w.count >= 5 && $0.contains(w)) } }) { return true }
    return groepen.contains { g in !g.isDisjoint(with: woorden(stuk)) && !g.isDisjoint(with: woorden(bericht)) }
  }
  /// Zoveel stukjes als in het budget passen, in deze volgorde: je naam, Over jou, dan de feiten op rang (Vervangen.rang:
  /// wat je zelf liet onthouden en wat je net zei eerst; feiten uit een oud gesprek zakken weg). Gelijke rang: nieuwste eerst.
  /// `kies` krijgt ook of het stukje gevoelig is: bij een feit wat er bij het feit staat, bij je eigen woorden de woordenlijst.
  nonisolated static func binnenBudget(_ p: Profiel, _ kies: (String, Bool) -> Bool, tekens: Int = budget, nu: Date = Date()) -> [String] {
    let zinnen = stukjes(Profiel(naam: p.naam, overJou: p.overJou)).filter { kies($0, gevoelig($0)) }
    // Wat vervaagd is (kortlevend en al maanden oud, Vervangen.vervaagd) gaat niet meer mee; het staat nog wel in de lijst.
    let feiten = opRang(p.feiten, nu: nu).filter { rang($0, nu: nu) >= Vervangen.vervaagd && kies($0.tekst, $0.gevoelig) }.map(\.tekst)
    let isNaam = { (s: String) in naam.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }
    var uit: [String] = [], over = tekens
    for s in (zinnen + feiten).filter(isNaam) + zinnen.filter { !isNaam($0) } + feiten.filter { !isNaam($0) } where !uit.contains(s) {
      guard s.count + 3 <= over else { continue }
      uit.append(s); over -= s.count + 3
    }
    return uit
  }
  /// Hoe zwaar een feit nu nog telt. Iets wat maar een tijdje geldt ("Ik ben zwanger", "Ik zit voorlopig thuis") zakt sneller.
  nonisolated static func rang(_ f: Feit, nu: Date = Date()) -> Double {
    Vervangen.rang(datum: f.datum, bron: f.bron.rawValue, soort: eenmalig(f.tekst), kort: Ophalen.kortlevend(f.tekst), nu: nu)
  }
  nonisolated static func opRang(_ feiten: [Feit], nu: Date = Date()) -> [Feit] {
    feiten.enumerated().map { ($0.offset, $0.element, rang($0.element, nu: nu)) }
      .sorted { $0.2 != $1.2 ? $0.2 > $1.2 : $0.0 > $1.0 }.map(\.1)
  }
  /// Cosinus tussen `zin` en elk van `andere`, met EmbeddingGemma (Gemma.herkenner, Herkenner.swift), of nil als die er niet is.
  nonisolated static func gelijkenisMetGemma(_ zin: String, _ andere: [String]) async -> [Float]? {
#if canImport(MLXLLM)
    guard let c = await MainActor.run(body: { Gemma.herkenner.inbedder }) else { return nil }
    let v = await Herkenner.inbed(([zin] + andere).map { "task: sentence similarity | query: " + $0 }, c)
    guard v.count == andere.count + 1 else { return nil }
    return v.dropFirst().map { Vervangen.cosinus(v[0], $0) }
#else
    return nil
#endif
  }
  /// Bedt het bericht (en feiten die nog geen vector hebben) in met EmbeddingGemma, zodat `achtergrond` ook op betekenis
  /// kan kiezen (Ophalen.cosinus). Alleen als EmbeddingGemma al geladen is; anders kiest `achtergrond` op woorden.
  nonisolated static func bereidVoor(_ bericht: String, _ p: Profiel) async {
#if canImport(MLXLLM)
    guard !p.feiten.isEmpty else { return }
    let nodig = Ophalen.zonderVector(bericht, p.feiten.map(\.tekst))
    guard !nodig.isEmpty, let c = await MainActor.run(body: { Gemma.herkenner.staat == .klaar ? Gemma.herkenner.inbedder : nil }) else { return }
    Ophalen.bewaar(nodig, await Herkenner.inbed(nodig, c))
#endif
  }
  /// Delen stuk en bericht een vaste woordgroep (eten ↔ diabetes)?
  nonisolated static func inGroep(_ stuk: String, _ bericht: String) -> Bool {
    groepen.contains { !$0.isDisjoint(with: woorden(stuk)) && !$0.isDisjoint(with: woorden(bericht)) }
  }
  nonisolated static func achtergrond(voor bericht: String, _ p: Profiel) -> String? {
    guard !stukjes(p).isEmpty else { return nil }
    let r = NSRange(bericht.startIndex..., in: bericht)
    let alles = overMij.firstMatch(in: bericht, range: r) != nil
    // Feiten (14 nov, idee uit MemLite): BM25 op stammen + de vaste groepen + EmbeddingGemma als bereidVoor het bericht al
    // inbedde, samengevoegd met RRF (Ophalen.swift). Niets duidelijk = niets mee. Gemeten: 46/61 passende feiten en 15
    // valse, tegen 38/61 en 75 met alleen gedeelde woorden (toets-ophalen-meting). Je naam en Over jou gaan zoals altijd.
    let teksten = p.feiten.map(\.tekst), feitTekst = Set(teksten)
    let gekozen = Set(Ophalen.kies(bericht, teksten, cos: Ophalen.cosinus(bericht, teksten), groep: { inGroep($0, bericht) }).map { teksten[$0] })
    let isNaam = { (s: String) in naam.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }
    // Gevoelig (gezondheid, relatie, geld…): alleen als het bericht over dat onderwerp gaat, ook niet bij "wat weet je over mij"
    // (bij ChatGPT kwam een scheiding maandenlang terug in gesprekken die er niets mee te maken hadden; onderzoek 22 okt).
    let welk: (String, Bool) -> Bool = { stuk, gevoelig in
      if gevoelig { return pastGevoelig(stuk, bij: bericht) }
      if isVoorkeur(stuk) { return true }   // 2 dec: hoe je het wilt, altijd
      if alles || !feitTekst.contains(stuk) || isNaam(stuk) { return alles || past(stuk, bij: bericht) }
      return gekozen.contains(stuk)
    }
    let kies = binnenBudget(p, welk, tekens: alles ? budgetAlles : budget)
    guard !kies.isEmpty else { return nil }
    return L("(Achtergrond van de gebruiker zelf: ", "(Background from the user: ") + kies.joined(separator: " · ") + ")"
  }

  // MARK: voorstellen wat Melo kan onthouden

  @Generable struct Voorstel {
    @Guide(description: "0 to 2 lasting facts about the user, each copied word for word from the user's message. Empty when there is nothing lasting.", .maximumCount(2))
    var feiten: [String]
  }

  // Geen voorbeeldzinnen met namen: die nam de AI van Apple over ("Mijn dochter heet Noor" bij een vraag over pannenkoeken,
  // toets 16 okt). Daarom ook: alleen letterlijke stukken uit het bericht, en `inBericht` controleert dat.
  nonisolated static let stelVoorInstructies = """
  You help Melo remember what matters about the user over time. Read the user's message and pick out only facts about the \
  user that will still be true in a few weeks: their name, important people in their life, work or study, where or with \
  whom they live, a lasting health condition, a goal, or how they like to be helped. Not: today's mood, a passing event, \
  a question, general knowledge, or anything already known. Copy each fact word for word from the user's message (a part \
  of one sentence, at most 15 words). Never add anything that is not in the message. If there is nothing lasting, return \
  an empty list. Most messages have nothing lasting.
  """
  nonisolated static let opdrachtInstructies = """
  The user explicitly asks Melo to remember something. Rewrite it as one short, natural first-person main-clause sentence \
  in the same language, keeping the meaning exactly and adding nothing. In Dutch, "dat ik X wil" becomes "Ik wil X".
  """
  /// Een bui of iets van vandaag is geen feit over iemand; een "Ze…"-zin zonder wie "ze" is evenmin.
  nonisolated static let tijdelijk = try! NSRegularExpression(pattern: "(?<!\\p{L})(vandaag|gisteren|morgen|vanavond|vannacht|vanochtend|vanmiddag|deze week|op dit moment|nu even|today|yesterday|tomorrow|tonight|this week|right now|er weer|weer terug|ben terug|i'm back|i am back|here again)(?!\\p{L})|^(ze|zij|hij|het|die|dat|she|he|it|they|this|that)\\s", options: [.caseInsensitive])
  /// Een klus met een datum, bedrag of rekening is iets om te doen, geen feit over jou (9 nov: "wie ben ik" gaf "Je hebt
  /// een tandartsrekening van 89 euro voor 15 november"; dat had Melo vanzelf onthouden).
  nonisolated static let klus = try! NSRegularExpression(pattern: "(?<!\\p{L})(\\d{1,2}\\s?(januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|jan|feb|mrt|apr|jun|jul|aug|sep|sept|okt|nov|dec|january|february|march|may|june|july|august|october|januar|februar|märz|dezember)|volgende week|komende week|deze maand|volgende maand|next week|next month|nächste woche|moet nog|nog moet|rekening|factuur|invoice|rechnung|betalen|pay|bezahlen|overmaken)(?!\\p{L})|€|\\d+([,.]\\d+)?\\s?(euro|eur)(?!\\p{L})", options: [.caseInsensitive])
  nonisolated static func blijvend(_ f: String) -> Bool {
    let r = NSRange(f.startIndex..., in: f)
    return tijdelijk.firstMatch(in: f, range: r) == nil && klus.firstMatch(in: f, range: r) == nil
  }
  /// Wat Melo eerder vanzelf onthield maar niet blijvend is (een rekening, een datum) gaat bij het openen weg; wat je zelf
  /// liet onthouden of overnam blijft staan.
  nonisolated static func opgeruimd(_ p: Profiel) -> Profiel {
    var p = p; p.feiten.removeAll { $0.bron == .gesprek && !blijvend($0.tekst) }; return p
  }

  /// Staat het voorstel echt in het bericht? (Bijna) alle woorden moeten erin voorkomen; bij een herschreven opdracht de meeste.
  nonisolated static func inBericht(_ feit: String, _ bericht: String, minstens: Double) -> Bool {
    let f = woorden(feit), b = woorden(bericht)
    return !f.isEmpty && Double(f.intersection(b).count) / Double(f.count) >= minstens
  }

  /// "Onthoud dat ik…" / "Remember that I…": dat is een opdracht, geen gok.
  nonisolated static let opdracht = try! NSRegularExpression(pattern: "^\\s*(onthoud|remember)( (alsjeblieft|please))?( (dat|that))?[\\s:,]+(.+)$", options: [.caseInsensitive])
  /// Begint al als een gewone zin over jezelf ("Ik krijg…", "I prefer…", "Mijn zus heet…")? Dan hoeft de AI niets te herschrijven.
  nonisolated static func natuurlijk(_ f: String) -> Bool {
    let w = f.split(separator: " ").map { $0.lowercased() }
    guard w.count >= 3 else { return false }
    if ["ik", "we", "wij", "i", "we"].contains(w[0]) { return true }
    // "Mijn zus heet Lot." wel; "Mijn zus Lot heet." (bijzin) niet: het werkwoord staat dan achteraan.
    return ["mijn", "my"].contains(w[0]) && !["heet", "is", "woont", "werkt", "heeft"].contains(String(w.last!.dropLast()))
  }
  nonisolated static func opdrachtFeit(_ t: String) -> String? {
    guard let m = opdracht.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range(at: 6), in: t) else { return nil }
    var f = t[r].trimmingCharacters(in: .whitespacesAndNewlines)
    if let eerste = f.first { f = eerste.uppercased() + f.dropFirst() }
    if let laatste = f.last, !".!?".contains(laatste) { f += "." }
    // "dat ik liever geen lijstjes krijg" → "Ik krijg liever geen lijstjes."
    let m2 = opdracht.firstMatch(in: t, range: NSRange(t.startIndex..., in: t))!
    if m2.range(at: 5).location != NSNotFound {
      var w = f.dropLast().split(separator: " ").map(String.init)
      if w.count >= 3, ["ik", "we", "wij"].contains(w[0].lowercased()) { w.insert(w.removeLast(), at: 1); f = w.joined(separator: " ") + "." }
    }
    return f
  }

  /// Alleen zinnen die iets over jezelf zeggen ("Ik ben…", "Ik heb…", "Mijn dochter heet…", "I work as…") mogen een voorstel
  /// geven. Vragen (ook over Melo), verzoeken en praatjes niet: "Onthouden? Hoe goed ben je vergeleken met het beste model van
  /// chatgpt?" (16 okt). In "Mijn dochter is 6, wat kan ik met haar doen?" telt alleen de eerste zin.
  nonisolated static let vraagBegin = try! NSRegularExpression(pattern: "^(hoe|wat|waarom|wanneer|waar|wie|welke?|hoeveel|kun|kan|kunnen|mag|moet|zou|zal|wil|ben|heb|is|zijn|weet|ken|denk|vind|klopt|how|what|why|when|where|who|which|can|could|should|would|will|do|does|did|is|are|am|was|have|has)(?!\\p{L})", options: [.caseInsensitive])
  nonisolated static let overMijzelf = try! NSRegularExpression(pattern: "(?<!\\p{L})(ik|i|i'm|i’m|we|wij)(?!\\p{L})|^(mijn|my|onze|ons|our)(?!\\p{L})", options: [.caseInsensitive])
  nonisolated static func overJezelf(_ bericht: String) -> [String] {
    var zinnen: [String] = [], start = bericht.startIndex
    for i in bericht.indices where ".!?\n".contains(bericht[i]) {
      zinnen.append(String(bericht[start...i])); start = bericht.index(after: i)
    }
    if start < bericht.endIndex { zinnen.append(String(bericht[start...])) }
    return zinnen.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { z in
      let r = NSRange(z.startIndex..., in: z)
      return z.count >= 8 && !z.hasSuffix("?") && vraagBegin.firstMatch(in: z, range: r) == nil && overMijzelf.firstMatch(in: z, range: r) != nil
    }
  }

  /// Vraagt de AI van Apple (los van het gesprek) of er iets blijvends in het bericht staat. De app slaat het daarna vanzelf op
  /// (`Chat.send`); dit zoekt alleen.
  nonisolated static func stelVoor(bij bericht: String, profiel p: Profiel) async -> [String] {
    // "Onthoud dat ik liever geen lijstjes krijg": de AI maakt er een gewone zin van ("Ik krijg liever geen lijstjes."),
    // met de letterlijke tekst als terugval. Altijd precies één voorstel.
    let opdracht = opdrachtFeit(bericht)
    let uitspraken = overJezelf(bericht).joined(separator: " ")
    guard opdracht != nil || uitspraken.count >= 12 else { return [] }
    let bericht = opdracht == nil ? uitspraken : bericht
    // Alleen wat bij het bericht past, binnen een klein budget: met honderden feiten past "alles" niet in het venster van de AI.
    let al = binnenBudget(p, { stuk, _ in past(stuk, bij: bericht) }, tekens: 800).joined(separator: "\n")
    let instructies = opdracht == nil ? stelVoorInstructies : opdrachtInstructies
    let vraag = (al.isEmpty || opdracht != nil ? "" : "Already known:\n\(al)\n\n") + "User's message:\n\(opdracht ?? bericht)"
    var ruw: [String]
#if canImport(MLXLLM)
    // Gemma op deze Mac (Gemma.swift): JSON in plaats van guided generation, dezelfde filters hieronder.
    if let c = await MainActor.run(body: { Gemma.gedeeld.actief ? Gemma.gedeeld.container : nil }) {
      ruw = await feitenVanGemma(c, instructies: instructies, vraag: vraag)
    } else {
      let r = try? await LanguageModelSession(instructions: instructies).respond(to: vraag, generating: Voorstel.self, options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 80))
      ruw = r?.content.feiten ?? []
    }
#else
    let r = try? await LanguageModelSession(instructions: instructies).respond(to: vraag, generating: Voorstel.self, options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 80))
    ruw = r?.content.feiten ?? []
#endif
    var gezien = Set<Set<String>>()
    let feiten = ruw
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: "\"'“”"))) }
      .map { f in f.first.map { $0.uppercased() + f.dropFirst() } ?? f }
      .map { f in f.last.map { ".!?".contains($0) ? f : f + "." } ?? f }
      .filter { (8...maxFeit).contains($0.count) && blijvend($0) && (!bekend($0, in: p) || !vervangen(door: $0, in: p.feiten).isEmpty) && inBericht($0, opdracht ?? bericht, minstens: opdracht == nil ? 0.85 : 0.5) }
      .filter { gezien.insert(woorden($0)).inserted }
    if let opdracht { return bekend(opdracht, in: p) && vervangen(door: opdracht, in: p.feiten).isEmpty ? [] : [natuurlijk(opdracht) ? opdracht : (feiten.first ?? opdracht)] }
    return feiten
  }
}

/// Het profiel versleuteld op schijf (AES-GCM). De sleutel verlaat deze Mac nooit en vraagt nooit om je wachtwoord:
/// - ondertekende app (team-ID, sinds 17 okt in de App Sandbox): in de data protection keychain, alleen dit apparaat, alleen
///   als je Mac ontgrendeld is. Het bestand staat dan in de container (~/Library/Containers/eu.kamelo.melo/…); macOS zet de
///   oude map ~/Library/Application Support/Melo daar bij de eerste start zelf heen (container-migration.plist);
/// - zelfgebouwde app (ad-hoc, zonder team): afgeleid van een sleutel in de Secure Enclave van deze Mac. Het bestandje
///   `sleutel.se` werkt alleen op deze Mac en gaat niet mee in Time Machine.
/// Tot 16 okt stond de sleutel in de oude Sleutelhanger 'Inloggen'; die vroeg na elke nieuwe build om je wachtwoord (de
/// toegangslijst hangt aan de handtekening van de app). Zie SLEUTEL.md. Testprogramma's zetten `map`, `sleutel` en `vergeetSleutel` zelf.
enum Kluis {
  /// Proef van de eerste start (-welkom, alleen Debug): een eigen lege map en een sleutel die alleen in het geheugen bestaat.
  /// Zo raakt een proefbouw nooit je echte gegevens of je sleutel (17 nov: een proefbouw zonder zandbak las de oude map
  /// ~/Library/Application Support/Melo met de echte sleutel uit de sleutelhanger en zette kopieën met 'kapot' in de naam).
  nonisolated(unsafe) static var map: URL = standaardMap(losseToets: losseToets, welkomProef: Plannen.welkomProef, zonderSleutelhanger: zonderSleutelhanger || testBouw)
  /// 2 dec 2026, 21:51: macOS opende bij "open Melo" een Debug-bouw uit de scratchpad van een andere sessie (Launch Services kiest
  /// zelf een kopie met hetzelfde bundel-id), en die zette de echte gegevens apart. Daarom: een Debug-bouw, of een Release die nog in
  /// een bouwmap van Xcode of een scratchpad staat, krijgt altijd een eigen map (Melo-zonderSleutel) en een sleutel die alleen in het
  /// geheugen bestaat. Een Release die iemand vanuit /Applications, Downloads of een DMG start is echt en gebruikt de echte map (7f). Toetsen met MELO_ZONDER_VENSTER zetten hun map zelf.
  nonisolated static let testBouw: Bool = {
    guard !losseToets, ProcessInfo.processInfo.environment["MELO_ZONDER_VENSTER"] == nil else { return false }
#if DEBUG
    return true
#else
    return isBouwmap(Bundle.main.bundleURL.standardizedFileURL.path)
#endif
  }()
  /// Een app die nog in de uitvoer van xcodebuild staat (…/Build/Products/…, DerivedData) of in een scratchpad van een sessie.
  nonisolated static func isBouwmap(_ pad: String) -> Bool {
    ["/Build/Products/", "/DerivedData/", "/scratchpad/"].contains { pad.contains($0) }
  }
  /// 2 dec 2026: een losse swiftc-toets (geen app, geen bundel-id) die Geheugen.swift meebouwde zonder eigen map, zette de echte
  /// gegevens in ~/Library/Application Support/Melo apart. Zo'n programma krijgt nu altijd een tijdelijke map en een sleutel in
  /// het geheugen, ook zonder -D TOETS.
  nonisolated static let losseToets: Bool = Bundle.main.bundleIdentifier == nil
  /// Een bouw zonder keychain-entitlement (Debug zonder team, ad-hoc, "Sign to Run Locally"): de sleutelhanger zegt
  /// errSecMissingEntitlement. Zo'n bouw krijgt een eigen map, zodat hij de echte gegevens nooit raakt (2 dec).
  nonisolated static let zonderSleutelhanger: Bool = {
    guard !losseToets, ProcessInfo.processInfo.environment["MELO_ZONDER_VENSTER"] == nil else { return false }
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo",
                            kSecAttrAccount as String: "over-jou-sleutel", kSecUseDataProtectionKeychain as String: true,
                            kSecReturnAttributes as String: true]
    return SecItemCopyMatching(q as CFDictionary, nil) == errSecMissingEntitlement   // alleen kijken, niets lezen of schrijven
  }()
  /// De map van Melo: een tijdelijke voor een losse toets, een eigen voor de proef van de eerste start en voor een bouw zonder
  /// sleutelhanger, anders ~/Library/Application Support/Melo.
  nonisolated static func standaardMap(losseToets: Bool, welkomProef: Bool, zonderSleutelhanger: Bool) -> URL {
    if losseToets {
      return URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("melo-toets-\(ProcessInfo.processInfo.processIdentifier)", isDirectory: true)
    }
    return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent(welkomProef ? "Melo-welkomproef" : zonderSleutelhanger ? "Melo-zonderSleutel" : "Melo", isDirectory: true)
  }
  private static let proefSleutel = SymmetricKey(size: .bits256)
  nonisolated(unsafe) static var sleutel: () -> SymmetricKey? = Plannen.welkomProef || losseToets || testBouw ? { proefSleutel } : Sleutel.haal
  /// In de proef (-welkom) en in een losse toets nooit de echte sleutel uit de sleutelhanger halen.
  nonisolated(unsafe) static var vergeetSleutel: () -> Void = Plannen.welkomProef || losseToets || testBouw ? {} : Sleutel.vergeet
  /// Het oude profiel (sleutel in 'Inloggen') kon niet zonder wachtwoordvraag worden overgezet en is gewist.
  nonisolated(unsafe) static var oudGewist = false
  static var bestand: URL { map.appendingPathComponent("over-jou.kamelo") }
  static var bestaat: Bool { FileManager.default.fileExists(atPath: bestand.path) }

  static func lees() -> Profiel? { sleutel().flatMap { lees(met: $0) } }
  static func lees(met k: SymmetricKey) -> Profiel? {
    guard let data = try? Data(contentsOf: bestand), let doos = try? AES.GCM.SealedBox(combined: data),
          let open = try? AES.GCM.open(doos, using: k) else { return nil }
    return try? JSONDecoder().decode(Profiel.self, from: open)
  }
  /// Geeft terug of het bewaard is. Zonder sleutel: false (eerst ging dat stil, en dacht de app dat het gelukt was).
  @discardableResult static func schrijf(_ p: Profiel) -> Bool { sleutel().map { schrijf(p, met: $0) } ?? false }
  @discardableResult static func schrijf(_ p: Profiel, met k: SymmetricKey) -> Bool {
    guard let json = try? JSONEncoder().encode(p) else { return false }
    return bewaar(json, in: bestand, met: k)
  }
  /// Versleutelt `json` met de sleutel en zet het in `url`. Geeft terug of dat lukte.
  @discardableResult static func bewaar(_ json: Data, in url: URL, met k: SymmetricKey? = nil) -> Bool {
    guard let k = k ?? sleutel(), let doos = try? AES.GCM.seal(json, using: k).combined else { return false }
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    do { try doos.write(to: url, options: .atomic) } catch { return false }
    // Altijd versleuteld (hierboven), en alleen voor jou te openen: geen andere gebruiker op deze Mac kan er zelfs maar bij.
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    return true
  }

  /// De bestanden van Melo in deze map (over-jou, gesprekken, mappen, taken).
  static var bestanden: [URL] {
    ((try? FileManager.default.contentsOfDirectory(at: map, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "kamelo" }
  }

  /// Waarom een lijst niet open kon. `geenSleutel`: de sleutelhanger gaf nu geen sleutel (Mac op slot, even niet bereikbaar).
  /// `kapot`: de sleutel is er, maar het bestand opent niet.
  enum Reden { case geenSleutel, kapot }
  /// Welke bestanden er staan maar niet open konden. Daar schrijft Melo niet overheen (KluisLijst).
  nonisolated(unsafe) static var opSlot: [String: Reden] = [:]
  nonisolated(unsafe) static var meldingGetoond = false
  /// Bestanden die met geen enkele sleutel meer opengaan, zijn apart gezet (`zetApart`). De melding blijft tot je hem wegklikt.
  static let apartNaam = "kluisApart"
  /// De sleutelhanger zei errSecMissingEntitlement terwijl er gegevens staan (2 dec, Sleutel.haal): alles blijft dicht.
  nonisolated(unsafe) static var geenToegang = false

  /// Er is echt geen sleutel meer (nieuwe Mac, Migratie-assistent, Time Machine: de sleutel gaat nooit mee) en er staan nog
  /// bestanden. Die kan niemand meer openen. Ze krijgen een andere naam (bijv. gesprekken.kamelo.onleesbaar-2026-11-05), zodat
  /// de nieuwe sleutel ze nooit overschrijft. Data-audit 5 nov (D-03): eerst schreef de eerste klik er een lege lijst overheen.
  static func zetApart(behalve k: SymmetricKey) {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
    let dag = f.string(from: Date())
    var apart = false
    for url in bestanden {
      if let d = try? Data(contentsOf: url), let doos = try? AES.GCM.SealedBox(combined: d), (try? AES.GCM.open(doos, using: k)) != nil { continue }
      var doel = url.appendingPathExtension("onleesbaar-\(dag)"), n = 2
      while FileManager.default.fileExists(atPath: doel.path) { doel = url.appendingPathExtension("onleesbaar-\(dag)-\(n)"); n += 1 }
      if (try? FileManager.default.moveItem(at: url, to: doel)) != nil { apart = true }
    }
    if apart { UserDefaults.standard.set(true, forKey: apartNaam) }
  }

  /// Opent een ander .kamelo-bestand in deze map wel met deze sleutel? Dan is de sleutel van nu goed en is `bestand` oud.
  static func andereOpenen(behalve bestand: URL, met k: SymmetricKey) -> Bool {
    bestanden.contains { u in
      u.lastPathComponent != bestand.lastPathComponent
        && (try? Data(contentsOf: u)).flatMap { try? AES.GCM.SealedBox(combined: $0) }.flatMap { try? AES.GCM.open($0, using: k) } != nil
    }
  }
  /// Eén bestand apart zetten, zoals `zetApart(behalve:)`: andere naam, niets gewist, één melding.
  static func zetApart(_ url: URL) {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
    var doel = url.appendingPathExtension("onleesbaar-\(f.string(from: Date()))"), n = 2
    while FileManager.default.fileExists(atPath: doel.path) { doel = url.appendingPathExtension("onleesbaar-\(f.string(from: Date()))-\(n)"); n += 1 }
    if (try? FileManager.default.moveItem(at: url, to: doel)) != nil { UserDefaults.standard.set(true, forKey: apartNaam) }
  }

  /// Eén melding bij het openen van Melo (Hoofd) als iets niet open kon. Nil: alles in orde.
  static var melding: String? {
    var regels: [String] = []
    if geenToegang {
      regels.append(L("Deze versie van Melo mag niet bij je sleutelhanger; je gegevens zijn niet aangeraakt.",
                      "This version of Melo isn't allowed to use your keychain; your data hasn't been touched."))
    }
    if UserDefaults.standard.bool(forKey: apartNaam) {
      regels.append(L("Een deel van je oude gegevens kon niet worden geopend: de sleutel waarmee het bewaard is, staat er niet meer (bijvoorbeeld na een nieuwe Mac, Time Machine of een oude testversie). Er is niets gewist. Het staat apart in de map van Melo, met ‘onleesbaar’ in de naam. Melo werkt en bewaart gewoon verder.",
                      "Some of your old data couldn’t be opened: the key it was saved with isn’t here anymore (for example after a new Mac, Time Machine or an old test version). Nothing was deleted. It’s kept separately in Melo’s folder, with ‘onleesbaar’ in the name. Melo keeps working and saving as usual."))
    }
    // Elke naam één keer (30 nov: "wat Melo voor WhatsApp bijhoudt" stond er twee keer, voor twee bestanden).
    let wat = { (r: Reden) -> String in
      var gezien = Set<String>()
      return opSlot.filter { $0.value == r }.keys.sorted().map(naamVoor).filter { gezien.insert($0).inserted }.joined(separator: L(" en ", " and "))
    }
    if !wat(.geenSleutel).isEmpty {
      regels.append(L("Melo kon \(wat(.geenSleutel)) nu niet openen. Er is niets gewist, en wat je nu verandert wordt niet bewaard. Start Melo opnieuw als je Mac ontgrendeld is.",
                      "Melo couldn’t open \(wat(.geenSleutel)) right now. Nothing was deleted, and changes you make now aren’t saved. Restart Melo when your Mac is unlocked."))
    }
    if !wat(.kapot).isEmpty {
      regels.append(L("Melo kon \(wat(.kapot)) niet lezen. Er is niets gewist: een kopie staat in de map van Melo, met ‘kapot’ in de naam. Wat je nu verandert wordt niet bewaard. Opnieuw beginnen kan met Vergeet alles.",
                      "Melo couldn’t read \(wat(.kapot)). Nothing was deleted: a copy is in Melo’s folder, with ‘kapot’ in the name. Changes you make now aren’t saved. To start over, use Forget everything."))
    }
    return regels.isEmpty ? nil : regels.joined(separator: "\n\n")
  }
  /// Alleen "de sleutel was even niet bereikbaar" (Mac op slot toen Melo startte, 30 nov): niets kapot, niets apart gezet.
  static var alleenGeenSleutel: Bool {
    !opSlot.isEmpty && opSlot.values.allSatisfy { $0 == .geenSleutel } && !UserDefaults.standard.bool(forKey: apartNaam)
  }
  /// Is de sleutel nu wel bereikbaar? Dan opent een nieuwe start alles weer.
  static var sleutelNuTerug: Bool { sleutel() != nil }

  static func naamVoor(_ bestand: String) -> String {
    switch bestand {
    case "gesprekken.kamelo": return L("je gesprekken", "your chats")
    case "mappen.kamelo": return L("je mappen", "your folders")
    case "taken.kamelo": return L("je taken", "your tasks")
    case "over-jou.kamelo": return L("Over jou", "About you")
    case "geschiedenis.kamelo": return L("wat je goedkeurde", "what you approved")
    case "buitengeheugen.kamelo": return L("wat Melo van buiten onthoudt", "what Melo remembers from outside")
    case let n where n.hasPrefix("wa-"): return L("wat Melo voor WhatsApp bijhoudt", "what Melo keeps for WhatsApp")
    default: return L("een deel van je gegevens", "some of your data")
    }
  }
  /// Alles weg: de bestanden én de sleutel (zonder sleutel is een achtergebleven kopie, bijv. in Time Machine, onleesbaar).
  /// Sinds de data-audit van 5 nov (D-09) ook taken.kamelo, de apart gezette kopieën (.kapot, .onleesbaar-…), wat Melo voor
  /// WhatsApp bijhield en een vraag uit de extensie die nog klaarligt. Wat in het geheugen staat, wist wie naar
  /// `.meloVergeten` luistert (Melo, TakenLijst, Voorstellen, WhatsAppZelf).
  static func wis() {
    for naam in (try? FileManager.default.contentsOfDirectory(atPath: map.path)) ?? [] where naam.contains(".kamelo") {
      try? FileManager.default.removeItem(at: map.appendingPathComponent(naam))
    }
    GesprekkenKluis.wis()
    MappenKluis.wis()
    // Bestanden bij gesprekken (Bijlagen.swift, 8 nov) en wat er in de tijdelijke map van uitgepakt staat.
    try? FileManager.default.removeItem(at: map.appendingPathComponent("bijlagen", isDirectory: true))
    try? FileManager.default.removeItem(at: FileManager.default.temporaryDirectory.appendingPathComponent("Melo-bestanden", isDirectory: true))
    opSlot = [:]
    for k in whatsAppGegevens + [apartNaam] { UserDefaults.standard.removeObject(forKey: k) }
    Zoekbewijs.waarde = nil   // sinds 29 nov in de sleutelhanger
    Meteen.vergeet()   // wat Melo meteen deed, om terug te draaien (alleen id's)
    // Zelfde gedeelde map als Brug.groep (Brug.swift zit niet in elke toets).
    if let vraag = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "XXXXXXXXXX.eu.kamelo.melo")?.appendingPathComponent("vraag.json") {
      try? FileManager.default.removeItem(at: vraag)
    }
    vergeetSleutel()
  }
  /// Wat Melo voor WhatsApp onversleuteld in de voorkeuren bijhield: rekeningen (bedrag, kenmerk), voorstellen (agendatitels,
  /// mailadressen), het logboek, wat al verstuurd is, Pro en het zoekbewijs. Weg met Vergeet alles en bij ontkoppelen.
  static let whatsAppGegevens = ["waRekeningen", "waLogboek", "waVoorstellen", "waZelfVerstuurd", "waZelfLaatsteDag", "whatsappPro", "whatsappKanAppen", "zoekbewijs", "kluisNiveau", "kluisRol"]
  /// Staat er iets van Melo op deze Mac (ook een kopie, of wat Melo voor WhatsApp bijhoudt)? Dan kan Vergeet alles, ook als
  /// Over jou leeg is.
  static var heeftIets: Bool {
    ((try? FileManager.default.contentsOfDirectory(atPath: map.path)) ?? []).contains { $0.contains(".kamelo") }
      || whatsAppGegevens.contains { UserDefaults.standard.object(forKey: $0) != nil } || Zoekbewijs.heeft
  }
}

/// Een JSON-waarde precies zoals hij in het bestand stond, om iets dat deze versie niet kan lezen ongewijzigd terug te schrijven
/// (Over jou, 17 nov).
indirect enum JSONWaarde: Codable, Equatable, Sendable {
  case tekst(String), getal(Double), waar(Bool), lijst([JSONWaarde]), object([String: JSONWaarde]), niets
  init(from d: Decoder) throws {
    let c = try d.singleValueContainer()
    if c.decodeNil() { self = .niets }
    else if let b = try? c.decode(Bool.self) { self = .waar(b) }
    else if let g = try? c.decode(Double.self) { self = .getal(g) }
    else if let t = try? c.decode(String.self) { self = .tekst(t) }
    else if let l = try? c.decode([JSONWaarde].self) { self = .lijst(l) }
    else { self = .object(try c.decode([String: JSONWaarde].self)) }
  }
  func encode(to e: Encoder) throws {
    var c = e.singleValueContainer()
    switch self {
    case .tekst(let t): try c.encode(t)
    case .getal(let g): try c.encode(g)
    case .waar(let b): try c.encode(b)
    case .lijst(let l): try c.encode(l)
    case .object(let o): try c.encode(o)
    case .niets: try c.encodeNil()
    }
  }
}

/// Eén element uit een lijst dat niet gelezen kon worden (een nieuwere Melo, een kapot record) wordt nil, in plaats van dat
/// de hele lijst wegvalt (data-audit 5 nov, D-02).
struct Los<T: Decodable>: Decodable {
  let waarde: T?
  init(from d: Decoder) throws { waarde = try? T(from: d) }
}
extension KeyedDecodingContainer {
  /// Een lijst in een record, element voor element: wat niet leest valt weg, de rest blijft.
  func losseLijst<T: Decodable>(_ t: T.Type, _ k: Key) -> [T]? { (try? decodeIfPresent([Los<T>].self, forKey: k)).map { $0.compactMap(\.waarde) } }
  /// Een veld dat een standaard heeft: ontbreekt het of is het onleesbaar (een nieuwere waarde), dan de standaard.
  func of<T: Decodable>(_ k: Key, _ standaard: T) -> T { (try? decodeIfPresent(T.self, forKey: k)) ?? standaard }
}

/// Een lijst in een eigen versleuteld bestand naast Over jou (gesprekken, mappen, taken), met dezelfde sleutel.
/// - Staat het bestand er maar kon het niet worden gelezen, dan schrijft Melo er niet overheen tot Vergeet alles of een nieuwe
///   start (data-audit 5 nov, D-03): eerst kwam er bij de eerste keer bewaren een lege lijst over je oude gesprekken heen.
/// - Element voor element (D-02): een record dat deze versie niet kan lezen (van een nieuwere Melo, na terug naar een oudere
///   build) blijft ongewijzigd in het bestand staan. Opent het hele bestand niet, dan komt er een kopie naast (*.kamelo.kapot)
///   en blijft het op slot.
/// Geen versieveld bovenaan: een object om de lijst heen leest de Melo van nu niet, en die zou dan alles leeg overschrijven.
struct KluisLijst<T: Codable> {
  let naam: String
  var bestand: URL { Kluis.map.appendingPathComponent(naam) }
  var kopie: URL { bestand.appendingPathExtension("kapot") }
  private(set) var opSlot = false
  /// Records die niet te lezen waren, zoals ze in het bestand stonden. Ze gaan bij schrijven achteraan mee terug.
  private(set) var onbekend: [Any] = []

  /// De lijst, of nil als er niets te lezen viel (geen bestand, of op slot).
  mutating func lees() -> [T]? {
    opSlot = false; onbekend = []; Kluis.opSlot[naam] = nil
    guard FileManager.default.fileExists(atPath: bestand.path) else { return nil }
    guard let k = Kluis.sleutel() else { return dicht(.geenSleutel) }
    guard let d = try? Data(contentsOf: bestand) else { return kapot() }
    guard let doos = try? AES.GCM.SealedBox(combined: d), let open = try? AES.GCM.open(doos, using: k) else {
      // 2 dec ("Melo kon niet alles openen", bij elke start): gesprekken van 17 nov en taken van 22 nov in de container
      // gingen met geen enkele sleutel meer open, terwijl andere bestanden wel opengingen met de sleutel van nu. Zo'n bestand is
      // met een oude sleutel bewaard die er niet meer is: het komt nooit meer open. Dan apart zetten (.onleesbaar-…, niets
      // gewist) en verder met een lege lijst, in plaats van alles op slot en niets meer bewaren.
      if Kluis.andereOpenen(behalve: bestand, met: k) { Kluis.zetApart(bestand); return nil }
      return kapot()
    }
    guard let los = try? JSONDecoder().decode([Los<T>].self, from: open) else { return kapot() }
    let mis = los.indices.filter { los[$0].waarde == nil }
    if !mis.isEmpty {
      guard let ruw = (try? JSONSerialization.jsonObject(with: open)) as? [Any], ruw.count == los.count else { return kapot() }
      onbekend = mis.map { ruw[$0] }
    }
    return los.compactMap(\.waarde)
  }
  private mutating func kapot() -> [T]? {
    if !FileManager.default.fileExists(atPath: kopie.path) { try? FileManager.default.copyItem(at: bestand, to: kopie) }
    return dicht(.kapot)
  }
  private mutating func dicht(_ r: Kluis.Reden) -> [T]? { opSlot = true; Kluis.opSlot[naam] = r; return nil }

  /// Geeft terug of het bewaard is. Op slot: nooit.
  @discardableResult mutating func schrijf(_ lijst: [T]) -> Bool {
    guard !opSlot else { return false }
    guard !lijst.isEmpty || !onbekend.isEmpty else { wis(); return true }
    guard var json = try? JSONEncoder().encode(lijst) else { return false }
    if !onbekend.isEmpty {
      // "[a,b]" en "[x]" worden "[a,b,x]": de gelezen records precies zoals JSONEncoder ze schrijft.
      guard let extra = try? JSONSerialization.data(withJSONObject: onbekend) else { return false }
      json = lijst.isEmpty ? extra : json.dropLast() + Data(",".utf8) + extra.dropFirst()
    }
    return Kluis.bewaar(json, in: bestand)
  }

  mutating func wis() {
    try? FileManager.default.removeItem(at: bestand)
    opSlot = false; onbekend = []; Kluis.opSlot[naam] = nil
  }

  /// Lezen, en een oude lijst uit de voorkeuren (onversleuteld) één keer hierheen zetten. De oude kopie gaat pas weg als
  /// het versleuteld bewaard is. Op slot: wel in het geheugen, maar niets verplaatsen.
  mutating func lees(ofUit sleutel: String) -> [T] {
    let d = UserDefaults.standard
    if let l = lees() { d.removeObject(forKey: sleutel); return l }
    guard let x = d.data(forKey: sleutel), let los = try? JSONDecoder().decode([Los<T>].self, from: x) else { return [] }
    let l = los.compactMap(\.waarde)
    if !opSlot, schrijf(l) { d.removeObject(forKey: sleutel) }
    return l
  }
}

extension Kluis {
  /// Staat er iets van Melo in deze map, ook een apart gezette kopie (.kamelo.onleesbaar-…, .kamelo.kapot)?
  static var heeftGegevens: Bool {
    ((try? FileManager.default.contentsOfDirectory(atPath: map.path)) ?? []).contains { $0.contains(".kamelo") }
  }
  /// Gaat dit bestand open met deze sleutel? Dan de inhoud.
  static func open(_ url: URL, met k: SymmetricKey) -> Data? {
    (try? Data(contentsOf: url)).flatMap { try? AES.GCM.SealedBox(combined: $0) }.flatMap { try? AES.GCM.open($0, using: k) }
  }

  /// Herstel bij de start (2 dec): wat apart staat (*.kamelo.onleesbaar-…, *.kamelo.kapot) en wél opengaat met de sleutel van nu,
  /// komt terug onder zijn eigen naam. Bezet door een bestand dat ook opent: twee lijsten worden samengevoegd (geen dubbele,
  /// niets kwijt; de kopie blijft staan als ….samengevoegd-…); kan dat niet veilig, dan blijven beide staan. Bezet door een
  /// bestand dat niet opent met deze sleutel: dat gaat zelf apart en het origineel komt terug. Er wordt nooit iets gewist.
  static func herstelApart(met k: SymmetricKey) {
    let fm = FileManager.default
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
    let dag = f.string(from: Date())
    func vrij(_ basis: URL, _ ext: String) -> URL {
      var doel = basis.appendingPathExtension(ext), n = 2
      while fm.fileExists(atPath: doel.path) { doel = basis.appendingPathExtension("\(ext)-\(n)"); n += 1 }
      return doel
    }
    let namen = ((try? fm.contentsOfDirectory(atPath: map.path)) ?? []).sorted()
    for naam in namen {
      guard let r = naam.range(of: ".kamelo."), naam[r.upperBound...].hasPrefix("onleesbaar-") || naam[r.upperBound...] == "kapot" else { continue }
      let apart = map.appendingPathComponent(naam)
      let doel = map.appendingPathComponent(String(naam[..<r.lowerBound]) + ".kamelo")
      guard let inhoud = open(apart, met: k) else { continue }
      if !fm.fileExists(atPath: doel.path) {
        try? fm.moveItem(at: apart, to: doel)
        continue
      }
      guard let nu = open(doel, met: k) else {
        // Het bestand onder de echte naam opent niet met deze sleutel (bv. geschreven door een bouw zonder sleutelhanger): apart.
        let weg = vrij(doel, "onleesbaar-\(dag)")
        if (try? fm.moveItem(at: doel, to: weg)) != nil { try? fm.moveItem(at: apart, to: doel) }
        continue
      }
      // Twee lijsten: samenvoegen. Anders (Over jou, iets anders dan een lijst): beide laten staan.
      guard let a = (try? JSONSerialization.jsonObject(with: nu)) as? [Any], let b = (try? JSONSerialization.jsonObject(with: inhoud)) as? [Any] else { continue }
      func sleutel(_ x: Any) -> Data { (try? JSONSerialization.data(withJSONObject: [x], options: [.sortedKeys, .fragmentsAllowed])) ?? Data() }
      var gezien = Set(a.map(sleutel)), samen = a
      for x in b where gezien.insert(sleutel(x)).inserted { samen.append(x) }
      guard let json = try? JSONSerialization.data(withJSONObject: samen), bewaar(json, in: doel, met: k) else { continue }
      try? fm.moveItem(at: apart, to: vrij(doel, "samengevoegd-\(dag)"))
    }
    let over = ((try? fm.contentsOfDirectory(atPath: map.path)) ?? []).contains { $0.contains(".kamelo.onleesbaar-") }
    if !over { UserDefaults.standard.removeObject(forKey: apartNaam) }
  }
}

/// Waar de sleutel van "Over jou" staat. Eerst wat er al is (keychain, dan Secure Enclave), anders een nieuwe: in de keychain
/// als de app dat mag, anders in de Secure Enclave. Zo raakt niemand zijn profiel kwijt als de app later wel ondertekend wordt.
enum Sleutel {
  nonisolated(unsafe) private static var bewaard: SymmetricKey?
  private static let dienst = "eu.kamelo.melo"
  private static let keychain: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst,
                                                kSecAttrAccount as String: "over-jou-sleutel", kSecUseDataProtectionKeychain as String: true]
  /// Het oude item in de Sleutelhanger 'Inloggen' (tot 16 okt).
  private static let oud: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst,
                                           kSecAttrAccount as String: "over-jou"]
  static var enclaveBestand: URL { Kluis.map.appendingPathComponent("sleutel.se") }

  /// De sleutelhanger zei errSecMissingEntitlement terwijl er gegevens staan (2 dec): alles blijft dicht en onaangeroerd.
  static var geenToegang: Bool { get { Kluis.geenToegang } set { Kluis.geenToegang = newValue } }
  /// Mag Melo een nieuwe sleutel maken (en wat niet opent apart zetten)? Alleen als er echt geen sleutel is (errSecItemNotFound),
  /// of als deze bouw niet bij de sleutelhanger mag én er nog niets staat. Nooit met een chip-sleutel op schijf (2 dec: een
  /// toets zonder sleutelhanger maakte een nieuwe sleutel en zette de echte gegevens apart).
  static func magNieuweSleutel(status: OSStatus, seBestand: Bool, gegevens: Bool) -> Bool {
    guard !seBestand else { return false }
    if status == errSecItemNotFound { return true }
    return status == errSecMissingEntitlement && !gegevens
  }

  static func haal() -> SymmetricKey? {
    if let k = bewaard { return k }
    let k = kies()
    if let k { Kluis.herstelApart(met: k) }
    return k
  }

  private static func kies() -> SymmetricKey? {
    let (kc, status) = uitKeychain(), se = uitEnclave()
    let seBestand = FileManager.default.fileExists(atPath: enclaveBestand.path)
    // Opent de sleutel uit de sleutelhanger iets van Melo, ook een apart gezette kopie? Dan is dat de echte sleutel (2 dec):
    // nooit vervangen door een chip-sleutel, en zeker niet wissen (naarKeychain).
    let kcOpent: Bool = kc.map { k in
      ((try? FileManager.default.contentsOfDirectory(at: Kluis.map, includingPropertiesForKeys: nil)) ?? [])
        .contains { $0.lastPathComponent.contains(".kamelo") && Kluis.open($0, met: k) != nil }
    } ?? false
    if Kluis.bestaat {
      // Er staat al een profiel: alleen een sleutel die het opent telt (na een onderbroken overstap kunnen er twee zijn).
      if let kc, Kluis.lees(met: kc) != nil { ruimEnclaveOp(); bewaard = kc; return kc }
      if let kc, kcOpent { bewaard = kc; return kc }
      if let se, Kluis.lees(met: se) != nil { let k = naarKeychain(van: se) ?? se; bewaard = k; return k }
      // Er is een sleutel, maar hij opent het profiel niet: geen nieuwe maken, die zou de oude voorgoed overschrijven
      // (onderzoek 17 okt). "Over jou" staat dan op slot (`Geheugen.opSlot`).
      if kc != nil || seBestand { return nil }
    } else if let eerste = kc ?? se {
      // Geen Over jou (2 dec): staan er twee sleutels, dan de sleutel die je gesprekken, mappen of taken opent. Eerst won
      // altijd de sleutelhanger, ook als de lijsten met de chip-sleutel waren bewaard; dan heetten ze ten onrechte 'kapot'.
      let opent = { (k: SymmetricKey) in Kluis.bestanden.contains { u in
        (try? Data(contentsOf: u)).flatMap { try? AES.GCM.SealedBox(combined: $0) }.flatMap { try? AES.GCM.open($0, using: k) } != nil } }
      let k = kcOpent ? kc! : [kc, se].compactMap { $0 }.first(where: opent) ?? eerste
      bewaard = k; return k
    }
    // Alleen "staat er niet" telt als geen sleutel (data-audit 5 nov, D-03). Een andere fout (Mac op slot, sleutelhanger even
    // niet bereikbaar) of een chip-sleutel die nu niet werkt: geen nieuwe maken, later opnieuw proberen. Zonder team-ID kan
    // de sleutelhanger niets bewaren (errSecMissingEntitlement): daar staat dus ook niets.
    if status == errSecMissingEntitlement, Kluis.heeftGegevens { geenToegang = true }
    guard magNieuweSleutel(status: status, seBestand: seBestand, gegevens: Kluis.heeftGegevens) else { return nil }
    guard let k = inKeychain() ?? inEnclave() else { return nil }
    zetOudeOver(naar: k)
    // Wat nu nog op deze Mac staat, gaat met geen sleutel meer open: apart zetten, nooit overschrijven.
    Kluis.zetApart(behalve: k)
    bewaard = k
    return k
  }
#if DEBUG
  /// -kluisDiag (30 nov): alleen ja/nee en statuscodes, nooit de sleutel. Schrijft niets.
  static func diag() -> String {
    let (kc, status) = uitKeychain(), se = uitEnclave()
    var r = "keychain status \(status), sleutel \(kc != nil), enclave \(se != nil), sleutel.se \(FileManager.default.fileExists(atPath: enclaveBestand.path))\n"
    r += "over-jou bestaat \(Kluis.bestaat), opent met keychain \(kc.map { Kluis.lees(met: $0) != nil } ?? false), met enclave \(se.map { Kluis.lees(met: $0) != nil } ?? false)\n"
    for url in Kluis.bestanden.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
      let d = try? Data(contentsOf: url)
      let open = { (k: SymmetricKey?) -> Bool in
        guard let k, let d, let b = try? AES.GCM.SealedBox(combined: d) else { return false }
        return (try? AES.GCM.open(b, using: k)) != nil
      }
      r += "\(url.lastPathComponent): \(d?.count ?? -1) bytes, keychain \(open(kc)), enclave \(open(se))"
      // 2 dec (melding 'kapot'): opent het, is het dan een JSON-lijst? Alleen het aantal, nooit de inhoud.
      if let k = kc ?? se, let d, let b = try? AES.GCM.SealedBox(combined: d), let o = try? AES.GCM.open(b, using: k) {
        let j = try? JSONSerialization.jsonObject(with: o)
        r += (j as? [Any]).map { ", json lijst van \($0.count)" } ?? (j == nil ? ", geen json" : ", json maar geen lijst")
      }
      r += "\n"
    }
    // Oude sleutels (OPEN 13, 30 nov): elk item van eu.kamelo.melo van 32 bytes, in beide sleutelhangers, zonder venster.
    // Opent er één een .onleesbaar-bestand? Alleen ja/nee; niets wordt geschreven of verplaatst.
    var sleutels: [(String, SymmetricKey)] = []
    for modern in [true, false] {
      var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecMatchLimit as String: kSecMatchLimitAll,
                              kSecReturnData as String: true, kSecReturnAttributes as String: true]
      if modern { q[kSecUseDataProtectionKeychain as String] = true }
      var uit: CFTypeRef?
      let st = zonderVraag { Sleutelkast.kopieer(q as CFDictionary, &uit) }
      r += "zoek \(modern ? "modern" : "inloggen"): status \(st)\n"
      for item in (uit as? [[String: Any]]) ?? [] {
        let acc = item[kSecAttrAccount as String] as? String ?? "?"
        if let d = item[kSecValueData as String] as? Data, d.count == 32 { sleutels.append(("\(modern ? "modern" : "inloggen")/\(acc)", SymmetricKey(data: d))) }
        else { r += "  item \(acc): geen sleutel van 32 bytes\n" }
      }
    }
    let apart = ((try? FileManager.default.contentsOfDirectory(at: Kluis.map, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent.contains(".kamelo") }
    // 2 dec: ook de gewone .kamelo- en .kapot-bestanden, zodat te zien is welke oude sleutel ze opent.
    for url in apart.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
      guard let d = try? Data(contentsOf: url), let b = try? AES.GCM.SealedBox(combined: d) else { r += "\(url.lastPathComponent): geen doos\n"; continue }
      let wie = sleutels.filter { (try? AES.GCM.open(b, using: $0.1)) != nil }.map(\.0)
      r += "\(url.lastPathComponent): opent met \(wie.isEmpty ? "geen enkele sleutel" : wie.joined(separator: ", "))\n"
    }
    // 2 dec: de hele map, ook Profielen/<id>/, met datum. Alleen namen, grootte, datum en welke sleutel opent.
    let f = ISO8601DateFormatter()
    if let alles = FileManager.default.enumerator(at: Kluis.map, includingPropertiesForKeys: [.contentModificationDateKey]) {
      for case let url as URL in alles where url.lastPathComponent.contains(".kamelo") || url.lastPathComponent.hasPrefix("sleutel") {
        let pad = url.path.replacingOccurrences(of: Kluis.map.path, with: "")
        let dag = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate).map { f.string(from: $0) } ?? "?"
        let d = try? Data(contentsOf: url)
        let wie = d.flatMap { try? AES.GCM.SealedBox(combined: $0) }.map { b in sleutels.filter { (try? AES.GCM.open(b, using: $0.1)) != nil }.map(\.0) }
        r += "pad \(pad): \(d?.count ?? -1) bytes, \(dag), opent met \(wie.map { $0.isEmpty ? "geen" : $0.joined(separator: ",") } ?? "geen doos")\n"
      }
    }
    return r
  }
#endif
  /// Waar de sleutel nu staat, voor Instellingen → Privacy (nil = er is nog geen).
  static var plek: String? {
    var q = keychain; q[kSecReturnAttributes as String] = true
    if Sleutelkast.kopieer(q as CFDictionary, nil) == errSecSuccess { return L("de sleutelhanger", "keychain") }
    if FileManager.default.fileExists(atPath: enclaveBestand.path) { return L("in de Secure Enclave", "Secure Enclave") }
    return nil
  }
  static func vergeet() {
    bewaard = nil
    Sleutelkast.wis(keychain as CFDictionary)
    try? FileManager.default.removeItem(at: enclaveBestand)
    _ = zonderVraag { Sleutelkast.wis(oud as CFDictionary) }
  }

  // MARK: data protection keychain (alleen met team-ID en keychain-access-groups; anders errSecMissingEntitlement)

  /// De sleutel uit de sleutelhanger, met de status: alleen errSecItemNotFound betekent dat er echt geen is.
  private static func uitKeychain() -> (SymmetricKey?, OSStatus) {
    var q = keychain; q[kSecReturnData as String] = true
    var uit: CFTypeRef?
    let status = Sleutelkast.kopieer(q as CFDictionary, &uit)
    guard status == errSecSuccess else { return (nil, status) }
    // Een item dat er staat maar geen sleutel van 32 bytes is: niet "weg", dus ook geen nieuwe maken.
    guard let d = uit as? Data, d.count == 32 else { return (nil, errSecDecode) }
    return (SymmetricKey(data: d), status)
  }
  private static func inKeychain() -> SymmetricKey? {
    let k = SymmetricKey(size: .bits256)
    var add = keychain
    add[kSecValueData as String] = k.withUnsafeBytes { Data($0) }
    add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    add[kSecAttrLabel as String] = "Melo – Over jou"
    return Sleutelkast.voegToe(add as CFDictionary, nil) == errSecSuccess ? k : nil
  }

  /// Van de Secure Enclave naar de keychain, zodra de app dat mag (sinds 17 okt ondertekend met het team, in de App Sandbox).
  /// Het profiel wordt opnieuw versleuteld en pas als het met de nieuwe sleutel terug te lezen is, gaat `sleutel.se` weg.
  /// Lukt iets niet, dan blijft alles zoals het was en gebruikt Melo de chip-sleutel.
  private static func naarKeychain(van oud: SymmetricKey) -> SymmetricKey? {
    guard let p = Kluis.lees(met: oud) else { return nil }
    Sleutelkast.wis(keychain as CFDictionary)  // een achtergebleven sleutel van een onderbroken overstap (opent het profiel niet)
    guard let nieuw = inKeychain() else { return nil }
    Kluis.schrijf(p, met: nieuw)
    guard Kluis.lees(met: nieuw) == p else { Kluis.schrijf(p, met: oud); Sleutelkast.wis(keychain as CFDictionary); return nil }
    ruimEnclaveOp()
    return nieuw
  }
  private static func ruimEnclaveOp() { try? FileManager.default.removeItem(at: enclaveBestand) }

  // MARK: Secure Enclave (werkt ook zonder ondertekening; de sleutel komt nooit uit de chip, het bestand is alleen een verwijzing)

  private static func uitEnclave() -> SymmetricKey? {
    guard let d = try? Data(contentsOf: enclaveBestand), let p = try? SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: d) else { return nil }
    return afgeleid(p)
  }
  private static func inEnclave() -> SymmetricKey? {
    guard SecureEnclave.isAvailable,
          let regel = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, .privateKeyUsage, nil),
          let p = try? SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: regel), let k = afgeleid(p) else { return nil }
    do {
      try FileManager.default.createDirectory(at: Kluis.map, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
      try p.dataRepresentation.write(to: enclaveBestand, options: .atomic)
      try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: enclaveBestand.path)
      var url = enclaveBestand, waarden = URLResourceValues(); waarden.isExcludedFromBackup = true
      try url.setResourceValues(waarden)
    } catch { return nil }
    return k
  }
  /// De AES-sleutel: een afspraak van de chip-sleutel met zichzelf, door HKDF. Alleen te maken met de Secure Enclave van deze Mac.
  private static func afgeleid(_ p: SecureEnclave.P256.KeyAgreement.PrivateKey) -> SymmetricKey? {
    guard let geheim = try? p.sharedSecretFromKeyAgreement(with: p.publicKey) else { return nil }
    return geheim.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(dienst.utf8), sharedInfo: Data("over-jou 1".utf8), outputByteCount: 32)
  }

  // MARK: eenmalig overzetten uit 'Inloggen'

  /// Lukt het oude item zonder wachtwoordvraag te lezen (zelfde build als die het maakte), dan gaat het profiel mee naar de
  /// nieuwe sleutel. Anders wordt het profiel gewist en vraagt "Over jou" om het opnieuw te schrijven. Daarna proberen we het
  /// oude item te wissen; ook dat mag van macOS vaak niet zonder wachtwoord (errSecInvalidOwnerEdit), dan blijft het staan.
  /// Zonder het oude bestand is het niets meer waard, en er wordt nooit meer naar gevraagd: dit draait alleen zolang er nog
  /// geen nieuwe sleutel is.
  private static func zetOudeOver(naar nieuw: SymmetricKey) {
    var q = oud; q[kSecReturnAttributes as String] = true
    guard Sleutelkast.kopieer(q as CFDictionary, nil) == errSecSuccess else { return }
    if FileManager.default.fileExists(atPath: Kluis.bestand.path) {
      if let k = oudeSleutel(), let p = Kluis.lees(met: k) { Kluis.schrijf(p, met: nieuw) }
      else { try? FileManager.default.removeItem(at: Kluis.bestand); Kluis.oudGewist = true }
    }
    _ = zonderVraag { Sleutelkast.wis(oud as CFDictionary) }
  }
  private static func oudeSleutel() -> SymmetricKey? {
    var q = oud; q[kSecReturnData as String] = true
    var uit: CFTypeRef?
    guard zonderVraag({ Sleutelkast.kopieer(q as CFDictionary, &uit) }) == errSecSuccess, let d = uit as? Data, d.count == 32 else { return nil }
    return SymmetricKey(data: d)
  }
  /// Zonder dit toont macOS het venster "Melo wil gebruikmaken van … in je sleutelhanger"; nu faalt het stil.
  /// (Een LAContext met interactionNotAllowed werkt niet voor de oude Sleutelhanger: getest 16 okt, het venster kwam toch.)
  private static func zonderVraag(_ doe: () -> OSStatus) -> OSStatus { Sleutelkast.zonderVraag(doe) }
}

// MARK: - Buitengeheugen in de kluismap (29 nov 2026, Uitgang.swift)

extension Buitengeheugen.Opslag {
  /// buitengeheugen.kamelo naast Over jou: alleen HMAC's, soort en tijd (en het zout), versleuteld met de kluissleutel (AES-GCM).
  /// Gegevens wissen: Buitengeheugen.wis().
  static var kluis: Buitengeheugen.Opslag {
    let url = Kluis.map.appendingPathComponent("buitengeheugen.kamelo")
    return Buitengeheugen.Opslag(
      lees: {
        guard let k = Kluis.sleutel(), let d = try? Data(contentsOf: url), let doos = try? AES.GCM.SealedBox(combined: d) else { return nil }
        return try? AES.GCM.open(doos, using: k)
      },
      schrijf: { _ = Kluis.bewaar($0, in: url) })
  }
}

// MARK: - Rekeningcheck in de kluismap (28 nov 2026)

extension Rekeningcheck.Opslag {
  /// rekeningen.kamelo naast Over jou: versleuteld met dezelfde sleutel (AES-GCM), alleen voor jou te openen (600).
  static var kluis: Rekeningcheck.Opslag {
    let url = Kluis.map.appendingPathComponent("rekeningen.kamelo")
    return Rekeningcheck.Opslag(
      lees: {
        guard let k = Kluis.sleutel(), let d = try? Data(contentsOf: url), let doos = try? AES.GCM.SealedBox(combined: d) else { return nil }
        return try? AES.GCM.open(doos, using: k)
      },
      schrijf: { _ = Kluis.bewaar($0, in: url) })
  }
}

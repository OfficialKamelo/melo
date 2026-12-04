// "Over jou" op de iPhone (17 okt 2026: "een button in de app zoals in de mac app, waar je kan zien wat melo over je
// weet"). Zoals Melo voor Mac (werkmappen/melo-mac/Geheugen.swift): je naam, je eigen woorden, en wat Melo vanzelf onthoudt
// uit wat je vertelt (alleen blijvende feiten, letterlijk uit je bericht). De regels daarvoor zijn van de Mac overgenomen.
// Anders dan op de Mac:
// - Alles staat in één gewoon tekstbestand, over-jou.txt ("moet worden opgeslagen in een txt file en dit moet up to
//   date blijven"). Na elke wijziging wordt het opnieuw geschreven. iOS versleutelt het zolang de iPhone op slot is
//   (bestandsbeveiliging .complete), het gaat niet mee in de iCloud-back-up, en geen andere app kan erbij. Alleen als je
//   iCloud-sync aanzet (12 nov, standaard uit, App/ICloudSync.swift) gaat een kopie naar je eigen iCloud, voor je Mac.
// - Wissen (één feit of alles) kan alleen met Face ID of Touch ID (17 okt). Lukt dat niet, dan valt iOS terug op je code.
// - Zien ook (21 okt: "achter een schermpje waar je je Face ID voor nodig hebt"): Over jou opent op slot en vraagt
//   meteen Face ID. Naar de achtergrond = weer op slot. Zonder toegangscode op de iPhone gaat hij gewoon open.
// - Of iets blijvend is, beoordeelt de AI van Apple.
import Foundation
import FoundationModels
import LocalAuthentication
import MLXLMCommon
import SwiftUI

/// Het privacybeleid op kamelo.eu, in de taal van Melo (de site heeft /nl/ en /de/; Engels zonder voorvoegsel).
let privacyBeleid: URL = URL(string: L("https://kamelo.eu/nl/privacy", "https://kamelo.eu/privacy", "https://kamelo.eu/de/privacy"))!

/// Een feit in Over jou. `bron` en `gevoelig` sinds 22 okt (OverJouBron.swift); feiten van daarvoor hebben geen bron.
struct Feit: Identifiable, Equatable {
  var id = UUID(); var tekst: String; var datum = Date()
  var bron: Bron? = nil
  /// Gaat alleen mee als de vraag over dit onderwerp gaat.
  var gevoelig: Gevoelig? = nil
  /// Alleen in Eerder (14 nov, Vervangen.swift): door welk feit, wanneer en waarom dit niet meer geldt.
  var vervangenDoor: String? = nil
  var vervangenOp: Date? = nil
  var reden: Vervangen.Reden? = nil
}

struct Profiel: Equatable {
  var naam = ""
  var overJou = ""
  var feiten: [Feit] = []
  var leert = true  // Melo leert je kennen: onthoudt na een bericht vanzelf wat blijvend is. Uit = er komt niets bij.
  /// Wat niet meer geldt (14 nov, Vervangen.swift): bewaard met het feit dat ervoor in de plaats kwam. Gaat nooit naar de AI.
  var eerder: [Feit] = []
}

@MainActor final class Geheugen: ObservableObject {
  static let gedeeld = Geheugen()
  nonisolated static let maxOverJou = 600, maxNaam = 60, maxFeit = 120, budget = 1600, maxEerder = 200

  @Published private(set) var profiel: Profiel
  @Published private(set) var bijgewerkt: Date?

  /// Application Support/over-jou.txt: alleen in deze app, niet in de back-up.
  static let bestand: URL = {
    let map = URL.applicationSupportDirectory
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    return map.appending(path: "over-jou.txt")
  }()

  /// Het bestand is gelezen (of bestaat nog niet). Start de app op de achtergrond terwijl de iPhone op slot is (een intent,
  /// 22 okt), dan is over-jou.txt versleuteld en niet te lezen. Dan nooit wegschrijven: dat zou Over jou leegmaken.
  private var geladen: Bool

  private init() {
#if DEBUG
    if CommandLine.arguments.contains("-vergeetOverJou"), !Droog.aan { try? FileManager.default.removeItem(at: Self.bestand) }
#endif
    // Per regel (17 nov, Gedeeld/OverJouBestand.swift): één kapotte regel maakt Over jou niet meer leeg.
    let tekst = OverJouBestand.lees(Self.bestand)?.tekst
    geladen = tekst != nil || !FileManager.default.fileExists(atPath: Self.bestand.path)
    profiel = Self.opgeruimd(Self.lees(tekst ?? ""))
    bijgewerkt = (try? FileManager.default.attributesOfItem(atPath: Self.bestand.path)[.modificationDate]) as? Date
  }

  var leeg: Bool { (profiel.naam + profiel.overJou).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && profiel.feiten.isEmpty }
  /// Het tekstbestand zoals het nu op de iPhone staat.
  var alsTekst: String { OverJouBestand.lees(Self.bestand)?.tekst ?? Self.tekst(profiel) }

  func zetNaam(_ t: String) { profiel.naam = String(t.prefix(Self.maxNaam)); bewaar() }
  func zetOverJou(_ t: String) { profiel.overJou = String(t.prefix(Self.maxOverJou)); bewaar() }
  func zetLeert(_ aan: Bool) { profiel.leert = aan; bewaar() }

  /// Een feit onthouden. Een feit dat een ouder feit tegenspreekt (Vervangen.swift: zelfde soort zoals woonplaats of werk,
  /// zelfde lievelingsonderwerp, omgedraaid, rechtgezet, of volgens Gemma niet allebei waar: `ookVervangen`) zet het oude
  /// in Eerder. Dubbel = niets, maar het feit telt dan weer als net gezegd (zakt niet weg). Geeft terug of er iets bijkwam.
  @discardableResult func onthoud(_ t: String, bron: Bron, ookVervangen: Set<UUID> = []) -> Bool {
    let tekst = String(t.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxFeit))
    guard !tekst.isEmpty else { return false }
    let weg = Self.vervangen(door: tekst, in: profiel.feiten, ook: ookVervangen)
    guard !weg.isEmpty || !Self.bekend(tekst, in: profiel) else { bevestig(tekst); return false }
    let nu = Date()
    Self.zetApart(weg, door: tekst, op: nu, in: &profiel)
    profiel.feiten.append(Feit(tekst: tekst, datum: nu, bron: bron, gevoelig: Gevoelig.van(tekst)))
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
  /// Je zei iets opnieuw: het feit zakt dan niet meer weg (verval telt vanaf vandaag).
  private func bevestig(_ tekst: String) {
    let w = Self.woorden(tekst)
    guard let i = profiel.feiten.firstIndex(where: { Self.woorden($0.tekst) == w }), !Calendar.current.isDateInToday(profiel.feiten[i].datum) else { return }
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
    guard geladen || herlaadAlsNodig(), profiel.feiten.count >= 2 else { return 0 }
    let feiten = profiel.feiten
    let stukken = feiten.map { Samenvoegen.Stuk(tekst: $0.tekst, magMee: $0.bron != .zelf && Self.eenmalig($0.tekst) == nil, gevoelig: $0.gevoelig != nil) }
    var klaar = 0
    for g in Samenvoegen.groepen(stukken).prefix(3) where Set(g.map { feiten[$0].gevoelig }).count == 1 {
      let bronnen = g.map { feiten[$0].tekst }
      // Gemma niet geladen: niets doen en een volgende keer opnieuw proberen.
      guard let a = await Self.gemmaAntwoord(instructies: Samenvoegen.instructies, vraag: Samenvoegen.vraag(bronnen), maxTokens: 60) else { if klaar > 0 { bewaar() }; return klaar }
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
  /// Een kort antwoord van Gemma 4 E4B (temperatuur 0, standaard hooguit 3 tokens, zonder denken), alleen als het model al
  /// geladen is (GrootModel, of KleinModel dat hier ook E4B is): nooit laden alleen hiervoor. Nil op een toestel zonder E4B.
  /// Met Melo Cloud of je eigen AI (Klusroute, 2 dec) antwoordt dat model, nooit Gemma op dit toestel; lukt het niet: nil.
  nonisolated static func gemmaAntwoord(instructies: String, vraag: String, maxTokens: Int = 3) async -> String? {
    if Klusroute.lijn != nil { return await Klusroute.tekst(systeem: instructies, vraag: vraag, toestel: { nil }) }
    guard let c = await MainActor.run(body: { GrootModel.gedeeld.container ?? KleinModel.gedeeld.container }) else { return nil }
    // Via de rij van de GPU (review 15 nov): alleen als die vrij is en hooguit 20 s; anders nil, en dan doet de aanroeper
    // niets (de rechter laat het feit staan, samenvoegen probeert het een volgende keer). Een antwoord in het gesprek gaat voor.
    nonisolated(unsafe) let container = c
    return await ModelRij.alsVrij(20) {
      let s = ChatSession(container, instructions: instructies, generateParameters: ZuinigGeheugen.parameters(maxTokens: maxTokens, temperature: 0, prefillStepSize: 128),
                          additionalContext: KleineSessie.zonderDenken)
      return try? await s.respond(to: vraag)
    }
  }

  /// Cosinus tussen `zin` en elk van `andere`, met EmbeddingGemma (App/Specialisten.swift), of nil als die er niet is.
  nonisolated static func gelijkenisMetGemma(_ zin: String, _ andere: [String]) async -> [Float]? {
    guard let c = await MainActor.run(body: { Hulpmodel.herkenner.staat == .klaar ? Hulpmodel.herkenner.inbedder : nil }) else { return nil }
    let v = await Herkenner.inbed(([zin] + andere).map { "task: sentence similarity | query: " + $0 }, c)
    guard v.count == andere.count + 1 else { return nil }
    return v.dropFirst().map { Vervangen.cosinus(v[0], $0) }
  }

  /// Feiten uit ChatGPT, Claude of Gemini (Overnemen.swift), in één keer: dezelfde regels als `onthoud` (dubbel = niets,
  /// een nieuwe woonplaats of baan vervangt de oude), maar één keer bewaren. Je naam alleen als er nog geen staat. Niet
  /// bij woorden over niet meer willen leven: dat is een moment, geen feit (zoals bij `leer`). Geeft terug hoeveel erbij kwamen.
  @discardableResult func neemOver(naam: String?, feiten: [String]) -> Int {
    if let naam, profiel.naam.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { profiel.naam = String(naam.prefix(Self.maxNaam)) }
    var erbij = 0
    // Alleen feiten van vóór het overnemen vervangen: twee regels over je woonplaats of werk in één plak waren eerst elkaars
    // vervanger, en de eerste verdween stil (doorlichting 22 okt).
    let oud = Set(profiel.feiten.map(\.id))
    for f in feiten {
      let tekst = String(f.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxFeit))
      guard !tekst.isEmpty, !MeloRegels.zorgNodig(tekst) else { continue }
      let weg = Self.vervangen(door: tekst, in: profiel.feiten.filter { oud.contains($0.id) })
      guard !weg.isEmpty || !Self.bekend(tekst, in: profiel) else { continue }
      Self.zetApart(weg, door: tekst, op: Date(), in: &profiel)
      profiel.feiten.append(Feit(tekst: tekst, bron: .overnemen, gevoelig: Gevoelig.van(tekst)))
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

  /// Eén feit wissen, na Face ID / Touch ID.
  func vergeet(_ id: UUID) async -> Bool {
    guard await Self.ontgrendel(L("Om dit te wissen uit wat Melo over je weet.", "To erase this from what Melo knows about you.", "Um das aus dem zu löschen, was Melo über dich weiß.")) else { return false }
    Self.zonderKeten(Set(profiel.feiten.filter { $0.id == id }.map(\.tekst)), in: &profiel)
    profiel.feiten.removeAll { $0.id == id }; bewaar(); return true
  }
  /// Een paar feiten wissen met één keer Face ID ("Vergeet mijn lievelingsfruit" in de chat, 8 nov).
  func vergeet(ids: [UUID]) async -> Bool {
    guard !ids.isEmpty, await Self.ontgrendel(L("Om dit te wissen uit wat Melo over je weet.", "To erase this from what Melo knows about you.", "Um das aus dem zu löschen, was Melo über dich weiß.")) else { return false }
    Self.zonderKeten(Set(profiel.feiten.filter { ids.contains($0.id) }.map(\.tekst)), in: &profiel)
    profiel.feiten.removeAll { ids.contains($0.id) }; bewaar(); return true
  }
  /// Alles wissen (ook het bestand zelf), na Face ID / Touch ID.
  func vergeetAlles() async -> Bool {
    guard await Self.ontgrendel(L("Om alles te wissen wat Melo over je weet.", "To erase everything Melo knows about you.", "Um alles zu löschen, was Melo über dich weiß.")) else { return false }
    wisZonderVragen(houdLeren: true)
    return true
  }
  /// Ook voor Gegevens wissen (GegevensWissen.swift), dat zelf al om Face ID vroeg; daar gaat "Melo leert je kennen" terug naar aan.
  func wisZonderVragen(houdLeren: Bool = false) {
    profiel = Profiel(leert: houdLeren ? profiel.leert : true)
    try? FileManager.default.removeItem(at: Self.bestand)
    geladen = true
    bijgewerkt = nil
  }

  /// iCloud-sync (App/ICloudSync.swift, alleen als jij die aanzette): de samengevoegde stand van iPhone en Mac. "Melo leert
  /// je kennen" blijft van dit toestel. Alleen bewaren als er echt iets anders is (de id's van feiten tellen niet).
  func neemUitICloud(naam: String, overJou: String, feiten: [Feit]) {
    guard geladen || herlaadAlsNodig() else { return }
    let nieuw = Self.opgeruimd(Profiel(naam: String(naam.prefix(Self.maxNaam)), overJou: String(overJou.prefix(Self.maxOverJou)), feiten: feiten, leert: profiel.leert, eerder: profiel.eerder))
    guard nieuw.naam != profiel.naam || nieuw.overJou != profiel.overJou || nieuw.feiten.map(\.tekst) != profiel.feiten.map(\.tekst) else { return }
    profiel = nieuw; bewaar()
  }

  /// Face ID of Touch ID; zonder biometrie (of na mislukken) de code van de iPhone. `-geenFaceID` (proef) slaat dit over.
  static func ontgrendel(_ reden: String) async -> Bool {
#if DEBUG
    if CommandLine.arguments.contains("-geenFaceID") { return true }   // alleen Debug: een release vraagt altijd Face ID
#endif
    let c = LAContext()
    c.localizedCancelTitle = L("Annuleer", "Cancel", "Abbrechen")
    var fout: NSError?
    // Zonder toegangscode op de iPhone valt er niets te ontgrendelen; wissen moet dan gewoon kunnen (de bevestiging blijft).
    guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &fout) else { return fout?.code == LAError.passcodeNotSet.rawValue }
    return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reden)) ?? false
  }

  // MARK: het tekstbestand

  /// Was het bestand eerder op slot, dan nu opnieuw lezen. Lukt dat, dan geldt wat er stond (een wijziging van daarvoor
  /// vervalt); lukt het niet, dan `false` en wordt er niets geschreven.
  @discardableResult func herlaadAlsNodig() -> Bool {
    guard !geladen else { return true }
    guard let t = OverJouBestand.lees(Self.bestand)?.tekst else { return false }
    profiel = Self.opgeruimd(Self.lees(t)); geladen = true
    return true
  }

  private func bewaar() {
    if Droog.nep { return }   // proef (-droog, 14 nov): Over jou leert niets bij; in -opruimen wel, en na elk deel komt het oude bestand terug
    guard geladen || herlaadAlsNodig() else { print("[Over jou] op slot: niet bewaard"); return }
    let data = Data(Self.tekst(profiel).utf8)
    do {
      try data.write(to: Self.bestand, options: [.atomic, .completeFileProtection])
      var u = Self.bestand, v = URLResourceValues(); v.isExcludedFromBackup = true; try? u.setResourceValues(v)
      bijgewerkt = Date()
    } catch { print("[Over jou] bewaren mislukt: \(error)") }
  }

  /// Zo staat het in over-jou.txt. Leesbaar voor mensen, en `lees` haalt er weer hetzelfde uit.
  nonisolated static func tekst(_ p: Profiel) -> String {
    let d = vastFormaat("yyyy-MM-dd HH:mm")
    var r = [L("Wat Melo over je weet", "What Melo knows about you", "Was Melo über dich weiß"),
             L("Alleen op deze iPhone. Bijgewerkt: ", "Only on this iPhone. Updated: ", "Nur auf diesem iPhone. Aktualisiert: ") + d.string(from: Date()), "",
             L("Naam: ", "Name: ", "Name: ") + p.naam,
             L("Melo leert je kennen: ", "Melo gets to know you: ", "Melo lernt dich kennen: ") + (p.leert ? L("aan", "on", "an") : L("uit", "off", "aus")), "",
             L("Over jou:", "About you:", "Über dich:")]
    r += p.overJou.split(separator: "\n", omittingEmptySubsequences: false).map { "  " + $0 }
    r += ["", L("Wat Melo onthoudt:", "What Melo remembers:", "Was Melo sich merkt:")]
    let dag = vastFormaat("yyyy-MM-dd")
    r += p.feiten.map { OverJouBron.regel($0, dag: dag) }
    // Eerder (14 nov): wat niet meer geldt, met daaronder door wat, wanneer en waarom. De AI krijgt dit nooit.
    if !p.eerder.isEmpty {
      r += ["", L("Eerder (vervangen):", "Earlier (replaced):", "Früher (ersetzt):")]
      for f in p.eerder {
        r.append(OverJouBron.regel(f, dag: dag))
        if let door = f.vervangenDoor {
          r.append("    → " + dag.string(from: f.vervangenOp ?? f.datum) + (f.reden.map { " [\($0.rawValue)]" } ?? "") + " | " + door.replacingOccurrences(of: "\n", with: " "))
        }
      }
    }
    return r.joined(separator: "\n") + "\n"
  }

  /// Een vaste datum in het bestand: altijd de Gregoriaanse kalender en en_US_POSIX (D-20). Met een Japanse of Thaise
  /// kalender op de iPhone schreef Melo anders een ander jaartal, en las een feit terug met de verkeerde datum.
  nonisolated static func vastFormaat(_ f: String) -> DateFormatter {
    let d = DateFormatter()
    d.locale = Locale(identifier: "en_US_POSIX"); d.calendar = Calendar(identifier: .gregorian); d.timeZone = .current
    d.dateFormat = f
    return d
  }

  nonisolated static func lees(_ t: String) -> Profiel {
    var p = Profiel(), deel = "", overJou: [String] = []
    let dag = vastFormaat("yyyy-MM-dd")
    for regel in t.components(separatedBy: "\n") {
      if let n = regel.waarde(na: ["Naam: ", "Name: "]) { p.naam = n; deel = "" }
      else if let l = regel.waarde(na: ["Melo leert je kennen: ", "Melo gets to know you: ", "Melo lernt dich kennen: "]) { p.leert = !["uit", "off", "aus"].contains(l.lowercased()); deel = "" }
      else if ["Over jou:", "About you:", "Über dich:"].contains(regel) { deel = "over" }
      else if ["Wat Melo onthoudt:", "What Melo remembers:", "Was Melo sich merkt:"].contains(regel) { deel = "feiten" }
      else if ["Eerder (vervangen):", "Earlier (replaced):", "Früher (ersetzt):"].contains(regel) { deel = "eerder" }
      else if deel == "eerder", regel.hasPrefix("- ") { p.eerder.append(OverJouBron.feit(regel.dropFirst(2), dag: dag)) }
      else if deel == "eerder", regel.hasPrefix("    → "), !p.eerder.isEmpty {
        // "    → 2026-06-01 [rechtgezet] | Ik drink liever thee."
        let stuk = regel.dropFirst(6).components(separatedBy: " | ")
        guard stuk.count >= 2 else { continue }
        var kop = stuk[0]
        if let open = kop.firstIndex(of: "["), kop.hasSuffix("]") {
          p.eerder[p.eerder.count - 1].reden = Vervangen.Reden(rawValue: String(kop[kop.index(after: open)..<kop.index(before: kop.endIndex)]))
          kop = String(kop[..<open]).trimmingCharacters(in: .whitespaces)
        }
        p.eerder[p.eerder.count - 1].vervangenOp = dag.date(from: kop)
        p.eerder[p.eerder.count - 1].vervangenDoor = stuk.dropFirst().joined(separator: " | ")
      }
      else if deel == "over", regel.hasPrefix("  ") { overJou.append(String(regel.dropFirst(2))) }
      else if deel == "feiten", regel.hasPrefix("- ") { p.feiten.append(OverJouBron.feit(regel.dropFirst(2), dag: dag)) }
    }
    while overJou.last?.isEmpty == true { overJou.removeLast() }
    p.overJou = overJou.joined(separator: "\n")
    return p
  }

  // MARK: leren (na elk bericht, op de achtergrond)

  /// Kijkt na een bericht of er iets blijvends over jou in stond, en onthoudt dat letterlijk. "Onthoud dat ik…" altijd;
  /// verder alleen zinnen over jezelf die geen vraag zijn, als de AI ze blijvend vindt. Niet bij woorden over niet meer
  /// willen leven of alarmsignalen: dat is een moment, geen feit om te bewaren.
  /// `bericht` is alleen wat de gebruiker zelf typte (OverJouBron.watLeren), nooit tekst uit een foto of document.
  func leer(van bericht: String, beoordeel: @escaping (String) async -> Bool,
            gelijkenis: @escaping (String, [String]) async -> [Float]? = Geheugen.gelijkenisMetGemma) async {
    guard profiel.leert, !MeloRegels.zorgNodig(bericht), !MeloRegels.treft(MeloRegels.alarm, bericht) else { return }
    // Een regel voor Melo ("Plan niets na 22:00") staat in Jouw regels, niet ook nog als feit in Over jou.
    if JouwRegels.herken(bericht) != nil { return }
    if let o = Self.opdrachtFeit(bericht) {
      let f = OverJouVragen.woordvolgorde(o)
      onthoud(f, bron: .zelf, ookVervangen: await ookVervangen(door: f, gelijkenis: gelijkenis)); return
    }
    // "Ik eet weer vlees" na "Ik eet geen vlees" lijkt bekend (zelfde woorden), maar vervangt: dan toch beoordelen.
    for zin in Self.overJezelf(bericht) where (8...Self.maxFeit).contains(zin.count) && Self.blijvend(zin)
      && (!Self.bekend(zin, in: profiel) || !Self.vervangen(door: zin, in: profiel.feiten).isEmpty) {
      if await beoordeel(zin) {
        let f = zin.last.map { ".!?".contains($0) ? zin : zin + "." } ?? zin
        onthoud(f, bron: .gesprek, ookVervangen: await ookVervangen(door: f, gelijkenis: gelijkenis))
      }
    }
    await voegSamen()
  }

  /// Met de AI van Apple: is dit een blijvend feit over de schrijver? Met Melo Cloud of je eigen AI beoordeelt dat model
  /// (Klusroute, 2 dec); lukt het niet, dan niet onthouden.
  static func beoordeelMetApple(_ zin: String) async -> Bool {
    if let lijn = Klusroute.lijn {
      return (try? await lijn(beoordeelInstructies, "Sentence: \"\(zin)\"")).map(Klusroute.ja) ?? false
    }
    let s = LanguageModelSession(instructions: beoordeelInstructies)
    let r = try? await s.respond(to: "Sentence: \"\(zin)\"", options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 3))
    return r?.content.uppercased().hasPrefix("YES") ?? false
  }
  nonisolated static let beoordeelInstructies = """
    Decide if a sentence is a lasting fact about the person who wrote it, still true in a few weeks: their name, important \
    people in their life, work or study, where or with whom they live, a lasting health condition, a goal, or how they \
    like to be helped. Not a mood, a feeling right now, a one-time event, a question or general knowledge. Answer only YES or NO.
    """

  /// Achtergrond uit Over jou die bij dit bericht past (gaat onzichtbaar mee naar de AI), of nil.
  func achtergrond(voor bericht: String) -> String? { herlaadAlsNodig(); return Self.achtergrond(voor: bericht, profiel) }

  // MARK: regels, overgenomen van Melo voor Mac (Geheugen.swift)

  nonisolated static let eenmaligRe: [(String, NSRegularExpression)] = [
    // Alleen waar je woont, niet met wie: "Ik woon samen met Noor" vervangt "Ik woon in Breda" niet (doorlichting 22 okt).
    ("woont", "^(ik woon|we wonen|wij wonen)(?! samen)( \\S+){0,3}? (in|op|te|aan)(?!\\p{L})|^(i|we)( \\S+)? live(?! with)( \\S+){0,2}? (in|at)(?!\\p{L})|^(ich wohne|wir wohnen)(?! zusammen)( \\S+){0,3}? (in|am|an)(?!\\p{L})"), ("werk", "^(ik werk (als|bij)|ik ben (een )?(?!(zwaar|klaar|raar|ziek|moe)(?!\\p{L}))\\p{Ll}*(ster|aar|eur|ist|kundige|docent|arts|student|ondernemer|kok|agent|juf|meester)(?!\\p{L})|i work (as|at|for)|i'?m an? \\p{Ll}+(er|or|ist|ian|nurse|doctor)|ich arbeite (als|bei|in)|ich bin (von beruf )?(\\p{L}*(lehrer|pfleger|ingenieur|verkäufer|erzieher|programmierer|entwickler|designer|unternehmer|rentner|berater|polizist|student)(in)?|arzt|ärztin|koch|köchin|anwalt|anwältin|hausfrau|hausmann|selbstständig|selbständig)(?!\\p{L}))"),
    ("naam", "^(ik heet|mijn naam is|my name is|i'?m called|noem me|call me|ich heiße|ich heisse|mein name ist|nenn mich)(?!\\p{L})"), ("leeftijd", "^(ik ben|i'?m|i am|ich bin) \\d{1,3}( jaar| years| jahre)?(?!\\p{L})"),
  ].map { ($0.0, try! NSRegularExpression(pattern: $0.1, options: [.caseInsensitive])) }
  nonisolated static func eenmalig(_ t: String) -> String? {
    eenmaligRe.first { $0.1.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }?.0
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
             "A message sometimes has background in brackets about the user, from About you. Use it only when it fits the question, and don't say you 'know' or 'remembered' something. Your rules still apply, including 'short' and 'listen first'.",
             "Unter einer Nachricht steht manchmal in Klammern Hintergrund über den Nutzer, aus Über dich. Nutze ihn nur, wenn er zur Frage passt, und sag nicht, dass du etwas 'weißt' oder dir 'gemerkt' hast. Deine Regeln gelten weiter, auch 'kurz' und 'erst zuhören'.")
  }

  /// Over jou in losse zinnen, plus de onthouden feiten.
  nonisolated static func stukjes(_ p: Profiel) -> [String] {
    let n = p.naam.trimmingCharacters(in: .whitespacesAndNewlines)
    let naamZin = n.isEmpty ? [] : [L("Ik heet \(n).", "My name is \(n).", "Ich heiße \(n).")]
    let zinnen = naamZin + p.overJou.split(whereSeparator: { ".!?\n".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count > 2 }
    return zinnen + p.feiten.map(\.tekst)
  }
  nonisolated static let naam = try! NSRegularExpression(pattern: "(?<!\\p{L})(ik heet|ik ben \\p{Lu}|mijn naam|my name|i'm \\p{Lu}|i am \\p{Lu}|call me|noem me|ich heiße|ich heisse|mein name|nenn mich)", options: [])
  /// Een vraag over jezelf of over het geheugen: dan alles, tot budgetAlles. 2 dec (de maker op de Mac: "hoe wil ik dingen? kijk uit je
  /// geheugen" gaf "ik heb geen geheugen"): ook geheugen, voorkeuren, "hoe wil ik", "wat vind ik". Gelijk met de Mac (Geheugen.swift).
  nonisolated static let overMij = try! NSRegularExpression(pattern: "wie ben ik|wat weet je (nog )?(over|van) (mij|me)|ken je (me|mij)|weet je (nog )?wie|geheugen|wat (heb je|weet je) (onthouden|opgeslagen)|wat onthoud je|hoe wil ik|wat wil ik|wat vind ik|wat zijn mijn|mijn voorkeur|over mij|who am i|what do you know about me|do you remember me|your memory|my memory|from memory|what do i (like|want|prefer)|how do i (like|want)|my preferences|about me|wer bin ich|was weißt du (noch )?(über|von) mir|kennst du mich|weißt du (noch,? )?wer|gedächtnis|meine vorlieben", options: [.caseInsensitive])
  /// "Zo wil je het" (GeheugenGroep.zo): gaat bij elke vraag mee. Bij een vraag over jezelf: het hele geheugen, tot 8000 tekens;
  /// anders het gewone budget (2 dec: "zo weinig mogelijk kost").
  nonisolated static func isVoorkeur(_ s: String) -> Bool { GeheugenGroep.van(s) == .zo }
  nonisolated static let budgetAlles = 8000
  /// Woorden die samen horen zonder op elkaar te lijken (eten ↔ diabetes, sporten ↔ knie).
  nonisolated static let groepen: [Set<String>] = [
    ["eten", "eet", "recept", "koken", "maaltijd", "snack", "ontbijt", "lunch", "diner", "avondeten", "food", "eat", "recipe", "meal", "cook",
     "diabetes", "allergie", "allergisch", "vegetarisch", "veganist", "vegan", "glutenvrij", "lactose", "dieet", "halal", "coeliakie", "diet", "vegetarian", "allergic",
     "essen", "rezept", "kochen", "mahlzeit", "frühstück", "mittagessen", "abendessen", "glutenfrei", "laktose", "zöliakie", "veganer", "vegetarier"],
    ["sport", "sporten", "workout", "trainen", "training", "hardlopen", "fitness", "rennen", "exercise", "run", "running", "gym",
     "knie", "rug", "blessure", "astma", "hart", "zwanger", "knee", "back", "injury", "asthma", "heart", "pregnant",
     "trainieren", "laufen", "joggen", "rücken", "verletzung", "herz", "schwanger"],
    ["slapen", "slaap", "moe", "sleep", "tired", "nachtdienst", "nachtdiensten", "dienst", "diensten", "shift", "shifts",
     "schlafen", "schlaf", "müde", "nachtschicht", "nachtschichten", "schicht", "schichten"],
  ]
  /// Past dit stukje bij het bericht? Gedeelde woorden (ook "dienst" ↔ "nachtdiensten"), een groep, of je naam.
  /// Een gevoelig stukje (gezondheid, relatie, geld, geloof, justitie) alleen als het bericht over dat onderwerp gaat, of via
  /// een groep ("Ik heb diabetes" bij "Wat eet ik vanavond?"). Een gedeelde naam is niet genoeg: "Noor is depressief" hoort
  /// niet bij "Wat geef ik Noor voor haar verjaardag?" (22 okt).
  nonisolated static func past(_ stuk: String, bij bericht: String, gevoelig: Gevoelig?) -> Bool {
    if let g = gevoelig {
      return Gevoelig.onderwerpen(bericht).contains(g) || groepen.contains { !$0.isDisjoint(with: woorden(stuk)) && !$0.isDisjoint(with: woorden(bericht)) }
    }
    if naam.firstMatch(in: stuk, range: NSRange(stuk.startIndex..., in: stuk)) != nil { return true }
    let b = woorden(bericht).filter { $0.count >= 4 }, f = woorden(stuk).filter { $0.count >= 4 }
    if f.contains(where: { w in b.contains { $0 == w || ($0.count >= 5 && w.contains($0)) || (w.count >= 5 && $0.contains(w)) } }) { return true }
    return groepen.contains { g in !g.isDisjoint(with: woorden(stuk)) && !g.isDisjoint(with: woorden(bericht)) }
  }
  /// Zoveel stukjes als in het budget passen, in deze volgorde: je naam, Over jou, dan de feiten op rang (Vervangen.rang:
  /// wat je zelf liet onthouden en wat je net zei eerst; feiten uit een oud gesprek zakken weg). Gelijke rang: nieuwste eerst.
  nonisolated static func binnenBudget(_ p: Profiel, _ kies: (String) -> Bool, tekens: Int = budget, nu: Date = Date()) -> [String] {
    let zinnen = stukjes(Profiel(naam: p.naam, overJou: p.overJou)).filter(kies)
    // Wat vervaagd is (kortlevend en al maanden oud, Vervangen.vervaagd) gaat niet meer mee; het staat nog wel in de lijst.
    let feiten = opRang(p.feiten, nu: nu).filter { rang($0, nu: nu) >= Vervangen.vervaagd }.map(\.tekst).filter(kies)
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
    Vervangen.rang(datum: f.datum, bron: f.bron?.rawValue, soort: eenmalig(f.tekst), kort: Ophalen.kortlevend(f.tekst), nu: nu)
  }
  nonisolated static func opRang(_ feiten: [Feit], nu: Date = Date()) -> [Feit] {
    feiten.enumerated().map { ($0.offset, $0.element, rang($0.element, nu: nu)) }
      .sorted { $0.2 != $1.2 ? $0.2 > $1.2 : $0.0 > $1.0 }.map(\.1)
  }
  /// Bedt het bericht (en feiten die nog geen vector hebben) in met EmbeddingGemma, zodat `achtergrond` ook op betekenis
  /// kan kiezen (Ophalen.cosinus). Alleen als de herkenner al geladen is; anders kiest `achtergrond` op woorden.
  nonisolated static func bereidVoor(_ bericht: String, _ p: Profiel) async {
    guard !p.feiten.isEmpty else { return }
    let nodig = Ophalen.zonderVector(bericht, p.feiten.map(\.tekst))
    guard !nodig.isEmpty, let c = await MainActor.run(body: { Hulpmodel.herkenner.staat == .klaar ? Hulpmodel.herkenner.inbedder : nil }) else { return }
    Ophalen.bewaar(nodig, await Herkenner.inbed(nodig, c))
  }
  /// Delen stuk en bericht een vaste woordgroep (eten ↔ diabetes)?
  nonisolated static func inGroep(_ stuk: String, _ bericht: String) -> Bool {
    groepen.contains { !$0.isDisjoint(with: woorden(stuk)) && !$0.isDisjoint(with: woorden(bericht)) }
  }
  nonisolated static func achtergrond(voor bericht: String, _ p: Profiel) -> String? {
    guard !stukjes(p).isEmpty else { return nil }
    let r = NSRange(bericht.startIndex..., in: bericht)
    let alles = overMij.firstMatch(in: bericht, range: r) != nil
    // Het label zoals het bij het feit staat; een zin uit je eigen woorden in Over jou krijgt het label dat hij nu zou krijgen.
    let labels = Dictionary(p.feiten.map { ($0.tekst, $0.gevoelig) }, uniquingKeysWith: { a, _ in a })
    // Feiten (14 nov, idee uit MemLite): BM25 op stammen + de vaste groepen + EmbeddingGemma als bereidVoor het bericht al
    // inbedde, samengevoegd met RRF (Ophalen.swift). Niets duidelijk = niets mee. Gemeten op de Mac: 46/61 passende feiten
    // en 15 valse, tegen 38/61 en 75 met alleen gedeelde woorden (toets-ophalen-meting). Je naam en Over jou gaan zoals altijd.
    let teksten = p.feiten.map(\.tekst), feitTekst = Set(teksten)
    let gekozen = Set(Ophalen.kies(bericht, teksten, cos: Ophalen.cosinus(bericht, teksten), groep: { inGroep($0, bericht) }).map { teksten[$0] })
    let welk: (String) -> Bool = { s in
      if alles { return true }
      let g = labels[s] ?? Gevoelig.van(s)
      if g == nil, isVoorkeur(s) { return true }   // 2 dec: hoe je het wilt, altijd
      guard feitTekst.contains(s), g != nil || naam.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) == nil else { return past(s, bij: bericht, gevoelig: g) }
      return g != nil ? past(s, bij: bericht, gevoelig: g) : gekozen.contains(s)
    }
    let kies = binnenBudget(p, welk, tekens: alles ? budgetAlles : budget)
    guard !kies.isEmpty else { return nil }
    return L("(Achtergrond van de gebruiker zelf: ", "(Background from the user: ", "(Hintergrund vom Nutzer selbst: ") + kies.joined(separator: " · ") + ")"
  }

  /// Een bui of iets van vandaag is geen feit over iemand; een "Ze…"-zin zonder wie "ze" is evenmin.
  nonisolated static let tijdelijk = try! NSRegularExpression(pattern: "(?<!\\p{L})(vandaag|gisteren|morgen|vanavond|vannacht|vanochtend|vanmiddag|deze week|op dit moment|nu even|today|yesterday|tomorrow|tonight|this week|right now|er weer|weer terug|ben terug|i'm back|i am back|here again|heute|gestern|morgen|heute abend|heute nacht|heute morgen|diese woche|gerade|im moment|bin wieder da)(?!\\p{L})|^(ze|zij|hij|het|die|dat|she|he|it|they|this|that|sie|er|es|das)\\s", options: [.caseInsensitive])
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
  nonisolated static let opdracht = try! NSRegularExpression(pattern: "^\\s*(onthoud|remember|merk dir|merke dir)( (alsjeblieft|please|bitte))?( (dat|that|dass))?[\\s:,]+(.+)$", options: [.caseInsensitive])
  /// Begint al als een gewone zin over jezelf ("Ik krijg…", "I prefer…", "Mijn zus heet…")? Dan hoeft de AI niets te herschrijven.
  nonisolated static func natuurlijk(_ f: String) -> Bool {
    let w = f.split(separator: " ").map { $0.lowercased() }
    guard w.count >= 3 else { return false }
    if ["ik", "we", "wij", "i", "ich", "wir"].contains(w[0]) { return true }
    // "Mijn zus heet Lot." wel; "Mijn zus Lot heet." (bijzin) niet: het werkwoord staat dan achteraan.
    return ["mijn", "my", "mein", "meine"].contains(w[0]) && !["heet", "is", "woont", "werkt", "heeft", "heißt", "ist", "wohnt", "arbeitet", "hat"].contains(String(w.last!.dropLast()))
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
      if w.count >= 3, ["ik", "we", "wij", "ich", "wir"].contains(w[0].lowercased()) { w.insert(w.removeLast(), at: 1); f = w.joined(separator: " ") + "." }
    }
    return f
  }

  /// Alleen zinnen die iets over jezelf zeggen ("Ik ben…", "Ik heb…", "Mijn dochter heet…", "I work as…") mogen een voorstel
  /// geven. Vragen (ook over Melo), verzoeken en praatjes niet: "Onthouden? Hoe goed ben je vergeleken met het beste model van
  /// chatgpt?" (16 okt). In "Mijn dochter is 6, wat kan ik met haar doen?" telt alleen de eerste zin.
  nonisolated static let vraagBegin = try! NSRegularExpression(pattern: "^(hoe|wat|waarom|wanneer|waar|wie|welke?|hoeveel|kun|kan|kunnen|mag|moet|zou|zal|wil|ben|heb|is|zijn|weet|ken|denk|vind|klopt|how|what|why|when|where|who|which|can|could|should|would|will|do|does|did|is|are|am|was|have|has|wie|was|warum|wann|wo|wer|welche[rsnm]?|wieviel|wie viel|kannst|kann|könnte|soll|sollte|würde|wird|bist|hast|ist|sind|weißt|kennst|glaubst|findest|stimmt)(?!\\p{L})", options: [.caseInsensitive])
  nonisolated static let overMijzelf = try! NSRegularExpression(pattern: "(?<!\\p{L})(ik|i|i'm|i’m|we|wij|ich|wir)(?!\\p{L})|^(mijn|my|onze|ons|our|mein|meine|unser|unsere)(?!\\p{L})", options: [.caseInsensitive])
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
}

private extension String {
  func waarde(na voorvoegsels: [String]) -> String? {
    for v in voorvoegsels where hasPrefix(v) { return String(dropFirst(v.count)) }
    return nil
  }
}

// MARK: het scherm

/// Over jou op de iPhone (3 nov, derde ontwerp; "die over jou op de telefoon moet een betere design krijgen en
/// layout"). Zoals Instellingen (Instellingen.swift) en de ChatGPT-stijl van 29 okt: wit, een grote kop met één grijze regel,
/// je naam en je eigen woorden in grijze velden, daaronder rijen met dunne lijnen. Wat Melo onthoudt staat dicht achter één
/// rij (memory melo-schermen-kaal), overnemen uit een andere AI ook. Geen gezicht, geen tekens in rondjes, geen kopjes.
/// Wissen: veeg een feit naar links of tik Vergeet alles, bevestigen met Face ID.
struct OverJouScherm: View {
  /// Datums in de taal van Melo ("2 minuten geleden", "vor 2 Minuten").
  static let taal = MeloTaal.toestel.locale

  enum Pagina: Hashable { case feiten, overnemen, bestand }

  @ObservedObject var geheugen = Geheugen.gedeeld
  @Environment(\.dismiss) private var dismiss
  @State private var naam = ""
  @State private var tekst = ""
  @State private var pad: [Pagina] = []
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei
  /// Waar je was toen Over jou op slot ging (bv. midden in overnemen, terwijl je in je andere AI kopieert): na Face ID terug.
  @State private var terug: [Pagina] = []
  @State private var vraagWis = false
  @FocusState private var schrijft: Bool
  /// Ontgrendeld met Face ID, Touch ID of de code. Elke keer dat Over jou opent begint hij op slot.
  @State private var open = false
  @Environment(\.scenePhase) private var fase

  var body: some View {
    NavigationStack(path: $pad) {
      Group {
        if open { inhoud } else { slot }
      }
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { schrijft = false; dismiss() }.fontWeight(.semibold) }
      }
      .navigationDestination(for: Pagina.self) { p in
        switch p {
        case .feiten: FeitenScherm().groeitUit(p, in: groei)
        case .overnemen: OvernemenScherm().groeitUit(p, in: groei)
        case .bestand: Bestand(tekst: geheugen.alsTekst).groeitUit(p, in: groei)
        }
      }
    }
    // Meteen Face ID vragen; lukt het niet, dan blijft het slotscherm met een knop om het opnieuw te proberen.
    .task {
#if DEBUG
      if Proef.args.contains("-blijfOpSlot") { return }   // proef: screenshot van het slotscherm
#endif
      await ontgrendel()
    }
    // Naar de achtergrond: weer op slot (niet bij .inactive: dat is ook het moment dat Face ID zelf in beeld komt).
    .onChange(of: fase) { _, f in if f == .background { schrijft = false; open = false; if !pad.isEmpty { terug = pad }; pad = [] } }
    .onAppear {
      geheugen.herlaadAlsNodig()
      naam = geheugen.profiel.naam; tekst = geheugen.profiel.overJou
    }
    // Bij elke toets bewaren (klein bestand): zo staat over-jou.txt altijd bij.
    .onChange(of: naam) { if naam != geheugen.profiel.naam { geheugen.zetNaam(naam) } }
    .onChange(of: tekst) { if tekst != geheugen.profiel.overJou { geheugen.zetOverJou(tekst) } }
    // Na overnemen kan er een naam bij zijn gekomen.
    .onChange(of: geheugen.profiel.naam) { if naam != geheugen.profiel.naam { naam = geheugen.profiel.naam } }
    .confirmationDialog(L("Alles vergeten wat Melo over je weet?", "Forget everything Melo knows about you?", "Alles vergessen, was Melo über dich weiß?"), isPresented: $vraagWis, titleVisibility: .visible) {
      Button(L("Vergeet alles", "Forget everything", "Alles vergessen"), role: .destructive) {
        // Ook de mappen (Mappen.swift): een map kan heten naar iemand uit Over jou ("Noor").
        Task { if await geheugen.vergeetAlles() { naam = ""; tekst = ""; Bewaard.gedeeld.wisMappen() } }
      }
    } message: {
      Text(L("Alles wordt van deze iPhone gewist. Er is geen kopie.", "Everything is erased from this iPhone. There is no copy.", "Alles wird von diesem iPhone gelöscht. Es gibt keine Kopie."))
    }
  }

  private var inhoud: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        OverJouKop(titel: L("Over jou", "About you", "Über dich"), regel: L("Alleen op deze iPhone", "Only on this iPhone", "Nur auf diesem iPhone"))

        // Spacing (15 nov): een label 8 boven elk veld, de velden 16 uit elkaar, 32 onder de kop.
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          VStack(alignment: .leading, spacing: Ruimte.bij) {
            OverJouLabel(tekst: L("Je naam", "Your name", "Dein Name"))
              .accessibilityHidden(true)   // het veld zelf heeft dezelfde naam; anders leest VoiceOver hem twee keer
            TextField(L("Je naam", "Your name", "Dein Name"), text: $naam, prompt: Text(L("Je naam", "Your name", "Dein Name")))
              .focused($schrijft).textContentType(.givenName).submitLabel(.next)
              .modifier(GrijsVeld()).accessibilityIdentifier("naam")
          }
          VStack(alignment: .leading, spacing: Ruimte.bij) {
            OverJouLabel(tekst: L("Wat Melo over je moet weten", "What Melo should know about you", "Was Melo über dich wissen soll"))
              .accessibilityHidden(true)   // het veld zelf heeft dezelfde naam; anders leest VoiceOver hem twee keer
            TextField(L("Wat Melo over je moet weten", "What Melo should know about you", "Was Melo über dich wissen soll"), text: $tekst,
                      prompt: Text(L("Wat moet Melo over je weten?", "What should Melo know about you?", "Was soll Melo über dich wissen?")), axis: .vertical)
              .lineLimit(4...8).focused($schrijft)
              .modifier(GrijsVeld()).accessibilityIdentifier("overJouTekst")
          }
        }
        .padding(.top, Ruimte.sectie)

        OverJouLabel(tekst: L("Geheugen", "Memory", "Gedächtnis"))
          .accessibilityAddTraits(.isHeader)
          .padding(.top, Ruimte.sectie).padding(.bottom, Ruimte.bij)
        VStack(spacing: 0) {
          InstSchakelRij(titel: L("Melo leert je kennen", "Melo gets to know you", "Melo lernt dich kennen"),
                         aan: Binding(get: { geheugen.profiel.leert }, set: { geheugen.zetLeert($0) }))
          // Wat Melo vanzelf onthoudt: dicht, één rij met het aantal (alleen als er iets is).
          if !geheugen.profiel.feiten.isEmpty {
            rij(.feiten, L("Wat Melo onthoudt", "What Melo remembers", "Was Melo sich merkt")) {
              Text("\(geheugen.profiel.feiten.count)").foregroundStyle(.secondary)
            }
            .accessibilityIdentifier("feiten")
          }
          rij(.overnemen, L("Haal op uit ChatGPT, Claude of Gemini", "Bring it over from ChatGPT, Claude or Gemini", "Aus ChatGPT, Claude oder Gemini holen")) { EmptyView() }
            .accessibilityIdentifier("overnemen")
          rij(.bestand, "over-jou.txt") {
            if let op = geheugen.bijgewerkt {
              Text(op.formatted(Date.RelativeFormatStyle(presentation: .named, locale: Self.taal))).foregroundStyle(.secondary)
            }
          }
          .accessibilityIdentifier("bestand")
          // Het privacybeleid moet ook in de app te vinden zijn (App Review 5.1.1(i)). Opent Safari; de app zelf praat met niemand.
          Link(destination: privacyBeleid) {
            InstRijInhoud(titel: L("Privacybeleid", "Privacy policy", "Datenschutzerklärung")) {
              Image(systemName: "arrow.up.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(Color(.tertiaryLabel))
            }
          }
          .buttonStyle(.plain).accessibilityIdentifier("privacybeleid")
          Divider()
        }
        .font(.system(size: meeschalend(15)))

        if !geheugen.leeg {
          Button(role: .destructive) { vraagWis = true } label: {
            Text(L("Vergeet alles", "Forget everything", "Alles vergessen")).font(.system(size: meeschalend(16))).foregroundStyle(.red)
              .frame(maxWidth: .infinity, minHeight: 44)
          }
          .padding(.top, Ruimte.los)
          .accessibilityIdentifier("vergeetAlles")
        }
      }
      .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij).padding(.bottom, Ruimte.los)
    }
    .scrollIndicators(.never)
    .scrollDismissesKeyboard(.interactively)
    .background(Color(.systemBackground))
#if DEBUG
    // Proef, voor screenshots: meteen naar wat Melo onthoudt of naar overnemen.
    .onAppear {
      if Proef.args.contains("-toonFeiten"), !geheugen.profiel.feiten.isEmpty { pad = [.feiten] }
      if Proef.args.contains("-toonOvernemen") { pad = [.overnemen] }
    }
#endif
  }

  /// Een rij die een eigen pagina opent: links de naam, rechts iets kleins en een pijltje, een dunne lijn eronder.
  private func rij<Rechts: View>(_ p: Pagina, _ titel: String, @ViewBuilder rechts: () -> Rechts) -> some View {
    let r = rechts()
    return VStack(spacing: 0) {
      Button { schrijft = false; pad.append(p) } label: {
        InstRijInhoud(titel: titel) {
          HStack(spacing: Ruimte.bij) {
            r
            Image(systemName: "chevron.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(Color(.tertiaryLabel))
          }
        }
      }
      .buttonStyle(.plain)
      .groeiBron(p, in: groei, hoek: 12)
      Divider()
    }
  }

  private func ontgrendel() async {
    guard !open else { return }
    if await Geheugen.ontgrendel(L("Om te zien wat Melo over je weet.", "To see what Melo knows about you.", "Um zu sehen, was Melo über dich weiß.")) {
      withAnimation(Beweging.groei) { open = true }
      if !terug.isEmpty { pad = terug; terug = [] }
    }
  }

  /// De knop op het slotscherm: Face ID, Touch ID, of (zonder biometrie) de code.
  private static let knop: (tekst: String, teken: String) = {
    let c = LAContext()
    _ = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    switch c.biometryType {
    case .faceID: return (L("Bekijk met Face ID", "View with Face ID", "Mit Face ID ansehen"), "faceid")
    case .touchID: return (L("Bekijk met Touch ID", "View with Touch ID", "Mit Touch ID ansehen"), "touchid")
    default: return (L("Ontgrendel", "Unlock", "Entsperren"), "lock.open.fill")
    }
  }()

  /// Op slot: de titel, één grijze regel en één zwarte knop in het midden. Niets van wat Melo weet staat in beeld (ook niet
  /// in de appwisselaar).
  private var slot: some View {
    VStack(spacing: Ruimte.bij) {
      Spacer()
      Image(systemName: "lock.fill").font(.system(size: meeschalend(26), weight: .medium)).foregroundStyle(.secondary)
        .padding(.bottom, Ruimte.bij).accessibilityHidden(true)
      Text(L("Over jou", "About you", "Über dich")).font(.system(size: meeschalend(30))).tracking(-0.4)
      Text(L("Alleen jij kunt dit zien", "Only you can see this", "Nur du kannst das sehen"))
        .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      Button { Task { await ontgrendel() } } label: {
        Label(Self.knop.tekst, systemImage: Self.knop.teken).modifier(ZwarteKnop())
      }
      .buttonStyle(.plain).padding(.top, Ruimte.groep)
      .accessibilityIdentifier("ontgrendel")
      Spacer(); Spacer()
    }
    .padding(.horizontal, Ruimte.sectie)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(.systemBackground))
  }

  /// "Uit een gesprek · 22 okt · gezondheid": waar een feit vandaan komt (feiten van vóór 22 okt: alleen de datum).
  nonisolated static func herkomst(_ f: Feit) -> String {
    let d = DateFormatter(); d.locale = MeloTaal.nu.locale; d.setLocalizedDateFormatFromTemplate("d MMM yyyy")
    return ([f.bron?.uitleg, d.string(from: f.datum), f.gevoelig.map { L("gevoelig: ", "sensitive: ", "sensibel: ") + $0.woord }].compactMap { $0 }).joined(separator: " · ")
  }

  /// Het feit zoals het er staat, met een hoofdletter en zonder punt (rustiger in een lijst).
  nonisolated static func kort(_ f: String) -> String {
    var s = f.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.hasSuffix(".") { s.removeLast() }
    return s.prefix(1).uppercased() + s.dropFirst()
  }
}

/// De kop van Over jou en zijn pagina's: groot, links, met één grijze regel eronder (zoals Instellingen).
struct OverJouKop: View {
  let titel: String
  var regel: String? = nil
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.tegen) {
      Text(titel).font(.system(size: meeschalend(30))).tracking(-0.4).accessibilityAddTraits(.isHeader)
      if let regel { Text(regel).font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Een klein grijs label boven een veld of een blok rijen in Over jou (spacing, 15 nov): 8 erboven het veld.
struct OverJouLabel: View {
  let tekst: String
  var body: some View {
    Text(tekst).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Een invoerveld zoals de balk van de chat: grijs, ronde hoeken, geen rand.
struct GrijsVeld: ViewModifier {
  func body(content: Content) -> some View {
    content.font(.system(size: meeschalend(16)))
      .padding(.horizontal, 16).padding(.vertical, 14)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
  }
}

/// De zwarte knop (wit in donker): één hoofdactie per scherm. Uit: grijs met grijze tekst, zoals de verstuurknop van de chat.
struct ZwarteKnop: ViewModifier {
  var breed = false
  var aan = true
  func body(content: Content) -> some View {
    content.font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(aan ? Color(.systemBackground) : Color(.tertiaryLabel))
      .padding(.horizontal, 26).frame(maxWidth: breed ? .infinity : nil).frame(height: 50)
      .background(Capsule().fill(aan ? Color.primary : Color(.systemGray5)))
  }
}

/// Wat Melo vanzelf onthoudt, nieuwste eerst, met bij elk feit waar het vandaan komt. Veeg naar links om te wissen.
private struct FeitenScherm: View {
  @ObservedObject var geheugen = Geheugen.gedeeld
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    List {
      OverJouKop(titel: L("Wat Melo onthoudt", "What Melo remembers", "Was Melo sich merkt"),
                 regel: L("Veeg naar links om te wissen", "Swipe left to erase", "Zum Löschen nach links wischen"))
        .listRowSeparator(.hidden).listRowInsets(EdgeInsets(top: Ruimte.bij, leading: Ruimte.groep, bottom: Ruimte.groep, trailing: Ruimte.groep))
      ForEach(Array(geheugen.profiel.feiten.reversed())) { f in
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(OverJouScherm.kort(f.tekst)).font(.system(size: meeschalend(16))).fixedSize(horizontal: false, vertical: true)
          Text(OverJouScherm.herkomst(f)).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).accessibilityIdentifier("herkomst")
        }
        .padding(.vertical, Ruimte.bij)
        .listRowInsets(EdgeInsets(top: Ruimte.bij, leading: Ruimte.groep, bottom: Ruimte.bij, trailing: Ruimte.groep))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
          Button { Task { _ = await geheugen.vergeet(f.id) } } label: { Label(L("Vergeet", "Forget", "Vergessen"), systemImage: "trash") }
            .tint(.red)
        }
        .accessibilityAction(named: L("Vergeet", "Forget", "Vergessen")) { Task { _ = await geheugen.vergeet(f.id) } }
      }
    }
    .listStyle(.plain)
    .scrollIndicators(.never)
    .navigationBarTitleDisplayMode(.inline)
    // Het laatste feit gewist: niets meer te zien, terug naar Over jou.
    .onChange(of: geheugen.profiel.feiten.isEmpty) { _, leeg in if leeg { dismiss() } }
  }
}

/// Het tekstbestand zelf, precies zoals het op de iPhone staat.
private struct Bestand: View {
  let tekst: String
  var body: some View {
    ScrollView {
      Text(tekst).font(.system(size: meeschalend(15), design: .monospaced)).textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading).padding(Ruimte.groep)
    }
    .navigationTitle("over-jou.txt").navigationBarTitleDisplayMode(.inline)
  }
}

/// Een teken in een zacht blauw rondje, zoals de iconen in Instellingen maar rustiger. Niet meer in Over jou (3 nov).
struct Teken: View {   // ook voor de zoekschakelaar (Zoeken.swift)
  let naam: String
  var body: some View {
    Image(systemName: naam).font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(MeloGezicht.blauw)
      .frame(width: 30, height: 30)
      .background(Circle().fill(MeloGezicht.blauw.opacity(0.12)))
      .accessibilityHidden(true)
  }
}

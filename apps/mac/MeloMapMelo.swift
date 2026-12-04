// De Melo-map in de app (11 nov 2026, stap 2b): wat Melo maakt komt erin, en tools voor Gemma om er te werken.
// De map zelf (indeling, namen, grens) staat in MeloMap.swift.
// - Bestanden die Melo maakt (Bestanden.swift), plaatjes (Plaatjes.swift), artefacten (brieven, lijstjes, opzetten:
//   Artefacten.swift) en wat jij Melo geeft (bijlagen) komen als kopie in het juiste vak.
// - Tools voor Gemma: maak_bestand en maak_map zonder vraag; wijzig_in_melo_map (hernoemen, verplaatsen, naar de Prullenbak)
//   alleen na "Doe het". Nooit buiten de Melo-map, en na tekst uit een bestand, mail of het web geen van deze tools (Gemma.swift).
import Foundation
import AppKit
import FoundationModels

enum MeloMapBewaar {
  /// Een bestand dat Melo maakte (tmp): een kopie in de Melo-map. Geeft het nieuwe pad, of nil.
  @discardableResult static func bestand(_ url: URL, titel: String? = nil) -> URL? { noteer(try? MeloMap.kopieer(url, titel: titel)) }
  @discardableResult static func plaatje(_ url: URL, onderwerp: String) -> URL? { noteer(try? MeloMap.kopieer(url, titel: onderwerp, vak: .plaatjes)) }
  /// Wat jij Melo gaf (een pdf, foto of scan): in Bewaard.
  @discardableResult static func gegeven(_ data: Data, naam: String) -> URL? {
    let n = naam.isEmpty ? "Bijlage" : naam
    // Geheime bestanden (28 nov, Geheimfilter): password.txt, .env, sleutels en herstelcodes krijgen geen kopie in Bewaard.
    if Geheimfilter.naam(n) { return nil }
    if data.count < 2_000_000, let t = String(data: data, encoding: .utf8), Geheimfilter.inhoud(t) { return nil }
    return try? MeloMap.bewaar(data, titel: (n as NSString).deletingPathExtension, extensie: (n as NSString).pathExtension.isEmpty ? "dat" : (n as NSString).pathExtension, vak: .bewaard)
  }
  /// Een antwoord dat een artefact is (brief, lijstje, opzet; Artefacten.soort): als notitie in Markdown.
  @discardableResult static func artefact(vraag: String, antwoord: String) -> URL? {
    guard let soort = Artefacten.soort(vraag: Herkenning.naarEngels(vraag), antwoord: antwoord) else { return nil }
    let titel = Artefacten.titel(korteTitel(vraag), soort: soort, tekst: antwoord)
    return noteer(try? MeloMap.bewaar(Data((antwoord.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").utf8), titel: titel, extensie: "md", vak: .notities))
  }

  // MARK: deze beurt

  /// Wat in deze beurt in de Melo-map kwam (Chat zet het terug op nil voor elke vraag): om een belofte na te kijken.
  nonisolated(unsafe) static var dezeBeurt: [URL] = []
  static func noteer(_ u: URL?) -> URL? { if let u { dezeBeurt.append(u) }; return u }

  /// "Maak een boodschappenlijst voor pannenkoeken en zet hem in mijn Melo-map" → "boodschappenlijst voor pannenkoeken".
  static func korteTitel(_ vraag: String) -> String {
    var t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    t = t.replacingOccurrences(of: #"(?i)\s*(,|en|and)?\s*(zet|bewaar|sla|save|put)\b.*$"#, with: "", options: .regularExpression)
    t = t.replacingOccurrences(of: #"(?i)^(kun je|kan je|wil je|can you|please)?\s*(maak|schrijf|geef|bedenk|make|write|create)\s+(me\s+)?(een|de|het|a|an|the)?\s*"#, with: "", options: .regularExpression)
    t = t.trimmingCharacters(in: CharacterSet(charactersIn: " ?.!"))
    return t.isEmpty ? vraag : t
  }

  /// Vraagt iemand Melo om iets te maken of te bewaren (geen zoekvraag in je mappen)?
  static let schrijfVraag = try! NSRegularExpression(pattern: #"^\s*(kun je |kan je |wil je |please )?(maak|schrijf|zet|bewaar|noteer|sla .{0,20} op|make|write|create|save|note)\b"#, options: [.caseInsensitive])
  static func isSchrijfVraag(_ v: String) -> Bool { schrijfVraag.firstMatch(in: v, range: NSRange(v.startIndex..., in: v)) != nil }

  /// "… en zet hem in mijn Melo-map", "bewaar dit": de app bewaart het antwoord zelf (Gemma koos de tool niet, toets 11 nov).
  static let bewaarVraag = try! NSRegularExpression(pattern: #"\b(zet|bewaar|sla)\b[^?]{0,40}\b(melo-map|in (mijn|de) map|op)\b|\bin mijn melo-map\b|\bsave (it|this)\b|\bmelo folder\b"#, options: [.caseInsensitive])
  static func wilBewaren(_ v: String) -> Bool { MeloMap.wortel != nil && bewaarVraag.firstMatch(in: v, range: NSRange(v.startIndex..., in: v)) != nil }
  static let bewaarAanwijzing = "(The app saves your answer in the user's Melo folder by itself. Write only the content the user asked for. Don't ask what kind of file, and don't say you can't save it.)"
  /// De app zocht al op het web (Melo.swift): nu alleen de hele inhoud schrijven.
  static let bewaarNaZoeken = "(The app already searched the web; the search results are above. Now write the full content the user asked for, using the results and what you know: for a recipe the ingredients with amounts and the steps. Start directly with the content. Don't mention the search or the results, don't offer to do more, and don't call zoek again. The app saves your answer in the user's Melo folder by itself.)"
  static func aanwijzing(gezocht: Bool) -> String { gezocht ? bewaarNaZoeken : bewaarAanwijzing }
  /// "Zoek op internet …", "look up …": de vraag wil iets van het web.
  static let zoekVraag = try! NSRegularExpression(pattern: #"\b(zoek|opzoeken|internet|search|look up|google)\b"#, options: [.caseInsensitive])
  static func vraagtZoeken(_ v: String) -> Bool { zoekVraag.firstMatch(in: v, range: NSRange(v.startIndex..., in: v)) != nil }
  /// "Zoek op internet een recept voor bananenbrood" → "recept voor bananenbrood" (de kaart laat hem eerst zien).
  static func zoekTerm(_ v: String) -> String {
    let t = v.replacingOccurrences(of: #"(?i)^\s*(kun je |kan je |wil je |please |can you )?(zoek|search|look up|google)\s*(even\s+)?(op (het )?(internet|web)|online|on the (internet|web))?\s*(naar|for)?\s*:?\s*(een|de|het|a|an|the)?\s*"#, with: "", options: .regularExpression)
      .trimmingCharacters(in: CharacterSet(charactersIn: " ?.!"))
    return Zoeken.kort(t.isEmpty ? v : t)
  }
  /// "Ik zoek nu naar een recept en zet het in je Melo-map." is een aankondiging, geen inhoud: die wordt geen notitie
  /// (toets-melomap-web 11 nov: Gemma zocht niet en de app bewaarde deze zin).
  static let aankondiging = try! NSRegularExpression(pattern: #"^\s*(ik (zoek|ga|maak|zet|schrijf|bewaar|heb de zoek)|i('ll| will| am going to| am)\s+(search|look|make|write|save|put|create)|i (searched|did the search))\b"#, options: [.caseInsensitive])
  /// "Zoek een recept voor bananenbrood en zet het daarna in mijn Melo-map" → "Zoek een recept voor bananenbrood".
  static func zonderBewaarDeel(_ vraag: String) -> String {
    let t = vraag.replacingOccurrences(of: #"(?i)\s*(,|\ben\b|\band\b)?\s*(daarna\s+|then\s+)?\b(zet|bewaar|sla|save|put)\b[^?]*\b(melo-map|melo folder|map|folder|op)\b.*$"#, with: "", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return t.count < 8 ? vraag : t
  }
  static func isAankondiging(_ a: String) -> Bool {
    a.count < 300 && aankondiging.firstMatch(in: a, range: NSRange(a.startIndex..., in: a)) != nil
  }
  /// Na het antwoord: als notitie bewaren (een tegenvraag niet). Geeft de zin voor onder het antwoord.
  static func bewaarAntwoord(vraag: String, antwoord: String) -> String? {
    let a = antwoord.trimmingCharacters(in: .whitespacesAndNewlines)
    guard dezeBeurt.isEmpty, a.count >= 20, !a.hasSuffix("?"), !isAankondiging(a), !a.hasPrefix(Plannen.nietGepland),
          let u = noteer(try? MeloMap.bewaar(Data((a + "\n").utf8), titel: korteTitel(vraag), extensie: "md", vak: .notities)) else { return nil }
    return L("Staat in je Melo-map: \(MeloMapTools.relatief(u)).", "Saved in your Melo folder: \(MeloMapTools.relatief(u)).")
  }

  /// "Zet dit als notitie: tandarts bellen, fiets ophalen": de app bewaart het zelf (zoals plannen), met een vaste zin.
  static let notitieVraag = try! NSRegularExpression(pattern: #"^\s*(zet|bewaar|noteer|schrijf|sla)\b[^:]{0,40}\bnotitie\b[^:]{0,20}:\s*([\s\S]+)$|^\s*(note|save)\b[^:]{0,30}:\s*([\s\S]+)$"#, options: [.caseInsensitive])
  static func notitie(_ vraag: String) -> String? {
    let r = NSRange(vraag.startIndex..., in: vraag)
    guard MeloMap.wortel != nil, let m = notitieVraag.firstMatch(in: vraag, range: r) else { return nil }
    let i = m.range(at: 2).location != NSNotFound ? 2 : 4
    guard let rr = Range(m.range(at: i), in: vraag) else { return nil }
    let inhoud = String(vraag[rr]).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !inhoud.isEmpty else { return nil }
    // Een opsomming met komma's wordt een lijstje.
    let delen = inhoud.contains("\n") ? [inhoud] : inhoud.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    let tekst = delen.count > 1 ? delen.map { "- " + $0 }.joined(separator: "\n") : inhoud
    let titel = String(delen.first?.prefix(40) ?? "Notitie")
    guard let u = noteer(try? MeloMap.bewaar(Data((tekst + "\n").utf8), titel: titel, extensie: "md", vak: .notities)) else { return nil }
    return L("Staat in je Melo-map: \(MeloMapTools.relatief(u)).", "Saved in your Melo folder: \(MeloMapTools.relatief(u)).")
  }

  /// Zegt het antwoord dat iets in de Melo-map of als notitie is gezet, terwijl er deze beurt niets bijkwam? Dan de eerlijke zin.
  static let belofte = try! NSRegularExpression(pattern: #"(heb|is|zijn)\b[^.\n]{0,60}\b(geplaatst|opgeslagen|bewaard|gezet|aangemaakt|toegevoegd)|(I've|I have)\b[^.\n]{0,60}\b(saved|added|created|put)"#, options: [.caseInsensitive])
  static func nagekeken(_ antwoord: String, onvertrouwd: Bool) -> String {
    guard dezeBeurt.isEmpty, belofte.firstMatch(in: antwoord, range: NSRange(antwoord.startIndex..., in: antwoord)) != nil,
          antwoord.range(of: #"(?i)melo-map|notitie|melo folder|\bnote\b"#, options: .regularExpression) != nil else { return antwoord }
    let eerlijk = onvertrouwd
      ? L("Ik heb niets in je Melo-map gezet: hier zat tekst uit een bestand in, en daarom schrijf ik nu niets. Vraag het me zo nog eens in je eigen woorden.",
          "I didn't put anything in your Melo folder: this contained text from a file, so I don't write anything now. Ask me again in your own words.")
      : L("Ik heb het nog niet in je Melo-map gezet.", "I haven't put it in your Melo folder yet.")
    // De zinnen met de belofte eruit (de rest van het antwoord blijft), de eerlijke zin erachter.
    let rest = antwoord.split(separator: "\n", omittingEmptySubsequences: false).map { regel -> String in
      String(regel).components(separatedBy: ". ").filter { z in belofte.firstMatch(in: z, range: NSRange(z.startIndex..., in: z)) == nil }.joined(separator: ". ")
    }.joined(separator: "\n")
    return rest.trimmingCharacters(in: .whitespacesAndNewlines) + "\n\n" + eerlijk
  }

  /// "Doe het" voor wijzig_in_melo_map: sinds 12 nov de goedkeuringskaart boven het invoerveld (Goedkeuring.swift), zonder
  /// kaart in beeld een venster met Annuleer als standaard.
  @MainActor static func zetVraag() {
    MeloMap.vraagToestemming = { zin, h in
      // De zinnen van MeloMap (hernoem, verplaats, verwijder, overschrijf); op de zin zelf, want een bestandsnaam kan alles bevatten.
      let soort: GoedkeuringSoort = zin.hasSuffix("Prullenbak?") || zin.hasSuffix("Trash?") ? .verwijder
        : zin.hasPrefix("Replace ") || zin.hasSuffix("door de nieuwe versie?") ? .overschrijf : .wijzig
      return await Goedkeuring.gedeeld.vraagMetTik(.init(
        soort: soort,
        waar: L("Alleen in je Melo-map. Verwijderen gaat naar de Prullenbak.", "Only in your Melo folder. Deleting moves it to the Trash."),
        wat: zin, handeling: h))
    }
  }
}

enum MeloMapTools {
  static let schrijf: Set<String> = ["maak_bestand", "maak_map", "wijzig_in_melo_map"]
  static let regel = "When the user asks you to make, save or write down a document, presentation, spreadsheet or note, call maak_bestand. It goes into the user's Melo folder. To rename, move or delete a file there, call wijzig_in_melo_map; the user confirms first."

  static func tools() -> [any Tool] {
    guard MeloMap.wortel != nil else { return [] }
    return [MaakBestandTool(), MaakMapTool(), WijzigInMeloMapTool()]
  }

  /// Een bestand in de Melo-map op (een deel van) de naam, het nieuwste eerst.
  static func zoek(_ naam: String) -> URL? {
    guard let w = MeloMap.wortel else { return nil }
    let gezocht = naam.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
    guard !gezocht.isEmpty else { return nil }
    let alles = (FileManager.default.enumerator(at: w, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])?.compactMap { $0 as? URL } ?? [])
      .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true && MeloMap.binnen($0) }
      .sorted { $0.lastPathComponent > $1.lastPathComponent }
    return alles.first { $0.lastPathComponent.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased().contains(gezocht) }
  }

  static func relatief(_ u: URL) -> String {
    guard let w = MeloMap.wortel?.standardizedFileURL.path else { return u.lastPathComponent }
    let p = u.standardizedFileURL.path
    return p.hasPrefix(w + "/") ? String(p.dropFirst(w.count + 1)) : u.lastPathComponent
  }
}

struct MaakBestandTool: Tool {
  let name = "maak_bestand"
  let description = "Makes a new file in the user's Melo folder: a document (Word), pdf, presentation (PowerPoint), spreadsheet (Excel) or note (Markdown). Never overwrites."
  @Generable struct Arguments {
    @Guide(description: "A short, readable title, like 'Brief aan de verhuurder'")
    var titel: String
    @Guide(description: "document, pdf, presentatie, spreadsheet or notitie")
    var soort: String
    @Guide(description: "The full content: for a presentation one heading per slide with points under it; for a spreadsheet rows with | between the columns")
    var inhoud: String
  }
  func call(arguments: Arguments) async throws -> String {
    let s: Bestanden.Soort
    switch arguments.soort.lowercased() {
    case "pdf": s = .pdf
    case "presentatie", "presentation", "dia's", "slides": s = .presentatie
    case "spreadsheet", "excel", "tabel": s = .excel
    case "notitie", "note", "markdown", "md": s = .markdown
    default: s = .word
    }
    do {
      let f = try Bestanden.maak(s, tekst: arguments.inhoud, titel: arguments.titel)
      let u = try MeloMap.kopieer(f.url, titel: arguments.titel)
      _ = MeloMapBewaar.noteer(u)
      return "Saved in the user's Melo folder as \(MeloMapTools.relatief(u)). Tell the user in one sentence where it is."
    } catch {
      return "Melo couldn't save this file. Tell the user it didn't work."
    }
  }
}

struct MaakMapTool: Tool {
  let name = "maak_map"
  let description = "Makes a folder inside one of the fixed parts of the user's Melo folder (documenten, presentaties, spreadsheets, notities, plaatjes, bewaard). One level deep."
  @Generable struct Arguments {
    @Guide(description: "The name of the new folder")
    var naam: String
    @Guide(description: "documenten, presentaties, spreadsheets, notities, plaatjes or bewaard")
    var in_vak: String
  }
  func call(arguments: Arguments) async throws -> String {
    let vak = MeloMap.Vak.allCases.first { $0.rawValue == arguments.in_vak.lowercased() || $0.naam(MeloMap.taal).lowercased() == arguments.in_vak.lowercased() } ?? .documenten
    guard let u = try? MeloMap.maakMap(arguments.naam, in: vak) else { return "That folder name isn't allowed. Melo only makes folders inside the Melo folder." }
    return "Made the folder \(MeloMapTools.relatief(u))."
  }
}

struct WijzigInMeloMapTool: Tool {
  let name = "wijzig_in_melo_map"
  let description = "Renames, moves or deletes (to the Trash) one file in the user's Melo folder. The user sees the change first and must click Do it. Never outside the Melo folder."
  @Generable struct Arguments {
    @Guide(description: "hernoem, verplaats or verwijder")
    var actie: String
    @Guide(description: "The file name (or part of it)")
    var bestand: String
    @Guide(description: "For hernoem: the new title. For verplaats: documenten, presentaties, spreadsheets, notities, plaatjes or bewaard. Otherwise empty")
    var naar: String
  }
  func call(arguments: Arguments) async throws -> String {
    guard let u = MeloMapTools.zoek(arguments.bestand) else { return "No file like that in the user's Melo folder. Melo can only change files there." }
    do {
      switch arguments.actie.lowercased() {
      case "hernoem", "rename":
        let n = try await MeloMap.hernoem(u, naar: arguments.naar)
        return "Renamed to \(MeloMapTools.relatief(n))."
      case "verplaats", "move":
        let vak = MeloMap.Vak.allCases.first { $0.rawValue == arguments.naar.lowercased() || $0.naam(MeloMap.taal).lowercased() == arguments.naar.lowercased() } ?? .documenten
        let n = try await MeloMap.verplaats(u, naar: vak)
        return "Moved to \(MeloMapTools.relatief(n))."
      case "verwijder", "delete":
        try await MeloMap.verwijder(u)
        return "Moved \(u.lastPathComponent) to the Trash."
      default: return "Unknown action. Use hernoem, verplaats or verwijder."
      }
    } catch is CancellationError {
      return "The user didn't confirm. Nothing changed. Say so in one sentence."
    } catch {
      return "That isn't possible: Melo only changes files inside the Melo folder."
    }
  }
}

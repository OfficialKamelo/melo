// Bestanden maken (31 okt 2026: "kan melo zelf documenten, pdf's, presentaties etc maken?", "gwn als iemand er om
// vraagt", "dit moet sws mee in 1.1 maar … meer documenten", "alles prive en alles moet goed zijn en werken in elke situatie"):
// van een antwoord een echt bestand, op de iPhone zelf, zonder dienst ergens anders.
// - pdf: A4 met titel, kopjes, alinea's, punten en tabellen (BestandenPdf.swift, CoreText)
// - presentatie: PowerPoint (.pptx, opent ook in Keynote) of dia's als pdf in 16:9
// - Word (.docx), Excel (.xlsx), csv, tekst (.txt) en markdown (.md) (BestandenOffice.swift: Office Open XML in een eigen zip)
// Alleen Foundation, CoreText en CoreGraphics: de toets draait op de Mac zonder simulator en opent elk bestand in Pages,
// Keynote en Numbers (sh toets-bestanden.sh). Bestanden staan in tmp van de app, met volledige bestandsbeveiliging; na een
// dag gaan ze weg, en Gegevens wissen gooit tmp leeg.
// "Maak er een pdf van" pakt het vorige antwoord, zonder het model; "maak een presentatie over …" eerst het antwoord, dan het
// bestand (App/Chat.swift). In Artefacten zit hetzelfde achter Deel (App/ArtefactenScherm.swift).
import Foundation

enum Bestanden {
  enum Soort: String, CaseIterable {
    case pdf, presentatie, diaPdf, word, excel, csv, tekst, markdown
    var ext: String {
      switch self {
      case .pdf, .diaPdf: "pdf"
      case .presentatie: "pptx"
      case .word: "docx"
      case .excel: "xlsx"
      case .csv: "csv"
      case .tekst: "txt"
      case .markdown: "md"
      }
    }
    var naam: String {
      switch self {
      case .pdf: "PDF"
      case .presentatie: "PowerPoint"
      case .diaPdf: L("Dia's als pdf", "Slides as PDF", "Folien als PDF")
      case .word: "Word"
      case .excel: "Excel"
      case .csv: "CSV"
      case .tekst: L("Tekst", "Text", "Text")
      case .markdown: "Markdown"
      }
    }
    var icoon: String {
      switch self {
      case .pdf: "doc.richtext"
      case .presentatie, .diaPdf: "rectangle.on.rectangle"
      case .word: "doc.text"
      case .excel, .csv: "tablecells"
      case .tekst, .markdown: "doc.plaintext"
      }
    }
  }

  /// Een gemaakt bestand: waar het staat en wat de kaart erover zegt.
  struct Gemaakt: Equatable {
    let url: URL
    let soort: Soort
    /// Pagina's, dia's of rijen; 0 als dat niet te zeggen is (Word, tekst).
    let aantal: Int
  }

  /// Een stuk tekst zoals Melo het schreef. In kop, alinea en punt kan **vet** blijven staan (delen(_:)).
  enum Blok: Equatable { case kop(String), alinea(String), punt(String), tabel([[String]]) }
  struct Dia: Equatable { var titel: String; var punten: [String] }

  // MARK: herkennen

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// "als pdf", "as a PDF", "en PDF", "in Excel": het formaat zonder werkwoord.
  static func als(_ formaat: String) -> NSRegularExpression {
    rx(#"(?<!\p{L})(als|as|in|naar|to|into|zu|en|em|på|som|olarak|thành)\s+(een\s+|a\s+|an\s+|ein\s+|eine\s+|un\s+|une\s+|uno\s+|una\s+|um\s+|uma\s+|en\s+|ett\s+|et\s+)?("# + formaat + #")(?!\p{L})"#)
  }
  static let pdfWoord = rx(#"(?<![A-Za-z\d])pdf(?![A-Za-z\d])"#)
  static let wordWoord = rx(#"(?<!\p{L})(docx|word-?(bestand|document|doc|file|datei|dokument|fil)|ms[- ]?word|microsoft word|pages)(?!\p{L})"#)
  static let wordAls = als("word|docx")
  static let excelWoord = rx(#"(?<!\p{L})(excel|xlsx|spreadsheet|rekenblad|werkblad|tableur|feuille de calcul|hoja de c[aá]lculo|foglio di calcolo|foglio excel|planilha|regneark|kalkylark|tabellenkalkulation|numbers)(?!\p{L})"#)
  static let csvWoord = rx(#"(?<!\p{L})csv(?!\p{L})"#)
  static let tekstWoord = rx(#"(?<!\p{L})(tekstbestand|txt|text ?file|textdatei|fichier texte|archivo de texto|file di testo|arquivo de texto|tekstfil|textfil)(?!\p{L})"#)
  static let markdownWoord = rx(#"(?<!\p{L})(markdown|\.md)(?!\p{L})"#)
  static let pptWoord = rx(#"(?<!\p{L})(powerpoint|pptx?|keynote)(?!\p{L})"#)
  /// "Maak er een pdf van": het vorige antwoord, niet iets nieuws.
  static let vorige = rx(#"(?<!\p{L})(er|ervan|daarvan|daar|dit|deze|dat|het|it|this|that|these|those|daraus|davon|das|dies|es|en|le|la|ça|cela|ceci|lo|esto|eso|esta|questo|quello|isso|isto|det|den|dette|bunu|onu)(?!\p{L})|これ|それ|这个|那个|这|이것|그것|cái này"#)
  /// Iets nieuws: een onderwerp of iets om te schrijven.
  static let nieuw = rx(#"(?<!\p{L})(over|about|über|sur|sobre|acerca|riguardo|hakkında|về|schrijf|write|schreib|écris|escribe|scrivi|escreva|skriv|brief|letter|mail|lijst|list|liste|lista|cv|sollicitatie|verslag|report|bericht|uitgaven|budget|rooster|planning|schedule|schema|tabel|table|tabelle|tableau|tabla|tabella|tabela|samenvat\p{L}*|samen|summar\p{L}*|zusammenfass\p{L}*|résum\p{L}*|resum\p{L}*|vertaal\p{L}*|translat\p{L}*|übersetz\p{L}*|tradu\p{L}*|korter|shorter|kürzer|langer|longer|formeler|formal\p{L}*|herschrijf|rewrite|umschreib\p{L}*|engels|english|englisch|duits|german|deutsch|frans|french|französisch)(?!\p{L})|について|关于|대해"#)

  /// Iets in je agenda of herinneringen zetten is geen bestand, ook als er "presentatie" in staat ("zet in mijn agenda dat ik
  /// dinsdag een presentatie moet geven", 23 nov: Melo maakte Presentatie.pptx).
  static let inAgenda = rx(#"(?<!\p{L})(in (mijn |de |je )?(agenda|kalender|herinneringen)|herinner me|in (my |the )?(calendar|reminders)|remind me|in (meinen |den )?(kalender|erinnerungen)|erinnere mich|dans (mon |l')?(agenda|calendrier)|en (mi |el )?(calendario|agenda)|nel (mio )?calendario)(?!\p{L})"#)

  /// Wil je een bestand? Dan welk soort, en of het om het vorige antwoord gaat.
  static func vraag(_ t: String) -> (soort: Soort, vanVorige: Bool)? {
    guard !treft(Schrijfstijl.vraagwoord, t), !treft(Schrijfstijl.hulp, t), !treft(inAgenda, t) else { return nil }
    let maken = treft(Schrijfstijl.maken, t)
    let soort: Soort
    if treft(csvWoord, t), maken || treft(als("csv"), t) { soort = .csv }
    else if treft(excelWoord, t), maken || treft(als("excel|xlsx|numbers"), t) { soort = .excel }
    else if treft(wordWoord, t) && maken || treft(wordAls, t) { soort = .word }
    else if treft(markdownWoord, t), maken || treft(als("markdown"), t) { soort = .markdown }
    else if treft(tekstWoord, t), maken || treft(als("tekstbestand|txt|text ?file"), t) { soort = .tekst }
    else if Schrijfstijl.wilPresentatie(t) || treft(pptWoord, t) && maken { soort = treft(pdfWoord, t) && !treft(pptWoord, t) ? .diaPdf : .presentatie }
    else if treft(pdfWoord, t), maken || treft(als("pdf"), t) { soort = .pdf }
    else { return nil }
    let vanVorige = !treft(nieuw, t) && (treft(vorige, t) || t.count < 30)
    return (soort, vanVorige)
  }

  /// Een antwoord waar geen bestand van komt: een tegenvraag, of een vaste zin omdat het niet lukte.
  @MainActor static func bruikbaar(_ a: String) -> Bool {
    let t = a.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty || [MeloRegels.geenAntwoord, MeloRegels.mislukt, MeloRegels.zorg].contains(t) { return false }
    // "Waarover wil je de presentatie hebben?": een korte vraag terug, geen inhoud.
    return !(t.count < 200 && t.hasSuffix("?"))
  }

  // MARK: tekst lezen

  static let diaKop = rx(#"^\W*(dia|slide|folie|diapositiv[ae]|diapositive|lysbilde|bild)\s*\d+\s*[:.\-–]?\s*"#)
  static let puntTeken = rx(#"^\s*(•|-|\*|☐|☑|·|–)\s+"#)
  static let nummer = rx(#"^\s*\d{1,2}[.)]\s+"#)
  static let tabelScheiding = rx(#"^\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?$"#)

  static func zonderVet(_ t: String) -> String {
    t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "").trimmingCharacters(in: .whitespaces)
  }
  static func weg(_ r: NSRegularExpression, _ t: String) -> String {
    r.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "")
  }
  static let link = rx(#"\[([^\]]+)\]\((https?://[^)\s]+)\)"#)
  static let code = rx(#"`([^`]+)`"#)
  static let schuin = rx(#"(?<![*\w])\*(?!\s)([^*\n]+?)(?<!\s)\*(?![*\w])"#)
  /// Markdown binnen een regel die in een bestand niet thuishoort: [tekst](url) → tekst (url), `code` → code, *schuin* → schuin.
  /// **Vet** blijft staan; dat tekenen de bestanden echt vet.
  static func schoon(_ t: String) -> String {
    var s = t
    s = link.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1 ($2)")
    s = code.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1")
    s = schuin.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1")
    return s.replacingOccurrences(of: "__", with: "**").trimmingCharacters(in: .whitespaces)
  }
  /// "Dit is **belangrijk** hoor" → [("Dit is ", false), ("belangrijk", true), (" hoor", false)]. Een losse ** blijft gewoon staan.
  static func delen(_ t: String) -> [(tekst: String, vet: Bool)] {
    let stukken = t.components(separatedBy: "**")
    guard stukken.count >= 3 else { return [(t.replacingOccurrences(of: "**", with: ""), false)] }
    var uit: [(String, Bool)] = []
    for (i, s) in stukken.enumerated() where !s.isEmpty {
      // Een oneven aantal **: de laatste is los, die tekst is niet vet.
      let vet = i % 2 == 1 && !(stukken.count % 2 == 0 && i == stukken.count - 1)
      uit.append((s, vet))
    }
    return uit
  }
  static func kaal(_ t: String) -> String { delen(t).map(\.tekst).joined() }

  /// Cellen van een tabelregel: "| a | b |" → ["a", "b"].
  static func cellen(_ r: String) -> [String] {
    var c = r.trimmingCharacters(in: .whitespaces)
    if c.hasPrefix("|") { c.removeFirst() }
    if c.hasSuffix("|") { c.removeLast() }
    return c.components(separatedBy: "|").map { schoon($0) }
  }

  /// Kopjes, alinea's, punten en tabellen. Regels binnen een alinea blijven onder elkaar (een brief: "Met vriendelijke groet,\nRobin").
  static func blokken(_ tekst: String) -> [Blok] {
    var uit: [Blok] = []
    var alinea: [String] = []
    var tabel: [[String]] = []
    func sluit() { if !alinea.isEmpty { uit.append(.alinea(alinea.joined(separator: "\n"))); alinea = [] } }
    func sluitTabel() {
      guard !tabel.isEmpty else { return }
      let breed = tabel.map(\.count).max() ?? 0
      uit.append(.tabel(tabel.map { $0 + Array(repeating: "", count: breed - $0.count) }))
      tabel = []
    }
    for ruw in tekst.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: .newlines) {
      let r = ruw.trimmingCharacters(in: .whitespaces)
      // Een tabel in markdown: regels die met | beginnen; de regel met --- slaat hij over.
      if r.hasPrefix("|"), r.dropFirst().contains("|") {
        sluit()
        if !treft(tabelScheiding, r) { tabel.append(cellen(r)) }
        continue
      }
      sluitTabel()
      if r.isEmpty || r == "---" || r == "***" { sluit(); continue }
      if r.hasPrefix("#") { sluit(); uit.append(.kop(zonderVet(schoon(r.trimmingCharacters(in: CharacterSet(charactersIn: "# ")))))); continue }
      // Een hele regel vet is een kopje ("**Dia 1: Wat is Melo**", "**Wat je kunt doen**").
      if r.hasPrefix("**"), r.hasSuffix("**") || r.hasSuffix("**:"), r.count > 4, r.components(separatedBy: "**").count == 3 {
        sluit(); uit.append(.kop(zonderVet(schoon(r)).trimmingCharacters(in: CharacterSet(charactersIn: ":")))); continue
      }
      // "Dia 6: **Invloed**" (Apple, simulator 31 okt): ook een kopje, al is maar een deel vet.
      if treft(diaKop, zonderVet(r)) { sluit(); uit.append(.kop(zonderVet(schoon(r)))); continue }
      if treft(puntTeken, r) { sluit(); uit.append(.punt(schoon(weg(puntTeken, r)))); continue }
      if treft(nummer, r) { sluit(); uit.append(.punt(schoon(r))); continue }
      alinea.append(schoon(r))
    }
    sluitTabel()
    sluit()
    return uit
  }

  static let onderwerpKop = ["Onderwerp:", "Subject:", "Betreff:", "Objet :", "Objet:", "Asunto:", "Oggetto:", "Assunto:", "Emne:", "Ämne:", "Konu:"]
  /// "Onderwerp: Kapotte verwarming" → "Kapotte verwarming".
  static func onderwerpRegel(_ r: String) -> String? {
    let r = zonderVet(r)
    for kop in onderwerpKop where r.hasPrefix(kop) {
      let t = r.dropFirst(kop.count).trimmingCharacters(in: .whitespaces)
      if !t.isEmpty { return t }
    }
    return nil
  }

  /// "Onderwerp: …" of het eerste kopje, anders nil.
  static func titel(_ tekst: String) -> String? {
    for b in blokken(tekst).prefix(3) {
      switch b {
      case .alinea(let a): if let t = a.components(separatedBy: "\n").first.flatMap(onderwerpRegel) { return t }
      case .kop(let k): if let t = onderwerpRegel(k) { return t }; if !treft(diaKop, k) { return k }
      case .punt, .tabel: continue
      }
    }
    return nil
  }

  /// De blokken zonder de titel bovenaan (die staat er al groot boven), ook als hij als "Onderwerp: …" begon.
  static func zonderTitel(_ blokken: [Blok], _ titel: String?) -> [Blok] {
    guard let titel, let eerste = blokken.first else { return blokken }
    switch eerste {
    case .kop(let k) where k == titel || onderwerpRegel(k) == titel: return Array(blokken.dropFirst())
    case .alinea(let a):
      var regels = a.components(separatedBy: "\n")
      guard onderwerpRegel(regels[0]) == titel else { return blokken }
      regels.removeFirst()
      return (regels.isEmpty ? [] : [.alinea(regels.joined(separator: "\n"))]) + blokken.dropFirst()
    default: return blokken
    }
  }

  /// Het onderwerp uit de vraag: "maak een presentatie over de Romeinen" → "De Romeinen".
  static func onderwerp(_ vraag: String) -> String? {
    guard let m = rx(#"(?<!\p{L})(?:over|about|über|on|sur|sobre|su|om)\s+(.{3,60}?)(?:\s+(?:als|as|in|voor|for|für|met|with|van|of|pour|para|per|en|em)\s+(?:een\s+|a\s+|an\s+|ein\s+|une?\s+|um\s+)?(?:pdf|word|docx|excel|powerpoint|pptx|presentatie|presentation|präsentation|présentation|presentación|presentazione|apresentação|dia'?s|slides|school|werk|work|arbeit|l'école|la escuela|la scuola)(?!\p{L}).*)?[.?!]*$"#)
      .firstMatch(in: vraag, range: NSRange(vraag.startIndex..., in: vraag)), let r = Range(m.range(at: 1), in: vraag) else { return nil }
    let t = String(vraag[r]).trimmingCharacters(in: .whitespaces)
    return t.prefix(1).uppercased() + t.dropFirst()
  }

  /// Dia's uit een antwoord: elk kopje een nieuwe dia, de punten en zinnen eronder op die dia. Zonder kopjes: vijf punten per
  /// dia. Te vol (meer dan zes punten of veel tekst): verder op een volgende dia met dezelfde kop.
  static func dias(_ tekst: String) -> [Dia] {
    var uit: [Dia] = []
    var los: [String] = []
    func voegToe(_ p: [String]) { if uit.isEmpty { los += p } else { uit[uit.count - 1].punten += p } }
    for b in blokken(tekst) {
      switch b {
      case .kop(let k):
        let schoon = weg(diaKop, k).trimmingCharacters(in: .whitespaces)
        // Het model nam "Dia 1: Titel" uit de aanwijzing letterlijk over (simulator 31 okt): dan heet die dia Inleiding.
        let echo = ["titel", "title", "titre", "título", "titolo"].contains(schoon.lowercased())
        uit.append(Dia(titel: echo ? L("Inleiding", "Introduction", "Einleitung") : schoon.isEmpty ? k : schoon, punten: []))
      case .punt(let p): voegToe([p])
      case .alinea(let a): voegToe(a.components(separatedBy: "\n"))
      case .tabel(let rijen): voegToe(rijen.map { $0.filter { !$0.isEmpty }.joined(separator: " · ") })
      }
    }
    // Een inleidend zinnetje ("Hier is een opzet:") hoort niet op een dia.
    los = los.filter { !$0.hasSuffix(":") }
    if uit.isEmpty {
      uit = stride(from: 0, to: los.count, by: 5).map { Dia(titel: "", punten: Array(los[$0..<min($0 + 5, los.count)])) }
    }
    // Een slotvraag van Melo ("Wil je er nog een dia bij?") gaat er ook af.
    if var laatste = uit.last, let p = laatste.punten.last, p.contains("?") { laatste.punten.removeLast(); uit[uit.count - 1] = laatste }
    return verdeel(uit.filter { !$0.titel.isEmpty || !$0.punten.isEmpty })
  }

  static let maxPunten = 6, maxTekens = 420
  /// Een dia met te veel tekst wordt er twee (of meer), zodat niets van de dia valt.
  static func verdeel(_ dias: [Dia]) -> [Dia] {
    dias.flatMap { d -> [Dia] in
      var stukken: [[String]] = [[]]
      var tekens = 0
      for p in d.punten {
        let lang = kaal(p).count
        if !stukken[stukken.count - 1].isEmpty, stukken[stukken.count - 1].count >= maxPunten || tekens + lang > maxTekens { stukken.append([]); tekens = 0 }
        stukken[stukken.count - 1].append(p); tekens += lang
      }
      return stukken.map { Dia(titel: d.titel, punten: $0) }
    }
  }

  /// Rijen voor een spreadsheet: de eerste tabel in het antwoord; anders "Naam: waarde"-punten in twee kolommen; anders
  /// elke punt of regel een rij.
  static func rijen(_ tekst: String) -> [[String]] {
    let b = blokken(tekst)
    let tabellen = b.compactMap { if case .tabel(let t) = $0 { t } else { nil } }
    if let grootste = tabellen.max(by: { $0.count < $1.count }) { return grootste.map { $0.map(kaal) } }
    let punten = b.compactMap { if case .punt(let p) = $0 { kaal(p) } else { nil } }
    let regels = punten.isEmpty ? b.flatMap { blok -> [String] in
      switch blok {
      case .kop(let k): [kaal(k)]
      case .alinea(let a): a.components(separatedBy: "\n").map(kaal)
      default: []
      }
    } : punten
    let paren = regels.map { r -> [String] in
      guard let i = r.firstIndex(of: ":"), r.distance(from: r.startIndex, to: i) <= 40 else { return [r] }
      return [String(r[..<i]).trimmingCharacters(in: .whitespaces), String(r[r.index(after: i)...]).trimmingCharacters(in: .whitespaces)]
    }
    return paren.filter { !$0.joined().isEmpty }
  }

  /// Zonder Melo's praatje eromheen: een inleidende regel ("Hier is je brief:") en een slotvraag ("Wil je dat ik nog iets
  /// aanpas?") horen niet in het bestand.
  static let inleiding = rx(#"^\W*(hier|here|sure|certainly|of course|natuurlijk|zeker|graag|prima|oké|okay|gerne|klar|natürlich|voici|bien sûr|aquí|claro|ecco|certo|aqui|her er|här är|işte|tabii|dưới đây)(?!\p{L})"#)
  static func alleenInhoud(_ tekst: String) -> String {
    var alineas = tekst.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n\n")
    func losseRegel(_ a: String) -> Bool { !a.contains("\n") && !a.hasPrefix("|") && !a.hasPrefix("#") && !a.hasPrefix("**") && a.count < 160 }
    if alineas.count > 1, let eerste = alineas.first, losseRegel(eerste), treft(inleiding, eerste) { alineas.removeFirst() }
    if alineas.count > 1, let laatste = alineas.last, losseRegel(laatste), laatste.trimmingCharacters(in: .whitespaces).hasSuffix("?") { alineas.removeLast() }
    return alineas.joined(separator: "\n\n")
  }

  // MARK: maken

  static var map: URL { FileManager.default.temporaryDirectory.appendingPathComponent("Melo-bestanden", isDirectory: true) }

  /// Maakt het bestand en zet het in een eigen map in tmp. `vraag`: wat je vroeg, voor de titel.
  static func maak(_ soort: Soort, tekst: String, vraag: String = "", titel vast: String? = nil) throws -> Gemaakt {
    let tekst = alleenInhoud(tekst)
    let presentatie = soort == .presentatie || soort == .diaPdf
    // Een presentatie heet naar wat je vroeg ("over de Romeinen"): het eerste kopje is daar de eerste dia.
    let kop = vast ?? (presentatie ? onderwerp(vraag) ?? titel(tekst) : titel(tekst) ?? onderwerp(vraag))
    let data: Data
    let aantal: Int
    switch soort {
    case .pdf: (data, aantal) = pdf(titel: kop, tekst: tekst)
    case .diaPdf:
      (data, aantal) = diaPdf(titel: kop ?? standaardNaam(soort, tekst), dias: dias(tekst))
    case .presentatie:
      let d = dias(tekst)
      data = pptx(titel: kop ?? standaardNaam(soort, tekst), dias: d); aantal = d.count + 1
    case .word: data = docx(titel: kop, tekst: tekst); aantal = 0
    case .excel:
      let r = rijen(tekst)
      data = xlsx(rijen: r, blad: kop ?? standaardNaam(soort, tekst)); aantal = r.count
    case .csv:
      let r = rijen(tekst)
      data = csv(r); aantal = r.count
    case .tekst: data = Data(platteTekst(titel: kop, tekst: tekst).utf8); aantal = 0
    case .markdown: data = Data((tekst.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").utf8); aantal = 0
    }
    guard !data.isEmpty else { throw CocoaError(.fileWriteUnknown) }
    ruimOp()
    let plek = map.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: plek, withIntermediateDirectories: true)
    let url = plek.appendingPathComponent(bestandsnaam(kop ?? standaardNaam(soort, tekst)) + "." + soort.ext)
    // Alleen leesbaar als de iPhone ontgrendeld is (Gegevensbeveiliging), zoals de bewaarde gesprekken.
    // Alleen leesbaar als de iPhone ontgrendeld is. Op de Mac (ook in de toets) bestaat die bescherming niet en gaf hij EPERM.
#if os(iOS) && !targetEnvironment(macCatalyst)
    try data.write(to: url, options: [.atomic, .completeFileProtection])
#else
    try data.write(to: url, options: [.atomic])
#endif
    return Gemaakt(url: url, soort: soort, aantal: aantal)
  }

  /// Bestanden van langer dan een dag geleden weg: wat je deelde of bewaarde staat dan al op de plek waar je het neerzette.
  static func ruimOp(ouderDan seconden: TimeInterval = 24 * 3600) {
    let fm = FileManager.default
    for u in (try? fm.contentsOfDirectory(at: map, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
      let datum = (try? u.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
      if Date().timeIntervalSince(datum) > seconden { try? fm.removeItem(at: u) }
    }
  }

  /// Zonder titel: "Brief" als het een brief is, anders een naam bij het soort (eerst heette hij "pdf.pdf").
  static func standaardNaam(_ soort: Soort, _ tekst: String) -> String {
    switch soort {
    case .presentatie, .diaPdf: return L("Presentatie", "Presentation", "Präsentation")
    case .excel, .csv: return L("Tabel", "Table", "Tabelle")
    default: break
    }
    let begin = tekst.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let brief = ["beste", "geachte", "hoi", "hallo", "lieve", "dear", "hi ", "hello", "liebe", "sehr geehrte", "guten tag", "bonjour", "madame", "monsieur", "cher", "chère", "estimad", "querid", "hola", "gentile", "caro", "cara", "prezad", "olá", "kære", "hej", "sayın", "merhaba"].contains { begin.hasPrefix($0) }
    return brief ? L("Brief", "Letter", "Brief") : L("Document", "Document", "Dokument")
  }

  static func bestandsnaam(_ t: String) -> String {
    let mag = kaal(t).components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>\n\r\t").union(.controlCharacters)).joined(separator: " ")
      .replacingOccurrences(of: "  ", with: " ")
      .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
    let kort = String(mag.prefix(50)).trimmingCharacters(in: .whitespaces)
    return kort.isEmpty ? "Melo" : kort
  }

  /// Tekst zonder markdown, zoals in Notities of een mail.
  static func platteTekst(titel: String?, tekst: String) -> String {
    var uit: [String] = []
    if let titel { uit.append(kaal(titel)); uit.append("") }
    for b in zonderTitel(blokken(tekst), titel) {
      switch b {
      case .kop(let k): uit += [kaal(k), ""]
      case .alinea(let a): uit += [kaal(a), ""]
      case .punt(let p): uit.append((treft(nummer, p) ? "" : "• ") + kaal(p))
      case .tabel(let r): uit += r.map { $0.map(kaal).joined(separator: "\t") } + [""]
      }
    }
    return uit.joined(separator: "\n").replacingOccurrences(of: "\n\n\n", with: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
  }

  // MARK: in het gesprek

  /// De zin boven de kaart in het gesprek.
  static func zin(_ g: Gemaakt) -> String {
    switch g.soort {
    case .pdf: L("Hier is je pdf.", "Here’s your PDF.", "Hier ist dein PDF.")
    case .presentatie: L("Hier is je presentatie, \(g.aantal) dia's. Hij opent in PowerPoint en Keynote.", "Here’s your presentation, \(g.aantal) slides. It opens in PowerPoint and Keynote.", "Hier ist deine Präsentation, \(g.aantal) Folien. Sie öffnet sich in PowerPoint und Keynote.")
    case .diaPdf: L("Hier is je presentatie als pdf, \(g.aantal) dia's.", "Here’s your presentation as a PDF, \(g.aantal) slides.", "Hier ist deine Präsentation als PDF, \(g.aantal) Folien.")
    case .word: L("Hier is je Word-bestand.", "Here’s your Word file.", "Hier ist deine Word-Datei.")
    case .excel: L("Hier is je Excel-bestand.", "Here’s your Excel file.", "Hier ist deine Excel-Datei.")
    case .csv: L("Hier is je csv-bestand.", "Here’s your CSV file.", "Hier ist deine CSV-Datei.")
    case .tekst: L("Hier is je tekstbestand.", "Here’s your text file.", "Hier ist deine Textdatei.")
    case .markdown: L("Hier is je markdown-bestand.", "Here’s your Markdown file.", "Hier ist deine Markdown-Datei.")
    }
  }
  /// Onder de naam op de kaart.
  static func onder(_ g: Gemaakt) -> String {
    switch g.soort {
    case .pdf: "PDF · " + (g.aantal == 1 ? L("1 pagina", "1 page", "1 Seite") : L("\(g.aantal) pagina's", "\(g.aantal) pages", "\(g.aantal) Seiten"))
    case .presentatie: "PowerPoint · " + L("\(g.aantal) dia's", "\(g.aantal) slides", "\(g.aantal) Folien")
    case .diaPdf: "PDF 16:9 · " + L("\(g.aantal) dia's", "\(g.aantal) slides", "\(g.aantal) Folien")
    case .word: "Word (.docx)"
    case .excel: "Excel · " + L("\(g.aantal) rijen", "\(g.aantal) rows", "\(g.aantal) Zeilen")
    case .csv: "CSV · " + L("\(g.aantal) rijen", "\(g.aantal) rows", "\(g.aantal) Zeilen")
    case .tekst: L("Tekst (.txt)", "Text (.txt)", "Text (.txt)")
    case .markdown: "Markdown (.md)"
    }
  }
  static var nogNiets: String {
    L("Waar moet het over gaan? Vraag eerst iets, dan maak ik er een bestand van.",
      "What should it be about? Ask me something first, then I’ll turn it into a file.",
      "Worum soll es gehen? Frag mich zuerst etwas, dann mache ich eine Datei daraus.")
  }
  static var mislukt: String { L("Dat bestand lukte niet. Probeer het nog eens.", "That file didn’t work. Try again.", "Die Datei hat nicht geklappt. Versuch es noch einmal.") }
}

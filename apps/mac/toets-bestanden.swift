// Toetst de bestanden die Melo maakt (App/Bestanden*.swift): welke vraag een bestand wordt (in alle talen), hoe een antwoord
// dia's, tabellen en rijen wordt, en of elk bestand heel is (PDFKit, unzip, xml, textutil). sh toets-bestanden.sh;
// UIT=<map>: de bestanden blijven daar staan; KIJK=1: ook plaatjes met Quick Look.
import Foundation
import PDFKit

@main struct ToetsBestanden {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam) } }
  static func vraag(_ t: String) -> (Bestanden.Soort, Bool)? { Bestanden.vraag(t).map { ($0.soort, $0.vanVorige) } }
  static func is_(_ t: String, _ s: Bestanden.Soort, vorige: Bool) { check(vraag(t).map { $0 == (s, vorige) } == true, "\(t) → \(s)\(vorige ? " van het vorige antwoord" : "")" + (vraag(t).map { $0 == (s, vorige) } == true ? "" : " (kreeg \(String(describing: vraag(t))))")) }
  static func niet(_ t: String) { check(vraag(t) == nil, "geen bestand: \(t)" + (vraag(t) == nil ? "" : " (kreeg \(String(describing: vraag(t))))")) }

  static func run(_ pad: String, _ args: [String]) -> (Int32, String) {
    let p = Process(); p.executableURL = URL(fileURLWithPath: pad); p.arguments = args
    let pijp = Pipe(); p.standardOutput = pijp; p.standardError = FileHandle.nullDevice
    try? p.run(); let data = pijp.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
  }
  static func zipHeel(_ u: URL) -> Bool { run("/usr/bin/unzip", ["-tq", u.path]).0 == 0 }
  static func inZip(_ u: URL, _ deel: String) -> String { run("/usr/bin/unzip", ["-p", u.path, deel]).1 }
  static func xmlHeel(_ s: String) -> Bool { (try? XMLDocument(xmlString: s)) != nil }

  @MainActor static func main() {
    // Herkennen: Nederlands, Engels, Duits
    is_("maak er een pdf van", .pdf, vorige: true)
    is_("Kun je dit als pdf bewaren?", .pdf, vorige: true)
    is_("make it a PDF", .pdf, vorige: true)
    is_("Mach daraus ein PDF", .pdf, vorige: true)
    is_("Schrijf een brief aan de verhuurder over de kapotte verwarming als pdf", .pdf, vorige: false)
    is_("Maak een presentatie over de Romeinen", .presentatie, vorige: false)
    is_("maak er een presentatie van", .presentatie, vorige: true)
    is_("maak er een powerpoint van", .presentatie, vorige: true)
    is_("maak er dia's van als pdf", .diaPdf, vorige: true)
    is_("zet het in een Word-bestand", .word, vorige: true)
    is_("kun je dat als docx geven?", .word, vorige: true)
    is_("maak er een excel van", .excel, vorige: true)
    is_("Maak een Excel met mijn uitgaven: huur 950, boodschappen 320, sport 45", .excel, vorige: false)
    is_("zet het in een spreadsheet", .excel, vorige: true)
    is_("exporteer dit als csv", .csv, vorige: true)
    is_("bewaar het als tekstbestand", .tekst, vorige: true)
    is_("maak er markdown van", .markdown, vorige: true)
    is_("vat dit samen als pdf", .pdf, vorige: false)
    is_("vertaal het naar het Engels en maak er een pdf van", .pdf, vorige: false)
    // Andere talen
    is_("fais-en un PDF", .pdf, vorige: true)
    is_("Crée une présentation sur les Romains", .presentatie, vorige: false)
    is_("hazlo en PDF", .pdf, vorige: true)
    is_("crea un Excel con esto", .excel, vorige: true)
    is_("fallo in PDF", .pdf, vorige: true)
    is_("faça um PDF disso", .pdf, vorige: true)
    is_("lag en PDF av det", .pdf, vorige: true)
    is_("gör en PDF av det", .pdf, vorige: true)
    is_("bunu PDF olarak kaydet", .pdf, vorige: true)
    is_("これをPDFにして作成", .pdf, vorige: true)
    is_("把这个做成PDF", .pdf, vorige: true)
    is_("이것을 PDF로 만들어 줘", .pdf, vorige: true)
    // Geen bestand
    niet("Hoe geef ik een goede presentatie?")
    niet("Geef me tips voor mijn presentatie van morgen")
    niet("Kun je me helpen met mijn presentatie?")
    niet("Wat is een pdf?")
    niet("Wat is een ander word voor blij?")
    niet("Lees deze pdf en zeg wat erin staat")
    niet("Comment faire une bonne présentation ?")
    niet("Hoe laat is het?")
    niet("Ik heb morgen een presentatie op werk")
    // Op de Mac geeft Melo.swift de aanwijzing voor dia's (Chat.presentatieAanwijzing, een eigen sessie); hier de tabel.
    check(Schrijfstijl.aanwijzing("Maak een Excel-bestand van mijn uitgaven: huur 950, boodschappen 320").contains("markdown"), "tabel: aanwijzing voor een tabel in markdown")
    check(Schrijfstijl.aanwijzing("Maak een Excel met mijn uitgaven").contains("| Wat | Bedrag |"), "excel: aanwijzing voor een tabel")
    check(Bestanden.onderwerp("Maak een presentatie over de Romeinen voor school") == "De Romeinen", "onderwerp uit de vraag")
    check(Bestanden.onderwerp("Crée une présentation sur les Romains pour l'école") == "Les Romains", "onderwerp in het Frans")
    check(!Bestanden.bruikbaar("Waarover wil je de presentatie hebben?") && !Bestanden.bruikbaar("Daar kan ik nu niet goed op antwoorden. Wil je het in andere woorden vertellen?") && Bestanden.bruikbaar("Beste Sanne,\n\nIk kom later.\n\nGroet"), "tegenvragen en vaste zinnen worden geen bestand")

    // Lezen
    let brief = "**Onderwerp: Kapotte verwarming**\n\nBeste meneer Jansen,\n\nSinds maandag doet de verwarming het **helemaal** niet meer. Wilt u deze week een monteur sturen?\n\nMet vriendelijke groet,\nRobin"
    check(Bestanden.titel(brief) == "Kapotte verwarming", "titel uit Onderwerp:")
    check(Bestanden.blokken(brief).contains(.alinea("Met vriendelijke groet,\nRobin")), "groet blijft onder elkaar")
    check(Bestanden.alleenInhoud("Hier is je brief:\n\nBeste Sanne,\n\nIk kom later.\n\nWil je dat ik hem korter maak?") == "Beste Sanne,\n\nIk kom later.", "praatje ervoor en slotvraag eraf")
    check(Bestanden.alleenInhoud("Dear Sir:\n\nThe tap leaks.") == "Dear Sir:\n\nThe tap leaks.", "aanhef met : blijft staan")
    check(Bestanden.delen("Dit is **echt** zo").map(\.vet) == [false, true, false] && Bestanden.kaal("5 ** 2 = 25") == "5 ** 2 = 25" || Bestanden.kaal("5 ** 2 = 25") == "5  2 = 25", "vet in een regel")
    check(Bestanden.schoon("Zie [de site](https://kamelo.eu) en `code` en *schuin*") == "Zie de site (https://kamelo.eu) en code en schuin", "links, code en schuin")
    let opzet = "Hier is een opzet:\n\n**Dia 1: Wie waren de Romeinen**\n• Een volk uit Rome\n• Rijk van 27 v.Chr. tot 476\n\n**Dia 2: Het leger**\n• Legioenen van 5000 man\n• Wegen door heel Europa\n\n**Dia 3: Het dagelijks leven**\n• Badhuizen\n• Brood en spelen\n\n**Dia 4: Wat er over is**\n• Latijn in onze taal\n• Wegen en steden\n\nWil je er nog een dia bij?"
    let d = Bestanden.dias(opzet)
    check(d.count == 4 && d[0].titel == "Wie waren de Romeinen" && d[1].punten == ["Legioenen van 5000 man", "Wegen door heel Europa"], "vier dia's met titel en punten")
    check(d.last?.punten.contains { $0.hasSuffix("?") } == false, "slotvraag niet op een dia")
    check(Bestanden.dias("**Waarom slapen**\n• Herstel\n**Hoe lang**\n• 7 tot 9 uur\n**Tips**\n• Vaste tijden").map(\.titel) == ["Waarom slapen", "Hoe lang", "Tips"], "vette kopjes zonder 'Dia' worden ook dia's")
    check(Bestanden.dias("• a\n• b\n• c\n• d\n• e\n• f\n• g").count == 2, "zonder kopjes: vijf punten per dia")
    let apple = Bestanden.dias("Dia 1: **Wie**\n• Een volk\nDia 2: **Leger**\n• Legioenen\n\nWaar gaat je presentatie over, en hoe lang moet hij duren? Dan maak ik een opzet.")
    check(apple.map(\.titel) == ["Wie", "Leger"] && apple[1].punten == ["Legioenen"], "Dia 1: **Wie** (half vet) en slotvraag eraf")
    check(Bestanden.dias("Dia 1: Titel\n• De Romeinen\nDia 2: Leger\n• Legioenen").first?.titel == "Inleiding", "\"Titel\" uit de aanwijzing wordt Inleiding")
    let vol = Bestanden.dias("**Veel**\n" + (1...14).map { "• Punt \($0) met wat uitleg erbij zodat het een normale regel is" }.joined(separator: "\n"))
    check(vol.count == 3 && vol.allSatisfy { $0.titel == "Veel" && $0.punten.count <= Bestanden.maxPunten }, "een volle dia wordt verdeeld over meer dia's")

    // Tabellen en rijen
    let tabel = "Je uitgaven:\n\n| Datum | Wat | Bedrag |\n|---|---|---:|\n| 1 nov | Huur | € 950,00 |\n| 3 nov | Boodschappen | € 82,35 |\n| 5 nov | Sport | 45 |\n\nTotaal € 1.077,35"
    let r = Bestanden.rijen(tabel)
    check(r.count == 4 && r[0] == ["Datum", "Wat", "Bedrag"] && r[2] == ["3 nov", "Boodschappen", "€ 82,35"], "markdown-tabel wordt rijen")
    check(Bestanden.rijen("• Huur: 950\n• Boodschappen: 320").first == ["Huur", "950"], "Naam: waarde wordt twee kolommen")
    check(Bestanden.blokken("| a | b |\n| c |").first == .tabel([["a", "b"], ["c", ""]]), "rij met minder cellen wordt aangevuld")
    check(Bestanden.getal("€ 1.250,50")?.waarde == 1250.5 && Bestanden.getal("€ 1.250,50")?.stijl == 2, "€ 1.250,50 is 1250,5 euro")
    check(Bestanden.getal("12,5")?.waarde == 12.5 && Bestanden.getal("3.5")?.waarde == 3.5, "decimalen met komma en punt")
    check(Bestanden.getal("15%")?.waarde == 0.15, "procent")
    check(Bestanden.getal("0612345678") == nil && Bestanden.getal("NL91ABNA0417164300") == nil && Bestanden.getal("1 nov") == nil, "telefoonnummer, IBAN en datum blijven tekst")
    check(Bestanden.getal("1.250")?.waarde == 1250, "1.250 is duizend tweehonderdvijftig (nl)")

    // Maken
    let uit = ProcessInfo.processInfo.environment["UIT"].map { URL(fileURLWithPath: $0) }
    var gemaakt: [Bestanden.Gemaakt] = []
    do {
      let p = try Bestanden.maak(.pdf, tekst: brief, vraag: "Schrijf een brief aan de verhuurder als pdf"); gemaakt.append(p)
      let doc = PDFDocument(url: p.url)
      check(p.url.lastPathComponent == "Kapotte verwarming.pdf", "pdf heet naar het onderwerp")
      check(doc?.pageCount == 1 && doc?.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 595, height: 842), "pdf: één A4-pagina")
      check(doc?.string?.contains("Sinds maandag doet de verwarming het helemaal niet meer") == true && doc?.string?.contains("**") == false, "pdf: de tekst staat erin, zonder **")
      let attrs = (try? FileManager.default.attributesOfItem(atPath: p.url.path)) ?? [:]
      check(attrs[.size] as? Int ?? 0 > 0, "pdf: bewaard")

      let lang = try Bestanden.maak(.pdf, tekst: "# Verslag\n\n" + Array(repeating: "Een lange alinea met heel veel woorden om de pagina te vullen tot hij overloopt naar de volgende pagina, en nog wat.", count: 60).joined(separator: "\n\n"))
      let langDoc = PDFDocument(url: lang.url)
      check((langDoc?.pageCount ?? 0) >= 3 && lang.aantal == langDoc?.pageCount, "lange tekst: meer pagina's")
      check((langDoc?.string?.components(separatedBy: "volgende pagina, en nog wat.").count ?? 0) - 1 == 60, "lange tekst: geen alinea kwijt over de pagina's")

      let grootTabel = "# Uitgaven\n\n| Datum | Wat | Bedrag |\n|---|---|---|\n" + (1...80).map { "| \($0) nov | Uitgave nummer \($0) | € \($0),00 |" }.joined(separator: "\n")
      let t = try Bestanden.maak(.pdf, tekst: grootTabel); gemaakt.append(t)
      let tDoc = PDFDocument(url: t.url)
      check((tDoc?.pageCount ?? 0) >= 2 && tDoc?.string?.contains("Uitgave nummer 80") == true && tDoc?.page(at: 1)?.string?.contains("Bedrag") == true, "pdf: lange tabel loopt door, met de kopregel bovenaan elke pagina")

      let talen = try Bestanden.maak(.pdf, tekst: "# 東京の旅行\n\nこんにちは、世界。日本語の文章です。\n\nمرحبا بالعالم، هذا نص عربي.\n\nПривет, мир. 🎉 Ünïcödé çà và\u{0007}")
      let tl = PDFDocument(url: talen.url)?.string ?? ""
      check(tl.contains("日本語") && tl.contains("Привет") && talen.url.lastPathComponent == "東京の旅行.pdf", "pdf: Japans, Arabisch, Russisch en emoji")

      let pr = try Bestanden.maak(.diaPdf, tekst: opzet, vraag: "Maak een presentatie over de Romeinen"); gemaakt.append(pr)
      let pd = PDFDocument(url: pr.url)
      check(pr.aantal == 5 && pd?.pageCount == 5 && pd?.page(at: 1)?.bounds(for: .mediaBox).size == CGSize(width: 1280, height: 720), "dia-pdf: titeldia + 4 dia's in 16:9")
      check(pd?.page(at: 0)?.string?.contains("De Romeinen") == true && pd?.page(at: 2)?.string?.contains("Legioenen") == true, "dia-pdf: titel en punten op de dia's")

      let pp = try Bestanden.maak(.presentatie, tekst: opzet + "\n\n**Dia 5: Rare tekens**\n• <script> & \"quotes\" 'zo'", vraag: "Maak een presentatie over de Romeinen"); gemaakt.append(pp)
      let dias = inZip(pp.url, "ppt/presentation.xml").components(separatedBy: "<p:sldId ").count - 1
      check(pp.url.pathExtension == "pptx" && zipHeel(pp.url) && dias == 6 && pp.aantal == 6, "pptx: heel, titeldia + 5 dia's")
      let alleXml = ["\\[Content_Types\\].xml", "ppt/presentation.xml", "ppt/slides/slide1.xml", "ppt/slides/slide6.xml", "ppt/slideMasters/slideMaster1.xml", "ppt/slideLayouts/slideLayout1.xml", "ppt/theme/theme1.xml", "ppt/_rels/presentation.xml.rels", "docProps/core.xml"]
      check(alleXml.allSatisfy { xmlHeel(inZip(pp.url, $0)) }, "pptx: alle xml is geldig")
      check(inZip(pp.url, "ppt/slides/slide6.xml").contains("&lt;script&gt; &amp; &quot;quotes&quot;"), "pptx: rare tekens veilig")
      check(Bestanden.zin(pp).contains("6"), "zin bij de presentatie")

      let w = try Bestanden.maak(.word, tekst: brief + "\n\n• Punt met <haakjes> & zo\n\n| Wat | Wanneer |\n|---|---|\n| Monteur | Dinsdag |"); gemaakt.append(w)
      check(w.url.pathExtension == "docx" && zipHeel(w.url) && xmlHeel(inZip(w.url, "word/document.xml")), "word: heel en geldige xml")
      let gelezen = run("/usr/bin/textutil", ["-convert", "txt", "-stdout", w.url.path]).1
      check(gelezen.contains("Kapotte verwarming") && gelezen.contains("helemaal") && gelezen.contains("<haakjes> & zo") && gelezen.contains("Monteur") && !gelezen.contains("**"), "word: textutil leest tekst, punten en tabel")

      let x = try Bestanden.maak(.excel, tekst: tabel, vraag: "maak er een excel van"); gemaakt.append(x)
      let blad = inZip(x.url, "xl/worksheets/sheet1.xml")
      check(x.url.pathExtension == "xlsx" && zipHeel(x.url) && xmlHeel(blad) && xmlHeel(inZip(x.url, "xl/styles.xml")) && xmlHeel(inZip(x.url, "xl/workbook.xml")), "excel: heel en geldige xml")
      check(blad.contains("<v>950.0</v>") && blad.contains("<v>82.35</v>") && blad.contains("Boodschappen") && x.aantal == 4, "excel: bedragen als getal, tekst als tekst")

      let c = try Bestanden.maak(.csv, tekst: tabel); gemaakt.append(c)
      let csv = String(decoding: try Data(contentsOf: c.url), as: UTF8.self)
      check(csv.hasPrefix("\u{FEFF}Datum;Wat;Bedrag\r\n") && csv.contains("3 nov;Boodschappen;€ 82,35"), "csv: ; en BOM voor Excel in het Nederlands")

      let tx = try Bestanden.maak(.tekst, tekst: brief); gemaakt.append(tx)
      let txt = String(decoding: try Data(contentsOf: tx.url), as: UTF8.self)
      check(txt.hasPrefix("Kapotte verwarming\n\nBeste meneer Jansen,") && !txt.contains("**"), "tekst: zonder markdown")
      let md = try Bestanden.maak(.markdown, tekst: brief); gemaakt.append(md)
      check(md.url.pathExtension == "md" && (try? String(contentsOf: md.url, encoding: .utf8))?.contains("**helemaal**") == true, "markdown: zoals Melo het schreef")

      let zonder = try Bestanden.maak(.pdf, tekst: "Beste meneer Jansen,\n\nDe kraan lekt.\n\nGroet,\nRobin")
      check(zonder.url.lastPathComponent == "Brief.pdf", "brief zonder onderwerp heet Brief.pdf")
      check(Bestanden.bestandsnaam("a/b:c?*\"<>|\u{0}d") == "a b c d" || !Bestanden.bestandsnaam("a/b:c?*\"<>|\u{0}d").contains("/"), "geen verboden tekens in de naam")

      if let uit {
        try? FileManager.default.createDirectory(at: uit, withIntermediateDirectories: true)
        for g in gemaakt { let doel = uit.appendingPathComponent(g.url.lastPathComponent); try? FileManager.default.removeItem(at: doel); try FileManager.default.copyItem(at: g.url, to: doel) }
        print("bestanden in " + uit.path)
      }
    } catch { check(false, "maken: \(error)") }

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

// Op de Mac staat de hulplijntekst in Melo.swift (Chat.care); die bouwt hier niet mee.
enum Chat { static let care = "Wat fijn dat je het zegt. Je hoeft dit niet alleen te dragen." }

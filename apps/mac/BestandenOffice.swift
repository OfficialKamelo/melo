// Office-bestanden voor Bestanden.swift (31 okt 2026): Word (.docx), PowerPoint (.pptx) en Excel (.xlsx) als Office Open
// XML in een zip die de app zelf maakt (zonder compressie, geen bibliotheek, niets van buiten), plus csv. Alleen wat de
// programma's echt nodig hebben; toets-bestanden.sh opent ze in Pages, Keynote en Numbers.
import Foundation

extension Bestanden {
  // MARK: xml

  /// Tekst veilig in xml: & < > " en geen stuurtekens die xml niet toestaat (die braken een bestand in Word).
  static func xml(_ t: String) -> String {
    let toegestaan = String(String.UnicodeScalarView(t.unicodeScalars.filter { s in
      s.value == 0x9 || s.value == 0xA || s.value == 0xD || (s.value >= 0x20 && s.value != 0xFFFE && s.value != 0xFFFF)
    }))
    return toegestaan.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
  }
  static let kopXml = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"#
  static let relNs = "http://schemas.openxmlformats.org/package/2006/relationships"
  static let docRel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  static func relaties(_ r: [(id: String, soort: String, doel: String)]) -> Data {
    Data((kopXml + "<Relationships xmlns=\"\(relNs)\">" + r.map { "<Relationship Id=\"\($0.id)\" Type=\"\($0.soort)\" Target=\"\($0.doel)\"/>" }.joined() + "</Relationships>").utf8)
  }
  static func soorten(_ o: [(deel: String, soort: String)]) -> Data {
    Data((kopXml + #"<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>"#
      + o.map { "<Override PartName=\"\($0.deel)\" ContentType=\"\($0.soort)\"/>" }.joined() + "</Types>").utf8)
  }
  /// Titel en datum in de eigenschappen van het bestand; geen naam van de maker.
  static func eigenschappen(_ titel: String) -> Data {
    let nu = ISO8601DateFormatter().string(from: Date())
    return Data((kopXml + #"<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">"#
      + "<dc:title>\(xml(kaal(titel)))</dc:title><dcterms:created xsi:type=\"dcterms:W3CDTF\">\(nu)</dcterms:created></cp:coreProperties>").utf8)
  }
  static let kernSoort = "application/vnd.openxmlformats-package.core-properties+xml"
  static let kernRel = "http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties"

  // MARK: Word

  /// Een .docx: titel, kopjes, alinea's, punten en tabellen, met **vet** als vet. Regels in een alinea met <w:br/>.
  static func docx(titel: String?, tekst: String) -> Data {
    func runs(_ t: String, grootte: Int, vet: Bool = false) -> String {
      delen(t).map { d in
        let rPr = "<w:rPr><w:rFonts w:ascii=\"Helvetica Neue\" w:hAnsi=\"Helvetica Neue\" w:cs=\"Helvetica Neue\"/>\(vet || d.vet ? "<w:b/>" : "")<w:sz w:val=\"\(grootte)\"/><w:szCs w:val=\"\(grootte)\"/></w:rPr>"
        return d.tekst.components(separatedBy: "\n").map { "<w:r>\(rPr)<w:t xml:space=\"preserve\">\(xml($0))</w:t></w:r>" }.joined(separator: "<w:r><w:br/></w:r>")
      }.joined()
    }
    /// `punt`: 1 = opsomming met •, 2 = genummerd (Word nummert zelf door).
    func alinea(_ t: String, grootte: Int = 22, vet: Bool = false, voor: Int = 0, na: Int = 160, punt: Int = 0, houdBij: Bool = false) -> String {
      "<w:p><w:pPr>\(houdBij ? "<w:keepNext/>" : "")\(punt > 0 ? "<w:numPr><w:ilvl w:val=\"0\"/><w:numId w:val=\"\(punt)\"/></w:numPr>" : "")<w:spacing w:before=\"\(voor)\" w:after=\"\(na)\"/></w:pPr>\(runs(t, grootte: grootte, vet: vet))</w:p>"
    }
    func tabel(_ rijen: [[String]]) -> String {
      let breed = rijen.map(\.count).max() ?? 1
      let lengtes = (0..<breed).map { k in max(4, min(40, rijen.map { $0.indices.contains(k) ? kaal($0[k]).count : 0 }.max() ?? 4)) }
      let totaal = lengtes.reduce(0, +)
      let breedtes = lengtes.map { 9026 * $0 / totaal }   // A4 min de marges, in twips
      let rand = "w:val=\"single\" w:sz=\"4\" w:space=\"0\" w:color=\"D9D9D9\""
      var x = "<w:tbl><w:tblPr><w:tblW w:w=\"9026\" w:type=\"dxa\"/><w:tblLayout w:type=\"fixed\"/><w:tblBorders><w:top \(rand)/><w:bottom \(rand)/><w:insideH \(rand)/></w:tblBorders><w:tblCellMar><w:top w:w=\"60\" w:type=\"dxa\"/><w:left w:w=\"100\" w:type=\"dxa\"/><w:bottom w:w=\"60\" w:type=\"dxa\"/><w:right w:w=\"100\" w:type=\"dxa\"/></w:tblCellMar></w:tblPr><w:tblGrid>"
      x += breedtes.map { "<w:gridCol w:w=\"\($0)\"/>" }.joined() + "</w:tblGrid>"
      for (i, r) in rijen.enumerated() {
        let kop = i == 0 && rijen.count > 1
        x += "<w:tr>\(kop ? "<w:trPr><w:tblHeader/></w:trPr>" : "")"
        for k in 0..<breed {
          x += "<w:tc><w:tcPr><w:tcW w:w=\"\(breedtes[k])\" w:type=\"dxa\"/>\(kop ? "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"F2F2F2\"/>" : "")</w:tcPr>"
          x += "<w:p><w:pPr><w:spacing w:before=\"0\" w:after=\"0\"/></w:pPr>\(runs(r.indices.contains(k) ? r[k] : "", grootte: 20, vet: kop))</w:p></w:tc>"
        }
        x += "</w:tr>"
      }
      return x + "</w:tbl><w:p><w:pPr><w:spacing w:after=\"120\"/></w:pPr></w:p>"
    }
    // Eén opsomming met • (numId 1); de punt staat op 0,25 inch, de tekst op 0,5 inch, zoals in Word zelf.
    let opsomming = kopXml + #"<w:numbering xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:abstractNum w:abstractNumId="0"><w:multiLevelType w:val="singleLevel"/><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="bullet"/><w:lvlText w:val="•"/><w:lvlJc w:val="left"/><w:pPr><w:ind w:left="720" w:hanging="360"/></w:pPr><w:rPr><w:rFonts w:ascii="Helvetica Neue" w:hAnsi="Helvetica Neue"/></w:rPr></w:lvl></w:abstractNum><w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num></w:numbering>"#
    var lichaam = ""
    if let titel { lichaam += alinea(titel, grootte: 40, vet: true, na: 240) }
    for b in zonderTitel(blokken(tekst), titel) {
      switch b {
      case .kop(let k): lichaam += alinea(k, grootte: 28, vet: true, voor: 120, na: 80, houdBij: true)
      case .alinea(let a): lichaam += alinea(a)
      case .punt(let p):
        // "1. Bel de monteur": het nummer staat al in de tekst, dus zonder •.
        lichaam += treft(nummer, p) ? alinea(p, na: 60) : alinea(p, na: 60, punt: 1)
      case .tabel(let r): lichaam += tabel(r)
      }
    }
    if lichaam.isEmpty { lichaam = "<w:p/>" }
    let document = kopXml + #"<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>"#
      + lichaam + #"<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="708" w:footer="708" w:gutter="0"/></w:sectPr></w:body></w:document>"#
    return zip([
      ("[Content_Types].xml", soorten([("/word/document.xml", "application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"),
                                      ("/word/numbering.xml", "application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"), ("/docProps/core.xml", kernSoort)])),
      ("_rels/.rels", relaties([("rId1", docRel + "/officeDocument", "word/document.xml"), ("rId2", kernRel, "docProps/core.xml")])),
      ("word/document.xml", Data(document.utf8)),
      ("word/_rels/document.xml.rels", relaties([("rId1", docRel + "/numbering", "numbering.xml")])),
      ("word/numbering.xml", Data(opsomming.utf8)),
      ("docProps/core.xml", eigenschappen(titel ?? standaardNaam(.word, tekst))),
    ])
  }

  // MARK: PowerPoint

  static let pNs = #"xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main""#
  static let leegGroep = #"<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>"#

  /// Een .pptx in 16:9: een titeldia, dan per dia een kop, een dunne lijn en de punten. Opent in PowerPoint, Keynote en Google Slides.
  static func pptx(titel: String, dias: [Dia]) -> Data {
    let taal = MeloTaal.nu.spraak
    let emu = 12700   // per punt
    func runs(_ t: String, grootte: Int, vet: Bool = false, kleur: String = "141414") -> String {
      delen(t).map { d in
        "<a:r><a:rPr lang=\"\(taal)\" sz=\"\(grootte * 100)\" b=\"\(vet || d.vet ? 1 : 0)\" dirty=\"0\"><a:solidFill><a:srgbClr val=\"\(kleur)\"/></a:solidFill></a:rPr><a:t>\(xml(d.tekst))</a:t></a:r>"
      }.joined()
    }
    var id = 1
    func vak(_ x: Int, _ y: Int, _ b: Int, _ h: Int, onder: Bool = false, _ alineas: String) -> String {
      id += 1
      return "<p:sp><p:nvSpPr><p:cNvPr id=\"\(id)\" name=\"Tekst \(id)\"/><p:cNvSpPr txBox=\"1\"/><p:nvPr/></p:nvSpPr><p:spPr><a:xfrm><a:off x=\"\(x * emu)\" y=\"\(y * emu)\"/><a:ext cx=\"\(b * emu)\" cy=\"\(h * emu)\"/></a:xfrm><a:prstGeom prst=\"rect\"><a:avLst/></a:prstGeom><a:noFill/></p:spPr><p:txBody><a:bodyPr wrap=\"square\" lIns=\"0\" tIns=\"0\" rIns=\"0\" bIns=\"0\" anchor=\"\(onder ? "b" : "t")\"><a:normAutofit/></a:bodyPr><a:lstStyle/>\(alineas)</p:txBody></p:sp>"
    }
    func vlak(_ x: Int, _ y: Int, _ b: Int, _ h: Int, _ kleur: String) -> String {
      id += 1
      return "<p:sp><p:nvSpPr><p:cNvPr id=\"\(id)\" name=\"Vlak \(id)\"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr><a:xfrm><a:off x=\"\(x * emu)\" y=\"\(y * emu)\"/><a:ext cx=\"\(b * emu)\" cy=\"\(h * emu)\"/></a:xfrm><a:prstGeom prst=\"rect\"><a:avLst/></a:prstGeom><a:solidFill><a:srgbClr val=\"\(kleur)\"/></a:solidFill><a:ln><a:noFill/></a:ln></p:spPr></p:sp>"
    }
    func alinea(_ t: String, grootte: Int, vet: Bool = false, punt: Bool = false, na: Int = 0, rechts: Bool = false, kleur: String = "141414") -> String {
      let bullet = punt ? "<a:buFont typeface=\"Arial\"/><a:buChar char=\"•\"/>" : "<a:buNone/>"
      let inspring = punt ? " marL=\"\(grootte * 15 * emu / 10)\" indent=\"-\(grootte * 15 * emu / 10)\"" : " marL=\"0\" indent=\"0\""
      return "<a:p><a:pPr\(inspring)\(rechts ? " algn=\"r\"" : "")><a:spcAft><a:spcPts val=\"\(na * 100)\"/></a:spcAft>\(bullet)</a:pPr>\(runs(t, grootte: grootte, vet: vet, kleur: kleur))<a:endParaRPr lang=\"\(taal)\" sz=\"\(grootte * 100)\" dirty=\"0\"/></a:p>"
    }
    func dia(_ vormen: String) -> Data {
      Data((kopXml + "<p:sld \(pNs)><p:cSld><p:spTree>\(leegGroep)\(vormen)</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>").utf8)
    }
    // 960 × 540 punten, zoals 13,33 × 7,5 inch.
    var diaData: [Data] = []
    id = 1
    diaData.append(dia(vak(72, 150, 816, 200, onder: true, alinea(kaal(titel), grootte: 48, vet: true)) + vlak(72, 372, 42, 5, "0C88FE")))
    for (i, d) in dias.enumerated() {
      id = 1
      let kop = kaal(d.titel.isEmpty ? titel : d.titel)
      let kopGrootte = kop.count > 60 ? 24 : kop.count > 40 ? 28 : 32
      let punten = d.punten.enumerated().map { j, p in alinea(p, grootte: 20, punt: !treft(nummer, p), na: j < d.punten.count - 1 ? 12 : 0) }.joined()
      diaData.append(dia(vak(72, 40, 816, 80, onder: true, alinea(kop, grootte: kopGrootte, vet: true))
        + vlak(72, 128, 816, 1, "E0E0E0")
        + vak(72, 150, 816, 330, punten.isEmpty ? alinea("", grootte: 20) : punten)
        + vak(760, 500, 128, 20, alinea("\(i + 2)", grootte: 11, rechts: true, kleur: "737373"))))
    }

    let leegVorm = "<p:spTree>\(leegGroep)</p:spTree>"
    let master = kopXml + "<p:sldMaster \(pNs)><p:cSld><p:bg><p:bgPr><a:solidFill><a:srgbClr val=\"FFFFFF\"/></a:solidFill><a:effectLst/></p:bgPr></p:bg>\(leegVorm)</p:cSld>"
      + #"<p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/><p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst>"#
      + #"<p:txStyles><p:titleStyle><a:lvl1pPr><a:defRPr sz="3200"/></a:lvl1pPr></p:titleStyle><p:bodyStyle><a:lvl1pPr><a:defRPr sz="2000"/></a:lvl1pPr></p:bodyStyle><p:otherStyle><a:lvl1pPr><a:defRPr sz="1800"/></a:lvl1pPr></p:otherStyle></p:txStyles></p:sldMaster>"#
    let layout = kopXml + "<p:sldLayout \(pNs) type=\"blank\" preserve=\"1\"><p:cSld name=\"Blank\">\(leegVorm)</p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>"
    func kleur(_ naam: String, _ v: String) -> String { "<a:\(naam)><a:srgbClr val=\"\(v)\"/></a:\(naam)>" }
    let vulling = "<a:solidFill><a:schemeClr val=\"phClr\"/></a:solidFill>"
    let letters = "<a:latin typeface=\"Helvetica Neue\"/><a:ea typeface=\"\"/><a:cs typeface=\"\"/>"
    let thema = kopXml + "<a:theme xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\" name=\"Melo\"><a:themeElements><a:clrScheme name=\"Melo\">"
      + kleur("dk1", "141414") + kleur("lt1", "FFFFFF") + kleur("dk2", "1F1F1F") + kleur("lt2", "F5F5F5")
      + kleur("accent1", "0C88FE") + kleur("accent2", "34C759") + kleur("accent3", "FF9500") + kleur("accent4", "AF52DE") + kleur("accent5", "FF2D55") + kleur("accent6", "5AC8FA")
      + kleur("hlink", "0C88FE") + kleur("folHlink", "AF52DE")
      + "</a:clrScheme><a:fontScheme name=\"Melo\"><a:majorFont>\(letters)</a:majorFont><a:minorFont>\(letters)</a:minorFont></a:fontScheme><a:fmtScheme name=\"Melo\">"
      + "<a:fillStyleLst>\(vulling)\(vulling)\(vulling)</a:fillStyleLst>"
      + "<a:lnStyleLst>" + String(repeating: "<a:ln w=\"6350\">\(vulling)</a:ln>", count: 3) + "</a:lnStyleLst>"
      + "<a:effectStyleLst>" + String(repeating: "<a:effectStyle><a:effectLst/></a:effectStyle>", count: 3) + "</a:effectStyleLst>"
      + "<a:bgFillStyleLst>\(vulling)\(vulling)\(vulling)</a:bgFillStyleLst></a:fmtScheme></a:themeElements></a:theme>"
    let n = diaData.count
    let presentatie = kopXml + "<p:presentation \(pNs) saveSubsetFonts=\"1\"><p:sldMasterIdLst><p:sldMasterId id=\"2147483648\" r:id=\"rId1\"/></p:sldMasterIdLst><p:sldIdLst>"
      + (0..<n).map { "<p:sldId id=\"\(256 + $0)\" r:id=\"rId\($0 + 10)\"/>" }.joined()
      + "</p:sldIdLst><p:sldSz cx=\"12192000\" cy=\"6858000\"/><p:notesSz cx=\"6858000\" cy=\"9144000\"/></p:presentation>"
    let pml = "application/vnd.openxmlformats-officedocument.presentationml"
    var onderdelen: [(String, Data)] = [
      ("[Content_Types].xml", soorten([("/ppt/presentation.xml", pml + ".presentation.main+xml"), ("/ppt/slideMasters/slideMaster1.xml", pml + ".slideMaster+xml"),
                                      ("/ppt/slideLayouts/slideLayout1.xml", pml + ".slideLayout+xml"), ("/ppt/theme/theme1.xml", "application/vnd.openxmlformats-officedocument.theme+xml"),
                                      ("/ppt/presProps.xml", pml + ".presProps+xml"), ("/ppt/viewProps.xml", pml + ".viewProps+xml"),
                                      ("/ppt/tableStyles.xml", pml + ".tableStyles+xml"), ("/docProps/core.xml", kernSoort)]
                                     + (1...n).map { ("/ppt/slides/slide\($0).xml", pml + ".slide+xml") })),
      ("_rels/.rels", relaties([("rId1", docRel + "/officeDocument", "ppt/presentation.xml"), ("rId2", kernRel, "docProps/core.xml")])),
      ("docProps/core.xml", eigenschappen(titel)),
      ("ppt/presentation.xml", Data(presentatie.utf8)),
      ("ppt/_rels/presentation.xml.rels", relaties([("rId1", docRel + "/slideMaster", "slideMasters/slideMaster1.xml"), ("rId2", docRel + "/theme", "theme/theme1.xml"),
                                                    ("rId3", docRel + "/presProps", "presProps.xml"), ("rId4", docRel + "/viewProps", "viewProps.xml"),
                                                    ("rId5", docRel + "/tableStyles", "tableStyles.xml")]
                                                   + (0..<n).map { ("rId\($0 + 10)", docRel + "/slide", "slides/slide\($0 + 1).xml") })),
      ("ppt/presProps.xml", Data((kopXml + "<p:presentationPr \(pNs)/>").utf8)),
      ("ppt/viewProps.xml", Data((kopXml + "<p:viewPr \(pNs)/>").utf8)),
      ("ppt/tableStyles.xml", Data((kopXml + #"<a:tblStyleLst xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" def="{5C22544A-7EE6-4342-B048-85BDC9FD1C3A}"/>"#).utf8)),
      ("ppt/slideMasters/slideMaster1.xml", Data(master.utf8)),
      ("ppt/slideMasters/_rels/slideMaster1.xml.rels", relaties([("rId1", docRel + "/slideLayout", "../slideLayouts/slideLayout1.xml"), ("rId2", docRel + "/theme", "../theme/theme1.xml")])),
      ("ppt/slideLayouts/slideLayout1.xml", Data(layout.utf8)),
      ("ppt/slideLayouts/_rels/slideLayout1.xml.rels", relaties([("rId1", docRel + "/slideMaster", "../slideMasters/slideMaster1.xml")])),
      ("ppt/theme/theme1.xml", Data(thema.utf8)),
    ]
    for (i, d) in diaData.enumerated() {
      onderdelen.append(("ppt/slides/slide\(i + 1).xml", d))
      onderdelen.append(("ppt/slides/_rels/slide\(i + 1).xml.rels", relaties([("rId1", docRel + "/slideLayout", "../slideLayouts/slideLayout1.xml")])))
    }
    return zip(onderdelen)
  }

  // MARK: Excel

  /// Talen met een komma als decimaalteken: daar is "1.250" duizend tweehonderdvijftig en is ; het scheidingsteken in csv.
  static var kommaTaal: Bool { ![MeloTaal.en, .ja, .ko, .zh].contains(MeloTaal.nu) }

  /// Een getal in een cel: "12,50", "€ 1.250,00", "15%", "3.5". Telefoonnummers ("0612…") en lange cijferreeksen blijven tekst.
  /// Stijl: 0 gewoon, 2 euro, 3 procent.
  static func getal(_ cel: String) -> (waarde: Double, stijl: Int)? {
    var t = cel.replacingOccurrences(of: "\u{00A0}", with: "").replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{202F}", with: "")
    var stijl = 0, deel = 1.0
    if t.hasPrefix("€") || t.hasSuffix("€") || t.hasPrefix("-€") { t = t.replacingOccurrences(of: "€", with: ""); stijl = 2 }
    else if t.hasSuffix("%") { t.removeLast(); stijl = 3; deel = 100 }
    if t.hasSuffix(",-") { t.removeLast(2) }
    guard !t.isEmpty, t.range(of: #"^-?[\d.,]+$"#, options: .regularExpression) != nil, t.contains(where: \.isNumber) else { return nil }
    let cijfers = t.filter(\.isNumber)
    if cijfers.count > 15 || (t.hasPrefix("0") && t.count > 1 && t.dropFirst().first?.isNumber == true) { return nil }
    let punt = t.lastIndex(of: "."), komma = t.lastIndex(of: ",")
    var schoon = t
    if let punt, let komma {
      schoon = punt > komma ? t.replacingOccurrences(of: ",", with: "") : t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
    } else if komma != nil {
      let duizend = t.range(of: #"^-?\d{1,3}(,\d{3})+$"#, options: .regularExpression) != nil && !kommaTaal
      schoon = duizend ? t.replacingOccurrences(of: ",", with: "") : t.replacingOccurrences(of: ",", with: ".")
    } else if punt != nil {
      let duizend = t.range(of: #"^-?\d{1,3}(\.\d{3})+$"#, options: .regularExpression) != nil && kommaTaal
      schoon = duizend ? t.replacingOccurrences(of: ".", with: "") : t
    }
    guard schoon.filter({ $0 == "." }).count <= 1, let w = Double(schoon) else { return nil }
    return (w / deel, stijl)
  }

  static func kolomLetter(_ i: Int) -> String {
    var n = i + 1, s = ""
    while n > 0 { let r = (n - 1) % 26; s = String(UnicodeScalar(65 + r)!) + s; n = (n - 1) / 26 }
    return s
  }

  /// Een .xlsx met één blad: de eerste rij vet en vast bovenaan, getallen als getal (zodat je kunt optellen), kolommen breed
  /// genoeg voor wat erin staat.
  static func xlsx(rijen: [[String]], blad: String) -> Data {
    let breed = rijen.map(\.count).max() ?? 0
    let kop = rijen.count > 1
    var cellen = ""
    for (i, r) in rijen.enumerated() {
      cellen += "<row r=\"\(i + 1)\">"
      for (k, c) in r.enumerated() where !c.isEmpty {
        let plek = kolomLetter(k) + "\(i + 1)"
        if !(kop && i == 0), let g = getal(c) {
          cellen += "<c r=\"\(plek)\"\(g.stijl > 0 ? " s=\"\(g.stijl)\"" : "")><v>\(g.waarde)</v></c>"
        } else {
          cellen += "<c r=\"\(plek)\" t=\"inlineStr\"\(kop && i == 0 ? " s=\"1\"" : "")><is><t xml:space=\"preserve\">\(xml(c))</t></is></c>"
        }
      }
      cellen += "</row>"
    }
    let breedtes = (0..<max(breed, 1)).map { k in min(60, max(8, (rijen.map { $0.indices.contains(k) ? $0[k].count : 0 }.max() ?? 8) + 2)) }
    let kolommen = "<cols>" + breedtes.enumerated().map { "<col min=\"\($0 + 1)\" max=\"\($0 + 1)\" width=\"\($1)\" customWidth=\"1\"/>" }.joined() + "</cols>"
    let vast = kop ? #"<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>"# : ""
    let sml = #"xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships""#
    let werkblad = kopXml + "<worksheet \(sml)>\(vast)\(kolommen)<sheetData>\(cellen)</sheetData></worksheet>"
    // Een bladnaam: hooguit 31 tekens, zonder [ ] : * ? / \.
    let naam = String(kaal(blad).filter { !"[]:*?/\\".contains($0) }.prefix(31)).trimmingCharacters(in: .whitespaces)
    let boek = kopXml + "<workbook \(sml)><sheets><sheet name=\"\(xml(naam.isEmpty ? "Melo" : naam))\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>"
    let stijlen = kopXml + #"<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><numFmts count="1"><numFmt numFmtId="164" formatCode="&quot;€&quot;\ #,##0.00"/></numFmts>"#
      + #"<fonts count="2"><font><sz val="12"/><name val="Helvetica Neue"/></font><font><b/><sz val="12"/><name val="Helvetica Neue"/></font></fonts>"#
      + #"<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>"#
      + #"<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="4"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/><xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/><xf numFmtId="10" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>"#
      + #"<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>"#
    let sml2 = "application/vnd.openxmlformats-officedocument.spreadsheetml"
    return zip([
      ("[Content_Types].xml", soorten([("/xl/workbook.xml", sml2 + ".sheet.main+xml"), ("/xl/worksheets/sheet1.xml", sml2 + ".worksheet+xml"), ("/xl/styles.xml", sml2 + ".styles+xml"), ("/docProps/core.xml", kernSoort)])),
      ("_rels/.rels", relaties([("rId1", docRel + "/officeDocument", "xl/workbook.xml"), ("rId2", kernRel, "docProps/core.xml")])),
      ("docProps/core.xml", eigenschappen(blad)),
      ("xl/workbook.xml", Data(boek.utf8)),
      ("xl/_rels/workbook.xml.rels", relaties([("rId1", docRel + "/worksheet", "worksheets/sheet1.xml"), ("rId2", docRel + "/styles", "styles.xml")])),
      ("xl/worksheets/sheet1.xml", Data(werkblad.utf8)),
      ("xl/styles.xml", Data(stijlen.utf8)),
    ])
  }

  /// Csv zoals Excel hem in deze taal verwacht: ; bij een komma als decimaalteken, anders ,; met BOM, zodat é en € goed blijven.
  static func csv(_ rijen: [[String]]) -> Data {
    let sep = kommaTaal ? ";" : ","
    let tekst = rijen.map { r in
      r.map { c in c.contains(sep) || c.contains("\"") || c.contains("\n") ? "\"" + c.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : c }.joined(separator: sep)
    }.joined(separator: "\r\n")
    return Data(("\u{FEFF}" + tekst + "\r\n").utf8)
  }

  // MARK: zip

  /// Een zip zonder compressie (methode 0): genoeg voor Office-bestanden, en zonder iets van buiten.
  static func zip(_ bestanden: [(String, Data)]) -> Data {
    var uit = Data(), centraal = Data()
    func le16(_ v: Int, _ d: inout Data) { d.append(contentsOf: [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)]) }
    func le32(_ v: UInt32, _ d: inout Data) { d.append(contentsOf: (0..<4).map { UInt8((v >> ($0 * 8)) & 0xFF) }) }
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute, .second], from: Date())
    let tijd = (c.hour ?? 0) << 11 | (c.minute ?? 0) << 5 | (c.second ?? 0) / 2
    let datum = max(0, (c.year ?? 2026) - 1980) << 9 | (c.month ?? 1) << 5 | (c.day ?? 1)
    for (naam, data) in bestanden {
      let n = Data(naam.utf8), crc = crc32(data), plek = UInt32(uit.count)
      le32(0x04034B50, &uit); le16(20, &uit); le16(0x0800, &uit); le16(0, &uit); le16(tijd, &uit); le16(datum, &uit)
      le32(crc, &uit); le32(UInt32(data.count), &uit); le32(UInt32(data.count), &uit); le16(n.count, &uit); le16(0, &uit)
      uit.append(n); uit.append(data)
      le32(0x02014B50, &centraal); le16(20, &centraal); le16(20, &centraal); le16(0x0800, &centraal); le16(0, &centraal); le16(tijd, &centraal); le16(datum, &centraal)
      le32(crc, &centraal); le32(UInt32(data.count), &centraal); le32(UInt32(data.count), &centraal); le16(n.count, &centraal)
      le16(0, &centraal); le16(0, &centraal); le16(0, &centraal); le16(0, &centraal); le32(0, &centraal); le32(plek, &centraal)
      centraal.append(n)
    }
    let begin = UInt32(uit.count)
    uit.append(centraal)
    le32(0x06054B50, &uit); le16(0, &uit); le16(0, &uit); le16(bestanden.count, &uit); le16(bestanden.count, &uit)
    le32(UInt32(centraal.count), &uit); le32(begin, &uit); le16(0, &uit)
    return uit
  }

  static let crcTabel: [UInt32] = (0..<256).map { i in
    (0..<8).reduce(UInt32(i)) { c, _ in c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1 }
  }
  static func crc32(_ d: Data) -> UInt32 {
    ~d.reduce(UInt32(0xFFFFFFFF)) { c, b in crcTabel[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
  }
}

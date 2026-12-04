// Toets voor Hulplijn.swift (sh toets-hulplijn.sh): per land de juiste hulplijn en het noodnummer, in elke taal van het
// vangnet, en nooit een leeg of verkeerd land. Zelfde bestand in melo-mac en melo-ios.
import Foundation

@main struct ToetsHulplijn {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") } }
  static func main() {
    let talen = ["nl", "de", "fr", "es", "en"]
    // De nummers uit de opdracht van 15 nov (VANGNET-LANDEN.md).
    let verwacht: [String: String] = ["NL": "0800-0113", "BE": "1813", "DE": "0800 111 0 111", "AT": "142", "CH": "143", "FR": "3114", "ES": "024",
                                      "IT": "02 2327 2327", "GB": "116 123", "IE": "116 123", "US": "988", "CA": "988", "DK": "70 201 201",
                                      "SE": "90101", "NO": "22 40 00 40", "PT": "213 544 545", "AU": "13 11 14"]
    for (land, nummer) in verwacht {
      check(Hulplijn.lijn(land)?.nummer == nummer, "lijn \(land)", "\(String(describing: Hulplijn.lijn(land)))")
      for t in talen {
        let z = Hulplijn.zin(land, taal: t)
        // Het nummer of de naam van de lijn staat in de zin (Frans in België: het Franstalige nummer, Canada 9-8-8).
        let kern = (t == "fr" && land == "BE") ? "0800 32 123" : ((t == "fr" || t == "en") && land == "CA") ? "9-8-8" : nummer
        check(z.contains(kern) || (land == "NL" && z.contains("113")), "zin \(land) \(t)", z)
        check(!Hulplijn.kort(land, taal: t).isEmpty, "kort \(land) \(t)")
      }
    }
    check(Hulplijn.lijn("nl") == Hulplijn.lijn("NL"), "kleine letters")
    // Noodnummers
    for l in ["NL", "BE", "DE", "AT", "CH", "FR", "ES", "IT", "GB", "IE", "DK", "SE", "NO", "PT", "TR", "PL"] { check(Hulplijn.nood(l) == "112", "112 in \(l)") }
    check(Hulplijn.nood("US") == "911" && Hulplijn.nood("CA") == "911" && Hulplijn.nood("AU") == "000", "911 en 000")
    check(Hulplijn.nood("JP") == "119" && Hulplijn.nood("KR") == "119" && Hulplijn.nood("CN") == "120" && Hulplijn.nood("VN") == "115", "Azië")
    check(Hulplijn.nood("BR") == nil, "onbekend land: geen gok")
    // Zonder eigen lijn (Turkije, Japan, Korea, China, Vietnam): zoek een lijn in je land, en het noodnummer.
    for l in ["TR", "JP", "KR", "CN", "VN", "BR"] {
      check(Hulplijn.lijn(l) == nil, "geen lijn \(l)")
      check(Hulplijn.zin(l, taal: "en") == "call or text a local crisis line", "zonder lijn en \(l)", Hulplijn.zin(l, taal: "en"))
      check(Hulplijn.zin(l, taal: "nl") == "een hulplijn in je land", "zonder lijn nl \(l)")
    }
    check(Hulplijn.noodZin("JP", taal: "en") == "call 119", "noodzin Japan", Hulplijn.noodZin("JP", taal: "en"))
    check(Hulplijn.noodZin("TR", taal: "nl") == "bel dan 112", "noodzin Turkije")
    check(Hulplijn.noodZin("BR", taal: "en") == "call your emergency number", "noodzin onbekend")
    // Geen regio op het toestel: het land van de taal; Engels zonder land.
    check(Hulplijn.zin("", taal: "nl") == "113 Zelfmoordpreventie, bel 0800-0113 of chat via 113.nl", "nl zonder regio", Hulplijn.zin("", taal: "nl"))
    check(Hulplijn.zin("", taal: "de") == "TelefonSeelsorge 0800 111 0 111", "de zonder regio")
    check(Hulplijn.zin("", taal: "fr") == "le 3114", "fr zonder regio")
    check(Hulplijn.zin("", taal: "en") == "call or text a local crisis line", "en zonder regio")
    check(Hulplijn.noodKaal("", taal: "nl") == "112" && Hulplijn.noodKaal("", taal: "en") == "your emergency number", "nood zonder regio")
    // Zoals het was in de gewone gevallen (geen verrassing voor wie al Melo gebruikt).
    check(Hulplijn.zin("NL", taal: "en") == "call 113 on 0800-0113 or chat at 113.nl", "NL en ongewijzigd")
    check(Hulplijn.zin("GB", taal: "en") == "call Samaritans on 116 123", "GB en ongewijzigd")
    check(Hulplijn.zin("US", taal: "en") == "call or text 988", "US en ongewijzigd")
    check(Hulplijn.kort("NL", taal: "nl") == "Praat erover: 113, dag en nacht.", "kort nl ongewijzigd")
    check(Hulplijn.kort("DE", taal: "de") == "Sprich darüber: 0800 111 0 111.", "kort de ongewijzigd")
    check(Hulplijn.kort("BE", taal: "nl") == "Praat erover: 1813, dag en nacht.", "kort nl in België: 1813", Hulplijn.kort("BE", taal: "nl"))
    check(Hulplijn.zin("BE", taal: "nl").contains("1813") && !Hulplijn.zin("BE", taal: "nl").contains("0800-0113"), "Nederlands in België: niet 113")
    check(Hulplijn.zin("IT", taal: "de") == "Telefono Amico 02 2327 2327", "Duits in Italië: Italiaans nummer", Hulplijn.zin("IT", taal: "de"))
    // "Dag en nacht" alleen waar dat klopt (17 nov, review P2-3): Portugal en Denemarken krijgen de uren.
    check(Hulplijn.kort("PT", taal: "nl") == "Praat erover: 213 544 545, elke dag 15:30–00:30.", "kort PT nl: de uren", Hulplijn.kort("PT", taal: "nl"))
    check(Hulplijn.kort("DK", taal: "en") == "Talk to someone: Livslinien 70 201 201, daily 11:00–05:00.", "kort DK en: de uren", Hulplijn.kort("DK", taal: "en"))
    for tl in talen { check(!Hulplijn.kort("PT", taal: tl).contains("dag en nacht") && !Hulplijn.kort("PT", taal: tl).contains("24") && !Hulplijn.kort("PT", taal: tl).contains("day and night"), "kort PT \(tl): niet dag en nacht", Hulplijn.kort("PT", taal: tl)) }
    for tl in talen { check(Hulplijn.zin("DK", taal: tl).contains("112"), "Denemarken \(tl): 112 altijd erbij", Hulplijn.zin("DK", taal: tl)) }
    // De talen zonder eigen tak (it, pt, da, …) via de vertaaltabel, niet in het Engels.
    for tl in ["it", "pt", "da", "sv", "nb", "tr", "ja", "ko", "zh", "vi"] {
      for (l, w) in [("IT", Hulplijn.zin("IT", taal: tl)), ("PT", Hulplijn.kort("PT", taal: tl)), ("BR", Hulplijn.zin("BR", taal: tl)), ("BR", Hulplijn.noodZin("BR", taal: tl))] {
        check(!w.lowercased().contains("call") && !w.contains("Talk to") && !w.contains("crisis line"), "\(tl) \(l) niet in het Engels", w)
      }
    }
    for tl in talen { check(Hulplijn.zin("PT", taal: tl).contains("112"), "Portugal \(tl): 112 altijd erbij", Hulplijn.zin("PT", taal: tl)) }
    for tl in talen { check(Hulplijn.zin("SE", taal: tl).contains("112") && Hulplijn.zin("SE", taal: tl).contains("90101"), "Zweden \(tl): 90101 en 112", Hulplijn.zin("SE", taal: tl)) }
    check(Hulplijn.lijn("NO")?.ook?.contains("116 123") == true && Hulplijn.lijn("DE")?.ook?.contains("116 123") == true, "116 123 in Noorwegen en Duitsland")
    // Wanneer open (17 nov): "dag en nacht" alleen waar dat klopt; Portugal en Denemarken met hun uren; onbekend land: niets beloven.
    check(Hulplijn.wanneer("NL", taal: "nl") == "dag en nacht" && Hulplijn.wanneer("NL", taal: "en") == "day and night" && Hulplijn.wanneer("DE", taal: "de") == "rund um die Uhr",
          "NL en DE: dag en nacht", Hulplijn.wanneer("NL", taal: "nl"))
    check(Hulplijn.wanneer("PT", taal: "nl") == "elke dag 15:30–00:30" && Hulplijn.wanneer("PT", taal: "en") == "daily 15:30–00:30", "PT: elke dag 15:30–00:30", Hulplijn.wanneer("PT", taal: "nl"))
    check(Hulplijn.wanneer("DK", taal: "nl") == "elke dag 11:00–05:00" && Hulplijn.wanneer("DK", taal: "de") == "täglich 11:00–05:00", "DK: elke dag 11:00–05:00", Hulplijn.wanneer("DK", taal: "nl"))
    for tl in ["nl", "en", "de", "fr", "es"] { check(!Hulplijn.wanneer("PT", taal: tl).contains("24") && !Hulplijn.wanneer("DK", taal: tl).contains("24") && !Hulplijn.wanneer("PT", taal: tl).contains("dag en nacht"), "PT/DK \(tl): niet dag en nacht", Hulplijn.wanneer("PT", taal: tl)) }
    check(Hulplijn.wanneer("XX", taal: "en").isEmpty && Hulplijn.kommaWanneer("XX", taal: "nl").isEmpty, "onbekend land: geen belofte")
    check(Hulplijn.kommaWanneer("NL", taal: "nl") == ", dag en nacht" && Hulplijn.kommaWanneer("PT", taal: "nl") == ", elke dag 15:30–00:30", "met komma")
    // De zinnen in MeloGesprek zeggen het niet meer vast: alles via Hulplijn.wanneer.
    if let g = try? String(contentsOfFile: "Gedeeld/MeloGesprek.swift", encoding: .utf8) {
      for vast in ["dag en nacht", "day and night", "rund um die Uhr", "24 h/24", "las 24 horas"] { check(!g.contains(vast), "MeloGesprek zegt niet vast '\(vast)'") }
    }
    print("toets-hulplijn: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

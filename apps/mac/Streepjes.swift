// Geen gedachtestreepjes in Melo's antwoorden (2 dec 2026: "Melo gebruikt de hele tijd van die AI-dashes in de
// antwoorden. —"). De prompt vraagt het (regelNL/regelEN in AltijdKluis.systeem en de OpenUI-prompt); dit vangnet haalt wat er
// toch doorkomt weg, vóór tonen en bewaren. Alleen tekst uit het model, ook de tekstvelden van OpenUI-kaarten
// (MeloUICatalogus.schoon). Codeblokken, inline code en URL's blijven zoals ze zijn.
// Vaste regels, in deze volgorde:
// 1. Een bereik tussen cijfers of tijden (10–12, 9:00 – 10:00): een gewoon koppelteken zonder spaties (10-12).
// 2. Een streepje als opsommingsteken aan het begin van een regel: "• " (de lijst blijft een lijst).
// 3. Een streepje aan het eind van een zin of regel: weg.
// 4. Elk ander streepje tussen zinsdelen, met of zonder spaties: ", " (altijd een komma).
// 5. Opruimen: geen dubbele spaties, geen ", ,", geen spatie vóór een komma, geen komma vóór . ! ? : ; of aan het begin van een regel.
// Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-streepjes.sh.
import Foundation

enum Streepjes {
  static let regelNL = "Gebruik nooit een gedachtestreepje (— of –). Gebruik een punt, een komma of een dubbele punt."
  static let regelEN = "Never use a dash (— or –) between parts of a sentence. Use a full stop, a comma or a colon."

  private static let streep = "[—–]"
  /// Wat niet verandert: codeblokken, inline code en URL's.
  private static let beschermd = try! NSRegularExpression(pattern: #"```[\s\S]*?(?:```|\z)|`[^`\n]*`|\b(?:https?://|www\.)[^\s<>()\[\]"']+"#)

  static func schoon(_ tekst: String) -> String {
    guard tekst.contains("—") || tekst.contains("–") else { return tekst }
    // Beschermde stukken tijdelijk vervangen door een merkteken (privé-tekens, gelden als woord).
    var stukken: [String] = []
    var t = ""
    var vanaf = tekst.startIndex
    for m in beschermd.matches(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)) {
      guard let r = Range(m.range, in: tekst) else { continue }
      t += tekst[vanaf..<r.lowerBound]
      t += "\u{E000}\(stukken.count)\u{E001}"
      stukken.append(String(tekst[r]))
      vanaf = r.upperBound
    }
    t += tekst[vanaf...]
    guard t.contains("—") || t.contains("–") else { return tekst }

    func vervang(_ patroon: String, _ door: String) { t = t.replacingOccurrences(of: patroon, with: door, options: .regularExpression) }
    vervang(#"(\d)[ \t]*"# + streep + #"+[ \t]*(?=\d)"#, "$1-")
    vervang(#"(?m)^([ \t]*)"# + streep + #"+[ \t]+"#, "$1• ")
    vervang(#"(?m)[ \t]*"# + streep + #"+[ \t]*(?=$|[.!?,;:)\]"'’”])"#, "")
    vervang(#"[ \t]*"# + streep + #"+[ \t]*"#, ", ")
    // Opruimen.
    vervang(#"[ \t]+,"#, ",")
    vervang(#",(?:[ \t]*,)+"#, ",")
    vervang(#",(?=[.!?:;])"#, "")
    vervang(#"(?m)^([ \t]*),[ \t]*"#, "$1")
    vervang(#"(?<=\S)[ \t]{2,}"#, " ")

    for (i, s) in stukken.enumerated() { t = t.replacingOccurrences(of: "\u{E000}\(i)\u{E001}", with: s) }
    return t
  }
}

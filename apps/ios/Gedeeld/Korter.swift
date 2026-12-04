// "Maak het korter" (15 nov 2026, geheugenronde W01: na "Schrijf mijn week" zei Melo alleen "Oké, ik zal het kort houden.").
// Een vervolg dat om een kortere versie vraagt, herschrijft het vorige antwoord echt korter. Het model mag het doen; de app kijkt
// na dat het echt korter is en niet alleen een bevestiging, anders kort de app het zelf in. Toets: toets-korter.sh.
import Foundation

enum Korter {
  private static let rx = try! NSRegularExpression(pattern: #"^(?:(?:kun je|kan je|wil je|graag|please|can you|could you|bitte)\s+)?(?:(?:maak|doe|schrijf|houd|hou|make|keep|mach|schreib)\s+(?:het|dat|dit|die|it|that|this|es|das)?\s*(?:wat|een beetje|nog|even|a bit|bit|etwas|noch)?\s*(?:korter|kort|shorter|short|kürzer)|(?:het|dat|dit|it|that)\s+(?:wat\s+|een beetje\s+)?(?:korter|shorter|kürzer)(?:\s+(?:maken|make|machen))?|korter(?: graag| alsjeblieft| aub)?|(?:in het kort|samenvatten|vat (?:het|dat|dit) samen|kort samengevat|tl;?dr|shorter|summari[sz]e (?:it|that)|kürzer|zusammenfassen))(?:\s+(?:alsjeblieft|aub|graag|please|bitte))?$"#, options: [.caseInsensitive])

  /// Vraagt dit (alleen) om een kortere versie van het vorige antwoord?
  static func vraag(_ t: String) -> Bool {
    let s = t.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: ".!?…")).trimmingCharacters(in: .whitespaces)
    guard !s.isEmpty, s.count < 60 else { return false }
    return rx.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
  }

  static func woorden(_ t: String) -> Int { t.split(whereSeparator: { $0.isWhitespace }).count }

  static let instructies = "Rewrite the given text so it is much shorter: keep only the facts that matter, in the same language and the same order. At most half the length. Output only the shorter text, no introduction and no comment."
  static func opdracht(_ vorig: String) -> String { "Make this shorter:\n\n" + vorig }

  /// Een bevestiging zonder inhoud ("Oké, ik zal het kort houden.").
  private static let alleenBevestiging = try! NSRegularExpression(pattern: #"(?i)\b(ik zal het kort|ik houd het kort|ik hou het kort|i'?ll keep it short|i will keep it short|ich halte es kurz|natuurlijk[,!]? hier|sure[,!]? here)\b"#)

  /// Is `nieuw` echt een kortere versie van `vorig`?
  static func goed(_ nieuw: String, vorig: String) -> Bool {
    let n = nieuw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !n.isEmpty, woorden(n) >= 3 else { return false }
    if alleenBevestiging.firstMatch(in: n, range: NSRange(n.startIndex..., in: n)) != nil, woorden(n) < 12 { return false }
    return Double(woorden(n)) <= Double(woorden(vorig)) * 0.7
  }

  /// De app kort zelf in: opeenvolgende regels "* **Dag**: hetzelfde" worden één regel ("Maandag 16 t/m vrijdag 20 november:
  /// Werk van 08:00 tot 22:00."), andere regels alleen hun eerste zin, en hooguit ongeveer de helft van de woorden.
  static func inkorten(_ vorig: String) -> String {
    struct Rij { var labels: [String]; var waarde: String }
    var stukken: [(rij: Rij?, tekst: String?)] = []
    for r in vorig.components(separatedBy: "\n") {
      let regel = r.trimmingCharacters(in: .whitespaces)
      if regel.isEmpty { continue }
      let zonder = regel.replacingOccurrences(of: #"^[*\-•]\s*"#, with: "", options: .regularExpression).replacingOccurrences(of: "**", with: "")
      if regel.range(of: #"^[*\-•]"#, options: .regularExpression) != nil, let d = zonder.range(of: ": ") {
        let label = String(zonder[..<d.lowerBound]), waarde = String(zonder[d.upperBound...])
        if let laatste = stukken.last?.rij, laatste.waarde == waarde {
          stukken[stukken.count - 1].rij!.labels.append(label)
        } else { stukken.append((Rij(labels: [label], waarde: waarde), nil)) }
      } else {
        var t = zonder
        if let p = t.range(of: #"(?<=[.!?])\s"#, options: .regularExpression) { t = String(t[..<p.lowerBound]) }
        stukken.append((nil, t))
      }
    }
    func lijst(_ l: [String]) -> String {
      guard l.count > 1 else { return l.first ?? "" }
      if l.count >= 3 { return l[0] + L(" t/m ", " to ", " bis ") + l[l.count - 1].lowercased() }
      return l.joined(separator: L(" en ", " and ", " und "))
    }
    var regels: [String] = []
    for st in stukken {
      if let r = st.rij { regels.append("• " + lijst(r.labels) + ": " + r.waarde) }
      else if let t = st.tekst, !t.hasSuffix(":") { regels.append(t) }
    }
    let doel = max(12, woorden(vorig) / 2)
    var uit: [String] = [], n = 0
    for r in regels { let w = woorden(r); if n + w > doel, !uit.isEmpty { break }; uit.append(r); n += w }
    return uit.joined(separator: "\n")
  }
}

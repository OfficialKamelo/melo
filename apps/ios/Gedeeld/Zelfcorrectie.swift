// Zelfcorrectie.swift — "morgen een presentatie oh nee zet in mijn agenda dat ik volgende week dinsdag om 10:00 een presentatie
// moet geven" (23 nov, spraakbericht): wie zichzelf verbetert, bedoelt wat erna komt. Melo neemt het deel na de laatste
// verbetering ("oh nee", "nee wacht", "ik bedoel", "no wait", "I mean", "nein warte", "ich meine"), als daar genoeg staat.
// Vaste regels, geen model; gedeeld tussen iPhone en Mac.
import Foundation

enum Zelfcorrectie {
  private static let teken = try! NSRegularExpression(pattern:
    #"(?<!\p{L})(?:oh nee|o nee|nee wacht|wacht nee|nee sorry|sorry nee|nee,? ik bedoel|sorry,? ik bedoel|ik bedoel|of nee|oh no|no wait|wait no|sorry,? i mean|no,? i mean|i mean|actually no|oh nein|nein warte|warte nein|nein,? ich meine|ich meine|oh non|non attends|je veux dire|oh no|no espera|quiero decir|no aspetta|cioè no|voglio dire)(?!\p{L})[\s,.:;!-]*"#,
    options: [.caseInsensitive])

  /// Het deel na de laatste verbetering, of de tekst zoals hij was.
  static func laatste(_ t: String) -> String {
    let r = NSRange(t.startIndex..., in: t)
    guard let m = teken.matches(in: t, range: r).last, let eind = Range(m.range, in: t) else { return t }
    // Er moet iets vóór staan dat verbeterd wordt: "Oh nee, ik ben mijn sleutels kwijt" is een uitroep, geen verbetering.
    guard t[..<eind.lowerBound].split(whereSeparator: \.isWhitespace).count >= 2 else { return t }
    let rest = t[eind.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
    // Genoeg om iets mee te doen: minstens drie woorden. Anders ("…, ik bedoel ja") de hele zin.
    guard rest.split(whereSeparator: \.isWhitespace).count >= 3 else { return t }
    return rest.prefix(1).uppercased() + rest.dropFirst()
  }
}

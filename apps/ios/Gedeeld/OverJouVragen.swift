// Vragen aan Over jou die de app zelf beantwoordt (8 nov 2026). Op de iPhone van Robin (5 nov) en in de simulator (8 nov):
// "Onthoud dat mijn lievelingsfruit mango is" kwam wel in over-jou.txt, maar "Wat is mijn lievelingsfruit?" gaf "Daar kan ik
// nu niet goed op antwoorden": het model nam de verborgen achtergrond letterlijk over en de lekcontrole ving dat. En "Vergeet
// mijn lievelingsfruit" deed niets: wissen kon alleen door te vegen in Over jou. Nu antwoordt de app zelf, uit je eigen woorden.
// Toets: sh toets-overjou.sh
import Foundation

enum OverJouVragen {
  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func groep(_ r: NSRegularExpression, _ t: String, _ n: Int) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: n), in: t) else { return nil }
    return String(t[g])
  }

  /// "Wat is mijn lievelingsfruit?", "Hoe heet mijn dochter?", "What's my favourite fruit?", "Wie heißt meine Tochter?"
  static let herinner = rx(#"^\s*(?:weet je (?:nog )?|do you (?:still )?know |weißt du (?:noch )?)?(?:wat|wie|waar|hoe|what|who|where|was|wer|wo)(?:'s)?\s+(?:is|zijn|heet|heten|woont|werkt|is|are|heißt|ist|sind|wohnt|arbeitet)?\s*(?:mijn|m'n|my|mein|meine|meinen|meiner)\s+(.{3,60}?)\s*(?:ook alweer|again|nochmal|noch mal)?\s*\??\s*$"#)
  /// "Vergeet mijn lievelingsfruit", "Vergeet dat ik in Breda woon", "Forget my favourite fruit", "Vergiss meine Adresse"
  static let vergeet = rx(#"^\s*(?:vergeet|forget|vergiss)\s+(?:dat\s+|that\s+|dass\s+|het\s+|alsjeblieft\s+|please\s+|bitte\s+)*(.{3,80}?)\s*[.!]?\s*$"#)

  /// Het onderwerp van een herinnervraag ("lievelingsfruit"), of nil.
  static func onderwerp(_ t: String) -> String? { groep(herinner, t, 1) }
  /// Wat er vergeten moet worden ("mijn lievelingsfruit"), of nil. "Vergeet alles" hoort bij de knop in Over jou.
  static func teVergeten(_ t: String) -> String? {
    // "Vergeet het maar", "forget it", "vergeet deze vraag": geen feit om te wissen.
    guard let w = groep(vergeet, t, 1), !["alles", "everything", "alles was du weißt", "het", "it", "dat", "that"].contains(w.lowercased()), !kern(w).isEmpty else { return nil }
    return w
  }

  /// Woorden die ertoe doen (4+ letters), zonder mijn/my en vulwoorden.
  static func kern(_ t: String) -> Set<String> {
    let weg: Set<String> = ["mijn", "jouw", "your", "mein", "meine", "meinen", "dein", "deine", "over", "about", "über", "alsjeblieft", "please", "bitte", "alweer", "again",
                           "maar", "even", "gewoon", "deze", "vraag", "mind", "about", "never", "egal", "frage", "diese"]
    return Set(t.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count >= 4 && !weg.contains($0) })
  }
  /// De feiten die over dit onderwerp gaan: een kernwoord gedeeld (ook "dochter" in "dochters").
  static func feiten(over onderwerp: String, in feiten: [String]) -> [String] {
    let k = kern(onderwerp)
    guard !k.isEmpty else { return [] }
    return feiten.filter { f in let w = kern(f); return k.contains { o in w.contains { $0 == o || ($0.hasPrefix(o) && o.count >= 5) || (o.hasPrefix($0) && $0.count >= 5) } } }
  }

  /// Het antwoord op een herinnervraag uit de feiten, of nil (dan gaat de vraag naar het model zoals altijd).
  static func antwoord(_ t: String, feiten f: [String]) -> String? {
    guard let o = onderwerp(t) else { return nil }
    let gevonden = feiten(over: o, in: f)
    guard !gevonden.isEmpty else { return nil }
    let lijst = gevonden.map { "«" + $0 + "»" }.joined(separator: L(" en ", " and ", " und "))
    return L("Dat zei je me eerder: \(lijst)", "You told me earlier: \(lijst)", "Das hast du mir gesagt: \(lijst)")
  }

  static func vergeten(_ wat: [String]) -> String {
    let lijst = wat.map { "«" + $0 + "»" }.joined(separator: L(" en ", " and ", " und "))
    return L("Vergeten: \(lijst). Het staat niet meer in Over jou.", "Forgotten: \(lijst). It's no longer in About you.", "Vergessen: \(lijst). Es steht nicht mehr in Über dich.")
  }
  static func nietsGevonden(_ wat: String) -> String {
    L("Ik vind niets over \"\(wat)\" in Over jou. Kijk in Instellingen → Over jou wat ik onthoud.",
      "I can't find anything about \"\(wat)\" in About you. See what I remember in Settings → About you.",
      "Ich finde nichts zu \"\(wat)\" in Über dich. Was ich mir merke, steht unter Einstellungen → Über dich.")
  }
  static let nietGewist = L("Goed, ik laat het staan.", "Okay, I'll keep it.", "Gut, ich lasse es stehen.")

  /// "Mijn lievelingsfruit mango is." (zo kwam "Onthoud dat mijn lievelingsfruit mango is" erin) → "Mijn lievelingsfruit is mango."
  /// Bij een bijzin met "mijn/my/mein" staat het werkwoord achteraan; dat gaat terug naar de tweede plek na het onderwerp.
  static func woordvolgorde(_ f: String) -> String {
    var w = f.split(separator: " ").map(String.init)
    guard w.count >= 4, ["mijn", "m'n", "mein", "meine"].contains(w[0].lowercased()) else { return f }
    let punt = w[w.count - 1].last.map { ".!?".contains($0) } == true ? String(w[w.count - 1].last!) : ""
    let laatste = punt.isEmpty ? w[w.count - 1] : String(w[w.count - 1].dropLast())
    guard ["is", "zijn", "heet", "heten", "woont", "werkt", "ist", "sind", "heißt", "wohnt", "arbeitet"].contains(laatste.lowercased()) else { return f }
    w.removeLast()
    w.insert(laatste, at: 2)
    return w.joined(separator: " ") + (punt.isEmpty ? "." : punt)
  }
}

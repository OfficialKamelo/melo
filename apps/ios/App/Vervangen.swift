// Over jou vervangt wat niet meer klopt (14 nov 2026: "als dat werkt dan moeten we daarmee verder").
// Het idee komt uit MemLite (MIT, github.com/Ritiky23/memlite), hier opnieuw gebouwd zonder hun code:
// - Spreekt een nieuw feit een ouder feit tegen ("Ik drink graag koffie" in maart, "Ik drink eigenlijk liever thee" in juni),
//   dan gaat het oude naar Eerder, met een verwijzing naar het nieuwe, de datum en de reden. De AI ziet alleen wat nu geldt.
// - Feiten uit een gesprek zakken met de tijd in rang. Past niet alles in het budget, dan vallen de oudste het eerst weg.
//   Wat je zelf liet onthouden, je naam, woonplaats, werk en leeftijd zakken niet.
// MemLite vindt een vervanging met een vector (cosinus >= 0,85) plus een zelfde onderwerp. Melo doet dat ook, met
// EmbeddingGemma als die geladen is (`gelijkenis`), en daarnaast met regels in drie talen die zonder model werken:
// zelfde soort (woonplaats, werk, naam, leeftijd), zelfde lievelings-/voorkeursonderwerp, ontkenning omgedraaid
// ("Ik eet geen vlees" → "Ik eet weer vlees"), of rechtgezet ("eigenlijk", "inmiddels", "niet meer").
// Sinds 14 nov (middag) beslist Gemma 4 E4B twijfelgevallen als het al geladen is: "kunnen beide tegelijk waar zijn?"
// (oordeelVraag); nooit bij kinderen, familie of namen (magOordelen). Zie VERVANGEN.md.
// Alleen Foundation: hetzelfde bestand staat in melo-ios (Gedeeld/) en melo-mac. Getoetst met toets-vervangen.sh.
import Foundation

enum Vervangen {
  /// Waarom een feit is vervangen. Staat bij het oude feit in Eerder ("waarom denkt Melo dat?").
  enum Reden: String, CaseIterable, Codable, Sendable {
    case zelfdeSoort = "zelfde soort"         // woonplaats, werk, naam, leeftijd: daar heb je er één van
    case zelfdeOnderwerp = "zelfde onderwerp" // lievelingskleur, wat je liever drinkt
    case omgedraaid = "omgedraaid"            // "geen" of "niet" erbij of eraf
    case rechtgezet = "rechtgezet"            // "eigenlijk", "inmiddels", "niet meer"
    case lijktOp = "lijkt op"                 // EmbeddingGemma: bijna dezelfde zin over hetzelfde onderwerp (staat uit)
    case tegenspraak = "tegenspraak"          // Gemma: deze twee kunnen niet allebei waar zijn (oordeel, 14 nov)
    case samengevoegd = "samengevoegd"        // met verwante feiten één zin geworden (Samenvoegen.swift, 14 nov)

    var uitleg: String {
      switch self {
      case .zelfdeSoort: L("Daar heb je er maar één van", "You only have one of these", "Davon hast du nur eins")
      case .zelfdeOnderwerp: L("Zelfde onderwerp, nieuw antwoord", "Same topic, new answer", "Gleiches Thema, neue Antwort")
      case .omgedraaid: L("Je zei het omgekeerde", "You said the opposite", "Du hast das Gegenteil gesagt")
      case .rechtgezet: L("Je zette het recht", "You corrected it", "Du hast es korrigiert")
      case .lijktOp: L("Bijna dezelfde zin, met iets anders erin", "Almost the same sentence, with something new", "Fast derselbe Satz, mit etwas Neuem")
      case .tegenspraak: L("Volgens Melo kan dit niet allebei waar zijn", "Melo saw these can't both be true", "Laut Melo kann nicht beides stimmen")
      case .samengevoegd: L("Samengevoegd met wat erbij hoort", "Merged with what belongs with it", "Mit Zugehörigem zusammengeführt")
      }
    }
  }

  // MARK: verval

  /// Halveringstijd in dagen, of nil (zakt niet). Feiten uit een gesprek zakken het snelst; wat je zelf liet onthouden niet.
  /// `kort`: iets wat maar een tijdje geldt (Ophalen.kortlevend: zwanger, voorlopig, examen): dat zakt snel, ook als je het
  /// zelf liet onthouden.
  static func halfwaarde(bron: String?, soort: String?, kort: Bool = false) -> Double? {
    if soort != nil { return nil }
    if kort { return bron == "zelf" ? 90 : 45 }
    switch bron {
    case "zelf": return nil
    case "overnemen": return 365
    default: return 180   // gesprek, of een feit van vóór 22 okt zonder bron
    }
  }
  static func belang(bron: String?) -> Double {
    switch bron { case "zelf": 1.0; case "overnemen": 0.8; default: 0.7 }
  }
  /// De rang van een feit nu: belang × ½^(dagen / halfwaarde). `datum`: wanneer je het zei of het laatst herhaalde.
  static func rang(datum: Date, bron: String?, soort: String?, kort: Bool = false, nu: Date = Date()) -> Double {
    let b = belang(bron: bron)
    guard let h = halfwaarde(bron: bron, soort: soort, kort: kort) else { return b }
    let dagen = max(0, nu.timeIntervalSince(datum) / 86_400)
    return b * pow(0.5, dagen / h)
  }
  /// Onder deze rang gaat een feit niet meer mee naar de AI (het blijft wel in Over jou staan): een kortlevend feit uit een
  /// gesprek na zo'n 4 maanden, een gewoon feit uit een gesprek na zo'n 17 maanden.
  static let vervaagd = 0.1

  // MARK: vervangen

  /// Gelijkenis vanaf hier telt als "lijkt op", als het onderwerp ook gelijk is (zoals MemLite). Staat uit: gemeten op 14 nov
  /// gaven "Ik eet geen vis"/"Ik eet geen vlees" 0,905 en "Ik ben getrouwd"/"Ik ben vrijgezel" 0,631. Geen drempel werkt.
  nonisolated(unsafe) static var drempel: Float = 2   // uit (14 nov): EmbeddingGemma scheidt tegenspraak niet van verwant, zie VERVANGEN.md

  /// Vervangt `nieuw` het oudere feit `oud`? Geeft de reden, of nil (dan blijven ze allebei).
  /// `soort`: de eenmalige soort van een feit (Geheugen.eenmalig). `gelijkenis`: cosinus van de twee vectoren, als die er zijn.
  static func vervangt(_ nieuw: String, _ oud: String, soort: (String) -> String? = { _ in nil }, gelijkenis: Float? = nil) -> Reden? {
    let n = tekens(nieuw), o = tekens(oud)
    guard !n.isEmpty, !o.isEmpty, n != o else { return nil }
    // Een herhaling is geen vervanging ("Ik woon in Breda" en "ik woon in Breda.").
    let nk = kern(n), ok = kern(o)
    let ontkendN = ontkend(n), ontkendO = ontkend(o)
    if nk == ok && ontkendN == ontkendO { return nil }
    // Iets erbij ("ook", "daarnaast") vervangt niets: "Ik speel inmiddels ook piano" naast "Ik speel gitaar".
    if !Set(n).isDisjoint(with: erbij) { return nil }

    if let s = soort(nieuw), s == soort(oud) { return .zelfdeSoort }
    let samen = nk.intersection(ok)
    // Een voorkeur ("ik drink liever…") alleen met "eigenlijk"/"inmiddels" of nog een gedeeld woord: "Ik krijg liever geen
    // lijstjes" en "Ik krijg liever korte antwoorden" gelden allebei.
    if let a = onderwerp(n), a == onderwerp(o), !a.hasPrefix("v:") || rechtzetting(n) || samen.count >= 2 { return .zelfdeOnderwerp }
    let jaccard = Double(samen.count) / Double(max(1, nk.union(ok).count))
    if ontkendN != ontkendO && !samen.isEmpty && jaccard >= 0.6 { return .omgedraaid }
    let zelfdeKop = kop(n) != nil && kop(n) == kop(o)
    if zelfdeKop && rechtzetting(n) && !samen.isEmpty && (samen.count >= 2 || !bezittelijk.contains(n[0])) { return .rechtgezet }
    // Zoals MemLite: de vectoren lijken sterk op elkaar én het gaat over hetzelfde (zelfde begin, of een gedeeld woord).
    if let g = gelijkenis, g >= drempel, zelfdeKop || samen.contains(where: { $0.count >= 4 }) { return .lijktOp }
    return nil
  }

  /// Een twijfelgeval om EmbeddingGemma voor te vragen: zelfde begin ("ik drink", "mijn zus") of een gedeeld inhoudswoord.
  /// Zonder vector of zonder twijfelgeval blijft het bij de regels.
  static func twijfel(_ nieuw: String, _ oud: String) -> Bool {
    let n = tekens(nieuw), o = tekens(oud)
    guard !n.isEmpty, !o.isEmpty, Set(n).isDisjoint(with: erbij) else { return false }
    return (kop(n) != nil && kop(n) == kop(o)) || kern(n).intersection(kern(o)).contains { $0.count >= 4 }
  }

  // MARK: oordeel van Gemma

  /// Mag Gemma dit twijfelgeval beoordelen? Niet als een van de twee over een kind, familielid of partner gaat, of een naam
  /// noemt. Meting 14 nov (toets-vervangen-oordeel.swift): Gemma zag een tweede zoon of dochter als vervanging ("Mijn zoon
  /// heet Daan" na "Mijn zoon heet Bram", "Ich habe eine Tochter" na "Ich habe einen Sohn"); daar beslist alleen een regel.
  static func magOordelen(_ nieuw: String, _ oud: String) -> Bool {
    guard twijfel(nieuw, oud) else { return false }
    let woorden = Set(tekens(nieuw)).union(tekens(oud))
    return woorden.isDisjoint(with: mensen) && woorden.isDisjoint(with: naamWoorden)
  }
  static let mensen: Set<String> = ["kind", "kinderen", "zoon", "zonen", "dochter", "dochters", "broer", "zus", "zussen", "broers",
    "moeder", "vader", "opa", "oma", "man", "vrouw", "partner", "vriend", "vriendin", "neef", "nicht",
    "child", "children", "son", "sons", "daughter", "daughters", "brother", "sister", "mother", "father", "husband", "wife",
    "boyfriend", "girlfriend", "kinder", "sohn", "söhne", "tochter", "töchter", "bruder", "schwester", "mutter", "vater",
    "mann", "frau", "freund", "freundin"]
  static let naamWoorden: Set<String> = ["heet", "heten", "named", "called", "heißt", "heisst"]

  /// De vraag aan Gemma, omgekeerd gesteld ("kan het allebei waar zijn?"). Meting 14 nov: zo 33/35 en op 40 nieuwe paren
  /// 36/40 (alleen kinderen fout, zie magOordelen); de vraag "klopt het oude niet meer?" gaf 25/35 met 10 ten onrechte vervangen.
  static let oordeelInstructies = "You keep a list of facts a person told about themselves. Given an OLD fact and a NEW statement by the same person: can both be true about this person at the same moment? Having more than one pet, child, hobby, allergy, illness or dislike is normal. Answer only YES or NO."
  static func oordeelVraag(oud: String, nieuw: String) -> String { "OLD: \"\(oud)\"\nNEW: \"\(nieuw)\"\nCan both be true at the same moment?" }
  /// NO (kan niet allebei waar zijn) = vervangen.
  static func vervangtVolgensOordeel(_ antwoord: String) -> Bool {
    antwoord.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).uppercased().hasPrefix("NO")
  }

  /// Cosinus van twee vectoren (EmbeddingGemma). 0 bij een lege of ongelijke vector.
  static func cosinus(_ a: [Float], _ b: [Float]) -> Float {
    guard a.count == b.count, !a.isEmpty else { return 0 }
    var ab: Float = 0, aa: Float = 0, bb: Float = 0
    for i in a.indices { ab += a[i] * b[i]; aa += a[i] * a[i]; bb += b[i] * b[i] }
    return aa > 0 && bb > 0 ? ab / (aa.squareRoot() * bb.squareRoot()) : 0
  }

  // MARK: woorden

  /// Kleine letters, losse woorden; "don't" wordt "do not".
  static func tekens(_ t: String) -> [String] {
    let s = t.lowercased().replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "n't", with: " not")
      .replacingOccurrences(of: "'m", with: " am").replacingOccurrences(of: "'d", with: " would")
    return s.split { !$0.isLetter && !$0.isNumber }.map(String.init)
  }
  static func ontkend(_ w: [String]) -> Bool { !Set(w).isDisjoint(with: ontkenningen) }
  static func rechtzetting(_ w: [String]) -> Bool {
    let s = " " + w.joined(separator: " ") + " "
    return rechtzettingen.contains { s.contains(" " + $0 + " ") } || (ontkend(w) && !Set(w).isDisjoint(with: ["meer", "anymore", "mehr"]))
  }
  /// De woorden die iets zeggen: zonder lidwoorden, voornaamwoorden, hulpwerkwoorden, ontkenning en "eigenlijk".
  static func kern(_ w: [String]) -> Set<String> {
    Set(w).subtracting(stopwoorden).subtracting(ontkenningen).subtracting(markeerwoorden)
  }
  /// Het begin van een uitspraak: "ik drink", "mijn zus", "i drink". Alleen als de zin met ik/mijn/I/my/ich/mein begint.
  static func kop(_ w: [String]) -> String? {
    guard w.count >= 2, (ikWoorden.union(bezittelijk)).contains(w[0]) else { return nil }
    // "I would rather drink…": sla hulpwerkwoorden over, zodat het werkwoord telt.
    let rest = w.dropFirst().filter { !["would", "do", "does", "not", "really"].contains($0) }
    guard let tweede = rest.first else { return nil }
    let eerste = ikWoorden.contains(w[0]) ? "ik" : "mijn"
    return eerste + " " + tweede
  }
  /// Een onderwerp waar je één antwoord op hebt: je lievelingsX, wat je liever doet. Of nil.
  static func onderwerp(_ w: [String]) -> String? {
    let z = w.joined(separator: " ")
    for re in onderwerpRe {
      if let m = re.firstMatch(in: z, range: NSRange(z.startIndex..., in: z)), let r = Range(m.range(at: 1), in: z) {
        return (re.pattern.contains("liever") || re.pattern.contains("rather") ? "v:" : "") + String(z[r])
      }
    }
    return nil
  }

  static let ikWoorden: Set<String> = ["ik", "i", "ich", "we", "wij", "wir"]
  static let bezittelijk: Set<String> = ["mijn", "my", "mein", "meine", "meinen", "meiner", "onze", "ons", "our", "unser", "unsere"]
  static let ontkenningen: Set<String> = ["geen", "niet", "nooit", "niks", "niets", "no", "not", "never", "kein", "keine", "keinen", "nicht", "nie", "niemals"]
  static let erbij: Set<String> = ["ook", "daarnaast", "bovendien", "also", "too", "additionally", "auch", "außerdem", "zusätzlich", "ebenfalls"]
  static let rechtzettingen = ["eigenlijk", "inmiddels", "tegenwoordig", "intussen", "voortaan", "sinds kort", "vanaf nu", "toch",
                               "actually", "nowadays", "these days", "no longer", "from now on", "instead", "recently",
                               "eigentlich", "inzwischen", "mittlerweile", "seit kurzem", "ab jetzt", "nicht mehr", "doch"]
  static let markeerwoorden: Set<String> = ["eigenlijk", "inmiddels", "tegenwoordig", "intussen", "voortaan", "sinds", "kort", "vanaf",
    "toch", "nu", "weer", "meer", "liever", "graag", "het", "liefst", "actually", "nowadays", "these", "days", "longer", "from", "now",
    "on", "instead", "recently", "anymore", "again", "rather", "prefer", "like", "eigentlich", "inzwischen", "mittlerweile", "seit",
    "kurzem", "ab", "jetzt", "doch", "mehr", "wieder", "lieber", "gerne", "gern"]
  static let stopwoorden: Set<String> = ["ik", "i", "ich", "we", "wij", "wir", "mijn", "my", "mein", "meine", "meinen", "meiner", "onze", "ons",
    "our", "unser", "unsere", "me", "mij", "mich", "mir", "ben", "is", "zijn", "am", "are", "was", "bin", "ist", "sind", "heb", "heeft",
    "have", "has", "habe", "hat", "een", "de", "het", "a", "an", "the", "ein", "eine", "einen", "der", "die", "das", "dem", "den", "en",
    "and", "und", "van", "of", "von", "in", "op", "te", "aan", "at", "to", "zu", "bij", "met", "with", "mit", "voor", "for", "für",
    "dat", "that", "dass", "er", "would", "do", "does", "really", "heel", "erg", "very", "sehr", "zo", "so", "elke", "every", "jeden", "jede"]
  /// "mijn lievelingskleur is", "mijn favoriete film", "my favourite colour", "meine Lieblingsfarbe", en "ik drink liever".
  static let onderwerpRe: [NSRegularExpression] = [
    "^(?:mijn|my|mein|meine) (?:favoriete |favorite |favourite |lievelings ?|lieblings ?)(\\p{L}+)",
    "^(?:mijn|my|mein|meine) (lievelings\\p{L}+|lieblings\\p{L}+)",
    "^(?:ik|ich) (\\p{L}+) (?:\\p{L}+ )?(?:liever|het liefst|lieber|am liebsten)(?!\\p{L})",
    "^i (?:\\p{L}+ )?(?:would rather|prefer to) (\\p{L}+)",
  ].map { try! NSRegularExpression(pattern: $0, options: [.caseInsensitive]) }
}

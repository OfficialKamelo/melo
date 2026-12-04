// EerderZoeken.swift — Melo zoekt in je eerdere gesprekken als je ernaar verwijst (22 nov 2026, 20 nov: "dat melo
// context begrijpt, dingen opzoekt in gesprekken etc"). Alleen op dit toestel: de app geeft de bewaarde gesprekken (Bewaard op de
// iPhone, de gesprekken op de Mac), hier wordt alleen gekozen welk gesprek past. Geen model, geen netwerk.
// Wanneer: een vraag die terugverwijst ("weet je nog", "vorige keer", "remember", in 15 talen). Welk gesprek: de meeste
// gedeelde woorden met de vraag, anders het nieuwste. De regels gaan als achtergrond mee met de vraag (zoals Over jou), zodat
// ook een vervolgvraag in dezelfde sessie ze nog ziet.
import Foundation

struct EerderGesprek: Sendable {
  var datum: Date
  var regels: [(ik: Bool, tekst: String)]
}

enum EerderZoeken {
  /// De bewaarde gesprekken, nieuwste eerst, zonder het gesprek van nu. Nil: niets bewaard (of het toetsenbord).
  @MainActor static var bron: (@MainActor () -> [EerderGesprek])?

  /// Verwijst de vraag terug naar een eerder gesprek?
  static func verwijstTerug(_ vraag: String) -> Bool {
    vraag.range(of: terug, options: [.regularExpression, .caseInsensitive]) != nil
  }

  private static let terug = #"weet je nog|vorige keer|laatst zei|toen zei|had je me|je zei toen|eerder gesprek|\bremember\b|last time|you told me|you said|we talked|earlier chat|erinnerst du|letztes mal|du hast mir|tu te souviens|la dernière fois|tu m'as dit|recuerdas|te acuerdas|la última vez|me dijiste|ti ricordi|l'ultima volta|mi avevi|lembra|da última vez|você me disse|husker du|sidste gang|du sagde|minns du|förra gången|du sa |forrige gang|hatırlıyor|geçen sefer|bana söyle|覚えて|前回|この前|기억|지난번|记得|上次|nhớ không|lần trước|bạn đã nói"#

  /// De achtergrond bij een vraag die terugverwijst, of nil.
  @MainActor static func hint(_ vraag: String, nu: Date = Date()) -> String? {
    guard verwijstTerug(vraag), let lijst = bron?(), !lijst.isEmpty else { return nil }
    let woorden = Set(sleutels(vraag))
    let beste = lijst.enumerated().max { a, b in
      let sa = score(a.element, woorden), sb = score(b.element, woorden)
      return sa == sb ? a.offset > b.offset : sa < sb   // gelijk: de nieuwste (eerste in de lijst)
    }?.element ?? lijst[0]
    let dagen = max(0, Calendar.current.dateComponents([.day], from: beste.datum, to: nu).day ?? 0)
    let regels = beste.regels.suffix(8).map { ($0.ik ? "User: " : "Melo: ") + ($0.tekst.count > 500 ? String($0.tekst.prefix(500)) + "…" : $0.tekst) }
    return "(Background from the user: an earlier chat from \(dagen) day\(dagen == 1 ? "" : "s") ago. Use it to answer and keep numbers and names exactly as written there. Don't say you can't see earlier chats.\n"
      + regels.joined(separator: "\n") + ")"
  }

  private static func score(_ g: EerderGesprek, _ woorden: Set<String>) -> Int {
    guard !woorden.isEmpty else { return 0 }
    let tekst = Set(g.regels.flatMap { sleutels($0.tekst) })
    return woorden.intersection(tekst).count
  }

  /// Woorden van 3 tekens of meer, klein, zonder leestekens. Ook losse CJK-tekens (daar zijn geen spaties).
  static func sleutels(_ t: String) -> [String] {
    let klein = t.lowercased()
    var uit = klein.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count >= 3 && !stop.contains($0) }
    uit += klein.unicodeScalars.filter { (0x4E00...0x9FFF).contains($0.value) || (0xAC00...0xD7AF).contains($0.value) }.map { String($0) }
    return uit
  }
  private static let stop: Set<String> = ["wat", "hoe", "het", "een", "van", "nog", "had", "heb", "toen", "weet", "you", "the", "what", "how", "did", "remember", "der", "die", "das", "und"]
}

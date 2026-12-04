// Slaap, stappen en sporten: het antwoord schrijft de app zelf (testerfeedback 17 nov 2026). Op "How did I sleep and how
// much did I move?" zei het model "You slept and moved. I looked at your sleep and steps.", zonder één getal. De code telt
// al alles (Gezondheid.swift); dan schrijft de code ook de zin, met de getallen erin. Het model alleen als de app de vraag
// niet herkent (bijvoorbeeld een vraag in een taal buiten nl, en en de).
// Dit bestand gebruikt geen HealthKit: het herkennen en de zinnen zijn los te toetsen (toets-gezondheidzin.sh).
import Foundation

enum GezondheidVraag {
  struct Wat: Equatable {
    var slaap = false, stappen = false, sporten = false
    /// 1: vannacht en vandaag (met gisteren erbij). 7: de afgelopen week.
    var dagen = 1
  }

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Over jezelf: ik, mijn, I, my, ich, mein.
  static let eigen = rx(#"(?<!\p{L})(?:ik|mijn|m['’]n|i|my|ich|mein|meine|meinen)(?!\p{L})"#)
  static let slaapWoord = rx(#"(?<!\p{L})(?:slaap|sliep|geslapen|nachtrust|sleep|slept|schlaf|schlief|geschlafen)(?!\p{L})"#)
  static let stappenWoord = rx(#"(?<!\p{L})(?:stappen|gelopen|gewandeld|bewogen|beweging|steps|walked|schritte|gelaufen|bewegt|bewegung)(?!\p{L})|how much (?:did|have) i (?:move|moved|walk)|how much i (?:move|moved|walked)"#)
  static let sportWoord = rx(#"(?<!\p{L})(?:gesport|getraind|trainingen|workouts?|work out|worked out|exercised|trainiert|sport gemacht)(?!\p{L})"#)
  /// Een opdracht of een vraag om advies, geen vraag naar je getallen: gewoon naar Melo.
  static let geenVraag = rx(#"(?<!\p{L})(?:wekker|herinner\w*|alarm|remind\w*|erinner\w*|wecker|zet|set|schedule|plan|tips?|advies|advice|ratschlag|beter|better|besser|kan ik|can i|how do i|how can i|wie kann ich|moet ik|should i|sollte ich|zei ik|zeg ik|heb ik (?:je |jou )?(?:gezegd|verteld)|vertelde ik|did i (?:say|tell)|i (?:said|told)|told you|sagte ich|habe ich (?:dir )?(?:gesagt|erzählt))(?!\p{L})"#)
  static let vraagBegin = rx(#"^\s*(?:hoe|hoeveel|wat|heb|hoelang|how|what|did|have|wie|was|habe|hab|hast)(?!\p{L})"#)
  static let week = rx(#"(?<!\p{L})(?:week|weekje|7 dagen|zeven dagen|7 days|seven days|woche|7 tage|sieben tage)(?!\p{L})"#)

  /// Nil: geen vraag naar je eigen slaap, stappen of sporten.
  static func herken(_ t: String) -> Wat? {
    guard t.count <= 140, treft(eigen, t), !treft(geenVraag, t), t.contains("?") || treft(vraagBegin, t) else { return nil }
    var w = Wat(slaap: treft(slaapWoord, t), stappen: treft(stappenWoord, t), sporten: treft(sportWoord, t))
    guard w.slaap || w.stappen || w.sporten else { return nil }
    if treft(week, t) { w.dagen = 7 }
    return w
  }

  // MARK: de zinnen

  static func uren(_ minuten: Int) -> String {
    let u = minuten / 60, m = minuten % 60
    return L("\(u) u \(m) min", "\(u) h \(m) min", "\(u) Std. \(m) Min.")
  }
  static func getal(_ n: Int) -> String {
    let f = NumberFormatter(); f.numberStyle = .decimal; f.locale = MeloTaal.nu.locale
    return f.string(from: n as NSNumber) ?? "\(n)"
  }
  static func dag(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE d MMM")
    return f.string(from: d)
  }

  /// Het antwoord. `slaap`, `stappen`, `sporten`: wat de app las (nil = niet gevraagd). iOS zegt niet of lezen mag: zonder
  /// toestemming is een lijst leeg, en dan zegt Melo dat er niets staat (nooit "0 stappen").
  static func zin(_ w: Wat, slaap: [(dag: Date, minuten: Int)]?, stappen: [(dag: Date, stappen: Int)]?,
                  sporten: [(dag: Date, soort: String, minuten: Int)]?, nu: Date = Date(), kalender: Calendar = .current) -> String {
    var r: [String] = []
    let vandaag = kalender.startOfDay(for: nu)
    let gisteren = kalender.date(byAdding: .day, value: -1, to: vandaag)!
    if let s = slaap?.filter({ $0.minuten > 0 }) {
      if w.dagen == 1 {
        if let n = s.last(where: { kalender.isDate($0.dag, inSameDayAs: vandaag) }) {
          r.append(L("Vannacht sliep je \(uren(n.minuten)).", "You slept \(uren(n.minuten)) last night.", "Letzte Nacht hast du \(uren(n.minuten)) geschlafen."))
        } else if let n = s.last {
          r.append(L("Voor vannacht zie ik geen slaap in Gezondheid. De laatste nacht die ik zie is \(dag(n.dag)): \(uren(n.minuten)).",
                     "I don’t see sleep for last night in Health. The last night I see is \(dag(n.dag)): \(uren(n.minuten)).",
                     "Für letzte Nacht sehe ich keinen Schlaf in Health. Die letzte Nacht, die ich sehe, ist \(dag(n.dag)): \(uren(n.minuten))."))
        } else {
          r.append(L("Ik zie geen slaap in Gezondheid voor vannacht.", "I don’t see any sleep in Health for last night.", "Ich sehe keinen Schlaf in Health für letzte Nacht."))
        }
      } else if s.isEmpty {
        r.append(L("Ik zie geen slaap in Gezondheid voor deze week.", "I don’t see any sleep in Health for this week.", "Ich sehe keinen Schlaf in Health für diese Woche."))
      } else {
        let gem = s.map(\.minuten).reduce(0, +) / s.count
        let kort = s.min { $0.minuten < $1.minuten }!, lang = s.max { $0.minuten < $1.minuten }!
        r.append(L("De afgelopen \(s.count) nachten sliep je gemiddeld \(uren(gem)). Het kortst op \(dag(kort.dag)) (\(uren(kort.minuten))), het langst op \(dag(lang.dag)) (\(uren(lang.minuten))).",
                   "Over the last \(s.count) nights you slept \(uren(gem)) on average. Shortest on \(dag(kort.dag)) (\(uren(kort.minuten))), longest on \(dag(lang.dag)) (\(uren(lang.minuten))).",
                   "In den letzten \(s.count) Nächten hast du im Schnitt \(uren(gem)) geschlafen. Am kürzesten am \(dag(kort.dag)) (\(uren(kort.minuten))), am längsten am \(dag(lang.dag)) (\(uren(lang.minuten)))."))
      }
    }
    if let s = stappen {
      if s.map(\.stappen).reduce(0, +) == 0 {
        r.append(L("Ik zie geen stappen in Gezondheid. Mag Melo stappen lezen? Dat zie je in Gezondheid › je profiel › Apps › Melo.",
                   "I don’t see any steps in Health. Is Melo allowed to read steps? Check Health › your profile › Apps › Melo.",
                   "Ich sehe keine Schritte in Health. Darf Melo Schritte lesen? Das siehst du in Health › Profil › Apps › Melo."))
      } else if w.dagen == 1 {
        let nu = s.first { kalender.isDate($0.dag, inSameDayAs: vandaag) }?.stappen ?? 0
        let gist = s.first { kalender.isDate($0.dag, inSameDayAs: gisteren) }?.stappen ?? 0
        if gist > 0 {
          r.append(L("Vandaag zette je tot nu toe \(getal(nu)) stappen, gisteren \(getal(gist)).",
                     "Today you’ve taken \(getal(nu)) steps so far, and \(getal(gist)) yesterday.",
                     "Heute bist du bisher \(getal(nu)) Schritte gegangen, gestern \(getal(gist))."))
        } else {
          r.append(L("Vandaag zette je tot nu toe \(getal(nu)) stappen.", "Today you’ve taken \(getal(nu)) steps so far.", "Heute bist du bisher \(getal(nu)) Schritte gegangen."))
        }
      } else {
        let gem = s.map(\.stappen).reduce(0, +) / max(s.count, 1)
        let meest = s.max { $0.stappen < $1.stappen }!
        r.append(L("De afgelopen \(s.count) dagen zette je gemiddeld \(getal(gem)) stappen per dag. De meeste op \(dag(meest.dag)): \(getal(meest.stappen)).",
                   "Over the last \(s.count) days you averaged \(getal(gem)) steps a day. Most on \(dag(meest.dag)): \(getal(meest.stappen)).",
                   "In den letzten \(s.count) Tagen bist du im Schnitt \(getal(gem)) Schritte pro Tag gegangen. Am meisten am \(dag(meest.dag)): \(getal(meest.stappen))."))
      }
    }
    if let s = sporten {
      if s.isEmpty {
        r.append(w.dagen == 1 ? L("Gisteren en vandaag zie ik geen training in Gezondheid.", "I don’t see a workout in Health for yesterday or today.", "Gestern und heute sehe ich kein Training in Health.")
                              : L("Deze week zie ik geen training in Gezondheid.", "I don’t see a workout in Health this week.", "Diese Woche sehe ich kein Training in Health."))
      } else {
        var soorten: [String] = []
        for x in s where !soorten.contains(x.soort) { soorten.append(x.soort) }
        let min = s.map(\.minuten).reduce(0, +)
        r.append(L("Je trainde \(s.count)× (\(soorten.joined(separator: ", "))), samen \(min) min.",
                   "You worked out \(s.count)× (\(soorten.joined(separator: ", "))), \(min) min in total.",
                   "Du hast \(s.count)× trainiert (\(soorten.joined(separator: ", "))), zusammen \(min) Min."))
      }
    }
    return r.joined(separator: " ")
  }
}

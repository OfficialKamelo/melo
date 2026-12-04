// De vaste lijst kaarten die het model in OpenUI Lang mag gebruiken (2 dec 2026: "Het moet clean zijn: clean kaarten
// genereren en geen cluttered text"). OpenUILang.swift leest de tekst; dit bestand maakt er Melo-kaarten van en houdt zich aan
// het herstel van OpenUI (spec 8): een fout haalt het kleinste stuk weg, de rest blijft. Onbekend wordt gewone tekst, nooit
// een lege plek. Een kaart zonder titel of inhoud tekenen we niet: geen halve kaarten.
// Acties: een Keuze stuurt alleen een vervolgvraag in de chat; een Actie is alleen een voorstel (data) dat de app langs de
// bestaande kaart met Zet erin en de Poort laat lopen. Hier wordt niets uitgevoerd, geopend of gevolgd. Een link of URL in
// een keuze of actie: dat stuk valt weg ("link-geweigerd").
// De handtekeningen hieronder zijn die uit de prompt (maak-openui-prompt.sh, gemaakt met de CLI van OpenUI uit
// openui/melo-catalogus.mjs). Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-openui.sh.
import Foundation

enum MeloUI {
  struct Kaarten: Equatable, Sendable {
    var items: [Item]
    var keuzes: [Keuze]
    /// Tekst uit een onbekende component naast de kaarten: als gewone alinea na de kaarten.
    var losseTekst: [String] = []
  }
  enum Item: Equatable, Sendable { case kaart(Kaart), voorstel(Voorstel) }
  struct Kaart: Equatable, Sendable { var titel: String; var ondertitel: String?; var inhoud: [Blok] }
  enum Blok: Equatable, Sendable {
    case tekst(String), lijst([String]), stappen([String]), tabel(kolommen: [String], rijen: [[String]])
    case feiten([Feit]), grafiek(Grafiek), vergelijking([Optie])
  }
  struct Feit: Equatable, Sendable { var label: String; var waarde: String }
  struct Grafiek: Equatable, Sendable {
    enum Soort: String, Sendable { case staaf, lijn }
    var soort: Soort; var labels: [String]; var waarden: [Double]; var eenheid: String?
  }
  struct Optie: Equatable, Sendable { var naam: String; var punten: [String]; var kern: String? }
  struct Keuze: Equatable, Sendable { var vraag: String }
  /// Alleen een voorstel. De app zet het pas na jouw tik, via de kaart die je ook krijgt als je het zelf typt (Vorm.swift),
  /// en die gaat langs de Poort.
  struct Voorstel: Equatable, Sendable {
    enum Soort: String, Sendable { case agenda, herinnering, mail }
    var soort: Soort; var titel: String; var wanneer: String?; var aan: String?; var tekst: String?
    /// Wat de app zelf leest, alsof jij het typte: "Tandarts morgen 9:00".
    var zin: String
  }
}

enum MeloUIActies {
  private static let link = try! NSRegularExpression(
    pattern: #"(?i)(\b[a-z][a-z0-9+.\-]*://|\bwww\.|\b(mailto|tel|sms|javascript|data|file|facetime|facetime-audio|itms-apps|x-apple[a-z.\-]*|shortcuts|calshow|message)\s*:|\[[^\]]*\]\([^)]*\))"#)
  /// Staat er een link of URL in? Dan mag het geen keuze of actie zijn.
  static func heeftLink(_ s: String) -> Bool { link.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }
}

enum MeloUICatalogus {
  struct Onderdeel: Equatable, Sendable { let naam: String; let handtekening: String; let beschrijving: String }
  static let wortel = "Kaarten"

  /// In de volgorde van de prompt. Gelijk aan openui/melo-catalogus.mjs (toets-openui controleert dat de prompt ze noemt).
  static let onderdelen: [Onderdeel] = [
    .init(naam: "Kaarten", handtekening: "Kaarten(kaarten: (Kaart | Actie)[], keuzes?: Keuzes)",
          beschrijving: "The answer's cards: one or two Kaart or Actie, optional follow-up Keuzes below them"),
    .init(naam: "Kaart", handtekening: "Kaart(titel: string, inhoud: (string | Lijst | Stappen | Tabel | Feiten | Grafiek | Vergelijking)[], ondertitel?: string)",
          beschrijving: "A card with a short title (max 6 words) and its content; a string in inhoud is one short paragraph"),
    .init(naam: "Lijst", handtekening: "Lijst(items: string[])", beschrijving: "Separate items, max 8, each a few words"),
    .init(naam: "Stappen", handtekening: "Stappen(stappen: string[])", beschrijving: "Numbered steps where order matters, max 8, one action each"),
    .init(naam: "Tabel", handtekening: "Tabel(kolommen: string[], rijen: string[][])",
          beschrijving: "A table that fits a phone: max 6 columns and 8 rows, short cells"),
    .init(naam: "Feiten", handtekening: "Feiten(rijen: Feit[])", beschrijving: "Label and value rows, such as price, size or date, max 8"),
    .init(naam: "Feit", handtekening: "Feit(label: string, waarde: string)", beschrijving: "One row of Feiten"),
    .init(naam: "Grafiek", handtekening: "Grafiek(soort: \"staaf\" | \"lijn\", labels: string[], waarden: number[], eenheid?: string)",
          beschrijving: "Bar (staaf) or line (lijn) chart, 2 to 12 points, labels and waarden of equal length; eenheid like \"€\" or \"km\""),
    .init(naam: "Vergelijking", handtekening: "Vergelijking(opties: Optie[])", beschrijving: "Two or three options side by side"),
    .init(naam: "Optie", handtekening: "Optie(naam: string, punten: string[], kern?: string)",
          beschrijving: "One option: its name, max 4 short points, and kern, the one line that matters most (a price or verdict)"),
    .init(naam: "Keuzes", handtekening: "Keuzes(vragen: string[])",
          beschrijving: "Max 3 follow-up questions the user can tap; each is sent as the user's next message"),
    .init(naam: "Actie", handtekening: "Actie(soort: \"agenda\" | \"herinnering\" | \"mail\", titel: string, wanneer?: string, aan?: string, tekst?: string)",
          beschrijving: "A proposal the user confirms with one tap: an event, a reminder or a mail draft; wanneer in words, like \"vrijdag 20:00\"; never a link"),
  ]

  // MARK: grenzen

  static let maxItems = 2, maxRegels = 8, maxKolommen = 6, maxRijen = 8, maxPunten = 12, maxOpties = 3, maxOptiePunten = 4, maxKeuzes = 3

  // MARK: bouwen

  static func bouw(_ p: OpenUILang.Programma) -> (kaarten: MeloUI.Kaarten?, fouten: [OpenUILang.Fout]) {
    var b = Bouwer(p)
    let k = b.bouw()
    return (k, p.fouten + b.fouten)
  }

  /// Tekst zoals hij in een kaart komt: zonder markdown-tekens, witruimte rustig, hooguit `max` tekens.
  static func schoon(_ s: String, max: Int = 400) -> String {
    // Geen gedachtestreepjes (Streepjes.swift), dan geen markdown.
    var t = Streepjes.schoon(s).replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
    t = t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "").replacingOccurrences(of: "`", with: "")
    t = t.replacingOccurrences(of: #"(?<![\w*])\*(\S(?:[^*\n]*\S)?)\*(?![\w*])"#, with: "$1", options: .regularExpression)   // *schuin*
    t = t.replacingOccurrences(of: #"(?m)^\s*(#{1,6}\s+|[-*•]\s+|>\s+)"#, with: "", options: .regularExpression)
    t = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    if t.count > max { t = String(t.prefix(max - 1)).trimmingCharacters(in: .whitespaces) + "…" }
    return t
  }

  /// Een getal als tekst, zoals een mens het schrijft: 12, 12,5 of 1.250 (in de taal van het toestel).
  static func getal(_ x: Double) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.maximumFractionDigits = 2
    f.locale = Locale.current
    return f.string(from: NSNumber(value: x)) ?? String(x)
  }

  private struct Bouwer {
    let p: OpenUILang.Programma
    var fouten: [OpenUILang.Fout] = []
    var stmt: String? = nil
    /// Hoeveel waarden we nog mogen bekijken: verwijzingen die elkaar vaak noemen kunnen anders exploderen.
    var budget = 4_000
    var defs: [String: OpenUILang.Waarde] = [:]

    init(_ p: OpenUILang.Programma) {
      self.p = p
      for s in p.statements where !s.naam.hasPrefix("$") { defs[s.naam] = s.waarde }
    }

    mutating func fout(_ code: String, _ melding: String) { fouten.append(.init(code: code, statement: stmt, melding: melding)) }

    /// Een verwijzing opgelost; nil: onopgelost of een kring.
    mutating func los(_ w: OpenUILang.Waarde, _ pad: Set<String> = []) -> (OpenUILang.Waarde, Set<String>)? {
      budget -= 1
      guard budget > 0 else { return nil }
      if case .verwijzing(let n) = w {
        guard !pad.contains(n), let d = defs[n] else { return nil }
        let oud = stmt
        stmt = n
        defer { stmt = oud }
        return los(d, pad.union([n])).map { ($0.0, $0.1) }
      }
      return (w, pad)
    }

    mutating func bouw() -> MeloUI.Kaarten? {
      if p.fouten.contains(where: { $0.code == "te-groot" }) { return nil }
      var ingang: OpenUILang.Waarde? = nil
      if let w = p.wortel, let d = defs[w] { ingang = d; stmt = w }
      else if let s = p.statements.first(where: { if case .onderdeel(MeloUICatalogus.wortel, _) = $0.waarde { return !$0.naam.hasPrefix("$") }; return false }) {
        ingang = s.waarde; stmt = s.naam
        fouten.append(.init(code: "no-root", statement: nil, melding: "geen root; \(s.naam) is de ingang"))
      }
      guard let ingang, let (w, pad) = los(ingang, stmt.map { [$0] } ?? []) else {
        if !p.statements.isEmpty && !p.onvolledig { fouten.append(.init(code: "no-root", statement: nil, melding: "geen root = Kaarten(...)")) }
        return nil
      }
      var uit: MeloUI.Kaarten
      switch w {
      case .onderdeel("Kaarten", let a): uit = kaarten(a, pad)
      case .onderdeel("Kaart", _), .onderdeel("Actie", _): uit = kaarten([.lijst([w])], pad)
      case .onderdeel(let n, let a):
        fout("unknown-component", "\(n) staat niet in de catalogus")
        let t = strings(in: .lijst(a), pad)
        uit = MeloUI.Kaarten(items: [], keuzes: [], losseTekst: t.isEmpty ? [] : [t.joined(separator: " ")])
      default:
        fout("no-root", "root is geen component")
        return nil
      }
      return uit.items.isEmpty && uit.keuzes.isEmpty && uit.losseTekst.isEmpty ? nil : uit
    }

    // MARK: per component

    /// Positionele argumenten op namen (spec 8.4). nil: de component valt weg (verplicht veld ontbreekt of is null).
    mutating func velden(_ naam: String, _ a: [OpenUILang.Waarde], _ namen: [String], verplicht: Int) -> [OpenUILang.Waarde?]? {
      if a.count > namen.count { fout("excess-args", "\(naam): \(a.count - namen.count) argument(en) te veel") }
      var v: [OpenUILang.Waarde?] = namen.indices.map { $0 < a.count ? a[$0] : nil }
      for i in v.indices { if case .niets? = v[i] { v[i] = nil; if i < verplicht { fout("null-required", "\(naam).\(namen[i]) is null"); return nil } } }
      for i in 0..<verplicht where v[i] == nil { fout("missing-required", "\(naam).\(namen[i]) ontbreekt"); return nil }
      return v
    }

    mutating func kaarten(_ a: [OpenUILang.Waarde], _ pad: Set<String>) -> MeloUI.Kaarten {
      var uit = MeloUI.Kaarten(items: [], keuzes: [])
      guard let v = velden("Kaarten", a, ["kaarten", "keuzes"], verplicht: 1), let (lijst, lpad) = los(v[0]!, pad) else { return uit }
      guard case .lijst(let els) = lijst else { fout("type-mismatch", "Kaarten.kaarten moet een lijst zijn"); return uit }
      for e in els {
        guard let (w, epad) = los(e, lpad) else { continue }   // onopgelost: weglaten
        switch w {
        case .onderdeel("Kaart", let args):
          if let k = kaart(args, epad) { uit.items.append(.kaart(k)) }
        case .onderdeel("Actie", let args):
          if let s = actie(args, epad) { uit.items.append(.voorstel(s)) }
        case .onderdeel("Keuzes", let args):
          if uit.keuzes.isEmpty { uit.keuzes = keuzes(args, epad) }
        case .onderdeel("Query", _), .onderdeel("Mutation", _):
          fout("inline-reserved", "Query en Mutation doen niets in Melo")
        case .onderdeel(let n, let args) where !MeloUICatalogus.onderdelen.contains(where: { $0.naam == n }):
          fout("unknown-component", "\(n) staat niet in de catalogus")
          let t = strings(in: .lijst(args), epad)
          if !t.isEmpty { uit.losseTekst.append(t.joined(separator: " ")) }
        case .onderdeel(let n, let args):
          // Een blok los in Kaarten (Lijst, Tabel …): een kaart zonder kop zou half zijn; als tekst bewaren.
          fout("type-mismatch", "\(n) hoort in een Kaart")
          let t = strings(in: .lijst(args), epad)
          if !t.isEmpty { uit.losseTekst.append(t.joined(separator: " · ")) }
        case .tekst(let s):
          let t = MeloUICatalogus.schoon(s, max: 600)
          if !t.isEmpty { uit.losseTekst.append(t) }
        case .functie(let n, _): fout("unknown-function", "@\(n) doet niets in Melo")
        case .niets: break
        default: fout("type-mismatch", "Kaarten.kaarten: geen kaart")
        }
      }
      if uit.items.count > MeloUICatalogus.maxItems {
        fout("te-veel", "hooguit \(MeloUICatalogus.maxItems) kaarten")
        uit.items = Array(uit.items.prefix(MeloUICatalogus.maxItems))
      }
      if let k = v[1], let (w, kpad) = los(k, pad) {
        if case .onderdeel("Keuzes", let args) = w { uit.keuzes = keuzes(args, kpad) }
        else if case .niets = w {} else { fout("type-mismatch", "Kaarten.keuzes moet Keuzes zijn") }
      }
      return uit
    }

    mutating func kaart(_ a: [OpenUILang.Waarde], _ pad: Set<String>) -> MeloUI.Kaart? {
      guard let v = velden("Kaart", a, ["titel", "inhoud", "ondertitel"], verplicht: 2) else { return nil }
      guard let titel = tekst(v[0]!, pad, max: 80), !titel.isEmpty else { fout("type-mismatch", "Kaart.titel moet tekst zijn"); return nil }
      let ondertitel = v[2].flatMap { tekst($0, pad, max: 140) }.flatMap { $0.isEmpty ? nil : $0 }
      guard let (lijst, lpad) = los(v[1]!, pad) else { fout("missing-required", "Kaart.inhoud ontbreekt"); return nil }
      var els: [OpenUILang.Waarde]
      switch lijst {
      case .lijst(let l): els = l
      case .tekst, .onderdeel: els = [lijst]   // één ding zonder [ ]: lang-core zegt type-mismatch; wij nemen het mee
        fout("type-mismatch", "Kaart.inhoud moet een lijst zijn")
      default: fout("type-mismatch", "Kaart.inhoud moet een lijst zijn"); return nil
      }
      var inhoud: [MeloUI.Blok] = []
      for e in els {
        guard let (w, epad) = los(e, lpad) else { continue }
        if let b = blok(w, epad) { inhoud.append(b) }
      }
      guard !inhoud.isEmpty else { fout("leeg", "Kaart \(titel) heeft geen inhoud"); return nil }
      return MeloUI.Kaart(titel: titel, ondertitel: ondertitel, inhoud: inhoud)
    }

    mutating func blok(_ w: OpenUILang.Waarde, _ pad: Set<String>) -> MeloUI.Blok? {
      switch w {
      case .tekst(let s):
        let t = MeloUICatalogus.schoon(s, max: 600)
        return t.isEmpty ? nil : .tekst(t)
      case .getal(let x): return .tekst(MeloUICatalogus.getal(x))
      case .onderdeel("Lijst", let a):
        guard let v = velden("Lijst", a, ["items"], verplicht: 1) else { return nil }
        let l = regels(v[0]!, pad, "Lijst.items", max: MeloUICatalogus.maxRegels)
        return l.isEmpty ? nil : .lijst(l)
      case .onderdeel("Stappen", let a):
        guard let v = velden("Stappen", a, ["stappen"], verplicht: 1) else { return nil }
        let l = regels(v[0]!, pad, "Stappen.stappen", max: MeloUICatalogus.maxRegels)
        return l.isEmpty ? nil : .stappen(l)
      case .onderdeel("Tabel", let a): return tabel(a, pad)
      case .onderdeel("Feiten", let a): return feiten(a, pad)
      case .onderdeel("Grafiek", let a): return grafiek(a, pad)
      case .onderdeel("Vergelijking", let a): return vergelijking(a, pad)
      case .onderdeel("Query", _), .onderdeel("Mutation", _):
        fout("inline-reserved", "Query en Mutation doen niets in Melo"); return nil
      case .onderdeel(let n, let a) where !MeloUICatalogus.onderdelen.contains(where: { $0.naam == n }):
        fout("unknown-component", "\(n) staat niet in de catalogus")
        let t = strings(in: .lijst(a), pad)
        return t.isEmpty ? nil : .tekst(MeloUICatalogus.schoon(t.joined(separator: " "), max: 600))
      case .onderdeel(let n, _):
        fout("type-mismatch", "\(n) kan niet in een Kaart"); return nil
      case .functie(let n, _): fout("unknown-function", "@\(n) doet niets in Melo"); return nil
      case .niets: return nil
      default: fout("type-mismatch", "geen blok"); return nil
      }
    }

    mutating func tabel(_ a: [OpenUILang.Waarde], _ pad: Set<String>) -> MeloUI.Blok? {
      guard let v = velden("Tabel", a, ["kolommen", "rijen"], verplicht: 2) else { return nil }
      var kolommen = regels(v[0]!, pad, "Tabel.kolommen", max: .max, lengte: 30)
      guard !kolommen.isEmpty else { return nil }
      if kolommen.count > MeloUICatalogus.maxKolommen {
        fout("te-veel", "hooguit \(MeloUICatalogus.maxKolommen) kolommen"); kolommen = Array(kolommen.prefix(MeloUICatalogus.maxKolommen))
      }
      guard let (r, rpad) = los(v[1]!, pad), case .lijst(let rijen) = r else { fout("type-mismatch", "Tabel.rijen moet een lijst zijn"); return nil }
      var uit: [[String]] = []
      for rij in rijen {
        guard let (w, wpad) = los(rij, rpad) else { continue }
        guard case .lijst(let cellen) = w else { fout("type-mismatch", "een rij moet een lijst zijn"); continue }
        var c: [String] = []
        for cel in cellen.prefix(kolommen.count) {
          if let (x, xpad) = los(cel, wpad) { c.append(tekst(x, xpad, max: 60, getalMag: true) ?? "") } else { c.append("") }
        }
        while c.count < kolommen.count { c.append("") }
        if c.contains(where: { !$0.isEmpty }) { uit.append(c) }
      }
      if uit.count > MeloUICatalogus.maxRijen { fout("te-veel", "hooguit \(MeloUICatalogus.maxRijen) rijen"); uit = Array(uit.prefix(MeloUICatalogus.maxRijen)) }
      return uit.isEmpty ? nil : .tabel(kolommen: kolommen, rijen: uit)
    }

    mutating func feiten(_ a: [OpenUILang.Waarde], _ pad: Set<String>) -> MeloUI.Blok? {
      guard let v = velden("Feiten", a, ["rijen"], verplicht: 1) else { return nil }
      guard let (r, rpad) = los(v[0]!, pad), case .lijst(let els) = r else { fout("type-mismatch", "Feiten.rijen moet een lijst zijn"); return nil }
      var uit: [MeloUI.Feit] = []
      for e in els {
        guard let (w, wpad) = los(e, rpad) else { continue }
        var label: String?, waarde: String?
        switch w {
        case .onderdeel("Feit", let fa):
          guard let fv = velden("Feit", fa, ["label", "waarde"], verplicht: 2) else { continue }
          label = tekst(fv[0]!, wpad, max: 40, getalMag: true); waarde = tekst(fv[1]!, wpad, max: 80, getalMag: true)
        case .object(let o):
          label = o["label"].flatMap { tekst($0, wpad, max: 40, getalMag: true) }; waarde = o["waarde"].flatMap { tekst($0, wpad, max: 80, getalMag: true) }
        default: fout("type-mismatch", "Feiten.rijen: geen Feit"); continue
        }
        guard let l = label, !l.isEmpty, let w2 = waarde, !w2.isEmpty else { continue }
        uit.append(MeloUI.Feit(label: l, waarde: w2))
      }
      if uit.count > MeloUICatalogus.maxRegels { fout("te-veel", "hooguit \(MeloUICatalogus.maxRegels) feiten"); uit = Array(uit.prefix(MeloUICatalogus.maxRegels)) }
      return uit.isEmpty ? nil : .feiten(uit)
    }

    mutating func grafiek(_ a: [OpenUILang.Waarde], _ pad: Set<String>) -> MeloUI.Blok? {
      guard let v = velden("Grafiek", a, ["soort", "labels", "waarden", "eenheid"], verplicht: 3) else { return nil }
      guard case .tekst(let s)? = los(v[0]!, pad)?.0, let soort = MeloUI.Grafiek.Soort(rawValue: s.lowercased()) else {
        fout("type-mismatch", "Grafiek.soort moet \"staaf\" of \"lijn\" zijn"); return nil
      }
      let labels = regels(v[1]!, pad, "Grafiek.labels", max: .max, lengte: 24, leegMag: true)
      var waarden: [Double] = []
      if let (w, wpad) = los(v[2]!, pad), case .lijst(let els) = w {
        for e in els {
          switch los(e, wpad)?.0 {
          case .getal(let x)?: waarden.append(x)
          case .tekst(let t)?: if let x = Double(t.replacingOccurrences(of: ",", with: ".").filter { "0123456789.-".contains($0) }) { waarden.append(x) } else { fout("type-mismatch", "Grafiek.waarden: geen getal") }
          default: fout("type-mismatch", "Grafiek.waarden: geen getal")
          }
        }
      } else { fout("type-mismatch", "Grafiek.waarden moet een lijst zijn"); return nil }
      var n = min(labels.count, waarden.count)
      if labels.count != waarden.count { fout("type-mismatch", "Grafiek: labels en waarden niet even lang") }
      if n > MeloUICatalogus.maxPunten { fout("te-veel", "hooguit \(MeloUICatalogus.maxPunten) punten"); n = MeloUICatalogus.maxPunten }
      guard n >= 2, waarden.prefix(n).allSatisfy(\.isFinite) else { return nil }
      let eenheid = v[3].flatMap { tekst($0, pad, max: 12) }.flatMap { $0.isEmpty ? nil : $0 }
      return .grafiek(MeloUI.Grafiek(soort: soort, labels: Array(labels.prefix(n)), waarden: Array(waarden.prefix(n)), eenheid: eenheid))
    }

    mutating func vergelijking(_ a: [OpenUILang.Waarde], _ pad: Set<String>) -> MeloUI.Blok? {
      guard let v = velden("Vergelijking", a, ["opties"], verplicht: 1) else { return nil }
      guard let (o, opad) = los(v[0]!, pad), case .lijst(let els) = o else { fout("type-mismatch", "Vergelijking.opties moet een lijst zijn"); return nil }
      var uit: [MeloUI.Optie] = []
      for e in els {
        guard let (w, wpad) = los(e, opad) else { continue }
        guard case .onderdeel("Optie", let oa) = w else { fout("type-mismatch", "Vergelijking.opties: geen Optie"); continue }
        guard let ov = velden("Optie", oa, ["naam", "punten", "kern"], verplicht: 2),
              let naam = tekst(ov[0]!, wpad, max: 40), !naam.isEmpty else { continue }
        let punten = regels(ov[1]!, wpad, "Optie.punten", max: MeloUICatalogus.maxOptiePunten, lengte: 80, leegMag: true)
        let kern = ov[2].flatMap { tekst($0, wpad, max: 60, getalMag: true) }.flatMap { $0.isEmpty ? nil : $0 }
        guard !punten.isEmpty || kern != nil else { continue }
        uit.append(MeloUI.Optie(naam: naam, punten: punten, kern: kern))
      }
      // Meer dan drie naast elkaar past niet op een telefoon: dan geen vergelijking (een Tabel past beter).
      if uit.count > MeloUICatalogus.maxOpties { fout("te-veel", "hooguit \(MeloUICatalogus.maxOpties) opties"); return nil }
      guard uit.count >= 2 else { fout("leeg", "een vergelijking heeft minstens 2 opties"); return nil }
      return .vergelijking(uit)
    }

    mutating func keuzes(_ a: [OpenUILang.Waarde], _ pad: Set<String>) -> [MeloUI.Keuze] {
      guard let v = velden("Keuzes", a, ["vragen"], verplicht: 1) else { return [] }
      guard let (l, lpad) = los(v[0]!, pad), case .lijst(let els) = l else { fout("type-mismatch", "Keuzes.vragen moet een lijst zijn"); return [] }
      var uit: [MeloUI.Keuze] = []
      for e in els {
        guard let (w, _) = los(e, lpad) else { continue }
        guard case .tekst(let ruw) = w else {
          if case .functie(let n, _) = w { fout("unknown-function", "@\(n) doet niets in Melo") } else { fout("type-mismatch", "een keuze moet tekst zijn") }
          continue
        }
        if MeloUIActies.heeftLink(ruw) { fout("link-geweigerd", "een keuze met een link"); continue }
        let t = MeloUICatalogus.schoon(ruw, max: 90)
        if !t.isEmpty, !uit.contains(where: { $0.vraag == t }) { uit.append(MeloUI.Keuze(vraag: t)) }
      }
      if uit.count > MeloUICatalogus.maxKeuzes { fout("te-veel", "hooguit \(MeloUICatalogus.maxKeuzes) keuzes"); uit = Array(uit.prefix(MeloUICatalogus.maxKeuzes)) }
      return uit
    }

    mutating func actie(_ a: [OpenUILang.Waarde], _ pad: Set<String>) -> MeloUI.Voorstel? {
      guard let v = velden("Actie", a, ["soort", "titel", "wanneer", "aan", "tekst"], verplicht: 2) else { return nil }
      // Eerst alles ruw: één link waar dan ook en de hele actie valt weg.
      var ruw: [String] = []
      for w in v.compactMap({ $0 }) { if case .tekst(let s)? = los(w, pad)?.0 { ruw.append(s) } }
      if ruw.contains(where: MeloUIActies.heeftLink) { fout("link-geweigerd", "een actie met een link"); return nil }
      for w in v.compactMap({ $0 }) { if case .functie(let n, _)? = los(w, pad)?.0 { fout("unknown-function", "@\(n) doet niets in Melo"); return nil } }
      guard case .tekst(let s)? = los(v[0]!, pad)?.0, let soort = MeloUI.Voorstel.Soort(rawValue: s.lowercased()) else {
        fout("type-mismatch", "Actie.soort moet agenda, herinnering of mail zijn"); return nil
      }
      guard let titel = tekst(v[1]!, pad, max: 80), !titel.isEmpty else { fout("type-mismatch", "Actie.titel moet tekst zijn"); return nil }
      func veld(_ w: OpenUILang.Waarde?, _ max: Int) -> String? { w.flatMap { tekst($0, pad, max: max) }.flatMap { $0.isEmpty ? nil : $0 } }
      let wanneer = veld(v[2], 60), aan = veld(v[3], 80), brief = veld(v[4], 600)
      let zin = soort == .mail ? titel : [titel, wanneer].compactMap { $0 }.joined(separator: " ")
      return MeloUI.Voorstel(soort: soort, titel: titel, wanneer: wanneer, aan: aan, tekst: brief, zin: zin)
    }

    // MARK: kleine lezers

    /// Een tekst-prop. Een getal mag alleen waar dat staat (cellen, waarden).
    mutating func tekst(_ w: OpenUILang.Waarde, _ pad: Set<String>, max: Int, getalMag: Bool = false) -> String? {
      guard let (x, _) = los(w, pad) else { return nil }
      switch x {
      case .tekst(let s): return MeloUICatalogus.schoon(s, max: max)
      case .getal(let g) where getalMag: return MeloUICatalogus.getal(g)
      case .niets: return nil
      default: fout("type-mismatch", "geen tekst"); return nil
      }
    }

    /// Een lijst met teksten; wat geen tekst is valt weg (type-mismatch), lege regels ook.
    mutating func regels(_ w: OpenUILang.Waarde, _ pad: Set<String>, _ naam: String, max: Int, lengte: Int = 200, leegMag: Bool = false) -> [String] {
      guard let (l, lpad) = los(w, pad) else { return [] }
      guard case .lijst(let els) = l else { fout("type-mismatch", "\(naam) moet een lijst zijn"); return [] }
      var uit: [String] = []
      for e in els {
        guard let t = tekst(e, lpad, max: lengte, getalMag: true) else { continue }
        if !t.isEmpty || leegMag { uit.append(t) }
      }
      if uit.count > max { fout("te-veel", "\(naam): hooguit \(max)"); uit = Array(uit.prefix(max)) }
      return uit
    }

    /// Alle teksten in een waarde, voor een onbekende component: die wordt gewone tekst. Nooit links, nooit functies.
    mutating func strings(in w: OpenUILang.Waarde, _ pad: Set<String>) -> [String] {
      guard let (x, xpad) = los(w, pad) else { return [] }
      switch x {
      case .tekst(let s):
        let t = MeloUICatalogus.schoon(s, max: 300)
        return t.isEmpty || MeloUIActies.heeftLink(s) ? [] : [t]
      case .lijst(let l): return l.flatMap { strings(in: $0, xpad) }
      case .onderdeel(_, let a): return a.flatMap { strings(in: $0, xpad) }
      case .object(let o): return o.keys.sorted().flatMap { strings(in: o[$0]!, xpad) }
      default: return []
      }
    }
  }
}

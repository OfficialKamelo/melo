// Geld (5 nov: "doe dit sws", na Personal Finance in Claude): de pagina Geld uit je eigen bankafschrift, op het toestel.
// Plan: docs/melo-ios/GELD.md, route A. Leest csv (Budget.swift: ING, Rabobank, ABN AMRO, gewone csv) en CAMT.053 (xml, de
// standaard van alle Nederlandse banken). Rekent alles in code: per categorie, naast vorige maanden, vaste lasten,
// abonnementen die duurder werden, dubbel betaald, en wat er nog afgaat tot je salaris. Het model rekent niets.
// Een echte bankkoppeling (Enable Banking, route B) komt later en alleen als Pro.
import Foundation

enum Geld {
  /// Eén boeking. `id` maakt twee afschriften met overlap samen zonder dubbele posten.
  struct Boeking: Codable, Equatable, Hashable, Sendable {
    var datum: String      // jjjj-mm-dd
    var naam: String
    var centen: Int        // negatief = af
    var omschrijving: String = ""
    var id: String { "\(datum)|\(Budget.sleutel(naam))|\(centen)|\(omschrijving.prefix(40))" }
  }

  struct Afschrift: Equatable, Sendable {
    var boekingen: [Boeking]
    var bank: String
    /// Saldo na de laatste boeking, als het afschrift dat geeft (CAMT.053: CLBD; ING/Rabo: saldo na mutatie).
    var saldo: (centen: Int, datum: String)?
    var overgeslagen = 0
    static func == (a: Afschrift, b: Afschrift) -> Bool { a.boekingen == b.boekingen && a.bank == b.bank && a.saldo?.centen == b.saldo?.centen }
  }

  // MARK: lezen

  /// Een afschrift uit een bestand: CAMT.053 (xml) of csv/tab. Nil als het geen afschrift lijkt.
  static func lees(_ data: Data) -> Afschrift? {
    let tekst = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
    if tekst.contains("BkToCstmrStmt") { return camt(data) }
    guard let o = Budget.lees(tekst) else { return nil }
    return Afschrift(boekingen: o.posten.map { Boeking(datum: $0.datum, naam: $0.naam, centen: $0.centen) },
                     bank: o.bank, saldo: saldoUitCsv(tekst), overgeslagen: o.overgeslagen)
  }

  /// Het saldo na de laatste boeking uit een csv: ING "Saldo na mutatie", Rabobank "Saldo na trn", ABN AMRO kolom 5.
  static func saldoUitCsv(_ tekst: String) -> (centen: Int, datum: String)? {
    let regels = tekst.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n").map(String.init)
    guard let eerste = regels.first else { return nil }
    let teken = Budget.scheiding(eerste)
    let rijen = regels.map { Budget.velden($0, teken) }
    if teken == "\t", rijen.first.map({ $0.count >= 8 }) == true {
      let r = rijen.compactMap { r -> (String, Int)? in
        guard r.count >= 8, let d = Budget.datum(r[2]), let s = Budget.bedrag(r[4]) else { return nil }; return (d, s)
      }
      return r.max { $0.0 < $1.0 }.map { ($0.1, $0.0) }
    }
    let kop = rijen[0].map { $0.lowercased() }
    guard let iS = kop.firstIndex(where: { $0.contains("saldo na") || $0 == "saldo" || $0.contains("balance") }),
          let iD = kop.firstIndex(where: { ["datum", "date", "boekdatum", "transactiedatum", "rentedatum"].contains($0) || $0.contains("datum") }) else { return nil }
    var beste: (String, Int)?
    for r in rijen.dropFirst() where r.count > max(iS, iD) {
      guard let d = Budget.datum(r[iD]), let s = Budget.bedrag(r[iS]) else { continue }
      // Op dezelfde dag geldt de laatste regel in het bestand (ING zet de nieuwste bovenaan, Rabobank onderaan).
      if beste == nil || d > beste!.0 { beste = (d, s) }
    }
    return beste.map { ($0.1, $0.0) }
  }

  /// CAMT.053 (ISO 20022, Bank-to-Customer Statement): elke <Ntry> met bedrag, af/bij, boekdatum en tegenpartij; het
  /// eindsaldo (CLBD) als saldo.
  static func camt(_ data: Data) -> Afschrift? {
    let l = CamtLezer()
    let p = XMLParser(data: data)
    p.delegate = l
    p.shouldResolveExternalEntities = false
    guard p.parse() || !l.boekingen.isEmpty else { return nil }
    guard !l.boekingen.isEmpty else { return nil }
    return Afschrift(boekingen: l.boekingen, bank: l.bank, saldo: l.saldo, overgeslagen: l.overgeslagen)
  }

  final class CamtLezer: NSObject, XMLParserDelegate {
    var boekingen: [Boeking] = [], saldo: (centen: Int, datum: String)?, bank = "", overgeslagen = 0
    private var pad: [String] = [], tekst = ""
    private var inNtry = false, nBedrag: Int?, nAf = false, nDatum: String?, nCdtr = "", nDbtr = "", nUstrd = ""
    private var inBal = false, bCode = "", bBedrag: Int?, bAf = false, bDatum = ""

    func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
      pad.append(e); tekst = ""
      if e == "Ntry" { inNtry = true; nBedrag = nil; nAf = false; nDatum = nil; nCdtr = ""; nDbtr = ""; nUstrd = "" }
      if e == "Bal" { inBal = true; bCode = ""; bBedrag = nil; bAf = false; bDatum = "" }
    }
    func parser(_ p: XMLParser, foundCharacters s: String) { tekst += s }
    func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
      let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
      let ouder = pad.dropLast().last ?? ""
      if inNtry {
        switch e {
        // Alleen het bedrag van de boeking zelf (Ntry/Amt), niet die in de details (AmtDtls).
        case "Amt" where ouder == "Ntry": nBedrag = centen(t)
        case "CdtDbtInd" where ouder == "Ntry": nAf = t == "DBIT"
        case "Dt" where pad.contains("BookgDt"): nDatum = Budget.datum(String(t.prefix(10)))
        case "Nm" where pad.contains("Cdtr") && !pad.contains("CdtrAgt"): if nCdtr.isEmpty { nCdtr = t }
        case "Nm" where pad.contains("Dbtr") && !pad.contains("DbtrAgt"): if nDbtr.isEmpty { nDbtr = t }
        case "Ustrd": if nUstrd.isEmpty { nUstrd = t }
        case "AddtlNtryInf": if nUstrd.isEmpty { nUstrd = t }
        case "Ntry":
          inNtry = false
          if let b = nBedrag, let d = nDatum {
            let naam = nAf ? (nCdtr.isEmpty ? Budget.naamUitOmschrijving(nUstrd) : nCdtr) : (nDbtr.isEmpty ? Budget.naamUitOmschrijving(nUstrd) : nDbtr)
            boekingen.append(Boeking(datum: d, naam: Budget.netjes(naam.isEmpty ? "?" : naam), centen: nAf ? -b : b, omschrijving: Budget.netjes(nUstrd)))
          } else { overgeslagen += 1 }
        default: break
        }
      } else if inBal {
        switch e {
        case "Cd": bCode = t
        case "Amt": bBedrag = centen(t)
        case "CdtDbtInd": bAf = t == "DBIT"
        case "Dt" where ouder == "Dt": bDatum = Budget.datum(String(t.prefix(10))) ?? ""
        case "Bal":
          inBal = false
          if (bCode == "CLBD" || bCode == "CLAV"), let b = bBedrag, saldo == nil || bDatum > saldo!.datum || bCode == "CLBD" {
            saldo = (bAf ? -b : b, bDatum)
          }
        default: break
        }
      }
      if e == "Nm", pad.contains("Svcr") || pad.contains("FinInstnId"), bank.isEmpty, !inNtry { bank = t }
      pad.removeLast(); tekst = ""
    }
    /// CAMT gebruikt altijd een punt: "1250.00".
    private func centen(_ s: String) -> Int? {
      guard let d = Decimal(string: s) else { return nil }
      return NSDecimalNumber(decimal: d * 100).rounding(accordingToBehavior: nil).intValue
    }
  }

  /// Twee afschriften samen, zonder dubbele boekingen (een overlap van een paar dagen is gewoon).
  /// Binnen één afschrift mag dezelfde boeking twee keer voorkomen (twee keer € 3,50 bij dezelfde koffiezaak).
  static func samen(_ oud: [Boeking], _ nieuw: [Boeking]) -> [Boeking] {
    var tel: [String: Int] = [:]
    for b in oud { tel[b.id, default: 0] += 1 }
    var nieuwTel: [String: Int] = [:]
    var uit = oud
    for b in nieuw {
      nieuwTel[b.id, default: 0] += 1
      if nieuwTel[b.id]! > (tel[b.id] ?? 0) { uit.append(b) }
    }
    return uit.sorted { $0.datum != $1.datum ? $0.datum < $1.datum : $0.naam < $1.naam }
  }

  // MARK: categorieën

  enum Categorie: String, CaseIterable, Codable, Sendable {
    case wonen, boodschappen, abonnementen, uitEten, vervoer, zorg, overig
    var naam: String {
      switch self {
      case .wonen: L("Wonen en energie", "Home and energy", "Wohnen und Energie")
      case .boodschappen: L("Boodschappen", "Groceries", "Einkäufe")
      case .abonnementen: L("Abonnementen", "Subscriptions", "Abos")
      case .uitEten: L("Uit eten en bezorgd", "Eating out and delivery", "Essen gehen und Lieferung")
      case .vervoer: L("Vervoer", "Transport", "Verkehr")
      case .zorg: L("Zorg en verzekering", "Health and insurance", "Gesundheit und Versicherung")
      case .overig: L("Overig", "Other", "Sonstiges")
      }
    }
  }

  /// Bekende Nederlandse namen per categorie. Woorden die ergens in de naam voorkomen (kleine letters).
  static let lijst: [(Categorie, [String])] = [
    (.boodschappen, ["albert heijn", "ah to go", "jumbo", "lidl", "aldi", "plus ", "dirk", "vomar", "hoogvliet", "coop", "spar", "picnic", "ekoplaza", "crisp", "dekamarkt", "poiesz", "boni", "nettorama", "flink", "gorillas"]),
    (.uitEten, ["thuisbezorgd", "uber eats", "ubereats", "deliveroo", "mcdonald", "burger king", "kfc", "dominos", "domino's", "new york pizza", "starbucks", "restaurant", "cafe", "café", "eetcafe", "brasserie", "bakkerij", "febo", "subway", "too good to go"]),
    (.vervoer, ["ns groep", "ns reizigers", "nederlandse spoorwegen", "ov-chipkaart", "ovpay", "translink", "gvb", "ret ", "htm", "arriva", "connexxion", "qbuzz", "shell", "bp ", "esso", "tango", "tinq", "texaco", "total", "q8", "parkmobile", "yellowbrick", "easypark", "swapfiets", "uber", "bolt", "greenwheels", "anwb"]),
    (.abonnementen, ["spotify", "netflix", "disney", "videoland", "hbo", "max.com", "apple.com", "apple services", "itunes", "google one", "google play", "youtube", "amazon prime", "audible", "storytel", "nlziet", "viaplay", "dazn", "chatgpt", "openai", "anthropic", "icloud", "dropbox", "adobe", "microsoft", "basic-fit", "basic fit", "sportcity", "trainmore", "fitness"]),
    (.wonen, ["huur", "woonbron", "ymere", "eigen haard", "vestia", "hypotheek", "eneco", "vattenfall", "essent", "greenchoice", "budget energie", "vandebron", "oxxio", "energiedirect", "pure energie", "waternet", "vitens", "evides", "brabant water", "pwn", "dunea", "ziggo", "kpn", "odido", "t-mobile", "vodafone", "simyo", "lebara", "youfone", "ben ", "delta fiber", "gemeente", "waterschap", "belastingdienst", "gbt", "bghu", "ikea", "gamma", "praxis", "karwei", "hornbach"]),
    (.zorg, ["zilveren kruis", "cz ", "vgz", "menzis", "dsw", "ohra", "fbto", "interpolis", "centraal beheer", "univé", "unive", "asr", "nationale-nederlanden", "nationale nederlanden", "aegon", "apotheek", "huisarts", "tandarts", "fysiotherap", "etos", "kruidvat", "da drogist"]),
  ]

  /// De categorie van een tegenpartij: eerst wat jij zelf koos (eigen), dan de lijst, anders Overig.
  static func categorie(_ naam: String, eigen: [String: Categorie] = [:]) -> Categorie {
    if let c = eigen[Budget.sleutel(naam)] { return c }
    let n = " " + naam.lowercased() + " "
    for (c, woorden) in lijst where woorden.contains(where: { n.contains($0.hasSuffix(" ") ? $0 : $0) }) { return c }
    return .overig
  }

  // MARK: rekenen

  static func maand(_ datum: String) -> String { String(datum.prefix(7)) }
  static func maanden(_ b: [Boeking]) -> [String] { Array(Set(b.map { maand($0.datum) })).sorted() }

  /// Uitgaven per categorie in één maand (alleen af, positieve centen), grootste eerst.
  static func perCategorie(_ b: [Boeking], maand m: String, eigen: [String: Categorie] = [:]) -> [(categorie: Categorie, centen: Int)] {
    var som: [Categorie: Int] = [:]
    for x in b where x.centen < 0 && maand(x.datum) == m && !isEigenRekening(x) { som[categorie(x.naam, eigen: eigen), default: 0] -= x.centen }
    return som.map { ($0.key, $0.value) }.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.rawValue < $1.0.rawValue }
  }

  /// Naast vorige maanden: per categorie het verschil met het gemiddelde van de (hooguit drie) maanden ervoor.
  /// Alleen hele maanden tellen mee als vergelijking; zonder eerdere maanden: leeg.
  static func vergelijk(_ b: [Boeking], maand m: String, eigen: [String: Categorie] = [:]) -> [(categorie: Categorie, nu: Int, gemiddeld: Int)] {
    let eerder = maanden(b).filter { $0 < m }.suffix(3)
    guard !eerder.isEmpty else { return [] }
    let nu = Dictionary(uniqueKeysWithValues: perCategorie(b, maand: m, eigen: eigen).map { ($0.categorie, $0.centen) })
    var totaal: [Categorie: Int] = [:]
    for e in eerder { for (c, v) in perCategorie(b, maand: e, eigen: eigen) { totaal[c, default: 0] += v } }
    let alle = Set(nu.keys).union(totaal.keys)
    return alle.map { c in (c, nu[c] ?? 0, (totaal[c] ?? 0) / eerder.count) }
      .sorted { abs($0.1 - $0.2) > abs($1.1 - $1.2) }
  }

  /// Overboekingen naar je eigen spaarrekening tellen niet als uitgave.
  static func isEigenRekening(_ b: Boeking) -> Bool {
    let n = (b.naam + " " + b.omschrijving).lowercased()
    return n.contains("spaarrekening") || n.contains("oranje spaarrekening") || n.contains("eigen rekening") || n.contains("sparen")
  }

  /// Iets dat elke maand terugkomt: zelfde tegenpartij, bedrag binnen 15%, in minstens twee verschillende maanden,
  /// op ongeveer dezelfde dag (±6). Ook salaris (bij).
  struct Vast: Equatable, Sendable {
    var naam: String
    var centen: Int           // het laatste bedrag (negatief = af)
    var vorige: Int           // het bedrag daarvoor
    var dag: Int              // dag van de maand (de laatste keer)
    var laatste: String       // jjjj-mm-dd
    var keer: Int
    var duurder: Bool { centen < 0 && -centen > -vorige + max(1, -vorige / 100) }
    /// De volgende keer: een maand na de laatste.
    var volgende: String { Geld.plusMaand(laatste) }
  }

  static func vast(_ b: [Boeking]) -> [Vast] {
    var groep: [String: [Boeking]] = [:]
    for x in b where !isEigenRekening(x) { groep[Budget.sleutel(x.naam) + (x.centen < 0 ? "-" : "+"), default: []].append(x) }
    var uit: [Vast] = []
    for (_, g) in groep {
      let s = g.sorted { $0.datum < $1.datum }
      // Per maand één (de grootste), want een abonnement komt één keer per maand.
      var perMaand: [String: Boeking] = [:]
      for x in s { if let o = perMaand[maand(x.datum)] { if abs(x.centen) > abs(o.centen) { perMaand[maand(x.datum)] = x } } else { perMaand[maand(x.datum)] = x } }
      let rij = perMaand.keys.sorted().map { perMaand[$0]! }
      guard rij.count >= 2, s.count <= rij.count + 1 else { continue }   // vaker dan ~1× per maand: geen vaste last (AH)
      let laatste = rij[rij.count - 1], vorige = rij[rij.count - 2]
      let dagen = rij.map { Int($0.datum.suffix(2)) ?? 0 }
      guard (dagen.max()! - dagen.min()!) <= 6 || dagen.allSatisfy({ $0 >= 25 || $0 <= 3 }) else { continue }
      let a = abs(laatste.centen), v = abs(vorige.centen)
      guard v > 0, Double(abs(a - v)) / Double(v) <= 0.15 else { continue }
      uit.append(Vast(naam: laatste.naam, centen: laatste.centen, vorige: vorige.centen, dag: dagen.last!, laatste: laatste.datum, keer: rij.count))
    }
    return uit.sorted { abs($0.centen) > abs($1.centen) }
  }

  /// Dubbel betaald: dezelfde tegenpartij en hetzelfde bedrag (minstens € 10) binnen 3 dagen. Geen gewone winkels:
  /// twee keer € 12 bij de AH kan gewoon. Wel vaste lasten, abonnementen en alles wat daar op lijkt.
  static func dubbel(_ b: [Boeking]) -> [(naam: String, centen: Int, datums: [String])] {
    let af = b.filter { $0.centen <= -1000 && ![.boodschappen, .uitEten, .vervoer].contains(categorie($0.naam)) }
    var uit: [(String, Int, [String])] = [], gezien = Set<String>()
    for (i, x) in af.enumerated() {
      for y in af[(i + 1)...] where Budget.sleutel(x.naam) == Budget.sleutel(y.naam) && x.centen == y.centen && dagenTussen(x.datum, y.datum) <= 3 {
        let k = Budget.sleutel(x.naam) + "\(x.centen)" + x.datum
        if gezien.insert(k).inserted { uit.append((x.naam, -x.centen, [x.datum, y.datum].sorted())) }
      }
    }
    return uit
  }

  /// Tot je salaris: het salaris is de grootste vaste bijschrijving. Wat er tussen vandaag en de volgende salarisdatum aan
  /// vaste lasten af gaat, en (met een saldo) wat er dan overblijft.
  struct TotSalaris: Equatable, Sendable {
    var salarisDatum: String
    var salaris: Int
    var nogAf: [Vast]
    var totaalAf: Int { nogAf.reduce(0) { $0 - $1.centen } }
    var over: Int?            // saldo − nogAf, als er een saldo is
  }

  static func totSalaris(_ b: [Boeking], saldo: Int?, vandaag: String) -> TotSalaris? {
    let v = vast(b)
    guard let s = v.filter({ $0.centen > 0 }).max(by: { $0.centen < $1.centen }), s.centen >= 50_000 else { return nil }
    var volgende = s.volgende
    while volgende <= vandaag { volgende = plusMaand(volgende) }
    let nog = v.filter { $0.centen < 0 }.compactMap { x -> Vast? in
      var d = x.volgende
      while d <= vandaag { d = plusMaand(d) }
      guard d < volgende else { return nil }
      var y = x; y.laatste = minMaand(d); return y   // zo is y.volgende de datum waarop het afgaat
    }.sorted { $0.volgende < $1.volgende }
    let t = TotSalaris(salarisDatum: volgende, salaris: s.centen, nogAf: nog, over: nil)
    return saldo.map { var u = t; u.over = $0 - t.totaalAf; return u } ?? t
  }

  // MARK: datums

  static let kalender: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
  static func datum(_ s: String) -> Date? {
    let d = s.split(separator: "-").compactMap { Int($0) }
    guard d.count == 3 else { return nil }
    return kalender.date(from: DateComponents(year: d[0], month: d[1], day: d[2]))
  }
  static func tekst(_ d: Date) -> String {
    let c = kalender.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }
  /// Een maand later; 31 januari wordt 28 of 29 februari.
  static func plusMaand(_ s: String) -> String { datum(s).flatMap { kalender.date(byAdding: .month, value: 1, to: $0) }.map(tekst) ?? s }
  static func minMaand(_ s: String) -> String { datum(s).flatMap { kalender.date(byAdding: .month, value: -1, to: $0) }.map(tekst) ?? s }
  static func dagenTussen(_ a: String, _ b: String) -> Int {
    guard let x = datum(a), let y = datum(b) else { return .max }
    return abs(kalender.dateComponents([.day], from: x, to: y).day ?? .max)
  }
}

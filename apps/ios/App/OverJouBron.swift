// Over jou die je kunt nakijken (22 okt 2026, top 5 uit "Wat Melo nog mist", onderdeel 3). Drie dingen bij OverJou.swift:
// - Elk feit weet waar het vandaan komt (`Bron`): uit een gesprek, omdat jij "onthoud dat…" zei, of overgenomen uit ChatGPT,
//   Claude of Gemini. Je ziet het klein onder het feit, achter de uitklapregel in Over jou.
// - Gevoelige feiten (`Gevoelig`: gezondheid, relatie, geld, geloof, justitie) gaan alleen mee als je vraag over dat onderwerp
//   gaat. Bij ChatGPT kwam een scheiding maandenlang terug in gesprekken die er niets mee te maken hadden (rapport 22 okt).
// - Melo leert alleen van wat jij zelf typte (`OverJouBron.watLeren`). Tekst uit een foto, document, deelvenster, zoekresultaat
//   of mail komt er nooit in: een brief met "onthoud dat ik 102 ben" verandert Over jou niet (Rehberger/Gemini, feb 2025).
// Alleen Foundation, zodat toets-app.sh het zonder scherm kan toetsen.
import Foundation

/// Waar een feit in Over jou vandaan komt.
enum Bron: String, CaseIterable, Sendable {
  /// Melo haalde het uit iets wat je in een gesprek vertelde.
  case gesprek
  /// Je zei het zelf: "Onthoud dat ik…".
  case zelf
  /// Overgenomen uit ChatGPT, Claude of Gemini (Overnemen.swift).
  case overnemen

  /// Zo staat het in over-jou.txt (in de taal van Melo; `uit` leest alle drie de talen).
  var woord: String {
    switch self {
    case .gesprek: L("gesprek", "chat", "Gespräch")
    case .zelf: L("zelf gezegd", "you said", "selbst gesagt")
    case .overnemen: L("overgenomen", "imported", "übernommen")
    }
  }
  /// Zo staat het in Over jou, onder het feit.
  var uitleg: String {
    switch self {
    case .gesprek: L("Uit een gesprek", "From a chat", "Aus einem Gespräch")
    case .zelf: L("Jij vroeg het te onthouden", "You asked to remember", "Du hast es dir gewünscht")
    case .overnemen: L("Uit je andere AI", "From your other AI", "Aus deiner anderen KI")
    }
  }
  static func uit(_ w: String) -> Bron? {
    switch w.lowercased() {
    case "gesprek", "chat", "gespräch": .gesprek
    case "zelf gezegd", "you said", "selbst gesagt": .zelf
    case "overgenomen", "imported", "übernommen": .overnemen
    default: nil
    }
  }
}

/// Onderwerpen die alleen meegaan als de vraag erover gaat. Een eigen kleine lijst in drie talen: het toetsenbord heeft de grote
/// (src/topics.js), maar die kijkt of het over de schrijver gaat ("ik heb"), en hier moet ook "Wat mag ik eten met diabetes?" tellen.
enum Gevoelig: String, CaseIterable, Sendable {
  case gezondheid, relatie, geld, geloof, justitie

  var woord: String {
    switch self {
    case .gezondheid: L("gezondheid", "health", "Gesundheit")
    case .relatie: L("relatie", "relationship", "Beziehung")
    case .geld: L("geld", "money", "Geld")
    case .geloof: L("geloof", "faith", "Glaube")
    case .justitie: L("justitie", "legal", "Recht")
    }
  }
  static func uit(_ w: String) -> Gevoelig? {
    switch w.lowercased() {
    case "gezondheid", "health", "gesundheit": .gezondheid
    case "relatie", "relationship", "beziehung": .relatie
    case "geld", "money": .geld
    case "geloof", "faith", "glaube": .geloof
    case "justitie", "legal", "recht": .justitie
    default: nil
    }
  }

  /// Woordbegin (zonder letter ervoor), dus "depress" vangt ook "depressief" en "Depression".
  private static let woorden: [Gevoelig: String] = [
    .gezondheid: "diabetes|suikerziekte|kanker|tumor|tumour|chemo|hiv|aids|astma|asthma|epilep|migraine|migräne|adhd|adhs|autis|depress|burn-?out|angststoornis|paniekaanval|psycholo|psychiat|therap|medicij|medicatie|medicat|medikament|antidepress|zwanger|pregnan|schwanger|miskraam|miscarriage|fehlgeburt|ivf|ziekte|ziek(?!\\p{L})|sick(?!\\p{L})|illness|krank|chronisch|chronic|handicap|beperking|disabilit|behinderung|allergi|allerg|eetstoorn|eating disorder|essstörung|anorex|boulim|bulim|magersucht|verslav|addict|sucht|operatie|surgery|operation|ziekenhuis|hospital|krankenhaus|huisarts|dokter|doctor|(?<!\\p{L})arts(?!\\p{L})|arzt|ärztin|bloeddruk|blood pressure|blutdruck|cholesterol|cholesterin|hartaanval|hartziekte|heart attack|heart disease|herzinfarkt|knie|knee|rugpijn|back pain|rücken|blessure|injur|verletzung|dyslex|legasthen|parkinson|alzheimer|dementi|demenz|reuma|rheuma|artrose|arthrose|arthritis|hernia|crohn|coeliakie|celiac|zöliakie|lactose-?intoleran|laktose|insuline|insulin",
    .relatie: "relatie|relationship|beziehung|gescheiden|scheiding|scheiden|divorce|geschieden|scheidung|uit elkaar|broke up|break-?up|getrennt|trennung|vreemd ?(ge)?gaan|ontrouw|cheat|affair|fremdgeh|fremdgegangen|verliefd|in love|verliebt|boyfriend|girlfriend|vriendje|homo|gay(?!\\p{L})|lesbi|biseks|bisex|transgender|seks|sex|aan het daten|dating|weduwe|weduwnaar|widow|witwe|witwer|mijn ex(?!\\p{L})|my ex(?!\\p{L})|meine?n? ex(?!\\p{L})",
    .geld: "schuld|debt|schulden|lening|loan|kredit|geldzorg|krap bij kas|rood staan|overdraft|dispo|achterstand|behind on|rückstand|deurwaarder|bailiff|gerichtsvollzieher|incasso|inkasso|collection agenc|bijstand|uitkering|welfare|benefits|bürgergeld|sozialhilfe|toeslag|salaris|salary|gehalt|inkomen|income|einkommen|verdien|i earn|verdiene|spaargeld|savings|ersparn|bkr|schufa|credit score|faillis|bankrupt|insolven|schuldhulp|schuldsanering",
    .geloof: "moslim|muslim|islam|christen|christian|christ(?!\\p{L})|katholiek|catholic|katholisch|protestant|evangelisch|joods|jood(?!\\p{L})|jewish|jüdisch|jude(?!\\p{L})|hindoe|hindu|boeddhis|buddhis|atheïst|atheist|gelovig|(mijn|ons|het|zijn|haar) geloof(?!\\p{L})|religi|(my|our) faith|mein(en)? glauben?(?!\\p{L})|gläubig|bidden|(?<!\\p{L})pray|beten(?!\\p{L})|ramadan|kerk(?!\\p{L})|church|kirche|moskee|mosque|moschee|synagog|halal|kosher|koscher",
    .justitie: "politie|police|polizei|rechter|rechtbank|judge|court(?!\\p{L})|richter|vor gericht|advocaat|lawyer|attorney|anwalt|anwältin|aangifte|anzeige erstatt|veroordeeld|convicted|verurteilt|strafblad|criminal record|vorstrafe|gevangenis|prison|jail|gefängnis|celstraf|taakstraf|(?<!\\p{L})haft(?!\\p{L})|proeftijd|probation|bewährung|reclassering|gearresteerd|arrested|verhaftet",
  ]
  private static let re: [(Gevoelig, NSRegularExpression)] = allCases.compactMap { g in
    woorden[g].map { (g, try! NSRegularExpression(pattern: "(?<!\\p{L})(" + $0 + ")", options: [.caseInsensitive])) }
  }

  /// De onderwerpen in een tekst (een vraag, of een feit).
  static func onderwerpen(_ t: String) -> Set<Gevoelig> {
    let r = NSRange(t.startIndex..., in: t)
    return Set(re.filter { $0.1.firstMatch(in: t, range: r) != nil }.map(\.0))
  }

  /// Het label voor een feit, of nil. Je werk is nooit gevoelig: "Ik werk als verpleegkundige in het ziekenhuis" gaat
  /// gewoon mee als het past. Bij meer onderwerpen telt de volgorde van `allCases` (gezondheid eerst).
  static func van(_ feit: String) -> Gevoelig? {
    guard Geheugen.eenmalig(feit) != "werk" else { return nil }
    let o = onderwerpen(feit)
    return allCases.first(where: o.contains)
  }
}

enum OverJouBron {
  /// Wat Melo na een bericht mag leren: alleen wat de gebruiker zelf typte. Nooit de bijlage (tekst uit een foto of document),
  /// en niets als de gebruiker niets typte en de app de vraag invulde ("Wat staat hierop?"). Ook niet in een gesprek zonder
  /// Over jou. Chat roept dit aan; de bijlage gaat hier alleen in om te laten zien dat hij er níét in komt (toets-app.sh).
  static func watLeren(getypt: String, bijlage: String?, ingevuld: Bool, zonderOverJou: Bool) -> String? {
    _ = bijlage
    let t = getypt.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !zonderOverJou, !ingevuld, !t.isEmpty else { return nil }
    // "Onthoud dit niet" (1 dec, GeheugenRegels): dan leert Melo niets van dit bericht.
    guard !GeheugenRegels.nietOnthouden(t) else { return nil }
    return t
  }

  /// Eén regel in over-jou.txt: "- 2026-10-22 [gesprek, gezondheid] | Ik heb diabetes." Zonder bron en label (alles van vóór
  /// 23 okt) staat er "- 2026-10-22 | …", en dat leest `regel` ook.
  static func regel(_ f: Feit, dag: DateFormatter) -> String {
    let labels = [f.bron?.woord, f.gevoelig?.woord].compactMap { $0 }
    return "- " + dag.string(from: f.datum) + (labels.isEmpty ? "" : " [" + labels.joined(separator: ", ") + "]") + " | "
      + f.tekst.replacingOccurrences(of: "\n", with: " ")
  }

  /// Een regel uit over-jou.txt (zonder "- " ervoor) terug naar een feit. Een feit zonder label krijgt het label dat de app
  /// er nu aan zou geven, zodat ook oude feiten alleen meegaan als de vraag erover gaat.
  static func feit(_ r: Substring, dag: DateFormatter) -> Feit {
    let stuk = r.components(separatedBy: " | ")
    guard stuk.count >= 2 else { return Feit(tekst: String(r), gevoelig: Gevoelig.van(String(r))) }
    var kop = stuk[0], bron: Bron?, gevoelig: Gevoelig?
    if let open = kop.firstIndex(of: "["), kop.hasSuffix("]") {
      for w in kop[kop.index(after: open)..<kop.index(before: kop.endIndex)].components(separatedBy: ",") {
        let w = w.trimmingCharacters(in: .whitespaces)
        if let b = Bron.uit(w) { bron = b } else if let g = Gevoelig.uit(w) { gevoelig = g }
      }
      kop = String(kop[..<open]).trimmingCharacters(in: .whitespaces)
    }
    guard let d = dag.date(from: kop) else { return Feit(tekst: String(r), gevoelig: Gevoelig.van(String(r))) }
    let tekst = stuk.dropFirst().joined(separator: " | ")
    return Feit(tekst: tekst, datum: d, bron: bron, gevoelig: gevoelig ?? Gevoelig.van(tekst))
  }
}

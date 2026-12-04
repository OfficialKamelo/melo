// Allergieën (1 nov: "als melo een keer heeft gehoord dat iemand een notenallergie of een andere allergie heeft dan moet
// dat meteen worden opgeslagen en dan moeten er gerechten komen die daar rekening mee houden"). Aanleiding: de klanttest van
// 1 nov gaf "Kip siam" met cashewnoten bij "recepten met kip … zonder noten", en "zonder" gooide de zoekterm weg.
// Hier alleen de regels (herkennen, ingrediënten nakijken, de aanwijzing voor de AI), zonder app-code, zodat toets.sh ze toetst.
// Het bewaren in Over jou en het filteren van receptkaarten gebeurt in App/Chat.swift en App/Recepten.swift.
import Foundation

enum Allergie {
  /// De veertien allergenen van de EU, behalve sulfiet (dat staat nooit los in een recept). Per allergeen: hoe je het in een
  /// zin noemt, en welke ingrediënten het bevatten.
  struct Soort: Sendable {
    let sleutel: String
    let nl: String, en: String, de: String
    /// Waaraan je het allergeen in een zin herkent ("noten", "cashew", "nuts").
    let genoemd: String
    /// Ingrediënten waar het in zit. "Kokosmelk", "pindakaas" (bij melk) en "bloemkool" (bij gluten) tellen niet.
    let ingredient: String
  }

  static let soorten: [Soort] = [
    Soort(sleutel: "noten", nl: "noten", en: "nuts", de: "Nüsse",
          genoemd: #"(?<![a-z])(?:noot|noten|nuts?|nüsse|nuss)(?:(?![a-z])|(?=allerg|vrij|free|frei|intol))|cashew|hazelno|walno|amandel|almond|pecan|pistache|macadamia"#,
          ingredient: #"(?<![a-z])(noot|noten|nuts?|nüsse|nuss|cashew\w*|hazelno\w*|walno\w*|amandel\w*|almond\w*|pecan\w*|pistache\w*|pistachio\w*|macadamia\w*|paranoot|pijnboompit\w*|pine nuts?|marsepein|marzipan|praline|nougat|pesto|pinda\w*|peanut\w*|saté\w*|sate|satay|erdnuss\w*)(?![a-z])"#),
    Soort(sleutel: "pinda", nl: "pinda's", en: "peanuts", de: "Erdnüsse",
          genoemd: #"pinda|peanut|erdnuss|arachide"#,
          ingredient: #"(?<![a-z])(pinda\w*|peanut\w*|erdnuss\w*|saté\w*|sate|satay|arachide)(?![a-z])"#),
    Soort(sleutel: "gluten", nl: "gluten", en: "gluten", de: "Gluten",
          genoemd: #"gluten|tarwe|wheat|weizen|coeliakie|coeliac|celiac|zöliakie"#,
          ingredient: #"(?<![a-z])(gluten|tarwe\w*|wheat|weizen\w*|bloem(?!kool)|meel|mehl|flour|pasta|spaghetti|penne|macaroni|lasagne\w*|tagliatelle|fusilli|noedels?|noodles?|mie|brood\w*|bread|broodjes?|wraps?|tortilla\w*|couscous|bulgur|spelt|rogge|gerst|paneermeel|panko|bladerdeeg|deeg|pizza\w*|crackers?|beschuit|sojasaus|ketjap)(?![a-z])"#),
    Soort(sleutel: "melk", nl: "melk en lactose", en: "milk and lactose", de: "Milch und Laktose",
          genoemd: #"melk|lactose|zuivel|milk|dairy|milch|laktose|koemelk"#,
          ingredient: #"(?<![a-z])(?<!kokos)(?<!amandel)(?<!haver)(?<!soja)(?<!rijst)(?<!kokos-)(melk\w*|milk|milch|room\w*|cream|sahne|boter|butter|kaas|cheese|käse|yoghurt|joghurt|yogurt|kwark|quark|crème fraîche|creme fraiche|mascarpone|ricotta|mozzarella|parmezaan|parmesan|feta|halloumi|zuivel|lactose|laktose|karnemelk|roomkaas)(?![a-z])"#),
    Soort(sleutel: "ei", nl: "ei", en: "egg", de: "Ei",
          genoemd: #"(?<![a-z])(ei|eieren|egg|eggs|eier)(?![a-z])"#,
          ingredient: #"(?<![a-z])(ei|eieren|eidooiers?|eiwit(ten)?|egg|eggs|eier|mayonaise|mayo|mayonnaise)(?![a-z])"#),
    Soort(sleutel: "vis", nl: "vis", en: "fish", de: "Fisch",
          genoemd: #"(?<![a-z])(vis|fish|fisch)(?![a-z])"#,
          ingredient: #"(?<![a-z])(vis|fish|fisch|zalm|salmon|lachs|tonijn|tuna|thunfisch|kabeljauw|cod|makreel|haring|ansjovis|anchov\w*|forel|tilapia|pangasius|vissaus|fish sauce|kibbeling|schol|koolvis|heek|zeebaars|dorade)(?![a-z])"#),
    Soort(sleutel: "schaaldieren", nl: "schaaldieren", en: "shellfish", de: "Schalentiere",
          genoemd: #"schaaldier|garnal|shellfish|crustacean|schalentier|krab|kreeft|shrimp|prawn"#,
          ingredient: #"(?<![a-z])(garnaal|garnalen|gamba'?s?|scampi|kreeft|krab|langoustines?|shrimps?|prawns?|lobster|crab|garnelen|krabben)(?![a-z])"#),
    Soort(sleutel: "weekdieren", nl: "weekdieren", en: "molluscs", de: "Weichtiere",
          genoemd: #"weekdier|mollus|weichtier|mossel|oester|inktvis"#,
          ingredient: #"(?<![a-z])(mosselen|mossel|oesters?|inktvis|calamaris?|octopus|sint-jakobsschelp\w*|kokkels?|mussels?|oysters?|squid|scallops?|muscheln)(?![a-z])"#),
    Soort(sleutel: "soja", nl: "soja", en: "soy", de: "Soja",
          genoemd: #"soja|soy"#,
          ingredient: #"(?<![a-z])(soja\w*|soy\w*|ketjap|tofu|tempeh|edamame|miso)(?![a-z])"#),
    Soort(sleutel: "sesam", nl: "sesam", en: "sesame", de: "Sesam",
          genoemd: #"sesam"#,
          ingredient: #"(?<![a-z])(sesam\w*|tahin[i]?|hummus|houmous)(?![a-z])"#),
    Soort(sleutel: "selderij", nl: "selderij", en: "celery", de: "Sellerie",
          genoemd: #"selderij|celery|sellerie"#,
          ingredient: #"(?<![a-z])(\w*selderij|celery|\w*sellerie|selderiezout)(?![a-z])"#),
    Soort(sleutel: "mosterd", nl: "mosterd", en: "mustard", de: "Senf",
          genoemd: #"mosterd|mustard|senf"#,
          ingredient: #"(?<![a-z])(mosterd\w*|mustard|senf)(?![a-z])"#),
    Soort(sleutel: "lupine", nl: "lupine", en: "lupin", de: "Lupine",
          genoemd: #"lupine|lupin"#,
          ingredient: #"(?<![a-z])(lupine\w*|lupin)(?![a-z])"#),
  ]

  /// Een allergie of intolerantie: blijvend, dus naar Over jou. Vangt het stuk zin met wat erop volgt (of ervoor staat).
  static let allergiePatronen: [NSRegularExpression] = [
    #"allergi(?:sch|sche|e|c|isch|es|ies|s)\s+(?:voor|aan|op|tegen|to|gegen|für)\s+([^.!?;\n]{1,60})"#,
    #"(\p{L}{2,30})-?(?:allergie|allergy|allergien|intolerantie|intolerance|unverträglichkeit)"#,
    #"(\p{L}{2,20}) (?:allergy|intolerance)"#,
    #"(?:allergie|allergy|intolerantie|intolerance|allergien?)\s+(?:voor|tegen|to|for|gegen)\s+([^.!?;\n]{1,60})"#,
    #"(?:intolerant|overgevoelig)\s+(?:voor|to|gegen)\s+([^.!?;\n]{1,60})"#,
    #"(\p{L}{3,20})[- ]?(?:intolerant|unverträglich)"#,
    #"(coeliakie|coeliac|celiac|zöliakie)"#,
    #"(?:ik kan|ik mag|i can['’]?t|i cannot|ich darf|ich vertrage)\s+(?:geen|niet tegen|have|eat|keine?|kein)\s+([^.!?;\n]{1,40})"#,
  ].map { try! NSRegularExpression(pattern: $0, options: [.caseInsensitive]) }
  /// Alleen voor deze vraag: "zonder noten", "no nuts", "ohne Nüsse", "geen noten", "notenvrij", "gluten-free".
  static let zonderPatroon = try! NSRegularExpression(pattern: #"(?<!\p{L})(?:zonder|geen|no|without|ohne|keine?|kein)\s+([^.!?;\n]{1,40})|(?<!\p{L})(\p{L}+)-?(?:vrij|vrije|free|frei|freie)(?!\p{L})"#, options: [.caseInsensitive])

  struct Herkend: Equatable, Sendable {
    /// Allergieën en intoleranties: blijven bewaard.
    var allergie: [String] = []
    /// Ook alleen voor deze vraag te vermijden ("zonder noten"): allergie plus dit.
    var vermijd: [String] = []
  }

  static func sleutels(in stuk: String) -> [String] {
    let s = stuk.lowercased()
    return soorten.filter { treft($0.genoemd, s) }.map(\.sleutel)
  }

  static func herken(_ t: String) -> Herkend {
    var h = Herkend()
    let ns = t as NSString
    // Elk patroon apart: samengevoegd at "een allergie" het woord "noten" in "een allergie voor noten" op.
    for p in allergiePatronen {
      for m in p.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
        for k in sleutels(in: ns.substring(with: m.range)) where !h.allergie.contains(k) { h.allergie.append(k) }
      }
    }
    // "notenvrij", "glutenvrij": de sleutel staat in het woord; "zonder noten": erachter.
    for m in zonderPatroon.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
      for k in sleutels(in: ns.substring(with: m.range)) where !h.vermijd.contains(k) { h.vermijd.append(k) }
    }
    for k in h.allergie where !h.vermijd.contains(k) { h.vermijd.append(k) }
    return h
  }

  /// De allergieën die in Over jou staan (of in een ander stuk tekst, zoals de berichten van dit gesprek).
  static func bekend(in teksten: [String]) -> [String] {
    var uit: [String] = []
    for t in teksten { for k in herken(t).allergie where !uit.contains(k) { uit.append(k) } }
    return uit
  }

  /// Zit een van deze allergenen in de naam of de ingrediënten? Een regel die zelf "glutenvrij", "lactosevrij", "zonder …"
  /// of "vegan" zegt, telt voor dat allergeen niet ("glutenvrije pasta", "lactosevrije melk").
  static func bevat(_ ingredienten: [String], _ vermijd: [String]) -> [String] {
    var uit: [String] = []
    for k in vermijd {
      guard let s = soorten.first(where: { $0.sleutel == k }) else { continue }
      for regel in ingredienten {
        let r = regel.lowercased()
        let vrij = treft(#"vrij|free|frei|vegan|plantaardig|plant-based|zonder|without|ohne"#, r) && sleutels(in: r).contains(k)
        let plantMelk = k == "melk" && treft(#"haver|soja|amandel|kokos|rijst|vegan|plantaardig|plant-based|oat"#, r)
        if vrij || plantMelk { continue }
        if treft(s.ingredient, r) { uit.append(k); break }
      }
    }
    return uit
  }

  static func naam(_ k: String) -> String {
    guard let s = soorten.first(where: { $0.sleutel == k }) else { return k }
    return L(s.nl, s.en, s.de)
  }
  static func namen(_ k: [String]) -> String {
    let n = k.map(naam)
    guard n.count > 1 else { return n.first ?? "" }
    return n.dropLast().joined(separator: ", ") + L(" en ", " and ", " und ") + n.last!
  }

  /// Over wie gaat het? "Mijn zoon is allergisch voor noten" → "zoon". Nil: over de schrijver zelf.
  static func wie(_ t: String) -> String? {
    guard let m = try? NSRegularExpression(pattern: #"(?:mijn|m['’]n|my|mein|meine)\s+(\p{L}+)\s+(?:is|zijn|heeft|has|is also|ist|hat)\b"#, options: [.caseInsensitive]).firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
          let r = Range(m.range(at: 1), in: t) else { return nil }
    return String(t[r]).lowercased()
  }

  /// Het feit voor Over jou, in de woorden die je zelf zou typen. Over iemand anders: "Mijn zoon is allergisch voor noten."
  static func feit(_ k: String, wie: String? = nil) -> String {
    if let wie { return L("Mijn \(wie) is allergisch voor \(naam(k)).", "My \(wie) is allergic to \(naam(k)).", "Mein(e) \(wie) ist allergisch gegen \(naam(k)).") }
    return feit(k)
  }
  static func feit(_ k: String) -> String {
    switch k {
    case "melk": return L("Ik kan niet tegen melk en lactose.", "I can’t have milk or lactose.", "Ich vertrage keine Milch und keine Laktose.")
    case "gluten": return L("Ik kan niet tegen gluten.", "I can’t have gluten.", "Ich vertrage kein Gluten.")
    default: return L("Ik ben allergisch voor \(naam(k)).", "I’m allergic to \(naam(k)).", "Ich bin allergisch gegen \(naam(k)).")
    }
  }

  /// Gaat het over eten? Dan krijgt de AI de allergieën mee.
  static let overEten = try! NSRegularExpression(pattern: #"recept|eten|eet |koken|kook|gerecht|maaltijd|avondeten|lunch|ontbijt|diner|toetje|dessert|snack|tussendoor|bakken|taart|koek|boodschappen|restaurant|menu|bestellen|afhaal|saus|soep|salade|smoothie|ingrediënt|voeding|dieet|calorie|kcal|recipe|meal|dinner|breakfast|cook|bake|food|eat|snack|grocer|rezept|essen|kochen|backen|gericht|mahlzeit|frühstück|abendessen"#, options: [.caseInsensitive])
  static func gaatOverEten(_ t: String) -> Bool { overEten.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// De aanwijzing voor de AI, onzichtbaar voor de gebruiker.
  static func aanwijzing(_ k: [String]) -> String? {
    guard !k.isEmpty else { return nil }
    let n = namen(k)
    return L("(Belangrijk, uit Over jou: ik ben allergisch voor \(n). Noem nooit gerechten, ingrediënten of producten met \(n), ook niet als iets optioneel is. Vraag hier niet opnieuw naar; houd er gewoon rekening mee.)",
             "(Important, from About you: I’m allergic to \(n). Never suggest dishes, ingredients or products with \(n), not even as optional. Don’t ask about it again; just take it into account.)",
             "(Wichtig, aus Über dich: Ich bin allergisch gegen \(n). Schlage nie Gerichte, Zutaten oder Produkte mit \(n) vor, auch nicht optional. Frag nicht noch einmal danach; berücksichtige es einfach.)")
  }

  static func treft(_ p: String, _ t: String) -> Bool { t.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }
}

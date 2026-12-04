// Icoontjes in de antwoorden van Melo (9 nov: "ook goed om met dit soort icoontjes te werken", "in antwoorden van
// melo", met een screenshot van ChatGPT): een lijst met vetgedrukte kopjes ("- **Herinneringen**: …") wordt rijen met een
// lijn-icoon links (SF Symbols, grijs), het kopje vet en de uitleg eronder. Het icoon kiest de app uit de woorden van het
// kopje, op het toestel; het model hoeft er niets voor te doen. Hetzelfde bestand staat in melo-ios (App/) en melo-mac.
// Alleen als er minstens twee van zulke punten zijn en de helft een passend icoon heeft; anders blijft het gewone tekst.
import SwiftUI

enum Icoontjes {
  enum Blok: Equatable {
    case tekst(String)
    case kop(String, icoon: String?)
    case punt(titel: String, uitleg: String, icoon: String?)
  }

  /// Woorden (begin van een woord, kleine letters) → SF Symbol. Volgorde telt: het eerste dat past, wint.
  static let woorden: [(String, [String])] = [
    ("exclamationmark.triangle", ["waarschuw", "oplicht", "phishing", "scam", "fraude", "betrug", "risico", "risk", "gevaar", "danger", "pas op", "let op", "warning", "warnung", "achtung"]),
    ("alarm", ["herinner", "remind", "erinner", "wekker", "alarm", "eenmalig"]),
    ("arrow.triangle.2.circlepath", ["terugker", "herhaal", "elke ", "dagelijks", "wekelijks", "maandelijks", "recurring", "repeat", "daily", "weekly", "monthly", "wiederkehr", "täglich", "wöchentlich", "routine", "gewoonte", "habit"]),
    ("scope", ["monitor", "bewaak", "in de gaten", "volg", "track", "überwach"]),
    ("doc.text", ["rapport", "overzicht", "analyse", "samenvat", "verslag", "report", "summary", "overview", "übersicht", "zusammenfass"]),
    ("calendar.badge.clock", ["geplan", "taak", "taken", "scheduled", "task", "aufgabe", "geplant"]),
    ("calendar", ["agenda", "afspra", "kalender", "calendar", "termin", "planning", "plannen", "plan ", "schedule", "datum", "date"]),
    ("envelope", ["mail", "inbox", "brief", "letter", "post "]),
    ("message", ["bericht", "whatsapp", "sms", "message", "chat", "nachricht", "appje"]),
    ("phone", ["bel ", "bellen", "telefoon", "call", "phone", "anruf", "telefon"]),
    ("eurosign.circle", ["geld", "kosten", "prijs", "budget", "betaal", "betalen", "spar", "bespar", "money", "cost", "price", "pay", "save", "preis", "zahl", "euro", "€", "toeslag", "belasting", "tax", "steuer", "rekening", "bank"]),
    ("fork.knife", ["eten", "recept", "maaltijd", "koken", "ontbijt", "lunch", "diner", "food", "recipe", "meal", "cook", "breakfast", "dinner", "essen", "rezept", "kochen", "voeding", "nutrition"]),
    ("cup.and.saucer", ["koffie", "coffee", "kaffee", "cafeïne", "caffeine", "koffein", "thee", "tea", "tee "]),
    ("drop", ["water", "drink", "hydrat", "trinken"]),
    ("moon", ["slaap", "slapen", "sleep", "schlaf", "nacht", "night", "avond", "evening"]),
    ("figure.walk", ["sport", "beweg", "wandel", "loop", "train", "workout", "exercise", "fitness", "fiets", "bike", "rad"]),
    ("cross.case", ["gezond", "dokter", "huisarts", "arts ", "ziek", "pijn", "medic", "health", "doctor", "pain", "arzt", "gesund", "krank", "zorg", "care", "apothe", "pharma"]),
    ("leaf", ["stress", "rust", "ontspan", "relax", "mental", "adem", "breath", "ruhe", "entspann", "zelfzorg"]),
    ("airplane", ["vlucht", "vliegen", "flight", "fly", "flug", "reis", "travel", "reise", "vakantie", "holiday", "urlaub"]),
    ("tram", ["trein", "ns ", "ov ", "bus", "tram", "metro", "train", "zug", "bahn"]),
    ("car", ["auto", "car", "rijden", "drive", "parkeer", "parking", "fahren"]),
    ("map", ["route", "kaart", "map", "locatie", "location", "plek", "place", "adres", "address", "ort"]),
    ("cloud.sun", ["weer", "regen", "weather", "rain", "wetter", "zon", "sun"]),
    ("cart", ["boodschap", "winkel", "kopen", "shop", "buy", "einkauf", "kaufen", "bestel", "order"]),
    ("house", ["huis", "woning", "thuis", "home", "house", "haus", "wohnung", "schoonmaak", "clean", "putz"]),
    ("briefcase", ["werk", "kantoor", "baan", "work", "office", "job", "arbeit", "büro", "beruf", "sollicit"]),
    ("graduationcap", ["leer", "studie", "school", "huiswerk", "toets", "examen", "learn", "study", "homework", "exam", "lern", "schule", "prüfung"]),
    ("person.2", ["familie", "kind", "vriend", "partner", "ouder", "family", "friend", "parent", "people", "mensen", "freund", "eltern", "samen", "together", "contact", "sociaal", "social"]),
    ("music.note", ["muziek", "music", "musik", "concert", "konzert", "liedje", "song"]),
    ("book", ["boek", "lees", "lezen", "artikel", "book", "read", "article", "buch", "lesen"]),
    ("iphone", ["scherm", "screen", "bildschirm", "telefoon weg", "app ", "apps", "notificat", "melding"]),
    ("photo", ["foto", "photo", "beeld", "image", "bild", "plaatje", "picture"]),
    ("doc", ["bestand", "document", "pdf", "file", "datei", "formulier", "form"]),
    ("magnifyingglass", ["zoek", "search", "such", "onderzoek", "research", "vergelijk", "compare", "vergleich"]),
    ("lock", ["veilig", "privacy", "beveilig", "wachtwoord", "safe", "secure", "security", "password", "sicher", "datenschutz", "passwort"]),
    ("clock", ["tijd", "uur", "minuten", "time", "hour", "minute", "zeit", "stunde", "snel", "quick", "schnell"]),
    ("bolt", ["energie", "energy", "stroom", "power", "strom", "batterij", "battery", "akku"]),
    ("lightbulb", ["tip", "idee", "idea", "advies", "advice", "rat ", "hint", "inspiratie"]),
    ("flag", ["stap", "begin", "start", "step", "schritt", "doel", "goal", "ziel"]),
    ("checkmark.circle", ["klaar", "done", "fertig", "check", "controle", "control", "prüf"]),
    ("questionmark.circle", ["vraag", "question", "frage", "waarom", "why", "warum"]),
  ]

  /// Het icoon bij een kopje, of nil als niets past.
  static func icoon(_ titel: String) -> String? {
    let t = titel.lowercased()
    for (symbool, lijst) in woorden {
      for w in lijst {
        // Het begin van een woord ("sport", niet "transport"); met een spatie erachter ook het eind ("plan ", niet "plank").
        let kern = NSRegularExpression.escapedPattern(for: w.trimmingCharacters(in: .whitespaces))
        let patroon = "(^|[^\\p{L}])" + kern + (w.hasSuffix(" ") ? "([^\\p{L}]|$)" : "")
        if t.range(of: patroon, options: .regularExpression) != nil { return symbool }
      }
    }
    return nil
  }

  private static let puntRe = try! NSRegularExpression(pattern: #"^\s{0,3}(?:[-*•]|\d{1,2}[.)])\s+\*\*(.+?)\*\*\s*[:.\-–—]?\s*(.*)$"#)
  private static let kopRe = try! NSRegularExpression(pattern: #"^\s{0,3}#{1,4}\s+(.+?)\s*#*$"#)

  /// De blokken van een antwoord, of nil als het geen lijst met kopjes is (dan blijft het gewone tekst).
  static func blokken(_ tekst: String) -> [Blok]? {
    var uit: [Blok] = []
    var alinea: [String] = []
    func sluit() { let a = alinea.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines); if !a.isEmpty { uit.append(.tekst(a)) }; alinea = [] }
    for regel in tekst.components(separatedBy: "\n") {
      let ns = regel as NSString, r = NSRange(location: 0, length: ns.length)
      if let m = puntRe.firstMatch(in: regel, range: r) {
        sluit()
        let titel = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: CharacterSet(charactersIn: ": "))
        var uitleg = ns.substring(with: m.range(at: 2))
        // De uitleg staat op een eigen regel, dus met een hoofdletter ("ga elke dag" → "Ga elke dag").
        if let e = uitleg.first, e.isLowercase { uitleg = e.uppercased() + uitleg.dropFirst() }
        uit.append(.punt(titel: titel, uitleg: uitleg, icoon: icoon(titel) ?? icoon(uitleg)))
      } else if let m = kopRe.firstMatch(in: regel, range: r) {
        sluit()
        let kop = ns.substring(with: m.range(at: 1)).replacingOccurrences(of: "**", with: "")
        uit.append(.kop(kop, icoon: icoon(kop)))
      } else if regel.trimmingCharacters(in: .whitespaces).isEmpty {
        sluit()
      } else if case .punt(let t, let u, let i)? = uit.last, alinea.isEmpty, regel.hasPrefix("  ") || regel.hasPrefix("\t") {
        // Een ingesprongen regel onder een punt hoort bij dat punt ("  Bijvoorbeeld: …").
        uit[uit.count - 1] = .punt(titel: t, uitleg: u.isEmpty ? regel.trimmingCharacters(in: .whitespaces) : u + "\n" + regel.trimmingCharacters(in: .whitespaces), icoon: i)
      } else {
        alinea.append(regel)
      }
    }
    sluit()
    var punten = 0, metIcoon = 0
    for b in uit { if case .punt(_, _, let i) = b { punten += 1; if i != nil { metIcoon += 1 } } }
    guard punten >= 2, metIcoon * 2 >= punten else { return nil }
    return uit
  }

  static func heeft(_ tekst: String) -> Bool { blokken(tekst) != nil }

  static func inline(_ s: String) -> AttributedString {
    (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
  }
}

/// Een antwoord met icoontjes: kopjes en punten met een lijn-icoon links, gewone alinea's ertussen.
struct TekstMetIcoontjes: View {
  let tekst: String
  var grootte: CGFloat = 17
  var body: some View {
    let blokken = Icoontjes.blokken(tekst) ?? [.tekst(tekst)]
    VStack(alignment: .leading, spacing: grootte * 0.85) {
      ForEach(Array(blokken.enumerated()), id: \.offset) { _, b in
        switch b {
        case .tekst(let t):
          Text(Icoontjes.inline(t)).font(.system(size: grootte)).lineSpacing(grootte * 0.18)
        case .kop(let k, let i):
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let i { Image(systemName: i).font(.system(size: grootte * 1.05, weight: .regular)).foregroundStyle(.secondary) }
            Text(Icoontjes.inline(k)).font(.system(size: grootte * 1.12, weight: .semibold))
          }
          .padding(.top, grootte * 0.3)
        case .punt(let t, let u, let i):
          HStack(alignment: .firstTextBaseline, spacing: grootte * 0.75) {
            Image(systemName: i ?? "circle.fill")
              .font(.system(size: i == nil ? grootte * 0.4 : grootte * 1.0, weight: .regular))
              .foregroundStyle(.secondary)
              .frame(width: grootte * 1.4)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: grootte * 0.3) {
              Text(Icoontjes.inline(t)).font(.system(size: grootte, weight: .semibold))
              if !u.isEmpty { Text(Icoontjes.inline(u)).font(.system(size: grootte)).lineSpacing(grootte * 0.18) }
            }
          }
          .padding(.leading, grootte * 0.4)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

#if DEBUG || VOORBEELD
extension Icoontjes {
  /// Voor de simulator (-icoonProef) en screenshots: een vraag en een antwoord met kopjes.
  static let proef: [(ik: Bool, tekst: String)] = [
    (true, "Hoe slaap ik beter?"),
    (false, "Goed slapen begint overdag. Dit helpt het meest:\n\n- **Vaste tijden**: ga elke dag rond hetzelfde uur naar bed, ook in het weekend.\n- **Minder schermtijd**: leg je telefoon een uur voor het slapen weg.\n- **Beweging**: wandel 30 minuten per dag, het liefst buiten.\n- **Cafeïne**: drink na 14:00 geen koffie of cola meer.\n\nSlaap je na drie weken nog slecht? Bespreek het met je huisarts."),
  ]
}
#endif

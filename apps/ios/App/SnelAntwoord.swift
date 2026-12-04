import Foundation

/// "Hey Melo, wat kan je allemaal?" en een groet (29 nov: "dit duurde letterlijk 10 seconde"): meteen een vast antwoord,
/// zonder model. Drie korte regels met voorbeelden uit de apps die echt gekoppeld zijn, en drie vragen om op te tikken.
enum SnelAntwoord {
  nonisolated static let watKan = try! NSRegularExpression(pattern:
    "^\\s*((hey|hoi|hallo|hi|hello|yo|oke|oké|ok)[,!]?\\s*)?(melow?[,!]?\\s*)?(wat (kan|kun|doe) (je|jij|melo)( (allemaal|zoal|eigenlijk|voor (mij|me)( doen)?|nou|nu|precies|doen))*|wat zijn je (functies|mogelijkheden)|waar kan (je|jij) (me|mij) mee helpen|waarmee kan (je|jij) (me|mij) helpen|what can you( do| help( me)? with)?( for me)?|what do you do|help)\\s*[?!.]*\\s*$",
    options: [.caseInsensitive])
  nonisolated static let groet = try! NSRegularExpression(pattern:
    "^\\s*(hey|hoi|hallo|hi|hello|hee|yo|goedemorgen|goedemiddag|goedenavond|good morning|morning)( (melo|daar|there))?\\s*[!.,]*\\s*$|^\\s*((hey|hoi|hallo|hi)[,!]?\\s*)?(melo[,!]?\\s*)?(hoe gaat (het|ie)( met (je|jou))?|how are you( doing)?)\\s*[?!.]*\\s*$",
    options: [.caseInsensitive])

  enum Soort { case watKan, groet }

  static func herken(_ t: String) -> Soort? {
    guard t.count <= 80 else { return nil }
    let r = NSRange(t.startIndex..., in: t)
    if watKan.firstMatch(in: t, range: r) != nil { return .watKan }
    if groet.firstMatch(in: t, range: r) != nil { return .groet }
    return nil
  }

  /// Een voorbeeld: wat er in de regel staat, en de vraag om op te tikken.
  struct Voorbeeld: Equatable { let regel: String; let vraag: String }

  /// Per gekoppelde dienst één voorbeeld; daarna wat op elke Mac kan (Agenda, rekenen, een bestand).
  static func voorbeelden(gekoppeld: [String]) -> [Voorbeeld] {
    var uit: [Voorbeeld] = []
    func voeg(_ v: Voorbeeld) { if uit.count < 3, !uit.contains(v) { uit.append(v) } }
    for d in gekoppeld {
      switch d {
      case "outlook", "gmail", "icloud": voeg(.init(regel: L("Mail: ik zeg wat er vandaag in je inbox staat.", "Mail: I tell you what's in your inbox today."), vraag: L("Wat staat er vandaag in mijn inbox?", "What's in my inbox today?")))
      case "googleAgenda", "agenda": voeg(.init(regel: L("Agenda: ik zoek wanneer je tijd hebt.", "Calendar: I find when you're free."), vraag: L("Wanneer heb ik morgen tijd?", "When am I free tomorrow?")))
      case "googleDrive", "onedrive", "dropbox": voeg(.init(regel: L("Bestanden: ik vind een bestand met één vraag.", "Files: I find a file with one question."), vraag: L("Zoek mijn laatste factuur", "Find my latest invoice")))
      case "ns": voeg(.init(regel: L("Trein: ik zoek de volgende trein voor je.", "Train: I look up the next train."), vraag: L("Wanneer gaat de volgende trein naar Utrecht?", "When is the next train to Utrecht?")))
      default: break
      }
    }
    voeg(.init(regel: L("Agenda: ik zet een afspraak of herinnering voor je klaar.", "Calendar: I set up an appointment or reminder."), vraag: L("Zet morgen om 9 uur tandarts in mijn agenda", "Put dentist at 9 tomorrow in my calendar")))
    voeg(.init(regel: L("Rekenen: ik reken het precies uit.", "Maths: I work it out exactly."), vraag: L("Verdeel € 84,60 over 6 mensen", "Split €84.60 between 6 people")))
    voeg(.init(regel: L("Bestanden: ik maak er een pdf, Word of Excel van.", "Files: I turn it into a PDF, Word or Excel file."), vraag: L("Maak een boodschappenlijst als pdf", "Make a shopping list as a PDF")))
    return uit
  }

  static func antwoord(_ s: Soort, gekoppeld: [String], naam: String) -> (tekst: String, tik: [String]) {
    let v = voorbeelden(gekoppeld: gekoppeld)
    let kop: String
    switch s {
    case .watKan: kop = L("Ik doe klusjes voor je, in je eigen apps.", "I do jobs for you, in your own apps.")
    case .groet: kop = naam.isEmpty ? L("Hoi. Waar kan ik mee helpen?", "Hi. What can I help with?") : L("Hoi \(naam). Waar kan ik mee helpen?", "Hi \(naam). What can I help with?")
    }
    let regels = s == .watKan ? "\n\n" + v.map { "- " + $0.regel }.joined(separator: "\n") : ""
    return (kop + regels, v.map(\.vraag))
  }
}

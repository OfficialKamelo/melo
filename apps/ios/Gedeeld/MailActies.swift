// Mail ordenen na jouw ja (15 nov 2026). De maker: "Kan je mails naar spam zetten die niet belangrijk zijn?" kreeg "dat kan
// ik niet". Nu: naar Ongewenst, archiveren, (on)gelezen, een vlag, naar de Prullenbak en terug naar de Inbox.
// - De code herkent de opdracht in jouw vraag (nooit in de tekst van een mail) en kiest zelf de mails (hooguit 25), op de
//   labels van MailRegels; het model kiest niets.
// - Jij ziet de lijst op de goedkeuringskaart (App/Goedkeuring.swift) en vinkt af wat niet mag. Alleen wat aan staat gebeurt.
// - Nooit versturen, nooit definitief wissen: verwijderen is verplaatsen naar de Prullenbak (Verwijderde items).
// - Na elke actie kijkt de app of het echt zo is (de mail opnieuw ophalen in de doelmap) en zegt pas dan "gedaan". Elke
//   actie geeft terug wat nodig is om hem ongedaan te maken (nieuwe id, map).
// - Outlook: Graph move en PATCH, met Mail.ReadWrite (Microsoft.schrijfSleutel, één keer opnieuw inloggen).
//   iCloud Mail: IMAP UID MOVE (anders UID COPY + \Deleted + UID EXPUNGE van alleen die UID), UID STORE voor vlaggen.
//   Gmail: kan nog niet (alleen lezen, gmail.readonly). TODO: gmail.modify aanvragen bij Google, dan POST
//   /messages/{id}/modify met addLabelIds/removeLabelIds (SPAM, INBOX, UNREAD, STARRED, TRASH via /trash).
// Toets: sh toets-mailacties.sh (nagebootste Graph en IMAP, geen netwerk en geen Sleutelhanger).
import Foundation

enum MailActie: String, CaseIterable, Sendable {
  case naarOngewenst, archiveer, gelezen, ongelezen, vlag, geenVlag, prullenbak, terugNaarInbox

  /// Wat het terugdraait.
  var omgekeerd: MailActie {
    switch self {
    case .naarOngewenst, .archiveer, .prullenbak: .terugNaarInbox
    case .terugNaarInbox: .terugNaarInbox
    case .gelezen: .ongelezen
    case .ongelezen: .gelezen
    case .vlag: .geenVlag
    case .geenVlag: .vlag
    }
  }
  var verplaatst: Bool { [.naarOngewenst, .archiveer, .prullenbak, .terugNaarInbox].contains(self) }
  /// De bekende map bij Graph (well-known name).
  var graphMap: String? {
    switch self {
    case .naarOngewenst: "junkemail"
    case .archiveer: "archive"
    case .prullenbak: "deleteditems"
    case .terugNaarInbox: "inbox"
    default: nil
    }
  }
  /// De special-use-vlag van de map bij IMAP (RFC 6154), en de gewone naam als de server die vlag niet geeft.
  var imapMap: (vlag: String, naam: String)? {
    switch self {
    case .naarOngewenst: ("\\Junk", "Junk")
    case .archiveer: ("\\Archive", "Archive")
    case .prullenbak: ("\\Trash", "Deleted Messages")
    case .terugNaarInbox: ("", "INBOX")
    default: nil
    }
  }

  /// "3 mails naar Ongewenst" (de kop van de kaart).
  func kop(_ n: Int) -> String {
    let m = n == 1 ? L("1 mail", "1 email", "1 E-Mail") : L("\(n) mails", "\(n) emails", "\(n) E-Mails")
    switch self {
    case .naarOngewenst: return m + L(" naar Ongewenst", " to Junk", " in den Spam")
    case .archiveer: return m + L(" naar Archief", " to Archive", " ins Archiv")
    case .prullenbak: return m + L(" naar de Prullenbak", " to the Trash", " in den Papierkorb")
    case .terugNaarInbox: return m + L(" terug naar de Inbox", " back to the Inbox", " zurück in den Posteingang")
    case .gelezen: return m + L(" als gelezen markeren", " mark as read", " als gelesen markieren")
    case .ongelezen: return m + L(" als ongelezen markeren", " mark as unread", " als ungelesen markieren")
    case .vlag: return m + L(" een vlag geven", " flag", " markieren")
    case .geenVlag: return m + L(" zonder vlag", " unflag", " Markierung entfernen")
    }
  }
  /// De kop van de kaart als vraag (23 nov, bord "Kaart wacht op jouw ja"): "Naar Archief?".
  var vraag: String {
    switch self {
    case .naarOngewenst: L("Naar Ongewenst?", "To Junk?", "In den Spam?")
    case .archiveer: L("Naar Archief?", "To Archive?", "Ins Archiv?")
    case .prullenbak: L("Naar de Prullenbak?", "To the Trash?", "In den Papierkorb?")
    case .terugNaarInbox: L("Terug naar de Inbox?", "Back to the Inbox?", "Zurück in den Posteingang?")
    case .gelezen: L("Als gelezen markeren?", "Mark as read?", "Als gelesen markieren?")
    case .ongelezen: L("Als ongelezen markeren?", "Mark as unread?", "Als ungelesen markieren?")
    case .vlag: L("Een vlag geven?", "Flag these?", "Markieren?")
    case .geenVlag: L("Vlag weghalen?", "Remove the flag?", "Markierung entfernen?")
    }
  }
  /// De knop telt mee met de vinkjes: "Ja, zet 4 mails weg". 0: "Kies eerst een mail".
  func ja(_ n: Int) -> String {
    if n == 0 { return L("Kies eerst een mail", "Choose an email first", "Wähle zuerst eine E-Mail") }
    let een = n == 1
    switch self {
    // Canvas v133: "Archiveer 25", het getal telt mee.
    case .archiveer: return L("Archiveer \(n)", "Archive \(n)", "\(n) archivieren")
    case .naarOngewenst: return een ? L("Ja, zet 1 mail weg", "Yes, move 1 email", "Ja, 1 E-Mail verschieben") : L("Ja, zet \(n) mails weg", "Yes, move \(n) emails", "Ja, \(n) E-Mails verschieben")
    case .prullenbak: return een ? L("Ja, gooi 1 mail weg", "Yes, delete 1 email", "Ja, 1 E-Mail löschen") : L("Ja, gooi \(n) mails weg", "Yes, delete \(n) emails", "Ja, \(n) E-Mails löschen")
    case .terugNaarInbox: return een ? L("Ja, zet 1 mail terug", "Yes, move 1 email back", "Ja, 1 E-Mail zurück") : L("Ja, zet \(n) mails terug", "Yes, move \(n) emails back", "Ja, \(n) E-Mails zurück")
    case .gelezen, .ongelezen, .vlag, .geenVlag: return een ? L("Ja, 1 mail", "Yes, 1 email", "Ja, 1 E-Mail") : L("Ja, \(n) mails", "Yes, \(n) emails", "Ja, \(n) E-Mails")
    }
  }
  /// De bon na het nakijken: "4 mails in Archief".
  func bon(_ n: Int) -> String {
    let m = n == 1 ? L("1 mail", "1 email", "1 E-Mail") : L("\(n) mails", "\(n) emails", "\(n) E-Mails")
    switch self {
    case .naarOngewenst: return m + L(" in Ongewenst", " in Junk", " im Spam")
    case .archiveer: return m + L(" in Archief", " in Archive", " im Archiv")
    case .prullenbak: return m + L(" in de Prullenbak", " in the Trash", " im Papierkorb")
    case .terugNaarInbox: return m + L(" terug in de Inbox", " back in the Inbox", " wieder im Posteingang")
    case .gelezen, .ongelezen, .vlag, .geenVlag: return gedaan(n)
    }
  }
  /// Dezelfde bon als gewone zin, met de afzender als je die noemde. Zonder aantal (dat staat op de bon).
  func gewoon(van: String?) -> String? {
    if let van {
      switch self {
      case .naarOngewenst: return L("De post van \(van) staat nu in Ongewenst.", "The mail from \(van) is now in Junk.", "Die Post von \(van) ist jetzt im Spam.")
      case .archiveer: return L("De post van \(van) staat nu in je archief.", "The mail from \(van) is now in your archive.", "Die Post von \(van) ist jetzt in deinem Archiv.")
      case .prullenbak: return L("De post van \(van) ligt nu in de Prullenbak.", "The mail from \(van) is now in the Trash.", "Die Post von \(van) ist jetzt im Papierkorb.")
      case .terugNaarInbox: return L("De post van \(van) staat weer in je inbox.", "The mail from \(van) is back in your inbox.", "Die Post von \(van) ist wieder in deinem Posteingang.")
      default: return nil
      }
    }
    switch self {
    case .naarOngewenst: return L("Wat je koos, staat nu in Ongewenst.", "What you picked is now in Junk.", "Was du gewählt hast, ist jetzt im Spam.")
    case .archiveer: return L("Wat je koos, staat nu in je archief.", "What you picked is now in your archive.", "Was du gewählt hast, ist jetzt in deinem Archiv.")
    case .prullenbak: return L("Wat je koos, ligt nu in de Prullenbak.", "What you picked is now in the Trash.", "Was du gewählt hast, ist jetzt im Papierkorb.")
    case .terugNaarInbox: return L("Wat je koos, staat weer in je inbox.", "What you picked is back in your inbox.", "Was du gewählt hast, ist wieder in deinem Posteingang.")
    default: return nil
    }
  }
  /// "3 mails staan in Ongewenst" (na het nakijken).
  func gedaan(_ n: Int) -> String {
    let een = n == 1
    let m = een ? L("1 mail", "1 email", "1 E-Mail") : L("\(n) mails", "\(n) emails", "\(n) E-Mails")
    switch self {
    case .naarOngewenst: return m + L(een ? " staat in Ongewenst" : " staan in Ongewenst", een ? " is in Junk" : " are in Junk", een ? " ist im Spam" : " sind im Spam")
    case .archiveer: return m + L(een ? " staat in Archief" : " staan in Archief", een ? " is in Archive" : " are in Archive", een ? " ist im Archiv" : " sind im Archiv")
    case .prullenbak: return m + L(een ? " staat in de Prullenbak" : " staan in de Prullenbak", een ? " is in the Trash" : " are in the Trash", een ? " ist im Papierkorb" : " sind im Papierkorb")
    case .terugNaarInbox: return m + L(een ? " staat weer in de Inbox" : " staan weer in de Inbox", een ? " is back in the Inbox" : " are back in the Inbox", een ? " ist wieder im Posteingang" : " sind wieder im Posteingang")
    case .gelezen: return m + L(" gemarkeerd als gelezen", " marked as read", " als gelesen markiert")
    case .ongelezen: return m + L(" gemarkeerd als ongelezen", " marked as unread", " als ungelesen markiert")
    case .vlag: return m + L(een ? " heeft een vlag" : " hebben een vlag", een ? " is flagged" : " are flagged", " markiert")
    case .geenVlag: return m + L(" zonder vlag", " unflagged", " ohne Markierung")
    }
  }
  /// De knop die het terugdraait.
  var terugKnop: String {
    switch self {
    case .naarOngewenst, .archiveer, .prullenbak: L("Zet terug", "Undo", "Rückgängig")
    case .terugNaarInbox: ""
    case .gelezen: L("Weer ongelezen", "Mark unread again", "Wieder ungelesen")
    case .ongelezen: L("Weer gelezen", "Mark read again", "Wieder gelesen")
    case .vlag: L("Haal de vlag weg", "Remove the flag", "Markierung entfernen")
    case .geenVlag: L("Zet de vlag terug", "Flag again", "Wieder markieren")
    }
  }
}

/// Eén mail waar een actie op werkt: genoeg om hem terug te vinden en terug te zetten.
struct MailDoel: Equatable, Sendable, Identifiable {
  var bron: MailBron
  /// Graph: de bericht-id (verandert na een move). IMAP: de UID in `map`.
  var id: String
  /// IMAP: de Message-ID (blijft gelijk na een move), om hem in de doelmap terug te vinden.
  var mid = ""
  /// IMAP: de map waar hij nu staat ("INBOX", "Junk").
  var map = "INBOX"
  var titel: String
  var regel: String
  var aan = true
  /// De afzender, om de kaart per afzender te groeperen ("LinkedIn · 5", 15 nov).
  var afzender = ""
}

/// Wat er gebeurde: wat gelukt én nagekeken is (met de nieuwe id's), wat niet, of waarom het niet kon.
struct MailUitslag: Equatable, Sendable {
  var actie: MailActie
  var gelukt: [MailDoel] = []
  var mislukt: [MailDoel] = []
  var geweigerd: String? = nil
  /// E3 (17 nov): jij drukte op stop; deze mails heeft Melo niet meer aangeraakt.
  var gestopt: [MailDoel] = []
}

/// E3 (17 nov 2026, "stop stopt binnen 1 s, ook midden in 20 mails"): de stopknop annuleert de taak; deze vlag gaat dan aan en
/// elke mail kijkt ernaar voordat hij begint. Een mail die al onderweg is maakt Melo af (en kijkt hem na): half verplaatst
/// bestaat niet.
final class StopVlag: @unchecked Sendable {
  private let slot = NSLock()
  private var _aan = false
  var aan: Bool { slot.withLock { _aan } }
  func zet() { slot.withLock { _aan = true } }
}

/// Een IMAP-sessie, of een nagebootste in de toets.
protocol IMAPCommando: AnyObject { @discardableResult func commando(_ c: String) async throws -> [IMAP.Antwoord] }
extension IMAPSessie: IMAPCommando {}

enum MailActies {
  // MARK: herkennen (alleen jouw vraag)

  enum Keuze: Equatable, Sendable { case nietBelangrijk, alles, dieMail, onduidelijk }
  struct Opdracht: Equatable, Sendable {
    var actie: MailActie
    var keuze: Keuze
    var van: String? = nil
    var periode: DateInterval? = nil
  }

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  private static func groep(_ r: NSRegularExpression, _ t: String) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: 1), in: t) else { return nil }
    return String(t[g])
  }

  private static let overMail = rx(#"\b(mail|mails|mailtje|mailtjes|e-?mails?|inbox|postvak|outlook|gmail|icloud|nieuw?s?brie(f|fje|ven)|newsletters?|reclame|reclamemail\w*|spam|ads|werbung|nachrichten|posteingang)\b"#)
  private static let uitleg = rx(#"^\s*(hoe|how|waarom|why|wat is|what is|wie|kan (outlook|gmail|icloud)|wie kann|warum)\b|\b(hoe kan ik|how do i|how can i|wie kann ich)\b"#)
  private static let terugRx = rx(#"\b(terug (naar|in) (de |het |mijn |my )?(inbox|postvak)|back (to|into) (the |my )?inbox|zurück in den posteingang|geen spam|not spam|kein spam|uit (de )?(spam|ongewenst\w*)|out of (the )?(spam|junk))\b"#)
  private static let spamRx = rx(#"\b((naar|in|als|bij) (de |het |mijn |m'n |mn |me )?(spam|ongewenst\w*|junk)\w*|(as|to|into|in) (the |my )?(spam|junk)|als spam|in den spam|spam (zetten|verplaatsen|markeren)|markeer\w* als spam|mark as spam|als spam markieren)\b"#)
  private static let archiefRx = rx(#"\b(archiveer\w*|archiveren|(naar|in) (het |mijn |m'n |mn )?archief|archive|archivier\w*|ins archiv)\b"#)
  private static let prullenbakRx = rx(#"\b(gooi\b.{0,40}\bweg|weggooien|prullenbak|verwijder\w*|delete|trash|in the bin|papierkorb|lösch\w*|wegdoen)\b"#)
  private static let ongelezenRx = rx(#"\b(ongelezen|unread|ungelesen)\b"#)
  private static let gelezenRx = rx(#"\b(markeer|zet|mark|markier\w*)\b.{0,50}\b(on)?(gelezen|read|gelesen)\b|\b(un)(read)\b.{0,5}$"#)
  private static let vlagRx = rx(#"\b(vlag|vlaggen|vlagje|flag|flaggen|markier\w* .{0,30}wichtig|ster(retje)?)\b"#)
  private static let geenVlagRx = rx(#"\b(vlag weg|vlaggen weg|zonder vlag|unflag|remove the flag|haal .{0,30}vlag\w* (weg|eraf))\b"#)
  /// Wat er bij "niet belangrijk" hoort.
  private static let nietBelangrijkRx = rx(#"\b(niet belangrijk|onbelangrijk\w*|niet zo belangrijk|niet nodig|not important|unimportant|nicht wichtig|unwichtig\w*|nieuw?s?brie(f|fje|ven)|newsletters?|reclame\w*|ads|werbung|spam|junk|rommel|troep)\b"#)
  private static let allesRx = rx(#"\b(alle|alles|all|everything|allemaal|sämtliche)\b"#)
  private static let dieMailRx = rx(#"\b(die|deze|dat|de laatste|laatste|nieuwste|this|that|the last|latest|diese|letzte) (mail|mailtje|e-?mail|bericht|message|nachricht)\b"#)
  private static let vanRx = rx(#"\b(?:van|from|von)\s+(?:(?:de|het|the|der|die|dem)\s+)?([\p{L}0-9][\p{L}0-9'&.-]*(?:\s+(?-i:\p{Lu})[\p{L}'-]+)?)"#)
  private static let geenAfzender: Set<String> = ["mij", "me", "mijn", "my", "mir", "vandaag", "gisteren", "today", "yesterday", "heute", "gestern", "vorige", "afgelopen", "last", "this", "deze",
    "letzte", "een", "a", "an", "twee", "two", "drie", "three", "oktober", "november", "december", "januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus",
    "september", "october", "january", "february", "march", "may", "june", "july", "august", "outlook", "gmail", "icloud", "inbox", "spam", "ongewenst", "junk", "melo",
    "mail", "mails", "e-mail", "email", "emails", "e-mails", "mailtje", "inbox"]

  /// De opdracht in jouw vraag, of nil (geen mailactie, of een uitlegvraag als "hoe zet ik mails naar spam?").
  /// Een vraag naar wat er in een map staat ("Hoeveel mails staan in spam?", "Wat staat er in Ongewenst?"), zonder een werkwoord
  /// dat iets verplaatst: geen actie (15 nov, basisrun: "Hoeveel mails staan in spam?" werd "naar Ongewenst").
  private static let standRx = rx(#"^\s*(hoeveel|how many|wie ?viele|wat staat|wat zit|what'?s in|what is in|what are|welke mails|which emails|zijn er|is er|staan er|zitten er|are there|is there|gibt es|was ist im|was liegt)\b|\b(staan|staat|zitten|zit|liggen|are|is|sind|liegen)\s+(er\s+)?(nu\s+)?(in|im)\s+(de\s+|het\s+|mijn\s+|my\s+|the\s+|meinem\s+)?(spam\w*|ongewenst\w*|junk\w*|inbox|archief|archive)\b"#)
  private static let verplaatsRx = rx(#"\b(zet\w*|verplaats\w*|verschuif\w*|gooi\w*|stop\w*|leg\w*|move|put|mark|markeer\w*|archiveer\w*|archive|verschieb\w*|lege?)\b"#)

  /// De knop op het startscherm (23 nov): nieuwsbrieven en reclame van de laatste 30 dagen naar Archief, na jouw Ja op de kaart.
  static var ruimOpTitel: String { L("Ruim mijn mail op", "Clean up my mail", "Räum meine Mails auf") }
  private static let ruimOpTitels: Set<String> = Set(MeloTaal.allCases.map { l in MeloTaal.$vraag.withValue(l) { ruimOpTitel } })
  private static let ruimOpRx = rx(#"^\s*(ruim (mijn|m'n|mn|me|de) (e-?mails?|mails?|mailbox|inbox|postvak) op|(clean|tidy) (up )?my (mail|emails?|e-mails?|inbox)( up)?|räum (meine|mein|meinen) (mails?|e-mails?|posteingang|postfach) auf)\s*[.!]?\s*$"#)

  static func herken(_ t: String, nu: Date = Date()) -> Opdracht? {
    if treft(ruimOpRx, t) || ruimOpTitels.contains(t.trimmingCharacters(in: .whitespacesAndNewlines)) { return Opdracht(actie: .archiveer, keuze: .nietBelangrijk) }
    guard treft(overMail, t), !treft(uitleg, t), t.count < 300 else { return nil }
    if treft(standRx, t) && !treft(verplaatsRx, t) { return nil }
    let actie: MailActie
    if treft(terugRx, t) { actie = .terugNaarInbox }
    else if treft(spamRx, t) { actie = .naarOngewenst }
    else if treft(archiefRx, t) { actie = .archiveer }
    else if treft(prullenbakRx, t) { actie = .prullenbak }
    else if treft(geenVlagRx, t) { actie = .geenVlag }
    else if treft(gelezenRx, t) { actie = treft(ongelezenRx, t) && !treft(rx(#"\bals gelezen\b|\bas read\b|\bals gelesen\b"#), t) ? .ongelezen : .gelezen }
    else if treft(vlagRx, t) && treft(rx(#"\b(zet|geef|plaats|markeer|flag|mark|add|put|setz\w*|markier\w*)\b"#), t) { actie = .vlag }
    else { return nil }
    var o = Opdracht(actie: actie, keuze: .onduidelijk)
    o.periode = MailPeriode.uit(t, nu: nu)
    // De eerste "van …" die een afzender is ("haal de vlag weg van de mail van Priya": Priya, niet "mail").
    for m in vanRx.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let g = Range(m.range(at: 1), in: t) else { continue }
      let n = String(t[g])
      guard let eerste = n.split(separator: " ").first.map({ $0.lowercased() }), !geenAfzender.contains(eerste), MailPeriode.uit("van " + n, nu: nu) == nil else { continue }
      o.van = n.trimmingCharacters(in: CharacterSet(charactersIn: ".?!,"))
      break
    }
    // Wat er gekozen wordt: "die niet belangrijk zijn", nieuwsbrieven, reclame; "die mail"; alles; of van iemand / een tijdvak.
    let woorden = t.replacingOccurrences(of: #"(?i)\b(naar|in|als|to|into|as|in den) (de |het |the |mijn |m'n |mn |me |my )?(spam\w*|ongewenst\w*|junk)\b"#, with: "", options: .regularExpression)
    if treft(nietBelangrijkRx, woorden) { o.keuze = .nietBelangrijk }
    else if treft(dieMailRx, t) { o.keuze = .dieMail }
    else if treft(allesRx, t) || o.van != nil || o.periode != nil { o.keuze = .alles }
    else if actie == .naarOngewenst || actie == .archiveer { o.keuze = .nietBelangrijk }
    else if actie == .gelezen { o.keuze = .alles }
    // Terug uit Ongewenst: daar kiest Melo uit de spammap zelf, "spam" zegt dan niets over welke.
    if actie == .terugNaarInbox && o.keuze == .nietBelangrijk { o.keuze = .alles }
    return o
  }

  /// "Welke mails?" als Melo niet weet welke (zonder model).
  static var welke: String {
    L("Welke mails? Zeg bijvoorbeeld \"van Zalando\", \"van vorige week\" of \"die niet belangrijk zijn\".",
      "Which emails? Say for example \"from Zalando\", \"from last week\" or \"the ones that aren't important\".",
      "Welche E-Mails? Sag zum Beispiel \"von Zalando\", \"von letzter Woche\" oder \"die nicht wichtig sind\".")
  }

  /// Welke mails Melo ophaalt om uit te kiezen: van iemand, uit een tijdvak, of de nieuwste 50 in de inbox.
  /// Wat Melo ophaalt voor een actie: uit de Inbox (nooit Ongewenst, Archief of Verzonden), en bij "niet belangrijk" zonder
  /// tijdvak de laatste 30 dagen (15 nov).
  static func vraag(voor o: Opdracht, nu: Date = Date()) -> Outlook.MailVraag {
    var p = o.periode
    if p == nil, o.keuze == .nietBelangrijk { p = standaardPeriode(nu: nu) }
    var v = Outlook.MailVraag(van: o.van, aantal: o.keuze == .dieMail ? 1 : 50, periode: p)
    v.alleenInbox = true
    if o.actie == .gelezen && o.keuze != .dieMail { v.ongelezen = true }
    return v
  }
  /// Niets gevonden (code, geen model). Bij "niet belangrijk" zonder tijdvak noemt hij de 30 dagen.
  static func geenZin(_ o: Opdracht) -> String {
    if o.keuze == .nietBelangrijk, o.periode == nil, o.actie != .terugNaarInbox {
      return L("In je Inbox van de laatste 30 dagen vond ik geen nieuwsbrieven of reclame. Er is niets veranderd.",
               "I didn't find any newsletters or promotions in your Inbox from the last 30 days. Nothing changed.",
               "In deinem Posteingang der letzten 30 Tage habe ich keine Newsletter oder Werbung gefunden. Nichts wurde geändert.")
    }
    return L("Ik vond geen mails die daarbij passen. Er is niets veranderd.", "I didn't find any emails that match. Nothing changed.", "Ich habe keine passenden E-Mails gefunden. Nichts wurde geändert.")
  }
  static func standaardPeriode(nu: Date) -> DateInterval { DateInterval(start: nu.addingTimeInterval(-30 * 86400), end: nu) }

  static let hooguit = 25

  /// Welke mails de actie raakt (code, geen model): hooguit 25. "Niet belangrijk" = nieuwsbrief, reclame of verdacht; nooit
  /// een vraag of iets belangrijks. Wat al zo is, valt af (gelezen bij gelezen, al in Ongewenst).
  /// `eigenGesprekken`: gesprekken waarin jij zelf iets stuurde (15 nov): die zijn nooit "niet belangrijk".
  /// `geschrevenAan`: adressen waar jij zelf naar mailde (Verzonden items): hun mail is nooit "niet belangrijk".
  static func kandidaten(_ mails: [Outlook.Mail], opdracht o: Opdracht, eigenGesprekken: Set<String> = [], geschrevenAan: Set<String> = [], nu: Date = Date()) -> [Outlook.Mail] {
    var uit = mails.filter { m in
      switch o.actie {
      case .gelezen: if m.gelezen { return false }
      case .ongelezen: if !m.gelezen { return false }
      case .vlag: if m.belangrijk { return false }
      case .naarOngewenst: if m.ongewenst { return false }
      default: break
      }
      if let van = o.van, !(m.van.localizedCaseInsensitiveContains(van) || m.adres.localizedCaseInsensitiveContains(van)) { return false }
      if let p = o.periode ?? (o.keuze == .nietBelangrijk && o.actie != .terugNaarInbox ? standaardPeriode(nu: nu) : nil), !p.contains(m.datum) { return false }
      if o.keuze == .nietBelangrijk {
        if !m.adres.isEmpty, geschrevenAan.contains(m.adres.lowercased()) { return false }
        // Een gesprek (zaaknummer, Re:, een thread waarin jij schreef) is nooit een nieuwsbrief (15 nov, LinkedIn Customer Support).
        if MailRegels.gesprekOnderwerp(m.onderwerp) || (!m.gesprek.isEmpty && eigenGesprekken.contains(m.gesprek)) { return false }
        // Kan weg (nieuwsbrief, reclame, afgehandeld) of verdacht; nooit een vraag, iets belangrijks of gewone mail van een mens.
        return [.nieuwsbrief, .reclame, .afgehandeld, .verdacht].contains(m.label) && !m.belangrijk
      }
      return true
    }
    if o.keuze == .dieMail { uit = Array(uit.sorted { $0.datum > $1.datum }.prefix(1)) }
    return Array(uit.prefix(hooguit))
  }

  /// De rijen op de kaart.
  static func doelen(_ mails: [Outlook.Mail], bron: MailBron) -> [MailDoel] {
    mails.map { m in
      // Uit Ongewenst (terugzetten): de map heet per server anders; "\\Junk" zoekt hem op bij het uitvoeren.
      MailDoel(bron: bron, id: m.id, mid: bron == .icloud ? m.gesprek : "", map: m.ongewenst ? "\\Junk" : "INBOX",
               titel: m.van + " · " + dag(m.datum),
               regel: m.label == .verdacht ? L("lijkt phishing", "looks like phishing", "sieht nach Phishing aus") + " · " + Tekst.kort(m.onderwerp, 60) : Tekst.kort(m.onderwerp, 80),
               afzender: m.van)
    }
  }

  /// De id van een rij op de kaart (meer mailboxen kunnen dezelfde id hebben).
  static func sleutel(_ d: MailDoel) -> String { d.bron.rawValue + ":" + d.id }
  /// Na Doe het: alleen wat jij aangevinkt liet staat aan (15 nov: "16 e-mails" na één vinkje weg, en ook maar 16 gedaan).
  static func gekozen(_ doelen: [MailDoel], aan: Set<String>) -> [MailDoel] {
    doelen.map { d in var d = d; d.aan = aan.contains(sleutel(d)); return d }
  }

  /// "12 okt" (zoals op de kaart van het ontwerp).
  static func dag(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.timeZone = MailPeriode.kal.timeZone; f.setLocalizedDateFormatFromTemplate("d MMM")
    return f.string(from: d).replacingOccurrences(of: ".", with: "")
  }

  /// "Outlook · robin@… · terug te zetten" (de regel onder de kop).
  static func onderkop(_ bron: MailBron, adres: String, actie: MailActie) -> String {
    ([bron.naam, adres].filter { !$0.isEmpty } + (actie.terugKnop.isEmpty ? [] : [L("terug te zetten", "can be undone", "rückgängig zu machen")])).joined(separator: " · ")
  }

  // MARK: uitvoeren

  /// Graph: methode, pad (na /v1.0), body. De toets zet hier een nagebootste Graph.
  nonisolated(unsafe) static var graph: (_ methode: String, _ pad: String, _ body: [String: Any]?) async throws -> [String: Any] = { methode, pad, body in
    let t = try await Microsoft.toegang()
    let data = try body.map { try JSONSerialization.data(withJSONObject: $0) }
    return try await OAuth.haal(Microsoft.graph + pad, t, body: data, methode: methode) as? [String: Any] ?? [:]
  }
  /// IMAP: het werk in één sessie. De toets zet hier een nagebootste server.
  nonisolated(unsafe) static var imap: (_ werk: @escaping @Sendable (IMAPCommando) async throws -> [MailDoel?]) async throws -> [MailDoel?] = { werk in
    try await ICloudMail.sessie { s in try await werk(s) }
  }

  /// Wat Graph krijgt (los te toetsen).
  static func graphVerzoek(_ a: MailActie, id: String) -> (methode: String, pad: String, body: [String: Any]) {
    let pad = "/me/messages/\(OutlookPad.id(id))"
    switch a {
    case .gelezen: return ("PATCH", pad, ["isRead": true])
    case .ongelezen: return ("PATCH", pad, ["isRead": false])
    case .vlag: return ("PATCH", pad, ["flag": ["flagStatus": "flagged"]])
    case .geenVlag: return ("PATCH", pad, ["flag": ["flagStatus": "notFlagged"]])
    default: return ("POST", pad + "/move", ["destinationId": a.graphMap ?? "inbox"])
    }
  }

  /// Eén mail bij Outlook, en nakijken: staat hij echt in de doelmap, of is hij echt (on)gelezen of gevlagd? Nil = niet zo.
  static func outlook(_ a: MailActie, _ d: MailDoel) async -> MailDoel? {
    let v = graphVerzoek(a, id: d.id)
    guard let r = try? await graph(v.methode, v.pad, v.body) else { return nil }
    var nieuw = d
    if a.verplaatst {
      guard let id = r["id"] as? String, !id.isEmpty else { return nil }
      nieuw.id = id
      guard let m = try? await graph("GET", "/me/messages/\(OutlookPad.id(id))?$select=id,parentFolderId", nil),
            let map = try? await graph("GET", "/me/mailFolders/\(a.graphMap ?? "inbox")?$select=id", nil),
            let waar = m["parentFolderId"] as? String, waar == map["id"] as? String else { return nil }
      nieuw.map = a.graphMap ?? "inbox"
      return nieuw
    }
    guard let m = try? await graph("GET", "/me/messages/\(OutlookPad.id(d.id))?$select=id,isRead,flag", nil) else { return nil }
    let gelezen = m["isRead"] as? Bool, vlag = (m["flag"] as? [String: Any])?["flagStatus"] as? String
    switch a {
    case .gelezen: return gelezen == true ? nieuw : nil
    case .ongelezen: return gelezen == false ? nieuw : nil
    case .vlag: return vlag == "flagged" ? nieuw : nil
    case .geenVlag: return vlag != "flagged" ? nieuw : nil
    default: return nil
    }
  }

  /// Eén mail bij IMAP (iCloud Mail), met nakijken. `lijst`: het LIST-antwoord (de mappen van de server).
  static func icloud(_ a: MailActie, _ d: MailDoel, sessie s: IMAPCommando, lijst: [IMAP.Antwoord]) async -> MailDoel? {
    guard let uid = Int(d.id) else { return nil }
    let hier = d.map.hasPrefix("\\") ? (IMAP.speciaal(d.map, in: lijst) ?? "Junk") : d.map
    var d = d; d.map = hier
    do {
      _ = try await s.commando("SELECT " + IMAP.citaat(hier))
      if let doel = a.imapMap {
        let naar = a == .terugNaarInbox ? "INBOX" : (IMAP.speciaal(doel.vlag, in: lijst) ?? doel.naam)
        guard naar != d.map, !d.mid.isEmpty else { return nil }
        do { try await s.commando("UID MOVE \(uid) \(IMAP.citaat(naar))") }
        catch {
          // Zonder MOVE (RFC 6851): kopiëren, dan alleen deze UID wissen in de oude map. Nooit een gewone EXPUNGE.
          try await s.commando("UID COPY \(uid) \(IMAP.citaat(naar))")
          try await s.commando("UID STORE \(uid) +FLAGS.SILENT (\\Deleted)")
          try await s.commando("UID EXPUNGE \(uid)")
        }
        _ = try await s.commando("EXAMINE " + IMAP.citaat(naar))
        guard let nieuweUID = IMAP.zoekUitslag(try await s.commando("UID SEARCH HEADER Message-ID \(IMAP.citaat(IMAP.ascii(d.mid)))")).last else { return nil }
        var nieuw = d; nieuw.id = String(nieuweUID); nieuw.map = naar
        return nieuw
      }
      let (teken, vlag): (String, String) = switch a {
      case .gelezen: ("+", "\\Seen")
      case .ongelezen: ("-", "\\Seen")
      case .vlag: ("+", "\\Flagged")
      default: ("-", "\\Flagged")
      }
      try await s.commando("UID STORE \(uid) \(teken)FLAGS.SILENT (\(vlag))")
      guard let b = IMAP.berichten(try await s.commando("UID FETCH \(uid) (UID FLAGS)")).first(where: { $0.uid == uid }) else { return nil }
      return b.vlaggen.contains(vlag) == (teken == "+") ? d : nil
    } catch { return nil }
  }

  /// Wat de poort (Gedeeld/Poort.swift) moet weten: prullenbak = verwijderen, (on)gelezen en vlag = wijzigen, de rest
  /// verplaatsen; de doelen zijn de aangevinkte rijen (MailActies.sleutel, dezelfde id's als op de kaart).
  static func handeling(_ a: MailActie, _ doelen: [MailDoel]) -> Handeling {
    let soort: Handeling.Soort = a == .prullenbak ? .verwijderen : a.verplaatst ? .verplaatsen : .wijzigen
    // Vingerafdruk: de precieze actie (een kaart voor "naar Archief" geldt nooit voor "naar de Prullenbak"). Het account zit in
    // elke rij ("outlook:…", "icloud:…"): een kaart over twee mailboxen wordt per mailbox uitgevoerd.
    return Handeling(soort: soort, dienst: "mail", doelen: doelen.filter(\.aan).map(sleutel), actie: a.rawValue)
  }

  /// De actie, met een stopvlag die de toets zelf zet (E3). Hier zit de poort; de gewone ingang (zonder stopvlag) staat hieronder.
  static func voerUit(_ a: MailActie, _ doelen: [MailDoel], toestemming: Toestemming?, stop: StopVlag, voortgang: (@Sendable (Int, Int) -> Void)? = nil) async -> MailUitslag {
    var u = MailUitslag(actie: a)
    // De poort, vlak voor het echte verzoek: jouw regels, jouw tik, en in een proef (-droog, -opruimen, een toets) nep:
    // dan telt alles wat aan stond als gelukt, alleen in het geheugen.
    switch Poort.mag(handeling(a, doelen), toestemming) {
    case .nee(let z): u.geweigerd = z; u.mislukt = doelen.filter(\.aan); return u
    case .nep: u.gelukt = doelen.filter(\.aan); print("[Poort] mail \(a) niet uitgevoerd, proef (\(u.gelukt.count))"); return u
    case .ja: break
    }
    // Per mailbox, in vaste volgorde (Outlook, Gmail, iCloud Mail).
    // Meer dan `grens` mails (E4): per afzender in stukken van hooguit `stuk`, en na elk stuk de stand.
    let alle = doelen.filter(\.aan)
    for deel in stukken(alle) {
      if stop.aan { u.gestopt += deel; continue }
      for bron in MailBron.allCases {
        let aan = deel.filter { $0.bron == bron }
        guard !aan.isEmpty else { continue }
        switch bron {
        case .gmail:
          u.geweigerd = gmailNiet
          u.mislukt += aan
        case .outlook:
          for d in aan {
            if stop.aan { u.gestopt.append(d); continue }
            if let n = await outlook(a, d) { u.gelukt.append(n) } else { u.mislukt.append(d) }
          }
        case .icloud:
          if stop.aan { u.gestopt += aan; continue }
          let uit = (try? await imap { s in
            let lijst = try await s.commando("LIST \"\" \"*\"")
            var r: [MailDoel?] = []
            for d in aan { if stop.aan { break }; r.append(await icloud(a, d, sessie: s, lijst: lijst)) }
            return r
          }) ?? Array(repeating: nil, count: aan.count)
          // Wat na de stop niet meer aan de beurt kwam: gestopt, niet mislukt.
          for (k, d) in aan.enumerated() {
            if k >= uit.count { u.gestopt.append(d) } else if let n = uit[k] { u.gelukt.append(n) } else { u.mislukt.append(d) }
          }
        }
      }
      if alle.count > grens { voortgang?(u.gelukt.count + u.mislukt.count, alle.count) }
    }
    // Gmail weigerde, maar een andere mailbox lukte: dan de gewone zin, met Gmail bij wat niet lukte.
    if u.geweigerd != nil, !u.gelukt.isEmpty { u.geweigerd = nil }
    return u
  }

  /// De actie op de aangevinkte mails van één mailbox. Gmail kan het nog niet (alleen lezen).
  /// `toestemming`: jouw tik op de kaart (Goedkeuring, Zet terug). Zonder tik gebeurt er niets.
  /// `voortgang`: na elk stuk (E4) hoeveel er klaar is en van hoeveel; alleen bij meer dan `grens` mails.
  static func voerUit(_ a: MailActie, _ doelen: [MailDoel], toestemming: Toestemming?, voortgang: (@Sendable (Int, Int) -> Void)? = nil) async -> MailUitslag {
    // E3: de stopknop annuleert deze taak; de vlag vertelt het aan elke mail. Het werk zelf loopt in een eigen taak, zodat een
    // mail die onderweg is niet halverwege afbreekt (dan zou Melo niet weten of hij verplaatst is).
    let stop = StopVlag()
    return await withTaskCancellationHandler {
      await Task { await voerUit(a, doelen, toestemming: toestemming, stop: stop, voortgang: voortgang) }.value
    } onCancel: { stop.zet() }
  }

  // MARK: veel mails (E4, 17 nov 2026: "meer dan 10 items: eerst een voorbeeld, dan per groep")

  /// Vanaf hier: een voorbeeld per afzender op de kaart, en uitvoeren in stukken.
  static let grens = 10
  /// Hooguit zoveel mails per stuk; na elk stuk zegt Melo hoe ver hij is.
  static let stuk = 10
  /// De afzender van een rij: het deel vóór " · " in de titel ("LinkedIn · 12 okt").
  static func afzender(_ d: MailDoel) -> String { d.titel.components(separatedBy: " · ").first ?? d.titel }
  /// Per afzender, grootste groep eerst (gelijk: de volgorde van de lijst).
  static func groepen(_ doelen: [MailDoel]) -> [(naam: String, doelen: [MailDoel])] {
    var uit: [(naam: String, doelen: [MailDoel])] = [], plek: [String: Int] = [:]
    for d in doelen {
      let n = afzender(d)
      if let p = plek[n] { uit[p].doelen.append(d) } else { plek[n] = uit.count; uit.append((n, [d])) }
    }
    return uit.enumerated().sorted { $0.element.doelen.count > $1.element.doelen.count || ($0.element.doelen.count == $1.element.doelen.count && $0.offset < $1.offset) }.map(\.element)
  }
  /// De volgorde om uit te voeren: per afzender, in stukken van hooguit `stuk` (een grote afzender over meer stukken).
  static func stukken(_ doelen: [MailDoel]) -> [[MailDoel]] {
    guard doelen.count > grens else { return doelen.isEmpty ? [] : [doelen] }
    var uit: [[MailDoel]] = [], nu: [MailDoel] = []
    for g in groepen(doelen) {
      for d in g.doelen {
        nu.append(d)
        if nu.count == stuk { uit.append(nu); nu = [] }
      }
    }
    if !nu.isEmpty { uit.append(nu) }
    return uit
  }
  /// Het voorbeeld boven de lijst bij meer dan `grens` mails, of nil: "25 mails van 6 afzenders: LinkedIn 8, Zalando 5, Bol 4
  /// en 3 andere. Melo doet ze per afzender, 10 tegelijk; stoppen kan altijd."
  static func voorbeeld(_ doelen: [MailDoel]) -> String? {
    guard doelen.count > grens else { return nil }
    let g = groepen(doelen)
    let top = g.prefix(3).map { "\($0.naam) \($0.doelen.count)" }.joined(separator: ", ")
    let rest = g.count - min(3, g.count)
    let n = doelen.count
    return L("\(n) mails van \(g.count) afzenders: \(top)\(rest > 0 ? " en \(rest) andere" : ""). Melo doet ze per afzender, \(stuk) tegelijk; stoppen kan altijd.",
             "\(n) emails from \(g.count) senders: \(top)\(rest > 0 ? " and \(rest) more" : ""). Melo does them per sender, \(stuk) at a time; you can stop anytime.",
             "\(n) E-Mails von \(g.count) Absendern: \(top)\(rest > 0 ? " und \(rest) weitere" : ""). Melo erledigt sie pro Absender, \(stuk) auf einmal; stoppen geht immer.")
  }
  /// "10 van 25 klaar" (onder het antwoord terwijl Melo bezig is).
  static func bezig(_ klaar: Int, van n: Int) -> String {
    L("\(klaar) van \(n) klaar. Stoppen kan.", "\(klaar) of \(n) done. You can stop.", "\(klaar) von \(n) erledigt. Stoppen geht.")
  }

  static var gmailNiet: String {
    L("Gmail kan dit nog niet: Melo mag je Gmail alleen lezen. Ordenen in Gmail komt later.",
      "Gmail can't do this yet: Melo may only read your Gmail. Organizing Gmail comes later.",
      "Gmail kann das noch nicht: Melo darf dein Gmail nur lesen. Ordnen in Gmail kommt später.")
  }

  /// De zin na het nakijken (code, geen model).
  static func zin(_ u: MailUitslag) -> String {
    if let g = u.geweigerd { return g }
    let n = u.gelukt.count, f = u.mislukt.count
    // Gestopt (E3): hoeveel er klaar is, en dat de rest niet is aangeraakt.
    if !u.gestopt.isEmpty {
      let g = u.gestopt.count, totaal = n + f + g
      var z = L("Gestopt na \(n) van \(totaal).", "Stopped after \(n) of \(totaal).", "Gestoppt nach \(n) von \(totaal).")
      if n > 0 { z += " " + u.actie.gedaan(n) + "." }
      z += g == 1 ? L(" 1 mail heb ik niet aangeraakt.", " I didn't touch 1 email.", " 1 E-Mail habe ich nicht angefasst.")
                  : L(" \(g) mails heb ik niet aangeraakt.", " I didn't touch \(g) emails.", " \(g) E-Mails habe ich nicht angefasst.")
      if f > 0 { z += L(" \(f) lukte niet.", " \(f) didn't work.", " \(f) hat nicht geklappt.") }
      return z
    }
    if n == 0 {
      return L("Dat lukte niet: ik kon niet nagaan dat de mails zijn verplaatst. Kijk even in je mail; ik heb niets anders gedaan.",
               "That didn't work: I couldn't confirm the emails were changed. Please check your mail; I did nothing else.",
               "Das hat nicht geklappt: Ich konnte nicht bestätigen, dass die E-Mails geändert wurden. Schau kurz in deine Mail; sonst habe ich nichts gemacht.")
    }
    var z = u.actie.gedaan(n) + "."
    if f > 0 {
      z += L(" \(f) lukte niet: \(u.mislukt.prefix(3).map(\.titel).joined(separator: ", ")).", " \(f) didn't work: \(u.mislukt.prefix(3).map(\.titel).joined(separator: ", ")).", " \(f) hat nicht geklappt: \(u.mislukt.prefix(3).map(\.titel).joined(separator: ", ")).")
    }
    return z
  }
  /// Het antwoord onder de bon: alles gelukt en nagekeken, dan een gewone zin; anders de precieze zin (wat lukte, wat niet).
  static func antwoord(_ u: MailUitslag, van: String?) -> String {
    guard u.geweigerd == nil, u.gestopt.isEmpty, u.mislukt.isEmpty, !u.gelukt.isEmpty, let z = u.actie.gewoon(van: van) else { return zin(u) }
    return z
  }
  /// De regel onder de bon: waar Melo het nakeek ("Gecontroleerd in Outlook").
  static func nagekeken(_ u: MailUitslag) -> String {
    gecontroleerd(MailBron.allCases.filter { b in u.gelukt.contains { $0.bron == b } }.map(\.naam).joined(separator: ", "))
  }
  static func gecontroleerd(_ waar: String) -> String { L("Gecontroleerd in \(waar)", "Checked in \(waar)", "Geprüft in \(waar)") }
}

/// De kaart na een actie (App/MailActieKaart.swift): wat er gebeurde en één knop om precies die mails terug te zetten.
struct MailActieKaartGegevens: Equatable, Sendable {
  var actie: MailActie
  var titel: String
  var regel: String
  var doelen: [MailDoel]
  /// De taal van de vraag (15 nov): de knop "Zet terug" in dezelfde taal als de kop. Nil: die van de app.
  var taal: MeloTaal? = MeloTaal.vraag
  var terugKnop: String { MeloTaal.$vraag.withValue(taal) { actie.terugKnop } }
}

// MARK: - de weg van een mailvraag (15 nov)

/// Welke weg een vraag over je eigen mail gaat. 15 nov, TestFlight: "Wat is er belangrijk in mijn mail van vorige week?" ging
/// eerst langs de takenmotor en daarna naar het model, dat op internet zocht ("Gezocht: mail van vorige week") en zei "Daar kan
/// ik nu niet goed op antwoorden". Een mailvraag gaat nooit naar het model of naar internet: ordenen (MailActies), lezen en een
/// overzicht doet de code (Connectors.vastMetKaarten); is er geen mailbox voor de vraag, dan een vaste zin.
enum MailRoute {
  enum Keuze: Equatable {
    /// Mail ordenen (naar spam, archief): App/MailOrdenen.swift.
    case ordenen
    /// Lezen, een lijst of een overzicht; de vraag die naar Koppelingen.vastMetKaarten gaat (bij een vervolg samengevoegd).
    case lezen(String)
    /// Geen mailbox voor deze vraag: deze zin, zonder model.
    case nietVerbonden(String)
  }

  /// Een kort vervolg op een mailvraag zonder het woord mail: "Heb ik iets gemist?", "En wat is belangrijk?", "Nog meer?".
  private static let vervolgRx = Herken.rx(#"\b(gemist|mis ik|belangrijk\w*|dringend|urgent\w*|nog (iets|meer|wat)|verder nog|iets anders|de rest|opvolgen|reageren|antwoorden|missed|miss anything|important|anything else|the rest|verpasst|wichtig\w*|sonst noch|dringend)\b"#)
  private static let tijdvakVervolgRx = Herken.rx(#"^\s*(en|and|und|ook|also|what about|en hoe zit het met)\b"#)
  /// Vervolg dat zelf iets anders vraagt (schrijven, een andere app): geen mailvervolg.
  private static let andersRx = Herken.rx(#"\b(agenda|afspraak|afspraken|calendar|termin|weer|weather|wetter|nieuws|news|trein|train|zug|whatsapp|bestand\w*|file|files|taak|taken|task|tasks|herinner\w*|remind\w*)\b"#)

  /// De vraag samen met de mailvraag ervoor, of nil als het geen vervolg is.
  static func vervolg(_ t: String, op vorige: String?, nu: Date = Date()) -> String? {
    guard let vorige, Outlook.herken(vorige, nu: nu) != nil else { return nil }
    let kort = t.trimmingCharacters(in: .whitespacesAndNewlines)
    // Ook een ander tijdvak ("en die van gisteren?", "and from last week?", 16 nov): begint met en/and/und/ook en noemt een tijd.
    let anderTijdvak = Herken.treft(tijdvakVervolgRx, kort) && MailPeriode.uit(kort, nu: nu) != nil
    guard !kort.isEmpty, kort.count < 80, Outlook.herken(kort, nu: nu) == nil, Herken.treft(vervolgRx, kort) || anderTijdvak, !Herken.treft(andersRx, kort) else { return nil }
    let samen = vorige.trimmingCharacters(in: .whitespacesAndNewlines) + "\n" + kort
    return Outlook.herken(samen, nu: nu) != nil ? samen : nil
  }

  /// De weg voor deze vraag, of nil als het geen vraag over je mail is. `vorige`: je vorige vraag, als Melo daar net op antwoordde.
  static func kies(_ t: String, vorige: String?, nu: Date = Date()) -> Keuze? {
    if MailActies.herken(t, nu: nu) != nil { return MailBron.ergensAan ? .ordenen : .nietVerbonden(nietVerbondenZin(t)) }
    guard let vraag = Outlook.herken(t, nu: nu) != nil ? t : vervolg(t, op: vorige, nu: nu) else { return nil }
    return MailBron.voor(vraag).isEmpty ? .nietVerbonden(nietVerbondenZin(vraag)) : .lezen(vraag)
  }

  /// Geen mailbox voor deze vraag. Noem je er een die niet verbonden is ("in mijn Gmail"), dan die; anders alle drie (zonder
  /// Gmail zolang Google Melo niet heeft goedgekeurd).
  static func nietVerbondenZin(_ vraag: String) -> String {
    if let b = MailBron.allCases.first(where: { $0.genoemd(in: vraag) && !$0.dienst.aan }) {
      return L("\(b.naam) is nog niet verbonden in Melo. Koppel \(b.naam) bij Koppelingen; Melo leest je mail dan rechtstreeks, er gaat niets naar Kamelo.",
               "\(b.naam) isn’t connected in Melo yet. Connect \(b.naam) in Connections; Melo then reads your email directly, nothing goes to Kamelo.",
               "\(b.naam) ist in Melo noch nicht verbunden. Verbinde \(b.naam) unter Verbindungen; Melo liest deine E-Mails dann direkt, nichts geht an Kamelo.")
    }
    // 3 dec: Gmail kan altijd (IMAP met een app-wachtwoord), niet meer pas na goedkeuring van Google.
    let namen = L("Outlook, Gmail of iCloud Mail", "Outlook, Gmail or iCloud Mail", "Outlook, Gmail oder iCloud Mail")
    return L("Je mail is nog niet verbonden in Melo. Koppel \(namen) bij Koppelingen.",
             "Your email isn’t connected in Melo yet. Connect \(namen) in Connections.",
             "Deine E-Mail ist in Melo noch nicht verbunden. Verbinde \(namen) unter Verbindungen.")
  }

  /// Lukte het lezen niet binnen de tijd: eerlijk, en nooit via het model.
  static var teTraag: String {
    L("Je mail ophalen duurde te lang. Probeer het zo nog eens.", "Fetching your email took too long. Try again in a moment.", "Deine E-Mails abzurufen hat zu lange gedauert. Versuch es gleich noch einmal.")
  }
}

/// Gaat de vraag over je eigen gegevens: mail, werkagenda, To Do-lijstjes, bestanden of GitHub (15 nov)? Dan zoekt Melo nooit op
/// internet: wat er is, staat in je eigen mailbox of map, niet op Wikipedia ("Gezocht: mail van vorige week", TestFlight).
/// Agenda en Herinneringen van Apple: Koppelingen.leesDag (App). `vorige`: de vraag ervoor, voor een kort mailvervolg.
enum EigenGegevens {
  static func gaatErover(_ t: String, vorige: String? = nil) -> Bool {
    Outlook.herken(t) != nil || MailActies.herken(t) != nil || MailRoute.vervolg(t, op: vorige) != nil
      || WerkAgenda.herken(t) != nil || Lijstjes.herken(t) || ConnectorBestanden.herken(t) != nil || CodeWerk.herken(t)
  }
}

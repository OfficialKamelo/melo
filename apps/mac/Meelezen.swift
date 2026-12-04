// Meelezen in WhatsApp, Berichten, Slack, Telegram en Mail (23 okt 2026, koers "Your Artificial Intelligence"; alleen in de
// versie van kamelo.eu, vlag MELO_DIRECT: de zandbak van de App Store staat toegankelijkheid en Apple Events niet toe).
// Je drukt ⌃⌥M terwijl de chat vooraan staat: Melo leest de laatste berichten uit dat ene venster (toegankelijkheid, die je één
// keer aanzet in Systeeminstellingen), stelt antwoorden voor (Antwoord.swift), en zet het antwoord dat jij kiest in het
// invoerveld van die chat. Versturen doe jij. In Mail: het bericht dat je geselecteerd hebt, en een concept-antwoord in Mail.
// Melo leest alleen als jij de sneltoets indrukt, alleen het venster vooraan, en bewaart niets: het staat niet in Over jou
// (Chat.leerbaar) en gaat niet van je Mac af.
#if MELO_DIRECT
import Foundation
import AppKit
import ApplicationServices

/// Een momentopname van het venster: rol, tekst en kinderen. Los van AppKit, zodat de keuze van berichten te toetsen is.
struct VensterKnoop: Equatable {
  var rol: String
  var tekst: String?
  var kinderen: [VensterKnoop] = []
}

enum Meelezen {
  /// De apps waar Melo de chat leest (bundel-ID → naam in beeld).
  static let chatApps: [String: String] = [
    "net.whatsapp.WhatsApp": "WhatsApp", "com.apple.MobileSMS": L("Berichten", "Messages"),
    "com.tinyspeck.slackmacgap": "Slack", "ru.keepcoder.Telegram": "Telegram", "com.hnc.Discord": "Discord",
  ]
  static let mail = "com.apple.mail"

  // MARK: kiezen wat een bericht is (los te toetsen)

  /// Alle teksten in volgorde (diepte eerst), zonder lege.
  static func teksten(_ k: VensterKnoop) -> [String] {
    var uit: [String] = []
    func loop(_ k: VensterKnoop) {
      if ["AXStaticText", "AXTextArea", "AXTextField", "AXCell"].contains(k.rol), let t = k.tekst?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { uit.append(t) }
      k.kinderen.forEach(loop)
    }
    loop(k)
    return uit
  }

  /// Knoppen en kopjes van de app zelf, tijden en vinkjes: geen bericht.
  static func isRuis(_ t: String) -> Bool {
    let klein = t.lowercased()
    if t.count <= 2 { return true }
    if klein.range(of: #"^\d{1,2}[:.]\d{2}( ?(am|pm))?$"#, options: .regularExpression) != nil { return true }
    let woorden: Set<String> = ["chats", "zoeken", "search", "typ een bericht", "type a message", "bericht", "message", "gelezen", "read",
                                "bezorgd", "delivered", "vandaag", "today", "gisteren", "yesterday", "online", "typt…", "typing…", "archief", "archived"]
    return woorden.contains(klein)
  }

  /// Het deel van het venster met het gesprek: het kleinste deel rond het invoerveld waar ook berichten in staan. Zo komen
  /// de chatnamen in de zijbalk ("Sanne", "Werk") niet mee als bericht (toets 23 okt). Geen invoerveld: het hele venster.
  static func gesprekDeel(_ k: VensterKnoop) -> VensterKnoop {
    func pad(_ n: VensterKnoop) -> [VensterKnoop]? {
      if n.rol == "AXTextArea" || n.rol == "AXTextField" { return [n] }
      for c in n.kinderen { if let p = pad(c) { return [n] + p } }
      return nil
    }
    guard let p = pad(k) else { return k }
    for n in p.dropLast().reversed() where teksten(n).contains(where: { !isRuis($0) && $0 != p.last?.tekst }) { return n }
    return k
  }

  /// De laatste berichten van het gesprek: wat onderaan staat telt, hooguit `max`, hooguit ~1500 tekens samen.
  static func berichten(_ k: VensterKnoop, max: Int = 8) -> [String] {
    var dubbel = Set<String>()
    let deel = gesprekDeel(k)
    // De tekst in het invoerveld zelf ("Typ een bericht" of wat je al typte) is geen bericht.
    func veld(_ n: VensterKnoop) -> String? { n.rol == "AXTextArea" || n.rol == "AXTextField" ? n.tekst : n.kinderen.lazy.compactMap(veld).first }
    let invoer = veld(deel)
    let alle = teksten(deel).filter { !isRuis($0) && $0 != invoer && dubbel.insert($0).inserted }
    var uit: [String] = [], tekens = 0
    for t in alle.reversed() {
      if uit.count >= max || tekens + t.count > 1500 { break }
      uit.insert(t, at: 0); tekens += t.count
    }
    return uit
  }

  /// Wat het model krijgt: het gesprek, met het laatste bericht apart (daar antwoord je op).
  static func voorAntwoord(_ b: [String]) -> String {
    guard let laatste = b.last else { return "" }
    let eerder = b.dropLast()
    return (eerder.isEmpty ? "" : L("Eerder in het gesprek:\n", "Earlier in the chat:\n") + eerder.map { "- " + $0 }.joined(separator: "\n") + "\n\n") + laatste
  }

  // MARK: lezen (toegankelijkheid)

  /// Mag Melo meelezen? Met `vraag` toont macOS het venster om het aan te zetten.
  static func mag(vraag: Bool = false) -> Bool {
    AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: vraag] as CFDictionary)
  }

  /// De app vooraan, als het een chat-app of Mail is.
  static func vooraan() -> NSRunningApplication? {
    guard let a = NSWorkspace.shared.frontmostApplication, let id = a.bundleIdentifier, chatApps[id] != nil || id == mail else { return nil }
    return a
  }

  /// Een momentopname van het venster vooraan van `app` (diepte en aantal begrensd).
  static func momentopname(_ app: NSRunningApplication) -> VensterKnoop? {
    let ax = AXUIElementCreateApplication(app.processIdentifier)
    var w: CFTypeRef?
    guard AXUIElementCopyAttributeValue(ax, kAXFocusedWindowAttribute as CFString, &w) == .success, let venster = w else { return nil }
    var teller = 0
    func knoop(_ e: AXUIElement, diepte: Int) -> VensterKnoop {
      teller += 1
      func waarde(_ a: String) -> String? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v as? String : nil }
      var k = VensterKnoop(rol: waarde(kAXRoleAttribute) ?? "", tekst: waarde(kAXValueAttribute) ?? waarde(kAXDescriptionAttribute) ?? waarde(kAXTitleAttribute))
      guard diepte < 40, teller < 4000 else { return k }
      var c: CFTypeRef?
      if AXUIElementCopyAttributeValue(e, kAXChildrenAttribute as CFString, &c) == .success, let kids = c as? [AXUIElement] {
        k.kinderen = kids.map { knoop($0, diepte: diepte + 1) }
      }
      return k
    }
    return knoop(venster as! AXUIElement, diepte: 0)
  }

  /// Het gesprek uit de chat-app vooraan, of het geselecteerde bericht in Mail. Nil als er niets te lezen is.
  static func lees() -> (app: String, tekst: String)? {
    guard let a = vooraan(), let id = a.bundleIdentifier else { return nil }
    if id == mail { return MailLezen.geselecteerd().map { ("Mail", $0) } }
    guard mag(vraag: true), let k = momentopname(a) else { return nil }
    let b = berichten(k)
    return b.isEmpty ? nil : (chatApps[id] ?? "", voorAntwoord(b))
  }

  /// Het gekozen antwoord in het invoerveld van de chat vooraan zetten. Versturen doet de gebruiker (Enter).
  @discardableResult static func zetInVeld(_ tekst: String, app: NSRunningApplication) -> Bool {
    let ax = AXUIElementCreateApplication(app.processIdentifier)
    var f: CFTypeRef?
    app.activate()
    guard AXUIElementCopyAttributeValue(ax, kAXFocusedUIElementAttribute as CFString, &f) == .success, let veld = f else {
      NSPasteboard.general.clearContents(); NSPasteboard.general.setString(tekst, forType: .string); return false
    }
    let e = veld as! AXUIElement
    if AXUIElementSetAttributeValue(e, kAXValueAttribute as CFString, tekst as CFTypeRef) == .success { return true }
    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(tekst, forType: .string)
    return false
  }
}

/// Mail via Apple Events: het geselecteerde bericht lezen, en een concept-antwoord klaarzetten (Mail opent het; jij verstuurt).
enum MailLezen {
  static func voer(_ script: String) -> String? {
    var fout: NSDictionary?
    let r = NSAppleScript(source: script)?.executeAndReturnError(&fout)
    return fout == nil ? r?.stringValue : nil
  }
  static func geselecteerd() -> String? {
    let s = """
    tell application "Mail"
      set m to item 1 of (get selection)
      return (sender of m) & linefeed & (subject of m) & linefeed & linefeed & (content of m)
    end tell
    """
    guard let t = voer(s)?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
    return String(t.prefix(3000))
  }
  /// Een antwoord op het geselecteerde bericht, met jouw tekst erin. Mail opent het als concept.
  @discardableResult static func conceptAntwoord(_ tekst: String) -> Bool {
    let veilig = tekst.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    let s = """
    tell application "Mail"
      set m to item 1 of (get selection)
      set r to reply m with opening window
      set content of r to "\(veilig)" & return & return & (content of r)
      activate
    end tell
    return "ok"
    """
    return voer(s) == "ok"
  }

  /// Tekst veilig in een AppleScript-string.
  static func tekst(_ t: String) -> String { "\"" + t.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }

  /// Een antwoord op één bepaalde mail (Message-ID), niet op de selectie: voor een voorstel waar je Ja op zei
  /// (Voorstellen.swift), ook als je niet achter je Mac zit. Het concept staat daarna in Concepten; versturen doe jij.
  /// `bak`: waar de mail staat, als AppleScript (standaard de inkomende post; toets-mail.sh gebruikt een eigen map).
  @discardableResult static func conceptAntwoord(_ antwoord: String, berichtID: String, bak: String = "inbox") -> Bool {
    let s = """
    tell application "Mail"
      set ms to (messages of \(bak) whose message id is \(tekst(berichtID)))
      if (count of ms) = 0 then return "weg"
      -- Zonder venster: in een open venster negeert Mail een nieuwe inhoud (toets 2 nov, macOS 26), en het concept bleef leeg.
      set r to reply (item 1 of ms) without opening window
      set content of r to \(tekst(antwoord))
      save r
      close r saving yes
    end tell
    return "ok"
    """
    return voer(s) == "ok"
  }

  /// Mail naar het archief van zijn eigen account (Archief, Archive, All Mail; anders een map "Opgeruimd door Melo").
  /// Verplaatsen, nooit verwijderen: terugzetten kan altijd. Geeft het aantal en de naam van de map.
  static func archiveer(_ ids: [String], bak: String = "inbox") -> (Int, String) {
    guard !ids.isEmpty else { return (0, "") }
    let s = """
    tell application "Mail"
      set n to 0
      set doel to ""
      repeat with i in {\(ids.map(tekst).joined(separator: ", "))}
        set ms to (messages of \(bak) whose message id is (i as text))
        if (count of ms) > 0 then
          set m to item 1 of ms
          set arch to missing value
          try
            set acc to account of mailbox of m
            repeat with nm in {"Archive", "Archief", "Archiv", "Archives", "Archivo", "[Gmail]/All Mail", "[Gmail]/Alle berichten"}
              try
                set arch to mailbox (nm as text) of acc
                get name of arch
                exit repeat
              on error
                set arch to missing value
              end try
            end repeat
            if arch is missing value then
              try
                set arch to mailbox "Opgeruimd door Melo" of acc
                get name of arch
              on error
                make new mailbox with properties {name:"Opgeruimd door Melo"} at acc
                set arch to mailbox "Opgeruimd door Melo" of acc
              end try
            end if
          on error
            -- Een map op deze Mac (geen account): een map "Opgeruimd door Melo" op deze Mac.
            try
              set arch to mailbox "Opgeruimd door Melo"
              get name of arch
            on error
              make new mailbox with properties {name:"Opgeruimd door Melo"}
              set arch to mailbox "Opgeruimd door Melo"
            end try
          end try
          move m to arch
          set n to n + 1
          set doel to name of arch
        end if
      end repeat
      return (n as text) & tab & doel
    end tell
    """
    guard let uit = voer(s)?.split(separator: "\t", omittingEmptySubsequences: false), uit.count == 2, let n = Int(uit[0]) else { return (0, "") }
    return (n, String(uit[1]))
  }

  /// Zet terug (Netjes houden, 18 nov): de mails met deze Message-ID's uit de map `map` (zoals archiveer hem gaf) terug naar de
  /// inkomende post van hun eigen account. Verplaatsen, nooit verwijderen. Geeft het aantal.
  static func terugNaarInbox(_ ids: [String], uit map: String) -> Int {
    guard !ids.isEmpty, !map.isEmpty else { return 0 }
    let s = """
    tell application "Mail"
      set n to 0
      repeat with i in {\(ids.map(tekst).joined(separator: ", "))}
        set klaar to false
        repeat with acc in every account
          if klaar then exit repeat
          try
            set mb to mailbox \(tekst(map)) of acc
            set ms to (messages of mb whose message id is (i as text))
            if (count of ms) > 0 then
              set doel to missing value
              repeat with nm in {"INBOX", "Inbox", "Postvak IN", "Posteingang"}
                try
                  set doel to mailbox (nm as text) of acc
                  get name of doel
                  exit repeat
                on error
                  set doel to missing value
                end try
              end repeat
              if doel is not missing value then
                move (item 1 of ms) to doel
                set n to n + 1
                set klaar to true
              end if
            end if
          end try
        end repeat
        if not klaar then
          -- Een map op deze Mac ("Opgeruimd door Melo" zonder account): terug naar de inkomende post van de eerste account.
          try
            set ms to (messages of mailbox \(tekst(map)) whose message id is (i as text))
            if (count of ms) > 0 then
              set m to item 1 of ms
              repeat with nm in {"INBOX", "Inbox", "Postvak IN", "Posteingang"}
                try
                  move m to mailbox (nm as text) of (item 1 of every account)
                  set n to n + 1
                  exit repeat
                end try
              end repeat
            end if
          end try
        end if
      end repeat
      return n as text
    end tell
    """
    return Int(voer(s) ?? "") ?? 0
  }
}
#endif

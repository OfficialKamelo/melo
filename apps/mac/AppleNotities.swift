// De AppleScript-teksten voor Apple Notities (13 nov 2026, NotitiesMac.swift). Alleen Foundation: toets-notities.sh kijkt
// het ontsnappen en de scripts na zonder Notities te openen.
import Foundation

/// De AppleScript-teksten voor Notities. Puur: de toets kijkt ze na zonder Notities te openen.
enum AppleNotities {
  static let map = "Melo"

  /// Een AppleScript-tekst tussen aanhalingstekens: \ en " ontsnapt, regeleinden als \n.
  static func tekst(_ s: String) -> String {
    "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
      .replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").replacingOccurrences(of: "\n", with: "\\n") + "\""
  }

  /// De body van een notitie is HTML: & < > " ontsnapt, elke regel een <div>, een lege regel <div><br></div>.
  static func html(_ s: String) -> String {
    s.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: .newlines).map { r in
      let e = ontsnap(r)
      return e.isEmpty ? "<div><br></div>" : "<div>\(e)</div>"
    }.joined()
  }
  static func ontsnap(_ r: String) -> String {
    r.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
  }

  private static var zoekMap: String {
    """
      try
        set doel to first folder whose name is \(tekst(map))
      on error
        set doel to make new folder with properties {name:\(tekst(map))}
      end try
    """
  }

  /// Een nieuwe notitie in de map Melo. Geeft het id van de notitie terug.
  static func maak(titel: String, tekst inhoud: String) -> String {
    let body = "<div><h1>" + ontsnap(titel) + "</h1></div>" + html(inhoud)
    return """
    tell application "Notes"
    \(zoekMap)
      set n to make new note at doel with properties {name:\(tekst(titel)), body:\(tekst(body))}
      return id of n
    end tell
    """
  }

  /// Achteraan toevoegen aan de notitie met die naam in de map Melo. Geeft het id, of "" als die notitie er niet is.
  static func voegToe(titel: String, tekst inhoud: String) -> String {
    """
    tell application "Notes"
      try
        set doel to first folder whose name is \(tekst(map))
      on error
        return ""
      end try
      set lijst to (notes of doel whose name is \(tekst(titel)))
      if (count of lijst) is 0 then return ""
      set n to item 1 of lijst
      set body of n to (body of n) & \(tekst(html(inhoud)))
      return id of n
    end tell
    """
  }

  /// Alleen de notitie die Melo net maakte, op id.
  static func verwijder(id: String) -> String {
    "tell application \"Notes\" to delete note id \(tekst(id))"
  }

  /// Eén script tegelijk: NSAppleScript is niet veilig vanuit meer threads tegelijk (Ongedaan maken terwijl Mail nog leest).
  private static let slot = NSLock()

  /// Draait een script. Nil met de fout als het niet mag of niet lukt; `geenToestemming` bij -1743/-1744 (Automatisering uit).
  static func voer(_ s: String) -> (uit: String?, fout: String?, geenToestemming: Bool) {
    slot.lock(); defer { slot.unlock() }
    var fout: NSDictionary?
    let r = NSAppleScript(source: s)?.executeAndReturnError(&fout)
    if let fout {
      let n = fout[NSAppleScript.errorNumber] as? Int ?? 0
      return (nil, fout[NSAppleScript.errorMessage] as? String ?? "AppleScript", n == -1743 || n == -1744)
    }
    return (r?.stringValue ?? "", nil, false)
  }
}

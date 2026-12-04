// Tip tweestapsverificatie (28 nov 2026, Muse-functies stap 15). Eén keer per account, als je een dienst koppelt: zet
// tweestapsverificatie aan, met de link naar de juiste pagina van die dienst. Daarna nooit meer (ook niet na opnieuw koppelen).
// Bewaard in de voorkeuren (alleen welke tip je zag, niets over je account). Alleen Foundation.
import Foundation

enum TweeStapTip {
  struct Tip: Equatable, Sendable { var titel: String; var tekst: String; var link: URL }
  /// Per login (Microsoft voor Outlook, OneDrive, To Do en de agenda; Google voor Gmail, Agenda, Drive).
  static func account(_ dienst: String) -> String? {
    switch dienst.lowercased() {
    case "outlook", "outlookagenda", "onedrive", "todo", "agenda": "microsoft"
    case "googleagenda", "googledrive", "gmail": "google"
    case "dropbox": "dropbox"
    case "github": "github"
    default: nil
    }
  }
  static let links: [String: (naam: String, url: String)] = [
    "microsoft": ("Microsoft", "https://account.microsoft.com/security"),
    "google": ("Google", "https://myaccount.google.com/signinoptions/two-step-verification"),
    "dropbox": ("Dropbox", "https://www.dropbox.com/account/security"),
    "github": ("GitHub", "https://github.com/settings/security"),
  ]
  nonisolated(unsafe) static var gezien: (String) -> Bool = { UserDefaults.standard.bool(forKey: "tip2fa." + $0) }
  nonisolated(unsafe) static var markeer: (String) -> Void = { UserDefaults.standard.set(true, forKey: "tip2fa." + $0) }

  /// De tip voor deze dienst, als je hem voor dit account nog niet zag. Nil: geen tip.
  static func tip(_ dienst: String) -> Tip? {
    guard let a = account(dienst), !gezien(a), let l = links[a], let u = URL(string: l.url) else { return nil }
    return Tip(titel: L("Zet tweestapsverificatie aan", "Turn on two-step verification"),
               tekst: L("Melo kan nu bij je \(l.naam)-account. Met een tweede stap bij inloggen kan iemand met alleen je wachtwoord er niet in.",
                        "Melo can now reach your \(l.naam) account. With a second step at sign-in, someone with just your password can't get in."), link: u)
  }
  static func begrepen(_ dienst: String) { if let a = account(dienst) { markeer(a) } }
}

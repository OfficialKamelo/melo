// Toets voor de tip tweestapsverificatie (TweeStapTip.swift, Muse-functies stap 15). sh toets-tweestap.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }
func L(_ nl: String, _ en: String) -> String { nl }

@main struct ToetsTweeStap {
  static func main() {
    nonisolated(unsafe) var zag: Set<String> = []
    TweeStapTip.gezien = { zag.contains($0) }
    TweeStapTip.markeer = { zag.insert($0) }
    let t = TweeStapTip.tip("outlook")
    check(t?.link.host() == "account.microsoft.com" && t?.tekst.contains("Microsoft") == true, "Outlook: tip met de pagina van Microsoft")
    check(TweeStapTip.tip("ns") == nil && TweeStapTip.tip("zoeken") == nil, "zonder account: geen tip")
    TweeStapTip.begrepen("outlook")
    check(TweeStapTip.tip("onedrive") == nil && TweeStapTip.tip("todo") == nil, "één keer per account: OneDrive en To Do daarna niet meer")
    check(TweeStapTip.tip("googleDrive")?.link.host() == "myaccount.google.com", "Google apart")
    check(TweeStapTip.tip("github")?.link.path == "/settings/security", "GitHub")
    check(TweeStapTip.links.values.allSatisfy { $0.url.hasPrefix("https://") }, "alleen https-links")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

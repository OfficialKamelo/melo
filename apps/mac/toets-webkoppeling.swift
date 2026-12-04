// Toetst Gedeeld/Webkoppeling.swift: welke links naar kamelo.eu Melo openen, en wat erin mag. Draai: sh toets-webkoppeling.sh
import Foundation

@main struct ToetsWebkoppeling {
  static func main() {
    var goed = 0, fout = 0
    func zie(_ naam: String, _ ok: Bool) { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)") } }
    func d(_ s: String) -> Webkoppeling.Doel? { Webkoppeling.doel(URL(string: s)!) }
    zie("/open: de chat", d("https://kamelo.eu/open") == .chat)
    zie("/open/: de chat", d("https://kamelo.eu/open/") == .chat)
    zie("vraag met tekst", d("https://kamelo.eu/open/vraag?tekst=Wat%20staat%20er%20morgen") == .vraag("Wat staat er morgen"))
    zie("vraag zonder tekst: de chat", d("https://kamelo.eu/open/vraag") == .chat)
    zie("oud weekdagboek-pad: de chat", d("https://kamelo.eu/open/weekdagboek") == .chat)
    zie("pro", d("https://kamelo.eu/open/pro") == .pro)
    zie("hoofdletters in het pad", d("https://KAMELO.eu/Open/Pro") == .pro)
    zie("onbekend pad onder /open: de chat", d("https://kamelo.eu/open/iets-nieuws") == .chat)
    zie("Melo Chat op het web blijft web", d("https://kamelo.eu/melo/") == nil)
    zie("homepage blijft web", d("https://kamelo.eu/") == nil)
    zie("ander domein: niets", d("https://kamelo.eu.evil.com/open/pro") == nil)
    zie("www: niets (stuurt door)", d("https://www.kamelo.eu/open") == nil)
    zie("http: niets", d("http://kamelo.eu/open") == nil)
    let lang = String(repeating: "a", count: 900)
    if case .vraag(let t)? = d("https://kamelo.eu/open/vraag?tekst=\(lang)") { zie("hooguit 500 tekens", t.count == 500) } else { zie("hooguit 500 tekens", false) }
    zie("stuurtekens eruit", Webkoppeling.schoon("hoi\u{202E}daar\u{0007}\nok ") == "hoidaar\nok")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

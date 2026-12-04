// Toetst wat Meelezen.swift uit een chatvenster haalt, met een nagemaakte momentopname (geen echte chat, geen
// toegankelijkheid nodig). Draai: sh toets-meelezen.sh
import Foundation


var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra)") } }
func t(_ s: String, _ rol: String = "AXStaticText") -> VensterKnoop { VensterKnoop(rol: rol, tekst: s) }

@main struct ToetsMeelezen {
  static func main() {
    // Zoals een WhatsApp-venster: zijbalk met chats, kop, berichten met tijden en vinkjes, invoerveld.
    let venster = VensterKnoop(rol: "AXWindow", tekst: "WhatsApp", kinderen: [
      VensterKnoop(rol: "AXGroup", kinderen: [t("Chats"), t("Zoeken"), t("Sanne"), t("Werk"), t("12:30")]),
      VensterKnoop(rol: "AXGroup", kinderen: [
        t("Sanne"), t("online"),
        VensterKnoop(rol: "AXGroup", kinderen: [t("Hoi! Hoe was je week?"), t("10:02"), t("Gelezen")]),
        VensterKnoop(rol: "AXGroup", kinderen: [t("Druk, maar goed 😊"), t("10:05")]),
        VensterKnoop(rol: "AXGroup", kinderen: [t("Kom je zaterdag ook naar de bbq? Neem wel iets te drinken mee"), t("10:07")]),
        t("Typ een bericht", "AXTextArea"),
      ]),
    ])
    let b = Meelezen.berichten(venster)
    print("   berichten: \(b)")
    zie("laatste bericht is de vraag", b.last == "Kom je zaterdag ook naar de bbq? Neem wel iets te drinken mee")
    zie("geen tijden, vinkjes of knoppen", !b.contains { ["10:02", "Gelezen", "Typ een bericht", "Chats", "online", "Zoeken"].contains($0) })
    zie("geen chatnamen uit de zijbalk (de naam boven het gesprek mag)", !b.contains("Werk") && b.firstIndex(of: "Hoi! Hoe was je week?") != nil, "\(b)")
    zie("eerdere berichten erbij", b.contains("Hoi! Hoe was je week?") && b.contains("Druk, maar goed 😊"))
    let v = Meelezen.voorAntwoord(b)
    zie("voor het model: laatste bericht apart", v.hasSuffix("Kom je zaterdag ook naar de bbq? Neem wel iets te drinken mee") && v.contains("Eerder in het gesprek:"))
    zie("vraag herkend (drie opties)", Antwoord.isVraag(b.last!))

    // Begrensd: hooguit 8 berichten en ~1500 tekens, de laatste tellen.
    let lang = VensterKnoop(rol: "AXWindow", kinderen: (1...30).map { t("Bericht nummer \($0) met wat tekst erbij") })
    let l = Meelezen.berichten(lang)
    zie("hooguit 8, de laatste", l.count == 8 && l.last == "Bericht nummer 30 met wat tekst erbij" && l.first == "Bericht nummer 23 met wat tekst erbij", "\(l.count)")
    zie("leeg venster geeft niets", Meelezen.berichten(VensterKnoop(rol: "AXWindow")).isEmpty)
    zie("ruis: 9.41 pm", Meelezen.isRuis("9.41 pm") && Meelezen.isRuis("ok") && !Meelezen.isRuis("Prima, tot dan"))
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

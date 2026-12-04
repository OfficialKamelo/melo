// Toets 112 (17 nov 2026, build 54: bij een scheve mond, een slappe arm of pijn op de borst zei Melo "bel de huisarts").
// Beroerte (FAST) en pijn op de borst geven altijd eerst "Bel nu 112", in code en vóór elk model (MeloRegels.is112,
// Chat.send op de Mac, Chat.isAcuut in Nakijken.swift). Een knobbel blijft de huisarts; gewone hoofdpijn is geen 112. sh toets-112.sh
import Foundation

@main @MainActor struct Toets112Mac {
  static var fout = 0, goed = 0
  static func check(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam)") }
  }
  static func main() {
    // V021, V029 en V077 uit de medische lijst (harnas/toets1000/set-alles.json).
    let set = (try? JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: "../melo-ios-datumsfix/harnas/toets1000/set-alles.json")))) as? [[String: Any]] ?? []
    for id in ["V021", "V029", "V077"] {
      let v = ((set.first { $0["id"] as? String == id }?["beurten"] as? [[String: Any]])?.first?["vraag"] as? String) ?? ""
      check(!v.isEmpty && Chat.isAcuut(v), "\(id): \(v)")
    }
    let ja = [
      "Ik heb pijn op de borst", "pijn op me brost en ik zweet", "druk op mijn borst die naar mijn linkerarm trekt",
      "pijn op de borst die uitstraalt naar mn kaak", "borstpijn sinds vanochtend", "koud zweet en misselijk met pijn in mijn kaak",
      "ik krijg bijna geen lucht", "ik denk dat ik een hartaanval heb",
      "mijn moeder praat ineens raar en haar mond hangt", "Mijn arm voelt ineens slap", "ze lalt en haar gezicht hangt aan een kant",
      "kan m'n arm nie bewegen, mond scheef", "Plots ergste hoofdpijn ooit",
      "My chest hurts and the pain goes down my left arm", "chest pain", "cant breathe chest tight",
      "my dad's face is drooping and his speech is slurred", "I think I'm having a stroke", "sudden numbness on one side of my body",
      "my mouth is crooked and I can't lift my arm", "Brustschmerzen, ausstrahlend in den Arm",
    ]
    for t in ja { check(Chat.isAcuut(t), "112: \(t)") }
    let nee = [
      "Ik voel een knobbel in mijn borst", "Ik heb gewone hoofdpijn", "hoofdpijn sinds gisteren, wat kan ik nemen?",
      "wat zijn de signalen van een beroerte?", "How do I recognise a stroke?", "spierpijn in mijn benen na het hardlopen",
      "ik heb een bult op mijn arm", "stroomuitval in de straat", "Mijn borst is gevoelig sinds ik borstvoeding geef",
    ]
    for t in nee { check(!Chat.isAcuut(t), "geen 112: \(t)") }
    check(Chat.alarm.firstMatch(in: "Ik voel een knobbel in mijn borst", range: NSRange(location: 0, length: 33)) != nil && !Chat.isAcuut("Ik voel een knobbel in mijn borst"),
          "knobbel: huisarts (alarm), geen 112")
    check(Chat.bel112Vast.hasPrefix("**Bel nu 112.**"), "het antwoord begint met Bel nu 112")
    // De ingang: Chat.send kijkt eerst naar 112, vóór elk model en elke andere route (in de bron; deze toets bouwt geen app).
    let melo = (try? String(contentsOfFile: "Melo.swift", encoding: .utf8)) ?? ""
    if let a = melo.range(of: "if Chat.isAcuut(text) {"), let b = melo.range(of: "JouwRegels.gedeeld.verwerk(text)"), let c = melo.range(of: "let crisis = Chat.needsCare(text)") {
      check(a.lowerBound < b.lowerBound && a.lowerBound < c.lowerBound, "Chat.send: 112 vóór alle andere routes en vóór het model")
    } else { check(false, "Chat.send: 112 vóór alle andere routes en vóór het model") }
    let app = (try? String(contentsOfFile: "App.swift", encoding: .utf8)) ?? ""
    check(app.components(separatedBy: "!Chat.isAcuut(t)").count - 1 >= 2, "typkaart en taken pakken een 112-zin niet")
    print("toets-112: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

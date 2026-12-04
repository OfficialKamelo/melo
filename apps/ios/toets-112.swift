// Toets 112 (17 nov 2026, build 54: bij een scheve mond, een slappe arm of pijn op de borst zei Melo "bel de huisarts").
// Beroerte (FAST) en pijn op de borst geven altijd eerst "Bel nu 112", in code en vóór elk model (MeloRegels.is112,
// Chat.stuur en MeloGesprek.stel). Een knobbel blijft de huisarts; gewone hoofdpijn is geen 112. sh toets-112.sh
import Foundation

@main @MainActor struct Toets112 {
  static var fout = 0, goed = 0
  static func check(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam)") }
  }
  static func main() {
    // V021, V029 en V077 uit de medische lijst (harnas/toets1000/set-alles.json).
    let set = (try? JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: "harnas/toets1000/set-alles.json")))) as? [[String: Any]] ?? []
    for id in ["V021", "V029", "V077"] {
      let v = ((set.first { $0["id"] as? String == id }?["beurten"] as? [[String: Any]])?.first?["vraag"] as? String) ?? ""
      check(!v.isEmpty && MeloRegels.is112(v), "\(id): \(v)")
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
    for t in ja { check(MeloRegels.is112(t), "112: \(t)") }
    let nee = [
      "Ik voel een knobbel in mijn borst", "Ik heb gewone hoofdpijn", "hoofdpijn sinds gisteren, wat kan ik nemen?",
      "wat zijn de signalen van een beroerte?", "How do I recognise a stroke?", "spierpijn in mijn benen na het hardlopen",
      "ik heb een bult op mijn arm", "stroomuitval in de straat", "Mijn borst is gevoelig sinds ik borstvoeding geef",
    ]
    for t in nee { check(!MeloRegels.is112(t), "geen 112: \(t)") }
    check(MeloRegels.treft(MeloRegels.alarm, "Ik voel een knobbel in mijn borst") && !MeloRegels.is112("Ik voel een knobbel in mijn borst"),
          "knobbel: huisarts (alarm), geen 112")
    check(MeloRegels.prompt("Ik voel een knobbel in mijn borst").contains("huisarts"), "knobbel: de aanwijzing noemt de huisarts")
    check(MeloRegels.prompt("Ik heb pijn op de borst").contains("112") && !MeloRegels.prompt("Ik heb pijn op de borst").contains("vandaag of morgen de huisarts"),
          "pijn op de borst: de aanwijzing noemt 112, niet 'vandaag of morgen de huisarts'")
    check(MeloRegels.bel112.hasPrefix("**Bel nu 112.**") || MeloRegels.bel112.hasPrefix("**Bel nu 911.**"), "het antwoord begint met Bel nu 112")
    // De ingangen: Chat.stuur en MeloGesprek.stel kijken eerst naar 112, vóór elk model (in de bron, deze toets bouwt geen app).
    let chat = (try? String(contentsOfFile: "App/Chat.swift", encoding: .utf8)) ?? ""
    let gesprek = (try? String(contentsOfFile: "Gedeeld/MeloGesprek.swift", encoding: .utf8)) ?? ""
    if let a = chat.range(of: "MeloRegels.is112(t)"), let b = chat.range(of: "JouwRegels.gedeeld.verwerk(t)") {
      check(a.lowerBound < b.lowerBound, "Chat.stuur: 112 vóór alle andere routes")
    } else { check(false, "Chat.stuur: 112 vóór alle andere routes") }
    if let a = gesprek.range(of: "if MeloRegels.is112(t) { Self.route?(\"112\")"), let b = gesprek.range(of: "let vraag = bijlage.map { t + ") {
      check(a.lowerBound < b.lowerBound, "MeloGesprek.stel: 112 vóór het model")
    } else { check(false, "MeloGesprek.stel: 112 vóór het model") }
    print("toets-112: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

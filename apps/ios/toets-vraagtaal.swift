// Toets voor MeloTaal.van (Gedeeld/Talen.swift, 16 nov): de taal van een vraag in alle 15 talen van Melo, en geen gok bij
// een woord of twee in een taal die op een andere lijkt. Zonder model, een paar seconden: sh toets-vraagtaal.sh
import Foundation

@main struct ToetsVraagtaal {
  static func main() {
    var goed = 0, fout = 0
    func check(_ t: String, _ v: MeloTaal?) {
      let w = MeloTaal.van(t)
      if w == v { goed += 1 } else { fout += 1; print("✗ \"\(t)\": \(w?.rawValue ?? "nil"), moet \(v?.rawValue ?? "nil")") }
    }
    // Zoals het was: nl, en, de, ook kort.
    check("Hoi, wie ben jij?", .nl); check("Plan mijn week", .nl); check("Wie spät ist es?", .de); check("What's on my calendar tomorrow?", .en)
    check("Hallo", nil); check("ok", nil)
    // De andere talen, als gewone vraag.
    check("Qu'est-ce que je dois faire avec cette lettre ?", .fr)
    check("¿Qué tengo que hacer con esta carta?", .es)
    check("Cosa devo fare con questa lettera del comune?", .it)
    check("O que tenho de fazer com esta carta das finanças?", .pt)
    check("Hvad skal jeg gøre med det her brev fra kommunen?", .da)
    check("Vad ska jag göra med det här brevet från kommunen?", .sv)
    check("Hva må jeg gjøre med dette brevet fra kommunen?", .nb)
    check("Bu mektupla ne yapmam gerekiyor acaba?", .tr)
    check("この手紙はどうすればいいですか", .ja)
    check("이 편지는 어떻게 해야 하나요?", .ko)
    check("我应该怎么处理这封信？", .zh)
    check("Tôi cần làm gì với lá thư này?", .vi)
    // Twee of drie woorden in een taal die op een andere lijkt: geen gok (tenzij het de taal van het apparaat is).
    check("Hej hej", nil)
    print("toets-vraagtaal: \(goed) goed, \(fout) fout (apparaat: \(MeloTaal.toestel.rawValue))")
    exit(fout == 0 ? 0 : 1)
  }
}

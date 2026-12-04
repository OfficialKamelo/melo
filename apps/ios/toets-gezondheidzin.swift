// Toets voor App/GezondheidAntwoord.swift (testerfeedback 17 nov: "You slept and moved." zonder getallen).
import Foundation

@main struct ToetsGezondheidZin {
  static func main() {
    var goed = 0, fout = 0
    func zie(_ ok: Bool, _ wat: String) { if ok { goed += 1 } else { fout += 1; print("FOUT [\(MeloTaal.nu.rawValue)]: \(wat)") } }
    typealias W = GezondheidVraag.Wat

    // Herkennen.
    let ja: [(String, W)] = [
      ("How did I sleep and how much did I move?", W(slaap: true, stappen: true)),
      ("How did I sleep?", W(slaap: true)),
      ("How many steps did I take this week?", W(stappen: true, dagen: 7)),
      ("Hoe heb ik geslapen?", W(slaap: true)),
      ("hoe sliep ik vannacht", W(slaap: true)),
      ("Hoeveel stappen heb ik deze week gezet?", W(stappen: true, dagen: 7)),
      ("Hoe vaak heb ik deze week gesport?", W(sporten: true, dagen: 7)),
      ("Wie habe ich geschlafen?", W(slaap: true)),
      ("Wie viele Schritte bin ich gestern gelaufen?", W(stappen: true)),
      ("Did I work out this week?", W(sporten: true, dagen: 7)),
    ]
    for (t, w) in ja { let h = GezondheidVraag.herken(t); zie(h == w, "herken \(t) → \(String(describing: h)), verwacht \(w)") }
    let nee = ["Zet een wekker zodat ik genoeg slaap", "How can I sleep better?", "Can you move my meeting to 3?",
               "Remind me to walk the dog", "wat is slaap?", "I want to sleep", "Should I sleep more?",
               "Plan a workout for me this week", "Hoe kan ik beter slapen?", "Herinner me om te sporten"]
    for t in nee { zie(GezondheidVraag.herken(t) == nil, "niet herkennen: \(t) → \(String(describing: GezondheidVraag.herken(t)))") }

    // Het antwoord: altijd getallen, nooit leeg, nooit "0 stappen".
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 14, minute: 31))!
    let vandaag = k.startOfDay(for: nu), gisteren = k.date(byAdding: .day, value: -1, to: vandaag)!
    func dag(_ n: Int) -> Date { k.date(byAdding: .day, value: -n, to: vandaag)! }
    let en = MeloTaal.nu == .en

    var z = GezondheidVraag.zin(W(slaap: true, stappen: true), slaap: [(vandaag, 432)], stappen: [(gisteren, 9830), (vandaag, 4210)], sporten: nil, nu: nu, kalender: k)
    zie(z.contains(en ? "7 h 12 min" : "7 u 12 min"), "slaap in uren: \(z)")
    zie(z.contains(en ? "4,210" : "4.210") && z.contains(en ? "9,830" : "9.830"), "stappen vandaag en gisteren: \(z)")
    zie(!z.contains("Dutch") && (en ? z.contains("last night") : z.contains("Vannacht")), "in de taal van Melo: \(z)")

    z = GezondheidVraag.zin(W(slaap: true, stappen: true), slaap: [], stappen: [(gisteren, 0), (vandaag, 0)], sporten: nil, nu: nu, kalender: k)
    zie(z.contains(en ? "don’t see any sleep" : "geen slaap"), "geen slaap: \(z)")
    zie(z.contains(en ? "don’t see any steps" : "geen stappen") && !z.contains(" 0 "), "geen stappen, geen 0: \(z)")

    z = GezondheidVraag.zin(W(slaap: true), slaap: [(dag(2), 400)], stappen: nil, sporten: nil, nu: nu, kalender: k)
    zie(z.contains(en ? "6 h 40 min" : "6 u 40 min"), "laatste nacht die er is: \(z)")

    z = GezondheidVraag.zin(W(slaap: true, stappen: true, dagen: 7), slaap: [(dag(2), 400), (dag(1), 480), (vandaag, 360)],
                            stappen: [(dag(2), 5000), (dag(1), 12000), (vandaag, 1000)], sporten: nil, nu: nu, kalender: k)
    zie(z.contains(en ? "3 nights" : "3 nachten") && z.contains(en ? "6 h 53 min" : "6 u 53 min"), "week slaap gemiddeld: \(z)")
    zie(z.contains(en ? "6,000" : "6.000") && z.contains(en ? "12,000" : "12.000"), "week stappen: \(z)")

    z = GezondheidVraag.zin(W(sporten: true, dagen: 7), slaap: nil, stappen: nil, sporten: [(dag(1), en ? "running" : "hardlopen", 30), (dag(3), "yoga", 45)], nu: nu, kalender: k)
    zie(z.contains("2×") && z.contains("75 min"), "sporten: \(z)")
    print("gezondheidzin [\(MeloTaal.nu.rawValue)]: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

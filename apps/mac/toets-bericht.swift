// Toetst een bericht aan iemand (BerichtAan.swift): de vraag herkennen in nl/en/de, en met de echte Chat en de AI van Apple
// het appje dat eruit komt. Feiten staan vast (geen Agenda, Contacten of Kaarten van deze Mac). Zonder Over jou.
//   sh toets-bericht.sh           alleen de regels
//   sh toets-bericht.sh model     ook met de AI van Apple (RONDES=3)
import Foundation

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg)") }
  }

  @MainActor static func main() async {
    let gevallen: [(String, String?, BerichtAan.Soort)] = [
      ("Schrijf een kort bericht aan Sanne dat ik later kom", "Sanne", .later),
      ("schrijf een appje naar Tom dat ik te laat ben", "Tom", .later),
      ("Laat Sanne weten dat ik niet kan komen", "Sanne", .afzeggen),
      ("stuur een berichtje aan mijn moeder dat ik om 6 thuis ben", "mijn moeder", .anders),
      ("Write a short message to Anna that I'm running late", "Anna", .later),
      ("Let Mark know I can't make it", "Mark", .afzeggen),
      ("Schreib eine kurze Nachricht an Lena, dass ich später komme", "Lena", .later),
      ("Sag Jonas Bescheid, dass ich nicht kommen kann", "Jonas", .afzeggen),
      // Dagtoets 29 okt (K16): ziek melden is geen afzegging met "zullen we iets anders plannen?".
      ("Schrijf een kort appje aan mijn baas dat ik morgen ziek ben", "mijn baas", .ziek("morgen")),
      ("Text my boss that I'm sick today", "my boss", .ziek("today")),
      // Dagtoets 29 okt (R17): "Stuur Sanne dat …" ging naar het model, dat zei "Ik stuur Sanne dat ik later ben" (niets verstuurd).
      ("Stuur Sanne dat ik later ben", "Sanne", .later),
      ("Wat moet ik Sanne schrijven?", nil, .anders),
      ("Schrijf een gedicht over de herfst", nil, .anders),
    ]
    for (zin, naam, soort) in gevallen {
      let v = BerichtAan.herken(zin)
      check(naam == nil ? v == nil : (v?.naam == naam && v?.soort == soort), "herken: \(zin)", "→ \(String(describing: v))")
    }
    let k = Calendar.current
    let nu = k.date(bySettingHour: 13, minute: 47, second: 30, of: Date())!
    check(BerichtAan.uur(BerichtAan.opVijf(nu)) == "13:50", "13:47 wordt 13:50", BerichtAan.uur(BerichtAan.opVijf(nu)))
    let begin = k.date(bySettingHour: 14, minute: 0, second: 0, of: Date())!, aankomst = k.date(bySettingHour: 14, minute: 20, second: 0, of: Date())!
    let metTijd = BerichtAan.Voorbereid(vraag: .init(naam: "Sanne", soort: .later), ontvanger: .init(naam: "Sanne de Vries", telefoon: "06 12345678"),
                                        afspraak: "Lunch", begin: begin, aankomst: aankomst)
    let zonder = BerichtAan.Voorbereid(vraag: .init(naam: "Sanne", soort: .later), ontvanger: .init(naam: "Sanne"))
    check(BerichtAan.nagekeken(L("Hoi Sanne, ik kom later.", "Hi Sanne, I'll be late.", "Hallo Sanne, ich komme später."), zonder) == BerichtAan.sjabloon(zonder), "kale zin wordt het sjabloon")
    check(BerichtAan.nagekeken("Hoi Sanne, ik ben iets later voor de lunch, sorry! Tot zo.", metTijd).contains("14:20"), "zonder de tijd wordt het sjabloon met 14:20")
    let ziek = BerichtAan.Voorbereid(vraag: .init(naam: "mijn baas", soort: .ziek("morgen")), ontvanger: .init(naam: "mijn baas"))
    let ziekApp = BerichtAan.sjabloon(ziek)
    check(ziekApp.contains(L("ziek", "sick", "krank")) && ziekApp.contains(L("morgen", "morgen", "morgen")) && !ziekApp.contains(L("plannen", "plan", "ausmachen")), "ziek: geen nieuwe afspraak voorstellen", ziekApp)
    let anders = BerichtAan.Voorbereid(vraag: .init(naam: "Sanne", soort: .anders), ontvanger: .init(naam: "Sanne"))
    check(BerichtAan.nagekeken("Hier is je bericht:\n\n\"Hoi Sanne, ik ben om 6 uur thuis. Zet je de oven vast aan?\"", anders) == "Hoi Sanne, ik ben om 6 uur thuis. Zet je de oven vast aan?", "uitleg en aanhalingstekens eraf")
    check(BerichtAan.nagekeken("Hoi Sanne,\n\nIk ben om 6 uur thuis.\n\nGroetjes,\nMelo", anders) == "Hoi Sanne, ik ben om 6 uur thuis.", "geen ondertekening, één alinea \"Groetjes, Melo\"", BerichtAan.nagekeken("Hoi Sanne,\n\nIk ben om 6 uur thuis.\n\nGroetjes,\nMelo", anders).debugDescription)
    check(BerichtAan.sjabloon(metTijd) == L("Hoi Sanne, ik ben wat later, rond 14:20 ben ik er. Sorry!", "Hi Sanne, I’m running a bit late, I’ll be there around 14:20. Sorry!", "Hallo Sanne, ich bin etwas spät dran, gegen 14:20 bin ich da. Sorry!"), "later met tijd")
    check(BerichtAan.cijfers("06 12 34 56 78") == "31612345678" && BerichtAan.cijfers("+31 6 1234 5678") == "31612345678" && BerichtAan.cijfers("0049 151 2345678") == "491512345678", "telefoonnummer voor WhatsApp")

    if CommandLine.arguments.contains("model") {
      let rondes = Int(ProcessInfo.processInfo.environment["RONDES"] ?? "") ?? 3
      // Later en afzeggen schrijft de app zelf; een ander bericht schrijft het model.
      for (naam, b, vraag) in [("later met tijd", metTijd, L("Schrijf een kort bericht aan Sanne dat ik later kom", "Write a short message to Sanne that I'm running late", "Schreib eine kurze Nachricht an Sanne, dass ich später komme")),
                               ("ander bericht", anders, L("Schrijf een bericht aan Sanne dat ik om 6 uur thuis ben", "Write a message to Sanne that I'll be home at 6", "Schreib eine Nachricht an Sanne, dass ich um 6 zu Hause bin"))] {
        for r in 1...(b.vraag.soort == .anders ? rondes : 1) {
          BerichtAan.vast = b
          let c = Chat(); c.zonderOverJou = true
          c.send(vraag)
          while c.busy { try? await Task.sleep(for: .milliseconds(100)) }
          let a = c.msgs.last?.text ?? ""
          print("   [\(naam) \(r)] \(a.replacingOccurrences(of: "\n", with: " / "))")
          check(a.hasPrefix(L("Hoi Sanne", "Hi Sanne", "Hallo Sanne")) && a.count >= 25 && !a.contains("["), "\(naam) \(r): aanhef, niet kaal, geen invulplek")
          check(a.range(of: #"(?i)\bmelo\b"#, options: .regularExpression) == nil, "\(naam) \(r): niet ondertekend door Melo")
          if b.aankomst != nil { check(a.contains("14:20"), "\(naam) \(r): noemt 14:20") }
          check(c.msgs.last?.stuurNaar != nil, "\(naam) \(r): knoppen om te versturen")
        }
      }
    }
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

// Toets van de waakhond (bug 10 nov: "Melo denkt na…" bleef eindeloos staan). Met de echte Chat; het model wordt stilgezet
// met Sessie.proefStil (alleen met -D MELO_TOETS). Leest of bewaart niets van Over jou (zonderOverJou).
import Foundation

@main struct ToetsWaakhond {
  @MainActor static func main() async {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ naam: String, _ extra: String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra)") } }
    func wacht(_ c: Chat, max: Double) async -> Double {
      let t0 = Date(); while c.busy, Date().timeIntervalSince(t0) < max { try? await Task.sleep(for: .milliseconds(100)) }
      return Date().timeIntervalSince(t0)
    }
    // Wat het vraagvenster met deze zinnen doet (11 nov): alleen kijken, zonder model.
    for z in ["zoek een lekker recept voor vanavond", "plan een weekend", "plan een weekend Parijs", "zet dit in mijn agenda", "zet morgen om 10 tandarts in mijn agenda"] {
      print("· \(z): reis \(Chat.reis(z).map { "\($0.soort)" } ?? "nee"), plantools \(Plannen.magTools(z)), zoeken aan \(Zoeken.aan)")
    }
    check(!Plannen.magTools("zoek een lekker recept voor vanavond") && !Plannen.magTools("Hey Melo, wat is lekker om het eten vanavond?"), "recept of eten voor vanavond: geen plankaart")
    check(Plannen.magTools("zet dit in mijn agenda") && Plannen.magTools("ik ga vanavond eten bij Sanne, zet het in mijn agenda") && Plannen.magTools("tandarts dinsdag 15:00") && Plannen.magTools("eten bij oma zondag 17:00"), "agenda blijft werken")
    check(Chat.reis("plan een weekend") != nil, "plan een weekend gaat naar Reizen")
    Chat.stilGrens = 3; Chat.eersteGrens = 3; Chat.traagNa = 1

    // 1. Het model zegt nooit iets.
    do {
      let c = Chat(); c.zonderOverJou = true
      Sessie.proefStil = true
      c.send("wat is lekker om het eten vanavond?")
      try? await Task.sleep(for: .seconds(1.8))
      check(c.busy && c.traag && c.wachtTekst.contains(L("druk", "busy")), "na traagNa: \"je Mac is druk\" naast de puntjes", c.wachtTekst.debugDescription)
      let duur = await wacht(c, max: 30)
      check(!c.busy, "stil model: Melo stopt vanzelf", "nog bezig na \(Int(duur)) s")
      check(c.msgs.last?.text == Chat.vastZin, "stil model: eerlijke zin in plaats van niets of Gestopt.", (c.msgs.last?.text ?? "").debugDescription)
      check(c.msgs.count == 2, "eerst vanzelf één keer opnieuw, zonder dubbele vraag", "\(c.msgs.count) berichten")
      check(duur >= 3.5, "de eerlijke zin pas na de tweede poging", String(format: "%.1f s", duur))
      check(!c.traag && c.wachtTekst.isEmpty, "na het stoppen geen \"druk\"-tekst meer")
      check(c.kanOpnieuw, "Opnieuw kan daarna")
      Sessie.proefStil = false
      Chat.stilGrens = 45; Chat.eersteGrens = 30
      c.send("Zeg hallo.")
      _ = await wacht(c, max: 90)
      let t = c.msgs.last?.text ?? ""
      check(!c.busy && !t.isEmpty && t != Chat.vastZin, "daarna antwoordt het echte model weer (verse sessie)", t.debugDescription)
      Chat.stilGrens = 3; Chat.eersteGrens = 3
    }

    // 2. Een kaart wacht op jou: dat wachten telt nooit mee.
    do {
      let c = Chat(); c.zonderOverJou = true
      Sessie.proefStil = true
      c.send("wat is lekker om het eten vanavond?")
      try? await Task.sleep(for: .milliseconds(300))
      c.zoeker.voorstel = Zoeker.Voorstel(term: "recept avondeten", overJou: [])
      try? await Task.sleep(for: .seconds(6))
      check(c.busy && c.msgs.last?.text.isEmpty == true, "zoekkaart wacht op jou: geen time-out")
      c.zoeker.voorstel = nil
      let duur = await wacht(c, max: 15)
      check(!c.busy && c.msgs.last?.text == Chat.vastZin, "kaart weg en model stil: daarna wel de time-out", "na \(Int(duur)) s")
      Sessie.proefStil = false
    }

    // 3. Iets vóór het model komt nooit terug en reageert niet op stoppen: de app laat los.
    do {
      let c = Chat(); c.zonderOverJou = true
      Chat.proefVoorModel = { await withCheckedContinuation { (_: CheckedContinuation<Void, Never>) in } }
      c.send("wat is lekker om het eten vanavond?")
      let duur = await wacht(c, max: 20)
      check(!c.busy, "doof wachten: de app laat los, je kunt weer typen", "nog bezig na \(Int(duur)) s")
      check(duur >= 3 + 5 - 0.5 && duur < 3 + 5 + 3, "loslaten na stilGrens + 5 s", "na \(String(format: "%.1f", duur)) s")
      check(c.msgs.last?.text == Chat.vastZin, "doof wachten: eerlijke zin", (c.msgs.last?.text ?? "").debugDescription)
      Chat.proefVoorModel = nil
      Chat.stilGrens = 45; Chat.eersteGrens = 30
      c.send("Zeg hallo.")
      _ = await wacht(c, max: 90)
      let t = c.msgs.last?.text ?? ""
      check(!c.busy && !t.isEmpty && t != Chat.vastZin, "daarna werkt een nieuwe vraag gewoon", t.debugDescription)
    }

    // 4. Een lange stap die leeft (zoals Phi die een som narekent, 13 nov): langer stil dan eersteGrens, maar niet gestopt.
    do {
      Chat.stilGrens = 3; Chat.eersteGrens = 3; Chat.traagNa = 1
      let c = Chat(); c.zonderOverJou = true
      Chat.proefVoorModel = {
        await MainActor.run { c.leeftTot = Date().addingTimeInterval(9) }
        try? await Task.sleep(for: .seconds(7))
        // Na de lange stap de gewone grenzen voor het echte model (dat heeft onder load soms meer dan 3 s nodig).
        await MainActor.run { c.leeftTot = nil; Chat.stilGrens = 45; Chat.eersteGrens = 30 }
      }
      c.send("Zeg hallo.")
      try? await Task.sleep(for: .seconds(5))
      check(c.busy && !c.traag, "lange stap die leeft: na 5 s (grens 3 s) nog bezig, geen \"druk\"")
      let duur = await wacht(c, max: 90)
      let t = c.msgs.last?.text ?? ""
      check(!c.busy && !t.isEmpty && t != Chat.vastZin, "lange stap die leeft: daarna het echte antwoord, niet de vaste zin", t.debugDescription)
      check(duur >= 2, "het antwoord pas na de lange stap", String(format: "%.1f s", duur + 5))
      Chat.proefVoorModel = nil
      Chat.stilGrens = 3; Chat.eersteGrens = 3
    }

    // 5. De stopknop werkt ook tijdens zo'n lange stap.
    do {
      let c = Chat(); c.zonderOverJou = true
      Chat.proefVoorModel = {
        await MainActor.run { c.leeftTot = Date().addingTimeInterval(60) }
        try? await Task.sleep(for: .seconds(50))
      }
      c.send("Zeg hallo.")
      try? await Task.sleep(for: .seconds(1))
      c.stop()
      let duur = await wacht(c, max: 15)
      check(!c.busy && duur < 5, "stopknop tijdens een lange stap: meteen klaar", String(format: "%.1f s", duur))
      check(c.msgs.last?.text != Chat.vastZin, "gestopt door jou: niet de zin dat de Mac druk is", (c.msgs.last?.text ?? "").debugDescription)
      Chat.proefVoorModel = nil
    }

    // 6. Tijdslimiet (de takenmotor wacht hooguit 45 s per modelstap): te laat geeft nil, op tijd de uitkomst, stoppen meteen.
    do {
      var t0 = Date()
      let laat = await Tijdslimiet.binnen(1) { () async -> String in try? await Task.sleep(for: .seconds(20)); return "te laat" }
      check(laat == nil && Date().timeIntervalSince(t0) < 2, "Tijdslimiet: te laat → nil na ~1 s", String(format: "%.1f s", Date().timeIntervalSince(t0)))
      let opTijd = await Tijdslimiet.binnen(5) { () async -> String in "klaar" }
      check(opTijd == "klaar", "Tijdslimiet: op tijd → de uitkomst")
      t0 = Date()
      let werk = Task { await Tijdslimiet.binnen(30) { () async -> String in await withCheckedContinuation { (_: CheckedContinuation<String, Never>) in } } }
      try? await Task.sleep(for: .milliseconds(300)); werk.cancel()
      let gestopt = await werk.value
      check(gestopt == nil && Date().timeIntervalSince(t0) < 2, "Tijdslimiet: gestopt (ook doof werk) → meteen nil", String(format: "%.1f s", Date().timeIntervalSince(t0)))
    }

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

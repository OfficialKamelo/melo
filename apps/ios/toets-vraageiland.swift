// Toets: Vraag Melo met het Dynamic Island, en geen "Praat met Melo" meer als ingang (3 dec 2026; "zorg ervoor dat
// 'praat met melo' eruit gaat en alleen 'vraag melo' er is en dat ie via de UI island van apple reageert zoals claude. maar
// dan geconnect met melo"). Legt vast:
//   1. de bronnen: geen PraatMeloIntent in de snelkoppelingen of de bedieningen, de enige bediening start VraagMeloIntent,
//      VraagMeloIntent is een LiveActivityIntent, perform start het eiland, gaat door MeloIngang (de route en de regels van
//      buiten de app), en eindigt het eiland in de klus (ook als Siri al "Ik werk eraan" kreeg);
//   2. het verloop (VraagEiland) met een nep-lijn: begin, echte stappen, klaar met de eerste regel, daarna weg; nooit een
//      stap na klaar, nooit twee keer eind; zonder toestemming voor Live Activities geen enkele aanroep;
//   3. de haak: de stappen van MeloStappen gaan naar de chat én naar het eiland van de vraag die loopt, daarna niet meer;
//   4. de teksten van het eiland in deze taal: geen modelnaam, geen gedachtestreepje, kort genoeg.
// Zonder netwerk, model, app of simulator. Draaien: sh toets-vraageiland.sh. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1 } else { fout += 1; print("  ✗ \(naam) \(extra())") }
}

func lees(_ pad: String) -> String {
  guard let s = try? String(contentsOfFile: pad, encoding: .utf8) else { check(false, "gelezen: \(pad)"); return "" }
  return s
}

/// De code zonder commentaarregels (// …), zodat een opmerking over PraatMeloIntent niet telt.
func zonderCommentaar(_ s: String) -> String {
  s.components(separatedBy: "\n").map { r -> String in
    guard let i = r.range(of: "//") else { return r }
    // Een // binnen een string ("https://…") laten staan: alleen als er vóór de // een even aantal aanhalingstekens staat.
    let voor = r[r.startIndex..<i.lowerBound]
    return voor.filter { $0 == "\"" }.count % 2 == 0 ? String(voor) : r
  }.joined(separator: "\n")
}

/// Het stuk vanaf `begin` tot de eerste regel die alleen `}` (op dezelfde inspringing) is.
func blok(_ s: String, vanaf begin: String) -> String {
  guard let r = s.range(of: begin) else { return "" }
  let rest = s[r.lowerBound...]
  let regels = rest.components(separatedBy: "\n")
  let insp = regels.first.map { $0.prefix { $0 == " " }.count } ?? 0
  var uit: [String] = []
  for (i, l) in regels.enumerated() {
    uit.append(l)
    if i > 0, l.prefix(while: { $0 == " " }).count == insp, l.trimmingCharacters(in: .whitespaces) == "}" { break }
  }
  return uit.joined(separator: "\n")
}

let modelnamen = ["deepseek", "kimi", "gpt-oss", "gpt oss", "gemma", "qwen", "llama", "mistral", "tinfoil"]
func noemtModel(_ t: String) -> Bool { let l = t.lowercased(); return modelnamen.contains { l.contains($0) } }
func heeftStreepje(_ t: String) -> Bool { t.contains("—") || t.contains("–") }

/// Een nep-lijn die alles telt.
actor NepLijn: VraagEilandLijn {
  let mag: Bool
  init(mag: Bool = true) { self.mag = mag }
  var starts: [(String, String?)] = []
  var zetten: [VraagEilandStand] = []
  var einden: [(VraagEilandStand, Double)] = []
  func start(vraag: String, adres: String?, stand: VraagEilandStand) async -> Bool {
    starts.append((vraag, adres)); return mag
  }
  func zet(_ stand: VraagEilandStand) async { zetten.append(stand) }
  func eind(_ stand: VraagEilandStand, naSeconden: Double) async { einden.append((stand, naSeconden)) }
}

@main struct ToetsVraagEiland {
  @MainActor static func main() async {
    var w = Willekeur()
    let taal = ProcessInfo.processInfo.environment["TOETS_TAAL"] ?? "nl"
    print("Taal: \(taal)")

    // MARK: 1. de bronnen
    if taal == "nl" {
      print("1. Bronnen: alleen Vraag Melo, met het eiland")
      let intenties = lees("App/Intenties.swift")
      let snel = blok(zonderCommentaar(intenties), vanaf: "struct MeloSnelkoppelingen")
      check(!snel.isEmpty, "MeloSnelkoppelingen gevonden")
      check(!snel.contains("PraatMelo"), "geen PraatMeloIntent in de snelkoppelingen (AppShortcuts)")
      check(snel.contains("AppShortcut(intent: VraagMeloIntent()"), "Vraag Melo staat in de snelkoppelingen")
      check(!snel.contains("Talk to"), "geen zin 'Talk to Melo' voor Siri")

      let widgetBestanden = (try? FileManager.default.contentsOfDirectory(atPath: "Widget"))?.filter { $0.hasSuffix(".swift") }.sorted() ?? []
      check(widgetBestanden.count >= 5, "opzet: Widget/*.swift gevonden (\(widgetBestanden.count))")
      var bedieningen = 0, acties: [String] = []
      for b in widgetBestanden {
        let code = zonderCommentaar(lees("Widget/" + b))
        bedieningen += code.components(separatedBy: ": ControlWidget {").count - 1
        var rest = Substring(code)
        while let r = rest.range(of: "ControlWidgetButton(action: ") {
          let na = rest[r.upperBound...]
          acties.append(String(na.prefix { $0 != ")" }))
          rest = na
        }
        check(!code.contains("PraatMeloIntent"), "Widget/\(b): geen PraatMeloIntent")
        check(!code.contains("PraatControl"), "Widget/\(b): geen PraatControl")
      }
      check(bedieningen == 1, "precies één bediening (de Actieknop toont alleen Vraag Melo)", "\(bedieningen)")
      check(acties == ["VraagMeloIntent("], "de bediening start VraagMeloIntent (niet de app openen)", "\(acties)")
      for map in ["App", "Gedeeld"] {
        for b in ((try? FileManager.default.contentsOfDirectory(atPath: map)) ?? []).filter({ $0.hasSuffix(".swift") }) {
          let code = zonderCommentaar(lees(map + "/" + b))
          check(!code.contains("struct PraatMeloIntent") && !code.contains("PraatMeloIntent()"), "\(map)/\(b): geen PraatMeloIntent")
        }
      }
      let bundel = blok(zonderCommentaar(lees("Widget/VraagWidget.swift")), vanaf: "@main struct MeloWidgets")
      check(bundel.contains("VraagControl()"), "de widgetbundel heeft VraagControl")
      check(bundel.contains("VraagLiveActivity()"), "de widgetbundel heeft de Live Activity van Vraag Melo")
      check(bundel.contains("GesprekLiveActivity()"), "het spraakgesprek in de app houdt zijn Live Activity")
      check(!bundel.contains("Praat"), "geen Praat in de widgetbundel")

      let decl = zonderCommentaar(lees("Widget/VraagMeloIntent.swift"))
      check(decl.contains("struct VraagMeloIntent: AppIntent, LiveActivityIntent"), "VraagMeloIntent is een LiveActivityIntent (draait in de app, mag een Live Activity starten)")
      check(decl.contains(".requiresAuthentication"), "Vraag Melo vraagt nog Face ID of je code")
      check(decl.contains(".background"), "Vraag Melo antwoordt zonder de app te openen")

      let perform = blok(zonderCommentaar(intenties), vanaf: "extension VraagMeloIntent {")
      check(!perform.isEmpty, "perform van VraagMeloIntent gevonden")
      check(perform.contains("$vraag.requestValue("), "iOS vraagt de vraag in zijn eigen venster (praten of typen)")
      check(perform.contains("ShowsSnippetView"), "het antwoord komt als kaart in het venster")
      check(perform.contains("VraagEiland(lijn: VraagActiviteitLijn())"), "perform maakt het eiland met de echte Live Activity")
      check(perform.contains("eiland.begin("), "perform start de Live Activity")
      check(perform.contains("VraagEilandHaak.volg(eiland)"), "de stappen van Melo gaan naar het eiland")
      let klus = blok(perform, vanaf: "let klus = Task")
      check(klus.contains("MeloIngang.kaart(t, bron: bron)"), "het antwoord komt via MeloIngang (Melo Cloud of je eigen AI, alle connectors)")
      check(klus.contains("eiland.klaar("), "het antwoord eindigt in het eiland, binnen de klus (ook na 'Ik werk eraan')")
      check(klus.contains("VraagEilandHaak.laat(eiland)"), "na het antwoord geen stappen meer naar dit eiland")
      if let a = klus.range(of: "MeloIngang.kaart("), let b = klus.range(of: "eiland.klaar(") {
        check(a.lowerBound < b.lowerBound, "eerst het antwoord, dan klaar")
      }
      check(perform.contains("requestConfirmation("), "versturen, wissen en betalen vragen nog ja (Ingang.bevestig)")
      check(perform.contains("Meteen.bewaar(gezet)") && perform.contains("terug: terug"), "agenda en herinneringen houden Terugdraaien")
      let ingang = zonderCommentaar(lees("App/MeloIngang.swift"))
      check(ingang.contains("Goedkeuring.$buiten.withValue") && ingang.contains("BuitenDeApp.regel(h.soort) == .meteen"), "de regels van buiten de app zijn er nog (MeloIngang.buitenJa)")

      let project = lees("project.yml")
      check(project.contains("NSSupportsLiveActivities: true"), "Info.plist: NSSupportsLiveActivities")
      for f in ["Widget/VraagMeloIntent.swift", "Widget/VraagEiland.swift", "Widget/VraagActiviteit.swift"] {
        check(project.contains("      - \(f)"), "project.yml: \(f) zit in de app")
      }
      check(!project.contains("      - Widget/VraagMeloWidget.swift") && !project.contains("      - Widget/VraagLiveActivity.swift"),
            "project.yml: de lege perform en het beeld alleen in de widget")
      for t in ["nl", "en", "de", "fr", "ja"] {
        let s = lees("App/\(t).lproj/AppShortcuts.strings") + lees("App/\(t).lproj/Localizable.strings")
        check(!s.contains("\"Talk to Melo\"") && !s.contains("\"Talk to ${applicationName}\""), "App/\(t).lproj: geen Talk to Melo als snelkoppeling")
        check(lees("Widget/\(t).lproj/Localizable.strings").contains("\"Ask Melo\" ="), "Widget/\(t).lproj: Ask Melo vertaald voor de bediening")
      }
    }

    // MARK: 2. het verloop
    print("2. Het verloop van één vraag")
    do {
      let lijn = NepLijn()
      let e = VraagEiland(lijn: lijn)
      await e.stap("Denkt na", kort: "Denkt", icoon: "sparkle")
      check(await lijn.zetten.isEmpty, "geen stap vóór begin")
      await e.begin(vraag: "Wat staat er\nmorgen   in mijn agenda?", adres: "melo://verder?gesprek=X")
      let s = await lijn.starts
      check(s.count == 1, "begin start één Live Activity", "\(s.count)")
      check(s.first?.0 == "Wat staat er morgen in mijn agenda?", "de vraag op één regel", s.first?.0 ?? "")
      check(s.first?.1 == "melo://verder?gesprek=X", "een tik opent het gesprek in Melo")
      check(e.loopt, "het eiland loopt")
      await e.begin(vraag: "nog een", adres: nil)
      check(await lijn.starts.count == 1, "twee keer begin start er één")
      await e.stap("Controleert de kluis", kort: "Kluis", icoon: "lock")
      await e.stap("Controleert de kluis", kort: "Kluis", icoon: "lock")
      await e.stap("Leest je agenda van morgen", kort: "Agenda", icoon: "calendar")
      let z = await lijn.zetten
      check(z.map { $0.stap ?? "" } == ["Controleert de kluis", "Leest je agenda van morgen"], "elke echte stap één keer", "\(z.map(\.stap))")
      check(z.allSatisfy { !$0.klaar && $0.regel == nil }, "tijdens het werk nog geen antwoord")
      check(z.last?.kort == "Agenda" && z.last?.icoon == "calendar", "kort woord en icoon van de stap")
      await e.klaar(antwoord: "## Morgen\n\n**Om 9:00** tandarts — en om 14:00 overleg.\nDaarna niets.", gedaan: true)
      var ein = await lijn.einden
      check(ein.count == 1, "klaar beëindigt de Live Activity één keer", "\(ein.count)")
      check(ein.first?.0.klaar == true, "eindstand is klaar")
      check(ein.first?.0.regel == "Morgen", "eerste regel van het antwoord, zonder opmaak", ein.first?.0.regel ?? "")
      check(ein.first?.0.gedaan == true && ein.first?.0.icoon == "checkmark", "vinkje als Melo iets deed")
      let na = ein.first?.1 ?? 0
      check(na > 0 && na <= 10, "na enkele seconden weg (dismissal policy)", "\(na)")
      check(na == VraagEiland.nablijven, "nablijven wordt gebruikt")
      await e.stap("Probeert het opnieuw", kort: "Opnieuw", icoon: "arrow.clockwise")
      await e.klaar(antwoord: "nog eens", gedaan: false)
      await e.stop()
      ein = await lijn.einden
      check(await lijn.zetten.count == 2, "geen stap na klaar")
      check(ein.count == 1, "na klaar geen tweede eind")
    }
    do {
      let lijn = NepLijn(mag: false)
      let e = VraagEiland(lijn: lijn)
      await e.begin(vraag: "Hoi", adres: nil)
      await e.stap("Denkt na", kort: "Denkt", icoon: "sparkle")
      await e.klaar(antwoord: "Hallo", gedaan: false)
      check(!e.loopt, "Live Activities uit: het eiland loopt niet")
      let leegZ = await lijn.zetten.isEmpty, leegE = await lijn.einden.isEmpty
      check(leegZ && leegE, "Live Activities uit: geen update en geen eind (de vraag gaat gewoon door)")
    }
    do {
      let lijn = NepLijn()
      let e = VraagEiland(lijn: lijn)
      await e.begin(vraag: "Hoi", adres: nil)
      await e.stop()
      let ein = await lijn.einden
      check(ein.count == 1 && ein.first?.1 == 0, "stop: meteen weg")
      await e.klaar(antwoord: "te laat", gedaan: false)
      check(await lijn.einden.count == 1, "na stop geen klaar meer")
    }
    // Willekeurige volgorde van stappen, klaar en stop: altijd hooguit één eind, en geen update na het eind.
    var gevallen: [[Int]] = []
    w.eigenschap("verloop: 300 willekeurige volgordes van stap, klaar en stop", aantal: 300) { g in
      var stappen: [Int] = []
      for _ in 0..<g.geheel(0...12) { stappen.append(g.geheel(0...5)) }
      gevallen.append(stappen)
      return nil
    }
    var verloopFout: String?
    for stappen in gevallen where verloopFout == nil {
      let lijn = NepLijn()
      let e = VraagEiland(lijn: lijn)
      await e.begin(vraag: "v", adres: nil)
      var eindNa: Int?
      for (i, s) in stappen.enumerated() {
        switch s {
        case 0: await e.klaar(antwoord: "a\(i)", gedaan: false)
        case 1: await e.stop()
        default: await e.stap("Stap \(i)", kort: "S", icoon: "sparkle")
        }
        if eindNa == nil, await !lijn.einden.isEmpty { eindNa = await lijn.zetten.count }
      }
      let ein = await lijn.einden.count, zet = await lijn.zetten.count
      if ein > 1 { verloopFout = "\(ein) keer eind bij \(stappen)" }
      if let n = eindNa, zet != n { verloopFout = "update na eind bij \(stappen)" }
    }
    check(verloopFout == nil, "verloop: willekeurige volgordes", verloopFout ?? "")

    // MARK: 3. de haak naar MeloStappen
    print("3. De stappen van Melo naar het eiland")
    do {
      final class Teller: @unchecked Sendable { let slot = NSLock(); var n = 0; func een() { slot.withLock { n += 1 } } }
      let chat = Teller()
      MeloStappen.live = { _ in chat.een() }
      let lijn = NepLijn()
      let e = VraagEiland(lijn: lijn)
      await e.begin(vraag: "Zoek het weer", adres: nil)
      VraagEilandHaak.volg(e)
      MeloStappen.gedeeld.begin()
      MeloStappen.gedeeld.meld(MeloStap(.kluis))
      MeloStappen.gedeeld.meld(MeloStap(.zoekt, term: "weer Utrecht"))
      var n = 0
      while n < 500, await lijn.zetten.count < 2 { await Task.yield(); n += 1 }
      let z = await lijn.zetten
      check(z.count == 2, "twee echte stappen in het eiland", "\(z.count)")
      check(z.first?.stap == MeloStap(.kluis).tekst && z.first?.kort == MeloStap(.kluis).eilandKort, "de kluis-stap met zijn eigen tekst")
      check(z.last?.icoon == "globe", "zoeken met het icoon van de stap")
      check(chat.slot.withLock { chat.n } == 2, "de chat krijgt de stappen ook nog")
      VraagEilandHaak.laat(e)
      await e.klaar(antwoord: "Zonnig", gedaan: false)
      MeloStappen.gedeeld.meld(MeloStap(.denkt))
      for _ in 0..<50 { await Task.yield() }
      check(await lijn.zetten.count == 2, "na het antwoord geen stappen meer naar het eiland")
      check(chat.slot.withLock { chat.n } == 3, "de chat blijft ze krijgen")
      check(VraagEilandHaak.huidig == nil, "geen eiland meer aan de haak")
      _ = MeloStappen.gedeeld.klaar()
    }

    // MARK: 4. de teksten
    print("4. Teksten van het eiland (\(taal))")
    var teksten = [VraagEiland.bezig, VraagEiland.bezigKort, VraagEiland.klaarTitel, VraagEiland.klaarKort, VraagEiland.openInMelo]
    for s in MeloStap.Soort.allCases {
      let st = MeloStap(s, aantal: 3, term: "weer", dag: "morgen")
      teksten += [st.tekst, st.eilandKort]
      check(st.eilandKort.count <= 14, "\(s): één kort woord rechts in het eiland", st.eilandKort)
      check(!st.eilandKort.isEmpty, "\(s): kort woord niet leeg")
    }
    for t in teksten {
      check(!noemtModel(t), "geen modelnaam in het eiland", t)
      check(!heeftStreepje(t), "geen gedachtestreepje in het eiland", t)
      check(!t.isEmpty, "geen lege tekst")
    }
    check(VraagEiland.eersteRegel("") == VraagEiland.klaarTitel, "leeg antwoord: Klaar")
    check(VraagEiland.eersteRegel("| a | b |\n|---|---|\n| 1 | 2 |") == "a | b |", "tabel: de kop", VraagEiland.eersteRegel("| a | b |\n|---|---|"))
    check(VraagEiland.eersteRegel("- Brood\n- Melk") == "Brood", "lijst: het eerste punt")
    w.eigenschap("eerste regel: kort, één regel, geen streepje, geen opmaak vooraan") { g in
      let delen = ["#", "## ", "**", "- ", "• ", "> ", "`", " — ", " – ", "\n", "\n\n", "   ", "Melo", "agenda", "9:00", "tandarts", "é", "😀", "|", "---"]
      var a = ""
      for _ in 0..<g.geheel(0...40) { a += g.kies(delen) }
      let r = VraagEiland.eersteRegel(a)
      if r.count > VraagEiland.maxRegel { return "te lang (\(r.count)): \(r)" }
      if r.contains("\n") { return "meer regels: \(r.debugDescription)" }
      if heeftStreepje(r) { return "streepje: \(r)" }
      if r.isEmpty { return "leeg bij \(a.debugDescription)" }
      if let c = r.first, "#>*-•`".contains(c) { return "opmaak vooraan: \(r)" }
      return nil
    }
    w.eigenschap("vraag: één regel, hooguit maxVraag tekens") { g in
      let v = g.tekst("ab c\n\t—–é😀", 0...300)
      let r = VraagEiland.eenRegel(v, max: VraagEiland.maxVraag)
      if r.count > VraagEiland.maxVraag || r.contains("\n") || r.contains("\t") || heeftStreepje(r) { return "\(r.debugDescription)" }
      return nil
    }
    // De stand gaat als JSON naar de widget (ContentState).
    let stand = VraagEilandStand(stap: "Denkt na", kort: "Denkt", icoon: "sparkle", klaar: false, regel: nil, gedaan: false)
    let terug = (try? JSONEncoder().encode(stand)).flatMap { try? JSONDecoder().decode(VraagEilandStand.self, from: $0) }
    check(terug == stand, "de stand gaat heel naar de widget en terug")

    let wv = w.klaar("toets-vraageiland willekeur")
    print("\ntoets-vraageiland (\(taal)): \(goed) goed, \(fout) fout")
    exit(fout == 0 && wv == 0 ? 0 : 1)
  }
}

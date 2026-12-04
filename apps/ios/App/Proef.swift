// Proef op de echte iPhone zonder te tikken (17 okt 2026): de app maakt zelf screenshots en stelt zelf vragen, zodat Claude
// het vanaf de Mac kan testen (devicectl kan geen screenshots maken). Alleen met startargumenten; gewoon gebruik merkt niets.
// Alleen in Debug (#if DEBUG): een release-build kent geen enkel startargument (App Store 2.5.19, launch 1.1).
//   -fotos "2:welkom,20:voortgang"   na 2 s en 20 s een screenshot (Documents/proef/<naam>.png)
//   -chat                            eerste start overslaan, meteen de chat
//   -hapermeter                      meet 15 s hoe lang de main thread vastzit (tikken die niet aankomen)
//   -toonOverJou [-toonFeiten] [-toonBestand]   Over jou meteen open (met de lijst / het tekstbestand)
//   -mappenProef [-toonGesprekken]  voorbeeldgesprekken in drie mappen (en de lijst meteen open); -naam "Emma" zet je naam
//   -belProef                        een taak die op je wacht (blauwe stip op de bel); -toonInstellingen: Instellingen open; met -toonStem ook de lijst met stemmen
//   -vergeetOverJou                  over-jou.txt weggooien bij de start
//   -spraakProef                     de microfoon 18 rondes plus salvo's snelle tikken (crash 5 nov), zie spraakProef()
//   -gesprekProef "zin|!zin|ja"      het spraakgesprek zonder microfoon (App/Spraakgesprek.swift, gesprek-proef.sh)
//   -wisProef                        na 3 s Gegevens wissen (Instellingen → Privacy), zonder tik
//   -autoVragen "vraag 1|vraag 2"    in de chat de vragen één voor één stellen, met een screenshot na elk antwoord
//   -bronProef set.json              de evaluatieset (KAMELO/docs/testen/evaluatie-8nov/set.json) door de echte Chat, elke vraag
//                                    in een nieuw gesprek; antwoorden en wat de bronroute deed in Documents/proef/evaluatie-<tijd>.json.
//                                    Op de iPhone: eerst `xcrun devicectl device copy to --domain-type appDataContainer
//                                    --domain-identifier eu.kamelo.melo --source set.json --destination Library/Caches/set.json`,
//                                    dan starten met `-bronProef set.json -zoekAan -chat` (8 nov, de meting die de maker doet).
//   Zoeken (alleen met MELO_ZOEKEN): -zoekAan / -zoekUit (instelling aan of uit), -zoekProef (vaste resultaten, geen netwerk),
//   -zoekAutoJa / -zoekAutoNee (kaart fotograferen, dan zelf Zoek / Niet zoeken). Zie zoek-proef.sh.
//   -klaarProef (gesprek met een klaar-kaart), -planProef (de plankaart van het model): Vorm.swift, zoals Sana (27 okt).
//   Melo Pro en plannen (1.1): -plus (doen alsof Plus aan staat), -planAutoJa (plankaart fotograferen en "Zet erin" tikken),
//   -planAutoNee (de kaart in proef-uitvoer.txt schrijven en "Niet doen" tikken: er komt niets in je agenda).
//   -toets1000 set-NN.json -droog   de toets van 1000 (harnas/toets1000, TOETS1000-PLAN.md): alleen met -droog, dan schrijft
//                                    de app niets naar je agenda, notities, Over jou of gesprekken (Droog in Gedeeld/Talen.swift).
// Ophalen: xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier eu.kamelo.melo
//          --source Documents/proef --destination <map>
import SwiftUI

#if DEBUG
/// Hartslag van de main thread (15 nov, O-set bleef hangen zonder crash): een gewone thread tikt elke 5 s de MainActor aan en
/// meldt hoe laat dat antwoord kwam. Zo zie je in de console of de app vastzit of alleen de toets. Alleen in Debug, met -toets1000.
enum Hart {
  private static let slot = NSLock()
  nonisolated(unsafe) private static var laatst = Date()
  nonisolated(unsafe) private static var loopt = false
  static func start() {
    slot.lock(); defer { slot.unlock() }
    guard !loopt else { return }
    loopt = true
    Thread.detachNewThread {
      while true {
        let verzonden = Date()
        DispatchQueue.main.async { slot.lock(); laatst = Date(); slot.unlock() }
        Thread.sleep(forTimeInterval: 5)
        slot.lock(); let l = laatst; slot.unlock()
        let laat = verzonden.timeIntervalSince(l)
        if laat > 10 { print(String(format: "[Hart] MAIN HANGT: al %.0f s geen antwoord", laat)) }
        else if laat > 0 { print(String(format: "[Hart] main laat %.1f s", laat)) }
        else { print("[Hart] main ok") }
      }
    }
  }
}

@MainActor enum Proef {
  static let args = CommandLine.arguments
  static func waarde(_ naam: String) -> String? {
    guard let i = args.firstIndex(of: naam), i + 1 < args.count else { return nil }
    return args[i + 1]
  }
  static var vragen: [String] { bronSet.isEmpty ? waarde("-autoVragen")?.split(separator: "|").map(String.init) ?? [] : bronSet.map(\.vraag) }
  struct BronVraag: Codable { let id: String; let vraag: String }
  /// De evaluatieset uit `-bronProef` (een pad in Caches, of een volledig pad in de simulator).
  static let bronSet: [BronVraag] = {
    guard let p = waarde("-bronProef"), let d = FileManager.default.contents(atPath: inCaches(p)),
          let set = try? JSONDecoder().decode([BronVraag].self, from: d) else { return [] }
    return set
  }()
  struct BronUitslag: Codable { let id: String; let vraag: String; let antwoord: String; let seconden: Double; let onderwerp: String; let route: String; let bron: String; let weggelaten: Int }
  /// Een pad zonder / is een bestand in Caches van de app (op een echte iPhone met `devicectl device copy to`), zoals bij
  /// -beeldProef. Ook voor -pdfProef, -afschriftProef en -opnameProef (31 okt).
  static func inCaches(_ p: String) -> String {
    p.hasPrefix("/") ? p : FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appending(path: p).path
  }

  private static var gestart = false
  /// `-beeldProef` is gezet (Bijlage.swift): niet nog eens bij de volgende vraag.
  static var beeldGezet = false
  /// Eenmalig bij de start (Welkom of Chat): geplande screenshots.
  static func start() {
    guard !gestart else { return }
    gestart = true
    // Per regel naar devicectl --console: wordt de app gesloten (signaal 9), dan is een volle buffer anders weg (28 okt).
    setvbuf(stdout, nil, _IOLBF, 0)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    for deel in (waarde("-fotos") ?? "").split(separator: ",") {
      let p = deel.split(separator: ":"); guard p.count == 2, let s = Double(p[0]) else { continue }
      let naam = String(p[1])
      Task { try? await Task.sleep(for: .seconds(s)); foto(naam) }
    }
    if args.contains("-spraakProef") { Task { await spraakProef() } }
    // `-hapermeter`: hoe lang de main thread de eerste 15 s vastzit (dan reageert de app niet op tikken).
    if args.contains("-hapermeter") {
      Task {
        var langst = 0.0, boven100 = 0, begin = Date()
        while Date().timeIntervalSince(begin) < 15 {
          let t = Date(); try? await Task.sleep(for: .milliseconds(20))
          let vast = Date().timeIntervalSince(t) - 0.02
          langst = max(langst, vast); if vast > 0.1 { boven100 += 1 }
        }
        print(String(format: "[Proef] main thread: langst vast %.0f ms, %d keer langer dan 100 ms", langst * 1000, boven100))
      }
    }
  }

  /// De vragen uit `-autoVragen` één voor één stellen zodra Melo kan antwoorden; na elk antwoord een screenshot.
  static func vraagAlles(gesprek: Gesprek, kan: @escaping @MainActor () -> Bool, stel: @escaping @MainActor (String) -> Void) {
    let lijst = vragen
    guard !lijst.isEmpty else { return }
    let bestand = map.appending(path: "evaluatie-\(Int(Date().timeIntervalSince1970)).json")
    var uitslagen: [BronUitslag] = []
    Task {
      for (n, v) in lijst.enumerated() {
        while !kan() || gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
        try? await Task.sleep(for: .seconds(1))
        // `-losseVragen`: elke vraag in een nieuw gesprek (zoek-proef.sh: de ene vraag mag de andere niet beïnvloeden).
        if args.contains("-losseVragen") || !bronSet.isEmpty { gesprek.stop(); gesprek.berichten = [] }
        let begin = Date(), voor = gesprek.berichten.count
        stel(v)
        // Wachten tot het antwoord er echt is: de app leest eerst een foto of kijkt in Contacten, en pas dan begint het gesprek.
        // Niet alleen "een bericht meer": dat is ook je eigen vraag, en dan ging de proef bij vertalen al door voordat er een
        // antwoord was (31 okt). Wachten op een antwoord van Melo met tekst, of tot Melo bezig is.
        @MainActor func antwoordStaat() -> Bool {
          gesprek.bezig || (gesprek.berichten.count > voor + 1 && gesprek.berichten.last.map { !$0.ik && !$0.tekst.isEmpty && $0.tekst != FotoZoek.bezig } == true)
        }
        for _ in 0..<1800 where !antwoordStaat() { try? await Task.sleep(for: .milliseconds(100)) }
        try? await Task.sleep(for: .milliseconds(300))
        while gesprek.bezig { try? await Task.sleep(for: .milliseconds(100)) }
        // Alleen een antwoord dat bij deze vraag hoort (na de vraag erbij gekomen); anders leeg. Eerst nam de proef het vorige
        // antwoord als een vraag te lang duurde, bijvoorbeeld bij een toestemmingsvraag van iOS (review connectors 5 nov).
        let nieuw = gesprek.berichten.indices.contains(voor) ? gesprek.berichten[voor...].last(where: { !$0.ik })?.tekst ?? "" : ""
        let regel = String(format: "[Proef] vraag %d in %.1f s\nV: %@\nA: %@", n + 1, Date().timeIntervalSince(begin), v, nieuw)
        print(regel); schrijf(regel)
        if bronSet.indices.contains(n) {
          let b = gesprek.laatsteBron
          uitslagen.append(BronUitslag(id: bronSet[n].id, vraag: v, antwoord: nieuw, seconden: Date().timeIntervalSince(begin), onderwerp: b?.onderwerp ?? "-",
                                       route: b?.soort ?? "geen", bron: b?.adres ?? "-", weggelaten: b?.weg ?? 0))
          let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
          try? e.encode(uitslagen).write(to: bestand)
        }
        try? await Task.sleep(for: .seconds(0.8))
        foto("antwoord-\(n + 1)")
      }
      print("[Proef] klaar"); schrijf("[Proef] klaar")
    }
  }

  // MARK: toets van 1000 (14 nov 2026)

  /// De weg die de huidige beurt nam (Proef.noteer in Chat.stuur, Gesprek.route in Gedeeld/MeloGesprek.swift).
  private(set) static var route: [String] = []
  static func noteer(_ r: String) { route.append(r) }
  struct Opdracht1000: Codable { let id: String; let beurten: [Beurt]; struct Beurt: Codable { let vraag: String } }

  /// `-toets1000 set-NN.json` (TOETS1000-PLAN.md): de set in Caches/toets1000/, elke opdracht in een nieuw gesprek (zonder Over
  /// jou), de beurten op volgorde. Per beurt één JSON-regel in Caches/toets1000/uit-NN.jsonl; na elke opdracht {"af": id}, aan
  /// het eind {"klaar": true}. Te hervatten: een opdracht met {"af"} slaat hij over, een half gesprek begint opnieuw.
  /// Weigert zonder -droog of -opruimen: dan zou de proef in je echte agenda, notities en gesprekken schrijven zonder ze terug te zetten.
  /// Met -opruimen (App/ProefOpruimen.swift): eerst een oud journaal opruimen en een momentopname maken; na elke opdracht weghalen
  /// wat hij maakte; aan het eind Over jou en Gesprekken terug en de app stoppen. Namen en titels uit je Contacten en Agenda
  /// gaan gemaskeerd naar de Mac.
  static func toets1000(gesprek: Gesprek, klaarVoorVraag: @escaping @MainActor () -> Bool, stand: @escaping @MainActor () -> String = { "" },
                        nieuw: @escaping @MainActor () -> Void,
                        stel: @escaping @MainActor (String) -> Void, stop: @escaping @MainActor () -> Void) {
    guard let naam = waarde("-toets1000") else { return }
    let map = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appending(path: "toets1000", directoryHint: .isDirectory)
    let uit = map.appending(path: naam.replacingOccurrences(of: "set-", with: "uit-").replacingOccurrences(of: ".json", with: ".jsonl"))
    func regel(_ d: [String: Any]) {
      guard let j = try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys, .withoutEscapingSlashes]) else { return }
      let data = j + Data("\n".utf8)
      if let h = try? FileHandle(forWritingTo: uit) { h.seekToEndOfFile(); h.write(data); try? h.close() } else { try? data.write(to: uit) }
    }
    guard Droog.aan else { print("[Toets1000] weigert: zonder -droog of -opruimen"); regel(["fout": "zonder -droog of -opruimen"]); return }
    guard let d = FileManager.default.contents(atPath: map.appending(path: naam).path), let set = try? JSONDecoder().decode([Opdracht1000].self, from: d) else {
      print("[Toets1000] set niet gevonden: \(naam)"); regel(["fout": "set niet gevonden: \(naam)"]); return
    }
    // Al gedaan (hervatten): elke opdracht met een regel {"af": id}.
    let klaar = Set(((try? String(contentsOf: uit, encoding: .utf8)) ?? "").split(separator: "\n").compactMap { r -> String? in
      (try? JSONSerialization.jsonObject(with: Data(r.utf8))) .flatMap { ($0 as? [String: Any])?["af"] as? String }
    })
    Gesprek.route = { noteer($0) }
    // Uitvoer naar een bestand op het toestel, niet naar devicectl (15 nov: runs bleven hangen zolang de iPhone aan de kabel zat en
    // liepen door na loskoppelen; vermoeden: print() blokkeert op de stdio die devicectl doorgeeft). In Caches/toets1000 naast de
    // jsonl, niet in Documents: dat is op de iPhone de Melo-map in Bestanden. Ophalen: devicectl device copy from … console-NN.txt.
    let console = map.appending(path: naam.replacingOccurrences(of: "set-", with: "console-").replacingOccurrences(of: ".json", with: ".txt")).path
    freopen(console, "a", stdout); freopen(console, "a", stderr)
    setvbuf(stdout, nil, _IOLBF, 0); setvbuf(stderr, nil, _IONBF, 0)
    // Het scherm blijft aan zolang de toets loopt (14 nov: deel 01 stopte na 2 opdrachten, de iPhone ging op slot en de
    // modellen draaien alleen met de app voorop). Alleen hier, in Debug.
    UIApplication.shared.isIdleTimerDisabled = true
    func json<T: Encodable>(_ x: T) -> Any { (try? JSONEncoder().encode(x)).flatMap { try? JSONSerialization.jsonObject(with: $0) } ?? [:] }
    Hart.start()
    print("[Toets1000] Task wordt aangemaakt")
    Task {
      print("[Toets1000] \(set.count) opdrachten, al gedaan \(klaar.count)")
      regel(["modus": Droog.opruimen ? "opruimen" : "droog", "start": ISO8601DateFormatter().string(from: Date())])
      var masker = ProefOpruimen.Masker()
      if Droog.opruimen {
        if let oud = await ProefOpruimen.gedeeld.begin(run: naam) { regel(["vooraf_opgeruimd": json(oud)]) }
        masker = await ProefOpruimen.maakMasker(setTekst: set.flatMap { $0.beurten.map(\.vraag) }.joined(separator: "\n"))
        print("[Toets1000] opruimen: momentopname gemaakt, \(masker.woorden.count) woorden en \(masker.nummers.count) nummers gemaskeerd")
      }
      func m(_ t: String) -> String { Droog.opruimen ? ProefOpruimen.maskeer(t, masker) : t }
      var n = 0
      for o in set where !klaar.contains(o.id) {
        // Wacht tot het model er is en niets meer loopt; hooguit 120 s (basis-run 15 nov: hier bleef de run eeuwig staan). Melo
        // laat het kleine model los bij weinig geheugen en laadt het pas weer bij een vraag (stuur): zonder grens wachtten de toets
        // en de app op elkaar. Na de grens: opschrijven wat er vastzat, stoppen wat loopt, en toch de vraag stellen.
        var gewacht = 0
        print("[Toets1000] \(o.id): wacht op klaar (\(stand()))")
        while !klaarVoorVraag(), gewacht < 600 {
          try? await Task.sleep(for: .milliseconds(200)); gewacht += 1
          if gewacht % 50 == 0 { print("[Toets1000] \(o.id): na \(gewacht / 5) s nog niet klaar: \(stand())") }
        }
        if !klaarVoorVraag() {
          regel(["id": o.id, "vast_voor_vraag": stand(), "seconden": 120])
          print("[Toets1000] \(o.id): na 120 s nog niet klaar (\(stand())), ik stop wat loopt en ga door")
          stop()
          try? await Task.sleep(for: .seconds(2))
        }
        nieuw()
        try? await Task.sleep(for: .seconds(1))
        for (b, beurt) in o.beurten.enumerated() {
          var wacht = 0
          while !klaarVoorVraag(), wacht < 600 { try? await Task.sleep(for: .milliseconds(100)); wacht += 1 }
          route = []
          let greep = Gesprek.waakhondGreep, voor = gesprek.berichten.count, begin = Date()
          print("[Toets1000] \(o.id) beurt \(b + 1): verstuur (\(stand()))")
          stel(beurt.vraag)
          // Wachten tot er een antwoord van Melo met tekst staat en niets meer loopt; hooguit 180 s, dan stoppen.
          var grens = false
          try? await Task.sleep(for: .milliseconds(400))
          while true {
            let af = klaarVoorVraag() && gesprek.berichten.count > voor && gesprek.berichten.last.map { !$0.ik && !$0.tekst.isEmpty && $0.tekst != FotoZoek.bezig } == true
            if af { break }
            if Date().timeIntervalSince(begin) > 180 { grens = true; stop(); try? await Task.sleep(for: .seconds(2)); break }
            try? await Task.sleep(for: .milliseconds(150))
          }
          let nieuwe = gesprek.berichten.indices.contains(voor) ? Array(gesprek.berichten[voor...]) : []
          let a = nieuwe.last(where: { !$0.ik })
          let gesteld = nieuwe.first(where: \.ik)?.tekst ?? ""
          var kaarten: [String: Int] = [:]
          if let a {
            for (k, v) in [("links", a.links.count), ("afspraken", a.afspraken.count), ("ritten", a.ritten.count), ("reizen", a.reizen.count),
                           ("open", a.open.count), ("plekken", a.plekken.count), ("recepten", a.recepten.count), ("fotos", a.fotos.count),
                           ("contact", a.contact == nil ? 0 : 1), ("route", a.route == nil ? 0 : 1), ("notitie", a.notitie == nil ? 0 : 1)] where v > 0 { kaarten[k] = v }
          }
          let tekst = a?.tekst ?? ""
          regel(["id": o.id, "beurt": b + 1, "vraag": beurt.vraag, "gesteld": m(gesteld), "antwoord": m(tekst),
                 "seconden": (Date().timeIntervalSince(begin) * 10).rounded() / 10, "route": route.joined(separator: ","),
                 "waakhond": Gesprek.waakhondGreep - greep, "grens": grens, "kaarten": kaarten,
                 "taal": MeloTaal.nu.rawValue])
          print(String(format: "[Toets1000] %@ beurt %d in %.1f s (%@)", o.id, b + 1, Date().timeIntervalSince(begin), route.joined(separator: ",")))
          try? await Task.sleep(for: .seconds(1))
        }
        if Droog.opruimen {
          // Alles wat dit gesprek maakte weer weg, en nakijken (gemaakt, weg, nog er).
          let t = await ProefOpruimen.gedeeld.naGesprek()
          regel(["af": o.id, "opgeruimd": json(t)])
          if !t.klopt { print("[Toets1000] NIET alles weg na \(o.id): \(t.nogEr) \(t.nietTeruggezet)") }
        } else { regel(["af": o.id]) }
        n += 1
        // Na elke 25 opdrachten even rust: het toestel koelt af en de modellen mogen geheugen loslaten.
        if n % 25 == 0 { try? await Task.sleep(for: .seconds(15)) }
      }
      if Droog.opruimen {
        let (t, mis) = await ProefOpruimen.gedeeld.eindeDeel()
        regel(["einde_opgeruimd": json(t), "momentopname_niet_gelijk": mis])
        print("[Toets1000] einde: \(t.klopt && mis.isEmpty ? "alles terug" : "NIET alles terug: \(t.nogEr) \(mis)")")
      }
      regel(["klaar": true]); print("[Toets1000] klaar")
      // Met -opruimen meteen stoppen: anders schrijft de app wat hij nog in zijn geheugen heeft over de teruggezette bestanden.
      if Droog.opruimen { try? await Task.sleep(for: .seconds(1)); exit(0) }
    }
  }

  /// `-spraakProef` (5 nov, crash bij snel tikken op de microfoon, TestFlight-tester): 15 gewone rondes (tik, 3 s luisteren,
  /// tik), dan salvo's snelle tikken (zonder de 0,4 s van de knop, dus strenger), dan nog 3 gewone rondes. Per ronde: luisterde
  /// hij, hoeveel stukjes geluid kwamen binnen, wat werd verstaan. Uitvoer in Caches/proef-uitvoer.txt.
  static func spraakProef() async {
    let s = Spraak.gedeeld
    func log(_ r: String) { print("[Spraak] " + r); schrijf("[Spraak] " + r) }
    func wacht(_ sec: Double) async { try? await Task.sleep(for: .milliseconds(Int(sec * 1000))) }
    func tot(_ max: Double, _ ok: () -> Bool) async -> Bool {
      let b = Date(); while Date().timeIntervalSince(b) < max { if ok() { return true }; await wacht(0.05) }; return ok()
    }
    var verstaan = ""
    func ronde(_ naam: String) async -> Bool {
      verstaan = ""
      let voor = Spraak.proefStukjes.withLock { $0 }
      s.tik { verstaan = $0 }
      let aan = await tot(60) { s.luistert || (!s.start && s.fout != nil) } && s.luistert
      await wacht(3)
      let stukjes = Spraak.proefStukjes.withLock { $0 } - voor
      if s.luistert { s.tik { verstaan = $0 } }
      _ = await tot(5) { !s.luistert && !s.start }
      await wacht(0.6)
      let goed = aan && stukjes > 0
      log("\(naam): \(goed ? "GOED" : "FOUT") luisterde=\(aan) stukjes=\(stukjes) fout=\(s.fout ?? "-") verstaan=\"\(verstaan)\"")
      s.fout = nil
      return goed
    }
    await wacht(4)
    log("begin \(Date())")
    var goed = 0
    for i in 1...15 where await ronde("ronde \(i)") { goed += 1 }
    // Snel tikken: 3 salvo's met 10, 15 en 25 tikken, 30 tot 150 ms ertussen (de tester: "pressed it more times, then it crashed").
    for (n, (tikken, ms)) in [(10, 30), (15, 80), (25, 150)].enumerated() {
      for _ in 0..<tikken { s.tik { _ in }; await wacht(Double(ms) / 1000) }
      _ = await tot(60) { !s.start }
      if s.luistert { s.tik { _ in } }
      _ = await tot(5) { !s.luistert && !s.start }
      log("salvo \(n + 1) (\(tikken) tikken, \(ms) ms): overleefd, luistert=\(s.luistert) start=\(s.start) fout=\(s.fout ?? "-")")
      s.fout = nil
      await wacht(0.8)
    }
    for i in 1...3 where await ronde("na de salvo's \(i)") { goed += 1 }
    log("klaar: \(goed) van 18 rondes goed, geen crash")
  }

  /// Ook in Caches/proef-uitvoer.txt: op een echte iPhone kwam de console niet altijd door (29 okt). Ophalen met devicectl.
  static func schrijf(_ regel: String) {
    let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appending(path: "proef-uitvoer.txt")
    let data = Data((regel + "\n").utf8)
    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(data); try? h.close() } else { try? data.write(to: url) }
  }

  /// Oplopend nummer voor foto's die vaker voorkomen (de zoekkaart).
  private static var teller = 0
  static func volgnummer() -> Int { teller += 1; return teller }

  static let map = URL.documentsDirectory.appending(path: "proef", directoryHint: .isDirectory)

  static func foto(_ naam: String) {
    guard let w = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
    let beeld = UIGraphicsImageRenderer(bounds: w.bounds).image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: true) }
    try? beeld.pngData()?.write(to: map.appending(path: "\(naam).png"))
    print("[Proef] foto \(naam)")
  }
}
#else
/// Release (App Store, 2.5.19): geen startargumenten, geen screenshots, geen proefvragen. Alleen de namen bestaan, zodat de
/// app zonder #if kan aanroepen wat in elke build hetzelfde doet (niets). Proefvlaggen zelf staan overal achter #if DEBUG,
/// zodat hun tekst niet in het binary van de App Store komt (launch 1.1, strings-check).
@MainActor enum Proef {
  static let args: [String] = []
  static func waarde(_ naam: String) -> String? { nil }
  static func start() {}
  static func vraagAlles(gesprek: Gesprek, kan: @escaping @MainActor () -> Bool, stel: @escaping @MainActor (String) -> Void) {}
  static func volgnummer() -> Int { 0 }
  static func foto(_ naam: String) {}
  static func noteer(_ r: String) {}
  static func toets1000(gesprek: Gesprek, klaarVoorVraag: @escaping @MainActor () -> Bool, stand: @escaping @MainActor () -> String = { "" },
                        nieuw: @escaping @MainActor () -> Void,
                        stel: @escaping @MainActor (String) -> Void, stop: @escaping @MainActor () -> Void) {}
}
#endif

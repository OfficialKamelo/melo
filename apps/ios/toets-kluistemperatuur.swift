// Toets: temperatuur 0,6 voor gewone chat, 0 voor plekken die JSON of een vast formaat verwachten (2 dec 2026, punt 3).
// Aparte toetsschrijver (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Gebouwd met de echte AltijdKluis.swift,
// Denkplek.swift, DenkplekMelder.swift, EigenServer.swift en Talen.swift; zelfde bestand op de Mac en de iPhone
// (toets-kluistemperatuur.sh kiest App/ of de hoofdmap). KluisLijnTinfoil.swift en App.swift bouwen hier niet (Tinfoil-pakket,
// de hele app): die controleer ik in de bron. Geen netwerk (nep-KluisLijn in het geheugen), geen echte gegevens, geen venster.
// Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

/// Nep-lijn die de nieuwe vraag(…, temperatuur:) heeft en onthoudt welke temperatuur kwam. Komt een vraag via de oude
/// vraag(_:model:maxTokens:) binnen, dan noteert hij nil: dan gaf de app de temperatuur niet door.
final class NepLijn: KluisLijn, @unchecked Sendable {
  private let slot = NSLock()
  private var _t: [Double?] = [], _m: [String] = []
  let antwoord: String
  init(_ a: String = "ok") { antwoord = a }
  var temperaturen: [Double?] { slot.withLock { _t } }
  var modellen: [String] { slot.withLock { _m } }
  func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", vertrouwd: true) }
  func vraag(_ b: [ChatBericht], model: String, maxTokens: Int, temperatuur: Double) async throws -> String {
    slot.withLock { _t.append(temperatuur); _m.append(model) }
    return antwoord
  }
  func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
    slot.withLock { _t.append(nil); _m.append(model) }
    return antwoord
  }
}

/// Een bestaande nep-lijn met alleen de oude vraag: blijft voldoen aan KluisLijn (de standaard stuurt door).
final class OudeLijn: KluisLijn, @unchecked Sendable {
  private let slot = NSLock()
  private var _n = 0
  var n: Int { slot.withLock { _n } }
  func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", vertrouwd: true) }
  func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
    slot.withLock { _n += 1 }
    return "oud:\(model)"
  }
}

func zetKeuze(_ soort: String?, model: String? = nil) {
  let d = UserDefaults.standard
  for k in ["denkplek", "denkplek.model", "denkplek.server", "kluisNiveau"] { d.removeObject(forKey: k) }
  if let soort { d.set(soort, forKey: "denkplek") }
  if let model { d.set(model, forKey: "denkplek.model") }
}

func lees(_ pad: String) -> String? { try? String(contentsOfFile: pad, encoding: .utf8) }
func toon(_ t: [Double?]) -> String { "[" + t.map { $0.map { "\($0)" } ?? "nil (oude vraag)" }.joined(separator: ", ") + "]" }

@main struct ToetsKluistemperatuur {
  static func main() async {
    let d = UserDefaults.standard
    let bewaard = ["denkplek", "denkplek.model", "denkplek.server", "kluisNiveau"].map { ($0, d.object(forKey: $0)) }
    AltijdKluis.toets = true
    zetKeuze("meloKluis", model: "deepseek-v4-1-flash")
    var w = Willekeur()
    var asyncFouten: [(String, String?)] = []
    let ds = "deepseek-v4-1-flash", gpt = "gpt-oss-120b", kimi = "kimi-k3-1-pro"

    // MARK: 1. Gewone chat: 0,6
    print("1. AltijdKluis.antwoord (gewone chat)")
    do {
      let vragen = ["Wat is 2 + 2?", "", String(repeating: "Lang verhaal over de tuin. ", count: 5_000), "Fasse das zusammen", "¿Qué hora es?"]
      for v in vragen {
        let l = NepLijn()
        let a = try? await AltijdKluis.antwoord(route: .meloKluis(model: ds), systeem: "s", vraag: v, kluis: l, eigen: nil, server: nil)
        kijk(a == "ok" && !l.temperaturen.isEmpty && l.temperaturen.allSatisfy { $0 == 0.6 },
             "Melo Cloud, vraag \(v.prefix(20).debugDescription) (\(v.count) tekens): temperatuur 0,6", toon(l.temperaturen))
      }
      for m in [ds, gpt, kimi, "eigen-model"] {
        let l = NepLijn()
        _ = try? await AltijdKluis.antwoord(route: .eigenTinfoil(model: m), systeem: "s", vraag: "Hoi", kluis: nil, eigen: l, server: nil)
        kijk(!l.temperaturen.isEmpty && l.temperaturen.allSatisfy { $0 == 0.6 }, "eigen Tinfoil (\(m)): temperatuur 0,6 naar eigen", toon(l.temperaturen))
      }
      // Met het gesprek erbij en `getypt`: nog steeds 0,6.
      let l = NepLijn()
      _ = try? await AltijdKluis.antwoord(route: .meloKluis(model: gpt), systeem: "s", vraag: "en nu?", getypt: "en nu?",
                                          eerder: [.gebruiker("Hoi"), ChatBericht(role: "assistant", content: "Hallo")], kluis: l, eigen: nil, server: nil)
      kijk(!l.temperaturen.isEmpty && l.temperaturen.allSatisfy { $0 == 0.6 }, "met gesprek en getypt: 0,6", toon(l.temperaturen))
      // Negatief: niet 0 en niet stil de oude vraag.
      kijk(!l.temperaturen.contains(0) && !l.temperaturen.contains(where: { $0 == nil }), "chat: nooit 0 en nooit de oude vraag zonder temperatuur", toon(l.temperaturen))
    }

    // MARK: 2. Zelf een temperatuur meegeven
    print("2. AltijdKluis.antwoord(…, temperatuur:)")
    for t in [0.0, 0.2, 0.6, 1.0, 1.3] {
      let l = NepLijn(), e = NepLijn()
      _ = try? await AltijdKluis.antwoord(route: .meloKluis(model: ds), systeem: "s", vraag: "v", kluis: l, eigen: nil, server: nil, temperatuur: t)
      _ = try? await AltijdKluis.antwoord(route: .eigenTinfoil(model: kimi), systeem: "s", vraag: "v", kluis: nil, eigen: e, server: nil, temperatuur: t)
      kijk(!l.temperaturen.isEmpty && l.temperaturen.allSatisfy { $0 == t }, "Melo Cloud, temperatuur \(t) komt door", toon(l.temperaturen))
      kijk(!e.temperaturen.isEmpty && e.temperaturen.allSatisfy { $0 == t }, "eigen Tinfoil, temperatuur \(t) komt door", toon(e.temperaturen))
    }

    // MARK: 3. Een oude nep-lijn blijft werken
    print("3. Oude KluisLijn (alleen vraag(_:model:maxTokens:))")
    do {
      let o = OudeLijn()
      let a = try? await AltijdKluis.antwoord(route: .meloKluis(model: ds), systeem: "s", vraag: "v", kluis: o, eigen: nil, server: nil)
      kijk(a == "oud:\(ds)" && o.n >= 1, "oude lijn via AltijdKluis.antwoord: de standaard stuurt door", a ?? "fout")
      let r = try? await o.vraag([.gebruiker("x")], model: gpt, maxTokens: 10, temperatuur: 0.6)
      kijk(r == "oud:\(gpt)", "oude lijn: vraag(…, temperatuur:) stuurt door naar de oude vraag", r ?? "fout")
    }

    // MARK: 4. De takenmotor: 0
    print("4. DenkplekModel.maak (takenmotor)")
    do {
      let toestel: TaakModel = { _, _ in "van dit toestel" }
      let meld: @Sendable (String) -> Void = { _ in }
      let stappen: [(String, String)] = [("Geef JSON: {\"titel\": …}", "Afspraak met Bram morgen 10:00"), ("", ""),
                                         ("Je bent Melo.", "Zoek de factuur en daarna mail je hem"), (String(repeating: "context ", count: 15_000), "kort")]
      for m in [ds, gpt, kimi] {
        let l = NepLijn("{\"ok\": true}")
        let model = DenkplekModel.maak(.meloKluis(model: m), kluis: l, eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)
        for (i, b) in stappen { _ = await model(i, b) }
        kijk(l.temperaturen.count >= stappen.count && l.temperaturen.allSatisfy { $0 == 0 }, "Melo Cloud (\(m)): elke stap temperatuur 0", toon(l.temperaturen))
      }
      let e = NepLijn("{}")
      let eigen = DenkplekModel.maak(.eigenTinfoil(model: kimi), kluis: nil, eigen: e, server: nil, toestel: toestel, meld: meld)
      for (i, b) in stappen { _ = await eigen(i, b) }
      kijk(e.temperaturen.count >= stappen.count && e.temperaturen.allSatisfy { $0 == 0 }, "eigen Tinfoil: elke stap temperatuur 0", toon(e.temperaturen))
      // Plek toestel terwijl de kluis aan staat: maak gaat naar de standaardplek; ook daar 0.
      let s = NepLijn("{}")
      let std = DenkplekModel.maak(.toestel, kluis: s, eigen: nil, server: nil, toestel: toestel, meld: meld)
      _ = await std("Geef JSON", "x")
      kijk(!s.temperaturen.isEmpty && s.temperaturen.allSatisfy { $0 == 0 }, "takenmotor via plek toestel (kluis aan): temperatuur 0", toon(s.temperaturen))
    }

    // MARK: 5. Willekeurig
    print("5. Willekeurige vragen en modellen")
    do {
      var g = w.kans
      var chatFout: String? = nil, motorFout: String? = nil
      let tekens = "abcdefghijklmnopqrstuvwxyz ABCDEFG0123456789.,?!\néëüçñ{}\":"
      for i in 1...w.aantal {
        let v = g.tekst(tekens, 0...300)
        let m = g.kies([ds, gpt, kimi, g.tekst("abcdefghijklmnopqrstuvwxyz0123456789.-", 1...20)])
        let eigenRoute = g.ja(0.3)
        let l = NepLijn(g.kies(["ok", "{\"a\":1}", "  ", "lang antwoord"]))
        if chatFout == nil {
          if eigenRoute { _ = try? await AltijdKluis.antwoord(route: .eigenTinfoil(model: m), systeem: v, vraag: v, kluis: nil, eigen: l, server: nil) }
          else { _ = try? await AltijdKluis.antwoord(route: .meloKluis(model: m), systeem: v, vraag: v, getypt: g.ja() ? v : nil, kluis: l, eigen: nil, server: nil) }
          if l.temperaturen.isEmpty || !l.temperaturen.allSatisfy({ $0 == 0.6 }) {
            chatFout = "poging \(i): \(eigenRoute ? "eigen" : "Melo Cloud") \(m.debugDescription), vraag \(v.prefix(40).debugDescription) → \(toon(l.temperaturen))"
          }
        }
        if motorFout == nil {
          let k = NepLijn(g.kies(["{}", "", "ok"]))
          let plek: Denkplek = eigenRoute ? .eigenTinfoil(model: m) : .meloKluis(model: m)
          let model = DenkplekModel.maak(plek, kluis: eigenRoute ? nil : k, eigen: eigenRoute ? k : nil, server: nil,
                                         toestel: { _, _ in "" }, meld: { _ in })
          _ = await model(v, g.tekst(tekens, 0...200))
          if k.temperaturen.isEmpty || !k.temperaturen.allSatisfy({ $0 == 0 }) {
            motorFout = "poging \(i): \(eigenRoute ? "eigen" : "Melo Cloud") \(m.debugDescription), instructies \(v.prefix(40).debugDescription) → \(toon(k.temperaturen))"
          }
        }
      }
      asyncFouten.append(("chat zonder temperatuur: altijd 0,6", chatFout))
      asyncFouten.append(("takenmotor: altijd 0", motorFout))
    }
    for (naam, eerste) in asyncFouten { w.eigenschap(naam, aantal: 1) { _ in eerste } }

    // MARK: 6. In de bron (bouwt hier niet)
    print("6. Bron: KluisLijnTinfoil.swift en App.swift")
    do {
      let fm = FileManager.default
      let hier = fm.currentDirectoryPath
      let iphone = fm.fileExists(atPath: "App/AltijdKluis.swift")
      let p = iphone ? "App/" : ""
      // De andere map: ANDERE_MAP, anders de buur in werkmappen (melo-mac-samen* bij de iPhone, melo-ios-samen* bij de Mac).
      let env = ProcessInfo.processInfo.environment["ANDERE_MAP"]
      let ouder = (hier as NSString).deletingLastPathComponent
      let voorvoegsel = iphone ? "melo-mac-samen" : "melo-ios-samen"
      let buur = env ?? ((try? fm.contentsOfDirectory(atPath: ouder)) ?? []).filter { $0.hasPrefix(voorvoegsel) }
        .sorted { (Int($0.dropFirst(voorvoegsel.count)) ?? 0) < (Int($1.dropFirst(voorvoegsel.count)) ?? 0) }.last.map { ouder + "/" + $0 }
      let anderPad: String? = buur.map { $0 + (iphone ? "/KluisLijnTinfoil.swift" : "/App/KluisLijnTinfoil.swift") }
      let tin = lees(p + "KluisLijnTinfoil.swift")
      kijk(tin != nil, "KluisLijnTinfoil.swift gevonden (\(p)KluisLijnTinfoil.swift)")
      if let tin {
        let vast = tin.range(of: #"temperature:\s*0(\.0+)?\s*[,)]"#, options: .regularExpression)
        kijk(vast == nil, "KluisLijnTinfoil: geen vaste temperature: 0 meer", vast.map { String(tin[$0]) } ?? "")
        kijk(tin.range(of: #"temperature:\s*temperatuur\b"#, options: .regularExpression) != nil, "KluisLijnTinfoil: temperature: temperatuur in de JSON")
        kijk(tin.range(of: #"func vraag\([^)]*temperatuur:\s*Double"#, options: .regularExpression) != nil, "KluisLijnTinfoil: vraag(…, temperatuur: Double)")
      }
      if let anderPad, let ander = lees(anderPad) {
        kijk(tin == ander, "KluisLijnTinfoil.swift byte-gelijk met \(anderPad)")
      } else {
        kijk(false, "KluisLijnTinfoil.swift in de andere map gevonden", "\(anderPad ?? "geen buurmap"); zet ANDERE_MAP=<pad>")
      }
      for (naam, pad) in [("hier", p + "App.swift")] + (buur.map { [("andere map", $0 + (iphone ? "/App.swift" : "/App/App.swift"))] } ?? []) {
        guard let app = lees(pad) else { kijk(false, "App.swift (\(naam)) gevonden", pad); continue }
        let regels = app.components(separatedBy: "\n")
        let i = regels.firstIndex { $0.contains("AltijdKluis.lijn =") }
        let stuk = i.map { regels[$0..<min($0 + 3, regels.count)].joined(separator: "\n") } ?? ""
        kijk(i != nil && stuk.contains("DenkplekLijnen.antwoord") && stuk.range(of: #"temperatuur:\s*0(?![.0-9])"#, options: .regularExpression) != nil,
             "App.swift (\(naam)): AltijdKluis.lijn geeft temperatuur: 0 aan DenkplekLijnen.antwoord", stuk.debugDescription)
      }
    }

    AltijdKluis.toets = false
    for (k, v) in bewaard { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } }
    let w2 = w.klaar("kluistemperatuur (willekeur)")
    print(fout == 0 && w2 == 0 ? "✓ kluistemperatuur \(goed)/0 (zaad \(w.zaad))" : "kluistemperatuur \(goed) goed, \(fout) fout (zaad \(w.zaad))")
    exit(fout == 0 && w2 == 0 ? 0 : 1)
  }
}

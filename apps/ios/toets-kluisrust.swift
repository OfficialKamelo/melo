// Toets: Melo Cloud altijd DeepSeek, en geen kapotte verbinding (2 dec 2026, twee besluiten van Robin: "dit moet sws naar
// deepseek, die is gewoon goed genoeg" en "er moet sowieso geen kapotte verbinding zijn"). Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Gebouwd met de echte AltijdKluis.swift, Denkplek.swift,
// DenkplekMelder.swift, EigenServer.swift en Talen.swift; zelfde bestand op de Mac en de iPhone (toets-kluisrust.sh kiest App/ of
// de hoofdmap). Geen netwerk (nep-KluisLijn in het geheugen, met tellers), geen echte pauzes (nep-wacht), geen echte gegevens,
// geen venster, geen Keychain. Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

let ds = "deepseek-v4-1-flash", gpt = "gpt-oss-120b", kimi = "kimi-k3-1-pro"
let alle: [KluisWeigering] = [.nietGecontroleerd, .controleMislukt, .tegoedOp, .geenPro, .onbereikbaar, .sleutelFout, .kimiOp, .leeg,
                              .proefVol, .proefVoorbij, .modelNietInAbonnement, .teGroot, .teDruk, .storing, .traag]
/// Eigen lijst uit de opdracht: alleen deze vier mogen stil opnieuw.
let stilEigen: Set<String> = ["onbereikbaar", "storing", "controleMislukt", "nietGecontroleerd"]
func isStil(_ w: KluisWeigering) -> Bool { stilEigen.contains("\(w)") }

final class Log: @unchecked Sendable {
  private let slot = NSLock()
  private var _r: [String] = []
  func noteer(_ s: String) { slot.withLock { _r.append(s) } }
  var r: [String] { slot.withLock { _r } }
  var n: Int { slot.withLock { _r.count } }
}

/// Nep-lijn naar de kluis: per model een antwoord of fout; onthoudt de modellen.
final class NepLijn: KluisLijn, @unchecked Sendable {
  private let slot = NSLock()
  private var _modellen: [String] = []
  let gedrag: [String: Result<String, KluisWeigering>]
  init(_ g: [String: Result<String, KluisWeigering>] = [:]) { gedrag = g }
  var modellen: [String] { slot.withLock { _modellen } }
  func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", vertrouwd: true) }
  func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
    slot.withLock { _modellen.append(model) }
    return try (gedrag[model] ?? .success("ok:\(model)")).get()
  }
}

/// Nep-lijn waarvan vraag() zelf KluisPoging.metHerkansing gebruikt, met een rij uitkomsten per poging (nil = lukt).
final class HerkansLijn: KluisLijn, @unchecked Sendable {
  private let slot = NSLock()
  private var rij: [KluisWeigering?]
  let log = Log()
  init(_ r: [KluisWeigering?]) { rij = r }
  func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", vertrouwd: true) }
  func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
    try await KluisPoging.metHerkansing(vernieuwBewijs: nil, weg: { [log] in log.noteer("weg") }, wacht: { [log] s in log.noteer("wacht \(s)") }) { [self] in
      log.noteer("poging \(model)")
      let f: KluisWeigering? = slot.withLock { rij.isEmpty ? nil : rij.removeFirst() }
      if let f { throw f }
      return "ok:\(model)"
    }
  }
}

/// Wat een poging doet in de toets van metHerkansing.
enum Stap: CustomStringConvertible {
  case lukt, weiger(KluisWeigering), verstuurd(KluisWeigering), anders
  var description: String {
    switch self { case .lukt: "lukt"; case .weiger(let w): ".\(w)"; case .verstuurd(let w): "Verstuurd(.\(w))"; case .anders: "URLError" }
  }
}
struct Uitkomst { let antwoord: String?; let fout: Error?; let log: [String] }
func draai(_ reeks: [Stap], vernieuw: Bool) async -> Uitkomst {
  let log = Log(), stap = Log()
  do {
    let a = try await KluisPoging.metHerkansing(
      vernieuwBewijs: vernieuw ? { @Sendable in log.noteer("vernieuw") } : nil,
      weg: { log.noteer("weg") },
      wacht: { s in log.noteer("wacht \(s)") },
      poging: {
        let i = stap.n; stap.noteer("x")
        log.noteer("poging")
        switch i < reeks.count ? reeks[i] : .lukt {
        case .lukt: return "antwoord \(i + 1)"
        case .weiger(let w): throw w
        case .verstuurd(let w): throw KluisPoging.Verstuurd(w)
        case .anders: throw URLError(.timedOut)
        }
      })
    return Uitkomst(antwoord: a, fout: nil, log: log.r)
  } catch { return Uitkomst(antwoord: nil, fout: error, log: log.r) }
}

func zetKeuze(_ soort: String?, model: String? = nil, niveau: String? = nil) {
  let d = UserDefaults.standard
  for k in ["denkplek", "denkplek.model", "denkplek.server", "kluisNiveau"] { d.removeObject(forKey: k) }
  if let soort { d.set(soort, forKey: "denkplek") }
  if let model { d.set(model, forKey: "denkplek.model") }
  if let niveau { d.set(niveau, forKey: "kluisNiveau") }
}

@main struct ToetsKluisrust {
  static func main() async {
    let d = UserDefaults.standard
    let bewaard = ["denkplek", "denkplek.model", "denkplek.server", "kluisNiveau"].map { ($0, d.object(forKey: $0)) }
    AltijdKluis.toets = true
    var w = Willekeur()
    var asyncFouten: [(String, String?)] = []
    let modellen = ["", ds, gpt, kimi, "onzin-model", "DEEPSEEK-V4-1-FLASH"]

    // MARK: 1. Route
    print("1. AltijdKluis.route")
    do {
      for m in modellen {
        kijk(AltijdKluis.route(.meloKluis(model: m)) == .kluis(model: ds), "Melo Cloud met opgeslagen model \(m.debugDescription): DeepSeek", "\(AltijdKluis.route(.meloKluis(model: m)))")
      }
      kijk(AltijdKluis.route(.toestel) == .kluis(model: ds), "keuze toestel, route naar de kluis: DeepSeek")
      for m in [kimi, gpt, ds, "eigen-model"] {
        kijk(AltijdKluis.route(.eigenTinfoil(model: m)) == .eigenTinfoil(model: m), "eigen Tinfoil blijft je eigen model \(m)")
      }
      let u = URL(string: "https://ai.voorbeeld.test/v1")!
      kijk(AltijdKluis.route(.eigenServer(adres: u, model: "llama-voorbeeld")) == .eigenServer(u, model: "llama-voorbeeld"), "eigen server blijft zijn eigen model")
      w.eigenschap("route: Melo Cloud met elk model is DeepSeek") { g in
        let m = g.tekst("abcdefghijklmnopqrstuvwxyz0123456789.-", 0...30)
        let r = AltijdKluis.route(.meloKluis(model: m))
        return r == .kluis(model: ds) ? nil : "\(m.debugDescription) → \(r)"
      }
    }

    // MARK: 2. chatModel
    print("2. AltijdKluis.chatModel")
    do {
      let vragen: [(String, String)] = [
        ("", "leeg"), ("Wat is 2 + 2?", "kort"), ("Zoek de factuur en daarna mail je hem", "en daarna"),
        ("Doe dit:\n1. a\n2. b\n3. c", "genummerde lijst"), (String(repeating: "a", count: 1_500), "1.500 tekens"),
        (String(repeating: "a", count: 1_501), "1.501 tekens"), (String(repeating: "woord ", count: 20_000), "120.000 tekens"),
        ("Vat deze mail kort samen", "vat samen"), ("Fasse diese E-Mail zusammen und dann antworte", "Duits"),
        ("Résume ce mail puis réponds", "Frans"), ("Resume este correo y luego contesta", "Spaans"), ("Summarize this and then reply", "Engels")]
      for (v, wat) in vragen {
        for sterk in [kimi, nil] as [String?] {
          for std in [ds, gpt, kimi, "eigen-model"] {
            let r = AltijdKluis.chatModel(v, standaard: std, sterk: sterk)
            if r != ds { kijk(false, "chatModel \(wat), standaard \(std), sterk \(sterk ?? "nil"): DeepSeek", r); continue }
          }
        }
        kijk(AltijdKluis.chatModel(v, standaard: ds, sterk: kimi) == ds && AltijdKluis.chatModel(v, standaard: gpt, sterk: nil) == ds,
             "chatModel \(wat): DeepSeek (met en zonder sterk, elk standaardmodel)")
      }
      w.eigenschap("chatModel: altijd DeepSeek") { g in
        let v = g.tekst("abc en daarna eerst 1. 2. 3. \nvat samen", 0...(g.ja(0.05) ? 20_000 : 400))
        let std: String = g.kies([ds, gpt, kimi, "x"])
        let sterk: String? = g.kies([kimi, gpt, nil])
        let r = AltijdKluis.chatModel(v, standaard: std, sterk: sterk)
        return r == ds ? nil : "\(v.prefix(40).debugDescription) (\(v.count) tekens), \(std), \(sterk ?? "nil") → \(r)"
      }
    }

    // MARK: 3. AltijdKluis.antwoord
    print("3. AltijdKluis.antwoord")
    do {
      let groot = String(repeating: "Gebruiker: iets over de factuur van Jansen BV. ", count: 2_200)   // > 100.000 tekens
      kijk(groot.count > 100_000, "opzet: de grote vraag is meer dan 100.000 tekens")
      let gevallen: [(String, String?, String)] = [
        ("Wat is 2 + 2?", "Wat is 2 + 2?", "kort"), ("Zoek de factuur en daarna mail je hem", "Zoek de factuur en daarna mail je hem", "en daarna"),
        (groot, nil, "meer dan 100.000 tekens, zonder getypt"), (groot + "\nWat is 2 + 2?", "Wat is 2 + 2?", "groot gesprek, kort getypt"),
        ("Doe dit:\n1. a\n2. b\n3. c", nil, "genummerde lijst")]
      for m in [ds, gpt, kimi] {
        for (v, getypt, wat) in gevallen {
          let l = NepLijn([gpt: .success("niet dit model"), kimi: .success("niet dit model")])
          let a = try? await AltijdKluis.antwoord(route: .meloKluis(model: m), systeem: "s", vraag: v, getypt: getypt, kluis: l, eigen: nil, server: nil)
          kijk(l.modellen == [ds] && a == "ok:\(ds)", "Melo Cloud (\(m)), \(wat): één keer DeepSeek", "\(l.modellen) → \(a ?? "fout")")
        }
      }
      var l = NepLijn()
      var a = try? await AltijdKluis.antwoord(route: .toestel, systeem: "s", vraag: "Wat is 2 + 2?", kluis: l, eigen: nil, server: nil)
      kijk(l.modellen == [ds] && a == "ok:\(ds)", "keuze toestel, route kluis: één keer DeepSeek", "\(l.modellen)")
      l = NepLijn([ds: .success("  \n")])
      a = try? await AltijdKluis.antwoord(route: .meloKluis(model: kimi), systeem: "s", vraag: "Eerst dit en daarna dat", kluis: l, eigen: nil, server: nil)
      kijk(l.modellen == [ds], "DeepSeek leeg: geen tweede model", "\(l.modellen)")
      for m in [kimi, gpt] {
        l = NepLijn()
        a = try? await AltijdKluis.antwoord(route: .eigenTinfoil(model: m), systeem: "s", vraag: "Wat is 2 + 2?", kluis: nil, eigen: l, server: nil)
        kijk(l.modellen == [m] && a == "ok:\(m)", "eigen Tinfoil \(m): één keer je eigen model", "\(l.modellen)")
      }
      // Eigenschap (async): willekeurige vragen, opgeslagen modellen en getypt: altijd precies [DeepSeek].
      let aantal = max(40, w.aantal / 10)
      var eerste: String? = nil
      for i in 1...aantal {
        let m: String = w.kans.kies([ds, gpt, kimi, "x"])
        let v = w.kans.tekst("abc en daarna 1. 2. 3. \nvat samen eerst", 0...(w.kans.ja(0.05) ? 110_000 : 2_000))
        let getypt: String? = w.kans.ja(0.5) ? w.kans.tekst("wat is en daarna kort", 0...60) : nil
        let l = NepLijn([gpt: .success("niet dit model"), kimi: .success("niet dit model")])
        _ = try? await AltijdKluis.antwoord(route: .meloKluis(model: m), systeem: "s", vraag: v, getypt: getypt, kluis: l, eigen: nil, server: nil)
        if l.modellen != [ds] { eerste = "poging \(i): model \(m), vraag \(v.count) tekens, getypt \(getypt.debugDescription) → \(l.modellen)"; break }
      }
      asyncFouten.append(("antwoord: willekeurige vragen altijd één keer DeepSeek (\(aantal)×)", eerste))
    }

    // MARK: 4. DenkplekModel.maak
    print("4. DenkplekModel.maak")
    do {
      let meldLog = Log(), toestelLog = Log()
      let toestel: TaakModel = { _, _ in toestelLog.noteer("toestel"); return "van dit toestel" }
      let meld: @Sendable (String) -> Void = { meldLog.noteer($0) }
      let stappen: [(String, String, String)] = [
        ("Je bent Melo.", "Vat deze mail kort samen", "vat samen"), ("Je bent Melo.", "Zoek de factuur en daarna mail je hem", "en daarna"),
        ("Je bent Melo.", "Doe dit:\n1. a\n2. b\n3. c\n4. d", "genummerde lijst"),
        (String(repeating: "context ", count: 15_000), "kort", "lange context"), ("", "", "leeg")]
      for m in [ds, gpt, kimi] {
        let l = NepLijn([gpt: .success("niet dit model"), kimi: .success("niet dit model")])
        let model = DenkplekModel.maak(.meloKluis(model: m), kluis: l, eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)
        var antwoorden: [String] = []
        for (i, b, _) in stappen { antwoorden.append(await model(i, b)) }
        kijk(l.modellen == Array(repeating: ds, count: stappen.count), "Melo Cloud (\(m)), sterk Kimi: elke stap één keer DeepSeek", "\(l.modellen)")
        kijk(antwoorden.allSatisfy { $0 == "ok:\(ds)" }, "Melo Cloud (\(m)): elk antwoord van DeepSeek", "\(antwoorden)")
      }
      for (naam, r) in [("lege tekst", Result<String, KluisWeigering>.success("")), ("witruimte", .success("  \n"))] {
        let l = NepLijn([ds: r])
        let a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: l, eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Zoek de factuur en daarna mail je hem")
        kijk(l.modellen == [ds] && a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "DeepSeek \(naam): geen tweede model, het lege antwoord komt terug", "\(l.modellen) → \(a.debugDescription)")
      }
      let leegFout = NepLijn([ds: .failure(.leeg)])
      _ = await DenkplekModel.maak(.meloKluis(model: ds), kluis: leegFout, eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Vat samen")
      kijk(leegFout.modellen == [ds], "DeepSeek gooit .leeg: geen tweede model", "\(leegFout.modellen)")
      for m in [kimi, gpt] {
        let l = NepLijn()
        let a = await DenkplekModel.maak(.eigenTinfoil(model: m), kluis: nil, eigen: l, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Vat deze mail kort samen")
        kijk(l.modellen == [m] && a == "ok:\(m)", "eigen Tinfoil \(m): je eigen model", "\(l.modellen)")
      }
      kijk(toestelLog.n == 0, "het toestel is nooit gevraagd")
    }

    // MARK: 5. modelNaam en systeem
    // Bijgesteld 2 dec (opdracht "nooit een modelnaam": "nooit DeepSeek benoemen"): de weergave is "Melo Cloud" en de
    // systeemprompt noemt geen model meer (eerst "DeepSeek V4.1 Flash" en "Je draait nu op DeepSeek V4.1 Flash"). Het model
    // achter Melo Cloud blijft DeepSeek: dat toetsen secties 1 tot 4 met de ids.
    print("5. modelNaam en systeem")
    do {
      for (m, niveau) in [(kimi, "max"), (gpt, "pro"), (ds, "gezinplus"), (kimi, nil)] as [(String, String?)] {
        zetKeuze("kluis", model: m, niveau: niveau)
        kijk(AltijdKluis.modelNaam == "Melo Cloud", "Melo Cloud (opgeslagen \(m), niveau \(niveau ?? "-")): modelNaam Melo Cloud", AltijdKluis.modelNaam)
        let s = AltijdKluis.systeem
        kijk(s.contains("Melo Cloud"), "systeem (nl): noemt Melo Cloud", String(s.suffix(300)))
        let l = s.lowercased()
        kijk(!l.contains("deepseek") && !l.contains("gpt-oss") && !l.contains("kimi"), "systeem noemt DeepSeek, GPT-OSS en Kimi niet")
      }
      zetKeuze(nil)
      kijk(AltijdKluis.modelNaam == "Melo Cloud", "geen keuze (standaard Melo Cloud): Melo Cloud", AltijdKluis.modelNaam)
    }

    // MARK: 6. stilOpnieuw en pauzes
    print("6. stilOpnieuw en pauzes")
    do {
      kijk(Set(alle.map { "\($0)" }).count == 15, "opzet: vijftien gevallen")
      for wg in alle { kijk(wg.stilOpnieuw == isStil(wg), ".\(wg).stilOpnieuw == \(isStil(wg))") }
      kijk(KluisPoging.pauzes == [0.5, 1.5], "pauzes [0.5, 1.5]", "\(KluisPoging.pauzes)")
    }

    // MARK: 7. metHerkansing
    print("7. KluisPoging.metHerkansing")
    do {
      func fw(_ u: Uitkomst) -> KluisWeigering? { u.fout as? KluisWeigering }
      var u = await draai([.lukt], vernieuw: true)
      kijk(u.antwoord == "antwoord 1" && u.log == ["poging"], "lukt meteen: geen weg, geen wacht", "\(u.log)")
      for f in [KluisWeigering.onbereikbaar, .storing, .controleMislukt, .nietGecontroleerd] {
        u = await draai([.weiger(f), .lukt], vernieuw: false)
        kijk(u.antwoord == "antwoord 2" && u.fout == nil && u.log == ["poging", "weg", "wacht 0.5", "poging"], ".\(f) dan lukt: weg, wacht 0.5, antwoord", "\(u.log)")
        u = await draai([.weiger(f), .weiger(f), .lukt], vernieuw: true)
        kijk(u.antwoord == "antwoord 3" && u.log == ["poging", "weg", "wacht 0.5", "poging", "weg", "wacht 1.5", "poging"], ".\(f) twee keer dan lukt: derde poging, wacht 0.5 en 1.5", "\(u.log)")
        u = await draai([.weiger(f), .weiger(f), .weiger(f), .lukt], vernieuw: false)
        kijk(fw(u) == f && u.log.filter { $0 == "poging" }.count == 3 && u.log.count == 7, ".\(f) drie keer: de laatste fout, geen vierde poging", "\(u.log)")
      }
      u = await draai([.weiger(.onbereikbaar), .weiger(.storing), .weiger(.controleMislukt)], vernieuw: false)
      kijk(fw(u) == .controleMislukt && u.log.filter { $0 == "poging" }.count == 3, "drie verschillende stille fouten: de laatste fout", "\(u.log)")
      u = await draai([.weiger(.onbereikbaar), .weiger(.tegoedOp), .lukt], vernieuw: true)
      kijk(fw(u) == .tegoedOp && u.log == ["poging", "weg", "wacht 0.5", "poging"], "andere fout halverwege (.tegoedOp): stopt meteen", "\(u.log)")
      u = await draai([.weiger(.storing), .anders, .lukt], vernieuw: false)
      kijk(u.fout is URLError && u.log.filter { $0 == "poging" }.count == 2, "gewone fout halverwege: stopt meteen", "\(u.log)")
      let nooit: [KluisWeigering] = [.proefVol, .proefVoorbij, .tegoedOp, .modelNietInAbonnement, .teGroot, .traag, .teDruk, .sleutelFout, .leeg, .kimiOp]
      for f in nooit {
        u = await draai([.weiger(f), .lukt], vernieuw: true)
        kijk(fw(u) == f && u.log == ["poging"], ".\(f): nooit opnieuw (één poging, geen weg, geen wacht)", "\(u.log)")
      }
      u = await draai([.weiger(.geenPro), .lukt], vernieuw: false)
      kijk(fw(u) == .geenPro && u.log == ["poging"], ".geenPro zonder vernieuwBewijs: één poging", "\(u.log)")
      u = await draai([.weiger(.geenPro), .lukt], vernieuw: true)
      kijk(u.antwoord == "antwoord 2" && u.log == ["poging", "vernieuw", "poging"], ".geenPro met vernieuwBewijs: vernieuw, dan één nieuwe poging", "\(u.log)")
      u = await draai([.weiger(.geenPro), .weiger(.geenPro), .lukt], vernieuw: true)
      kijk(fw(u) == .geenPro && u.log == ["poging", "vernieuw", "poging"], ".geenPro twee keer: niet nog eens vernieuwen", "\(u.log)")
      u = await draai([.anders, .lukt], vernieuw: true)
      kijk(u.fout is URLError && u.log == ["poging"], "gewone fout (geen KluisWeigering): één poging", "\(u.log)")
      for f in alle {
        u = await draai([.verstuurd(f), .lukt], vernieuw: true)
        kijk(fw(u) == f && !(u.fout is KluisPoging.Verstuurd) && u.log == ["poging"],
             "Verstuurd(.\(f)): nooit opnieuw, naar buiten komt .\(f) zelf", "\(u.log) \(String(describing: u.fout))")
      }
      u = await draai([.weiger(.onbereikbaar), .verstuurd(.onbereikbaar), .lukt], vernieuw: false)
      kijk(fw(u) == .onbereikbaar && !(u.fout is KluisPoging.Verstuurd) && u.log.filter { $0 == "poging" }.count == 2, "Verstuurd in de tweede poging: stopt, de fout zelf", "\(u.log)")
      let v = KluisPoging.Verstuurd(.storing)
      kijk(v.fout == .storing, "Verstuurd bewaart de fout")

      // Eigenschap (async): willekeurige reeksen zonder .geenPro, tegen een eigen model van de regels.
      let soorten: [Stap] = [.lukt, .weiger(.onbereikbaar), .weiger(.storing), .weiger(.controleMislukt), .weiger(.nietGecontroleerd),
                             .weiger(.tegoedOp), .weiger(.teDruk), .weiger(.traag), .weiger(.leeg), .weiger(.sleutelFout),
                             .verstuurd(.onbereikbaar), .verstuurd(.tegoedOp), .anders]
      let aantal = max(100, w.aantal / 2)
      var eerste: String? = nil
      for _ in 1...aantal {
        let reeks = (0..<w.kans.geheel(1...5)).map { _ in w.kans.kies(soorten) }
        let vernieuw = w.kans.ja()
        // Eigen model.
        var log: [String] = [], stil = 0, uit: String? = nil, uitFout: String? = nil
        var i = 0
        loop: while true {
          log.append("poging")
          let s = i < reeks.count ? reeks[i] : .lukt
          switch s {
          case .lukt: uit = "antwoord \(i + 1)"; break loop
          case .anders: uitFout = "URLError"; break loop
          case .verstuurd(let f): uitFout = "\(f)"; break loop
          case .weiger(let f):
            if isStil(f) && stil < 2 { log += ["weg", "wacht \([0.5, 1.5][stil])"]; stil += 1; i += 1; continue loop }
            uitFout = "\(f)"; break loop
          }
        }
        let u = await draai(reeks, vernieuw: vernieuw)
        let echtFout: String? = u.fout.map { e in (e as? KluisWeigering).map { "\($0)" } ?? (e is URLError ? "URLError" : "\(e)") }
        if u.log != log || u.antwoord != uit || echtFout != uitFout {
          eerste = "reeks \(reeks), vernieuw \(vernieuw): log \(u.log) ≠ \(log), uitkomst \(u.antwoord ?? echtFout ?? "-") ≠ \(uit ?? uitFout ?? "-")"
          break
        }
      }
      asyncFouten.append(("metHerkansing: willekeurige reeksen volgen de regels (\(aantal)×)", eerste))
    }

    // MARK: 8. verstuurd(code)
    print("8. KluisPoging.verstuurd")
    do {
      let nogNiet: [URLError.Code] = [.cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .notConnectedToInternet, .secureConnectionFailed]
      for c in nogNiet { kijk(!KluisPoging.verstuurd(c), "\(c.rawValue): nog niet verstuurd (opnieuw mag)") }
      let wel: [URLError.Code] = [.timedOut, .networkConnectionLost, .cancelled, .badServerResponse, .unknown, .badURL, .cannotParseResponse,
                                  .zeroByteResource, .userCancelledAuthentication, .resourceUnavailable, .dataNotAllowed, .serverCertificateUntrusted]
      for c in wel { kijk(KluisPoging.verstuurd(c), "\(c.rawValue): misschien verstuurd (niet opnieuw)") }
      let nogNietRaw = Set(nogNiet.map(\.rawValue))
      w.eigenschap("verstuurd: alleen de vijf bekende codes zijn nog niet verstuurd") { g in
        let raw = g.ja(0.3) ? g.kies(Array(nogNietRaw)) : g.geheel(-3000...10)
        let c = URLError.Code(rawValue: raw)
        let r = KluisPoging.verstuurd(c)
        return r == !nogNietRaw.contains(raw) ? nil : "code \(raw) → \(r)"
      }
    }

    // MARK: 9. KluisWarm
    print("9. KluisWarm")
    do {
      let nu = Date(timeIntervalSince1970: 1_800_000_000)
      func bewijs(oud: TimeInterval, geslaagd: Bool = true, vertrouwd: Bool = true) -> KluisBewijs {
        KluisBewijs(gecontroleerd: nu.addingTimeInterval(-oud), geslaagd: geslaagd, vingerafdruk: "ab", vertrouwd: vertrouwd)
      }
      kijk(KluisWarm.marge == 300, "marge 300 s")
      kijk(KluisBewijs.geldig == 3600, "opzet: KluisBewijs.geldig 3600 s")
      kijk(KluisWarm.moetVernieuwen(nil, nu: nu), "geen bewijs: vernieuwen")
      kijk(KluisWarm.moetVernieuwen(bewijs(oud: 10, geslaagd: false), nu: nu), "mislukt bewijs: vernieuwen")
      kijk(KluisWarm.moetVernieuwen(bewijs(oud: 10, vertrouwd: false), nu: nu), "niet vertrouwd: vernieuwen")
      for (oud, verwacht) in [(0.0, false), (1, false), (1800, false), (3299, false), (3299.9, false), (3300, true), (3301, true), (3600, true), (86_400, true), (-1, true), (-3600, true)] {
        kijk(KluisWarm.moetVernieuwen(bewijs(oud: oud), nu: nu) == verwacht, "\(oud) s oud: \(verwacht ? "vernieuwen" : "nog goed")")
      }
      kijk(KluisWarm.wachtTot(nil, nu: nu) == 60, "wachtTot zonder bewijs: 60")
      kijk(KluisWarm.wachtTot(bewijs(oud: 0, geslaagd: false), nu: nu) == 60, "wachtTot mislukt bewijs: 60")
      for (oud, verwacht) in [(0.0, 3300.0), (1000, 2300), (3299, 1), (3300, 0), (3600, 0), (100_000, 0)] {
        let r = KluisWarm.wachtTot(bewijs(oud: oud), nu: nu)
        kijk(abs(r - verwacht) < 1e-6, "wachtTot \(oud) s oud: \(verwacht)", "\(r)")
      }
      w.eigenschap("KluisWarm: vernieuwen en wachten passen bij elkaar") { g in
        let oud = Double(g.geheel(-500_000...800_000)) / 100   // −5000 … 8000 s, op 0,01 s
        let geslaagd = g.ja(0.9), vertrouwd = g.ja(0.9)
        let b = bewijs(oud: oud, geslaagd: geslaagd, vertrouwd: vertrouwd)
        let moet = KluisWarm.moetVernieuwen(b, nu: nu)
        let verwachtMoet = !geslaagd || !vertrouwd || oud < 0 || oud >= 3300
        if moet != verwachtMoet { return "\(oud) s oud, geslaagd \(geslaagd), vertrouwd \(vertrouwd): moetVernieuwen \(moet)" }
        if geslaagd {
          let wt = KluisWarm.wachtTot(b, nu: nu), verwacht = max(0, 3300 - oud)
          if abs(wt - verwacht) > 1e-6 { return "\(oud) s oud: wachtTot \(wt) ≠ \(verwacht)" }
        } else if KluisWarm.wachtTot(b, nu: nu) != 60 { return "mislukt: wachtTot \(KluisWarm.wachtTot(b, nu: nu)) ≠ 60" }
        return nil
      }
    }

    // MARK: 10. Een weggevallen router: antwoord zonder melding
    print("10. Weggevallen router")
    do {
      for f in [KluisWeigering.onbereikbaar, .storing] {
        let meldLog = Log(), toestelLog = Log()
        let lijn = HerkansLijn([f])
        let a = await DenkplekModel.maak(.meloKluis(model: kimi), kluis: lijn, eigen: nil, server: nil, sterk: kimi,
                                         toestel: { _, _ in toestelLog.noteer("t"); return "toestel" }, meld: { meldLog.noteer($0) })("Je bent Melo.", "Zoek de factuur en daarna mail je hem")
        kijk(a == "ok:\(ds)", "takenmotor, eerste poging .\(f), tweede lukt: het antwoord komt terug", a.debugDescription)
        kijk(meldLog.n == 0, "takenmotor, .\(f): meld nooit aangeroepen", "\(meldLog.r)")
        kijk(toestelLog.n == 0, "takenmotor, .\(f): het toestel niet gevraagd")
        kijk(lijn.log.r == ["poging \(ds)", "weg", "wacht 0.5", "poging \(ds)"], "takenmotor, .\(f): verse router, pauze 0.5, dan DeepSeek", "\(lijn.log.r)")
        let chat = HerkansLijn([f, f])
        let c = try? await AltijdKluis.antwoord(route: .meloKluis(model: gpt), systeem: "s", vraag: "Wat is 2 + 2?", kluis: chat, eigen: nil, server: nil)
        kijk(c == "ok:\(ds)", "chat, twee keer .\(f) dan lukt: antwoord zonder fout", c ?? "fout")
      }
      let kapot = HerkansLijn([.onbereikbaar, .onbereikbaar, .onbereikbaar])
      do { _ = try await AltijdKluis.antwoord(route: .meloKluis(model: ds), systeem: "s", vraag: "v", kluis: kapot, eigen: nil, server: nil); kijk(false, "drie keer onbereikbaar: een fout") }
      catch { kijk((error as? KluisWeigering) == .onbereikbaar && kapot.log.r.filter { $0.hasPrefix("poging") }.count == 3, "drie keer onbereikbaar: .onbereikbaar na drie pogingen", "\(kapot.log.r)") }
    }

    // Async eigenschappen: met het zaad in de uitslag.
    for (naam, eerste) in asyncFouten { w.eigenschap(naam, aantal: 1) { _ in eerste } }

    AltijdKluis.toets = false
    for (k, v) in bewaard { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } }
    let w2 = w.klaar("kluisrust (willekeur)")
    print(fout == 0 ? "✓ kluisrust \(goed)/0 (zaad \(w.zaad))" : "kluisrust \(goed) goed, \(fout) fout (zaad \(w.zaad))")
    exit(fout == 0 && w2 == 0 ? 0 : 1)
  }
}

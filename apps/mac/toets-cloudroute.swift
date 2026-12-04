// Toets: de chat-route naar Melo Cloud betrouwbaar (2 dec 2026). Aparte toetsschrijver (docs/testen/TOETS-EERST.md), alleen
// vanuit de opdracht. Gebouwd met de echte AltijdKluis.swift, Denkplek.swift, DenkplekMelder.swift, EigenServer.swift en
// Talen.swift; zelfde bestand op de Mac en de iPhone (toets-cloudroute.sh kiest App/ of de hoofdmap).
// Geen netwerk (nep-KluisLijn in het geheugen), geen echte gegevens, geen venster, geen Keychain.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

// MARK: - Hulp

func json(_ o: Any) -> Data { try! JSONSerialization.data(withJSONObject: o) }
func keuze(_ content: Any?, finish: String? = nil) -> Data {
  var m: [String: Any] = ["role": "assistant"]
  if let content { m["content"] = content }
  var c: [String: Any] = ["index": 0, "message": m]
  if let finish { c["finish_reason"] = finish }
  return json(["id": "x", "choices": [c]])
}
func weigering(_ e: Error) -> KluisWeigering? { e as? KluisWeigering }

/// Een nep-KluisLijn: per model een vast antwoord of een fout; houdt modellen en berichten bij.
final class NepLijn: KluisLijn, @unchecked Sendable {
  private let slot = NSLock()
  private var _modellen: [String] = []
  private var _berichten: [[ChatBericht]] = []
  let gedrag: [String: Result<String, KluisWeigering>]
  init(_ gedrag: [String: Result<String, KluisWeigering>] = [:]) { self.gedrag = gedrag }
  var modellen: [String] { slot.withLock { _modellen } }
  var berichten: [[ChatBericht]] { slot.withLock { _berichten } }
  func controleer() async throws -> KluisBewijs {
    KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", vertrouwd: true)
  }
  func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
    slot.withLock { _modellen.append(model); _berichten.append(b) }
    switch gedrag[model] ?? .success("kluis:\(model)") {
    case .success(let t): return t
    case .failure(let e): throw e
    }
  }
}

final class Teller: @unchecked Sendable {
  private let slot = NSLock()
  private var _log: [String] = []
  private var _n = 0
  func noteer(_ s: String) { slot.withLock { _log.append(s) } }
  var log: [String] { slot.withLock { _log } }
  func plus() -> Int { slot.withLock { _n += 1; return _n } }
  var n: Int { slot.withLock { _n } }
}

final class Klant: Sendable { let nr: Int; init(_ nr: Int) { self.nr = nr } }
struct MaakFout: Error, Equatable {}

let gpt = "gpt-oss-120b", deepseek = "deepseek-v4-1-flash", kimi = "kimi-k3-1-pro"
let nieuw: [KluisWeigering] = [.leeg, .proefVol, .proefVoorbij, .modelNietInAbonnement, .teGroot, .teDruk, .storing, .traag]
let alle: [KluisWeigering] = [.nietGecontroleerd, .controleMislukt, .tegoedOp, .geenPro, .onbereikbaar, .sleutelFout, .kimiOp] + nieuw
let toestelZinnen = ["op je toestel", "on your device", "auf deinem gerät"]
func noemtToestel(_ z: String) -> Bool { let l = z.lowercased(); return toestelZinnen.contains { l.contains($0) } }

/// Eigen trim (alleen spatie, tab, regeleinde): niet de code van de app.
func trimEigen(_ s: String) -> String {
  let wit: Set<Character> = [" ", "\t", "\n", "\r", "\r\n"]
  var a = Array(s)
  while let f = a.first, wit.contains(f) { a.removeFirst() }
  while let l = a.last, wit.contains(l) { a.removeLast() }
  return String(a)
}

@main struct ToetsCloudroute {
  static func main() async {
    UserDefaults.standard.removeObject(forKey: "denkplek")
    UserDefaults.standard.removeObject(forKey: "kluisNiveau")
    AltijdKluis.toets = true
    var w = Willekeur()

    // MARK: 1. EigenServer.leesKeuze
    print("1. EigenServer.leesKeuze")
    do {
      let a = EigenServer.leesKeuze(keuze("  Hallo daar \n", finish: "stop"))
      kijk(a?.tekst == "Hallo daar" && a?.afgekapt == false, "gewone tekst: getrimd, niet afgekapt", "\(String(describing: a))")
      let b = EigenServer.leesKeuze(keuze("Half antwoord", finish: "length"))
      kijk(b?.tekst == "Half antwoord" && b?.afgekapt == true, "finish_reason length: afgekapt", "\(String(describing: b))")
      for (naam, c) in [("leeg", "" as Any), ("witruimte", "  \n\t " as Any), ("null", NSNull() as Any)] {
        let r = EigenServer.leesKeuze(keuze(c, finish: "length"))
        kijk(r != nil && r?.tekst == "" && r?.afgekapt == true, "content \(naam) + length: tekst \"\" (niet nil), afgekapt", "\(String(describing: r))")
      }
      let zonder = EigenServer.leesKeuze(keuze(nil, finish: "stop"))
      kijk(zonder != nil && zonder?.tekst == "" && zonder?.afgekapt == false, "content ontbreekt: tekst \"\"", "\(String(describing: zonder))")
      let geenFinish = EigenServer.leesKeuze(keuze("x"))
      kijk(geenFinish?.afgekapt == false, "zonder finish_reason: niet afgekapt")
      let anders = EigenServer.leesKeuze(keuze("x", finish: "tool_calls"))
      kijk(anders?.afgekapt == false, "finish_reason tool_calls: niet afgekapt")
      for (naam, d) in [("geen JSON", Data("Bad Gateway".utf8)), ("lege data", Data()), ("{}", json([String: Any]())),
                        ("choices leeg", json(["choices": [Any]()])), ("choices[0] zonder message", json(["choices": [["finish_reason": "stop"]]])),
                        ("fout van de relay", json(["fout": "kluis"])), ("JSON-lijst", json([1, 2])),
                        ("message geen object", json(["choices": [["message": "hoi"]]]))] {
        kijk(EigenServer.leesKeuze(d) == nil, "geen chat-antwoord (\(naam)): nil")
      }
      let lang = String(repeating: "woord ", count: 20_000)
      kijk(EigenServer.leesKeuze(keuze(lang))?.tekst.count == lang.count - 1, "heel lang: heel, getrimd")
      for t in ["Guten Tag, wie geht's?", "Bonjour à tous", "¿Qué tal?", "こんにちは", "Prima 👍🏽"] {
        kijk(EigenServer.leesKeuze(keuze(" " + t + " "))?.tekst == t, "andere taal/tekens: \(t)")
      }
      kijk(EigenServer.leesAntwoord(keuze(" OK ")) == "OK", "leesAntwoord blijft: tekst")
      kijk(EigenServer.leesAntwoord(keuze("", finish: "length")) == nil && EigenServer.leesAntwoord(keuze(NSNull())) == nil, "leesAntwoord blijft: nil bij lege tekst")
      w.eigenschap("leesKeuze: tekst getrimd, afgekapt alleen bij length") { g in
        let kern = g.tekst("abcxyzéëß €12,50 ", 0...40)
        let rand1 = g.tekst(" \n\t", 0...4), rand2 = g.tekst(" \n\t", 0...4)
        let fin: String? = g.kies(["stop", "length", "tool_calls", "content_filter", nil])
        let leegSoort = g.geheel(0...5)   // 0: ontbreekt, 1: null, anders tekst
        let content: Any? = leegSoort == 0 ? nil : leegSoort == 1 ? (NSNull() as Any) : ((rand1 + kern + rand2) as Any)
        let verwacht = leegSoort <= 1 ? "" : trimEigen(rand1 + kern + rand2)
        guard let r = EigenServer.leesKeuze(keuze(content, finish: fin)) else { return "nil voor \(String(describing: content)) \(String(describing: fin))" }
        if r.tekst != verwacht { return "tekst \(r.tekst.debugDescription) ≠ \(verwacht.debugDescription)" }
        if r.afgekapt != (fin == "length") { return "afgekapt \(r.afgekapt) bij \(String(describing: fin))" }
        return nil
      }
    }

    // MARK: 2. KluisAntwoord.lees
    print("2. KluisAntwoord.lees")
    do {
      func lees(_ d: Data) -> Result<String, Error> { Result { try KluisAntwoord.lees(d) } }
      kijk((try? lees(keuze(" Hoi ", finish: "stop")).get()) == "Hoi", "gewone tekst")
      for (naam, d) in [("content \"\" + length (denkend model)", keuze("", finish: "length")), ("content null + length", keuze(NSNull(), finish: "length")),
                        ("content ontbreekt", keuze(nil, finish: "stop")), ("alleen witruimte", keuze(" \n ", finish: "stop"))] {
        if case .failure(let e) = lees(d) { kijk(weigering(e) == .leeg, "\(naam): .leeg, niet .onbereikbaar", "\(e)") }
        else { kijk(false, "\(naam): gooit .leeg") }
      }
      for (naam, d) in [("geen JSON", Data("<html>502</html>".utf8)), ("lege body", Data()), ("geen choices", json(["fout": "kluis"])),
                        ("choices leeg", json(["choices": [Any]()]))] {
        if case .failure(let e) = lees(d) { kijk(weigering(e) == .onbereikbaar, "\(naam): .onbereikbaar", "\(e)") }
        else { kijk(false, "\(naam): gooit .onbereikbaar") }
      }
      let zin = KluisAntwoord.afgekaptZin
      kijk(!zin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && zin.count < 300, "afgekaptZin: kort en niet leeg")
      let af = try? lees(keuze("Eerste helft van het antwoord", finish: "length")).get()
      kijk(af == "Eerste helft van het antwoord\n\n" + zin, "afgekapt met tekst: tekst + witregel + afgekaptZin", af.debugDescription)
      kijk(af?.hasPrefix("Eerste helft van het antwoord") == true, "afgekapt: begint met de tekst")
      w.eigenschap("KluisAntwoord.lees: tekst, .leeg of tekst + afgekaptZin") { g in
        let kern = g.ja(0.2) ? "" : g.tekst("abcdeéëXYZ 1234.,", 1...30)
        let fin: String = g.kies(["stop", "length"])
        let r = Result { try KluisAntwoord.lees(keuze(" " + kern + " ", finish: fin)) }
        let t = trimEigen(kern)
        switch r {
        case .success(let a):
          if t.isEmpty { return "leeg gaf \(a.debugDescription)" }
          let verwacht = fin == "length" ? t + "\n\n" + KluisAntwoord.afgekaptZin : t
          return a == verwacht ? nil : "\(a.debugDescription) ≠ \(verwacht.debugDescription)"
        case .failure(let e):
          return t.isEmpty && weigering(e) == .leeg ? nil : "\(kern.debugDescription)/\(fin): fout \(e)"
        }
      }
    }

    // MARK: 3 + 4. Gevallen en foutCode
    print("3/4. Gevallen en foutCode")
    do {
      kijk(Set(alle.map { "\($0)" }).count == 15, "vijftien verschillende gevallen (met .traag)")
      kijk(KluisWeigering.foutCode(json(["fout": "kimi-dag-op"])) == "kimi-dag-op", "foutCode leest \"fout\"")
      kijk(KluisWeigering.foutCode(json(["fout": "model-niet-in-abonnement", "extra": 1])) == "model-niet-in-abonnement", "foutCode met extra velden")
      kijk(KluisWeigering.foutCode(json(["error": "x"])) == nil, "geen \"fout\": nil")
      kijk(KluisWeigering.foutCode(Data("Bad Gateway".utf8)) == nil && KluisWeigering.foutCode(Data()) == nil, "geen JSON: nil")
      kijk(KluisWeigering.foutCode(json(["fout": 402])) == nil, "\"fout\" geen tekst: nil")
      kijk(KluisWeigering.foutCode(json(["a": ["fout": "x"]])) == nil, "niet plat (genest): nil")
      kijk(KluisWeigering.foutCode(keuze("hoi")) == nil, "een chat-antwoord: nil")
    }

    // MARK: 5. van(status:fout:eigen:)
    print("5. KluisWeigering.van")
    do {
      KluisWeigering.proefReden = { nil }
      let relay: [(Int, String?, KluisWeigering?)] = [
        (200, nil, nil), (204, nil, nil), (299, "kluis", nil), (401, nil, .geenPro), (401, "geen-pro", .geenPro), (402, nil, .tegoedOp),
        (403, "model-niet-in-abonnement", .modelNietInAbonnement), (403, nil, .geenPro), (403, "iets", .geenPro), (413, nil, .teGroot),
        (429, "kimi-dag-op", .kimiOp), (429, nil, .teDruk), (429, "iets", .teDruk), (503, "teller-druk", .teDruk), (502, "kluis", .storing),
        (400, "kluis-adres", .onbereikbaar), (400, nil, .onbereikbaar), (404, nil, .onbereikbaar), (500, nil, .onbereikbaar),
        (502, nil, .onbereikbaar), (502, "anders", .onbereikbaar), (503, nil, .onbereikbaar), (504, nil, .onbereikbaar),
        (504, "kluis-traag", .traag), (504, "anders", .onbereikbaar), (300, nil, .onbereikbaar), (199, nil, .onbereikbaar),
        (0, nil, .onbereikbaar), (-1, nil, .onbereikbaar)]
      for (s, f, v) in relay {
        let r = KluisWeigering.van(status: s, fout: f, eigen: false)
        kijk(r == v, "relay \(s) \(f ?? "-") → \(v.map { "\($0)" } ?? "nil")", "kreeg \(r.map { "\($0)" } ?? "nil")")
      }
      let eigen: [(Int, String?, KluisWeigering?)] = [
        (200, nil, nil), (250, nil, nil), (401, nil, .sleutelFout), (402, nil, .sleutelFout), (403, "model-niet-in-abonnement", .sleutelFout),
        (413, nil, .teGroot), (429, "kimi-dag-op", .teDruk), (429, nil, .teDruk), (500, nil, .onbereikbaar), (502, "kluis", .onbereikbaar),
        (503, "teller-druk", .onbereikbaar), (504, "kluis-traag", .onbereikbaar), (400, nil, .onbereikbaar), (0, nil, .onbereikbaar)]
      for (s, f, v) in eigen {
        let r = KluisWeigering.van(status: s, fout: f, eigen: true)
        kijk(r == v, "eigen sleutel \(s) \(f ?? "-") → \(v.map { "\($0)" } ?? "nil")", "kreeg \(r.map { "\($0)" } ?? "nil")")
      }
      KluisWeigering.proefReden = { "vol" }
      kijk(KluisWeigering.van(status: 401, fout: nil, eigen: false) == .proefVol, "401 met proefReden vol → .proefVol")
      kijk(KluisWeigering.van(status: 401, fout: nil, eigen: true) == .sleutelFout, "eigen sleutel: proefReden telt niet")
      KluisWeigering.proefReden = { "proef-voorbij" }
      kijk(KluisWeigering.van(status: 401, fout: nil, eigen: false) == .proefVoorbij, "401 met proefReden proef-voorbij → .proefVoorbij")
      kijk(KluisWeigering.van(status: 401, fout: nil, eigen: true) == .sleutelFout, "eigen sleutel: proef-voorbij telt niet")
      KluisWeigering.proefReden = { "iets anders" }
      kijk(KluisWeigering.van(status: 401, fout: nil, eigen: false) == .geenPro, "onbekende proefReden: .geenPro")
      KluisWeigering.proefReden = { nil }

      // Eigen tabel als woordenboek, los van de code van de app.
      let relayTabel: [String: KluisWeigering] = ["401": .geenPro, "402": .tegoedOp, "403": .geenPro, "403/model-niet-in-abonnement": .modelNietInAbonnement,
        "413": .teGroot, "429": .teDruk, "429/kimi-dag-op": .kimiOp, "503/teller-druk": .teDruk, "502/kluis": .storing, "504/kluis-traag": .traag]
      let eigenTabel: [String: KluisWeigering] = ["401": .sleutelFout, "402": .sleutelFout, "403": .sleutelFout, "413": .teGroot, "429": .teDruk]
      let codes = ["kimi-dag-op", "model-niet-in-abonnement", "teller-druk", "kluis", "kluis-adres", "kluis-traag", "geen-pro", "x"]
      w.eigenschap("van: elke status en fout volgens de tabel") { g in
        let s = g.ja(0.6) ? g.kies([200, 201, 299, 400, 401, 402, 403, 404, 413, 429, 500, 502, 503, 504]) : g.geheel(-5...700)
        let f: String? = g.ja(0.3) ? nil : g.kies(codes)
        let e = g.ja()
        let tabel = e ? eigenTabel : relayTabel
        let verwacht: KluisWeigering? = (200...299).contains(s) ? nil : (f.flatMap { tabel["\(s)/\($0)"] } ?? tabel["\(s)"] ?? .onbereikbaar)
        let r = KluisWeigering.van(status: s, fout: f, eigen: e)
        return r == verwacht ? nil : "status \(s), fout \(f ?? "nil"), eigen \(e): \(r.map { "\($0)" } ?? "nil") ≠ \(verwacht.map { "\($0)" } ?? "nil")"
      }
    }

    // MARK: 6. verseLijn
    print("6. verseLijn")
    for k in alle { kijk(k.verseLijn == (k == .onbereikbaar || k == .storing), "\(k).verseLijn = \(k == .onbereikbaar || k == .storing)") }

    // MARK: 7. Zinnen
    print("7. Zinnen (Melo Cloud aan)")
    do {
      kijk(AltijdKluis.aan, "AltijdKluis.aan met toets en zonder keuze")
      for k in alle {
        kijk(!k.zin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(k).zin niet leeg")
        kijk(!noemtToestel(k.zin), "\(k).zin noemt het toestel niet", k.zin)
        kijk(!noemtToestel(AltijdKluis.zin(k)), "AltijdKluis.zin(\(k)) noemt het toestel niet", AltijdKluis.zin(k))
      }
      kijk(!noemtToestel(AltijdKluis.zin(URLError(.timedOut))) && !AltijdKluis.zin(URLError(.timedOut)).isEmpty, "andere fout: een zin zonder toestel")
      let zinnen = nieuw.map { AltijdKluis.zin($0) }
      kijk(Set(zinnen).count == nieuw.count, "AltijdKluis.zin: de nieuwe gevallen hebben elk een eigen zin", "\(zinnen)")
      kijk(!zinnen.contains(AltijdKluis.fout), "AltijdKluis.zin: geen van de nieuwe is AltijdKluis.fout")
      let eigenZinnen = nieuw.map(\.zin)
      kijk(Set(eigenZinnen).count == nieuw.count, ".zin: de nieuwe gevallen elk een eigen zin", "\(eigenZinnen)")
      kijk(!eigenZinnen.contains(AltijdKluis.fout), ".zin: geen van de nieuwe is AltijdKluis.fout")
      kijk(AltijdKluis.zin(KluisWeigering.geenPro) != AltijdKluis.zin(KluisWeigering.tegoedOp), "geenPro en tegoedOp blijven verschillend")
    }

    // MARK: 8. De takenmotor (DenkplekModel.maak)
    print("8. DenkplekModel.maak")
    do {
      final class Zinnen: @unchecked Sendable { var z: [String] = [] }
      let vlag = Teller()
      let toestel: TaakModel = { _, _ in _ = vlag.plus(); return "van dit toestel" }
      let zinnen = Zinnen()
      let meld: @Sendable (String) -> Void = { zinnen.z.append($0) }
      let plek = Denkplek.meloKluis(model: deepseek)
      do {
        let lijn = NepLijn([deepseek: .failure(.onbereikbaar), gpt: .failure(.onbereikbaar), kimi: .failure(.onbereikbaar)])
        let a = await DenkplekModel.maak(plek, kluis: lijn, eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("Je bent Melo.", "Hoe laat gaat de trein?")
        kijk(vlag.n == 0 && a != "van dit toestel", "onbereikbaar: het toestel wordt niet gevraagd")
        kijk(!zinnen.z.isEmpty && zinnen.z.allSatisfy { !$0.lowercased().contains("toestel") }, "onbereikbaar: meld zonder \"toestel\"", "\(zinnen.z)")
      }
      // 2 dec ("dit moet sws naar deepseek"): ook een makkelijke stap (was GPT-OSS) of een stap met stappen (was Kimi)
      // gaat meteen naar DeepSeek; GPT-OSS en Kimi worden niet gevraagd, ook niet als ze zouden weigeren.
      for (naam, bericht, eerst) in [("GPT-OSS", "Vat deze mail kort samen", gpt), ("Kimi", "Zoek de factuur en daarna mail je hem", kimi)] {
        for wg in [KluisWeigering.leeg, .modelNietInAbonnement] {
          let lijn = NepLijn([eerst: .failure(wg)])
          let a = await DenkplekModel.maak(plek, kluis: lijn, eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("Je bent Melo.", bericht)
          kijk(lijn.modellen == [deepseek] && a == "kluis:\(deepseek)",
               "\(naam)-stap (zou .\(wg) gooien): niet gevraagd, meteen DeepSeek", "\(lijn.modellen) → \(a)")
        }
      }
      kijk(vlag.n == 0, "het toestel is nooit gevraagd")
    }

    // MARK: 9. AltijdKluis.antwoord
    print("9. AltijdKluis.antwoord")
    do {
      let plek = Denkplek.meloKluis(model: deepseek)
      let geschiedenis = String(repeating: "Gebruiker: iets over de factuur van Jansen BV. Melo: zoekresultaten voor iets. ", count: 260)
      let lang = geschiedenis + "\n\nWat is 2 + 2?"
      kijk(lang.count >= 20_000, "de vraag-tekst is minstens 20.000 tekens")
      // Sinds 2 dec: altijd DeepSeek V4.1 Flash, wat je ook typt (was: kort → GPT-OSS, stappen → Kimi).
      // Kort getypt in een lange vraag: DeepSeek.
      var lijn = NepLijn()
      var a = try? await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: lang, getypt: "Wat is 2 + 2?", kluis: lijn, eigen: nil, server: nil)
      kijk(lijn.modellen == [deepseek] && a == "kluis:\(deepseek)", "kort getypt, lange vraag: één vraag aan DeepSeek", "\(lijn.modellen)")
      // Getypte stappenvraag: ook DeepSeek.
      lijn = NepLijn()
      a = try? await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: "Zoek de factuur en daarna mail je hem", getypt: "Zoek de factuur en daarna mail je hem", kluis: lijn, eigen: nil, server: nil)
      kijk(lijn.modellen == [deepseek], "getypte stappenvraag: DeepSeek, geen Kimi", "\(lijn.modellen)")
      // 3 dec (tester: alleen herkende tekst): een foto gaat zelf mee, als image_url bij de laatste vraag, naar het model van
      // het abonnement; zonder foto blijft het formaat precies gewoon tekst.
      lijn = NepLijn()
      let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3])
      _ = try? await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: "Wat staat hierop?", eerder: [.gebruiker("hoi"), ChatBericht(role: "assistant", content: "hallo")],
                                          beelden: [jpeg], kluis: lijn, eigen: nil, server: nil)
      let laatste = lijn.berichten.first?.last
      kijk(lijn.modellen == [deepseek] && laatste?.beelden == [jpeg] && laatste?.content == "Wat staat hierop?", "foto: één vraag aan het model van het abonnement, foto bij de laatste vraag", "\(lijn.modellen)")
      kijk(lijn.berichten.first?.dropLast().allSatisfy { $0.beelden.isEmpty } == true, "foto alleen bij de laatste vraag, niet in het gesprek ervoor")
      // Weigert de kluis de foto (storing, te groot), dan dezelfde vraag zonder foto: nooit slechter dan zonder foto.
      final class FotoWeiger: KluisLijn, @unchecked Sendable {
        var vragen: [[ChatBericht]] = []
        func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", vertrouwd: true) }
        func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
          vragen.append(b); if b.last?.beelden.isEmpty == false { throw KluisWeigering.storing }; return "zonder foto"
        }
      }
      let weiger = FotoWeiger()
      let terugval = try? await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: "Wat staat hierop?", beelden: [jpeg], kluis: weiger, eigen: nil, server: nil)
      kijk(terugval == "zonder foto" && weiger.vragen.count == 2 && weiger.vragen[1].allSatisfy { $0.beelden.isEmpty }, "foto geweigerd: dezelfde vraag zonder foto", "\(String(describing: terugval))")
      final class GeenPro: KluisLijn, @unchecked Sendable {
        var n = 0
        func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", vertrouwd: true) }
        func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String { n += 1; throw KluisWeigering.tegoedOp }
      }
      let gp = GeenPro()
      do { _ = try await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: "x", beelden: [jpeg], kluis: gp, eigen: nil, server: nil); kijk(false, "tegoed op verwacht") }
      catch { kijk((error as? KluisWeigering) == .tegoedOp && gp.n == 1, "foto en tegoed op: één vraag, de weigering gaat door", "\(error) \(gp.n)") }
      let metFoto = String(decoding: try! JSONEncoder().encode(ChatBericht(role: "user", content: "kijk", beelden: [jpeg])), as: UTF8.self)
      let delen = ((try? JSONSerialization.jsonObject(with: Data(metFoto.utf8))) as? [String: Any])?["content"] as? [[String: Any]] ?? []
      let tekstDeel = delen.first, beeldDeel = delen.dropFirst().first
      kijk(delen.count == 2 && tekstDeel?["type"] as? String == "text" && tekstDeel?["text"] as? String == "kijk"
           && beeldDeel?["type"] as? String == "image_url"
           && (beeldDeel?["image_url"] as? [String: Any])?["url"] as? String == "data:image/jpeg;base64," + jpeg.base64EncodedString(),
           "foto: content als tekst plus image_url (data-URL)", metFoto)
      let zonder = String(decoding: try! JSONEncoder().encode(ChatBericht.gebruiker("kijk")), as: UTF8.self)
      let zonderJSON = (try? JSONSerialization.jsonObject(with: Data(zonder.utf8))) as? [String: String]
      kijk(zonderJSON == ["role": "user", "content": "kijk"], "zonder foto: precies het oude formaat (content is tekst)", zonder)
      let terug = try? JSONDecoder().decode(ChatBericht.self, from: Data(zonder.utf8))
      kijk(terug == ChatBericht.gebruiker("kijk"), "lezen blijft werken")
      // 3 dec: zoeken in de kluis (Tinfoil web_search_options): altijd het model van het abonnement, en de bronnen uit url_citation.
      lijn = NepLijn()
      _ = try? await KluisZoeken.$opWeb.withValue(true) { try await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: "nieuws", getypt: "Wat is het nieuws?", kluis: lijn, eigen: nil, server: nil) }
      kijk(lijn.modellen == [deepseek], "zoeken in de kluis: één vraag aan het model van het abonnement", "\(lijn.modellen)")
      let citaten = Data(#"{"choices":[{"message":{"content":"x","annotations":[{"type":"url_citation","url_citation":{"url":"https://nos.nl/a","title":"A"}},{"type":"iets","url":"https://boos.example"},{"type":"url_citation","url":"https://nos.nl/b"}]}}]}"#.utf8)
      kijk(KluisZoeken.adressen(uit: citaten) == ["https://nos.nl/a", "https://nos.nl/b"], "bronnen: alleen url_citation", "\(KluisZoeken.adressen(uit: citaten))")
      kijk(KluisZoeken.adressen(uit: Data(#"{"choices":[{"message":{"content":"x"}}]}"#.utf8)).isEmpty, "zonder aantekeningen: geen bronnen")
      let bronDoos = KluisZoeken.Bronnen(); bronDoos.voeg(["https://a"]); bronDoos.voeg(["https://b"])
      kijk(bronDoos.urls == ["https://a", "https://b"] && !KluisZoeken.opWeb, "bronnen verzamelen; buiten withValue staat zoeken uit")
      // Zonder getypt: naar de vraag.
      lijn = NepLijn()
      _ = try? await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: lang, kluis: lijn, eigen: nil, server: nil)
      kijk(lijn.modellen == [deepseek], "zonder getypt, lange vraag: DeepSeek", "\(lijn.modellen)")
      lijn = NepLijn()
      _ = try? await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: "Wat is 2 + 2?", kluis: lijn, eigen: nil, server: nil)
      kijk(lijn.modellen == [deepseek], "zonder getypt, korte vraag: DeepSeek", "\(lijn.modellen)")
      // Berichten: system + eerder + user.
      let eerder = [ChatBericht(role: "user", content: "Hoi"), ChatBericht(role: "assistant", content: "Hallo!"), ChatBericht(role: "user", content: "En morgen?")]
      lijn = NepLijn()
      _ = try? await AltijdKluis.antwoord(route: plek, systeem: "SYS", vraag: "Wat is 2 + 2?", getypt: "Wat is 2 + 2?", eerder: eerder, kluis: lijn, eigen: nil, server: nil)
      kijk(lijn.berichten.first == [.systeem("SYS")] + eerder + [.gebruiker("Wat is 2 + 2?")], "berichten: system, eerder, user", "\(lijn.berichten.first ?? [])")
      lijn = NepLijn()
      _ = try? await AltijdKluis.antwoord(route: .eigenTinfoil(model: kimi), systeem: "SYS", vraag: "v", getypt: "v", eerder: eerder, kluis: nil, eigen: lijn, server: nil)
      kijk(lijn.berichten.first == [.systeem("SYS")] + eerder + [.gebruiker("v")] && lijn.modellen == [kimi], "eigen Tinfoil: ook system, eerder, user")
      // GPT-OSS en Kimi worden nooit gevraagd (2 dec), ook niet als ze zouden weigeren of leeg zijn: één vraag aan DeepSeek.
      for (naam, eerst, getypt, r) in [("GPT-OSS .leeg", gpt, "Wat is 2 + 2?", Result<String, KluisWeigering>.failure(.leeg)),
                                       ("GPT-OSS .modelNietInAbonnement", gpt, "Wat is 2 + 2?", .failure(.modelNietInAbonnement)),
                                       ("GPT-OSS lege tekst", gpt, "Wat is 2 + 2?", .success("  \n")),
                                       ("Kimi .kimiOp", kimi, "Eerst dit en daarna dat", .failure(.kimiOp)),
                                       ("Kimi .leeg", kimi, "Eerst dit en daarna dat", .failure(.leeg)),
                                       ("Kimi .modelNietInAbonnement", kimi, "Eerst dit en daarna dat", .failure(.modelNietInAbonnement)),
                                       ("Kimi lege tekst", kimi, "Eerst dit en daarna dat", .success(""))] {
        let l = NepLijn([eerst: r])
        let x = try? await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: getypt, getypt: getypt, kluis: l, eigen: nil, server: nil)
        kijk(l.modellen == [deepseek] && x == "kluis:\(deepseek)" && !l.modellen.contains(eerst), "\(naam): niet gevraagd, één vraag aan DeepSeek", "\(l.modellen) → \(x ?? "fout")")
      }
      // Het standaardmodel zelf leeg: .leeg.
      do {
        let l = NepLijn([gpt: .failure(.leeg), deepseek: .failure(.leeg)])
        do { _ = try await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: "Wat is 2 + 2?", getypt: "Wat is 2 + 2?", kluis: l, eigen: nil, server: nil); kijk(false, "standaardmodel .leeg: gooit .leeg") }
        catch { kijk(weigering(error) == .leeg, "GPT-OSS en DeepSeek leeg: gooit .leeg", "\(error)") }
        let l2 = NepLijn([deepseek: .failure(.leeg)])
        let middel = String(repeating: "Hoe zit het met de huur van dit huis? ", count: 50)   // ~1.900 tekens, geen stappen
        do { _ = try await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: middel, getypt: middel, kluis: l2, eigen: nil, server: nil); kijk(false, "alleen DeepSeek .leeg: gooit .leeg") }
        catch { kijk(weigering(error) == .leeg && l2.modellen.allSatisfy { $0 == deepseek }, "alleen DeepSeek, en die is leeg: gooit .leeg", "\(error) \(l2.modellen)") }
      }
      // Andere weigeringen (nu van DeepSeek, het enige model): door als fout, geen stille terugval, geen tweede vraag.
      for wg in [KluisWeigering.tegoedOp, .geenPro, .teDruk, .teGroot, .onbereikbaar, .storing, .proefVol, .proefVoorbij, .traag, .sleutelFout] {
        let l = NepLijn([deepseek: .failure(wg)])
        do { _ = try await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: "Wat is 2 + 2?", getypt: "Wat is 2 + 2?", kluis: l, eigen: nil, server: nil); kijk(false, "DeepSeek .\(wg): een fout") }
        catch { kijk(weigering(error) == wg && l.modellen == [deepseek], "DeepSeek .\(wg): gaat door als fout, geen tweede vraag", "\(error) \(l.modellen)") }
      }
      // Eigenschap: de keuze hangt alleen af van wat je typte.
      final class Doos: @unchecked Sendable { var paren: [(String, Int, String)] = [] }
      let doos = Doos()
      w.eigenschap("met getypt: de vraag-tekst verandert de modelkeuze niet", aantal: 60) { g in
        let getypt = g.kies(["Wat is 2 + 2?", "Hoe laat is het in Tokio?", "Eerst de mail en daarna de agenda", "Vat dit samen",
                             "Schrijf een gedicht", String(repeating: "lang ", count: 400)])
        let rommel = g.tekst("abc en daarna eerst \n1. 2. 3. zoek", 0...25_000)
        doos.paren.append((getypt, rommel.count, rommel))
        return nil
      }
      var eersteKeus: [String: String] = [:]
      var mis: String?
      for (getypt, _, rommel) in doos.paren {
        let l = NepLijn()
        _ = try? await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: rommel + "\n" + getypt, getypt: getypt, kluis: l, eigen: nil, server: nil)
        let m = l.modellen.first ?? "-"
        if let oud = eersteKeus[getypt], oud != m, mis == nil { mis = "\(getypt.prefix(30)): \(oud) en \(m) (vraag \(rommel.count) tekens)" }
        eersteKeus[getypt] = m
      }
      kijk(mis == nil, "met getypt: zelfde eerste model, wat er ook in de vraag staat (zaad \(w.zaad))", mis ?? "")
      // Eigenschap: de berichten zijn altijd system + eerder + user.
      final class Gev: @unchecked Sendable { var lijst: [[ChatBericht]] = [] }
      let gev = Gev()
      w.eigenschap("berichten-volgorde (gegenereerd)", aantal: 40) { g in
        gev.lijst.append((0..<g.geheel(0...8)).map { i in ChatBericht(role: i % 2 == 0 ? "user" : "assistant", content: g.tekst("abc xyz?", 1...20)) })
        return nil
      }
      var volgordeGoed = true
      for e in gev.lijst {
        let l = NepLijn()
        _ = try? await AltijdKluis.antwoord(route: plek, systeem: "S", vraag: "V", getypt: "V", eerder: e, kluis: l, eigen: nil, server: nil)
        if l.berichten.first != [.systeem("S")] + e + [.gebruiker("V")] { volgordeGoed = false }
      }
      kijk(volgordeGoed, "willekeurige eerder-lijsten: altijd system + eerder + user (zaad \(w.zaad))")
    }

    // MARK: 10. geschiedenis
    print("10. AltijdKluis.geschiedenis")
    do {
      kijk(AltijdKluis.geschiedenis([]).isEmpty, "leeg: leeg")
      kijk(AltijdKluis.geschiedenis([(true, ""), (false, "  \n ")]).isEmpty, "alleen leeg en witruimte: leeg")
      let g1 = AltijdKluis.geschiedenis([(true, "Hoi"), (false, ""), (false, "Hallo!"), (true, "En morgen?")])
      kijk(g1 == [ChatBericht(role: "user", content: "Hoi"), ChatBericht(role: "assistant", content: "Hallo!"), ChatBericht(role: "user", content: "En morgen?")],
           "oudste eerst, rollen goed, lege weg", "\(g1)")
      let dertig = (1...30).map { (ik: $0 % 2 == 1, tekst: "bericht \($0)") }
      let g2 = AltijdKluis.geschiedenis(dertig)
      kijk(g2.count == 20 && g2.first?.content == "bericht 11" && g2.last?.content == "bericht 30", "30 berichten: de laatste 20", "\(g2.count)")
      let g3 = AltijdKluis.geschiedenis(dertig, berichten: 3)
      kijk(g3.map(\.content) == ["bericht 28", "bericht 29", "bericht 30"], "berichten: 3")
      let g4 = AltijdKluis.geschiedenis([(true, String(repeating: "a", count: 10)), (false, String(repeating: "b", count: 10)), (true, String(repeating: "c", count: 10))], tekens: 25)
      kijk(g4.map(\.content) == [String(repeating: "b", count: 10), String(repeating: "c", count: 10)], "tekens: de oudste valt eerst weg", "\(g4.map(\.content))")
      let g5 = AltijdKluis.geschiedenis([(true, "kort"), (false, String(repeating: "x", count: 50))], tekens: 20)
      kijk(g5.count == 1 && g5[0].content.count == 20 && g5[0].role == "assistant", "nieuwste alleen te lang: alleen dat, ingekort tot 20", "\(g5)")
      let g6 = AltijdKluis.geschiedenis([(true, "Grüß dich"), (false, "¡Hola! ¿Qué tal?"), (true, "Ça va très bien")])
      kijk(g6.map(\.content) == ["Grüß dich", "¡Hola! ¿Qué tal?", "Ça va très bien"], "andere talen blijven heel")
      w.eigenschap("geschiedenis: volgorde, rollen, grenzen, nieuwste erin") { g in
        let n = g.geheel(0...45)
        let items: [(ik: Bool, tekst: String)] = (0..<n).map { i in
          (ik: g.ja(), tekst: g.ja(0.15) ? g.kies(["", " ", "\n\t "]) : "m\(i) " + g.tekst("abcdeé ", 0...g.kies([5, 30, 300])))
        }
        let maxB = g.kies([1, 2, 5, 20, 50]), maxT = g.kies([1, 10, 100, 500, 30_000])
        let r = AltijdKluis.geschiedenis(items, berichten: maxB, tekens: maxT)
        // Eigen verwachting: van nieuw naar oud, stoppen zodra het niet meer past.
        let echt = items.filter { !$0.tekst.allSatisfy(\.isWhitespace) }
        var verwacht: [ChatBericht] = [], som = 0
        for it in echt.suffix(maxB).reversed() {
          if som + it.tekst.count > maxT { break }
          som += it.tekst.count
          verwacht.insert(ChatBericht(role: it.ik ? "user" : "assistant", content: it.tekst), at: 0)
        }
        if r.count > maxB { return "\(r.count) > \(maxB) berichten" }
        let totaal = r.reduce(0) { $0 + $1.content.count }
        if totaal > maxT { return "\(totaal) > \(maxT) tekens" }
        if r.contains(where: { $0.role != "user" && $0.role != "assistant" }) { return "rare rol" }
        guard let nieuwste = echt.last else { return r.isEmpty ? nil : "niets in, toch \(r.count) uit" }
        guard let laatst = r.last else { return "nieuwste ontbreekt (n=\(n))" }
        if laatst.role != (nieuwste.ik ? "user" : "assistant") { return "rol van de nieuwste fout" }
        if verwacht.isEmpty {   // de nieuwste alleen is te lang
          if r.count != 1 || laatst.content.count != maxT || !(nieuwste.tekst.hasPrefix(laatst.content) || nieuwste.tekst.hasSuffix(laatst.content)) {
            return "nieuwste te lang (\(nieuwste.tekst.count) > \(maxT)): kreeg \(r.count) berichten, laatste \(laatst.content.count) tekens"
          }
          return nil
        }
        return r == verwacht ? nil : "berichten \(maxB), tekens \(maxT): \(r.map(\.content.count)) ≠ \(verwacht.map(\.content.count))"
      }
    }

    // MARK: 11. KluisOpbouw
    print("11. KluisOpbouw")
    do {
      let maakTel = Teller(), sluitLog = Teller()
      let opbouw = KluisOpbouw<Klant>(maak: {
        let n = maakTel.plus()
        try? await Task.sleep(for: .milliseconds(300))
        return Klant(n)
      }, sluit: { k in sluitLog.noteer("dicht \(k.nr)") })
      let klanten = await withTaskGroup(of: Klant?.self) { groep in
        for _ in 0..<10 { groep.addTask { try? await opbouw.client() } }
        var uit: [Klant?] = []; for await k in groep { uit.append(k) }; return uit
      }
      let eerste = klanten.first ?? nil
      kijk(maakTel.n == 1, "tien tegelijk terwijl maak loopt: maak één keer", "\(maakTel.n)×")
      kijk(klanten.count == 10 && klanten.allSatisfy { $0 != nil && $0 === eerste }, "iedereen hetzelfde object")
      let weer = try? await opbouw.client()
      kijk(weer === eerste && maakTel.n == 1, "daarna hergebruik zonder maak")
      await opbouw.weg()
      kijk(sluitLog.log == ["dicht \(eerste?.nr ?? -1)"], "weg(): sluit één keer met het oude object", "\(sluitLog.log)")
      let nieuwK = try? await opbouw.client()
      kijk(nieuwK != nil && nieuwK !== eerste && maakTel.n == 2, "na weg(): een nieuw object")
      kijk(sluitLog.log.count == 1, "sluit niet nog eens bij het maken")

      let poging = Teller()
      let falend = KluisOpbouw<Klant>(maak: {
        let n = poging.plus()
        try? await Task.sleep(for: .milliseconds(200))
        if n == 1 { throw MaakFout() }
        return Klant(n)
      })
      let fouten = await withTaskGroup(of: Bool.self) { groep in
        for _ in 0..<5 { groep.addTask { do { _ = try await falend.client(); return false } catch { return error is MaakFout } } }
        var uit: [Bool] = []; for await b in groep { uit.append(b) }; return uit
      }
      kijk(fouten.count == 5 && fouten.allSatisfy { $0 }, "maak faalt: alle wachtenden krijgen die fout", "\(fouten)")
      kijk(poging.n == 1, "maak faalt: één poging voor alle wachtenden", "\(poging.n)")
      let daarna = try? await falend.client()
      kijk(daarna?.nr == 2 && poging.n == 2, "de volgende client() probeert opnieuw")
    }

    // MARK: 12. KluisPoging.metHerkansing
    print("12. KluisPoging.metHerkansing")
    do {
      struct Uitkomst { let antwoord: String?; let fout: Error?; let log: [String] }
      func draai(_ reeks: [KluisWeigering?], vernieuw: Bool) async -> Uitkomst {
        let log = Teller()
        let stap = Teller()
        do {
          let a = try await KluisPoging.metHerkansing(
            vernieuwBewijs: vernieuw ? { @Sendable in log.noteer("vernieuw") } : nil,
            weg: { log.noteer("weg") },
            wacht: { _ in },   // de pauzes (0,5 en 1,5 s) niet echt afwachten in de toets
            poging: {
              let i = stap.plus() - 1
              log.noteer("poging")
              if i < reeks.count, let f = reeks[i] { throw f }
              return "antwoord \(i + 1)"
            })
          return Uitkomst(antwoord: a, fout: nil, log: log.log)
        } catch { return Uitkomst(antwoord: nil, fout: error, log: log.log) }
      }
      var u = await draai([nil], vernieuw: true)
      kijk(u.antwoord == "antwoord 1" && u.log == ["poging"], "slaagt: één poging", "\(u.log)")
      for f in [KluisWeigering.onbereikbaar, .storing] {
        u = await draai([f, nil], vernieuw: false)
        kijk(u.antwoord == "antwoord 2" && u.log == ["poging", "weg", "poging"], ".\(f): weg(), dan nog één poging", "\(u.log)")
        // 2 dec ("er moet sowieso geen kapotte verbinding zijn"): stil twee herkansingen, niet één.
        u = await draai([f, f, nil], vernieuw: true)
        kijk(u.antwoord == "antwoord 3" && u.log == ["poging", "weg", "poging", "weg", "poging"], ".\(f) twee keer: stil een derde poging", "\(u.log)")
        u = await draai([f, f, f, nil], vernieuw: true)
        kijk(weigering(u.fout ?? MaakFout()) == f && u.log == ["poging", "weg", "poging", "weg", "poging"], ".\(f) drie keer: die fout, niet een vierde poging", "\(u.log)")
      }
      u = await draai([.onbereikbaar, .tegoedOp], vernieuw: false)
      kijk(weigering(u.fout ?? MaakFout()) == .tegoedOp && u.log.filter { $0 == "poging" }.count == 2, "tweede poging faalt anders: die fout")
      u = await draai([.geenPro, nil], vernieuw: true)
      kijk(u.antwoord == "antwoord 2" && u.log == ["poging", "vernieuw", "poging"], ".geenPro met vernieuwBewijs: vernieuw, dan nog één poging", "\(u.log)")
      u = await draai([.geenPro, .geenPro, nil], vernieuw: true)
      kijk(weigering(u.fout ?? MaakFout()) == .geenPro && u.log.filter { $0 == "poging" }.count == 2, ".geenPro twee keer: hooguit twee pogingen")
      u = await draai([.geenPro, nil], vernieuw: false)
      kijk(weigering(u.fout ?? MaakFout()) == .geenPro && u.log == ["poging"], ".geenPro zonder vernieuwBewijs: één poging", "\(u.log)")
      // Een mislukte controle is de verbinding, niet de vraag (2 dec): stil opnieuw met een verse router.
      u = await draai([.controleMislukt, nil], vernieuw: false)
      kijk(u.antwoord == "antwoord 2" && u.log == ["poging", "weg", "poging"], ".controleMislukt: weg(), dan nog een poging", "\(u.log)")
      for f in [KluisWeigering.tegoedOp, .sleutelFout, .kimiOp, .teDruk, .teGroot, .traag] {
        u = await draai([f, nil], vernieuw: true)
        kijk(weigering(u.fout ?? MaakFout()) == f && u.log == ["poging"], ".\(f): geen tweede poging, geen weg()", "\(u.log)")
      }
      // Eigenschap: eigen regel, geen code van de app.
      let soorten: [KluisWeigering?] = [nil, .onbereikbaar, .storing, .geenPro, .tegoedOp, .sleutelFout, .kimiOp, .teDruk, .teGroot, .controleMislukt, .traag]
      final class Reeksen: @unchecked Sendable { var r: [([KluisWeigering?], Bool)] = [] }
      let rs = Reeksen()
      w.eigenschap("herkansing: reeksen fouten (gegenereerd)", aantal: 300) { g in
        rs.r.append(((0..<g.geheel(1...4)).map { _ in g.kies(soorten) }, g.ja())); return nil
      }
      var mis: String?
      for (reeks, vernieuw) in rs.r {
        let u = await draai(reeks, vernieuw: vernieuw)
        let pogingen = u.log.filter { $0 == "poging" }.count
        // De regel (2 dec): onbereikbaar, storing of controle mislukt → stil weg() en opnieuw, hooguit twee keer; geen Pro met
        // vernieuwBewijs → één keer vernieuwen en opnieuw. Al het andere: meteen die fout.
        var verwachtLog = ["poging"], i = 0, stil = 0, vernieuwd = false
        var laatste: KluisWeigering?
        while true {
          guard i < reeks.count, let f = reeks[i] else { laatste = nil; break }
          if [.onbereikbaar, .storing, .controleMislukt].contains(f), stil < 2 { verwachtLog += ["weg", "poging"]; stil += 1; i += 1; continue }
          if f == .geenPro, vernieuw, !vernieuwd { verwachtLog += ["vernieuw", "poging"]; vernieuwd = true; i += 1; continue }
          laatste = f; break
        }
        let verwachtPogingen = i + 1
        let goedeUitkomst = laatste == nil ? u.antwoord == "antwoord \(verwachtPogingen)" : weigering(u.fout ?? MaakFout()) == laatste
        if pogingen > 4 || u.log != verwachtLog || !goedeUitkomst, mis == nil {
          mis = "reeks \(reeks.map { $0.map { "\($0)" } ?? "ok" }), vernieuw \(vernieuw): log \(u.log)"
        }
      }
      kijk(mis == nil, "herkansing: ≤ 2 stille herkansingen en volgens de regel (zaad \(w.zaad))", mis ?? "")
    }

    // MARK: 13. KluisBewijs.vertrouwd
    print("13. KluisBewijs.vertrouwd")
    do {
      let nu = Date()
      let b = KluisBewijs(gecontroleerd: nu.addingTimeInterval(-10), geslaagd: true, vingerafdruk: "ab", vertrouwd: true)
      kijk(b.vertrouwd && b.vers(nu: nu), "vertrouwd en vers")
      let n = KluisBewijs(gecontroleerd: nu.addingTimeInterval(-10), geslaagd: true, vingerafdruk: "ab", vertrouwd: false)
      kijk(!n.vertrouwd && !n.vers(nu: nu), "niet vertrouwd: niet vers")
      let oud = KluisBewijs(gecontroleerd: nu.addingTimeInterval(-10), geslaagd: true, vingerafdruk: "ab", gelijkAanPin: true)
      kijk(oud.vertrouwd && oud.vers(nu: nu), "het oude label gelijkAanPin: bouwt en zet vertrouwd")
    }

    // MARK: 14. KluisVolgorde
    print("14. KluisVolgorde")
    do {
      let v = KluisVolgorde()
      let a = v.nummer(), b = v.nummer(), c = v.nummer()
      kijk(a < b && b < c, "nummers lopen op")
      kijk(v.mag(b), "nieuwer nummer mag")
      kijk(!v.mag(a), "ouder nummer daarna niet (oudere uitkomst overschrijft geen nieuwere)")
      kijk(!v.mag(b), "zelfde nummer niet twee keer")
      kijk(v.mag(c), "het nieuwste mag nog")
      let veel = await withTaskGroup(of: [Int].self) { groep in
        for _ in 0..<50 { groep.addTask { (0..<40).map { _ in v.nummer() } } }
        var uit: [Int] = []; for await r in groep { uit += r }; return uit
      }
      kijk(veel.count == 2000 && Set(veel).count == 2000, "2000 nummers uit 50 taken tegelijk: allemaal verschillend")
      kijk(veel.allSatisfy { $0 > c }, "en allemaal hoger dan de eerdere")
      w.eigenschap("mag: alleen hoger dan elk eerder toegelaten nummer") { g in
        let k = KluisVolgorde()
        var hoogste: Int?
        for _ in 0..<g.geheel(1...20) {
          let n = g.geheel(1...50)
          let verwacht = hoogste.map { n > $0 } ?? true
          if k.mag(n) != verwacht { return "mag(\(n)) na hoogste \(hoogste.map(String.init) ?? "-"): niet \(verwacht)" }
          if verwacht { hoogste = n }
        }
        return nil
      }
    }

    // MARK: 15. Keuze uit de onboarding
    print("15. AltijdKluis.aan en de gekozen denkplek")
    do {
      let d = UserDefaults.standard
      AltijdKluis.toets = true
      d.set("toestel", forKey: "denkplek")
      kijk(!AltijdKluis.aan, "denkplek toestel: Melo Cloud uit, ook met toets")
      for s in ["kluis", "eigenTinfoil"] {
        d.set(s, forKey: "denkplek")
        kijk(AltijdKluis.aan, "denkplek \(s) met toets: aan")
      }
      d.removeObject(forKey: "denkplek")
      kijk(AltijdKluis.aan, "geen keuze met toets: aan")
      d.removeObject(forKey: "denkplek")
    }

    AltijdKluis.toets = false
    KluisWeigering.proefReden = { nil }
    let w2 = w.klaar("cloudroute (willekeur)")
    print(fout == 0 ? "✓ cloudroute \(goed)/0 (zaad \(w.zaad))" : "cloudroute \(goed) goed, \(fout) fout (zaad \(w.zaad))")
    exit(fout == 0 && w2 == 0 ? 0 : 1)
  }
}

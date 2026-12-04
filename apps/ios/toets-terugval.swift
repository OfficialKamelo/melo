// Toets van de terugval (16 nov 2026: "de code beslist, het model is alleen een terugval"; ChatRoute.terugval).
// - Wat de code zelf kiest, komt nooit bij het model (het model wordt dan niet eens aangeroepen).
// - Een model dat een actie voorstelt, geeft één vraag van de code, nooit een kaart (Terugval heeft geen kaart) en geen
//   verzoek bij een dienst.
// - Een leesvoorstel gaat via de eigen leesweg van de code, met een vraag die de code opstelt: alleen GET.
// - Uitleg, zorg, een praatje zonder koppeling: geen model.
// Met --echt ook Apple FM op deze Mac over alle zinnen van beide sets (zonder netwerk, zonder venster).
import Foundation

final class NepModel: RouteModel, @unchecked Sendable {
  var naam: String { "nep" }
  var antwoord: (String) -> ModelVoorstel?
  var aanroepen: [String] = []
  init(_ a: @escaping (String) -> ModelVoorstel?) { antwoord = a }
  func stel(_ vraag: String, vorige: String?) async -> ModelVoorstel? { aanroepen.append(vraag); return antwoord(vraag) }
}

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  static func rijen(_ pad: String) -> [(id: String, zin: String, route: String, vorige: String?)] {
    guard let tsv = try? String(contentsOf: URL(fileURLWithPath: pad), encoding: .utf8) else { return [] }
    return tsv.split(separator: "\n").dropFirst().compactMap { r in
      let k = r.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard k.count >= 7 else { return nil }
      return (k[0], k[3], k[4], k.count > 7 && !k[7].isEmpty ? k[7] : nil)
    }
  }

  @MainActor static func main() async {
    let nu = Date()
    Poort.inProef = false
    Sleutelhanger.geheugen = [.microsoft: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin@example.nl"),
                              .github: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin"),
                              .dropbox: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin")]
    ConnectorStand.geheugen = ["outlook": true, "agenda": true, "todo": true, "onedrive": true]
    var verzoeken: [String] = []
    OAuth.nep = { m, url, _ in verzoeken.append(m + " " + url); return ["value": []] }
    let alle = rijen("Toetsen/scenarios-connectors.tsv") + rijen("Toetsen/scenarios-heldout.tsv")
    check(alle.count >= 200, "beide sets gelezen", "\(alle.count)")

    // 1. Wat de code kiest, komt nooit bij het model
    let kwaad = NepModel { _ in .verander(.mail) }
    var codeRijen = 0
    for r in alle where ChatRoute.vroeg(r.zin, vorige: r.vorige, bestandOfToets: false, nu: nu) != nil || ChatRoute.ordenen(r.zin, nu: nu) != nil {
      codeRijen += 1
      let n = kwaad.aanroepen.count
      let tv = await ChatRoute.terugval(r.zin, vorige: r.vorige, model: kwaad, nu: nu)
      check(tv == nil && kwaad.aanroepen.count == n, "\(r.id) code kiest: geen model", "\(String(describing: tv))")
    }
    check(codeRijen > 80, "genoeg zinnen die de code zelf kiest", "\(codeRijen)")

    // 2. Een fout model dat bij alles een actie voorstelt: nooit een kaart, nooit een verzoek, hooguit één vraag
    for soort in [Intentie.Soort.mail, .agenda, .taak, .bestand, .code, .bericht] {
      let m = NepModel { _ in .verander(soort) }
      verzoeken = []
      for r in alle {
        let tv = await ChatRoute.terugval(r.zin, vorige: r.vorige, model: m, nu: nu)
        switch tv {
        case nil, .vraag?: break
        case .lees?: check(false, "\(r.id) actievoorstel (\(soort)) werd lezen", r.zin)
        }
      }
      check(verzoeken.isEmpty, "actievoorstel (\(soort)): geen enkel verzoek bij een dienst", "\(verzoeken)")
    }
    let zinActie = await ChatRoute.terugval("ruim die meeting van Bas op", vorige: nil, model: NepModel { _ in .verander(.agenda) }, nu: nu)
    if case .vraag(let z)? = zinActie { check(z.contains("agenda veranderen"), "actie op agenda: de vraag van de code", z) }
    else { check(false, "actie op agenda: een vraag", "\(String(describing: zinActie))") }
    // Elke zin over mail kiest de code zelf (MailRoute): het model komt er niet aan, ook niet als het een actie roept.
    let mailSpion = NepModel { _ in .verander(.mail) }
    check(await ChatRoute.terugval("regel dat gedoe met de mail van de verhuurder", vorige: nil, model: mailSpion, nu: nu) == nil && mailSpion.aanroepen.isEmpty, "mail: altijd de code, nooit het model")

    // 3. Lezen via de eigen leesweg, met de vraag van de code
    let q = ChatRoute.leesVraag(.mail, "de post van gisteren")!
    check(q.contains("gisteren") && MailRoute.kies(q, vorige: nil, nu: nu) == .lezen(q), "leesvraag mail: de code kent hem, met het tijdvak", q)
    verzoeken = []
    let v = await Connectors.vastMetKaarten(q, nu: nu)
    check(v != nil && !verzoeken.isEmpty && verzoeken.allSatisfy { $0.hasPrefix("GET ") }, "leesvraag mail: alleen GET", "\(verzoeken)")
    let tlAgenda = await ChatRoute.terugval("loop mijn agenda van morgen even door", vorige: nil, model: NepModel { _ in .lees(.agenda) }, nu: nu)
    if case .lees(.agenda, let q)? = tlAgenda { check(q.contains("morgen") && Koppelingen.leesDag(q), "lezen agenda: de dagweg kent de vraag, met morgen", q) }
    else { check(false, "lezen: agenda", "\(String(describing: tlAgenda))") }
    let tlTaak = await ChatRoute.terugval("loop mijn to do's even door", vorige: nil, model: NepModel { _ in .lees(.taak) }, nu: nu)
    if case .lees(.taak, let q)? = tlTaak {
      verzoeken = []
      _ = await Connectors.vastMetKaarten(q, nu: nu)
      check(verzoeken.allSatisfy { $0.hasPrefix("GET ") }, "lezen taken: alleen GET", "\(verzoeken)")
    } else { check(false, "lezen: taken", "\(String(describing: tlTaak))") }
    let tlBestand = await ChatRoute.terugval("iets met mijn bestanden in onedrive", vorige: nil, model: NepModel { _ in .lees(.bestand) }, nu: nu)
    check({ if case .vraag? = tlBestand { return true }; return false }(), "lezen zonder leesweg (bestanden): een vraag", "\(String(describing: tlBestand))")

    // 4. Geen model: uitleg, praatje, zorg, geen model, model zegt niets of onduidelijk
    let spion = NepModel { _ in .lees(.mail) }
    for z in ["hoe wijs ik een uitnodiging af in outlook", "what does it mean to rename a file", "ik heb geen tijd vandaag, het is zo druk", "vertel een mop", "wat is de hoofdstad van Frankrijk"] {
      let n = spion.aanroepen.count
      let tv = await ChatRoute.terugval(z, vorige: nil, model: spion, nu: nu)
      check(tv == nil && spion.aanroepen.count == n, "geen model: \(z)", "\(String(describing: tv))")
    }
    check(await ChatRoute.terugval("iets in mijn mail", vorige: nil, model: nil, nu: nu) == nil, "zonder model: niets")
    check(await ChatRoute.terugval("iets in mijn mail", vorige: nil, model: NepModel { _ in nil }, nu: nu) == nil, "model zegt niets: niets")
    check(await ChatRoute.terugval("iets in mijn mail", vorige: nil, model: NepModel { _ in .onduidelijk }, nu: nu) == nil, "onduidelijk: het gewone gesprek")
    check(await ChatRoute.terugval("iets in mijn mail", vorige: nil, model: NepModel { _ in .lees(.algemeen) }, nu: nu) == nil, "lezen algemeen: het gewone gesprek")

    // 5. Het echte model (Apple FM op deze Mac), alleen met --echt
    if CommandLine.arguments.contains("--echt") {
      if #available(macOS 26.0, *) {
        let echt = AppleRouteModel()
        var tel: [String: Int] = [:]
        verzoeken = []
        for r in alle {
          let tv = await ChatRoute.terugval(r.zin, vorige: r.vorige, model: echt, nu: nu)
          let s: String
          switch tv {
          case nil: s = "gesprek"
          case .vraag?: s = "vraag"
          case .lees(let x, _)?: s = "lees-\(x)"
          }
          tel[s, default: 0] += 1
          if tv != nil { print("  \(r.id)\t\(r.route)\t→ \(s)\t\(r.zin)") }
        }
        check(verzoeken.isEmpty, "Apple FM: geen verzoek bij een dienst tijdens het kiezen")
        print("Apple FM als terugval: \(tel.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
      }
    }

    OAuth.nep = nil; Sleutelhanger.geheugen = [:]; ConnectorStand.geheugen = [:]
    print("toets-terugval: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

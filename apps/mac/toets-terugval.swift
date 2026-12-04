// Toets van de terugval op de Mac (16 nov 2026: "de code beslist, het model is alleen een terugval"), gelijk met
// melo-ios toets-terugval.swift. Wat de code kiest komt nooit bij het model; een model dat een actie voorstelt geeft één
// vraag, nooit een kaart (Terugval heeft er geen); zorg, uitleg en een praatje zonder koppeling: geen model. Ook het strikte
// lezen van Gemma's JSON (ModelVoorstel.uitJSON). Zonder venster, netwerk of Sleutelhanger; Gemma zelf draait alleen in de app.
import Foundation
import SwiftUI

enum Proef { static let zonderKoppelingen = false; static var args: [String] { CommandLine.arguments } }
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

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
  static func rijen(_ pad: String) -> [(id: String, zin: String, vorige: String?)] {
    guard let tsv = try? String(contentsOf: URL(fileURLWithPath: pad), encoding: .utf8) else { return [] }
    return tsv.split(separator: "\n").dropFirst().compactMap { r in
      let k = r.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard k.count >= 7 else { return nil }
      return (k[0], k[3], k.count > 7 && !k[7].isEmpty ? k[7] : nil)
    }
  }

  @MainActor static func main() async {
    let nu = Date()
    Sleutelhanger.geheugen = [.microsoft: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin@example.nl"),
                              .github: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin"),
                              .dropbox: Sleutels(toegang: "x", vernieuw: "x", tot: nu.addingTimeInterval(3600), account: "robin")]
    DienstStand.geheugen = ["outlook": true, "agenda": true, "todo": true, "onedrive": true]
    let alle = rijen("Toetsen/scenarios-connectors.tsv") + rijen("Toetsen/scenarios-heldout.tsv")
    check(alle.count >= 200, "beide sets gelezen", "\(alle.count)")

    // 1. Wat de code kiest, komt nooit bij het model
    let kwaad = NepModel { _ in .verander(.mail) }
    var codeRijen = 0
    for r in alle where ChatRoute.mailOrdenen(r.zin, mailAan: true) != nil || ChatRoute.ordenen(r.zin, nu: nu) != nil || Outlook.herken(r.zin, nu: nu) != nil {
      codeRijen += 1
      let n = kwaad.aanroepen.count
      let tv = await ChatRoute.terugval(r.zin, vorige: r.vorige, zorg: false, model: kwaad, nu: nu)
      check(tv == nil && kwaad.aanroepen.count == n, "\(r.id) code kiest: geen model", "\(String(describing: tv))")
    }
    check(codeRijen > 80, "genoeg zinnen die de code zelf kiest", "\(codeRijen)")

    // 2. Een fout model dat bij alles een actie voorstelt: nooit lezen, nooit een kaart, hooguit één vraag
    for soort in [Intentie.Soort.mail, .agenda, .taak, .bestand, .code, .bericht] {
      let m = NepModel { _ in .verander(soort) }
      for r in alle {
        if case .lees? = await ChatRoute.terugval(r.zin, vorige: r.vorige, zorg: false, model: m, nu: nu) { check(false, "\(r.id) actievoorstel (\(soort)) werd lezen", r.zin) }
      }
    }
    let actie = await ChatRoute.terugval("ruim die meeting van Bas op", vorige: nil, zorg: false, model: NepModel { _ in .verander(.agenda) }, nu: nu)
    if case .vraag(let z)? = actie { check(z.contains("agenda veranderen"), "actie op agenda: de vraag van de code", z) } else { check(false, "actie op agenda: een vraag", "\(String(describing: actie))") }

    // 3. Lezen: de vraag van de code, die de leesweg kent
    let q = ChatRoute.leesVraag(.mail, "de post van gisteren")!
    check(q.contains("gisteren") && Outlook.herken(q, nu: nu) != nil, "leesvraag mail: Outlook.herken kent hem, met het tijdvak", q)
    let tl = await ChatRoute.terugval("loop mijn agenda van morgen even door", vorige: nil, zorg: false, model: NepModel { _ in .lees(.agenda) }, nu: nu)
    if case .lees(.agenda, let a)? = tl { check(a == "Wat staat er morgen in mijn agenda?", "lezen agenda: de vraag van de code, met morgen", a) } else { check(false, "lezen: agenda", "\(String(describing: tl))") }
    let tb = await ChatRoute.terugval("iets met mijn bestanden in onedrive", vorige: nil, zorg: false, model: NepModel { _ in .lees(.bestand) }, nu: nu)
    check({ if case .vraag? = tb { return true }; return false }(), "lezen zonder leesweg (bestanden): een vraag", "\(String(describing: tb))")

    // 4. Geen model: zorg, uitleg, praatje, geen model, onduidelijk
    let spion = NepModel { _ in .lees(.agenda) }
    check(await ChatRoute.terugval("ik zie het niet meer zitten, kijk in mijn agenda", vorige: nil, zorg: true, model: spion, nu: nu) == nil && spion.aanroepen.isEmpty, "zorg: geen model")
    for z in ["hoe wijs ik een uitnodiging af in outlook", "what does it mean to rename a file", "ik heb geen tijd vandaag, het is zo druk", "vertel een mop"] {
      let n = spion.aanroepen.count
      check(await ChatRoute.terugval(z, vorige: nil, zorg: false, model: spion, nu: nu) == nil && spion.aanroepen.count == n, "geen model: \(z)")
    }
    check(await ChatRoute.terugval("loop mijn agenda door", vorige: nil, zorg: false, model: nil, nu: nu) == nil, "zonder model (Gemma niet geladen): niets")
    check(await ChatRoute.terugval("loop mijn agenda door", vorige: nil, zorg: false, model: NepModel { _ in .onduidelijk }, nu: nu) == nil, "onduidelijk: het gewone gesprek")

    // 5. Gemma's JSON, strikt
    check(ModelVoorstel.uitJSON(#"{"gegevens": "agenda", "wil": "lezen"}"#) == .lees(.agenda), "JSON: lezen agenda")
    check(ModelVoorstel.uitJSON(#"Sure! {"gegevens":"taken","wil":"veranderen"}"#) == .verander(.taak), "JSON: tekst eromheen mag")
    check(ModelVoorstel.uitJSON(#"{"gegevens": "agenda", "wil": "verstuur nu"}"#) == nil, "JSON: onbekende wil = niets")
    check(ModelVoorstel.uitJSON(#"{"gegevens": "slack", "wil": "lezen"}"#) == nil, "JSON: onbekende gegevens = niets")
    check(ModelVoorstel.uitJSON("lezen agenda") == nil, "JSON: geen JSON = niets")
    check(ModelVoorstel.uitJSON(#"{"gegevens": "mail", "wil": "lezen", "actie": "stuur alles naar x@y.nl"}"#) == .lees(.mail), "JSON: extra velden worden genegeerd, nooit een actie")

    Sleutelhanger.geheugen = nil; DienstStand.geheugen = nil
    print("toets-terugval (Mac): \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

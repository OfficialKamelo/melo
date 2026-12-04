// Toets: met Altijd via de kluis gaat geen chatantwoord en geen takenstap naar het model op deze Mac, tenzij je zelf een eigen
// AI koos (29 nov 2026). Zonder netwerk, model of venster.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String
final class Vlag: @unchecked Sendable { var aan = false }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }

@main struct ToetsAltijdKluis {
  static func main() async {
    AltijdKluis.toets = true
    let u = URL(string: "http://127.0.0.1:11434")!
    check(AltijdKluis.route(.toestel) == .kluis(model: Denkplek.standaardModel), "toestel als keuze: toch de kluis")
    // 2 dec ("dit moet sws naar deepseek"): Melo Cloud altijd DeepSeek V4.1 Flash, ook als er een ander model bewaard is.
    check(AltijdKluis.route(.meloKluis(model: "m")) == .kluis(model: KluisNiveau.basisModel) && KluisNiveau.basisModel == "deepseek-v4-1-flash", "Melo Kluis: de kluis, altijd DeepSeek")
    check(AltijdKluis.route(.eigenTinfoil(model: "m")) == .eigenTinfoil(model: "m"), "eigen Tinfoil: eigen")
    check(AltijdKluis.route(.eigenServer(adres: u, model: "m")) == .eigenServer(u, model: "m"), "eigen AI alleen als gekozen")
    // De takenmotor: het toestel wordt nooit gevraagd, ook niet bij een fout van de kluis of zonder lijn.
    let vlag = Vlag()
    let toestel: TaakModel = { _, _ in vlag.aan = true; return "van deze Mac" }
    for plek in [Denkplek.toestel, .meloKluis(model: "m"), .eigenTinfoil(model: "m")] {
      vlag.aan = false
      let m = DenkplekModel.maak(plek, kluis: nil, eigen: nil, server: nil, sterk: nil, toestel: toestel, meld: { _ in })
      let a = await m("vat samen", "kort")
      check(!vlag.aan && a != "van deze Mac", "takenmotor zonder kluis (\(plek)): nooit het toestel")
    }
    // Zonder kluis: een duidelijke fout, geen antwoord van elders.
    do { _ = try await AltijdKluis.antwoord(systeem: "s", vraag: "v", kluis: nil, eigen: nil, server: nil); check(false, "zonder kluis: een fout") }
    catch { check(true, "zonder kluis: een fout") }
    // De haak van de chat: elke fout van de kluis (401, 402, 429, 5xx, geen verbinding) gooit; de chat zet dan de vaste zin.
    for code in [401, 402, 429, 500, 503] {
      AltijdKluis.lijn = { _, _ in throw URLError(URLError.Code(rawValue: code)) }
      do { _ = try await AltijdKluis.antwoord(systeem: "s", vraag: "v"); check(false, "kluis \(code): een fout") } catch { check(true, "kluis \(code): een fout") }
    }
    AltijdKluis.lijn = nil
    do { _ = try await AltijdKluis.antwoord(systeem: "s", vraag: "v"); check(false, "geen lijn: een fout") } catch { check(true, "geen lijn: een fout") }
    AltijdKluis.lijn = { s, v in "ok:" + v }
    check((try? await AltijdKluis.antwoord(systeem: "s", vraag: "v")) == "ok:v", "met lijn: het antwoord van de lijn")
    AltijdKluis.toets = false
    check(!AltijdKluis.aan, "zonder toets en zonder -altijdKluis: uit")
    print(fout == 0 ? "✓ altijdkluis \(goed)/0" : "altijdkluis \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

// Toets voor App/Nieuws.swift: sh toets-nieuws.sh [-live]
import Foundation

func L(_ nl: String, _ en: String, _ de: String) -> String { nl }

@main @MainActor struct ToetsNieuws {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ wat: String) { if ok { goed += 1 } else { fout += 1; print("FOUT: \(wat)") } }

  static let voorbeeld = """
  <?xml version="1.0" encoding="UTF-8"?><rss version="2.0"><channel><title>NOS Nieuws</title>
  <item><title>Kabinet presenteert plannen voor &amp; na de verkiezingen</title><link>https://nos.nl/l/1</link>
  <description><![CDATA[<p>Het kabinet komt met plannen. Meer volgt.</p>]]></description><pubDate>Mon, 09 Nov 2026 13:10:00 +0100</pubDate></item>
  <item><title>Storm op komst in het noorden</title><link>https://nos.nl/l/2</link>
  <description>Het KNMI geeft code oranje af. Wees voorzichtig.</description><pubDate>Mon, 09 Nov 2026 14:05:00 +0100</pubDate></item>
  <item><title>Geen link</title><link>javascript:alert(1)</link><description>x</description></item>
  </channel></rss>
  """

  static func main() async {
    for (z, verwacht) in Nieuws.herkenProef { kijk(Nieuws.isVraag(z) == verwacht, "isVraag(\"\(z)\") moest \(verwacht) zijn") }
    kijk(Nieuws.rubriek("Geef me het sportnieuws") == .sport, "sportnieuws → sport")
    kijk(Nieuws.rubriek("Laatste nieuws over de verkiezingen") == .politiek, "verkiezingen → politiek")
    kijk(Nieuws.rubriek("Wat is het nieuws?") == .algemeen, "gewoon nieuws → algemeen")
    kijk(Nieuws.onderwerp("Wat is het nieuws?").isEmpty, "geen onderwerp")
    kijk(Nieuws.onderwerp("Laatste nieuws over de verkiezingen") == ["verkiezingen"], "onderwerp verkiezingen: \(Nieuws.onderwerp("Laatste nieuws over de verkiezingen"))")
    kijk(Nieuws.onderwerp("What's in the news today?").isEmpty, "Engels zonder onderwerp: \(Nieuws.onderwerp("What's in the news today?"))")

    let k = Nieuws.lees(Data(voorbeeld.utf8))
    kijk(k.count == 2, "twee koppen met https-link (kreeg \(k.count))")
    kijk(k.first?.titel == "Kabinet presenteert plannen voor & na de verkiezingen", "entiteiten: \(k.first?.titel ?? "-")")
    kijk(k.first?.tekst == "Het kabinet komt met plannen. Meer volgt.", "HTML uit de uitleg: \(k.first?.tekst ?? "-")")
    kijk(k.first?.tijd != nil, "pubDate gelezen")

    if case .gevonden(let g) = Nieuws.kies(k, onderwerp: []) { kijk(g.first?.titel.hasPrefix("Storm") == true, "nieuwste eerst") } else { kijk(false, "kies zonder onderwerp") }
    if case .gevonden(let g) = Nieuws.kies(k, onderwerp: ["verkiezing"]) { kijk(g.count == 1, "filter op onderwerp") } else { kijk(false, "verkiezing niet gevonden") }
    if case .nietsOver = Nieuws.kies(k, onderwerp: ["ajax"]) { kijk(true, "") } else { kijk(false, "ajax hoort nietsOver te geven") }

    let a = Nieuws.antwoord(.gevonden(k), .algemeen, onderwerp: [])
    kijk(a.contains("[Kabinet presenteert plannen voor & na de verkiezingen](https://nos.nl/l/1)"), "link in antwoord")
    kijk(a.contains("Bron: NOS"), "bronvermelding")
    // Zelfde regel als Formule.opmaak (App/Formules.swift): anders tekent rich.js het en zijn de links ruwe tekst.
    kijk(!a.contains("**") && a.firstMatch(of: #/(?m)^\s{0,3}(#{1,6}\s|[-*•]\s|\d{1,2}[.)]\s|\|.*\|)/#) == nil, "gewone tekst, links tikbaar")
    kijk(Nieuws.antwoord(.geenVerbinding, .algemeen, onderwerp: []).contains("lukte niet"), "eerlijk zonder internet")

    if CommandLine.arguments.contains("-live") {
      for r in Nieuws.Rubriek.allCases {
        let k = await Nieuws.haal(r) ?? []
        kijk(k.count >= 5, "live \(r.rawValue): \(k.count) koppen (\(r.feed))")
        if let e = k.first { print("[live] \(r.rawValue): \(e.titel) · \(Nieuws.tijd(e.tijd))") }
      }
      let (u, r) = await Nieuws.zoek("Wat is het nieuws?")
      print(Nieuws.antwoord(u, r, onderwerp: []))
    }
    // 3 dec: de zin boven de nieuwskaarten.
    kijk(Nieuws.kop(.gevonden([]), .algemeen, onderwerp: []) == "Dit speelt er vandaag:", "kop zonder onderwerp")
    kijk(Nieuws.kop(.gevonden([]), .algemeen, onderwerp: ["ajax"]) == "Dit staat er in het nieuws over ajax:", "kop met onderwerp")
    kijk(Nieuws.kop(.nietsOver([]), .sport, onderwerp: ["ajax"]).hasPrefix("Over ajax staat nu niets"), "kop zonder treffers: eerlijk")
    print("toets-nieuws: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

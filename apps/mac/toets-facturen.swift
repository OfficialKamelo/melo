// Toetst Facturen.swift op deze Mac: datums vinden, namen maken, en van begin tot eind met echte PDF's (met tekstlaag) in een
// tijdelijke map: lezen met de echte AI van Apple, hernoemen en terugzetten. Je eigen bestanden blijven onaangeroerd.
// Draai: sh toets-facturen.sh (~30 s).
import Foundation
import SwiftUI
import CoreText

// Stubs voor wat Facturen.swift in de app gebruikt (App.swift, MeloGezicht.swift).
func L(_ nl: String, _ en: String) -> String { nl }
enum Stemming { case neutraal, nadenkend }
struct MeloGezicht: View { var stemming: Stemming; var grootte: CGFloat; var levend: Bool; var body: some View { EmptyView() } }

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra)") } }

/// Een PDF met echte tekst (een tekstlaag, zoals een factuur uit een webwinkel).
func maakPDF(_ tekst: String, naar url: URL) {
  var vak = CGRect(x: 0, y: 0, width: 595, height: 842)
  let ctx = CGContext(url as CFURL, mediaBox: &vak, nil)!
  ctx.beginPDFPage(nil)
  let a = NSAttributedString(string: tekst, attributes: [.font: CTFontCreateWithName("Helvetica" as CFString, 12, nil)])
  let f = CTFramesetterCreateWithAttributedString(a)
  let frame = CTFramesetterCreateFrame(f, CFRange(location: 0, length: 0), CGPath(rect: vak.insetBy(dx: 50, dy: 50), transform: nil), nil)
  CTFrameDraw(frame, ctx)
  ctx.endPDFPage(); ctx.closePDF()
}

@main struct ToetsFacturen {
  @MainActor static func main() async {
    // Datums.
    // Vragen in de chat die het venster openen (ChatView.facturen), en vragen die gewoon naar Melo gaan.
    for v in ["Orden mijn facturen in deze map", "kun je mijn facturen hernoemen?", "Sort my invoices", "rename these receipts", "Rechnungen umbenennen", "ruim mijn bonnetjes op"] {
      zie("vraag: \(v)", Facturen.isVraag(v))
    }
    for v in ["Wat moet er op een factuur staan?", "Ik heb een rekening van 89 euro", "sorteer deze lijst op prijs", "Is deze invoice echt?"] {
      zie("geen vraag: \(v)", !Facturen.isVraag(v))
    }
    zie("datum na Factuurdatum", Facturen.datum(in: "Klantnr 01-01-2020\nFactuurdatum: 15-10-2026\nVervaldatum 29-10-2026").map { $0 == (2026, 10) } == true)
    zie("datum uitgeschreven nl", Facturen.datum(in: "Amsterdam, 3 september 2026") .map { $0 == (2026, 9) } == true)
    zie("datum Engels", Facturen.datum(in: "Invoice date: October 7, 2026").map { $0 == (2026, 10) } == true)
    zie("datum Duits", Facturen.datum(in: "Rechnungsdatum 12.08.2026").map { $0 == (2026, 8) } == true)
    zie("datum ISO", Facturen.datum(in: "Date 2026-11-02").map { $0 == (2026, 11) } == true)
    zie("geen datum", Facturen.datum(in: "Geen datum hier, alleen 12345 en 99/99/9999") == nil)
    // Namen.
    zie("naam", Facturen.naam(jaar: 2026, maand: 10, afzender: "Vattenfall", soort: "factuur") == "2026-10 Vattenfall factuur.pdf")
    zie("naam zonder rare tekens", Facturen.naam(jaar: 2026, maand: 1, afzender: "A/B: Test?", soort: "overig") == "2026-01 A B Test.pdf", Facturen.naam(jaar: 2026, maand: 1, afzender: "A/B: Test?", soort: "overig"))
    zie("afzender moet erin staan", Facturen.staatErIn("Vattenfall", "Factuur van VATTENFALL NV") && !Facturen.staatErIn("Eneco", "Factuur van Vattenfall"))

    // Van begin tot eind in een tijdelijke map.
    let map = FileManager.default.temporaryDirectory.appending(path: "melo-facturen-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: map) }
    maakPDF("Vattenfall\nPostbus 41920, 1009 DC Amsterdam\n\nFactuur\nFactuurdatum: 15-10-2026\nFactuurnummer 7788123\nTe betalen: € 112,50 voor stroom en gas, oktober 2026.", naar: map.appending(path: "download (3).pdf"))
    maakPDF("Belastingdienst\nPostbus 9050, 7300 GM Apeldoorn\n\nApeldoorn, 3 september 2026\n\nBeste mevrouw De Vries,\nWij hebben uw aangifte inkomstenbelasting over 2025 ontvangen. In deze brief leest u de voorlopige aanslag.", naar: map.appending(path: "scan0001.pdf"))
    maakPDF("Bol.com B.V.\nPapendorpseweg 100, Utrecht\n\nInvoice\nInvoice date: October 7, 2026\nOrder 1234-5678\nTotal: € 24,99 (koptelefoon)", naar: map.appending(path: "factuur.pdf"))
    try! Data("geen pdf".utf8).write(to: map.appending(path: "notities.txt"))

    let f = Facturen.gedeeld
    f.map = map
    await f.lees()
    let namen = f.voorstellen.map(\.nieuw).sorted()
    print("   voorstellen: \(namen)")
    zie("drie voorstellen", f.voorstellen.count == 3, "\(f.voorstellen.count), overgeslagen \(f.overgeslagen)")
    zie("Vattenfall 2026-10", namen.contains { $0.hasPrefix("2026-10 Vattenfall") })
    zie("Belastingdienst 2026-09", namen.contains { $0.hasPrefix("2026-09 Belastingdienst") })
    zie("Bol.com 2026-10", namen.contains { $0.hasPrefix("2026-10 Bol") })
    let voor = Set(try! FileManager.default.contentsOfDirectory(atPath: map.path))
    zie("niets hernoemd vóór de klik", voor == ["download (3).pdf", "scan0001.pdf", "factuur.pdf", "notities.txt"])
    if let i = f.voorstellen.firstIndex(where: { $0.url.lastPathComponent == "factuur.pdf" }) { f.voorstellen[i].mee = false }
    f.hernoem()
    let na = Set(try! FileManager.default.contentsOfDirectory(atPath: map.path))
    zie("twee hernoemd, uitgevinkte blijft", na.contains("factuur.pdf") && na.count == 4 && !na.contains("scan0001.pdf") && f.gedaan.count == 2, "\(na)")
    f.zetTerug()
    let terug = Set(try! FileManager.default.contentsOfDirectory(atPath: map.path))
    zie("zet terug", terug == voor, "\(terug)")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

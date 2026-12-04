// Toets van de kaart "Koppel <connector>" (17 nov 2026, Gedeeld/KoppelKaart.swift en App/KoppelKaartView.swift). Een nagebootste
// connector (Dropbox): de koppeling zet een nep-sleutel in het geheugen (Sleutelhanger.geheugen), Dropbox zelf is OAuth.nep.
// Bewijst: Koppel → gekoppeld → je vraag gaat precies één keer (ook bij twee tikken); Niet nu → nooit; na 10 minuten → nooit;
// afgebroken of mislukt → de kaart blijft en de vraag wacht nog. Plus de teksten en een tekening zonder venster (ImageRenderer)
// naar .toets/koppelkaart-*.png. Zonder netwerk, inloggen, echte Sleutelhanger of venster. Draai: sh toets-koppelkaart.sh
import Foundation
import SwiftUI
import AppKit

/// Gedeeld/Tekstgrootte.swift hangt aan UIKit; in de toets op de Mac de gewone maat.
func meeschalend(_ punten: CGFloat) -> CGFloat { punten }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
  if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
}

@main struct ToetsKoppelKaart {
  @MainActor static func main() async {
    let nu = Date()
    Sleutelhanger.geheugen = [:]; ConnectorStand.geheugen = [:]
    var dropboxZoekt = 0
    OAuth.nep = { m, url, _ in
      if url.contains("api.dropboxapi.com/2/files/search") || url.contains("files/list_folder") {
        dropboxZoekt += 1
        return ["matches": [["metadata": ["metadata": [".tag": "file", "name": "cv-robin.pdf", "path_display": "/Werk/cv-robin.pdf", "server_modified": "2026-11-10T08:00:00Z"]]]]]
      }
      throw ConnectorFout.dienst("onbekend \(m) \(url)")
    }
    let vraag = "waar is mijn cv in dropbox"
    let d = ConnectorDoel.dienst(.dropbox)
    /// De nagebootste koppeling: na de tik staat er een sleutel, dus Dropbox is aan.
    var koppelingen = 0
    let verbind: () async throws -> Void = { koppelingen += 1; Sleutelhanger.bewaar(Sleutels(toegang: "nep-dropbox", vernieuw: "", tot: nu.addingTimeInterval(3600), account: "robin@example.com"), .dropbox) }
    let aan: () -> Bool = { ChatRoute.echteStaat(d) == .aan }
    /// Wat de chat na "gekoppeld" doet (Chat.koppelVraag): de connector leest de vraag. Telt hoe vaak.
    var gesteld: [String] = []
    func naKoppelen(_ u: KoppelStroom.Uitkomst) async {
      guard case .gekoppeld(let q?) = u else { return }
      gesteld.append(q)
      if case .connector(_, let lees)? = ChatRoute.connector(q, nu: nu) { _ = await Connectors.vastMetKaarten(lees, nu: nu) }
    }

    // 0. Niet verbonden: de router geeft koppelEerst met je vraag; de kaart heeft de goedgekeurde teksten.
    check(!aan(), "begin: Dropbox niet verbonden")
    check(ChatRoute.connector(vraag, nu: nu) == .koppelEerst(d, oorspronkelijkeVraag: vraag), "router: koppelEerst(Dropbox) met je vraag")
    let k = KoppelKaartGegevens(doel: d)
    check(k.titel == "Koppel Dropbox", "titel", k.titel)
    check(KoppelKaartGegevens.ondertitel == "Daarna kijk ik meteen.", "ondertitel")
    check(KoppelKaartGegevens.nietNu == "Niet nu" && k.knop == "Koppel", "knoppen Niet nu en Koppel")
    check(k.gekoppeld == "Dropbox gekoppeld", "regel na koppelen", k.gekoppeld)
    check(KoppelKaartGegevens(doel: .eenMailbox).titel == "Koppel je mail" && KoppelKaartGegevens(doel: .notities).titel == "Zet Notities aan", "titels voor mail en schakelaars")
    let weigering = try! NSRegularExpression(pattern: #"\b(kan ik niet|i can'?t|kann ich nicht)\b"#, options: [.caseInsensitive])
    for z in [k.titel, KoppelKaartGegevens.ondertitel, k.gekoppeld, KoppelKaartGegevens.mislukt] { check(weigering.firstMatch(in: z, range: NSRange(z.startIndex..., in: z)) == nil, "geen weigering: \(z)") }
    check(!KoppelStroom.viaConnectors(d) && KoppelStroom.viaConnectors(.dienst(.icloud)) && KoppelStroom.viaConnectors(.dienst(.github)) && KoppelStroom.viaConnectors(.eenMailbox), "iCloud, GitHub en je mail via de lijst; Dropbox op de kaart")

    // 1. Koppel → gekoppeld → de vraag precies één keer, ook als je twee keer tikt.
    KoppelWacht.zet(d, vraag, nu: nu)
    let u1 = await KoppelStroom.koppel(d, verbind: verbind, isAan: aan, nu: { nu.addingTimeInterval(30) })
    check(u1 == .gekoppeld(vraag: vraag), "Koppel: gekoppeld met je vraag", "\(u1)")
    await naKoppelen(u1)
    let u2 = await KoppelStroom.koppel(d, verbind: verbind, isAan: aan, nu: { nu.addingTimeInterval(40) })
    check(u2 == .gekoppeld(vraag: nil), "tweede tik: gekoppeld, geen vraag meer", "\(u2)")
    await naKoppelen(u2)
    check(gesteld == [vraag], "de vraag ging precies één keer", "\(gesteld)")
    check(dropboxZoekt == 1, "Dropbox zocht precies één keer", "\(dropboxZoekt)")
    if case .connector(.dienst(.dropbox), let lees)? = ChatRoute.connector(vraag, nu: nu) {
      let v = await Connectors.vastMetKaarten(lees, nu: nu)
      check(v?.tekst.contains("cv-robin.pdf") == true, "na koppelen leest Dropbox de vraag (lijst met het bestand)", v?.tekst ?? "nil")
    } else { check(false, "na koppelen: de router kiest de connector") }

    // 2. Niet nu → de vraag gaat nooit.
    Sleutelhanger.geheugen = [:]; gesteld = []; dropboxZoekt = 0
    KoppelWacht.zet(d, vraag, nu: nu)
    KoppelStroom.nietNu(.dienst(.onedrive))
    check(KoppelWacht.wachtOp(d), "Niet nu op een andere kaart wist deze vraag niet")
    KoppelStroom.nietNu(d)
    check(!KoppelWacht.wachtOp(d), "Niet nu: niets bewaard")
    await naKoppelen(await KoppelStroom.koppel(d, verbind: verbind, isAan: aan, nu: { nu }))
    check(gesteld.isEmpty && dropboxZoekt == 0, "na Niet nu: later koppelen stelt de vraag niet", "\(gesteld)")

    // 3. Na 10 minuten → de vraag gaat niet meer; net binnen de 10 minuten wel.
    Sleutelhanger.geheugen = [:]; gesteld = []
    KoppelWacht.zet(d, vraag, nu: nu)
    await naKoppelen(await KoppelStroom.koppel(d, verbind: verbind, isAan: aan, nu: { nu.addingTimeInterval(601) }))
    check(gesteld.isEmpty, "na 10 minuten: geen vraag", "\(gesteld)")
    check(!KoppelWacht.wachtOp(d), "na 10 minuten: ook niet meer bewaard")
    Sleutelhanger.geheugen = [:]
    KoppelWacht.zet(d, vraag, nu: nu)
    await naKoppelen(await KoppelStroom.koppel(d, verbind: verbind, isAan: aan, nu: { nu.addingTimeInterval(599) }))
    check(gesteld == [vraag], "net binnen 10 minuten: één keer", "\(gesteld)")

    // 4. Afgebroken of mislukt: de kaart blijft, de vraag wacht nog, geen nieuwe poging vanzelf.
    Sleutelhanger.geheugen = [:]; gesteld = []; koppelingen = 0
    KoppelWacht.zet(d, vraag, nu: nu)
    let af = await KoppelStroom.koppel(d, verbind: { koppelingen += 1; throw ConnectorFout.afgebroken }, isAan: aan, nu: { nu })
    check(af == .afgebroken && KoppelWacht.wachtOp(d) && koppelingen == 1, "afgebroken: kaart blijft, vraag wacht, één poging", "\(af) \(koppelingen)")
    let mis = await KoppelStroom.koppel(d, verbind: { koppelingen += 1; throw ConnectorFout.dienst("timeout") }, isAan: aan, nu: { nu })
    check(mis == .mislukt && KoppelWacht.wachtOp(d) && koppelingen == 2, "mislukt: kaart blijft, vraag wacht", "\(mis)")
    let geenRecht = await KoppelStroom.koppel(d, verbind: { koppelingen += 1 }, isAan: { false }, nu: { nu })
    check(geenRecht == .mislukt && KoppelWacht.wachtOp(d), "ingelogd maar niet aan (geen recht): mislukt, vraag wacht")
    await naKoppelen(await KoppelStroom.koppel(d, verbind: verbind, isAan: aan, nu: { nu.addingTimeInterval(60) }))
    check(gesteld == [vraag], "daarna toch gekoppeld: de vraag één keer", "\(gesteld)")

    // 5. Via de lijst Connectors (iCloud Mail): sluiten zonder koppelen houdt de kaart; met koppelen de vraag één keer.
    gesteld = []
    let ic = ConnectorDoel.dienst(.icloud)
    KoppelWacht.zet(ic, "heb ik mail van de bank in icloud", nu: nu)
    check(KoppelStroom.naConnectors(ic, isAan: false, nu: nu) == nil && KoppelWacht.wachtOp(ic), "Connectors dicht zonder koppelen: kaart blijft")
    check(KoppelStroom.naConnectors(ic, isAan: true, nu: nu) == .gekoppeld(vraag: "heb ik mail van de bank in icloud"), "Connectors dicht na koppelen: de vraag")
    check(KoppelStroom.naConnectors(ic, isAan: true, nu: nu) == .gekoppeld(vraag: nil), "…en maar één keer")
    KoppelWacht.zet(.eenMailbox, "heb ik nog belangrijke mail", nu: nu)
    check(KoppelStroom.naConnectors(.eenMailbox, isAan: true, nu: nu) == .gekoppeld(vraag: "heb ik nog belangrijke mail"), "je mail: na koppelen de vraag")

    // 6. Een tekening zonder venster (ImageRenderer): open, bezig niet, gekoppeld; licht en donker, iPhone-breedte.
    for (naam, kaart, schema) in [("open-licht", KoppelKaartGegevens(doel: .dienst(.gmail)), ColorScheme.light), ("open-donker", KoppelKaartGegevens(doel: .dienst(.gmail)), .dark),
                                  ("mislukt", KoppelKaartGegevens(doel: .notities, stand: .mislukt), .light), ("gekoppeld", KoppelKaartGegevens(doel: .dienst(.dropbox), stand: .gekoppeld), .light)] {
      let v = KoppelKaart(k: kaart, koppel: {}, nietNu: {})
        .padding(Ruimte.groep).frame(width: 390, alignment: .leading)
        .background(schema == .dark ? Color.black : Color.white)
        .environment(\.colorScheme, schema)
      let r = ImageRenderer(content: v); r.scale = 2
      if let img = r.nsImage, let tiff = img.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
        let url = URL(fileURLWithPath: ".toets/koppelkaart-\(naam).png")
        try? png.write(to: url)
        check(png.count > 1000, "tekening \(naam)")
      } else { check(false, "tekening \(naam)") }
    }

    OAuth.nep = nil
    print("toets-koppelkaart: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

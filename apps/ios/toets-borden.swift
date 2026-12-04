// Tekent de borden van 23 nov (Mobbin) zonder venster en zonder simulator (ImageRenderer), licht en donker, in de taal van
// -AppleLanguages, en toetst wat eronder zit: Bezig (App/Bezig.swift), de kaart (App/Goedkeuring.swift) en de balk (App/Bon.swift).
//   sh toets-borden.sh        nl en de, naar bewijs-mobbin/
import AppKit
import SwiftUI

@MainActor @main struct ToetsBorden {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ kreeg: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + "  " + kreeg()) } }
  static let uit = ProcessInfo.processInfo.environment["UIT"] ?? "bewijs-mobbin"
  static var taal: String { MeloTaal.nu.rawValue }

  static func teken<V: View>(_ naam: String, hoog: CGFloat? = 844, @ViewBuilder _ v: () -> V) {
    for (schema, s) in [(ColorScheme.light, "licht"), (.dark, "donker")] {
      let beeld = ZStack(alignment: .bottom) {
        (schema == .dark ? Color.black : Color.white)
        v().frame(width: 390).frame(maxHeight: .infinity, alignment: .bottom)
      }
      .frame(width: 390).frame(height: hoog)
      .environment(\.colorScheme, schema)
      NSAppearance(named: schema == .dark ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance {
        let r = ImageRenderer(content: beeld); r.scale = 2
        if let c = r.cgImage, let png = NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:]) {
          try? png.write(to: URL(fileURLWithPath: "\(uit)/\(naam)-\(taal)-\(s).png"))
          check(png.count > 1500, "tekening \(naam) \(s)")
        } else { check(false, "tekening \(naam) \(s)") }
      }
    }
  }
  static func ballon(_ t: String) -> some View {
    Text(t).font(.system(size: 17)).padding(16).background(MeloKleur.vlak, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 48)
  }
  static func veld(_ t: String, stop: Bool) -> some View {
    HStack { Text(t).font(.system(size: 17)).foregroundStyle(MeloKleur.grijs); Spacer(); Image(systemName: stop ? "stop.fill" : "waveform").font(.system(size: 15, weight: .bold)).foregroundStyle(MeloKleur.opHoofd).frame(width: 34, height: 34).background(Circle().fill(MeloKleur.hoofd)) }
      .padding(.leading, 16).padding(.trailing, 8).frame(height: 56).background(MeloKleur.vlak, in: .capsule).padding(.horizontal, 16).padding(.bottom, 32)
  }

  static func main() async {
    try? FileManager.default.createDirectory(atPath: uit, withIntermediateDirectories: true)
    let vraag = L("Zet de mails van Bol.com in het archief", "Archive the emails from Bol.com", "Archiviere die Mails von Bol.com")
    let mails = [(L("Black Friday: tot 50% korting", "Black Friday: up to 50% off", "Black Friday: bis zu 50 % Rabatt"), L("Vandaag", "Today", "Heute")),
                 (L("Nieuwe deals voor jou", "New deals for you", "Neue Angebote für dich"), L("Gisteren", "Yesterday", "Gestern")),
                 (L("Beoordeel je aankoop", "Rate your purchase", "Bewerte deinen Einkauf"), "18 nov"),
                 (L("Je bestelling is bezorgd", "Your order was delivered", "Deine Bestellung wurde zugestellt"), "12 nov")]
    let doelen = mails.enumerated().map { MailDoel(bron: .outlook, id: "m\($0.offset)", titel: $0.element.0, regel: $0.element.1) }

    // Bezig
    let b = Bezig.gedeeld
    let k1 = b.begin(Bezig.mailLezen, eerstJij: true, los: true)
    check(b.aan && b.los && b.eerstJij && b.stappen.count == 1 && b.stappen[0].klaar == false, "bezig: eerste stap loopt")
    b.stap(Bezig.mailsGevonden(4, van: "Bol.com"), klaar: Bezig.mailGelezen)
    check(b.stappen.count == 2 && b.stappen[0].klaar && b.stappen[0].tekst == Bezig.mailGelezen && !b.stappen[1].klaar, "bezig: gelezen is af, gevonden loopt")
    b.stap(Bezig.kaartMaken)
    check(b.stappen.map(\.klaar) == [true, true, false], "bezig: twee vinkjes en één draaiend")
    teken("8-bezig") {
      VStack(spacing: 32) { ballon(vraag); BezigKaart(); Spacer() }.padding(.horizontal, 16).padding(.top, 96)
        .overlay(alignment: .bottom) { veld(L("Vraag verder", "Ask more", "Frag weiter"), stop: true) }
    }
    b.kaart(Bezig.vondMails(4, van: "Bol.com"))
    check(b.vondst != nil && b.stappen.allSatisfy(\.klaar), "bezig: de kaart staat er, niets draait meer")

    // De kaart, met de echte weg (Goedkeuring.vraagLijstMetTik) en de poort
    let g = Goedkeuring.gedeeld
    let h = MailActies.handeling(.archiveer, doelen)
    let verzoek = Goedkeuring.Verzoek(soort: .wijzig, waar: MailActies.onderkop(.outlook, adres: "", actie: .archiveer), wat: "", titel: MailActie.archiveer.vraag,
                                      items: doelen.map { .init(id: MailActies.sleutel($0), titel: $0.titel, regel: $0.regel) },
                                      jaPerAantal: (0...4).map { MailActie.archiveer.ja($0) }, handeling: h)
    let zonder = await g.vraagLijstMetTik(verzoek)
    check(zonder == nil, "geen kaart in beeld: nee")
    g.kijkers = 1
    let wacht = Task { await g.vraagLijstMetTik(verzoek) }
    while g.verzoek == nil { try? await Task.sleep(for: .milliseconds(5)) }
    check(g.aan.count == 4 && verzoek.ja(aan: g.aan.count) == MailActie.archiveer.ja(4), "kaart: vier aan, de knop zegt vier")
    teken("9-kaart") {
      VStack(spacing: 32) { ballon(vraag); BezigKaart(); Spacer() }.padding(.horizontal, 16).padding(.top, 96)
        .overlay(alignment: .bottom) { GoedkeuringKaart().padding(.bottom, 16) }
    }
    g.aan = []
    check(verzoek.ja(aan: 0) == MailActie.archiveer.ja(0), "kaart: niets aan = Kies eerst een mail")
    teken("9-kaart-niets", hoog: 520) { GoedkeuringKaart().padding(.bottom, 16) }
    g.aan = Set(doelen.dropFirst().map(MailActies.sleutel))
    teken("9-kaart-drie", hoog: 520) { GoedkeuringKaart().padding(.bottom, 16) }
    check(verzoek.ja(aan: g.aan.count) == MailActie.archiveer.ja(3), "kaart: drie aan, de knop zegt drie")
    g.antwoord(true, voor: verzoek.id)
    let na = await wacht.value
    check(na?.0.count == 3, "ja: precies de drie aangevinkte")
    // Poort: de uitgevoerde actie moet precies de kaart zijn.
    let drie = MailActies.gekozen(doelen, aan: na?.0 ?? [])
    if let tik = na?.1 {
      if case .nee = Poort.mag(MailActies.handeling(.prullenbak, drie), tik) { check(true, "poort: deze tik is niet voor de Prullenbak") } else { check(false, "poort: deze tik is niet voor de Prullenbak") }
      if case .nee = Poort.mag(MailActies.handeling(.archiveer, doelen), tik) { check(true, "poort: de uitgevinkte mail mag niet mee") } else { check(false, "poort: de uitgevinkte mail mag niet mee") }
      if case .nee = Poort.mag(MailActies.handeling(.archiveer, drie), tik) { check(false, "poort: precies de kaart mag") } else { check(true, "poort: precies de kaart mag") }
    } else { check(false, "er is een toestemming na ja") }
    check(b.vondst == nil && b.stappen.count == 1 && !b.eerstJij, "na ja: Melo doet het nu")
    b.klaar(k1)
    check(!b.aan && b.stappen.isEmpty && !b.los, "klaar: de stappen weg")
    b.gedaan("te laat")
    check(b.stappen.isEmpty, "een late stap van een klus die al klaar is telt niet")

    // Nee = niets
    let w2 = Task { await g.vraagLijstMetTik(verzoek) }
    while g.verzoek == nil { try? await Task.sleep(for: .milliseconds(5)) }
    g.antwoord(false, voor: verzoek.id)
    check(await w2.value == nil && g.verzoek == nil, "nee: geen toestemming")
    // Een bericht versturen: zonder lijst
    let los = Goedkeuring.Verzoek(soort: .verwijder, waar: L("Alleen in je Melo-map. Verwijderen gaat naar de Prullenbak.", "Only in your Melo folder. Deleting moves it to the Trash.", "Nur in deinem Melo-Ordner. Löschen legt in den Papierkorb."), wat: L("Notitie.md naar de Prullenbak?", "Move Notes.md to the Trash?", "Notiz.md in den Papierkorb?"))
    let w3 = Task { await g.vraag(los) }
    while g.verzoek == nil { try? await Task.sleep(for: .milliseconds(5)) }
    teken("9-kaart-verwijder", hoog: 400) { GoedkeuringKaart().padding(.bottom, 16) }
    g.antwoord(false, voor: los.id); _ = await w3.value

    // Gedaan: de bon en de balk
    let u = MailUitslag(actie: .archiveer, gelukt: doelen)
    let bon = MailActie.archiveer.bon(4), id = UUID()
    var tikken = 0
    let balk = TerugBalkStand.gedeeld
    balk.toon(bij: id, tekst: bon, knop: "", doe: { tikken += 1 })
    check(balk.balk == nil, "niet terug te zetten: geen balk")
    balk.toon(bij: id, tekst: bon, knop: L("Zet terug", "Undo", "Rückgängig"), doe: { tikken += 1 })
    check(balk.balk?.id == id && TerugBalkStand.tijd == 8, "balk: 8 seconden")
    teken("10-gedaan") {
      VStack(alignment: .leading, spacing: 16) {
        ballon(vraag).padding(.bottom, 16)
        BonRegel(titel: bon, regel: MailActies.nagekeken(u), knop: L("Zet terug", "Undo", "Rückgängig")) {}
        Text(MailActies.antwoord(u, van: "Bol.com")).font(.system(size: 17)).foregroundStyle(MeloKleur.tekst)
        Spacer()
      }.padding(.horizontal, 16).padding(.top, 96)
      .overlay(alignment: .bottom) { VStack(spacing: 0) { TerugBalk(vast: 0.7); veld(L("Vraag verder", "Ask more", "Frag weiter"), stop: false) } }
    }
    balk.weg(UUID())
    check(balk.balk != nil, "balk: weg voor een andere bon doet niets")
    balk.tik(); balk.tik()
    check(tikken == 1 && balk.balk == nil, "balk: één tik, één keer terug, dan weg", "\(tikken)")
    balk.toon(bij: id, tekst: bon, knop: "x", doe: { tikken += 1 }); balk.weg(id); balk.tik()
    check(tikken == 1, "balk weg: een late tik doet niets")
    teken("10-bon-lang", hoog: 420) {
      VStack(spacing: 16) {
        BonRegel(titel: bon, regel: MailActies.nagekeken(u), knop: L("Zet terug", "Undo", "Rückgängig"), stand: .bezig) {}
        BonRegel(titel: bon, regel: "Outlook", knop: L("Zet je vorige antwoord terug", "Restore your previous reply", "Vorige Antwort wiederherstellen")) {}
        BonRegel(titel: bon, regel: "", knop: "x", stand: .terug(MailActie.terugNaarInbox.gedaan(4) + ".")) {}
      }.padding(16)
    }
    meer()
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

/// Color(hex:) staat in App/Vorm.swift; hier zonder die lijst.
extension Color { init(hex: UInt32) { self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

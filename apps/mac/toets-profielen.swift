// Toets voor Profielen.swift (28 nov 2026): wie ben jij, kaartje na ontgrendelen, eigen map en Pro-bewijs per profiel.
// Draaien: ./toets-profielen.sh. Tijdelijke map en eigen UserDefaults: raakt niets van Melo.
import Foundation

enum Kluis { nonisolated(unsafe) static var map = FileManager.default.temporaryDirectory.appendingPathComponent("toets-profielen-\(UUID().uuidString)", isDirectory: true) }

var fouten = 0
func kijk(_ ok: Bool, _ wat: String) { print(ok ? "✓ \(wat)" : "✗ \(wat)"); if !ok { fouten += 1 } }

@main struct Toets {
  static func main() {
    let naam = "toets-profielen-\(UUID().uuidString)"
    let d = UserDefaults(suiteName: naam)!
    Profielen.d = d
    Profielen.basis = Kluis.map
    // Het Pro-bewijs staat sinds 29 nov per profiel in de sleutelhanger (Zoekbewijs.swift); hier een woordenboek.
    nonisolated(unsafe) var kast: [String: String] = [:]
    Zoekbewijs.opslag = .init(lees: { kast[$0] }, schrijf: { kast[$0] = $1 })
    Zoekbewijs.profiel = { Profielen.huidig }
    Zoekbewijs.d = d
    // Verhuizen: het oude losse bewijs gaat één keer naar de sleutelhanger en is daarna weg uit UserDefaults.
    d.set("oud-bewijs", forKey: "zoekbewijs")
    Zoekbewijs.verhuis(oudVan: MeloProfiel.hoofdID)
    kijk(kast[MeloProfiel.hoofdID] == "oud-bewijs" && d.object(forKey: "zoekbewijs") == nil, "oud bewijs naar de sleutelhanger, uit UserDefaults")
    let basis = Kluis.map

    // Eén persoon: niets verandert.
    Zoekbewijs.waarde = "bewijs-van-jou"
    Profielen.start()
    kijk(!Profielen.moetKiezen && Kluis.map == basis && Zoekbewijs.waarde == "bewijs-van-jou", "alleen jij: geen Wie ben jij?, je eigen map en Pro")

    // Een tweede profiel: codes moeten kloppen.
    kijk(Profielen.voegToe(naam: "Noor", slot: .code, code: "12", hoofdNaam: "Robin", hoofdSlot: .touchID, hoofdCode: nil) == nil, "code van 2 cijfers mag niet")
    kijk(Profielen.voegToe(naam: "", slot: .touchID, code: nil, hoofdNaam: "Robin", hoofdSlot: .touchID, hoofdCode: nil) == nil, "zonder naam mag niet")
    let noor = Profielen.voegToe(naam: "Noor", slot: .code, code: "4821", hoofdNaam: "Robin", hoofdSlot: .touchID, hoofdCode: nil)!
    kijk(Profielen.lijst.count == 2 && Profielen.lijst[0].id == MeloProfiel.hoofdID && Profielen.aan, "eerste extra profiel: jij komt er zelf ook in")
    kijk(Profielen.lijst[1].codeHash != nil && !(Profielen.lijst[1].codeHash ?? "").contains("4821"), "de code zelf staat nergens, alleen een hash")
    kijk(Profielen.controleer(noor, code: "4821") && !Profielen.controleer(noor, code: "4822"), "code controleren")

    // Volgende start zonder kaartje: dicht, lege map, geen Pro-bewijs zichtbaar.
    Profielen.start()
    kijk(Profielen.moetKiezen && Kluis.map != basis && Zoekbewijs.waarde == nil, "zonder kaartje: Wie ben jij?, lege map, geen Pro-bewijs")

    // Noor ontgrendelt: eigen map, nog geen Pro.
    Profielen.zetKaart(noor.id)
    Profielen.start()
    kijk(Profielen.huidig == noor.id && Kluis.map == basis.appendingPathComponent("Profielen/\(noor.id)", isDirectory: true), "kaartje: Noor open, eigen map")
    kijk(Zoekbewijs.waarde == nil, "Noor ziet het Pro-bewijs van Robin niet")
    Zoekbewijs.waarde = "bewijs-van-noor"
    kijk(d.dictionary(forKey: Profielen.kaartSleutel) == nil, "het kaartje is meteen weg")

    // Terug naar Robin: zijn eigen Pro-bewijs, en dat van Noor blijft bij Noor.
    Profielen.zetKaart(MeloProfiel.hoofdID)
    Profielen.start()
    kijk(Kluis.map == basis && Zoekbewijs.waarde == "bewijs-van-jou", "Robin weer open: zijn map en zijn Pro-bewijs")
    Profielen.zetKaart(noor.id)
    Profielen.start()
    kijk(Zoekbewijs.waarde == "bewijs-van-noor", "Noor weer open: haar eigen Pro-bewijs")

    // Een oud of vervalst kaartje werkt niet.
    let nu = Date()
    Profielen.zetKaart(noor.id, nu: nu.addingTimeInterval(-60))
    Profielen.start(nu: nu)
    kijk(Profielen.moetKiezen, "kaartje van een minuut oud: dicht")
    d.set(["id": noor.id, "tot": nu.timeIntervalSince1970 + 3600], forKey: Profielen.kaartSleutel)
    Profielen.start(nu: nu)
    kijk(Profielen.moetKiezen, "kaartje dat te lang geldig zou zijn: dicht")
    d.set(["id": "onbekend", "tot": nu.timeIntervalSince1970 + 10], forKey: Profielen.kaartSleutel)
    Profielen.start(nu: nu)
    kijk(Profielen.moetKiezen, "kaartje voor een profiel dat niet bestaat: dicht")

    // Verwijderen: het hoofdprofiel kan niet weg; met één profiel over geen Wie ben jij? meer.
    Profielen.verwijder(MeloProfiel.hoofdID)
    kijk(Profielen.lijst.count == 2, "het hoofdprofiel kan niet weg")
    Profielen.verwijder(noor.id)
    kijk(Profielen.lijst.isEmpty && !Profielen.aan, "Noor weg: weer alleen jij")
    kijk(!FileManager.default.fileExists(atPath: basis.appendingPathComponent("Profielen/\(noor.id)").path), "de map van Noor is gewist")

    UserDefaults.standard.removePersistentDomain(forName: naam)
    try? FileManager.default.removeItem(at: basis)
    print(fouten == 0 ? "Alles goed." : "\(fouten) fout(en).")
    exit(fouten == 0 ? 0 : 1)
  }
}

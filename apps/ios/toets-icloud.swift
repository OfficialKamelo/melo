// Toetst Gedeeld/ICloudRegels.swift: geheugen en Melo-map samenvoegen tussen iPhone en Mac. Draai: sh toets-icloud.sh
import Foundation

@main struct ToetsICloud {
  static func main() {
    var goed = 0, fout = 0
    func zie(_ naam: String, _ ok: Bool) { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)") } }
    typealias G = ICloudRegels.Geheugen
    let t0 = Date(timeIntervalSince1970: 1_800_000_000), nu = t0.addingTimeInterval(86_400)
    func f(_ s: String, _ d: Date = t0, weg: Bool = false) -> ICloudRegels.Feit { .init(tekst: s, datum: d, bron: "gesprek", gevoelig: false, weg: weg, gewijzigd: d) }
    func teksten(_ g: G) -> [String] { g.levend.map(\.tekst).sorted() }

    // Eerste keer: optellen, nooit wissen.
    let iphone = G(naam: "Sam", feiten: [f("Ik woon in Utrecht")])
    let mac = G(feiten: [f("Ik heb een hond")])
    let eerst = ICloudRegels.samen(lokaal: iphone, wolk: mac, basis: nil, nu: nu)
    zie("eerste keer: beide feiten", teksten(eerst) == ["Ik heb een hond", "Ik woon in Utrecht"])
    zie("eerste keer: naam van hier", eerst.naam == "Sam")
    zie("lege iCloud: alles van hier", teksten(ICloudRegels.samen(lokaal: iphone, wolk: nil, basis: nil, nu: nu)) == ["Ik woon in Utrecht"])
    zie("andere hoofdletters = hetzelfde feit", ICloudRegels.samen(lokaal: G(feiten: [f("ik woon in  Utrecht")]), wolk: iphone, basis: nil, nu: nu).levend.count == 1)

    // Hier gewist sinds de vorige keer: grafsteen in iCloud.
    let basis = eerst
    let hierZonder = G(naam: "Sam", feiten: [f("Ik heb een hond")])
    let na = ICloudRegels.samen(lokaal: hierZonder, wolk: eerst, basis: basis, nu: nu)
    zie("hier gewist: weg", teksten(na) == ["Ik heb een hond"])
    zie("hier gewist: grafsteen", na.feiten.contains { $0.tekst == "Ik woon in Utrecht" && $0.weg })
    // Het andere toestel ziet de grafsteen en wist ook.
    let ander = ICloudRegels.samen(lokaal: G(naam: "Sam", feiten: [f("Ik woon in Utrecht"), f("Ik heb een hond")]), wolk: na, basis: basis, nu: nu.addingTimeInterval(60))
    zie("ander toestel wist ook", teksten(ander) == ["Ik heb een hond"])
    // Na de grafsteen opnieuw onthouden (nieuwer): blijft.
    let weer = ICloudRegels.samen(lokaal: G(feiten: [f("Ik woon in Utrecht", nu.addingTimeInterval(3600))]), wolk: na, basis: G(), nu: nu.addingTimeInterval(7200))
    zie("opnieuw onthouden na wissen: blijft", teksten(weer) == ["Ik heb een hond", "Ik woon in Utrecht"])
    // Nieuw in iCloud, nooit hier geweest: ophalen.
    let opgehaald = ICloudRegels.samen(lokaal: G(), wolk: G(feiten: [f("Ik speel padel")]), basis: G(), nu: nu)
    zie("nieuw van het andere toestel: ophalen", teksten(opgehaald) == ["Ik speel padel"])
    // Oude grafstenen gaan weg.
    let oud = ICloudRegels.samen(lokaal: G(), wolk: G(feiten: [f("x", t0.addingTimeInterval(-100 * 86_400), weg: true)]), basis: G(), nu: nu)
    zie("grafsteen ouder dan 90 dagen weg", oud.feiten.isEmpty)
    // Naam: hier veranderd wint; anders iCloud.
    let naamB = G(naam: "Sam"), naamW = G(naam: "Sammy", naamGewijzigd: t0)
    zie("naam: iCloud als hier niets veranderde", ICloudRegels.samen(lokaal: naamB, wolk: naamW, basis: naamB, nu: nu).naam == "Sammy")
    zie("naam: hier veranderd wint", ICloudRegels.samen(lokaal: G(naam: "S."), wolk: naamW, basis: naamB, nu: nu).naam == "S.")

    // Bestanden
    let a = t0, b = t0.addingTimeInterval(600)
    zie("nieuw hier: naar iCloud", ICloudRegels.plan(lokaal: ["x.md": a], wolk: [:], basis: [:]) == [.naarWolk("x.md")])
    zie("nieuw in iCloud: hierheen", ICloudRegels.plan(lokaal: [:], wolk: ["x.md": a], basis: [:]) == [.naarHier("x.md")])
    zie("gelijk: niets", ICloudRegels.plan(lokaal: ["x.md": a], wolk: ["x.md": a.addingTimeInterval(1)], basis: [:]).isEmpty)
    zie("nieuwer hier: naar iCloud", ICloudRegels.plan(lokaal: ["x.md": b], wolk: ["x.md": a], basis: [:]) == [.naarWolk("x.md")])
    zie("nieuwer in iCloud: hierheen", ICloudRegels.plan(lokaal: ["x.md": a], wolk: ["x.md": b], basis: [:]) == [.naarHier("x.md")])
    zie("op het andere toestel gewist: hier wissen", ICloudRegels.plan(lokaal: ["x.md": a], wolk: [:], basis: ["x.md": a]) == [.wisHier("x.md")])
    zie("gewist daar maar hier veranderd: terug naar iCloud", ICloudRegels.plan(lokaal: ["x.md": b], wolk: [:], basis: ["x.md": a]) == [.naarWolk("x.md")])
    zie("hier gewist: in iCloud wissen", ICloudRegels.plan(lokaal: [:], wolk: ["x.md": a], basis: ["x.md": a]) == [.wisWolk("x.md")])
    zie("eerste keer wist nooit", !ICloudRegels.plan(lokaal: ["a": a], wolk: ["b": a], basis: [:]).contains { if case .wisHier = $0 { return true }; if case .wisWolk = $0 { return true }; return false })
    zie("verborgen en plaatshouders doen niet mee", !ICloudRegels.doetMee(".DS_Store") && !ICloudRegels.doetMee("documenten/.x.pdf.icloud") && ICloudRegels.doetMee("documenten/2026-11-12 Brief.pdf"))
    zie("proefbestanden niet", !ICloudRegels.doetMee("koppelcode.txt") && !ICloudRegels.doetMee("proef/x.json"))
    // 15 nov: uitvoer van een meetrun staat in Documents (= de Melo-map op de iPhone) en is geen bron en geen iCloud.
    zie("meetuitvoer niet", !ICloudRegels.doetMee("moeilijk-meting.txt") && !ICloudRegels.doetMee("meting.txt") && ICloudRegels.vanDeApp("Moeilijk-Meting.txt"))
    zie("gewone notities wel", ICloudRegels.doetMee("notities/2026-11-15 Meting bloeddruk.md") && ICloudRegels.doetMee("documenten/meting.pdf") && !ICloudRegels.vanDeApp("Brief.txt"))
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

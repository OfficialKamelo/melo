// Toets: een gesprek komt na heropenen terug mét zijn bestanden, plaatjes en "in Agenda gezet" (ronde 1, 8 nov; FUNCTIES-8NOV:
// "gemaakte bestanden, plaatjes en Staat in Agenda verdwijnen nog bij heropenen"). Zonder scherm, in een eigen map: je echte
// gesprekken blijven onaangeroerd.
//   sh toets-herstel.sh
import Foundation

@main @MainActor struct ToetsHerstel {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)") }
  }

  static func main() async {
    let fm = FileManager.default
    let plek = fm.temporaryDirectory.appending(path: "toets-herstel-\(UUID().uuidString)", directoryHint: .isDirectory)
    let tmp = fm.temporaryDirectory.appending(path: "toets-herstel-tmp-\(UUID().uuidString)", directoryHint: .isDirectory)
    try? fm.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: plek); try? fm.removeItem(at: tmp) }
    UserDefaults.standard.set(true, forKey: Bewaard.instelling)

    // Een gesprek: vraag, antwoord met pdf, vraag, antwoord met plaatje, typkaart in Agenda.
    let pdf = tmp.appending(path: "Romeinen.pdf"); try? Data("%PDF-1.4 proef".utf8).write(to: pdf)
    let png = tmp.appending(path: "kameleon.png"); try? Data([0x89, 0x50, 0x4E, 0x47]).write(to: png)
    let v1 = MeloBericht(ik: true, tekst: "Maak een pdf over de Romeinen"), a1 = MeloBericht(ik: false, tekst: "Hier is je pdf.")
    let v2 = MeloBericht(ik: true, tekst: "Maak een plaatje van een kameleon"), a2 = MeloBericht(ik: false, tekst: "Hier is je plaatje.")
    // Een Duitse vraag (8 nov): de taal van de vraag blijft bij het bericht, zodat de klaar-kaart weer in het Duits tekent.
    let (v3, a3) = MeloTaal.$vraag.withValue(.de) {
      (MeloBericht(ik: true, tekst: "Zahnarzt Freitag 15 Uhr"), MeloBericht(ik: false, tekst: "Eingetragen: Zahnarzt, Freitag 15:00."))
    }
    var a1v = MeloBericht(ik: false, tekst: "KL 1234 gaat op tijd.")
    a1v.vlucht = VluchtStand(nummer: VluchtNummer(iata: "KL", nummer: 1234), datum: "2026-11-09", gate: "D7", opgehaald: Date(timeIntervalSince1970: 1_794_000_000))
    let gesprek = UUID()
    let gezet = Date(timeIntervalSince1970: 1_794_000_000)
    let klaar = BewaardKlaar(soort: "afspraak", titel: "Tandarts", dag: nil, begin: gezet.addingTimeInterval(86_400), tot: nil, minuten: 60, plek: "", gezetOp: gezet)
    let b = Bewaard(map: plek)
    b.bewaar(id: gesprek, berichten: [v1, a1, v2, a2, v3, a3, MeloBericht(ik: true, tekst: "Volg KL1234"), a1v],
             bestanden: [a1.id: (pdf, BewaardBijlage(naam: a1.id.uuidString + "/Romeinen.pdf", soort: "pdf", aantal: 2))],
             plaatjes: [a2.id: (png, BewaardBijlage(naam: a2.id.uuidString + "/kameleon.png", soort: "png", onderwerp: "een kameleon", stijl: "illustratie"))],
             klaar: [a3.id: [klaar]])

    // tmp leeg, zoals iOS of Bestanden.ruimOp na een dag doet; dan opnieuw inlezen alsof de app opnieuw start.
    try? fm.removeItem(at: tmp)
    let her = Bewaard(map: plek)
    guard let g = her.lijst.first(where: { $0.id == gesprek }) else { kijk(false, "gesprek terug na opnieuw inlezen"); return }
    kijk(g.regels.count == 8, "acht regels terug")
    kijk(g.regels[5].taal == "de" && g.regels[4].taal == "de", "taal van de Duitse vraag bewaard")
    kijk(g.regels.first?.taal == nil, "zonder andere taal: niets bewaard (taal van het toestel)")
    kijk(Array(g.regels.map(\.id).prefix(6)) == [v1, a1, v2, a2, v3, a3].map { Optional($0.id) }, "elk bericht houdt zijn id")
    kijk(g.regels[7].vlucht?.gate == "D7" && g.regels[7].vlucht?.nummer.nummer == 1234, "vluchtkaart terug na heropenen")
    let r1 = g.regels[1], r2 = g.regels[3], r3 = g.regels[5]
    kijk(r1.bestand.flatMap { her.url($0, gesprek: gesprek) }.map { fm.fileExists(atPath: $0.path) } == true, "pdf staat er nog, ook nu tmp leeg is")
    kijk(r1.bestand?.soort == "pdf" && r1.bestand?.aantal == 2, "pdf: soort en aantal pagina's")
    kijk(r2.plaatje.flatMap { her.url($0, gesprek: gesprek) } != nil && r2.plaatje?.onderwerp == "een kameleon", "plaatje staat er nog, met onderwerp")
    kijk(r3.klaar?.first?.titel == "Tandarts" && r3.klaar?.first?.gezetOp == gezet, "klaar-kaart: wat en wanneer gezet")
    kijk(her.url(r1.bestand!, gesprek: gesprek)?.path.hasPrefix(plek.path) == true, "bestand staat in de map van de gesprekken (versleuteld, geen back-up)")

    // Openen zonder iets te veranderen: niet opnieuw geschreven (anders schoof het gesprek bovenaan).
    let ander = UUID()
    her.bewaar(id: ander, berichten: [MeloBericht(ik: true, tekst: "Hoi"), MeloBericht(ik: false, tekst: "Hallo!")])
    var t1 = MeloBericht(ik: true, tekst: r1.tekst); t1.id = r1.id!
    let terug = g.regels.map { r -> MeloBericht in var m = MeloBericht(ik: r.ik, tekst: r.tekst); m.id = r.id!; m.vlucht = r.vlucht; m.taal = r.taal.flatMap(MeloTaal.init(rawValue:)); return m }
    her.bewaar(id: gesprek, berichten: terug,
               bestanden: [r1.id!: (her.url(r1.bestand!, gesprek: gesprek)!, r1.bestand!)],
               plaatjes: [r2.id!: (her.url(r2.plaatje!, gesprek: gesprek)!, r2.plaatje!)],
               klaar: [r3.id!: r3.klaar!])
    kijk(her.lijst.first?.id == ander, "alleen openen schuift het gesprek niet naar boven")

    // Een oud bestand van vóór vandaag (zonder id, bestand, klaar) leest gewoon.
    let oud = UUID()
    let json = #"{"id":"\#(oud.uuidString)","datum":800000000,"titel":"Oud","regels":[{"ik":true,"tekst":"Hoe laat?"},{"ik":false,"tekst":"14:00"}]}"#
    try? Data(json.utf8).write(to: plek.appending(path: oud.uuidString + ".json"))
    let metOud = Bewaard(map: plek)
    let o = metOud.lijst.first { $0.id == oud }
    kijk(o?.regels.count == 2 && o?.regels.allSatisfy { $0.id == nil && $0.bestand == nil && $0.klaar == nil } == true, "oud gesprek zonder nieuwe velden leest")

    // Bestand weg uit de map: url geeft nil (de chat zegt dan dat het er niet meer is).
    let p = metOud.url(r1.bestand!, gesprek: gesprek)!
    try? fm.removeItem(at: p)
    kijk(metOud.url(r1.bestand!, gesprek: gesprek) == nil, "ontbrekend bestand: nil, geen kapotte kaart")

    // Gesprek wissen: de bijlagen gaan mee.
    metOud.wis(gesprek)
    kijk(!fm.fileExists(atPath: metOud.bijlageMap(gesprek).path), "wissen haalt de bestanden en plaatjes mee weg")
    metOud.wisAlles()
    kijk((try? fm.contentsOfDirectory(atPath: plek.path))?.isEmpty == true, "alles wissen: map leeg")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

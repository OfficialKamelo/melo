// Toetst Abonnement.swift en MailVondsten.swift: een bevestigingsmail wordt een abonnement met prijs, begin, looptijd,
// opzegtermijn, proefperiode en opzeglink; de laatste opzegdag klopt; een link van een ander domein telt niet; een gewone
// nieuwsbrief of verdachte mail geeft niets. Op de Mac, zonder model en zonder agenda. Draai: sh toets-abonnement.sh
import Foundation

@main struct ToetsAbonnement {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k = Calendar.current
  static func dag(_ j: Int, _ m: Int, _ d: Int) -> Date { k.date(from: DateComponents(year: j, month: m, day: d))! }
  static let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 9))!

  static let sportschool = """
  Welkom bij Basic-Fit!
  Je lidmaatschap gaat in op 18 november 2026. Je betaalt € 29,99 per 4 weken.
  Je hebt een jaarabonnement met een looptijd van 12 maanden. Daarna wordt je lidmaatschap automatisch verlengd en kun je
  maandelijks opzeggen. Opzeggen kan via https://mijn.basic-fit.com/opzeggen met een opzegtermijn van 1 maand.
  """
  static let streaming = """
  Welkom bij Videoland
  Je abonnement is gestart op 17 november 2026. Je proefperiode van 7 dagen is gratis, daarna € 7,99 per maand.
  Je abonnement is maandelijks opzegbaar. Beheer je account: https://www.videoland.com/account
  """
  static let krant = """
  Bevestiging van je abonnement
  Bedankt voor je bestelling. Je abonnement op NRC begint op 1 december 2026 en kost € 24,50 per maand.
  De minimale looptijd is 6 maanden, daarna wordt het stilzwijgend verlengd. De opzegtermijn is 3 maanden.
  Opzeggen? Mail naar opzeggen@nrc.nl.
  """
  static let vreemdeLink = """
  Welkom bij Basic-Fit!
  Je lidmaatschap gaat in op 18 november 2026. Je betaalt € 29,99 per 4 weken. Opzeggen: https://basic-fit-opzeggen.net/stop
  """
  static let nieuwsbrief = """
  Nieuw bij Videoland deze week: tien nieuwe series. Kijk nu op https://www.videoland.com/nieuw
  """
  static let rekening = """
  Vattenfall
  Je factuur voor november
  Totaal te betalen € 86,40
  We schrijven het bedrag niet automatisch af. Betaal vóór 4 december 2026 op NL00 BANK 0000 0000 00.
  """

  static func main() {
    let a = Abonnementen.lees(sportschool, naam: "Basic-Fit", domein: "basic-fit.com", nu: nu)
    zie("sportschool: herkend", a != nil)
    zie("sportschool: prijs", a?.prijs == "€ 29,99" && a?.per == "per 4 weken", "\(String(describing: a?.prijs)) \(String(describing: a?.per))")
    zie("sportschool: begin", a?.begin == dag(2026, 11, 18), "\(String(describing: a?.begin))")
    zie("sportschool: looptijd 12", a?.looptijdMaanden == 12, "\(String(describing: a?.looptijdMaanden))")
    zie("sportschool: verlengt", a?.verlengt == true)
    zie("sportschool: opzegtermijn 1 maand", a?.opzegtermijn == .maanden(1), "\(String(describing: a?.opzegtermijn))")
    zie("sportschool: opzeglink", a?.opzegLink?.absoluteString == "https://mijn.basic-fit.com/opzeggen", "\(String(describing: a?.opzegLink))")
    zie("sportschool: laatste opzegdag 18 oktober 2027", a?.laatsteOpzegdag() == dag(2027, 10, 18), "\(String(describing: a?.laatsteOpzegdag()))")
    let p = a.map { Abonnementen.punten($0, taal: "nl", nu: nu) } ?? []
    zie("sportschool: één agendapunt", p.count == 1 && p.first?.titel == "Laatste dag opzeggen: Basic-Fit", "\(p)")
    zie("sportschool: notitie zegt hoe berekend", p.first?.notitie.contains("Berekend") == true, "\(String(describing: p.first?.notitie))")

    let v = Abonnementen.lees(streaming, naam: "Videoland", domein: "videoland.com", nu: nu)
    zie("streaming: prijs per maand", v?.prijs == "€ 7,99" && v?.per == "per maand", "\(String(describing: v))")
    zie("streaming: maandelijks, geen looptijd", v?.looptijdMaanden == nil)
    zie("streaming: proef tot 23 november", v?.proefTot == dag(2026, 11, 23), "\(String(describing: v?.proefTot))")
    zie("streaming: accountlink", v?.opzegLink?.host == "www.videoland.com", "\(String(describing: v?.opzegLink))")
    let pv = v.map { Abonnementen.punten($0, taal: "nl", nu: nu) } ?? []
    zie("streaming: punt proefperiode", pv.map(\.titel) == ["Proefperiode eindigt: Videoland"], "\(pv.map(\.titel))")

    let n = Abonnementen.lees(krant, naam: "NRC", domein: "nrc.nl", nu: nu)
    zie("krant: looptijd 6, begin 1 dec", n?.looptijdMaanden == 6 && n?.begin == dag(2026, 12, 1), "\(String(describing: n))")
    zie("krant: 3 maanden opzegtermijn wordt 1 maand (NL)", n?.laatsteOpzegdag() == dag(2027, 5, 1), "\(String(describing: n?.laatsteOpzegdag()))")
    zie("krant: opzegmail", n?.opzegMail == "opzeggen@nrc.nl", "\(String(describing: n?.opzegMail))")

    let x = Abonnementen.lees(vreemdeLink, naam: "Basic-Fit", domein: "basic-fit.com", nu: nu)
    zie("link van ander domein telt niet", x != nil && x?.opzegLink == nil, "\(String(describing: x?.opzegLink))")
    zie("nieuwsbrief: geen abonnement", Abonnementen.lees(nieuwsbrief, naam: "Videoland", domein: "videoland.com", nu: nu) == nil)
    zie("rekening: geen abonnement", Abonnementen.lees(rekening, naam: "Vattenfall", domein: "vattenfall.nl", nu: nu) == nil)

    let mails = [
      MailInvoer(id: "1", vanNaam: "Basic-Fit", vanAdres: "noreply@basic-fit.com", onderwerp: "Welkom", tekst: sportschool),
      MailInvoer(id: "2", vanNaam: "Vattenfall", vanAdres: "factuur@vattenfall.nl", onderwerp: "Je factuur", tekst: rekening),
      MailInvoer(id: "3", vanNaam: "Videoland", vanAdres: "info@videoland.com", onderwerp: "Nieuw", tekst: nieuwsbrief),
      MailInvoer(id: "4", vanNaam: "Vattenfall", vanAdres: "x@vattenfal1.com", onderwerp: "Je factuur", tekst: rekening, verdacht: true),
    ]
    let vs = MailVondsten.vondsten(in: mails, taal: "nl", nu: dag(2026, 11, 18))
    zie("mail: twee vondsten", vs.count == 2, "\(vs.map(\.mail))")
    zie("mail: verdachte mail overgeslagen", !vs.contains { $0.mail == "4" })
    if case .rekening(_, let r)? = vs.first(where: { $0.mail == "2" }) {
      zie("mail: rekening met afzender en bedrag", r.titel == "Betalen: Vattenfall · € 86,40" && r.dagen == [dag(2026, 12, 4)], "\(r)")
    } else { zie("mail: rekening gevonden", false) }

    zie("opzegweg: pagina", a.map(Abonnementen.weg) == .pagina(URL(string: "https://mijn.basic-fit.com/opzeggen")!))
    zie("opzegweg: mail", n.map(Abonnementen.weg) == .mail("opzeggen@nrc.nl"))
    let brief = n.map { Abonnementen.opzegBrief($0, taal: "nl") }
    zie("opzegbrief", brief?.onderwerp == "Opzegging abonnement" && brief?.tekst.hasPrefix("Beste NRC,") == true, "\(String(describing: brief))")

    // Voorselectie op onderwerp en stukje (18 nov, MailVondstenInbox).
    let ja: [(String, String)] = [("Je factuur van november", ""), ("Betaalverzoek", ""), ("Herinnering", "de nota staat nog open"),
                                  ("Aanmaning", ""), ("Welkom bij Videoland", "je abonnement is gestart"), ("Your invoice", ""),
                                  ("Your subscription", ""), ("Free trial ends soon", ""), ("Ihre Rechnung", ""), ("Dein Abo", ""),
                                  // Sinds Boekingen (18 nov) is een afspraak wél een kandidaat: een bevestigde afspraak kan in de agenda.
                                  ("Afspraak morgen", "zie je om 10:00")]
    for (o, s) in ja { zie("kandidaat: \(o)", MailVondsten.kandidaat(onderwerp: o, stukje: s)) }
    let nee: [(String, String)] = [("Nieuwsbrief november: de beste deals", "Lees de nieuwste verhalen"),
                                   ("Industrial design meetup", "talk about notation"), ("Je pakket komt eraan", "PostNL bezorgt vandaag")]
    for (o, s) in nee { zie("geen kandidaat: \(o)", !MailVondsten.kandidaat(onderwerp: o, stukje: s)) }

    // Bewaren tot jij ze afhandelt, in een tijdelijke map (nooit de echte).
    let map = FileManager.default.temporaryDirectory.appending(path: "toets-vondsten-\(UUID().uuidString)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: map) }
    let bewaar = VondstenBewaar(bestand: map.appending(path: "mailvondsten.json"))
    let eerst = bewaar.voegToe(vs, nu: nu)
    zie("bewaar: twee erin", eerst.count == 2, "\(eerst.map(\.sleutel))")
    let weer = bewaar.voegToe(vs, nu: nu)
    zie("bewaar: geen dubbele", weer.count == 2 && bewaar.lees().count == 2, "\(weer.map(\.sleutel))")
    zie("bewaar: terug uit het bestand", bewaar.lees() == eerst)
    let rest = bewaar.haalWeg(vs.filter { $0.mail == "2" })
    zie("bewaar: weggetikt blijft weg", rest.count == 1 && !rest.contains { $0.mail == "2" } && bewaar.lees().count == 1)
    zie("bewaar: weggetikt komt niet terug na opnieuw lezen", bewaar.voegToe([], nu: nu).count == 1)
    let oud = MailVondst.rekening(mail: "oud", Betaaldag.Voorstel(titel: "Betalen: X", dagen: [dag(2026, 11, 1)], bedrag: nil, notitie: "", betalen: true))
    let vandaag = MailVondst.rekening(mail: "vandaag", Betaaldag.Voorstel(titel: "Betalen: Y", dagen: [dag(2026, 11, 18)], bedrag: nil, notitie: "", betalen: true))
    let na = bewaar.voegToe([oud, vandaag], nu: nu)
    zie("bewaar: verleden valt weg", !na.contains { $0.mail == "oud" }, "\(na.map(\.sleutel))")
    zie("bewaar: vandaag blijft", na.contains { $0.mail == "vandaag" })
    zie("bewaar: later voorbij valt weg", !bewaar.voegToe([], nu: dag(2026, 11, 19)).contains { $0.mail == "vandaag" })
    zie("bewaar: zonder bestand niets", VondstenBewaar(bestand: nil).voegToe(vs, nu: nu).count == 2 && VondstenBewaar(bestand: nil).lees().isEmpty)
    // Audit 18 nov: op slot (bestand er wel, maar niet te lezen) overschrijft Melo niets.
    let slotBestand = map.appending(path: "op-slot.json")
    let slot = VondstenBewaar(bestand: slotBestand)
    slot.voegToe(vs, nu: nu)
    let voor = try? Data(contentsOf: slotBestand)
    try? FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: slotBestand.path)
    zie("op slot: leesOfSlot geeft nil", slot.leesOfSlot() == nil)
    let toon = slot.voegToe([vandaag], nu: nu)
    let wegOpSlot = slot.haalWeg(vs)
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: slotBestand.path)
    zie("op slot: nieuwe vondst wel getoond", toon.contains { $0.mail == "vandaag" })
    zie("op slot: haalWeg schrijft niets", wegOpSlot.isEmpty)
    zie("op slot: bestand niet overschreven", (try? Data(contentsOf: slotBestand)) == voor && slot.lees().count == 2)
    slot.wisAlles()
    zie("wis alles: bestand weg", !FileManager.default.fileExists(atPath: slotBestand.path) && slot.lees().isEmpty)

    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

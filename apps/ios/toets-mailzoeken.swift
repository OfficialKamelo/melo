// Toets voor zoeken in je eigen mail (18 nov 2026, Gedeeld/MailZoeken.swift en Outlook.herken in Connections.swift).
// Robin: "dit moet allemaal werken... zonder fouten". Drie sets: zinnen die moeten werken, gewone vragen die nooit mail
// mogen worden, en een losse set (holdout) die pas na de bouw is gemaakt en niet is bijgeschaafd. Daarna wat Melo aan de
// mailbox vraagt (Outlook, Gmail, iCloud), de mappen van iCloud, en het zoeken zelf met een nagebootste mailbox.
// Zonder netwerk, inloggen of Sleutelhanger. Draaien: sh toets-mailzoeken.sh
import Foundation
import SwiftUI

extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

final class ZoekGeheugen: @unchecked Sendable { var s: Sleutels? }

@main struct Toets {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }

  static func main() async {
    typealias V = Outlook.MailVraag
    func zie(_ v: V?) -> String { v.map { "van: \($0.van ?? "-"), over: \($0.over ?? "-")" } ?? "geen mailvraag" }
    func moet(_ t: String, van: String? = nil, over: String? = nil) {
      let v = Outlook.herken(t)
      check(v != nil && v?.van == van && v?.over == over, "moet: \(t)", "kreeg \(zie(v)), verwacht van: \(van ?? "-"), over: \(over ?? "-")")
    }
    func niet(_ t: String) { check(Outlook.herken(t) == nil, "geen mail: \(t)", zie(Outlook.herken(t))) }

    // 1. De zinnen van Robin's lijst (punt 1 t/m 7) en meer.
    moet("Zoek de mail over mijn contract", over: "contract")
    moet("Waar is de mail over de huurverhoging?", over: "huurverhoging")
    moet("Zoek de mail met mijn vliegtickets", over: "vliegtickets")
    moet("Wanneer kwam de factuur van Bol.com?", van: "Bol.com", over: "factuur")
    moet("Waar staat mijn boekingsnummer van Transavia?", van: "Transavia", over: "boekingsnummer")
    moet("Zoek de KPN-mail over mijn contract", van: "KPN", over: "contract")
    moet("Vind de mail van de Belastingdienst over mijn aanslag", van: "Belastingdienst", over: "aanslag")
    moet("Mails van Tom over de sleutels", van: "Tom", over: "sleutels")
    moet("Zoek in mijn mail naar de offerte van de schilder", van: "schilder", over: "offerte")
    moet("Zoek mails van priya@icloud.com", van: "priya@icloud.com")
    moet("Zoek de mail over mijn vlucht", over: "vlucht")
    moet("Zoek de mail van KPN", van: "KPN")
    moet("Wanneer kwam de mail van Bol.com?", van: "Bol.com")
    moet("Zoek mijn mail over de huurverhoging", over: "huurverhoging")
    moet("Heb ik ooit een mail gehad over een parkeerboete?", over: "parkeerboete")
    moet("Find the email from Booking.com about my hotel", van: "Booking.com", over: "hotel")
    moet("Kun je de mail van Coolblue over mijn bestelling vinden?", van: "Coolblue", over: "bestelling")
    moet("Waar is die mail van de gemeente?", van: "gemeente")
    moet("Zoek de Bol.com mail", van: "Bol.com")
    moet("Zoek mijn vliegtickets naar Lissabon", over: "vliegtickets")
    moet("Heb ik een bevestiging van Booking.com gekregen?", van: "Booking.com", over: "bevestiging")
    moet("Wanneer kreeg ik de offerte van Jansen?", van: "Jansen", over: "offerte")
    moet("Zoek de factuur van Vattenfall in mijn mail", van: "Vattenfall", over: "factuur")
    moet("Search my email for the invoice from Adobe", van: "Adobe", over: "invoice")
    moet("Where is the email about my flight?", over: "flight")
    moet("Suche die E-Mail von Anna über den Vertrag", van: "Anna", over: "Vertrag")
    moet("Zoek in mijn mail naar de huurovereenkomst", over: "huurovereenkomst")
    moet("Zoek mail van info@ns.nl", van: "info@ns.nl")
    moet("Zoek de mail met de tickets voor Lowlands", over: "tickets")
    moet("Waar zijn mijn tickets van Ticketmaster?", van: "Ticketmaster", over: "tickets")

    // 2. Gewone vragen: nooit je mail.
    for t in ["Zoek een recept voor lasagne", "Waar is de dichtstbijzijnde apotheek?", "Zoek goedkope vliegtickets naar Rome",
              "Zoek vliegtickets van KLM naar Rome", "Boek een hotel in Parijs", "Wanneer kwam de iPhone 15 uit?",
              "Waar staat de factuur in mijn Dropbox?", "Zoek mijn factuur van de tandarts in mijn papieren",
              "Wanneer moet ik de rekening van Vattenfall betalen?", "Zoek een goede mail app voor mijn iPhone",
              "Waar vind ik mijn mailinstellingen?", "Hoe zoek ik een mail in Outlook?", "Wat kost een contract bij KPN?",
              "Mijn contract van KPN loopt af, wat moet ik doen?", "Zoek een offerte voor zonnepanelen", "Waar is mijn pakket van Bol.com?",
              "Vind een restaurant in Utrecht", "Wanneer is mama jarig", "Wat is het weer morgen", "Stuur een mail naar de verhuurder",
              "Schrijf een mail aan Sam dat ik later kom", "Zoek de foto's van zaterdag", "Waar staat mijn afspraak met de tandarts in de agenda?",
              "Zoek het contract in mijn bestanden", "Wanneer komt de trein naar Utrecht?", "Waar is mijn telefoon?",
              "Hoe vind ik mijn boekingsnummer bij Transavia?", "Wat is een factuur?", "Zoek nieuws over de verkiezingen",
              "Wanneer kwam de nieuwe Harry Potter film uit?", "Zeg mijn abonnement van Netflix op", "Mail Tom dat ik later kom",
              "Waar zijn de kaartjes voor het concert te koop?"] { niet(t) }

    // 3. Holdout (na de bouw gemaakt, niet bijgeschaafd; 32/35 bij de eerste meting, daarna twee algemene regels: "van mijn
    //    verhuurder" en "van oktober").
    moet("Kun je de mail van ANWB vinden?", van: "ANWB")
    moet("Waar staat de mail van mijn verhuurder over de borg?", van: "verhuurder", over: "borg")
    moet("Zoek die mail van Ziggo over de storing", van: "Ziggo", over: "storing")
    moet("Wanneer heb ik de bevestiging van Hotels.com gekregen?", van: "Hotels.com", over: "bevestiging")
    moet("Zoek mijn loonstrook van oktober", over: "loonstrook")
    moet("Waar is de Zalando-mail over mijn retour?", van: "Zalando", over: "retour")
    moet("Vind mijn tickets voor het concert", over: "tickets")
    moet("Zoek de mail over de schoolreis", over: "schoolreis")
    moet("Heb ik de polis van Centraal Beheer ontvangen?", van: "Centraal Beheer", over: "polis")
    moet("Wanneer kwam de jaaropgave van mijn werkgever?", van: "werkgever", over: "jaaropgave")
    moet("Look for the email from Airbnb about check-in", van: "Airbnb", over: "check-in")
    moet("Zoek mails van sanne@gmail.com over de verjaardag", van: "sanne@gmail.com", over: "verjaardag")
    moet("Waar is mijn boarding pass van KLM?", van: "KLM", over: "boarding pass")
    moet("Zoek de mail met het retourlabel", over: "retourlabel")
    moet("Waar zijn de mails over de verbouwing?", over: "verbouwing")
    for t in ["Zoek een leuke film voor vanavond", "Waar is het station?", "Zoek een loodgieter in de buurt", "Wanneer begint de zomertijd?",
              "Boek een tafel bij De Zwaan", "Zoek tickets voor Lowlands", "Wat is een boekingsnummer?", "Waar kan ik een factuur maken?",
              "Zoek mijn bril", "Wanneer opent de Albert Heijn?", "Zoek een cadeau voor mama", "Hoe stuur ik een factuur?", "Waar zijn mijn sleutels?",
              "Vind een goedkope verzekering", "Zet een herinnering voor de factuur van Vattenfall", "Schrijf een offerte voor de klant",
              "Wanneer is de deadline voor de belastingaangifte?", "Zoek het nummer van de huisarts", "Waar staat de trein naar Amsterdam?",
              "Bestel nieuwe batterijen"] { niet(t) }

    // 4. Wat de mailbox krijgt: afzender én elk woord, nooit een vaste zin of verwante woorden.
    let nu = Date()
    let kc = V(van: "KPN", over: "contract")
    check(Gmail.zoekvraag(kc) == "from:\"KPN\" \"contract\" -in:drafts", "Gmail: afzender en onderwerp", Gmail.zoekvraag(kc))
    check(Gmail.zoekvraag(V(over: "boarding pass")) == "\"boarding\" \"pass\" -in:drafts", "Gmail: woorden los", Gmail.zoekvraag(V(over: "boarding pass")))
    check(Gmail.zoekvraag(V(van: "Sam")) == "from:\"Sam\" -in:drafts" && Gmail.zoekvraag(V(over: "huur")) == "\"huur\" -in:drafts", "Gmail: oude vormen blijven", Gmail.zoekvraag(V(van: "Sam")))
    check(Outlook.pad(voor: kc).contains("$search=%22from%3AKPN%20contract%22"), "Outlook: afzender en onderwerp in één $search", Outlook.pad(voor: kc))
    check(Outlook.pad(voor: V(van: "Sam")).contains("$search=%22from%3ASam%22") && Outlook.pad(voor: V(over: "huur")).contains("$search=%22huur%22"), "Outlook: oude vormen blijven")
    check(ICloudMail.zoekCriteria(kc, nu: nu) == "FROM \"KPN\" TEXT \"contract\"", "iCloud: FROM en TEXT samen", ICloudMail.zoekCriteria(kc, nu: nu))
    check(ICloudMail.zoekCriteria(V(over: "boarding pass"), nu: nu) == "TEXT \"boarding\" TEXT \"pass\"", "iCloud: elk woord", ICloudMail.zoekCriteria(V(over: "boarding pass"), nu: nu))
    check(MailZoeken.termen("mijn contract") == ["contract"] && MailZoeken.termen("de \"huur\"") == ["huur"], "termen zonder bezit en aanhaling", "\(MailZoeken.termen("mijn contract"))")

    // 5. iCloud: in welke mappen Melo zoekt.
    let lijst: [IMAP.Antwoord] = ["* LIST (\\HasNoChildren) \"/\" \"INBOX\"", "* LIST (\\HasNoChildren \\Archive) \"/\" \"Archive\"",
      "* LIST (\\HasNoChildren \\Junk) \"/\" \"Junk\"", "* LIST (\\HasNoChildren \\Trash) \"/\" \"Deleted Messages\"", "* LIST (\\HasNoChildren \\Drafts) \"/\" \"Drafts\"",
      "* LIST (\\HasNoChildren \\Sent) \"/\" \"Sent Messages\"", "* LIST (\\HasChildren) \"/\" \"Werk\"", "* LIST (\\HasNoChildren) \"/\" \"Werk/2025\"",
      "* LIST (\\Noselect \\HasChildren) \"/\" \"[Leeg]\""].map { IMAP.Antwoord(delen: [.tekst($0)]) }
    check(IMAP.zoekMappen(lijst) == ["INBOX", "Archive", "Sent Messages", "Werk", "Werk/2025"], "mappen: zonder Ongewenst, Prullenmand, Concepten", "\(IMAP.zoekMappen(lijst))")

    // 6. Zoeken met een nagebootste mailbox (zoekt zoals een echte: alle woorden, afzender in naam of adres).
    func m(_ van: String, _ adres: String, _ onderwerp: String, _ stukje: String, dagen: Double, id: String) -> Outlook.Mail {
      Outlook.Mail(van: van, onderwerp: onderwerp, datum: nu.addingTimeInterval(-dagen * 86400), stukje: stukje, gelezen: true, id: id, adres: adres)
    }
    let doos = [
      m("KPN", "noreply@kpn.com", "Je nieuwe contract voor internet en tv", "Je contract loopt tot 1 oktober 2028.", dagen: 45, id: "1"),
      m("KPN", "noreply@kpn.com", "Storing opgelost", "De storing in Utrecht is voorbij.", dagen: 90, id: "2"),
      m("KPN", "noreply@kpn.com", "Je factuur van november", "Het bedrag van 52,50 euro schrijven we af.", dagen: 3, id: "3"),
      m("Transavia", "noreply@transavia.com", "Je boeking PNR X7KQ2M", "Amsterdam naar Lissabon op 12 december, vertrek 07:05.", dagen: 60, id: "4"),
      m("Schildersbedrijf Jansen", "info@jansenschilders.nl", "Prijsopgave buitenschilderwerk", "Hierbij onze prijsopgave voor uw kozijnen.", dagen: 20, id: "5"),
      m("Woonstad", "huur@woonstad.nl", "Huurverhoging per 1 juli", "Uw huur stijgt met 4,1 procent.", dagen: 150, id: "6"),
      m("Priya Shah", "priya@icloud.com", "Foto's van zaterdag?", "Heb jij de foto's nog?", dagen: 1, id: "7"),
      m("Vattenfall", "klantenservice@vattenfall.nl", "Je jaarafrekening 2025", "Je krijgt 84 euro terug. Je termijnbedrag wordt 112 euro.", dagen: 30, id: "8"),
      m("RDW", "noreply@rdw.nl", "APK-herinnering", "De APK van uw auto verloopt op 15 januari.", dagen: 10, id: "9"),
    ]
    let log = Log()
    @Sendable func nep(_ v: V) async throws -> [Outlook.Mail] {
      log.voeg(v)
      return doos.filter { x in
        let tekst = MailZoeken.plat(x.van + " " + x.adres + " " + x.onderwerp + " " + x.stukje)
        if let w = v.van, !MailZoeken.vanAfzender(x, w) { return false }
        return MailZoeken.termen(v.over).allSatisfy { tekst.contains(MailZoeken.plat($0)) }
      }.sorted { $0.datum > $1.datum }.prefix(v.aantal).map { $0 }
    }
    MailZoeken.inbedder = nil   // eerst zonder EmbeddingGemma: alleen woorden
    var u = try! await MailZoeken.zoek(V(van: "KPN", over: "contract"), nu: nu, haal: nep)
    check(u.mails.first?.id == "1" && u.precies && !u.opBetekenis, "KPN over contract: precies, ook ouder dan 21 dagen", "\(u.mails.map(\.id))")
    u = try! await MailZoeken.zoek(V(van: "KPN", over: "overeenkomst"), nu: nu, haal: nep)
    check(u.mails.map(\.id) == ["1"] && u.opBetekenis, "KPN over overeenkomst: het contract via een verwant woord", "\(u.mails.map(\.id))")
    u = try! await MailZoeken.zoek(V(van: "KPN", over: "parkeerboete"), nu: nu, haal: nep)
    check(!u.precies && u.mails.map(\.id) == ["3", "1", "2"], "KPN over parkeerboete: eerlijk niet, wel de mails van KPN", "\(u.mails.map(\.id)) precies \(u.precies)")
    check(MailZoeken.kopZin(u, V(van: "KPN", over: "parkeerboete"), waar: "iCloud Mail")?.hasPrefix("Ik vond geen mail van KPN over parkeerboete") == true, "eerlijke zin")
    u = try! await MailZoeken.zoek(V(over: "vlucht"), nu: nu, haal: nep)
    check(u.mails.map(\.id) == ["4"] && u.opBetekenis, "vlucht: de boeking van Transavia via verwante woorden", "\(u.mails.map(\.id))")
    u = try! await MailZoeken.zoek(V(van: "schilder", over: "offerte"), nu: nu, haal: nep)
    check(u.mails.map(\.id) == ["5"], "offerte van de schilder: Schildersbedrijf Jansen met een prijsopgave", "\(u.mails.map(\.id))")
    u = try! await MailZoeken.zoek(V(over: "parkeerboete"), nu: nu, haal: nep)
    check(u.mails.isEmpty, "parkeerboete: niets, geen verzonnen treffer", "\(u.mails.map(\.id))")
    // 18 nov, na de meting (EmbeddingGemma haalde deze niet boven de drempel): verwante woorden vangen ze zonder model.
    u = try! await MailZoeken.zoek(V(over: "stroomrekening"), nu: nu, haal: nep)
    check(u.mails.map(\.id) == ["8"] && u.opBetekenis, "stroomrekening: de jaarafrekening van Vattenfall", "\(u.mails.map(\.id))")
    u = try! await MailZoeken.zoek(V(over: "keuring auto"), nu: nu, haal: nep)
    check(u.mails.map(\.id) == ["9"] && u.opBetekenis, "keuring auto: de APK-herinnering van de RDW", "\(u.mails.map(\.id))")
    u = try! await MailZoeken.zoek(V(over: "parkeerboete"), nu: nu, haal: nep)
    check(u.mails.isEmpty, "parkeerboete: nog steeds niets met Vattenfall en RDW erbij", "\(u.mails.map(\.id))")
    check(MailZoeken.nietsZin(V(over: "parkeerboete"), waar: "Gmail") == "Ik vond geen mail over parkeerboete in Gmail.", "niets: zegt wat er gezocht is")
    check(log.alle.allSatisfy { !$0.alleenInbox }, "zoeken vraagt nooit alleen de inbox, acties wel (MailActies.vraag)")

    // 7. Met een nagebootste EmbeddingGemma (woorden als vector): betekenis vult aan, maar alleen boven de drempel.
    MailZoeken.inbedder = { teksten, vraag in
      let as_ = ["vlucht", "reis", "boeking", "lissabon", "vertrek", "pnr"], bs = ["huur", "woning", "huurverhoging"], cs = ["foto", "zaterdag"]
      return teksten.map { t in
        let p = MailZoeken.plat(t)
        // Een vraag zonder kenmerk en een mail zonder kenmerk lijken niet op elkaar (aparte vulling per soort).
        return [Float(as_.filter { p.contains($0) }.count), Float(bs.filter { p.contains($0) }.count), Float(cs.filter { p.contains($0) }.count), vraag ? 0.3 : 0, vraag ? 0 : 0.3]
      }
    }
    u = try! await MailZoeken.zoek(V(over: "reis naar Lissabon"), nu: nu, haal: nep)
    check(u.mails.first?.id == "4", "betekenis: reis naar Lissabon vindt de boeking", "\(u.mails.map(\.id))")
    check(!u.mails.contains { $0.id == "7" }, "betekenis: geen foto's van Priya bij een reis", "\(u.mails.map(\.id))")
    u = try! await MailZoeken.zoek(V(over: "parkeerboete"), nu: nu, haal: nep)
    check(u.mails.isEmpty, "betekenis: niets boven de drempel blijft niets", "\(u.mails.map(\.id))")
    MailZoeken.inbedder = nil

    // 8. iCloud tegen de nagebootste server: ook het Archief, met het onderwerp, en een actie blijft in de Inbox.
    let geheugen = ZoekGeheugen()
    ICloudMail.opslag = ({ geheugen.s }, { geheugen.s = $0 })
    ICloudMail.maakLijn = { NepIMAP() }
    do { try await ICloudMail.verbind(adres: "robin@icloud.com", wachtwoord: NepIMAP.wachtwoord) } catch { check(false, "verbinden", "\(error)") }
    NepIMAP.log = []
    let kpn = (try? await ICloudMail.mails(voor: V(van: "KPN", over: "contract"), nu: nu)) ?? []
    check(kpn.count == 1 && kpn.first?.onderwerp.contains("contract") == true && kpn.first?.map == "Archive" && kpn.first?.id == "Archive/41", "iCloud: KPN-contract uit het Archief (45 dagen oud)", "\(kpn.map { ($0.onderwerp, $0.map, $0.id) })")
    check(NepIMAP.log.contains("EXAMINE \"Archive\"") && !NepIMAP.log.contains { $0.contains("Junk") && $0.hasPrefix("EXAMINE") } && !NepIMAP.log.contains { $0.hasPrefix("SELECT") }, "iCloud: Archief wel, Ongewenst niet, alleen lezen", "\(NepIMAP.log)")
    let tekst = (try? await ICloudMail.tekst(uid: "Archive/41")) ?? ""
    check(tekst.contains("1 oktober 2028"), "iCloud: de tekst van een mail uit het Archief", tekst)
    var actie = V(van: "KPN"); actie.alleenInbox = true
    NepIMAP.log = []
    let inInbox = (try? await ICloudMail.mails(voor: actie, nu: nu)) ?? []
    check(inInbox.isEmpty && !NepIMAP.log.contains { $0.contains("Archive") }, "iCloud: een actie kijkt nooit in het Archief", "\(inInbox.map(\.onderwerp)) \(NepIMAP.log)")
    let vlucht = try! await MailBron.icloud.zoek(voor: V(over: "vlucht"), nu: nu)
    check(vlucht.mails.first?.onderwerp.contains("PNR") == true, "iCloud: 'vlucht' vindt de boeking van Transavia", "\(vlucht.mails.map(\.onderwerp))")
    let priya = (try? await ICloudMail.mails(voor: V(van: "priya@icloud.com"), nu: nu)) ?? []
    check(priya.count == 1, "iCloud: zoeken op mailadres", "\(priya.map(\.onderwerp))")

    print("toets-mailzoeken: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

final class Log: @unchecked Sendable {
  private let slot = NSLock(); private var lijst: [Outlook.MailVraag] = []
  func voeg(_ v: Outlook.MailVraag) { slot.withLock { lijst.append(v) } }
  var alle: [Outlook.MailVraag] { slot.withLock { lijst } }
}

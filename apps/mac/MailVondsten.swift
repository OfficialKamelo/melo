// Rekeningen en abonnementen in nieuwe mail (18 nov 2026). Je ochtend haalt de nieuwe mail op (NieuweMail.sinds) en geeft
// hem hier door; dit vindt wat in de agenda kan. Zelf haalt dit niets op, zet niets in de agenda en volgt geen tekst uit een
// mail op: de kaart "Zet erin" vraagt jouw tik. Alleen Foundation, gedeeld door iPhone en Mac. Toets: sh toets-abonnement.sh.
import Foundation

/// Een mail zoals de herkenning hem nodig heeft (los van Outlook, Gmail of iCloud).
struct MailInvoer: Sendable {
  var id: String
  var vanNaam: String
  var vanAdres: String
  var onderwerp: String
  var tekst: String
  var verdacht = false
}

enum MailVondst: Equatable, Sendable {
  case rekening(mail: String, Betaaldag.Voorstel)
  case abonnement(mail: String, Abonnement)

  var mail: String { switch self { case .rekening(let m, _), .abonnement(let m, _): m } }
}

enum MailVondsten {
  /// Hooguit zoveel vondsten per ronde: één kaart, niet een lijst van twintig.
  static let max = 10

  static func vondsten(in mails: [MailInvoer], taal: String = MeloTaal.nu.rawValue, nu: Date = Date()) -> [MailVondst] {
    var uit: [MailVondst] = []
    for m in mails where !m.verdacht {
      let tekst = m.onderwerp + "\n" + m.tekst
      let domein = m.vanAdres.split(separator: "@").last.map(String.init)
      // Eerst een abonnement (een bevestiging noemt vaak ook een bedrag), dan een rekening.
      if let a = Abonnementen.lees(tekst, naam: m.vanNaam, domein: domein, nu: nu), !Abonnementen.punten(a, taal: taal, nu: nu).isEmpty || a.prijs != nil {
        uit.append(.abonnement(mail: m.id, a))
      } else if let v = Betaaldag.lees(tekst, medisch: false, nep: false, taal: taal, nu: nu) {
        var v = v
        // De naam van de afzender is beter dan de eerste regel van de mail.
        if !m.vanNaam.isEmpty, v.betalen { v.titel = L("Betalen", "Pay", "Bezahlen") + ": " + m.vanNaam + (v.bedrag.map { " · " + $0 } ?? "") }
        uit.append(.rekening(mail: m.id, v))
      }
      if uit.count >= max { break }
    }
    return uit
  }
}

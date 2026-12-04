// Toets (16 nov 2026, meetdraad: in bouw 53 deed Ja op een mailvoorstel createReply en een move zonder poort en zonder Droog).
// Het echte MailVoorstellen.voerUit (App/MailVoorstellen.swift) met een nagebootste Outlook (OAuth.nep) die elk verzoek telt:
// - met de tik van precies dit voorstel: één createReply, en per mail één move (de controle dat de toets echt meet);
// - zonder tik, met een tik voor een andere tekst, een andere mail of andere mails, een tweede keer, of in een proef: nul;
// - met -droog (tweede ronde, sh toets-mailvoorstellen.sh doet beide): nul, ook met een geldige tik en de poort open.
// Zonder venster, netwerk of Sleutelhanger. De stubs hieronder zijn alleen de schermkant van het bestand.
import Foundation
import SwiftUI

// Stubs: alleen wat App/MailVoorstellen.swift naast voerUit gebruikt (meldingen, het concept in Mail, het model, de planner).
enum Meldingen {
  static let letOpSoort = "let-op", letOpMailSoort = "let-op-mail"
  static func stuurLetOp(id: String, tekst: String, voorstel: String?, soort: String = letOpSoort) async {}
  static func vraagToestemming() async -> Bool { false }
  static func stuurOpgeruimd(id: String, tekst: String, voorstel: String?) async {}
}
@MainActor final class MailConceptOpener { static let gedeeld = MailConceptOpener(); var concept: MailConcept? }
enum Antwoord { static func opties(_ t: String) async throws -> [String] { [] } }
@MainActor final class TakenLijst { static let gedeeld = TakenLijst(); func plan() {} }
func meeschalend(_ x: CGFloat) -> CGFloat { x }
enum Proef { static var args: [String] { CommandLine.arguments } }

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  @MainActor static func main() async {
    let droog = Droog.aan
    Poort.inProef = false
    let regels = JouwRegels(bestand: nil)
    Poort.regels = { regels }
    Sleutelhanger.geheugen = [.microsoft: Sleutels(toegang: "x", vernieuw: "x", tot: Date().addingTimeInterval(3600), account: "robin@example.nl")]
    ConnectorStand.geheugen = ["outlook": true]
    var verzoeken: [String] = []
    OAuth.nep = { m, url, _ in verzoeken.append(m + " " + url); return ["id": "nieuw"] }
    func schrijf() -> [String] { verzoeken.filter { !$0.hasPrefix("GET ") } }

    let antwoord = InboxVoorstel(id: "v1", soort: .antwoord, sleutel: "k1", tekst: "Priya: eten vrijdag?", wie: "Priya", berichtID: "m1", antwoord: "Ja, vrijdag lukt.", bron: "outlook")
    let opruim = InboxVoorstel(id: "v2", soort: .opruimen, sleutel: "k2", tekst: "3 nieuwsbrieven", ids: ["a", "b", "c"], bron: "outlook")

    if !droog {
      // De controle: met de tik van precies dit voorstel gebeurt het (anders meet deze toets niets).
      verzoeken = []
      let tik = Poort.toetsTik(MailVoorstellen.handeling(antwoord))
      _ = await MailVoorstellen.voerUit(antwoord, toestemming: tik)
      check(schrijf().count == 1 && schrijf()[0].contains("/me/messages/m1/createReply"), "concept: met de juiste tik één createReply", "\(verzoeken)")
      verzoeken = []
      _ = await MailVoorstellen.voerUit(antwoord, toestemming: tik)
      check(schrijf().isEmpty, "concept: dezelfde tik nog eens doet niets", "\(verzoeken)")
      verzoeken = []
      _ = await MailVoorstellen.voerUit(opruim, toestemming: Poort.toetsTik(MailVoorstellen.handeling(opruim)))
      check(schrijf().count == 3 && schrijf().allSatisfy { $0.contains("/move") }, "archief: met de juiste tik precies drie moves", "\(verzoeken)")

      // Nul verzoeken: geen tik, een andere tekst, een andere mail, andere mails
      verzoeken = []
      var z = await MailVoorstellen.voerUit(antwoord, toestemming: nil)
      check(schrijf().isEmpty && z == Poort.geenTik, "concept zonder tik: niets", "\(verzoeken) \(z)")
      var anders = antwoord; anders.antwoord = "Nee, vrijdag lukt niet."
      z = await MailVoorstellen.voerUit(anders, toestemming: Poort.toetsTik(MailVoorstellen.handeling(antwoord)))
      check(schrijf().isEmpty, "concept met een andere tekst dan de melding: niets", "\(verzoeken) \(z)")
      var andereMail = antwoord; andereMail.berichtID = "m2"
      _ = await MailVoorstellen.voerUit(andereMail, toestemming: Poort.toetsTik(MailVoorstellen.handeling(antwoord)))
      check(schrijf().isEmpty, "concept op een andere mail: niets", "\(verzoeken)")
      var meer = opruim; meer.ids = ["a", "b", "c", "d"]
      _ = await MailVoorstellen.voerUit(meer, toestemming: Poort.toetsTik(MailVoorstellen.handeling(opruim)))
      check(schrijf().count == 3 && !schrijf().contains { $0.contains("/messages/d/") }, "archief met een mail die niet in de melding stond: die niet", "\(verzoeken)")
      verzoeken = []
      _ = await MailVoorstellen.voerUit(opruim, toestemming: Poort.toetsTik(MailVoorstellen.handeling(antwoord)))
      check(schrijf().isEmpty, "archief met de tik van een concept: niets", "\(verzoeken)")
      verzoeken = []
      _ = await MailVoorstellen.voerUit(opruim, toestemming: nil)
      check(schrijf().isEmpty, "archief zonder tik: niets", "\(verzoeken)")

      // Netjes houden zonder vraag (18 nov): de schakelaar is de toestemming, alleen voor Archief van de gekozen mails.
      var netjes = opruim; netjes.vanzelf = true
      verzoeken = []
      var u = await MailVoorstellen.verplaats(netjes, toestemming: Poort.netjesHouden(MailVoorstellen.handeling(netjes), aan: true), naar: OutlookMail.archiefBody)
      check(schrijf().count == 3 && u.nieuw.count == 3 && schrijf().allSatisfy { $0.contains("/move") }, "netjes: schakelaar aan, drie moves naar Archief", "\(verzoeken)")
      check(Poort.netjesHouden(MailVoorstellen.handeling(netjes), aan: false) == nil, "netjes: schakelaar uit, geen toestemming")
      check(Poort.netjesHouden(MailVoorstellen.handeling(opruim), aan: true) == nil, "netjes: gewone archiveer-actie krijgt geen vooraf-tik")
      check(Poort.netjesHouden(MailVoorstellen.handeling(antwoord), aan: true) == nil, "netjes: nooit voor een concept")
      var veel = netjes; veel.ids = (0..<51).map { "x\($0)" }
      check(Poort.netjesHouden(MailVoorstellen.handeling(veel), aan: true) == nil, "netjes: meer dan 50 niet")
      var weg = MailVoorstellen.handeling(netjes); weg.soort = .verwijderen
      check(Poort.netjesHouden(weg, aan: true) == nil, "netjes: nooit verwijderen")
      verzoeken = []
      u = await MailVoorstellen.verplaats(netjes, toestemming: nil, naar: OutlookMail.archiefBody)
      check(schrijf().isEmpty && u.weigering == Poort.geenTik, "netjes zonder toestemming: niets", "\(verzoeken)")
      // Zet terug: met jouw tik precies die mails terug naar de inbox.
      var terug = netjes; terug.terugIDs = ["n1", "n2"]
      verzoeken = []
      u = await MailVoorstellen.verplaats(terug, toestemming: Poort.toetsTik(MailVoorstellen.terugHandeling(terug)), naar: OutlookMail.inboxBody, handeling: MailVoorstellen.terugHandeling(terug))
      check(schrijf().count == 2 && schrijf().allSatisfy { $0.contains("/messages/n") }, "zet terug: twee moves terug", "\(verzoeken)")
      check(MailVoorstellen.opgeruimdZin(20, delen: "15 nieuwsbrieven en 5 reclame") == "Ik heb 20 mails naar Archief gezet: 15 nieuwsbrieven en 5 reclame.", "zin: Ik heb 20 mails naar Archief gezet")
      let keuze = MailVoorstellen.opruimKeuze([
        OutlookMail.Bericht(id: "a", afzender: "NRC <redactie@nrc.nl>", onderwerp: "Het beste van de week", tekst: "", lijst: true, vlag: false),
        OutlookMail.Bericht(id: "b", afzender: "Zalando <info@zalando.nl>", onderwerp: "Tot 50% korting", tekst: "", lijst: true, vlag: false),
        OutlookMail.Bericht(id: "c", afzender: "NRC <redactie@nrc.nl>", onderwerp: "Weekoverzicht", tekst: "", lijst: true, vlag: true),
        OutlookMail.Bericht(id: "d", afzender: "Priya <priya@example.com>", onderwerp: "Eten?", tekst: "", lijst: false, vlag: false),
      ])
      check(keuze?.ids == ["a", "b"] && keuze?.delen == "1 nieuwsbrief en 1 reclame", "keuze: geen vlag, geen mens", "\(String(describing: keuze))")
      // Wat het blad achter de melding laat zien (23 nov): afzender en onderwerp per opgeruimde mail.
      let regels = MailVoorstellen.opruimRegels([
        OutlookMail.Bericht(id: "a", afzender: "NRC <redactie@nrc.nl>", onderwerp: "Het beste van de week", tekst: "", lijst: true, vlag: false),
        OutlookMail.Bericht(id: "b", afzender: "Zalando <info@zalando.nl>", onderwerp: "Tot 50% korting", tekst: "", lijst: true, vlag: false),
      ], ids: ["a", "b"])
      check(regels == ["NRC: Het beste van de week", "Zalando: Tot 50% korting"], "blad: wat er opgeruimd is", "\(regels)")

      // Een regel tussendoor ("nooit mailen naar" telt niet bij een concept, maar de poort leest de regels opnieuw)
      // en de proef (Poort .nep): niets bij Outlook, en dat staat er ook.
      Poort.inProef = true
      verzoeken = []
      z = await MailVoorstellen.voerUit(antwoord, toestemming: Poort.toetsTik(MailVoorstellen.handeling(antwoord)))
      check(schrijf().isEmpty && z.hasPrefix("Proef"), "proef: concept niet in Outlook", "\(verzoeken) \(z)")
      z = await MailVoorstellen.voerUit(opruim, toestemming: Poort.toetsTik(MailVoorstellen.handeling(opruim)))
      check(schrijf().isEmpty && z.hasPrefix("Proef"), "proef: niets verplaatst, en dat staat er", "\(verzoeken) \(z)")
      Poort.inProef = false
    } else {
      // -droog: ook met een geldige tik en de poort open vertrekt er niets.
      verzoeken = []
      _ = await MailVoorstellen.voerUit(antwoord, toestemming: Poort.toetsTik(MailVoorstellen.handeling(antwoord)))
      _ = await MailVoorstellen.voerUit(opruim, toestemming: Poort.toetsTik(MailVoorstellen.handeling(opruim)))
      var netjes = opruim; netjes.vanzelf = true
      _ = await MailVoorstellen.verplaats(netjes, toestemming: Poort.netjesHouden(MailVoorstellen.handeling(netjes), aan: true), naar: OutlookMail.archiefBody)
      check(schrijf().isEmpty, "droog: geen createReply en geen move bij Outlook (ook niet bij Netjes houden)", "\(verzoeken)")
    }
    OAuth.nep = nil; Sleutelhanger.geheugen = [:]; ConnectorStand.geheugen = [:]
    print("toets-mailvoorstellen\(droog ? " (droog)" : ""): \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

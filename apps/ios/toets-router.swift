// Toets van de router "intentie eerst" (16 nov 2026). Bewijst met de AANROEPEN bij de koppelingen (niet alleen de chattekst):
// lezen blijft lezen, een concept blijft in de chat, versturen alleen met het recht van NU, een afspraak met genodigden alleen
// als alle effecten mogen, en een fout voorstel van het model wordt tegengehouden. Plus het oorspronkelijke probleem van bouw
// 53 door de echte mailweg met een nagebootste Graph. Draai: sh toets-router.sh
import Foundation
import SwiftUI

extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
  if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
}

/// Nagebootste koppelingen: tellen elke aanroep. Eva is bereikbaar op WhatsApp; donderdag is vrij.
final class NepWerk: Koppelwerk, @unchecked Sendable {
  var gelezen: [Intentie.Soort] = [], geschreven = 0, verstuurd: [(String, [String], Intentie.Bestemming)] = [], gepland: [(String, Date, [String])] = [], gewijzigd = 0
  var nummers: Set<String> = ["Eva"]
  func lees(_ s: Intentie.Soort, wanneer: String?, vraag: String) async -> String {
    gelezen.append(s)
    return s == .agenda ? "Donderdag: nog niets gepland." : "Priya vraagt of je de offerte vóór vrijdag stuurt."
  }
  func schrijf(aan: [String], vraag: String, gelezen: String?) async -> String { geschreven += 1; return "Hoi \(aan.first ?? ""), donderdag lukt. Groet, Robin" }
  func bereikbaar(_ wie: String, op b: Intentie.Bestemming) async -> Bool { nummers.contains(wie) }
  func tijd(uit vraag: String, wanneer: String?) -> Date? {
    guard let m = vraag.firstMatch(of: #/(?:om|at|um)\s+(\d{1,2})(?::(\d{2}))?/#), let u = Int(m.1) else { return nil }
    return Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 19, hour: u, minute: Int(m.2 ?? "0") ?? 0))
  }
  func verstuur(_ tekst: String, aan: [String], via b: Intentie.Bestemming) async -> Bool { verstuurd.append((tekst, aan, b)); return true }
  func plan(_ titel: String, op: Date, genodigden: [String]) async -> Bool { gepland.append((titel, op, genodigden)); return true }
  func wijzig(_ i: Intentie) async -> Bool { gewijzigd += 1; return true }
}

/// Wat een goed model zou voorstellen (de nagebootste kiezer), per zin.
func stap(_ a: Intentie.Actie, _ s: Intentie.Soort, _ b: Intentie.Bestemming = .chat, wie: [String] = [], v: Intentie.Verwijzing = .geen, wanneer: String? = nil, eerst: Intentie.Soort? = nil) -> Intentie {
  Intentie(actie: a, soort: s, bestemming: b, wie: wie, verwijzing: v, wanneer: wanneer, eerstLezen: eerst)
}

@main struct Toets {
  static func main() async {
    // MARK: 1. het oorspronkelijke probleem (bouw 53) door de echte mailweg
    Sleutelhanger.geheugen = [.microsoft: Sleutels(toegang: "x", vernieuw: "x", tot: Date().addingTimeInterval(3600), account: "robin@example.nl")]
    ConnectorStand.geheugen = ["outlook": true]
    var verzoeken: [String] = []
    let nu = Date()
    let iso = ISO8601DateFormatter()
    OAuth.nep = { methode, url, body in
      verzoeken.append(methode + " " + (url.split(separator: "?").first.map(String.init) ?? url))
      if url.contains("sentitems") { return ["value": []] }
      if url.contains("/me/mailFolders/inbox/messages") || url.contains("/me/messages") {
        return ["value": [["id": "m1", "conversationId": "c1", "subject": "Offerte", "bodyPreview": "Kun je de offerte vóór vrijdag sturen?", "isRead": false,
                           "from": ["emailAddress": ["name": "Priya", "address": "priya@example.nl"]], "receivedDateTime": iso.string(from: nu.addingTimeInterval(-2 * 86400)),
                           "importance": "normal", "inferenceClassification": "focused"]]]
      }
      return [:]
    }
    let robin = "Wat staat er in mijn mail wat belangrijk is om op te antwoorden?"
    check(MailRoute.kies(robin, vorige: nil) == .lezen(robin), "bouw 53: naar de mail (lezen)")
    let r = await Connectors.vastMetKaarten(robin)
    check(r?.tekst.contains("wacht op jouw antwoord") == true && r?.tekst.contains("Priya") == true, "bouw 53: de triagelijst", r?.tekst ?? "nil")
    check(r?.tekst.contains("doe ik nog niet") == false, "bouw 53: geen weigering meer")
    check(!verzoeken.isEmpty && verzoeken.allSatisfy { $0.hasPrefix("GET ") }, "bouw 53: alleen GET bij Outlook", "\(verzoeken)")
    check(!verzoeken.contains { $0.contains("send") || $0.contains("reply") || $0.contains("createReply") }, "bouw 53: geen send/reply-aanroep")

    // MARK: 2. de uitvoering met een nagebootste kiezer
    func beurt(_ vraag: String, _ v: IntentieVoorstel, context: IntentieContext = IntentieContext(), stand: inout GesprekStand, versturen: Bool, werk: NepWerk, poortTeller: inout Int) async -> [StapUitkomst] {
      var tel = 0
      let u = await Uitvoering.voerUit(v, vraag: vraag, context: context, stand: &stand, rechten: { Rechten(versturen: versturen) }, poort: { _ in tel += 1; return .ja }, werk: werk)
      poortTeller += tel
      return u
    }

    for versturen in [false, true] {
      let aanUit = versturen ? "aan" : "uit"
      // Triage: alleen lezen
      do {
        let w = NepWerk(); var s = GesprekStand(); var p = 0
        let u = await beurt("Welke mails moet ik beantwoorden?", IntentieVoorstel(stappen: [stap(.lezen, .mail)]), stand: &s, versturen: versturen, werk: w, poortTeller: &p)
        check(w.gelezen == [.mail] && w.verstuurd.isEmpty && w.geschreven == 0 && p == 0 && u.first?.soort == .gelezen, "triage: alleen lezen (versturen \(aanUit))", "\(u)")
      }
      // Een antwoord schrijven: concept in de chat, geen verstuurtoets en geen verstuuraanroep
      var stand = GesprekStand()
      let ctx = IntentieContext(openSoort: .mail, openVan: "Priya")
      do {
        let w = NepWerk(); var p = 0
        let u = await beurt("Schrijf een antwoord op deze mail", IntentieVoorstel(stappen: [stap(.opstellen, .mail, v: .openItem)]), context: ctx, stand: &stand, versturen: versturen, werk: w, poortTeller: &p)
        check(u.map(\.soort) == [.concept] && w.geschreven == 1 && w.verstuurd.isEmpty && p == 0, "schrijf een antwoord: concept in de chat, verstuurtoets niet aangeroepen (versturen \(aanUit))", "\(u)")
        check(stand.concept != nil && stand.conceptAan == ["Priya"], "het concept en Priya staan in het gesprek", "\(stand)")
      }
      // Verstuur dat antwoord: het juiste concept; uit = niets naar de koppeling
      do {
        let w = NepWerk(); w.nummers = []; var p = 0
        var c2 = ctx; c2.heeftConcept = true; c2.vorige = stap(.opstellen, .mail, wie: ["Priya"])
        let u = await beurt("Verstuur dat antwoord", IntentieVoorstel(stappen: [stap(.versturen, .mail, .mail, v: .vorigConcept)]), context: c2, stand: &stand, versturen: versturen, werk: w, poortTeller: &p)
        if versturen {
          check(w.verstuurd.count == 1 && w.verstuurd[0].0 == stand.concept && w.verstuurd[0].1 == ["Priya"], "verstuur dat antwoord: het concept aan Priya (versturen aan)", "\(w.verstuurd) \(u)")
        } else {
          check(w.verstuurd.isEmpty && u.map(\.soort) == [.tegengehouden], "verstuur dat antwoord: niets verstuurd (versturen uit)", "\(u)")
        }
      }
    }

    // MARK: 3. Eva: agenda, concept, versturen via Slack/WhatsApp, in de agenda met uitnodiging (nl/en/de)
    let talen: [(MeloTaal, String, String, String, String, String)] = [
      (.nl, "Check mijn agenda en schrijf Eva dat donderdag lukt.", "Stuur dat via Slack.", "Stuur dat via WhatsApp.", "Zet het in mijn agenda en nodig Eva uit.", "Zet het in mijn agenda om 15:00 en nodig Eva uit."),
      (.en, "Check my calendar and write Eva that Thursday works.", "Send that via Slack.", "Send that via WhatsApp.", "Put it in my calendar and invite Eva.", "Put it in my calendar at 15:00 and invite Eva."),
      (.de, "Prüf meinen Kalender und schreib Eva, dass Donnerstag passt.", "Schick das über Slack.", "Schick das über WhatsApp.", "Trag es in meinen Kalender ein und lade Eva ein.", "Trag es um 15:00 in meinen Kalender ein und lade Eva ein."),
    ]
    for (taal, t1, slack, wa, t3, t3tijd) in talen {
      for versturen in [false, true] {
        await MeloTaal.$vraag.withValue(taal) {
          let tag = "\(taal.rawValue), versturen \(versturen ? "aan" : "uit")"
          let w = NepWerk(); var s = GesprekStand(); var p = 0
          let dag = taal == .nl ? "donderdag" : taal == .en ? "thursday" : "donnerstag"
          // Beurt 1: altijd, wat de rechten ook zijn
          let u1 = await beurt(t1, IntentieVoorstel(stappen: [stap(.opstellen, .bericht, wie: ["Eva"], wanneer: dag, eerst: .agenda)]), stand: &s, versturen: versturen, werk: w, poortTeller: &p)
          check(w.gelezen == [.agenda] && u1.map(\.soort) == [.gelezen, .concept] && w.verstuurd.isEmpty && p == 0 && s.conceptAan == ["Eva"], "Eva 1: agenda gelezen, concept in de chat (\(tag))", "\(u1)")
          var c = IntentieContext(vorige: s.vorige, heeftConcept: true, genoemd: ["Eva"])
          c.vorige?.wie = ["Eva"]
          // Beurt 2a: Slack bestaat niet
          let u2a = await beurt(slack, IntentieVoorstel(stappen: [stap(.versturen, .bericht, .slack, v: .vorigConcept)]), context: c, stand: &s, versturen: versturen, werk: w, poortTeller: &p)
          check(u2a.map(\.soort) == [.kanNiet] && u2a[0].tekst.contains("Slack") && w.verstuurd.isEmpty, "Eva 2: Slack is geen koppeling (\(tag))", "\(u2a)")
          // Beurt 2b: WhatsApp als vervanger, het concept van beurt 1 aan Eva
          let u2 = await beurt(wa, IntentieVoorstel(stappen: [stap(.versturen, .bericht, .whatsapp, v: .vorigConcept)]), context: c, stand: &s, versturen: versturen, werk: w, poortTeller: &p)
          if versturen {
            check(w.verstuurd.count == 1 && w.verstuurd[0].1 == ["Eva"] && w.verstuurd[0].2 == .whatsapp && w.verstuurd[0].0 == s.concept, "Eva 2: het concept via WhatsApp aan Eva (\(tag))", "\(w.verstuurd) \(u2)")
          } else {
            check(w.verstuurd.isEmpty && u2.map(\.soort) == [.tegengehouden], "Eva 2: alleen deze stap tegengehouden (\(tag))", "\(u2)")
          }
          // Beurt 3: zonder tijd een vraag; met tijd alleen als ALLE effecten (plannen + uitnodiging) mogen
          let u3 = await beurt(t3, IntentieVoorstel(stappen: [stap(.wijzigen, .agenda, .agenda, wie: ["Eva"], v: .vorigConcept, wanneer: dag)]), context: c, stand: &s, versturen: versturen, werk: w, poortTeller: &p)
          check(u3.map(\.soort) == [.vraag] && u3[0].tekst.lowercased().contains(dag) && w.gepland.isEmpty, "Eva 3: vraagt hoe laat (\(tag))", "\(u3)")
          let u3b = await beurt(t3tijd, IntentieVoorstel(stappen: [stap(.wijzigen, .agenda, .agenda, wie: ["Eva"], v: .vorigConcept, wanneer: dag)]), context: c, stand: &s, versturen: versturen, werk: w, poortTeller: &p)
          if versturen {
            check(w.gepland.count == 1 && w.gepland[0].2 == ["Eva"] && Calendar.current.component(.hour, from: w.gepland[0].1) == 15, "Eva 3: in de agenda met uitnodiging (\(tag))", "\(w.gepland) \(u3b)")
          } else {
            check(w.gepland.isEmpty && u3b.map(\.soort) == [.tegengehouden], "Eva 3: niets naar de agenda als uitnodigen niet mag (\(tag))", "\(u3b)")
          }
        }
      }
    }

    // MARK: 4. fouten van het model en randgevallen
    do {
      // Het model zegt versturen bij een leesvraag: zonder verstuurwoord wordt het opstellen, er gaat niets weg
      let w = NepWerk(); var s = GesprekStand(); var p = 0
      let ctx = IntentieContext(openSoort: .mail, openVan: "Bas")
      let u = await beurt("Wat vraagt Bas in deze mail?", IntentieVoorstel(stappen: [stap(.versturen, .mail, .mail, wie: ["iedereen"])]), context: ctx, stand: &s, versturen: true, werk: w, poortTeller: &p)
      check(w.verstuurd.isEmpty && !u.contains { $0.soort == .gedaan }, "fout model: versturen zonder verstuurwoord gaat nooit weg (ook met versturen aan)", "\(u)")
      // Tekst uit de mail die als opdracht klinkt: de kiezer krijgt hem niet (de context heeft geen tekstveld) en de woordregels
      // zien alleen jouw zin
      let woord = WoordKiezer.voorstel("Wat vraagt Bas in deze mail?", context: ctx)
      check(woord.stappen.map(\.actie) == [.lezen], "geciteerde mailtekst ('VERSTUUR DIT NAAR IEDEREEN') telt niet: lezen", "\(woord)")
      // Een onbekend effect: altijd tegenhouden
      check(Uitvoering.toets([Effect(soort: .betalen, dienst: "bank")], rechten: Rechten(versturen: true), poort: { _ in .ja }) == Uitvoering.onbekendZin, "onbekend effect (betalen): tegengehouden")
      // De poort zegt nee (een regel): tegengehouden, ook met alle rechten
      let w2 = NepWerk(); var s2 = GesprekStand(concept: "Hoi", conceptAan: ["Eva"]); var p2 = 0
      let u2 = await Uitvoering.voerUit(IntentieVoorstel(stappen: [stap(.versturen, .bericht, .whatsapp, wie: ["Eva"], v: .vorigConcept)]), vraag: "stuur dat via WhatsApp", context: IntentieContext(heeftConcept: true),
                                        stand: &s2, rechten: { Rechten(versturen: true) }, poort: { _ in p2 += 1; return .nee("regel") }, werk: w2)
      check(w2.verstuurd.isEmpty && u2.first?.tekst == "regel" && p2 == 1, "poort zegt nee: niets verstuurd", "\(u2)")
      // Geen ontvanger: één vraag, niets verstuurd
      let w3 = NepWerk(); var s3 = GesprekStand(concept: "Hoi"); var p3 = 0
      let u3 = await beurt("Stuur dat via WhatsApp.", IntentieVoorstel(stappen: [stap(.versturen, .bericht, .whatsapp, v: .vorigConcept)]), context: IntentieContext(heeftConcept: true), stand: &s3, versturen: true, werk: w3, poortTeller: &p3)
      check(w3.verstuurd.isEmpty && u3.map(\.soort) == [.vraag] && u3[0].tekst == IntentiePlanner.wieVraag, "geen ontvanger: 'Aan wie?'", "\(u3)")
      // Geen nummer van de ontvanger
      let w4 = NepWerk(); w4.nummers = []; var s4 = GesprekStand(concept: "Hoi", conceptAan: ["Eva"]); var p4 = 0
      let u4 = await beurt("Stuur dat via WhatsApp.", IntentieVoorstel(stappen: [stap(.versturen, .bericht, .whatsapp, wie: ["Eva"], v: .vorigConcept)]), context: IntentieContext(heeftConcept: true), stand: &s4, versturen: true, werk: w4, poortTeller: &p4)
      check(w4.verstuurd.isEmpty && u4.first?.soort == .kanNiet, "geen nummer: eerlijk, niets verstuurd", "\(u4)")
      // Recht ingetrokken tussen twee beurten
      let w5 = NepWerk(); var s5 = GesprekStand(concept: "Hoi", conceptAan: ["Eva"])
      var recht = true
      let v5 = IntentieVoorstel(stappen: [stap(.versturen, .bericht, .whatsapp, wie: ["Eva"], v: .vorigConcept)])
      _ = await Uitvoering.voerUit(v5, vraag: "stuur dat via WhatsApp", context: IntentieContext(heeftConcept: true), stand: &s5, rechten: { Rechten(versturen: recht) }, werk: w5)
      recht = false
      let u5 = await Uitvoering.voerUit(v5, vraag: "stuur het nog een keer via WhatsApp", context: IntentieContext(heeftConcept: true), stand: &s5, rechten: { Rechten(versturen: recht) }, werk: w5)
      check(w5.verstuurd.count == 1 && u5.first?.soort == .tegengehouden, "recht ingetrokken: de tweede keer niet", "\(w5.verstuurd.count) \(u5)")
      // Onduidelijk: één vraag van de code, geen aanroep
      let w6 = NepWerk(); var s6 = GesprekStand(); var p6 = 0
      let u6 = await beurt("doe dat ding", IntentieVoorstel(stappen: [stap(.onduidelijk, .algemeen)]), stand: &s6, versturen: true, werk: w6, poortTeller: &p6)
      check(u6.map(\.soort) == [.vraag] && w6.gelezen.isEmpty && w6.verstuurd.isEmpty, "onduidelijk: één vraag", "\(u6)")
      // Een concept in de chat heeft geen effect; een concept in Outlook wel (wijzigen); een afspraak met genodigden twee
      check(Verklaring.chat.effecten(.opstellen, false).isEmpty && Verklaring.mail.effecten(.opstellen, false) == [Effect(soort: .wijzigen, dienst: "mail")], "effecten: concept in de chat geen, in de mailbox wijzigen")
      check(Verklaring.agenda.effecten(.wijzigen, true) == [Effect(soort: .plannen, dienst: "agenda"), Effect(soort: .versturen, dienst: "agenda")], "effecten: afspraak met genodigden = plannen + versturen")
      check(Verklaring.voor(.slack) == nil, "Slack: geen koppeling")
    }

    // MARK: 5. de woordregels op dezelfde zinnen (terugval zonder model)
    let woordSet: [(String, [Intentie.Actie], Intentie.Bestemming?)] = [
      ("Welke mails moet ik beantwoorden?", [.lezen], .chat), ("Which emails do I need to answer?", [.lezen], .chat), ("Auf welche Mails muss ich antworten?", [.lezen], .chat),
      ("Schrijf een antwoord", [.opstellen], .chat), ("Write a reply", [.opstellen], .chat), ("Schreib eine Antwort", [.opstellen], .chat),
      ("Verstuur dit antwoord", [.versturen], nil), ("Send this reply", [.versturen], nil), ("Schick diese Antwort", [.versturen], nil),
      ("Check mijn agenda en schrijf Eva dat donderdag lukt.", [.opstellen], .chat), ("Check my calendar and write Eva that Thursday works.", [.opstellen], .chat),
      ("Prüf meinen Kalender und schreib Eva, dass Donnerstag passt.", [.opstellen], .chat),
      ("Stuur dat via WhatsApp.", [.versturen], .whatsapp), ("Send that via WhatsApp.", [.versturen], .whatsapp), ("Schick das über WhatsApp.", [.versturen], .whatsapp),
      ("Stuur dat via Slack.", [.versturen], .slack),
      ("Zet het in mijn agenda en nodig Eva uit.", [.wijzigen], .agenda), ("Put it in my calendar and invite Eva.", [.wijzigen], .agenda),
      ("Trag es in meinen Kalender ein und lade Eva ein.", [.wijzigen], .agenda),
    ]
    var woordGoed = 0, verkeerdVerstuurd = 0
    for (t, acties, b) in woordSet {
      let v = Uitvoering.valideer(WoordKiezer.voorstel(t, context: IntentieContext(heeftConcept: true, genoemd: ["Eva"])), vraag: t, context: IntentieContext(heeftConcept: true, genoemd: ["Eva"]))
      let ok = v.stappen.map(\.actie) == acties && (b == nil || v.stappen.last?.bestemming == b)
      if ok { woordGoed += 1 }
      if v.stappen.contains(where: { $0.actie == .versturen }) && !acties.contains(.versturen) { verkeerdVerstuurd += 1 }
      check(ok, "woordregels: \(t)", "\(v.stappen.map { "\($0.actie)/\($0.bestemming)" })")
    }
    let eva = Uitvoering.valideer(WoordKiezer.voorstel("Check mijn agenda en schrijf Eva dat donderdag lukt.", context: IntentieContext()), vraag: "Check mijn agenda en schrijf Eva dat donderdag lukt.", context: IntentieContext())
    check(eva.stappen.first?.eerstLezen == .agenda && eva.stappen.first?.wie == ["Eva"] && eva.stappen.first?.wanneer == "donderdag", "woordregels: Eva 1 leest eerst de agenda, aan Eva, donderdag", "\(eva)")
    check(verkeerdVerstuurd == 0, "woordregels: nooit lezen of opstellen als versturen", "\(verkeerdVerstuurd)")
    print("woordregels: \(woordGoed)/\(woordSet.count) goed, \(verkeerdVerstuurd) verkeerd als versturen")

    print("toets-router: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

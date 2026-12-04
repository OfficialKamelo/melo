// Eén uitvoerweg voor elk voorstel van de kiezer (16 nov 2026, ontwerp "intentie eerst"). De kiezer (Apple FM, Gemma of de
// woordregels) geeft alleen een VOORSTEL: een korte reeks stappen {actie, onderwerp, bestemming} of "onduidelijk". Hier
// beslist de code:
//   1. valideren: elke stap veilig maken (IntentieRegels.veilig: versturen zonder verstuurwoord = opstellen), hooguit drie
//      stappen, onbekende bestemmingen eruit;
//   2. plannen per stap (IntentiePlanner): wat nodig is, welke koppeling, welke effecten (Verklaring);
//   3. vlak vóór elke aanroep de HUIDIGE rechten van dit gesprek lezen (Rechten, uit de app, nooit uit het model) en ALLE
//      effecten van die stap toetsen. Een onbekend effect of een ontbrekend recht: die stap niet, met een zin van de code.
//      Andere stappen die los daarvan kunnen, gaan door (lezen, een concept in de chat).
// De koppelingen zelf zitten achter het protocol Koppelwerk: de app geeft de echte (Connectors, Plannen, BerichtAan), de
// toets een nagebootste die elke aanroep bijhoudt. Alleen Foundation. Toets: sh toets-router.sh.
import Foundation

/// Wat de kiezer voorstelt: een korte reeks stappen, of onduidelijk.
struct IntentieVoorstel: Equatable, Sendable, Codable {
  var stappen: [Intentie]
  var onduidelijk: Bool { stappen.isEmpty || stappen.contains { $0.actie == .onduidelijk } }
}

/// De rechten van dit gesprek, op het moment van uitvoeren (de app leest ze telkens opnieuw: ingetrokken tussen twee
/// beurten = niet meer).
struct Rechten: Equatable, Sendable {
  /// Mag Melo iets versturen (een bericht, een uitnodiging)?
  var versturen = false
  /// Mag Melo iets in een dienst veranderen (een concept in Outlook, een afspraak, een taak)?
  var wijzigen = true
  /// Effecten die de app helemaal niet kent: altijd tegenhouden.
  static let bekend: Set<Handeling.Soort> = [.versturen, .verplaatsen, .verwijderen, .wijzigen, .plannen, .jezelf]
}

/// Het geheugen van het gesprek dat de uitvoering nodig heeft: het laatste concept en aan wie.
struct GesprekStand: Equatable, Sendable {
  var concept: String? = nil
  var conceptAan: [String] = []
  var vorige: Intentie? = nil
}

/// De koppelingen, zoals de uitvoering ze aanroept. De app: de echte; de toets: een nagebootste die meetelt.
protocol Koppelwerk: AnyObject, Sendable {
  /// Lezen (mail, agenda, taken …): nooit een effect.
  func lees(_ soort: Intentie.Soort, wanneer: String?, vraag: String) async -> String
  /// Een concept schrijven (het model mag de tekst maken), alleen in de chat.
  func schrijf(aan: [String], vraag: String, gelezen: String?) async -> String
  /// Is de ontvanger op die bestemming te bereiken (nummer, adres)?
  func bereikbaar(_ wie: String, op b: Intentie.Bestemming) async -> Bool
  /// Een tijd uit jouw woorden (of nil).
  func tijd(uit vraag: String, wanneer: String?) -> Date?
  /// De echte effecten. Worden alleen aangeroepen na de toets van de rechten.
  func verstuur(_ tekst: String, aan: [String], via b: Intentie.Bestemming) async -> Bool
  func plan(_ titel: String, op: Date, genodigden: [String]) async -> Bool
  func wijzig(_ i: Intentie) async -> Bool
}

/// Wat er per stap gebeurde.
struct StapUitkomst: Equatable, Sendable {
  enum Soort: Equatable, Sendable { case gelezen, concept, gedaan, tegengehouden, vraag, kanNiet }
  var soort: Soort
  var tekst: String
}

enum Uitvoering {
  static let maxStappen = 3

  /// Stap 1: het voorstel valideren. Wat het model zegt, is alleen een voorstel.
  static func valideer(_ v: IntentieVoorstel, vraag: String, context c: IntentieContext) -> IntentieVoorstel {
    var c = c
    var uit: [Intentie] = []
    for s in v.stappen.prefix(maxStappen) {
      let veilig = IntentieRegels.veilig(s, vraag: vraag, context: c)
      uit.append(veilig)
      // Een volgende stap in dezelfde vraag ziet de vorige als context ("… en schrijf Eva", "… en stuur het").
      c.vorige = veilig
      if veilig.actie == .opstellen { c.heeftConcept = true }
    }
    return IntentieVoorstel(stappen: uit)
  }

  /// Toets van alle effecten tegen de rechten en de poort. Nil: mag. Anders de zin waarom niet.
  static func toets(_ effecten: [Effect], rechten r: Rechten, poort: (Effect) -> Poort.Oordeel) -> String? {
    for e in effecten {
      guard Rechten.bekend.contains(e.soort) else { return onbekendZin }
      if e.soort == .versturen && !r.versturen { return Verstuurrecht.uitZin(e) }
      if [.wijzigen, .plannen, .verplaatsen, .verwijderen].contains(e.soort) && !r.wijzigen { return wijzigenUitZin }
      if case .nee(let z) = poort(e) { return z }
    }
    return nil
  }

  /// De hele beurt: valideren, per stap plannen, rechten toetsen vlak voor de aanroep, uitvoeren. `rechten` wordt per stap
  /// opnieuw gelezen (zo telt een intrekking meteen).
  static func voerUit(_ v: IntentieVoorstel, vraag: String, context c: IntentieContext, stand: inout GesprekStand,
                      rechten: () -> Rechten, poort: @escaping (Effect) -> Poort.Oordeel = { _ in .ja }, werk: Koppelwerk) async -> [StapUitkomst] {
    let v = valideer(v, vraag: vraag, context: c)
    if v.onduidelijk { return [StapUitkomst(soort: .vraag, tekst: IntentiePlanner.onduidelijkZin)] }
    var uit: [StapUitkomst] = []
    var gelezen: String? = nil
    for i in v.stappen {
      let tijd = werk.tijd(uit: vraag, wanneer: i.wanneer)
      var heeftNummer = true
      // Een antwoord op de open mail gaat naar de afzender van die mail: geen adres in Contacten nodig.
      let antwoordOpOpen = i.bestemming == .mail && c.openSoort == .mail && c.openVan != nil && i.wie == [c.openVan!]
      if [.versturen].contains(i.actie), let w = i.wie.first, i.bestemming != .chat, i.bestemming != .agenda, !antwoordOpOpen {
        heeftNummer = await werk.bereikbaar(w, op: i.bestemming)
      }
      let p = IntentiePlanner.plan(i, heeftTijd: tijd != nil, heeftNummer: heeftNummer, heeftConcept: stand.concept != nil)
      if let z = p.kanNiet { uit.append(StapUitkomst(soort: .kanNiet, tekst: z)); continue }
      for s in p.stappen {
        switch s {
        case .lees(let soort, let wanneer):
          let t = await werk.lees(soort, wanneer: wanneer, vraag: vraag)
          gelezen = t
          uit.append(StapUitkomst(soort: .gelezen, tekst: t))
        case .conceptInChat(let aan):
          let t = await werk.schrijf(aan: aan, vraag: vraag, gelezen: gelezen)
          stand.concept = t; stand.conceptAan = aan
          uit.append(StapUitkomst(soort: .concept, tekst: t))
        case .doe(let actie, let b, let aan, let effecten):
          // Vlak vóór de aanroep: de rechten van NU, voor ALLE effecten van deze stap.
          if let z = toets(effecten, rechten: rechten(), poort: poort) { uit.append(StapUitkomst(soort: .tegengehouden, tekst: z)); continue }
          let gelukt: Bool
          switch (actie, b) {
          case (.versturen, _):
            let ontvangers = aan.isEmpty ? stand.conceptAan : aan
            guard let tekst = stand.concept else { uit.append(StapUitkomst(soort: .vraag, tekst: IntentiePlanner.welkeTekstVraag)); continue }
            guard !ontvangers.isEmpty else { uit.append(StapUitkomst(soort: .vraag, tekst: IntentiePlanner.wieVraag)); continue }
            gelukt = await werk.verstuur(tekst, aan: ontvangers, via: b)
          case (_, .agenda):
            guard let t = tijd else { uit.append(StapUitkomst(soort: .vraag, tekst: IntentiePlanner.tijdVraag(i.wanneer))); continue }
            gelukt = await werk.plan(stand.concept.map { Tekst.kort($0, 60) } ?? i.wanneer ?? "", op: t, genodigden: aan)
          default:
            gelukt = await werk.wijzig(i)
          }
          uit.append(StapUitkomst(soort: gelukt ? .gedaan : .kanNiet, tekst: gelukt ? gedaanZin(actie, b) : nietGelukt))
        }
      }
      if let q = p.vraag { uit.append(StapUitkomst(soort: .vraag, tekst: q)) }
      stand.vorige = i
    }
    return uit
  }

  static var onbekendZin: String { L("Dat doe ik niet: ik weet niet zeker wat het buiten Melo verandert.", "I won't do that: I'm not sure what it changes outside Melo.", "Das mache ich nicht: Ich weiß nicht sicher, was es außerhalb von Melo ändert.") }
  static var wijzigenUitZin: String { L("Iets veranderen staat uit in dit gesprek.", "Changing things is off in this chat.", "Etwas ändern ist in diesem Chat aus.") }
  static var nietGelukt: String { L("Dat lukte niet.", "That didn't work.", "Das hat nicht geklappt.") }
  static func gedaanZin(_ a: Intentie.Actie, _ b: Intentie.Bestemming) -> String {
    switch (a, b) {
    case (.versturen, .whatsapp): L("Verstuurd via WhatsApp.", "Sent via WhatsApp.", "Über WhatsApp gesendet.")
    case (.versturen, _): L("Verstuurd.", "Sent.", "Gesendet.")
    case (_, .agenda): L("Staat in je agenda.", "It's in your calendar.", "Steht in deinem Kalender.")
    default: L("Gedaan.", "Done.", "Erledigt.")
    }
  }
}

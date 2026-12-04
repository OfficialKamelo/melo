// De stand van de invoer (uit App/Vorm.swift, 2 dec 2026): welke typkaart er onder de tekst staat. Sinds 2 dec via Invoerrust:
// korte tekst meteen, lange tekst ontdubbeld en buiten de hoofddraad (plakken soepel; Gedeeld/Invoerrust.swift).
import SwiftUI

/// De stand van de invoer: welke kaart, of het lijstje met soorten ("/").
@MainActor final class VormStand: ObservableObject {
  @Published private(set) var vorm: Vorm?
  @Published private(set) var palet = false
  /// De taal van wat je typt (8 nov): de typkaart tekent daarin, zoals het antwoord straks ("Abendessen mit Priya Freitag 20
  /// Uhr" gaf op een Nederlandse iPhone "Vrijdag 30 okt" en "Zet erin"). nil: de taal van het toestel.
  @Published private(set) var taal: MeloTaal?
  private var volger = VormVolger()
  /// Eén keer: "Vraag Melo" op de kaart, dan gaat de tekst naar Melo en niet in Agenda.
  var naarMelo = false

  /// `uit`: geen kaart (een bijlage, Melo is bezig, of woorden waarbij Melo hulp biedt). `uitBij`: dezelfde vraag, maar een
  /// controle op de tekst zelf (zorg, wekker, NS), die bij lange tekst met de rest buiten de hoofddraad gaat.
  /// Sinds 2 dec (Invoerrust): korte tekst meteen, zoals altijd; lange tekst 250 ms na de laatste toets, buiten de hoofddraad.
  func tekst(_ t: String, uit: Bool = false, uitBij: (@Sendable (String) -> Bool)? = nil, nu: Date = Date()) {
    invoerrust.plan(t, werk: { t in VormStand.herken(t, uit: uit, uitBij: uitBij, nu: nu) },
                    klaar: { [weak self] h in self?.zet(t, h) })
  }
  /// Wacht tot de herkenning van een lange tekst klaar is (toetsen; na een plak).
  func rust() async { await invoerrust.rust() }
  /// Hoe vaak de herkenning voor lange tekst echt draaide (toets-plakken).
  var herkend: Int { invoerrust.keer }
  private let invoerrust = Invoerrust()

  /// Wat de tekst zegt, zonder iets aan de stand te veranderen: dit is het zware deel.
  struct Herkend: Sendable { var palet = false, geen = true, vorm: Vorm? = nil, taal: MeloTaal? = nil }
  nonisolated static func herken(_ t: String, uit: Bool, uitBij: (@Sendable (String) -> Bool)?, nu: Date) -> Herkend {
    let uit = uit || (uitBij?(t) ?? false)
    let k = t.trimmingCharacters(in: .whitespaces)
    let p = !uit && k == "/"
    // Een reis die de reiskaart kan klaarzetten ("vlucht naar Rome 3 maart", "trein naar Utrecht morgen om 9"): die kaart
    // (Gedeeld/Reizen.swift), geen typkaart, tenzij je de agenda noemt of "herinner me" zegt (7 nov). Kaartjes, tafels en
    // openingstijden houdt Vormen.herken al tegen. Openingstijden staat hier niet meer: "remind me in 2 hours to call mom" las
    // Openingstijden.vraag als een winkel en kreeg geen kaart (toets 8 nov).
    let geen = uit || p || (Reizen.herken(t, nu: nu) != nil && !Vormen.wilErin(t))
    let vorm = geen ? nil : Vormen.herken(t, nu: nu)
    return Herkend(palet: p, geen: geen, vorm: vorm, taal: vorm == nil ? nil : taal(t))
  }
  /// De taal van de kaart; zelfde regel als Chat.stuur (MeloTaal.van, niet als het het toestel is).
  nonisolated static func taal(_ t: String) -> MeloTaal? { MeloTaal.van(t).flatMap { $0 == MeloTaal.toestel ? nil : $0 } }
  private func zet(_ t: String, _ h: Herkend) {
    let v = metAgenda(metBotsing(h.geen ? volger.zie("", nil) : volger.zie(t, h.vorm)))
    if h.palet != palet { palet = h.palet }
    if v != vorm { vorm = v }
    // Alleen opnieuw herkennen als er een kaart staat (een kaart die bleef staan terwijl je verder typt: hier).
    let nieuw = v == nil ? nil : h.vorm != nil ? h.taal : VormStand.taal(t)
    if nieuw != taal { taal = nieuw }
  }
  func zetVast() { volger.zetVast(); vorm = metAgenda(metBotsing(volger.getoond)) }

  // De agenda per titel (AgendaKiezer): Melo kiest buiten de main actor, even na de laatste toets. Koos jij er zelf een op
  // de kaart, dan blijft die staan tot de kaart weg is.
  private var agendaVoor = ""
  private var agendaGekozen: AgendaKiezer.Agenda?
  private var agendaZelf: AgendaKiezer.Agenda?
  private var agendaZoek: Task<Void, Never>?
  private func metAgenda(_ v: Vorm?) -> Vorm? {
    guard var v, v.soort == .afspraak, v.zeker, AgendaKiezer.magLezen else { return v }
    if let a = agendaZelf { v.agenda = a; return v }
    let sleutel = v.titel + "\n" + v.plek
    if sleutel == agendaVoor { v.agenda = agendaGekozen; return v }
    agendaVoor = sleutel; agendaZoek?.cancel()
    v.agenda = agendaGekozen
    let titel = v.titel, plek = v.plek
    agendaZoek = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(250))
      guard !Task.isCancelled else { return }
      let a = await Task.detached { AgendaKiezer.voor(titel: titel, plek: plek) }.value
      guard let self, !Task.isCancelled, self.agendaVoor == sleutel else { return }
      self.agendaGekozen = a
      if var w = self.vorm, w.soort == .afspraak, self.agendaZelf == nil, w.agenda != a { w.agenda = a; self.vorm = w }
    }
    return v
  }

  /// Jij koos op de kaart een andere agenda: op de kaart en onthouden voor de volgende keer.
  func kiesAgenda(_ a: AgendaKiezer.Agenda) {
    agendaZelf = a
    if var w = vorm { w.agenda = a; vorm = w; AgendaKiezer.onthoud(titel: w.titel, agenda: a.id) }
  }

  // De botsing per begin en duur onthouden: tijdens het typen verandert de tijd zelden, en de agenda lezen gebeurt buiten
  // de main actor, even na de laatste toets.
  private var botsVoor: (Date, Int)?
  private var botsTekst = ""
  private var botsZoek: Task<Void, Never>?
  private func metBotsing(_ v: Vorm?) -> Vorm? {
    guard var v, v.soort == .afspraak, v.zeker, let b = v.begin else { return v }
    if let (ob, om) = botsVoor, ob == b, om == v.minuten { v.botsing = botsTekst; return v }
    botsVoor = (b, v.minuten); botsTekst = ""; botsZoek?.cancel()
    let m = v.minuten
    botsZoek = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(250))
      guard !Task.isCancelled else { return }
      let blok = await Task.detached { Vormen.botsing(b, minuten: m, met: Vormen.bezet(b, minuten: m)) }.value
      guard let self, !Task.isCancelled, let (ob, om) = self.botsVoor, ob == b, om == m else { return }
      self.botsTekst = blok.map(Vormen.botsingTekst) ?? ""
      if var w = self.vorm, w.begin == b, w.minuten == m, w.soort == .afspraak, w.botsing != self.botsTekst { w.botsing = self.botsTekst; self.vorm = w }
    }
    return v
  }
  func leeg() { invoerrust.stop(); _ = volger.zie("", nil); vorm = nil; palet = false; agendaZelf = nil; agendaVoor = ""; agendaGekozen = nil }
}

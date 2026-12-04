// Wat er klaarstaat lezen voordat de vraag naar Melo gaat (22 okt 2026, top 5 onderdeel 2). Eén gewone foto: Beeld.swift,
// zoals sinds 22 okt. Een document (meer foto's, een scan, een PDF, of één foto met veel tekst): Gedeeld/Documenten.swift,
// binnen het tokenbudget van het gesprek. Chat roept alleen `lees` aan.
import Foundation

/// Wat Chat naar het gesprek stuurt.
struct GelezenBijlage {
  /// De vraag: wat je typte, of (niets getypt) de vaste vraag van de app.
  var vraag: String
  /// De app vulde de vraag in: dan valt er niets te leren voor Over jou.
  var ingevuld: Bool
  /// Wat het model bij de vraag krijgt (Beeld.voorModel of Documenten.voorModel).
  var tekst: String
  /// Het kleine plaatje voor in de ballon.
  var beeld: Data?
  /// Het gelezen document (voor Mijn papieren), of nil bij een gewone foto.
  var document: GelezenDocument?
  /// Woorden over niet meer willen leven in het document zelf: dan meteen de hulplijn, ook als de samenvatting ze wegliet.
  var zorg: Bool
  /// Wat de app zelf boven het antwoord zet (bij een bankafschrift: de bedragen, Budget.kop).
  var kop: String? = nil
  /// De app zette een vaste oplichtingwaarschuwing in `kop` (Oplichting.ontvangen of een nieuw rekeningnummer): dan gaan
  /// zinnen met een betaalopdracht uit het antwoord (Chat.verder, Betalen.zonderBetaalopdracht).
  var oplichting = false
  /// De tekst die de app las, zonder uitleg voor het model: voor "wat zal ik hierop reageren?" (Antwoord.opties, 27 okt).
  var gelezen = ""
  /// Een uitgeschreven opname, met tijden: onder het antwoord om open te klappen en te kopiëren.
  var uitgeschreven: Opname.Uitgeschreven? = nil
  /// Lukte het lezen niet (een opname die de app niet kan uitschrijven): deze zin, zonder het model.
  var fout: String? = nil
}

extension Bijlage {
  /// - Parameter budget: hoeveel tokens het document mag kosten (Documenten.budget met de instructies van het gesprek).
  func lees(vraag t: String, budget: () async -> Int) async -> GelezenBijlage {
    // Een opname: eerst uitschrijven op de iPhone, dan net als een lang document binnen het budget van het gesprek.
    if let url = opname {
      voortgang = L("Opname uitschrijven…", "Transcribing recording…", "Aufnahme abschreiben…")
      do {
        let o = try await Opname.schrijfUit(url, taal: Spraak.taal) { d in
          Task { @MainActor in self.voortgang = L("Uitschrijven \(Int(d * 100))%", "Transcribing \(Int(d * 100))%", "Abschreiben \(Int(d * 100))%") }
        }
        let doc = GelezenDocument(naam: o.naam, paginas: [o.tekst], miniatuur: nil)
        let (tekst, samengevat) = await Documenten.binnenBudget(doc, budget: await budget(), voortgang: { _, _ in })
        return GelezenBijlage(vraag: t.isEmpty ? Opname.standaardVraag : t, ingevuld: t.isEmpty,
                              tekst: Opname.voorModel(o, tekst: tekst, samengevat: samengevat), beeld: nil, document: doc,
                              zorg: MeloRegels.zorgNodig(o.tekst), gelezen: o.tekst, uitgeschreven: o)
      } catch {
        return GelezenBijlage(vraag: t, ingevuld: false, tekst: "", beeld: nil, document: nil, zorg: false, fout: Opname.melding(error))
      }
    }
    // Een bankafschrift: de code rekende alles uit; het model krijgt alleen het overzicht (Gedeeld/Budget.swift).
    if let o = afschrift {
      let vraag = t.isEmpty ? L("Waar ging mijn geld heen?", "Where did my money go?", "Wohin ging mein Geld?") : t
      let taal = L("nl", "en", "de")
      return GelezenBijlage(vraag: vraag, ingevuld: t.isEmpty, tekst: Budget.voorTips(o, taal: taal), beeld: nil, document: nil, zorg: false, kop: Budget.kop(o, taal: taal))
    }
    if let d = data {
      let l = await Beeld.lees(d)
      // Een trackcode op een screenshot of foto (tekst of barcode): Melo onthoudt hem voor "waar is mijn pakket?" (App/Pakketten.swift).
      await Pakketten.gedeeld.onthoud(uitTekst: ([l.tekst] + l.codes).joined(separator: "\n"))
      if !Documenten.lijktDocument(l) {
        // Een screenshot van een appje of sms die op oplichting lijkt: de vaste waarschuwing erboven, zoals bij getypte tekst
        // (Gedeeld/Oplichting.swift; tester 13 nov: "de oplichtingwaarschuwing hangt af van het lezen van screenshots").
        let taal = Beeld.taal(van: t) ?? MeloTaal.nu.rawValue
        let waarschuwing = Oplichting.ontvangen(l.tekst, taal: taal) ?? Betalen.waarschuwingBericht(l.tekst, taal: taal)
        return GelezenBijlage(vraag: t.isEmpty ? Beeld.standaardVraag : t, ingevuld: t.isEmpty,
                              tekst: Beeld.voorModel(l, vraag: t) + (waarschuwing == nil ? "" : "\n" + Oplichting.voorModel(taal: taal)),
                              beeld: Beeld.miniatuur(d), document: nil, zorg: false, kop: waarschuwing, oplichting: waarschuwing != nil, gelezen: l.tekst)
      }
    }
    let lezen: @Sendable (Int, Int) async -> Void = { n, totaal in
      await MainActor.run { self.voortgang = L("Pagina \(n) van \(totaal)", "Page \(n) of \(totaal)", "Seite \(n) von \(totaal)") }
    }
    let doc = if let pdf { await Documenten.lees(pdf: pdf.data, naam: pdf.naam, voortgang: lezen) }
              else { await Documenten.lees(beelden: beelden, voortgang: lezen) }
    let b = await budget()
    let samenvatten: @Sendable (Int, Int) async -> Void = { n, totaal in
      await MainActor.run { self.voortgang = L("Samenvatten \(n) van \(totaal)", "Summarising \(n) of \(totaal)", "Zusammenfassen \(n) von \(totaal)") }
    }
    let (tekst, samengevat) = await Documenten.binnenBudget(doc, budget: b, voortgang: samenvatten)
    // Een rekening: bedrag, termijn, rekening en kenmerk zet de app zelf boven het antwoord (Gedeeld/Betalen.swift; bij een
    // Nederlandse factuur noemde het model "€ 89,00 al betaald", doorlichting 23 okt punt 10). Niet bij een medische brief.
    // De taal van de vraag (16 nov, taaltoets: L("nl", "en", "de") gaf in de andere talen "en", dus een Engelse kop).
    let taal = (MeloTaal.vraag ?? MeloTaal.van(t) ?? MeloTaal.nu).rawValue
    // Een lange nepmail of -brief (screenshot, scan of pdf): de vaste waarschuwing, en dan geen kop "te betalen" eronder.
    let nep = doc.medisch ? nil : Oplichting.ontvangen(doc.tekst, taal: taal)
    let rekening = doc.medisch || nep != nil ? nil : Betalen.lees(doc.tekst)
    await Pakketten.gedeeld.onthoud(uitTekst: doc.tekst)   // een trackcode in een pdf of gescande brief (App/Pakketten.swift)
    // Geld terug (jaarafrekening, teruggave): een eigen kop, nooit "betaal" (toets van 20, 9 nov: "Je moet € 236,18 betalen").
    let terug = doc.medisch || rekening != nil || nep != nil ? nil : Betalen.teruggave(doc.tekst)
    // "Ons rekeningnummer is gewijzigd": een vaste waarschuwing boven alles (dagtoets 29 okt, Betalen.waarschuwing).
    let waarschuwing = nep == nil ? Betalen.waarschuwing(doc.tekst, taal: taal) : nil
    // Onder het bedrag de zin uit de brief, letterlijk, met bedrag en termijn vet (BronZin, 6 nov).
    let kop = [nep, waarschuwing, rekening.map { Betalen.kop($0, taal: taal) + "\n" + BronZin.onderKop(doc.tekst, bedrag: $0.bedrag, termijn: $0.termijn, taal: taal) },
               terug.map { Betalen.kopTeruggave($0, taal: taal) },
               // Geen rekening: de zin met wat je vóór een datum moet doen (BronZin.teDoenKop, taaltoets 17 nov).
               rekening == nil && terug == nil && nep == nil && !doc.medisch ? BronZin.teDoenKop(doc.tekst, taal: taal) : nil]
      .compactMap { $0 }.joined(separator: "\n\n")
    return GelezenBijlage(vraag: t.isEmpty ? Documenten.standaardVraag : t, ingevuld: t.isEmpty,
                          tekst: Documenten.voorModel(doc, tekst: tekst, samengevat: samengevat) + (rekening.map { "\n" + Betalen.voorModel($0, taal: taal) } ?? "")
                            + (terug.map { "\n" + Betalen.voorModelTeruggave($0, taal: taal) } ?? "")
                            + (waarschuwing == nil ? "" : "\n" + Betalen.waarschuwingVoorModel(taal: taal))
                            + (nep == nil ? "" : "\n" + Oplichting.voorModel(taal: taal)),
                          beeld: doc.miniatuur, document: doc, zorg: MeloRegels.zorgNodig(doc.tekst),
                          kop: kop.isEmpty ? nil : kop, oplichting: nep != nil, gelezen: doc.tekst)
  }
}

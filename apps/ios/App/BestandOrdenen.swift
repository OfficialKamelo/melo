// Bestanden (OneDrive, Dropbox) en GitHub in de chat na jouw ja (15 nov 2026: "dit moet ook zo bij alle andere
// connectors"). Regels in Gedeeld/BestandActies.swift en Gedeeld/GitHubActies.swift; hier het verloop: zoeken, de kaart om
// af te vinken (App/Goedkeuring.swift), uitvoeren, nakijken, en de kaart met terugzetten (ActieTerugKaart, AgendaOrdenen).
// Hetzelfde bestand in melo-ios (App/) en melo-mac.
import SwiftUI

@MainActor enum BestandOrdenen {
  static var gelatenZoals: String { L("Goed, ik laat het zoals het is.", "Okay, I'll leave it as it is.", "Gut, ich lasse es, wie es ist.") }
  static var geenSchrijfrecht: String {
    L("Daarvoor moet Microsoft Melo één keer toestaan dit aan te passen. Dat lukte nu niet; probeer het nog eens.", "For this, Microsoft has to allow Melo to change it once. That didn't work now; please try again.", "Dafür muss Microsoft Melo einmal erlauben, das zu ändern. Das hat gerade nicht geklappt; versuch es noch einmal.")
  }
  static func schrijfrecht(_ sleutel: String) async -> Bool {
    if UserDefaults.standard.bool(forKey: sleutel) { return true }
    UserDefaults.standard.set(true, forKey: sleutel)
    do { try await Microsoft.verbind(); return true } catch { UserDefaults.standard.set(false, forKey: sleutel); return false }
  }

  // MARK: bestanden

  static func bestanden(_ o: BestandActies.Opdracht, nu: Date = Date()) async -> (String, ActieTerug?) {
    var bronnen: [BestandBron] = []
    if ConnectorDienst.onedrive.aan, o.bron != .dropbox { bronnen.append(.onedrive) }
    if ConnectorDienst.dropbox.aan, o.bron != .onedrive { bronnen.append(.dropbox) }
    guard !bronnen.isEmpty else {
      return (L("Daarvoor moet OneDrive of Dropbox aan staan bij Koppelingen.", "For this, OneDrive or Dropbox has to be on in Connections.", "Dafür muss OneDrive oder Dropbox unter Verbindungen eingeschaltet sein."), nil)
    }
    var doelen: [BestandDoel] = []
    if case .nieuweMap(let m) = o.actie {
      doelen = [BestandDoel(bron: bronnen[0], id: "nieuw", naam: m, map: "", isMap: true)]
    } else {
      for b in bronnen {
        let woord = o.naam ?? ""
        if b == .onedrive {
          let pad = woord.isEmpty ? "/me/drive/recent?$top=50" : BestandActies.zoekPad(woord)
          doelen += BestandActies.onedrive(uit: (try? await BestandActies.graph("GET", pad, nil)) ?? [:])
        } else {
          let j = woord.isEmpty ? try? await BestandActies.dropbox("files/list_folder", ["path": "", "recursive": true, "limit": 200])
                                : try? await BestandActies.dropbox("files/search_v2", ["query": woord, "options": ["max_results": 25, "file_status": "active"]])
          doelen += BestandActies.dropbox(uit: j ?? [:])
        }
      }
      doelen = BestandActies.kies(doelen, voor: o)
    }
    guard !doelen.isEmpty else { return (L("Ik vond geen bestanden die daarbij passen. Er is niets veranderd.", "I didn't find any matching files. Nothing changed.", "Ich habe keine passenden Dateien gefunden. Nichts wurde geändert."), nil) }
    if doelen.contains(where: { $0.bron == .onedrive }), !(await schrijfrecht(Microsoft.bestandenSchrijfSleutel)) { return (geenSchrijfrecht, nil) }
    let gebruikt = [BestandBron.onedrive, .dropbox].filter { b in doelen.contains { $0.bron == b } }.map(\.naam)
    let deelt: Bool = { if case .deellink = o.actie { return true }; return false }()
    let terugKan: Bool = { if case .stopDelen = o.actie { return false }; return true }()
    let soort: GoedkeuringSoort = deelt ? .verstuur : (o.actie == .prullenbak ? .verwijder : .wijzig)
    var waar = gebruikt
    if deelt { waar.append(L("wie de link heeft kan het lezen", "anyone with the link can view", "wer den Link hat, kann es lesen")) }
    if o.actie == .prullenbak { waar.append(L("naar de Prullenbak, niet definitief", "to the Trash, not permanently", "in den Papierkorb, nicht endgültig")) }
    else if terugKan { waar.append(L("terug te zetten", "can be undone", "rückgängig zu machen")) }
    // E4: meer dan 10: per map bij elkaar, een voorbeeld op de kaart, uitvoeren in stukken met de stand.
    let mapVan: @Sendable (BestandDoel) -> String = { $0.mapNaam.isEmpty ? $0.bron.naam : $0.mapNaam }
    if doelen.count > Veel.grens { doelen = Veel.groepen(doelen, naam: mapVan).flatMap(\.items) }
    let verzoek = Goedkeuring.Verzoek(soort: soort, waar: waar.joined(separator: " · "), wat: Veel.voorbeeld(doelen, .bestanden, naam: mapVan) ?? "",
                                      titel: GoedkeuringRegels.alsVraag(o.actie.kop(doelen.count, naam: doelen.first?.naam ?? "")),
                                      items: doelen.map { .init(id: $0.bron.rawValue + ":" + $0.id, titel: $0.naam, regel: ([$0.mapNaam.isEmpty ? $0.bron.naam : $0.mapNaam] + ($0.gewijzigd.map { [Tekst.dag($0)] } ?? [])).joined(separator: " · ")) },
                                      kopPerAantal: GoedkeuringRegels.vragen(doelen.count) { n in o.actie.kop(n, naam: doelen.first?.naam ?? "") }, jaPerAantal: GoedkeuringRegels.jaKnoppen(.bestand, doelen.count),
                                      handeling: BestandActies.handeling(o.actie, doelen))
    if let z = Goedkeuring.weigering(verzoek) { return (z, nil) }
    Bezig.gedeeld.stap(Bezig.kaartMaken, klaar: Bezig.gevonden(verzoek.items.count))
    guard let (aan, tik) = await Goedkeuring.gedeeld.vraagLijstMetTik(verzoek), !aan.isEmpty else { return (gelatenZoals, nil) }
    BestandActies.geenDropboxRecht = false
    let gekozen = doelen.filter { aan.contains(BestandActies.sleutel($0)) }, actieNu = o.actie
    OrdenenVoortgang.begin(gekozen.count)
    let r = await Veel.voerUit(gekozen, naam: mapVan, voortgang: OrdenenVoortgang.stand) { x in await BestandActies.doe(actieNu, x, nu: nu, toestemming: tik) }
    let gelukt = r.gelukt, mislukt = r.mislukt.map(\.naam), gestopt = Veel.gestoptZin(gedaan: r.gelukt.count + r.mislukt.count, gestopt: r.gestopt.count)
    if gelukt.isEmpty, !gestopt.isEmpty { return (gestopt, nil) }
    var zin = BestandActies.zin(o.actie, gelukt: gelukt.count, mislukt: mislukt) + (gestopt.isEmpty ? "" : " " + gestopt)
    if BestandActies.geenDropboxRecht { zin += " " + BestandActies.dropboxGeenRecht }
    let adressen = gelukt.map(\.nu.adres).filter { !$0.isEmpty }
    if !adressen.isEmpty { zin += "\n" + adressen.joined(separator: "\n") }
    guard !gelukt.isEmpty else { return (zin, nil) }
    let actie = o.actie
    let terug = gelukt.compactMap { BestandActies.terug(actie, was: $0.was, nu: $0.nu) }
    let knop = deelt ? L("Trek de link in", "Revoke the link", "Link zurückziehen") : (terug.isEmpty ? "" : L("Zet terug", "Undo", "Rückgängig"))
    // Terugzetten: één soort actie (de omgekeerde) op alle bestanden die het raakt.
    let terugH = terug.first.map { Handeling(soort: BestandActies.soort($0.0), dienst: "bestanden", doelen: terug.map { BestandActies.sleutel($0.1) }, actie: Poort.naam($0.0)) }
    return (zin, ActieTerug(titel: actie.gedaan(gelukt.count), regel: MailActies.gecontroleerd(gebruikt.joined(separator: ", ")), knop: knop,
                            handeling: terugH,
                            doe: { tik in
                              var n = 0
                              for (a, d) in terug where await BestandActies.doe(a, d, toestemming: tik) != nil { n += 1 }
                              return n == terug.count ? L("Teruggezet: alles staat weer zoals het was.", "Undone: everything is back as it was.", "Rückgängig gemacht: alles ist wieder wie vorher.")
                                : L("Terugzetten lukte bij \(n) van de \(terug.count). Kijk even na.", "Undo worked for \(n) of \(terug.count). Please check.", "Rückgängig klappte bei \(n) von \(terug.count). Schau kurz nach.")
                            }))
  }

  // MARK: GitHub

  static func github(_ o: GitHubActies.Opdracht) async -> (String, ActieTerug?) {
    guard ConnectorDienst.github.aan else {
      return (L("Daarvoor moet GitHub aan staan bij Koppelingen.", "For this, GitHub has to be on in Connections.", "Dafür muss GitHub unter Verbindungen eingeschaltet sein."), nil)
    }
    let melding = [GitHubActies.Actie.gelezen, .dempen, .volgen].contains(o.actie)
    let alle = melding ? GitHubActies.meldingen(uit: (try? await GitHubActies.api("GET", "/notifications?per_page=50", nil)) ?? [])
                       : GitHubActies.items(uit: (try? await GitHubActies.api("GET", GitHubActies.zoekPad(o), nil)) ?? [:])
    let kies = GitHubActies.kies(alle, voor: o)
    guard !kies.isEmpty else { return (L("Ik vond niets op GitHub dat daarbij past. Er is niets veranderd.", "I found nothing on GitHub that matches. Nothing changed.", "Ich habe auf GitHub nichts Passendes gefunden. Nichts wurde geändert."), nil) }
    var waar = ["GitHub"]
    if case .reactie(let t) = o.actie { waar.append(L("je reactie: „\(t)”", "your comment: “\(t)”", "dein Kommentar: „\(t)“")) }
    if o.actie.verstuurt { waar.append(L("wie meekijkt krijgt bericht", "watchers are notified", "Beobachter bekommen Bescheid")) }
    waar.append(GitHubActies.terug(o.actie) == nil ? L("niet terug te zetten", "can't be undone", "nicht rückgängig zu machen") : L("terug te zetten", "can be undone", "rückgängig zu machen"))
    let verzoek = Goedkeuring.Verzoek(soort: o.actie.verstuurt ? .verstuur : .wijzig, waar: waar.joined(separator: " · "), wat: "",
                                      titel: GoedkeuringRegels.alsVraag(o.actie.kop(kies.count)),
                                      items: kies.map { .init(id: $0.id, titel: $0.titel, regel: $0.nummer > 0 ? "\($0.repo) #\($0.nummer)" + ($0.pr ? " · PR" : "") : $0.repo) },
                                      kopPerAantal: GoedkeuringRegels.vragen(kies.count, o.actie.kop), jaPerAantal: GoedkeuringRegels.jaKnoppen(.punt, kies.count),
                                      handeling: GitHubActies.handeling(o.actie, kies))
    if let z = Goedkeuring.weigering(verzoek) { return (z, nil) }
    Bezig.gedeeld.stap(Bezig.kaartMaken, klaar: Bezig.gevonden(verzoek.items.count))
    guard let (aan, tik) = await Goedkeuring.gedeeld.vraagLijstMetTik(verzoek), !aan.isEmpty else { return (gelatenZoals, nil) }
    var gelukt: [GitHubDoel] = [], mislukt: [String] = []
    for x in kies where aan.contains(x.id) {
      if let n = await GitHubActies.doe(o.actie, x, toestemming: tik) { gelukt.append(n) } else { mislukt.append(x.titel) }
    }
    let zin = GitHubActies.zin(o.actie, gelukt: gelukt, mislukt: mislukt)
    guard !gelukt.isEmpty, let terug = GitHubActies.terug(o.actie) else { return (zin, nil) }
    let actie = o.actie
    let klaar = gelukt   // vaste kopie voor Zet terug (de closure is @Sendable)
    return (zin, ActieTerug(titel: actie.gedaan(gelukt.count), regel: MailActies.gecontroleerd("GitHub"), knop: L("Zet terug", "Undo", "Rückgängig"),
                            handeling: GitHubActies.handeling(terug, klaar),
                            doe: { tik in
                              var n = 0
                              for g in klaar where await GitHubActies.doe(terug, g, toestemming: tik) != nil { n += 1 }
                              return n == klaar.count ? L("Teruggezet.", "Undone.", "Rückgängig gemacht.") + (actie.verstuurt ? " " + L("Wie meekeek, kreeg het eerste bericht al.", "Watchers already got the first notification.", "Beobachter haben die erste Nachricht schon bekommen.") : "")
                                : L("Terugzetten lukte bij \(n) van de \(klaar.count). Kijk even op GitHub.", "Undo worked for \(n) of \(klaar.count). Please check GitHub.", "Rückgängig klappte bei \(n) von \(klaar.count). Schau kurz auf GitHub.")
                            }))
  }
}

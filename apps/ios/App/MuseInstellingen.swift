// Instellingen › Melo doet (28 nov 2026, Muse-functies op de iPhone): de naam van je assistent (stap 8), en wat later
// bijkomt (rechten per koppeling, je gegevens, probleem melden, uitnodigen). Eén kaart met rijen; elke rij een blad.
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum MuseInstBlad: String, Identifiable { case naam, rechten, kluis, betalen; var id: String { rawValue } }

struct MuseInstKaart: View {
  @ObservedObject private var stand = MuseStand.gedeeld
  @State private var blad: MuseInstBlad?
  @AppStorage(Webklusjes.sleutel) private var web = false
  var body: some View {
    InstKaart(kop: L("Melo doet", "Melo does", "Melo macht")) {
      InstPijlRij(icoon: "person.text.rectangle", tint: InstKleur.blauw, titel: L("Naam van je assistent", "Your assistant's name", "Name deines Assistenten"),
                  waarde: AssistentNaam.weergave(stand.w.naam)) { blad = .naam }
      InstPijlRij(icoon: "lock.shield", tint: InstKleur.blauw, titel: L("Rechten per koppeling", "Permissions per connection", "Rechte je Verbindung")) { blad = .rechten }
      InstPijlRij(icoon: "creditcard", tint: InstKleur.blauw, titel: L("Je kaart", "Your card", "Deine Karte"),
                  waarde: Betaalkaart.label().map { "•••• " + $0.laatste4 } ?? L("Geen", "None", "Keine")) { blad = .betalen }
      // Winkelen in de browser (stap 11-ios): standaard uit, zoals webklusjes op de Mac.
      InstSchakelRij(icoon: "safari", tint: InstKleur.blauw, titel: L("Winkelen in de browser", "Shopping in the browser", "Einkaufen im Browser"),
                     uitleg: L("Melo vergelijkt, kijkt prijzen na en legt na je ja iets in je mandje. De browser staat in beeld; afrekenen doe jij.",
                               "Melo compares, checks prices and, after your yes, adds something to your basket. The browser stays in view; you do the checkout.",
                               "Melo vergleicht, prüft Preise und legt nach deinem Ja etwas in den Warenkorb. Bezahlen machst du."),
                     aan: $web)
      if web {
        InstPijlRij(icoon: "key", tint: InstKleur.blauw, titel: L("Kluis", "Vault", "Tresor"), waarde: "\(Inlogkluis.gedeeld.logins.count)") { blad = .kluis }
      }
      GegevensDownloadRij()
    }
    .sheet(item: $blad) { b in
      NavigationStack {
        Group {
          switch b {
          case .naam: NaamBlad()
          case .rechten: RechtenBlad()
          case .betalen: InstBetalen()
          case .kluis: KluisBlad()
          }
        }
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { blad = nil }.fontWeight(.semibold) } }
      }
    }
  }
}

/// Stap 8: Melo, drie voorstellen of je eigen naam (Gedeeld/Kennismaken.swift).
struct NaamBlad: View {
  @ObservedObject private var stand = MuseStand.gedeeld
  @State private var eigen = ""
  @State private var fout = false
  var body: some View {
    let nu = AssistentNaam.weergave(stand.w.naam)
    Form {
      Section {
        ForEach([AssistentNaam.standaard] + AssistentNaam.voorstellen, id: \.self) { n in
          Button { stand.werk { $0.naam = n == AssistentNaam.standaard ? "" : n } } label: {
            HStack { Text(n).foregroundStyle(MeloKleur.tekst); Spacer(); if nu == n { Image(systemName: "checkmark") } }
          }
        }
      }
      Section {
        TextField(L("Eigen naam", "Your own name", "Eigener Name"), text: $eigen).onSubmit(bewaar)
        Button(L("Bewaar", "Save", "Sichern"), action: bewaar)
      } footer: { if fout { Text(L("Alleen letters, hooguit 20.", "Letters only, at most 20.", "Nur Buchstaben, höchstens 20.")) } }
    }
    .navigationTitle(L("Naam", "Name", "Name"))
  }
  func bewaar() {
    guard let n = AssistentNaam.schoon(eigen) else { fout = true; return }
    fout = false; eigen = ""
    stand.werk { $0.naam = n == AssistentNaam.standaard ? "" : n }
  }
}

/// Stap 10: per koppeling wat Melo mag (Gedeeld/Poort.swift, Rechten). Lezen is gekoppeld zijn of de schakelaar in Op je
/// iPhone; Maken en Versturen of wijzigen na je ja zijn eigen schakelaars, en de poort dwingt ze af, ook met een tik.
struct RechtenBlad: View {
  static let koppelingen: [(naam: String, dienst: String)] = [
    (L("Agenda", "Calendar", "Kalender"), "agenda"), (L("Herinneringen", "Reminders", "Erinnerungen"), "herinneringen"),
    ("Mail", "mail"), ("WhatsApp", "whatsapp"), (L("Notities", "Notes", "Notizen"), "notities"), (L("Bestanden", "Files", "Dateien"), "bestanden"),
    ("GitHub", "github"), (L("Opdrachten", "Shortcuts", "Kurzbefehle"), "opdrachten"),
  ]
  @State private var stand: [String: Bool] = [:]
  var body: some View {
    Form {
      ForEach(Self.koppelingen, id: \.dienst) { k in
        Section(k.naam) {
          ForEach(Recht.allCases, id: \.self) { r in
            Toggle(isOn: Binding(get: { stand[k.dienst + r.rawValue] ?? Koppelrechten.mag(r, k.dienst) }, set: { Koppelrechten.zet(r, k.dienst, $0); stand[k.dienst + r.rawValue] = $0 })) {
              VStack(alignment: .leading, spacing: 2) {
                Text(Koppelrechten.naam(r))
                Text(Koppelrechten.uitleg(r)).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
              }
            }
          }
        }
      }
    }
    .navigationTitle(L("Rechten", "Permissions", "Rechte"))
  }
}

// MARK: Download je gegevens (stap 13)

/// Alles wat Melo van je bewaart in één zip (Gedeeld/Gegevensexport.swift, gelijk aan de Mac). Pas na een tik wordt hij
/// gemaakt, in de tijdelijke map van de app; jij kiest in Bewaar in Bestanden of het deelblad waar hij heen gaat. Daarna gaat
/// de tijdelijke kopie weg. Niet versleuteld: dat staat erbij.
struct GegevensDownloadRij: View {
  @State private var zip: URL?
  @State private var fout = false
  var body: some View {
    InstPijlRij(icoon: "square.and.arrow.down", tint: InstKleur.blauw, titel: L("Download je gegevens", "Download your data", "Deine Daten herunterladen")) { maak() }
      .fileExporter(isPresented: Binding(get: { zip != nil }, set: { if !$0 { weg() } }), item: zip.map(ZipBestand.init), contentTypes: [.zip],
                    defaultFilename: zip?.lastPathComponent) { _ in weg() }
      .alert(L("Dat lukte niet", "That didn't work", "Das hat nicht geklappt"), isPresented: $fout) { Button("OK") {} }
  }
  @MainActor func maak() {
    let g = Geheugen.gedeeld.profiel
    let b = Gegevensexport.bestanden(
      jouwNaam: g.naam, overJou: g.overJou, feiten: g.feiten.map(\.tekst),
      gesprekken: Bewaard.gedeeld.lijst.map { .init(titel: $0.titel, datum: $0.datum, berichten: $0.regels.map { ($0.ik, $0.tekst) }) },
      taken: TakenLijst.gedeeld.taken.map { (titel: $0.titel, wanneer: Taken.wanneer($0)) },
      doelen: DoelenLijst.gedeeld.doelen,
      artefacten: Artefacten.opDezeIPhone.map { .init(titel: $0.titel, tekst: $0.tekst, datum: $0.datum) },
      beslissingen: GoedkeuringLog.gedeeld.items)
    if Droog.aan { fout = true; return }   // proef: geen export met je echte gegevens
    let u = FileManager.default.temporaryDirectory.appending(path: "Melo-" + Gegevensexport.datum(Date()) + ".zip")
    do { try Bestanden.zip(b).write(to: u, options: [.atomic, .completeFileProtection]); zip = u } catch { fout = true }
  }
  func weg() { if let zip { try? FileManager.default.removeItem(at: zip) }; zip = nil }
}

/// De zip voor fileExporter, zonder hem nog eens in het geheugen te lezen dan nodig.
struct ZipBestand: Transferable {
  let url: URL
  static var transferRepresentation: some TransferRepresentation { FileRepresentation(exportedContentType: .zip) { SentTransferredFile($0.url) } }
}

// MARK: Probleem melden (stap 14)

/// Over Melo › Probleem melden (Gedeeld/Melden.swift, gelijk aan de Mac). Onderwerp, wat er gebeurde, en als jij dat aanzet
/// een schermafbeelding van alleen Melo (het venster van de app, niet je andere apps of de statusbalk). Je ziet vooraf de
/// JSON die weggaat; pas Verstuur stuurt. Geen naam, mailadres of gesprekken.
struct MeldenRij: View {
  @State private var open = false
  var body: some View {
    InstPijlRij(icoon: "exclamationmark.bubble", tint: InstKleur.blauw, titel: L("Probleem melden", "Report a problem", "Problem melden")) { open = true }
      .sheet(isPresented: $open) { NavigationStack { MeldenBlad { open = false } } }
  }
}

struct MeldenBlad: View {
  let sluit: () -> Void
  @State private var m = Melding(versie: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
                                 systeem: UIDevice.current.systemName + " " + UIDevice.current.systemVersion)
  @State private var metScherm = false
  @State private var bezig = false
  @State private var uitslag: String?
  @State private var weg = false
  var body: some View {
    Form {
      if weg, let uitslag {
        Text(uitslag).font(.system(size: meeschalend(17)))
      } else {
        Section {
          Picker(L("Onderwerp", "Topic", "Thema"), selection: $m.onderwerp) { ForEach(Melding.Onderwerp.allCases, id: \.self) { Text($0.naam).tag($0) } }
          TextField(L("Wat gebeurde er?", "What happened?", "Was ist passiert?"), text: $m.tekst, axis: .vertical).lineLimit(4...10)
          Toggle(L("Schermafbeelding van Melo erbij", "Include a screenshot of Melo", "Bildschirmfoto von Melo anhängen"), isOn: $metScherm)
            .onChange(of: metScherm) { m.scherm = metScherm ? Self.scherm() : nil }
        }
        Section(L("Dit gaat weg", "This is sent", "Das wird gesendet")) {
          Text(m.voorbeeld()).font(.system(size: meeschalend(13), design: .monospaced)).foregroundStyle(.secondary).textSelection(.enabled)
        }
        if let uitslag { Text(uitslag).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.rood) }
      }
    }
    .navigationTitle(L("Probleem melden", "Report a problem", "Problem melden")).navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button(weg ? L("Klaar", "Done", "Fertig") : L("Annuleer", "Cancel", "Abbrechen")) { sluit() } }
      if !weg {
        ToolbarItem(placement: .confirmationAction) {
          Button(bezig ? L("Even…", "One moment…", "Moment…") : L("Verstuur", "Send", "Senden")) { Task { await stuur() } }
            .fontWeight(.semibold).disabled(bezig || m.probleem != nil)
        }
      }
    }
  }

  /// Alleen het venster van Melo (wat achter dit blad staat), als PNG. Geen schermopname van iOS nodig.
  @MainActor static func scherm() -> Data? {
    guard let w = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).flatMap(\.windows).first(where: \.isKeyWindow) else { return nil }
    let r = UIGraphicsImageRenderer(bounds: w.bounds)
    return r.image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: false) }.pngData()
  }

  func stuur() async {
    guard m.probleem == nil else { return }
    if Droog.nep { uitslag = "(proef) niet verstuurd"; return }   // proef (-droog): geen melding naar Kamelo
    bezig = true; defer { bezig = false }
    let sessie = URLSession(configuration: .ephemeral)
    let ok = ((try? await sessie.data(for: m.verzoek()))?.1 as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
    if ok {
      weg = true
      uitslag = L("Verstuurd. Je meldingsnummer is \(m.ticket).", "Sent. Your report number is \(m.ticket).", "Gesendet. Deine Meldungsnummer ist \(m.ticket).")
    } else {
      uitslag = L("Versturen lukte niet. Probeer het later, of mail hello@kamelo.eu met nummer \(m.ticket).", "Sending failed. Try later, or email hello@kamelo.eu with number \(m.ticket).", "Senden hat nicht geklappt. Versuch es später oder schreib an hello@kamelo.eu mit Nummer \(m.ticket).")
    }
  }
}

// MARK: Uitnodigen en code inwisselen (stap 16, alleen met -D MELO_UITNODIGEN)

#if MELO_UITNODIGEN
/// Over Melo: Nodig iemand uit (deelblad met de link naar kamelo.eu, Melo houdt niet bij wie) en Code inwisselen (alleen de
/// vorm van de code op dit apparaat; verzilveren kan nog niet, er gaat niets weg en aan het abonnement verandert niets).
struct UitnodigenRijen: View {
  @State private var code = ""
  @State private var uitslag: String?
  var body: some View {
    ShareLink(item: Uitnodigen.link, message: Text(Uitnodigen.bericht)) {
      Label(L("Nodig iemand uit", "Invite someone", "Jemanden einladen"), systemImage: "person.badge.plus")
    }
    VStack(alignment: .leading, spacing: Ruimte.tegen) {
      HStack {
        TextField("KAM-ABCD-EFGH", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled()
        Button(L("Controleer", "Check", "Prüfen")) {
          switch Uitnodigen.controleer(code) {
          case .vormGoed(let c): code = c; uitslag = L("Deze code ziet er goed uit. Inwisselen kan nog niet in deze versie.", "This code looks right. Redeeming isn't possible in this version yet.", "Dieser Code sieht richtig aus. Einlösen geht in dieser Version noch nicht.")
          case .fout(let z): uitslag = z
          }
        }
      }
      Text(uitslag ?? L("Een code van een vriend of van Kamelo.", "A code from a friend or from Kamelo.", "Ein Code von Freunden oder von Kamelo."))
        .font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
    }
  }
}
#endif

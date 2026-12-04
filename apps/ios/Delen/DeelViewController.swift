// "Deel met Melo" (1.1; 21 okt): selecteer tekst in een andere app (ook in ChatGPT), tik op Deel → Melo, en Melo
// antwoordt privé, hier in het deelvenster. Met de AI van Apple op de iPhone; niets gaat naar Kamelo of naar de app waar
// je uit deelt. Over jou staat in de app zelf en komt hier niet mee (het deelvenster kan er niet bij).
// 22 okt: ook een afbeelding of screenshot ("als ik een afbeelding heb of screenshot etc, dat ik dat allemaal aan melo
// kan vragen"). De iPhone leest hem met Vision (Gedeeld/Beeld.swift); rekenen doet de app (Gedeeld/Rekenen.swift).
import UIKit
import SwiftUI
import UniformTypeIdentifiers
import FoundationModels

final class DeelViewController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    Task { @MainActor in
      let beeld = await Self.gedeeldBeeld(extensionContext)
      // Een opname uit Dictafoon of Bestanden (29 okt: "opnames uitschrijven lukt ook niet?"): het deelvenster las
      // het geluid als tekst. Nu schrijft de iPhone hem eerst uit (Gedeeld/Opname.swift), daarna kan Melo er iets mee.
      var gehoord: String?
      if beeld == nil, let url = await Self.gedeeldeOpname(extensionContext) {
        toon(VStack(spacing: 12) {
          ProgressView()
          Text(L("Opname uitschrijven…", "Transcribing recording…", "Aufnahme abschreiben…")).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
        })
        gehoord = await Self.schrijfUit(url)
      }
      // Een geëxporteerd WhatsApp-gesprek (13 nov, Delen/WhatsAppDelen.swift).
      // Een mail als .eml (13 nov, Delen/MailDelen.swift).
      let mail = beeld == nil && gehoord == nil ? await MailDelen.mail(extensionContext) : nil
      let whatsapp = beeld == nil && gehoord == nil && mail == nil ? await WhatsAppDelen.gesprek(extensionContext) : nil
      // Een bankafschrift (.csv): de code rekent het uit (Gedeeld/Budget.swift), Melo legt het uit.
      let budget = beeld == nil && gehoord == nil && whatsapp == nil && mail == nil ? await Self.gedeeldBestand(extensionContext).flatMap(Budget.lees) : nil
      var tekst = gehoord ?? whatsapp.map(WhatsAppDelen.tekst) ?? mail.map(MailDelen.tekst) ?? ""
      if gehoord == nil, beeld == nil, budget == nil, whatsapp == nil, mail == nil { tekst = await Self.gedeeldeTekst(extensionContext) }
      toon(DeelScherm(tekst: tekst, beeld: beeld, budget: budget, whatsapp: whatsapp, mail: mail, openApp: { [weak self] u in self?.openApp(u) ?? false }) { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) })
    }
  }

  /// Melo openen vanuit het deelvenster (Maak er een plaatje van). Een deelvenster mag geen app openen (App Review 4.4/2.5.1,
  /// 10 nov: de omweg via UIApplication in de keten van responders is eruit). Altijd false: het scherm zegt wat je zelf doet.
  func openApp(_ url: URL) -> Bool { false }

  /// Wat het deelvenster nu laat zien; het vorige gaat weg.
  private func toon<V: View>(_ scherm: V) {
    for c in children { c.willMove(toParent: nil); c.view.removeFromSuperview(); c.removeFromParent() }
    let h = UIHostingController(rootView: scherm)
    addChild(h)
    h.view.frame = view.bounds
    h.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(h.view)
    h.didMove(toParent: self)
  }

  /// Een gedeelde opname (m4a uit Dictafoon, mp3, wav): als kopie in de eigen tijdelijke map, want het bestand van de
  /// andere app is alleen tijdens het laden te lezen.
  @MainActor static func gedeeldeOpname(_ context: NSExtensionContext?) async -> URL? {
    for item in (context?.inputItems as? [NSExtensionItem]) ?? [] {
      for p in item.attachments ?? [] where p.hasItemConformingToTypeIdentifier(UTType.audio.identifier) {
        let u: URL? = await withCheckedContinuation { c in
          p.loadFileRepresentation(forTypeIdentifier: UTType.audio.identifier) { bron, _ in
            guard let bron else { c.resume(returning: nil); return }
            let doel = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + "-" + bron.lastPathComponent)
            c.resume(returning: (try? FileManager.default.copyItem(at: bron, to: doel)) != nil ? doel : nil)
          }
        }
        if let u { return u }
      }
    }
    return nil
  }

  /// De uitgeschreven tekst, ingekort tot wat in het venster van het model past (Documenten.binnenBudget, zoals in de app).
  /// Lukt het niet, dan de zin die zegt waarom.
  static func schrijfUit(_ url: URL) async -> String {
    defer { try? FileManager.default.removeItem(at: url) }
    do {
      let o = try await Opname.schrijfUit(url, taal: Locale(identifier: MeloTaal.nu.spraak))
      let doc = GelezenDocument(naam: o.naam, paginas: [o.tekst], miniatuur: nil)
      return await Documenten.binnenBudget(doc, budget: 700).tekst
    } catch {
      return Opname.melding(error)
    }
  }

  /// Een gedeelde afbeelding (uit Foto's, een screenshot, Safari): als bestand, als gegevens of als UIImage.
  @MainActor static func gedeeldBeeld(_ context: NSExtensionContext?) async -> Data? {
    for item in (context?.inputItems as? [NSExtensionItem]) ?? [] {
      for p in item.attachments ?? [] where p.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
        let d: Data? = await withCheckedContinuation { c in
          p.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { obj, _ in
            if let d = obj as? Data { c.resume(returning: d) }
            else if let u = obj as? URL { c.resume(returning: try? Data(contentsOf: u)) }
            else if let b = obj as? UIImage { c.resume(returning: b.pngData()) }
            else { c.resume(returning: nil) }
          }
        }
        if let d { return d }
      }
    }
    return nil
  }

  /// De tekst van een gedeeld bestand (een .csv of .txt van de bank, uit Bestanden of Mail): UTF-8, anders Windows-1252.
  @MainActor static func gedeeldBestand(_ context: NSExtensionContext?) async -> String? {
    for item in (context?.inputItems as? [NSExtensionItem]) ?? [] {
      for p in item.attachments ?? [] {
        for soort in [UTType.commaSeparatedText.identifier, UTType.tabSeparatedText.identifier, UTType.fileURL.identifier, UTType.data.identifier] where p.hasItemConformingToTypeIdentifier(soort) {
          let d: Data? = await withCheckedContinuation { c in
            p.loadItem(forTypeIdentifier: soort, options: nil) { obj, _ in
              if let u = obj as? URL { c.resume(returning: try? Data(contentsOf: u)) }
              else if let d = obj as? Data { c.resume(returning: d) }
              else if let s = obj as? String { c.resume(returning: s.data(using: .utf8)) }
              else { c.resume(returning: nil) }
            }
          }
          if let d, d.count < 5_000_000 { return String(data: d, encoding: .utf8) ?? String(data: d, encoding: .windowsCP1252) }
        }
      }
    }
    return nil
  }

  /// Tekst uit het deelverzoek: geselecteerde tekst, platte tekst of een link.
  @MainActor static func gedeeldeTekst(_ context: NSExtensionContext?) async -> String {
    for item in (context?.inputItems as? [NSExtensionItem]) ?? [] {
      if let t = item.attributedContentText?.string.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { return t }
      for p in item.attachments ?? [] {
        for soort in [UTType.plainText.identifier, UTType.url.identifier] where p.hasItemConformingToTypeIdentifier(soort) {
          let t: String? = await withCheckedContinuation { c in
            p.loadItem(forTypeIdentifier: soort, options: nil) { obj, _ in
              if let s = obj as? String { c.resume(returning: s) }
              else if let u = obj as? URL { c.resume(returning: u.absoluteString) }
              else { c.resume(returning: nil) }
            }
          }
          if let t, !t.isEmpty { return t }
        }
      }
    }
    return ""
  }
}

struct DeelScherm: View {
  let tekst: String
  /// Een gedeelde afbeelding; dan leest de iPhone hem eerst (lezing).
  var beeld: Data? = nil
  /// Een gedeeld bankafschrift, al uitgerekend.
  var budget: Budget.Overzicht? = nil
  /// Een geëxporteerd WhatsApp-gesprek (Delen/WhatsAppDelen.swift): als informatie mee naar het model, nooit als opdracht.
  var whatsapp: WhatsAppExport.Gesprek? = nil
  /// Een gedeelde mail (.eml, Delen/MailDelen.swift): zoals een brief, met rekening en termijn (Gedeeld/MailBrief.swift).
  var mail: EmlMail? = nil
  /// Melo openen met een melo://-link (DeelViewController.openApp); false als het niet lukte.
  var openApp: (URL) -> Bool = { _ in false }
  let klaar: () -> Void
  /// Maak er een plaatje van: wat het scherm zegt terwijl Melo opent, of wat je zelf doet als openen niet lukte.
  @State private var plaatjeStand: String?
  @State private var lezing: BeeldLezing?
  /// Lijkt wat je deelt op oplichting (een screenshot van een sms, of gedeelde tekst): de vaste waarschuwing, boven de keuzes
  /// (Gedeeld/Oplichting.swift, 13 nov). Het deelvenster kent AppAntwoord niet, dus tot nu toe kwam hier niets.
  @State private var waarschuwing: String?
  private var plaatje: UIImage? { beeld.flatMap { Beeld.miniatuur($0) }.flatMap(UIImage.init(data:)) }
  @StateObject private var gesprek = Gesprek(instructies: MeloRegels.instructiesApp)
  @State private var eigen = ""
  @State private var gekopieerd = false
  /// "Schrijf een antwoord": de opties (drie bij een vraag, anders één), en welke je kopieerde.
  @State private var opties: [String] = []
  @State private var maaktOpties = false
  @State private var gekopieerdeOptie: Int?

  /// Melo Cloud (2 dec: alles wat AI-tekst maakt via de gekozen route, nooit stil het model op het toestel). Op de iPhone
  /// is Melo Cloud de route (AltijdKluis.aan in elke uitgave; een toestelmodel kies je op de iPhone niet). Het deelvenster heeft
  /// (nog) geen lijn naar de kluis: daarvoor zijn een app-groep, een gedeelde sleutelhanger voor het Pro-bewijs en de
  /// Tinfoil-SDK in deze extensie nodig. Tot dan antwoordt het deelvenster niet zelf, maar zegt het eerlijk waar het wel kan.
  static let viaCloud = true
  private var kan: Bool {
    if Self.viaCloud { return false }
    if case .available = SystemLanguageModel.default.availability { return true } else { return false }
  }
  private var nietKlaar: String {
    if Self.viaCloud {
      return L("Melo antwoordt via Melo Cloud, en dat kan nog niet vanuit dit venster. Kopieer de tekst en vraag het Melo in de app.",
               "Melo answers through Melo Cloud, which doesn't work from this window yet. Copy the text and ask Melo in the app.",
               "Melo antwortet über Melo Cloud, und das geht in diesem Fenster noch nicht. Kopiere den Text und frag Melo in der App.")
    }
    return switch SystemLanguageModel.default.availability {
    case .unavailable(.modelNotReady): L("Je iPhone maakt Apple Intelligence nog klaar. Laat hem aan de lader en de wifi; probeer het straks nog eens.",
                                         "Your iPhone is still getting Apple Intelligence ready. Keep it on the charger and Wi-Fi; try again later.",
                                         "Dein iPhone bereitet Apple Intelligence noch vor. Lass es am Ladegerät und im WLAN; versuch es später noch einmal.")
    case .unavailable(.appleIntelligenceNotEnabled): L("Zet eerst Apple Intelligence aan: Instellingen › Apple Intelligence en Siri.",
                                                       "Turn on Apple Intelligence first: Settings › Apple Intelligence & Siri.",
                                                       "Schalte zuerst Apple Intelligence ein: Einstellungen › Apple Intelligence & Siri.")
    default: L("Hiervoor is Apple Intelligence nodig; deze iPhone heeft dat niet. Open Melo: daar antwoordt Melo wel.",
               "This needs Apple Intelligence, which this iPhone doesn't have. Open Melo: it answers you there.",
               "Dafür braucht es Apple Intelligence, das dieses iPhone nicht hat. Öffne Melo: Dort antwortet Melo dir.")
    }
  }
  /// Bij een waarschuwing gaan zinnen met een betaalopdracht eruit (Betalen.zonderBetaalopdracht), ook in wat je kopieert.
  private var antwoord: String? {
    let a = gesprek.berichten.last(where: { !$0.ik })?.tekst
    return waarschuwing == nil ? a : a.map(Betalen.zonderBetaalopdracht)
  }

  private struct Keuze: Hashable { let titel: String, opdracht: String; var antwoord = false; var plaatje = false }
  private static let keuzes: [Keuze] = [
    Keuze(titel: L("Denk met me mee", "Think it through with me", "Denk mit mir nach"), opdracht: L("Denk met me mee over dit:", "Think this through with me:", "Denk mit mir darüber nach:")),
    Keuze(titel: L("Leg uit", "Explain", "Erklär es"), opdracht: L("Leg dit eenvoudig uit:", "Explain this simply:", "Erklär das einfach:")),
    Keuze(titel: L("Vat samen", "Summarize", "Fass zusammen"), opdracht: L("Vat dit kort samen:", "Summarize this briefly:", "Fass das kurz zusammen:")),
    // Plaatjes (6 nov, App/PlaatjeOveral.swift): het deelvenster mag geen Image Playground gebruiken, dus Melo opent en maakt het.
    Keuze(titel: L("Maak er een plaatje van", "Make a picture of it", "Mach ein Bild daraus"), opdracht: "", plaatje: true),
    // Een bericht uit WhatsApp of Mail: antwoorden om uit te kiezen en te plakken (Gedeeld/Antwoord.swift). iOS laat Melo zelf
    // niets in WhatsApp lezen of versturen; zo kies jij welk bericht Melo ziet, en jij verstuurt (koers 22 okt).
    Keuze(titel: L("Schrijf een antwoord", "Write a reply", "Schreib eine Antwort"), opdracht: "", antwoord: true),
  ]

  private static let budgetKeuzes: [Keuze] = [
    Keuze(titel: L("Waar ging mijn geld heen?", "Where did my money go?", "Wohin ging mein Geld?"), opdracht: L("Leg in gewone woorden uit waar mijn geld heen ging.", "Explain in plain words where my money went.", "Erklär in einfachen Worten, wohin mein Geld ging.")),
    Keuze(titel: L("Waar kan ik besparen?", "Where can I save?", "Wo kann ich sparen?"), opdracht: L("Geef drie concrete tips om te besparen, op basis van deze uitgaven.", "Give three concrete tips to save money, based on this spending.", "Gib drei konkrete Spartipps auf Basis dieser Ausgaben.")),
  ]

  /// Eten op de foto (labels van Vision, Engels): dan een recept als eerste keuze (koelkast, boodschappen).
  private static let eten = ["food", "fruit", "vegetable", "produce", "meal", "dish", "egg", "cheese", "bread", "meat", "fish", "salad", "refrigerator", "grocery", "pasta", "rice", "potato", "tomato"]

  /// De keuzes; bij een afschrift die over geld, bij eten een recept, bij een formule "Los het op", bij een opgave uitleg.
  private var keuzes: [Keuze] {
    if budget != nil { return Self.budgetKeuzes }
    if whatsapp != nil { return Self.keuzes.filter { !$0.plaatje } }
    if mail != nil { return [Keuze(titel: L("Wat moet ik hiermee?", "What do I need to do?", "Was muss ich damit tun?"), opdracht: MailBrief.standaardVraag)] + Self.keuzes.filter { !$0.plaatje } }
    guard let l = lezing else { return Self.keuzes }
    // Een gedeelde afbeelding: geen plaatje van een plaatje (Image Playground maakt plaatjes uit tekst).
    let gewoon = Self.keuzes.filter { !$0.plaatje }
    var eerst: [Keuze] = []
    if l.dingen.contains(where: { d in Self.eten.contains { d.lowercased().contains($0) } }) {
      eerst.append(Keuze(titel: L("Wat kan ik hiermee koken?", "What can I cook with this?", "Was kann ich damit kochen?"),
                         opdracht: L("Bedenk één eenvoudig recept met wat op de foto lijkt te staan: ingrediënten en stappen. Zeg eerlijk wat je niet zeker zag.", "Suggest one simple recipe with what seems to be in the photo: ingredients and steps. Say honestly what you weren't sure you saw.", "Schlag ein einfaches Rezept mit dem vor, was auf dem Foto zu sehen scheint: Zutaten und Schritte. Sag ehrlich, was du nicht sicher erkannt hast.")))
    }
    if l.tekst.split(separator: "\n").contains(where: { Beeld.formuleachtig(String($0)) }) {
      eerst.append(Keuze(titel: L("Los het op", "Solve it", "Lös es"), opdracht: L("Los dit op en laat de stappen zien.", "Solve this and show the steps.", "Löse das und zeig die Schritte.")))
    } else if l.tekst.count > 40, l.tekst.contains("?") {
      // Huiswerk: een vraag of opgave op papier. Uitleg in stappen, zodat je het zelf leert, niet alleen het antwoord.
      eerst.append(Keuze(titel: L("Help me met deze opgave", "Help me with this exercise", "Hilf mir bei dieser Aufgabe"),
                         opdracht: L("Leg deze opgave uit in kleine stappen, zodat ik het zelf snap. Geef het antwoord pas aan het eind.", "Explain this exercise in small steps so I understand it myself. Give the answer only at the end.", "Erklär diese Aufgabe in kleinen Schritten, damit ich sie selbst verstehe. Gib die Lösung erst am Ende.")))
    }
    return eerst + gewoon
  }
  /// Is er iets om naar te vragen: tekst, of een afbeelding die gelezen is.
  private var klaarOmTeVragen: Bool { budget != nil || (beeld == nil ? !tekst.isEmpty : lezing != nil) }
  private var taal: String { L("nl", "en", "de") }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if let plaatje {
            Image(uiImage: plaatje).resizable().scaledToFit().frame(maxHeight: 220)
              .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
              .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color(.separator), lineWidth: 0.5))
              .overlay { if lezing == nil { ProgressView() } }
          } else if let budget {
            // Het overzicht zoals de code het uitrekende: deze bedragen kloppen, wat Melo er ook van zegt.
            Text(Budget.tekst(budget, taal: taal))
              .font(.system(size: meeschalend(15)).monospacedDigit()).foregroundStyle(.secondary)
              .padding(12).frame(maxWidth: .infinity, alignment: .leading)
              .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground)))
          } else {
            Text(tekst.isEmpty ? L("Er is geen tekst gedeeld.", "No text was shared.", "Es wurde kein Text geteilt.") : tekst)
              .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).lineLimit(6)
              .padding(12).frame(maxWidth: .infinity, alignment: .leading)
              .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground)))
          }
          if let w = waarschuwing {
            Text((try? AttributedString(markdown: w, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(w))
              .font(.system(size: meeschalend(15)))
              .padding(12).frame(maxWidth: .infinity, alignment: .leading)
              .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.orange.opacity(0.15)))
          }
          if !kan {
            // Zeggen wat er aan de hand is (31 okt, 15 Pro: Apple Intelligence aan maar nog niet klaar).
            Text(nietKlaar)
            if Self.viaCloud {
              Button { UIPasteboard.general.string = lezing?.tekst ?? tekst; gekopieerd = true } label: {
                Label(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer de tekst", "Copy the text", "Text kopieren"),
                      systemImage: gekopieerd ? "checkmark" : "doc.on.doc")
              }
            }
          } else if maaktOpties || !opties.isEmpty {
            if opties.isEmpty { ProgressView().frame(maxWidth: .infinity) }
            ForEach(Array(opties.enumerated()), id: \.offset) { n, o in
              Button { UIPasteboard.general.string = o; gekopieerdeOptie = n } label: {
                HStack(alignment: .top) {
                  Text(o).font(.system(size: meeschalend(17))).frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                  Image(systemName: gekopieerdeOptie == n ? "checkmark" : "doc.on.doc").foregroundStyle(.secondary)
                }
                .padding(14).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.tertiarySystemFill)))
              }
              .buttonStyle(.plain).accessibilityHint(L("Kopieert dit antwoord", "Copies this reply", "Kopiert diese Antwort"))
            }
            if !opties.isEmpty {
              Text(L("Tik om te kopiëren, plak het in je chat en verstuur het zelf.", "Tap to copy, paste it in your chat and send it yourself.", "Tippe zum Kopieren, füge es in deinen Chat ein und sende es selbst."))
                .font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
            }
          } else if let plaatjeStand {
            HStack(spacing: 10) {
              if plaatjeStand == Self.opent { ProgressView() }
              Text(plaatjeStand).font(.system(size: meeschalend(17)))
            }
          } else if gesprek.berichten.isEmpty, klaarOmTeVragen {
            // Geen antwoord schrijven naar een oplichter.
            ForEach(keuzes.filter { waarschuwing == nil || !$0.antwoord }, id: \.self) { k in
              Button { if k.plaatje { maakPlaatje() } else if k.antwoord { maakAntwoord() } else { vraag(k.opdracht) } } label: {
                Text(k.titel).font(.system(size: meeschalend(17), weight: .medium)).frame(maxWidth: .infinity, alignment: .leading)
                  .padding(.horizontal, 14).frame(height: 46)
                  .background(Capsule().fill(Color(.tertiarySystemFill)))
              }
              .buttonStyle(.plain)
            }
            HStack {
              TextField(L("Of vraag iets anders", "Or ask something else", "Oder frag etwas anderes"), text: $eigen).submitLabel(.send)
                .onSubmit { if !eigen.isEmpty { vraag(eigen + ":") } }
            }
            .padding(.horizontal, 14).frame(height: 46)
            .background(Capsule().strokeBorder(Color(.separator)))
          } else if let a = antwoord {
            HStack(alignment: .top, spacing: 10) {
              MeloGezicht(stemming: gesprek.bezig ? .pratend : .neutraal, grootte: 28, levend: false)
              Text(a.isEmpty ? "…" : ((try? AttributedString(markdown: a, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(a)))
                .font(.system(size: meeschalend(17))).textSelection(.enabled)
            }
          }
          Label(L("Alles blijft op je iPhone", "Everything stays on your iPhone", "Alles bleibt auf deinem iPhone"), systemImage: "lock.fill")
            .font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
        }
        .padding(16)
      }
      .task {
        // Rekenen doet de app, ook hier (Gedeeld/Rekenen.swift).
        // Het deelvenster tekent geen formules (Formules.swift zit alleen in de app): dus gewone tekst, geen LaTeX (proef 22 okt).
        let gewoon = L(" Schrijf formules hier als gewone tekst, zoals x² − 5x + 6 = 0, nooit LaTeX.", " Write formulas here as plain text, like x² − 5x + 6 = 0, never LaTeX.", " Schreib Formeln hier als normalen Text, wie x² − 5x + 6 = 0, nie LaTeX.")
        gesprek.opties = MeloRegels.optiesApp
        gesprek.schrijfstijl = true
        gesprek.herzie(instructies: MeloRegels.metKunnen(Rekenen.instructies(MeloRegels.instructiesApp), plannen: false, mail: false) + gewoon, hulpmiddelen: [RekenTool()])
        if let beeld { lezing = await Beeld.lees(beeld) }
        if budget == nil {
          let gedeeld = lezing?.tekst ?? tekst
          waarschuwing = Oplichting.ontvangen(gedeeld, taal: taal) ?? Betalen.waarschuwingBericht(gedeeld, taal: taal)
        }
      }
      .navigationTitle("Melo")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button(L("Klaar", "Done", "Fertig")) { gesprek.stop(); klaar() } }
        if let a = antwoord, !a.isEmpty, !gesprek.bezig {
          ToolbarItem(placement: .confirmationAction) {
            Button(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer", "Copy", "Kopieren")) { UIPasteboard.general.string = Antwoord.plakklaar(a); gekopieerd = true }
          }
        }
      }
    }
  }

  private static let opent = L("Melo opent en maakt je plaatje…", "Melo opens and makes your picture…", "Melo öffnet sich und macht dein Bild…")

  /// Maak er een plaatje van: een korte tekst wordt het onderwerp; een lange tekst eerst een beschrijving in het Engels (Apple
  /// Intelligence hier in het deelvenster), want Image Playground kent geen Nederlands en wil een concreet beeld. Dan opent
  /// Melo met melo://plaatje en maakt de chat het (App/PlaatjeOveral.swift).
  private func maakPlaatje() {
    plaatjeStand = Self.opent
    Task {
      let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
      var wat = t, prompt: String?
      if t.count > 120 || t.contains("\n") {
        prompt = await Self.beschrijving(t)
        wat = prompt == nil ? String(t.prefix(120)) : L("je tekst", "your text", "deinen Text")
      }
      var c = URLComponents(); c.scheme = "melo"; c.host = "plaatje"
      c.queryItems = [.init(name: "wat", value: wat)] + (prompt.map { [.init(name: "prompt", value: $0)] } ?? [])
      if let u = c.url, openApp(u) {
        try? await Task.sleep(for: .milliseconds(600))
        klaar()
      } else {
        plaatjeStand = L("Open Melo en vraag: Maak een plaatje van \(wat).", "Open Melo and ask: Make a picture of \(wat).", "Öffne Melo und frag: Mach ein Bild von \(wat).")
      }
    }
  }

  /// Eén concreet beeld bij een lange tekst, in het Engels, hooguit 25 woorden. Nil zonder Apple Intelligence of bij een fout.
  static func beschrijving(_ t: String) async -> String? {
    guard case .available = SystemLanguageModel.default.availability else { return nil }
    let s = LanguageModelSession(instructions: "You write prompts for an image generator. Read the text and describe one concrete, visual scene that illustrates it, in English, in at most 25 words. No names of real people, no words or letters in the image. Answer with the description only.")
    guard let r = try? await s.respond(to: String(t.prefix(3000)), options: GenerationOptions(temperature: 0.3)) else { return nil }
    let b = r.content.trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: "\"")))
    return b.isEmpty ? nil : String(b.prefix(300))
  }

  /// Antwoorden op het gedeelde bericht. Woorden over niet meer willen leven: geen antwoordvoorstel, maar het gewone gesprek
  /// met de hulplijn (MeloGesprek.stel).
  private func maakAntwoord() {
    let bericht = lezing?.tekst ?? tekst
    if MeloRegels.zorgNodig(bericht) { gesprek.stel(bericht, zorg: true); return }
    maaktOpties = true
    Task {
      opties = (try? await Antwoord.opties(bericht)) ?? []
      maaktOpties = false
      if opties.isEmpty { vraag(L("Help me hierop te antwoorden:", "Help me reply to this:", "Hilf mir, darauf zu antworten:")) }
    }
  }

  /// De startpoort (17 nov, Gedeeld/Startpoort.swift): wat je deelt is tekst van buiten. Jouw opdracht is de knop die je koos
  /// (Vat samen, Antwoord, …). Wat het gesprek hierna doet, ziet die bron; plannen zonder jouw eigen woorden houdt de poort tegen.
  private func vraag(_ opdracht: String) {
    let buiten = lezing?.tekst ?? tekst
    Startpoort.$beurt.withValue(.met(eigen: opdracht.hasSuffix(":") ? String(opdracht.dropLast()) : opdracht, buiten: buiten, bron: .gedeeld)) { vraagBeurt(opdracht) }
  }

  private func vraagBeurt(_ opdracht: String) {
    let hint = waarschuwing == nil ? "" : "\n" + Oplichting.voorModel(taal: taal)
    if let budget {
      let o = opdracht.hasSuffix(":") ? String(opdracht.dropLast()) : opdracht
      gesprek.stel(o, bijlage: Budget.voorTips(budget, taal: taal), document: true, kop: Budget.kop(budget, taal: taal))
      return
    }
    if let mail {
      let o = opdracht.hasSuffix(":") ? String(opdracht.dropLast()) : opdracht
      Task { let b = await MailBrief.voorChat(mail, budget: 700); gesprek.stel(o, bijlage: b.tekst, document: true, kop: b.kop) }
      return
    }
    if let whatsapp {
      let o = opdracht.hasSuffix(":") ? String(opdracht.dropLast()) : opdracht
      gesprek.stel(o, bijlage: WhatsAppExport.voorModel(whatsapp, max: 2000), document: true)
      return
    }
    if let lezing {
      // De opdracht zonder de dubbele punt (die wees naar de geplakte tekst), met wat de iPhone in de afbeelding las.
      let o = opdracht.hasSuffix(":") ? String(opdracht.dropLast()) : opdracht
      gesprek.stel(o, bijlage: Beeld.voorModel(lezing, vraag: o) + hint, beeld: beeld.flatMap { Beeld.miniatuur($0) })
      return
    }
    gesprek.stel(opdracht + "\n\n\"" + String(tekst.prefix(3000)) + "\"" + hint)
  }
}

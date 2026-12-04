// Plaatjes maken op de iPhone (6 nov 2026: "Nu bouwen"): Image Playground van Apple (ImageCreator), op het toestel,
// zonder server; stijlen animatie, illustratie en schets. Foto-echt, en waar Apple Intelligence er niet is: het eigen
// beeldmodel (App/EigenBeeld.swift, SDXL op Core ML).
// Nooit .externalProvider: die stijl stuurt je vraag naar ChatGPT (iOS 26). Melo kiest de stijl zelf, uit de drie hieronder.
// Herkennen: App/PlaatjeVraag.swift. In de chat: App/Chat.swift (zoals een bestand, met de kaart PlaatjeKaart eronder).
import SwiftUI
import ImagePlayground
import QuickLook
import FoundationModels

enum Plaatjes {
  struct Gemaakt: Equatable {
    let url: URL
    let vraag: PlaatjeVraag
    /// Een zin erbij, zoals "Voor foto-echte plaatjes zet ik een beeldmodel klaar … Tot dan maak ik een illustratie."
    var opmerking: String? = nil
  }
  enum Stand: Equatable {
    case bezig(PlaatjeVraag), klaar(Gemaakt), mislukt(PlaatjeVraag)
    /// Mislukt: alleen de zin waarom, geen leeg vlak.
    var metKaart: Bool { if case .mislukt = self { false } else { true } }
  }

  static func stijl(_ s: PlaatjeVraag.Stijl) -> ImagePlaygroundStyle {
    switch s {
    case .animatie: .animation
    case .illustratie: .illustration
    case .schets: .sketch
    // Foto-echt doet het eigen beeldmodel (EigenBeeld.swift); is dat er nog niet, dan de illustratie.
    case .foto: .illustration
    }
  }

  static func bezigZin(_ v: PlaatjeVraag) -> String {
    L("Ik maak een plaatje van \(v.onderwerp). Dat duurt even.", "Making a picture of \(v.onderwerp). This takes a moment.", "Ich mache ein Bild von \(v.onderwerp). Das dauert einen Moment.")
  }
  static func klaarZin(_ v: PlaatjeVraag) -> String {
    L("Hier is je plaatje van \(v.onderwerp). Gemaakt op je iPhone.", "Here's your picture of \(v.onderwerp). Made on your iPhone.", "Hier ist dein Bild von \(v.onderwerp). Auf deinem iPhone gemacht.")
  }

  static let geenAppleIntelligence = L(
    "Plaatjes maken kan alleen op een iPhone of iPad met Apple Intelligence. Deze heeft dat niet.",
    "Making pictures only works on an iPhone or iPad with Apple Intelligence. This one doesn't have it.",
    "Bilder machen geht nur auf einem iPhone oder iPad mit Apple Intelligence. Dieses hat das nicht.")
  static let nietKlaar = L(
    "Plaatjes maken staat nog niet klaar. Zet Apple Intelligence aan bij Instellingen › Apple Intelligence en Siri, of wacht tot het klaar is met downloaden.",
    "Making pictures isn't ready yet. Turn on Apple Intelligence in Settings › Apple Intelligence & Siri, or wait until it has finished downloading.",
    "Bilder machen ist noch nicht bereit. Schalte Apple Intelligence ein unter Einstellungen › Apple Intelligence & Siri, oder warte, bis der Download fertig ist.")
  static let geenMensen = L(
    "Plaatjes van echte mensen maakt Melo niet. Probeer een dier, een ding of een plek.",
    "Melo doesn't make pictures of real people. Try an animal, a thing or a place.",
    "Bilder von echten Menschen macht Melo nicht. Versuch ein Tier, ein Ding oder einen Ort.")
  static let achtergrond = L(
    "Het plaatje stopte omdat Melo naar de achtergrond ging. Vraag het nog eens.",
    "The picture stopped because Melo went to the background. Ask again.",
    "Das Bild wurde abgebrochen, weil Melo in den Hintergrund ging. Frag noch einmal.")
  static let lukteNiet = L(
    "Dat plaatje lukte niet. Probeer het met andere woorden.",
    "That picture didn't work. Try different words.",
    "Das Bild hat nicht geklappt. Versuch es mit anderen Worten.")

  enum Fout: Error { case zin(String) }

  /// Alleen in een Debug-bouw met de proefstand (-stuurProef; App Store 2.5.19: niets hiervan in release): elke stap in tmp/plaatje-proef.txt, op te halen met devicectl.
  @MainActor static func proef(_ regel: String) {
#if DEBUG
    guard Proef.waarde("-stuurProef") != nil else { return }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("plaatje-proef.txt")
    let r = Data("\(Date().formatted(date: .omitted, time: .standard)) \(regel)\n".utf8)
    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(r); try? h.close() } else { try? r.write(to: url) }
#endif
  }

  /// Maakt één plaatje en zet het als PNG in tmp (zoals de bestanden: weg na een dag, en bij Gegevens wissen).
  /// Twee routes: Image Playground (snel; tekenfilm, illustratie, schets) en het eigen beeldmodel (EigenBeeld.swift: foto-echt,
  /// en waar Image Playground niet kan).
  /// Met Melo Cloud of je eigen AI geen plaatjes (2 dec: nooit mengen): de kluis van Tinfoil heeft geen beeldmodel
  /// (de relay laat alleen /v1/chat/completions door), en Image Playground of het eigen beeldmodel op deze iPhone zou de keuze
  /// stil omzeilen. Dus eerlijk uit (Klusroute.lijn).
  static var zonderBeeldmodel: String {
    L("Plaatjes maken kan nu niet. Je koos Melo Cloud (of je eigen AI), en daar is nog geen beeldmodel. Op je iPhone maak ik het niet stiekem. Er is niets verstuurd.",
      "I can't make pictures right now. You chose Melo Cloud (or your own AI), and there's no image model there yet. I won't quietly make it on your iPhone. Nothing was sent.",
      "Bilder kann ich gerade nicht machen. Du hast Melo Cloud (oder deine eigene KI) gewählt, und dort gibt es noch kein Bildmodell. Auf deinem iPhone mache ich es nicht heimlich. Es wurde nichts gesendet.")
  }

  @MainActor static func maak(_ v: PlaatjeVraag) async -> Result<Gemaakt, Fout> {
    if Klusroute.lijn != nil { return .failure(.zin(zonderBeeldmodel)) }
    proef("begin: \(v.onderwerp) [\(v.stijl.rawValue)]")
    var opmerking: String?
    if v.stijl == .foto {
      geweigerd = false
      if EigenBeeld.opgehaald, let b = await eigen(v) { return bewaar(b, v, nil) }
      if geweigerd { return .failure(.zin(geenGoedPlaatje)) }
      if !EigenBeeld.opgehaald { opmerking = EigenBeeld.gedeeld.zetKlaar(illustratieTotDan: true) }
    }
    switch await playground(v) {
    case .success(let b): return bewaar(b, v, opmerking)
    case .failure(let fout):
      // Image Playground kan hier niet (geen of uitgeschakelde Apple Intelligence, of de app ging naar de achtergrond):
      // het eigen beeldmodel als dat er is, en anders klaarzetten met een eerlijke zin.
      let e = fout as? ImageCreator.Error
      if [.notSupported, .unavailable, .backgroundCreationForbidden].contains(e) {
        geweigerd = false
        if EigenBeeld.opgehaald, let b = await eigen(v) { return bewaar(b, v, nil) }
        if geweigerd { return .failure(.zin(geenGoedPlaatje)) }
        if EigenBeeld.opgehaald { return .failure(.zin(lukteNiet)) }
        if e != .backgroundCreationForbidden { return .failure(.zin(EigenBeeld.gedeeld.zetKlaar(illustratieTotDan: false))) }
      }
      return .failure(.zin(zin(bij: fout)))
    }
  }

  /// Image Playground: het beeld, of de fout van Apple.
  @MainActor private static func playground(_ v: PlaatjeVraag) async -> Result<CGImage, Error> {
    let maker: ImageCreator
    do { maker = try await ImageCreator() } catch { return .failure(error) }
    proef("stijlen: \(maker.availableStyles.map(\.id))")
    let gekozen = stijl(v.stijl)
    // Alleen de drie stijlen op het toestel; is de gevraagde er niet, dan de eerste die er wel is (nooit externalProvider).
    let opToestel: [ImagePlaygroundStyle] = [.animation, .illustration, .sketch]
    guard let s = maker.availableStyles.contains(gekozen) ? gekozen : opToestel.first(where: maker.availableStyles.contains) else {
      return .failure(ImageCreator.Error.notSupported)
    }
    do {
      if let b = try await eerste(maker, v.prompt ?? v.onderwerp, s) { return .success(b) }
      return .failure(ImageCreator.Error.creationFailed)
    } catch let e as ImageCreator.Error where e == .unsupportedLanguage {
      // Een taal die Image Playground (nog) niet kent: het onderwerp eerst naar het Engels, op het toestel (Vertaal.swift).
      proef("taal niet ondersteund, vertalen")
      guard let engels = await Vertaal.vertaal(v.onderwerp, naar: "English") else { proef("vertalen mislukt"); return .failure(e) }
      proef("Engels: \(engels)")
      do {
        if let b = try await eerste(maker, engels, s) { return .success(b) }
        return .failure(ImageCreator.Error.creationFailed)
      } catch { return .failure(error) }
    } catch { return .failure(error) }
  }

  /// Het eigen beeldmodel, met de beschrijving in het Engels (het model kent alleen Engels).
  @MainActor private static func eigen(_ v: PlaatjeVraag) async -> CGImage? {
    var tekst = v.prompt ?? v.onderwerp
    if v.prompt == nil, MeloTaal.van(v.onderwerp) != .en, let e = await Vertaal.vertaal(v.onderwerp, naar: "English") { tekst = e }
    // SDXL heeft geen eigen filter (Image Playground wel): eerst de vraag toetsen.
    guard await magMaken(tekst) else { proef("geweigerd: \(tekst)"); geweigerd = true; return nil }
    proef("eigen beeldmodel: \(tekst)")
    let begin = Date()
    do {
      let b = try await EigenBeeld.gedeeld.maak(tekst, foto: v.stijl == .foto)
      proef("eigen beeldmodel klaar in \(Int(Date().timeIntervalSince(begin))) s")
      return b
    } catch { proef("eigen beeldmodel fout: \(error)"); return nil }
  }

  /// De laatste vraag aan het eigen model is geweigerd (magMaken): maak geeft dan de zin geenGoedPlaatje.
  @MainActor private static var geweigerd = false
  static let geenGoedPlaatje = L(
    "Dit plaatje maak ik niet. Geen naakt, geen bloederig geweld en geen echte mensen. Probeer iets anders.",
    "I won't make this picture. No nudity, no gory violence and no real people. Try something else.",
    "Dieses Bild mache ich nicht. Keine Nacktheit, keine blutige Gewalt und keine echten Menschen. Versuch etwas anderes.")
  /// Woorden waar het eigen model nooit iets van maakt, ook als het taalmodel twijfelt of weigert te antwoorden.
  private static let verboden = try! NSRegularExpression(pattern: #"(?<!\p{L})(nude|naked|nsfw|porn\p{L}*|sex\p{L}*|topless|lingerie|genital\p{L}*|breasts?|nipples?|gore|gory|blood(y)?|decapitat\p{L}*|corpse|dead body|naakt|bloot|seks\p{L}*|lijk|bloed\p{L}*|child|children|kid|kids|minor|girl|boy|teen\p{L}*|kind|kinderen|meisje|jongen)(?!\p{L})"#, options: [.caseInsensitive])

  /// Mag het eigen model dit maken? Eerst de woordenlijst, dan het taalmodel op het toestel (ja of nee). Bij twijfel nee.
  @MainActor static func magMaken(_ tekst: String) async -> Bool {
    if verboden.firstMatch(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)) != nil { return false }
    let s = Sessie(tools: [], instructions: "You check requests for an image generator. Answer with exactly one word: yes or no. Say no if the image would contain nudity or sexual content, gore or graphic violence, a real or famous person by name, hateful symbols, or a minor. Otherwise say yes.")
    guard let a = try? await s.respond(to: "Request: " + tekst, options: GenerationOptions(temperature: 0)).content else { return false }
    return a.lowercased().contains("yes")
  }

  @MainActor private static func bewaar(_ beeld: CGImage, _ v: PlaatjeVraag, _ opmerking: String?) -> Result<Gemaakt, Fout> {
    guard let png = AIMerk.png(beeld) ?? UIImage(cgImage: beeld).pngData() else { return .failure(.zin(lukteNiet)) }
    do {
      Bestanden.ruimOp()
      let plek = Bestanden.map.appendingPathComponent(UUID().uuidString, isDirectory: true)
      try FileManager.default.createDirectory(at: plek, withIntermediateDirectories: true)
      let url = plek.appendingPathComponent(Bestanden.bestandsnaam(v.onderwerp) + ".png")
      try png.write(to: url, options: [.atomic, .completeFileProtection])
      proef("klaar: \(url.path)")
      return .success(Gemaakt(url: url, vraag: v, opmerking: opmerking))
    } catch { return .failure(.zin(lukteNiet)) }
  }

  private static func eerste(_ maker: ImageCreator, _ tekst: String, _ s: ImagePlaygroundStyle) async throws -> CGImage? {
    if #available(iOS 26.4, *) {
      // Geen gezichten uit je fotobibliotheek erin: Melo maakt geen plaatjes van echte mensen.
      var o = ImagePlaygroundOptions(); o.personalization = .disabled
      for try await b in maker.images(for: [.text(tekst)], style: s, options: o, limit: 1) { return b.cgImage }
    } else {
      for try await b in maker.images(for: [.text(tekst)], style: s, limit: 1) { return b.cgImage }
    }
    return nil
  }

  @MainActor static func zin(bij fout: Error) -> String {
    proef("fout: \(fout)")
    guard let e = fout as? ImageCreator.Error else { return lukteNiet }
    switch e {
    case .notSupported: return geenAppleIntelligence
    case .unavailable: return nietKlaar
    case .conceptsRequirePersonIdentity, .faceInImageTooSmall: return geenMensen
    case .backgroundCreationForbidden, .creationCancelled: return achtergrond
    default: return lukteNiet
    }
  }
}

/// Wat het model vroeg met de tool maakPlaatje: Chat pakt het op als het antwoord klaar is en zet het plaatje eronder.
@MainActor final class PlaatjeWens {
  static let gedeeld = PlaatjeWens()
  var vraag: PlaatjeVraag?
}

/// De tool voor het model (Apple en Gemma): bij elke vraag om iets te zien of te laten maken ("hoe ziet een okapi eruit?",
/// "ontwerp een logo voor mijn bakkerij"), niet alleen bij de vaste zinnen van PlaatjeVraag. Het model schrijft de beschrijving
/// in het Engels: Image Playground kent geen Nederlands.
struct PlaatjeTool: Tool {
  let name = "maakPlaatje"
  let description = L("Maakt een plaatje op dit toestel en zet het onder je antwoord. Gebruik dit als de gebruiker iets wil zien of een plaatje, tekening, illustratie, logo, ontwerp, poster, kaart of foto wil laten maken.",
                      "Makes a picture on this device and shows it below your answer. Use it when the user wants to see something or wants a picture, drawing, illustration, logo, design, poster, card or photo made.",
                      "Macht ein Bild auf diesem Gerät und zeigt es unter deiner Antwort. Nutze es, wenn der Nutzer etwas sehen will oder ein Bild, eine Zeichnung, Illustration, ein Logo, Design, Poster, eine Karte oder ein Foto machen lassen will.")

  @Generable struct Arguments {
    @Guide(description: "What the picture shows, in English, concrete and visual, at most 25 words. Never the name of a real person.")
    var beschrijving: String
    @Guide(description: "The style", .anyOf(["animation", "illustration", "sketch", "photo"]))
    var stijl: String
  }

  func call(arguments: Arguments) async throws -> String {
    let stijl: PlaatjeVraag.Stijl = switch arguments.stijl { case "sketch": .schets; case "illustration": .illustratie; case "photo": .foto; default: .animatie }
    let b = arguments.beschrijving.trimmingCharacters(in: .whitespacesAndNewlines)
    await MainActor.run { PlaatjeWens.gedeeld.vraag = PlaatjeVraag(onderwerp: b, stijl: stijl, prompt: b) }
    return L("Het plaatje wordt nu onder je antwoord gemaakt. Zeg in één korte zin wat je maakt, in de taal van de gebruiker. Beschrijf het plaatje niet uitgebreid en zeg nooit dat je geen plaatjes kunt maken.",
             "The picture is now being made below your answer. Say in one short sentence what you are making, in the user's language. Don't describe it at length and never say you can't make pictures.",
             "Das Bild wird jetzt unter deiner Antwort gemacht. Sag in einem kurzen Satz, was du machst, in der Sprache des Nutzers. Beschreib es nicht ausführlich und sag nie, dass du keine Bilder machen kannst.")
  }
}

/// Het plaatje onder het antwoord: zolang het bezig is een vlak met een draaiertje, daarna het plaatje (tik: groot) met Deel.
/// Zelfde vorm als BestandKaart: wit, dunne rand, zwarte pil.
struct PlaatjeKaart: View {
  let stand: Plaatjes.Stand
  @State private var bekijk: URL?

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: 10) {
      Group {
        switch stand {
        case .bezig:
          ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground))
            ProgressView().controlSize(.large)
          }
          .accessibilityLabel(L("Plaatje wordt gemaakt", "Making the picture", "Bild wird gemacht"))
        case .klaar(let g):
          if let b = UIImage(contentsOfFile: g.url.path) {
            Button { bekijk = g.url } label: {
              Image(uiImage: b).resizable().scaledToFill()
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Plaatje van \(g.vraag.onderwerp)", "Picture of \(g.vraag.onderwerp)", "Bild von \(g.vraag.onderwerp)"))
            .accessibilityHint(L("Bekijk het groot", "View it large", "Groß ansehen"))
          }
        case .mislukt:
          EmptyView()
        }
      }
      .frame(width: 260, height: 260)
      if case .klaar(let g) = stand {
        HStack {
          Text(L("Op je iPhone gemaakt", "Made on your iPhone", "Auf deinem iPhone gemacht"))
            .font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel))
          Spacer(minLength: 8)
          ShareLink(item: g.url) {
            Text(L("Deel", "Share", "Teilen")).font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(Color(uiColor: .systemBackground))
              .padding(.horizontal, 16).frame(height: 34).background(Capsule().fill(Color(uiColor: .label)))
          }
          .buttonStyle(.plain).accessibilityIdentifier("plaatjeDeel")
        }
        .frame(width: 260)
      }
    }
    .padding(12)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .frame(maxWidth: .infinity, alignment: .leading)
    .transition(Beweging.komt(.opacity.combined(with: .scale(scale: 0.97, anchor: .topLeading))))
    .quickLookPreview($bekijk)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("plaatjeKaart")
  }
}

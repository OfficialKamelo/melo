// Melo zonder de app te openen (22 okt 2026, top 5 uit "Wat Melo nog mist", onderdeel 1; gratis). App Intents voor
// Opdrachten, Spotlight, Siri (waar dat kan) en de actieknop:
// - "Vraag Melo": een vraag, en het antwoord van de AI van Apple op deze iPhone, ook met de app dicht. Dezelfde regels als in
//   de chat (Gesprek): eerst het vangnet (113), de huisarts bij alarmsignalen, de nacontrole. Over jou alleen als de iPhone
//   niet op slot is: over-jou.txt is met .complete versleuteld en dan niet te lezen; Melo antwoordt dan gewoon zonder.
//   Sinds 2 dec via één ingang (App/MeloIngang.swift): dezelfde route, context en takenmotor als de chat. Sinds 31 okt een gesprek: onder elk antwoord Nog een vraag, Verder in Melo en
//   Klaar, en alles blijft staan in de map Actieknop. Meerdere opdrachten in één zin doet Melo allemaal (Ingang.delen).
// - "Wat staat er vandaag": de agenda van vandaag in een paar zinnen, met waar je tijd hebt. De samenvatting van het model
//   wordt nagekeken tegen de agenda (Taken.vat); klopt hij niet, dan schrijft de app hem zelf.
// - "Nieuwe vraag aan Melo" (Widget/NieuweVraag.swift): opent de app op een lege vraag; ook als bediening (VraagControl.swift).
// - Melo-taken (Plus): Doe mijn taken, Doe taak en Nieuwe taak staan in App/TakenIntents.swift.
// Launch 1.1: top5 en taken hadden elk een Vraag Melo, een Wat staat er vandaag en een AppShortcutsProvider. Een app mag
// er één hebben (hooguit 10 snelkoppelingen); dit is die ene, met alles erin. Vraag Melo en Wat staat er vandaag zijn gratis.
// De proef in werkmappen/melo-taken-proef liet zien dat het model antwoordt met de app dicht (docs/melo-ios/TAKEN.md).
// Teksten van de intents zelf: Localizable.strings en AppShortcuts.strings in App/<taal>.lproj.
import AlarmKit
import AppIntents
import EventKit
import FoundationModels
import SwiftUI
import UIKit

/// De beschrijving van VraagMeloIntent (titel, vraag, Face ID) staat in Widget/VraagMeloIntent.swift: ook de bediening
/// VraagControl start hem. Hier wat hij doet.
extension VraagMeloIntent {
  /// Het venster (31 okt). Eerst een gesprek met de knoppen van iOS (Nog een vraag, Verder in Melo, Klaar); de maker vond die
  /// knoppen niet mooi ("ook vind ik die dingen niet zo mooi die knoppen layout") en een recept moest een foto krijgen ("hier
  /// moet natuurlijk gwn een foto komen van het gerecht, en als je het gehele recept wil dan gwn in de melo chat"). Nu een
  /// eigen kaart (AntwoordKaart): bij een recept of plek de foto, een korte tekst, een vinkje als Melo iets deed, en één knop
  /// naar Melo (VerderInMeloIntent), waar je verder vraagt en de hele recepten staan. Alles komt als gesprek in de map
  /// Actieknop (Bewaard.bewaarUitActieknop), met de kaarten erbij.
  @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> & ShowsSnippetView {
    let uitOpdrachten = !(vraag ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    // De vraag om een vraag in de taal van Melo (L), niet via requestValueDialog: die bleef in de simulator Engels.
    let v = uitOpdrachten ? vraag ?? "" : try await $vraag.requestValue(IntentDialog(stringLiteral: Ingang.leeg)) ?? ""
    let t = v.trimmingCharacters(in: .whitespacesAndNewlines)
    let id = UUID()
    // Een plaatje (App/PlaatjeOveral.swift, 6 nov): Image Playground werkt alleen met Melo vooraan. Melo komt even naar voren,
    // de chat maakt het (daar blijft het ook staan) en het venster toont het.
    if let pv = Ingang.plaatjeVraag(t) {
      if UIApplication.shared.applicationState != .active {
        try? await continueInForeground(IntentDialog(stringLiteral: PlaatjeOpener.naarVoren), alwaysConfirm: false)
      }
      guard await PlaatjeOpener.wachtTotVoren() else {
        return .result(value: PlaatjeOpener.nietVoren, view: AntwoordKaart(tekst: PlaatjeOpener.nietVoren, knop: "", verder: nil))
      }
      switch await PlaatjeOpener.gedeeld.maak(pv, tekst: t) {
      case .success(let g):
        return .result(value: Plaatjes.klaarZin(pv), view: AntwoordKaart(tekst: Plaatjes.klaarZin(pv), foto: UIImage(contentsOfFile: g.url.path), knop: "", verder: nil))
      case .failure(.zin(let z)):
        return .result(value: z, view: AntwoordKaart(tekst: z, knop: "", verder: nil))
      }
    }
    // Wekker, agenda of herinneringen nog nooit gevraagd: op de achtergrond kan iOS dat niet vragen. Dan komt Melo even naar
    // voren, vraagt iOS het één keer, en gebeurt het meteen (31 okt: "werkt nogsteeds niet vanuit de actieknop").
    if Ingang.toestemmingNodig(t), UIApplication.shared.applicationState == .background {
      try? await continueInForeground(IntentDialog(stringLiteral: Ingang.eersteKeer), alwaysConfirm: false)
    }
    // Het Dynamic Island (3 dec, Widget/VraagEiland.swift; "dat ie via de UI island van apple reageert zoals claude"):
    // terwijl Melo werkt de echte stappen (MeloStappen), daarna kort "Klaar" met de eerste regel; een tik opent het gesprek.
    // Mag iOS geen Live Activity tonen, dan gaat de vraag gewoon door zonder eiland.
    let eiland = VraagEiland(lijn: VraagActiviteitLijn())
    if !t.isEmpty {
      await eiland.begin(vraag: t, adres: Ingang.verderAdres(gesprek: id, vraag: t, recept: false)?.absoluteString)
      VraagEilandHaak.volg(eiland)
    }
    Ingang.gedaanIets = false
    // Verzetten of afzeggen van wat er al staat, versturen, wissen en betalen vragen ja: iOS toont de vraag in het venster of
    // zegt hem hardop; Annuleer gooit een fout, dat is een nee. Agenda en herinneringen gaan meteen erin, met Terugdraaien op
    // de kaart (11 nov: "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt"; 2 dec: BuitenDeApp.regel).
    Ingang.bevestig = { zin in
      do { try await requestConfirmation(actionName: .continue, dialog: IntentDialog(stringLiteral: zin)); return true } catch { return false }
    }
    defer { Ingang.bevestig = nil }
    // Eén ingang voor alles buiten de app (2 dec, App/MeloIngang.swift): dezelfde route, context en takenmotor als de chat.
    // Wat je hier zegt of typt zijn jouw woorden (BuitenDeApp.invoer); van 29 nov tot 2 dec vroeg Siri ook bij een afspraak om
    // je ja (Intentpoort). Duurt het langer dan Siri wacht (BuitenDeApp.siriWacht), dan de eerlijke zin en later een melding.
    let bron: BuitenDeApp.Bron = uitOpdrachten ? .opdrachten : .actieknop
    let doos = MeloIngang.Doos()
    let wakker = MeloIngang.houdWakker()
    let klus = Task { @MainActor () -> Bool in
      let (k, gezet) = await MeloIngang.kaart(t, bron: bron)
      doos.kaart = k
      doos.terug = Meteen.bewaar(gezet)
      doos.gedaan = Ingang.gedaanIets || Ingang.gelukt(k.ruw)
      if Ingang.blijft(k.ruw) {
        Bewaard.gedeeld.bewaarUitActieknop(id: id, rondes: [.init(vraag: t, antwoord: k.ruw, recepten: k.recepten, plekken: k.plekken, reizen: k.reizen, open: k.open, ritten: k.ritten)],
                                           open: UIApplication.shared.isProtectedDataAvailable)
      }
      // Het antwoord eindigt ook in het eiland, ook als Siri al "Ik werk eraan" kreeg.
      VraagEilandHaak.laat(eiland)
      await eiland.klaar(antwoord: k.kort ?? k.ruw, gedaan: doos.gedaan)
      return true
    }
    guard await BuitenDeApp.wacht(klus, seconden: BuitenDeApp.siriWacht) != nil, let k = doos.kaart else {
      Task { @MainActor in
        _ = await klus.value
        if let k = doos.kaart { await MeloIngang.meld(k.kort ?? k.ruw, gesprek: id, terug: doos.terug) }
        wakker.klaar()
      }
      let z = await MeloIngang.werktEraan()
      return .result(value: z, view: AntwoordKaart(tekst: z, knop: "", verder: nil))
    }
    wakker.klaar()
    let terug = doos.terug
    let tekst = BuitenDeApp.kort(k.kort ?? k.ruw)
    // Een link, geen Button(intent:): een intent opende Melo achter het venster en het venster bleef staan (5 nov:
    // "dan blijft het zo hangen.. ookal zit ik in melo"). Een link sluit het venster en opent Melo; bij een recept meteen
    // het hele recept (ReceptBlad), ook als er niets bewaard kon worden.
    if let r = k.recepten.first { Ingang.bewaarRecept(r, id: id) }
    let verder = Ingang.blijft(k.ruw) || !k.recepten.isEmpty ? Ingang.verderAdres(gesprek: id, vraag: t, recept: !k.recepten.isEmpty) : nil
    return .result(value: BuitenDeApp.kort(k.ruw),
                   view: AntwoordKaart(tekst: tekst, kop: k.kop, onder: k.onder, foto: k.foto, gedaan: doos.gedaan, links: k.knoppen,
                                       knop: k.recepten.isEmpty ? (k.plekken.isEmpty ? Ingang.verderKnop : Ingang.plekKnop) : Ingang.receptKnop,
                                       verder: uitOpdrachten ? nil : verder, terug: terug))
  }
}

/// "Verder in Melo" op de kaart van Vraag Melo: opent Melo op dit gesprek (map Actieknop), met het veld klaar om verder te
/// vragen. Op slot was er niets bewaard: dan stelt de chat de vraag opnieuw.
struct VerderInMeloIntent: AppIntent {
  static let title: LocalizedStringResource = "Continue in Melo"
  static let description = IntentDescription("Opens this chat in Melo, so you can ask more.")
  static let supportedModes: IntentModes = .foreground(.immediate)
  /// Alleen de knop start hem; niet los in Opdrachten of Spotlight.
  static let isDiscoverable = false

  @Parameter(title: "Chat") var gesprek: String
  @Parameter(title: "Question") var vraag: String

  init() {}
  init(gesprek: UUID, vraag: String) { self.gesprek = gesprek.uuidString; self.vraag = vraag }

  @MainActor func perform() async throws -> some IntentResult {
    guard let id = UUID(uuidString: gesprek) else { return .result() }
    Bewaard.gedeeld.laad()
    let er = Bewaard.gedeeld.lijst.contains { $0.id == id }
    VraagOpener.gedeeld.vervolg = er ? nil : vraag
    VraagOpener.gedeeld.gesprek = id
    return .result()
  }
}

/// "Terugdraaien" op de kaart van Vraag Melo (11 nov): haalt weg wat Melo net meteen in Agenda of Herinneringen zette. Draait
/// in de app zonder hem te openen; een melding zegt hoe het afliep, want de kaart zelf verandert niet.
struct TerugdraaienIntent: AppIntent {
  static let title: LocalizedStringResource = "Undo in Melo"
  /// Niet op een vergrendelde iPhone (security-audit 17 nov): Siri op het toegangsscherm kon anders je agenda voorlezen of
  /// er iets in zetten voor wie je iPhone vasthoudt. Face ID of je code eerst; met de iPhone open merk je daar niets van.
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let description = IntentDescription("Removes what Melo just added to Calendar or Reminders.")
  static let supportedModes: IntentModes = .background
  /// Alleen de knop start hem. "Terug" als vraag aan Melo doet hetzelfde voor het laatste (Ingang.antwoord).
  static let isDiscoverable = false

  @Parameter(title: "Undo") var terug: String

  init() {}
  init(terug: String) { self.terug = terug }

  @MainActor func perform() async throws -> some IntentResult {
    let zin = Meteen.teruggedraaid(await Meteen.draaiTerug(terug, toestemming: Poort.naTik(Meteen.terugHandeling(terug))))
    await Meteen.meld(zin)
    return .result()
  }
}

/// De kaart in het venster van Vraag Melo: foto (recept of plek), kop en regel eronder, de tekst, en één knop naar Melo.
/// iOS zet er zelf Gereed onder.
struct AntwoordKaart: View {
  let tekst: String
  var kop: String? = nil
  var onder: String? = nil
  var foto: UIImage? = nil
  var gedaan = false
  /// De knoppen van de kaart in de chat (Reserveer, Tickets, Site), als link (8 nov, punt 8).
  var links: [(String, URL)] = []
  let knop: String
  let verder: URL?
  /// Wat Melo net meteen zette (Meteen.bewaar): dan staat er Terugdraaien onder.
  var terug: String? = nil
  private let blauw = Color(hex: 0x1A8CFF)

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let foto {
        Image(uiImage: foto).resizable().scaledToFill()
          .frame(maxWidth: .infinity).frame(height: 170)
          .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
      }
      if let kop {
        VStack(alignment: .leading, spacing: 3) {
          Text(verbatim: kop).font(.system(size: 19, weight: .semibold)).lineLimit(2)
          if let onder { Text(verbatim: onder).font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(1) }
        }
      }
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        if gedaan { Image(systemName: "checkmark.circle.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(.green) }
        Text(verbatim: tekst).font(.system(size: kop == nil ? 17 : 15)).foregroundStyle(kop == nil ? .primary : .secondary)
          .lineLimit(kop == nil ? 9 : 3).fixedSize(horizontal: false, vertical: true)
      }
      if !links.isEmpty {
        HStack(spacing: 8) {
          ForEach(Array(links.enumerated()), id: \.offset) { _, l in
            Link(destination: l.1) {
              Text(verbatim: l.0).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 9).background(Color.primary, in: Capsule())
            }
            .accessibilityLabel(l.0)
          }
        }
      }
      if let verder {
        Link(destination: verder) {
          HStack(spacing: 6) {
            Text(verbatim: knop).font(.system(size: 15, weight: .semibold))
            Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold))
          }
          .foregroundStyle(blauw)
          .padding(.horizontal, 14).padding(.vertical, 9)
          .background(blauw.opacity(0.12), in: Capsule())
        }
      }
      if let terug {
        Button(intent: TerugdraaienIntent(terug: terug)) {
          HStack(spacing: 6) {
            Image(systemName: "arrow.uturn.backward").font(.system(size: 13, weight: .bold))
            Text(verbatim: Meteen.terugKnop).font(.system(size: 15, weight: .semibold))
          }
          .foregroundStyle(.primary)
          .padding(.horizontal, 14).padding(.vertical, 9)
          .frame(minHeight: 44)
          .background(Color.primary.opacity(0.08), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("antwoordTerug")
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct WatStaatErVandaagIntent: AppIntent {
  static let title: LocalizedStringResource = "What's on today"
  /// Niet op een vergrendelde iPhone (security-audit 17 nov): Siri op het toegangsscherm kon anders je agenda voorlezen of
  /// er iets in zetten voor wie je iPhone vasthoudt. Face ID of je code eerst; met de iPhone open merk je daar niets van.
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let description = IntentDescription("Melo tells you what's in your calendar today and when you have time. Your calendar stays on the device.")
  static let supportedModes: IntentModes = .background

  @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
    // Dezelfde route als de chat (2 dec): met Melo Cloud of je eigen AI vat de kluis je dag samen, ook zonder Apple Intelligence.
    await MeloIngang.bereid()
    let a = BuitenDeApp.kort(await Ingang.vandaag())
    return .result(value: a, dialog: IntentDialog(stringLiteral: a))
  }
}

/// De zinnen voor Siri en Spotlight. Engels hier; Nederlands en Duits in App/nl.lproj en App/de.lproj (AppShortcuts.strings).
/// De enige AppShortcutsProvider van de app: gratis (vragen, vandaag, nieuwe vraag) en Plus (taken, TakenIntents.swift).
struct MeloSnelkoppelingen: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: VraagMeloIntent(), phrases: ["Ask \(.applicationName)", "Ask \(.applicationName) something", "Ask \(.applicationName) a question"],
                shortTitle: "Ask Melo", systemImageName: "bubble.left.fill")
    AppShortcut(intent: WatStaatErVandaagIntent(), phrases: ["What's on today in \(.applicationName)", "\(.applicationName), what's on today", "My day in \(.applicationName)"],
                shortTitle: "What's on today", systemImageName: "calendar")
    // Plaatjes (App/PlaatjeOveral.swift, 6 nov): Melo komt even naar voren, want Image Playground werkt alleen vooraan.
    AppShortcut(intent: MaakPlaatjeIntent(), phrases: ["Make a picture with \(.applicationName)", "Draw something with \(.applicationName)"],
                shortTitle: "Make a picture", systemImageName: "photo.on.rectangle.angled")
    AppShortcut(intent: NieuweVraagIntent(), phrases: ["New question in \(.applicationName)", "Open \(.applicationName) chat"],
                shortTitle: "New question", systemImageName: "square.and.pencil")
    // Melo-taken (TakenIntents.swift), gratis.
    AppShortcut(intent: DoeTakenIntent(), phrases: ["Do my \(.applicationName) tasks"], shortTitle: "Do my tasks", systemImageName: "checklist")
    AppShortcut(intent: NieuweTaakIntent(), phrases: ["New \(.applicationName) task", "Give \(.applicationName) a task"], shortTitle: "New task", systemImageName: "plus.circle")
  }
}

/// Wat de intents doen, los van AppIntents (getoetst in toets-app.sh intenties).
@MainActor enum Ingang {
  /// Kan "Vraag Melo" (Siri, Actieknop) antwoorden? Met Melo Cloud of je eigen AI altijd; anders alleen met Apple Intelligence.
  static func kanAntwoorden(appleKlaar: Bool, kluis: Bool = AltijdKluis.aan) -> Bool { kluis || appleKlaar }
  /// Zonder Apple Intelligence: op een iPhone die het kan (uit of nog aan het ophalen) zeggen waar je het aanzet (31 okt,
  /// iPhone 15 Pro met de Actieknop: "Melo's keyboard still warns you" zei hem niets). Op een oudere iPhone: dat het niet kan.
  static var zonderAI: String {
    switch AIStand.nu {
    case .uit: L("Zet eerst Apple Intelligence aan: Instellingen › Apple Intelligence en Siri. Daarna beantwoordt Melo je vraag hier.",
                 "Turn on Apple Intelligence first: Settings › Apple Intelligence & Siri. Then Melo answers you right here.",
                 "Schalte zuerst Apple Intelligence ein: Einstellungen › Apple Intelligence & Siri. Dann antwortet Melo dir hier.")
    case .laden: L("Je iPhone haalt Apple Intelligence nog op. Probeer het zo nog eens.", "Your iPhone is still downloading Apple Intelligence. Try again soon.",
                   "Dein iPhone lädt Apple Intelligence noch. Versuch es gleich noch einmal.")
    default: L("Dit snelle venster heeft Apple Intelligence nodig, en die heeft deze iPhone niet. Open Melo: daar antwoordt Melo wel.",
               "This quick window needs Apple Intelligence, which this iPhone doesn't have. Open Melo: it answers you there.",
               "Dieses schnelle Fenster braucht Apple Intelligence, das dieses iPhone nicht hat. Öffne Melo: Dort antwortet Melo dir.")
    }
  }
  static var leeg: String { L("Wat wil je Melo vragen?", "What do you want to ask Melo?", "Was möchtest du Melo fragen?") }

  typealias Ronde = ActieknopRonde

  /// "Verder in Melo": het gesprek in de app openen. Op slot was er niets bewaard; nu (ontgrendeld) wel. Met bewaren uit
  /// gaan de regels zelf mee.
  /// `vervolg`: de volgende vraag, die de chat meteen stelt (Nog een vraag).
  static func openInMelo(id: UUID, rondes: [Ronde], vervolg: String? = nil) {
    if !Bewaard.gedeeld.bewaarUitActieknop(id: id, rondes: rondes, open: true) {
      VraagOpener.gedeeld.los = rondes.flatMap { [(true, $0.vraag), (false, $0.antwoord)] }
    }
    VraagOpener.gedeeld.vervolg = vervolg
    VraagOpener.gedeeld.gesprek = id
  }

  static let verderKnop = L("Verder in Melo", "Continue in Melo", "Weiter in Melo")

  /// melo://verder?gesprek=…&vraag=…[&recept=1]: de knop op de kaart van Vraag Melo (App.swift, onOpenURL).
  static func verderAdres(gesprek: UUID, vraag: String, recept: Bool) -> URL? {
    var c = URLComponents(); c.scheme = "melo"; c.host = "verder"
    c.queryItems = [.init(name: "gesprek", value: gesprek.uuidString), .init(name: "vraag", value: String(vraag.prefix(500)))]
      + (recept ? [.init(name: "recept", value: "1")] : [])
    return c.url
  }

  /// Het eerste recept van de kaart, los van Bewaard: met bewaren uit of op slot staat het gesprek niet in de lijst, en dan
  /// moet "Hele recept in Melo" toch het recept tonen. Eén tegelijk; het volgende overschrijft het.
  static func bewaarRecept(_ r: Recept, id: UUID) {
    guard let d = try? JSONEncoder().encode(r) else { return }
    UserDefaults.standard.set(d, forKey: "actieknop.recept"); UserDefaults.standard.set(id.uuidString, forKey: "actieknop.recept.id")
  }
  static func recept(voor id: UUID) -> Recept? {
    guard UserDefaults.standard.string(forKey: "actieknop.recept.id") == id.uuidString, let d = UserDefaults.standard.data(forKey: "actieknop.recept") else { return nil }
    return try? JSONDecoder().decode(Recept.self, from: d)
  }
  static let receptKnop = L("Hele recept in Melo", "Full recipe in Melo", "Ganzes Rezept in Melo")
  static let plekKnop = L("Meer in Melo", "More in Melo", "Mehr in Melo")

  /// Wat de kaart in het venster toont. `ruw`: het antwoord zoals het in het gesprek komt; `kort`: wat in het venster past.
  struct Kaart { var ruw: String; var kort: String? = nil; var kop: String? = nil; var onder: String? = nil; var foto: UIImage? = nil
                 var recepten: [Recept] = []; var plekken: [Plek] = []
                 /// Dezelfde kaarten als in de chat (8 nov, punt 8): reizen, openingstijden, treinen; en de knoppen ervan als links.
                 var reizen: [ReisKaartGegevens] = []; var open: [OpenPlek] = []; var ritten: [NS.Reis] = []
                 var knoppen: [(String, URL)] = [] }

  /// Reizen, openingstijden en treinen zoals in de chat (Chat.stuur): eerst ging dit via Siri en de actieknop naar het model.
  static func chatKaart(voor t: String) async -> Kaart? {
    guard !MeloRegels.zorgNodig(t) else { return nil }
    if ConnectorDienst.ns.aan, Reizen.herken(t) == nil, case .reis(let a, let b, let u, let m, let morgen, let dagen)? = NS.herken(t) {
      do {
        let r = try await NS.ritten(van: a, naar: b, om: NS.moment(uur: u, minuut: m, morgen: morgen, nu: Date(), dagen: dagen), plek: TreinKaart.plek)
        guard let eerste = r.ritten.first else { return Kaart(ruw: L("NS vond geen treinen rond die tijd.", "NS found no trains around that time.", "NS hat um diese Zeit keine Züge gefunden.")) }
        let regels = r.ritten.prefix(3).map { NS.uur($0.van) + " → " + NS.uur($0.aan) + ($0.vertraging > 0 ? " +\($0.vertraging)" : "") + ($0.vervalt ? " ✕" : "") + " · " + L("spoor", "platform", "Gleis") + " " + $0.spoor }
        return Kaart(ruw: ([r.noot] + r.ritten.map(NS.regel)).filter { !$0.isEmpty }.joined(separator: "\n"), kort: regels.joined(separator: "\n"),
                     kop: eerste.vanStation + " → " + eerste.naarStation, onder: r.noot.isEmpty ? nil : r.noot, ritten: r.ritten)
      } catch { return Kaart(ruw: Connectors.foutZin(.ns, fout: error)) }
    }
    // Dezelfde tafelroute als de chat (17 nov): hetzelfde voorstel. Bevestigen gebeurt in Melo, op de kaart.
    if let tafel = TafelRoute.vraag(voor: t), let p = await TafelRoute.plan(tafel) {
      return Kaart(ruw: p.tekst, kort: p.tekst)
    }
    if let r = Reizen.herken(t) {
      let k = Reizen.kaarten(r)
      return Kaart(ruw: Reizen.zin(r), kort: k.prefix(3).map { $0.titel + ": " + $0.regel }.joined(separator: "\n"),
                   reizen: k, knoppen: Array(k.compactMap { x in x.url.map { (x.knop, $0) } }.prefix(2)))
    }
#if MELO_ZOEKEN
    if Zoeken.aan, let term = Openingstijden.vraag(t) {
      let p = await OpeningstijdenZoek.zoek(term, buurt: Openingstijden.inDeBuurt(t))
      if let eerste = p.first {
        return Kaart(ruw: Openingstijden.zin(p, term: term), kort: Openingstijden.zin(p, term: term), kop: eerste.naam, onder: eerste.adres,
                     open: p, knoppen: Array([eerste.site.map { (L("Site", "Website", "Website"), $0) }].compactMap { $0 }))
      }
    }
#endif
    return nil
  }

  /// Recepten en plekken: het eerste als kaart met foto, de rest in Melo. Anders het gewone antwoord.
  static func kaart(voor t: String) async -> Kaart {
    if let k = await chatKaart(voor: t) { return k }
    guard metKaarten(t) else { return Kaart(ruw: await antwoord(op: t)) }
    if Recepten.isVraag(t) {
      var w = Recepten.wens(t)
      // Allergieën uit Over jou en uit deze vraag (klanttest 1 nov), ook via de actieknop.
      let bekend = await MainActor.run { () -> [String] in
        let p = Geheugen.gedeeld.profiel
        if p.leert { for k in Allergie.herken(t).allergie { Geheugen.gedeeld.onthoud(Allergie.feit(k, wie: Allergie.wie(t)), bron: .gesprek) } }
        return Allergie.bekend(in: p.feiten.map(\.tekst) + [p.overJou])
      }
      for k in bekend where !w.vermijd.contains(k) { w.vermijd.append(k) }
      let (u, _, _) = await Recepten.zoek(w)
      // Eén gerecht zonder recept: het gewone antwoord (Chat.recepten doet hetzelfde).
      if w.gerecht, case .geenPassend = u { return Kaart(ruw: await antwoord(op: t)) }
      switch u {
      case .gevonden(var r), .bijna(var r):
        guard let eerste = r.first else { break }
        if w.gerecht { r = [eerste] }
        var onder = [ReceptKaart.regel(eerste)]
        if let l = eerste.label { onder.insert(LabelPil.tekst(l), at: 0) }
        let rest = r.count - 1
        // Bij één gerecht alleen de foto en de naam in het venster; het recept en de boodschappen staan in Melo.
        let kort = w.gerecht ? L("Recept en boodschappen in Melo.", "Recipe and shopping list in Melo.", "Rezept und Einkaufsliste in Melo.")
          : rest > 0 ? L("Nog \(rest) \(rest == 1 ? "recept" : "recepten") in Melo.", "\(rest) more in Melo.", "Noch \(rest) in Melo.") : nil
        return Kaart(ruw: Recepten.antwoord(u, w), kort: kort,
                     kop: eerste.naam, onder: onder.filter { !$0.isEmpty }.joined(separator: " · "),
                     foto: await foto(eerste.beeld.flatMap(URL.init(string:))), recepten: r)
      default: break
      }
      return Kaart(ruw: Recepten.zin(u, w))
    }
    let (u, term) = await Plekken.zoek(t)
    if case .gevonden(let p) = u, let eerste = p.first {
      let rest = p.count - 1
      return Kaart(ruw: Plekken.zin(u, term: term),
                   kort: rest > 0 ? L("Nog \(rest) in Melo, met de kaart.", "\(rest) more in Melo, with the map.", "Noch \(rest) in Melo, mit Karte.")
                                  : L("Openingstijden en route in Melo.", "Opening hours and directions in Melo.", "Öffnungszeiten und Route in Melo."),
                   kop: eerste.naam, onder: [eerste.soort, eerste.adres].compactMap { $0 }.joined(separator: " · "),
                   foto: await Plekken.plaatje(eerste), plekken: p)
    }
    if Plekken.naam(t) != nil { return Kaart(ruw: await antwoord(op: t)) }
    return Kaart(ruw: Plekken.zin(u, term: term))
  }

  /// Een foto van het web (recept), klein gehouden; nil na 5 seconden of bij een fout.
  static func foto(_ u: URL?) async -> UIImage? {
    guard let u else { return nil }
    var r = URLRequest(url: u); r.timeoutInterval = 5
    guard let (d, _) = try? await URLSession.shared.data(for: r), let b = UIImage(data: d) else { return nil }
    return b.preparingThumbnail(of: CGSize(width: 600, height: 600 * b.size.height / max(b.size.width, 1))) ?? b
  }

  /// Een vraag om recepten of een plek (Recepten.swift, Plekken.swift): die hoort bij kaarten met foto's, dus in de app.
  static func metKaarten(_ t: String) -> Bool {
    Zoeken.aan && !MeloRegels.zorgNodig(t) && (Recepten.isVraag(t) || Plekken.isVraag(t))
  }

  /// Zonder venster (Opdrachten): recepten en plekken als tekst. Nil: geen recept- of plekvraag, of Kaarten vond de naam niet.
  static func kaartenAlsTekst(_ t: String) async -> String? {
    guard metKaarten(t) else { return nil }
    if Recepten.isVraag(t) {
      var w = Recepten.wens(t)
      // Allergieën uit Over jou en uit deze vraag (klanttest 1 nov), ook via de actieknop.
      let bekend = await MainActor.run { () -> [String] in
        let p = Geheugen.gedeeld.profiel
        if p.leert { for k in Allergie.herken(t).allergie { Geheugen.gedeeld.onthoud(Allergie.feit(k, wie: Allergie.wie(t)), bron: .gesprek) } }
        return Allergie.bekend(in: p.feiten.map(\.tekst) + [p.overJou])
      }
      for k in bekend where !w.vermijd.contains(k) { w.vermijd.append(k) }
      let (u, _, _) = await Recepten.zoek(w)
      if w.gerecht, case .geenPassend = u { return nil }
      if w.gerecht { return Recepten.antwoord(u, w) }
      switch u {
      case .gevonden(let r), .bijna(let r):
        // Om één recept gevraagd: het eerste dat helemaal is (ingrediënten en stappen), in zijn geheel (5 nov).
        // In de taal van Melo (testerfeedback 17 nov: Engelse koppen boven een Nederlands recept); een recept in een andere
        // taal wordt eerst vertaald.
        if Recepten.eenRecept.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil,
           let p = r.first(where: { Recepten.heel($0) != nil }) {
          let q = Recepten.inTaal(p) ? p : await Recepten.inJouwTaal(p)
          if let heel = Recepten.heel(q, voor: Recepten.personen(t)) { return heel }
        }
        return Recepten.zin(u, w).components(separatedBy: ". ").first! + ":\n" + r.map { "• \($0.naam) (\(ReceptKaart.regel($0)))\n  \($0.adres)" }.joined(separator: "\n")
      default: return Recepten.zin(u, w)
      }
    }
    let (u, term) = await Plekken.zoek(t)
    if case .gevonden(let p) = u {
      return p.count == 1 ? Plekken.zin(u, term: term)
        : p.map { "• " + [$0.naam, $0.adres].compactMap { $0 }.joined(separator: ", ") }.joined(separator: "\n")
    }
    return Plekken.naam(t) != nil ? nil : Plekken.zin(u, term: term)
  }

  /// Melo deed bij deze vraag echt iets (wekker, agenda, herinnering, lijst, muziek, foto's): het venster krijgt een vinkje.
  /// VraagMeloIntent zet hem terug voor elke vraag (31 okt: "ook met de andere dingen").
  static var gedaanIets = false
  /// Het antwoord meldt dat iets gedaan is (wekker gezet of weg, iets in Agenda of Herinneringen).
  static let gedaan = try! NSRegularExpression(pattern: #"(?m)^(je wekker staat|je wekker van .* is weg|\d+ wekkers zijn weg|staat in (agenda|herinneringen)|your alarm is (set|off)|\d+ alarms are off|added to (calendar|reminders)|dein wecker (ist auf|für .* ist weg)|\d+ wecker sind weg|im kalender:|in erinnerungen)"#, options: [.caseInsensitive])
  static func gelukt(_ a: String) -> Bool { gedaan.firstMatch(in: a, range: NSRange(a.startIndex..., in: a)) != nil }

  /// Een antwoord dat als gesprek blijft staan: niet de vraag om een vraag, en niet de melding over Apple Intelligence.
  static func blijft(_ antwoord: String) -> Bool { antwoord != leeg && antwoord != zonderAI }

  /// Het antwoord op één vraag, met dezelfde regels als de chat. `overJou`: de iPhone is niet op slot (dan mag Over jou meelezen).
  /// Sinds 31 okt dezelfde route als de chat ("dat je eig alles wat melo kan ook in de vraag chat kan"; "zet om 10:00
  /// mijn wekker" werd een som, en de agenda deed niets): wekker, kaarten (afspraak, herinnering, lijst, som), koppelingen
  /// (muziek, foto's), dan de AI met plannen, zoeken en rekenen. Hier is geen kaart om op te tikken: wat je zelf vraagt
  /// gebeurt meteen, en het antwoord zegt wat er gebeurde. Verkeerd? "Verder in Melo" opent het gesprek.
  /// Afspraken en herinneringen gaan hier meteen erin, met Terugdraaien op de kaart (Meteen, 11 nov). "Terug" als hele vraag
  /// draait het laatste terug.
  static let nietsTerug = L("Er is niets om terug te draaien.", "There’s nothing to undo.", "Es gibt nichts rückgängig zu machen.")
  /// Verzetten of afzeggen van een afspraak die er al stond: eerst ja, via het venster van Vraag Melo (VraagMeloIntent zet
  /// dit). Nil (geen venster om ja te zeggen): niets doen.
  static var bevestig: (@MainActor (String) async -> Bool)?
  static func vraagJa(_ wat: String) async -> Bool {
#if DEBUG
    if Proef.args.contains("-snelJa") { print("[Proef] bevestig gevraagd: \(wat) → ja"); return true }
    if Proef.args.contains("-snelNee") { print("[Proef] bevestig gevraagd: \(wat) → nee"); return false }
#endif
    guard let bevestig else { return false }
    return await bevestig(wat + "?")
  }
  /// Een zekere kaart meteen erin, met "Je hebt dan al …" bij een botsing: Siri, de actieknop en de Watch (WatchBrug).
  static func zetMeteen(_ v: Vorm) async -> String {
    var bots: [String] = []
    if v.soort == .afspraak, v.herhaling == nil, let b = v.begin {
      let m = v.minuten
      if let blok = await Task.detached(operation: { Vormen.botsing(b, minuten: m, met: Vormen.bezet(b, minuten: m)) }).value { bots = [Vormen.botsingTekst(blok)] }
    }
    do { let z = try await Vormen.zetErin(v); if v.soort != .som { gedaanIets = true }; return metBotsing(z, bots) }
    catch Plannen.Fout.geenToegang { return Vormen.geenToegang }
    catch { return Vormen.nietGezet(v, error) }
  }
  /// "Je hebt dan al Padel, 22:00–23:00." onder het antwoord, als een nieuwe afspraak botst met wat er al staat.
  static func metBotsing(_ antwoord: String, _ regels: [String]) -> String {
    regels.isEmpty ? antwoord : antwoord + "\n" + regels.map { $0 + "." }.joined(separator: "\n")
  }

  static func antwoord(op vraag: String, overJou: Bool = UIApplication.shared.isProtectedDataAvailable, eerder: String? = nil) async -> String {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return leeg }
    if Meteen.wilTerug(t) {
      guard let id = Meteen.laatste() else { return nietsTerug }
      if Intentpoort.moetVragen, !(await vraagJa(Intentpoort.vraag(L("het laatste terugdraaien", "undo the last thing", "das Letzte rückgängig machen")))) { return Intentpoort.nietGedaan }
      return Meteen.teruggedraaid(await Meteen.draaiTerug(id, toestemming: Poort.naTik(Meteen.terugHandeling(id))))
    }
    // Meerdere opdrachten in één zin ("zet om 7:00 mijn wekker en zet morgen om 10:00 tandarts in mijn agenda"): elk apart.
    if !MeloRegels.zorgNodig(t), let d = Opdrachten.delen(t) {
      var uit: [String] = []
      for deel in d { uit.append(await antwoord(op: deel, overJou: overJou)) }
      return uit.joined(separator: "\n")
    }
    // In de taal van de vraag, zoals in de chat (Chat.stuur, MeloTaal.vraag).
    if MeloTaal.vraag == nil, let taal = MeloTaal.van(t), taal != MeloTaal.toestel {
      return await MeloTaal.$vraag.withValue(taal) { await antwoord(op: vraag, overJou: overJou) }
    }
    // Het vangnet hangt niet van de AI af, ook niet hier (en niet als Apple Intelligence uit staat).
    if MeloRegels.zorgNodig(t) { return MeloRegels.zorg }
    // Een plaatje kan hier niet (geen app vooraan, geen venster): VraagMeloIntent vangt het eerder op; hier de eerlijke zin.
    if plaatjeVraag(t) != nil { return plaatjeInApp }
    // De takenmotor, onder dezelfde voorwaarden als in de chat (MeloIngang.motor, 2 dec); elke actie langs de Doe het-kaart,
    // die buiten de app via Goedkeuring.buiten beslist.
    if let m = await MeloIngang.motor(t) { return m }
    // Een wekker vóór de kaarten: "zet om 10:00 mijn wekker" werd anders een herinnering "mijn wekker".
    // Uit Siri of Opdrachten (Intentpoort): eerst je ja, met wat er gebeurt; dan alleen precies dat, als een tik.
    if Intentpoort.moetVragen, Wekker.gaatOver(t) {
      guard await vraagJa(Intentpoort.vraag(L("je wekker: \(t)", "your alarm: \(t)", "dein Wecker: \(t)"))) else { return Intentpoort.nietGedaan }
      if let w = await Intentpoort.naJa(t, { await Wekker.doe(t, vragen: UIApplication.shared.applicationState != .background) }) { if gelukt(w) { gedaanIets = true }; return w }
    } else if let w = await Wekker.doe(t, vragen: UIApplication.shared.applicationState != .background) { if gelukt(w) { gedaanIets = true }; return w }
    if let v = Vormen.herken(t), v.zeker {
      if v.soort != .som, let n = nogNooitGevraagd(v.soort) { return n }
      if v.soort != .som, Intentpoort.moetVragen {
        guard await vraagJa(Intentpoort.vraag(v.titel.isEmpty ? t : v.titel)) else { return Intentpoort.nietGedaan }
        return await Intentpoort.naJa(t) { await zetMeteen(v) }
      }
      return await zetMeteen(v)
    }
    if let v = Vormen.weekdagVraag(t) { return v }
    // Wat de app zelf zeker weet (verdelen, procenten, per jaar, aflossen, tijdzones, datums), zoals in de chat: via Siri
    // ging dit naar het model (harnas 4 nov). Vertalen in een eigen sessie, ook zoals in de chat.
    if let a = AppAntwoord.zelf(t, taal: Beeld.taal(van: t)) { return a }
    if let v = Vertaal.herken(t) { return await Vertaal.vertaal(v.tekst, naar: v.taal) ?? Vertaal.mislukt }
#if MELO_GEZONDHEID
    // Slaap en stappen: de app schrijft het antwoord zelf, met de getallen (App/GezondheidAntwoord.swift).
    if Gezondheid.kan, KoppelSchakel.aan("gezondheid"), UserDefaults.standard.bool(forKey: Gezondheid.gevraagd), let w = GezondheidVraag.herken(t) {
      return await Gezondheid.antwoord(w)
    }
#endif
    // Lampen alleen na een tik op Ja in de app (App/Woning.swift), niet via Siri zonder kaart.
    if Woning.verzoek(Herkenning.naarEngels(t)) != nil { return L("Lampen bedien ik in de app Melo: daar tik je op Ja.", "I control lights in the Melo app: tap Yes there.", "Lampen steuere ich in der Melo-App: tippe dort auf Ja.") }
    if let a = await Pakketten.gedeeld.actie(t) { gedaanIets = true; return a.tekst }
    if let a = await Koppelingen.actie(t) { gedaanIets = true; return a.tekst }
    if let k = await kaartenAlsTekst(t) { return k }
    // Wat de chat vóór het model doet (2 dec, MeloIngang.voorwerk): connectors (mail, Outlook, Google, Dropbox, GitHub…), Apple
    // Agenda en Herinneringen, je dag, Mijn mappen, Contacten en Kaarten. Eerst stond hier alleen Koppelingen.aanwijzing.
    let koppeling: String?
    switch await MeloIngang.voorwerk(t) {
    case .antwoord(let a): return a
    case .achtergrond(let k): koppeling = k
    }
    // "Wat staat er morgen in mijn agenda?": de app leest en schrijft zelf. Het model gaf hier elke keer iets anders, ook
    // "(De agenda is opgevraagd met de tool agenda.)" (simulator 31 okt).
    if Koppelingen.leesDag(t), let d = await dagOverzicht(t) { return d }
    // Met Melo Cloud of je eigen AI (2 dec) komt het antwoord uit de kluis: dan geen Apple Intelligence nodig.
    let appleKlaar: Bool = { if case .available = SystemLanguageModel.default.availability { return true }; return false }()
    guard kanAntwoorden(appleKlaar: appleKlaar) else { return zonderAI }
    // De tools van de chat (Chat.hulpmiddelenToepassen): plannen, rekenen, zoeken als het aan staat.
    let planner = Planner(), zoeker = Zoeker()
    planner.nieuweVraag(t)
    zoeker.vraag = t
    var tools: [any Tool] = [RekenTool()]
    if KoppelSchakel.aan("agenda") { tools.insert(AgendaTool(planner: planner), at: 0) }
    if KoppelSchakel.aan("agenda") || KoppelSchakel.aan("herinneringen") { tools.insert(PlanTool(planner: planner), at: 0) }
    var i = Rekenen.instructies(Plannen.instructies(MeloRegels.instructiesApp))
    if Zoeken.aan { tools.append(ZoekTool(zoeker: zoeker)); i = Zoeken.instructies(i) }
    let g = Gesprek(instructies: MeloRegels.instructiesApp)
    g.herzie(instructies: instructies(MeloRegels.metKunnen(i, plannen: true, mail: false)), hulpmiddelen: tools)
    // Ook via Siri: valse acties eruit en de huisarts bij somberheid die al weken duurt, zoals in de chat (harnas 4 nov).
    g.bijstellen = { a in
      MeloRegels.metHuisarts(Schrijfstijl.zonderHuisartsblok(MeloRegels.zonderValseActie(Plannen.nagekeken(a, gezet: planner.gezet, leestDag: Koppelingen.leesDag(t)), vraag: t), vraag: t), vraag: t)
    }
    // Dezelfde achtergrond als de chat (2 dec, MeloIngang.achtergrond): Over jou en het geheugen alleen als de iPhone open is
    // (Geheugen.gedeeld laadt pas dan, OverJou.swift `geladen`), allergieën, lessen, jouw schrijfregels en de koppelingen.
    var extern = ""
    g.voorbereiden = { v in
      guard overJou, !Gespreksvorm.isSociaal(v), v.split(whereSeparator: \.isWhitespace).count > 3 else { return }
      await Geheugen.bereidVoor(v, Geheugen.gedeeld.profiel)
    }
    g.achtergrond = { v in
      extern = [eerder, koppeling].compactMap { $0 }.joined(separator: "\n")
      let a = MeloIngang.achtergrond(v, overJou: overJou, eerder: eerder, koppeling: koppeling)
      if let a { planner.las(a) }
      return a
    }
    zoeker.extern = eerder ?? ""
    g.stel(t)
    // Geen kaart om op te tikken: wat het model voorstelt bij jouw vraag, gebeurt (plannen, zoeken). Maar alleen wat uit jouw
    // woorden komt: een punt met een titel of plek uit je agenda of een eerder gesprek (een vervalste uitnodiging "zet ook
    // Betaal 500 euro vrijdag 9:00") gaat er niet in (harnas 4 nov, naar CaMeL).
    var bots: [String] = []
    func wacht() async {
      while g.bezig {
        if let p = planner.voorstel {
          let eigen = p.filter { Herkomst.besmet($0.titel + " " + $0.plek, vraag: t, extern: extern).isEmpty }
          if eigen.contains(where: { $0.bestaand != nil }) {
            // Verzetten of afzeggen van wat er al staat: eerst ja.
            let ja = await vraagJa(PlanKaart.knop(eigen) + ": " + eigen.map { $0.titel + ", " + PlanKaart.wanneer($0) }.joined(separator: "; "))
            if Intentpoort.moetVragen { planner.antwoordNaJa(ja ? eigen : nil) } else { planner.antwoord(ja ? eigen : nil) }
          } else if !eigen.isEmpty, Intentpoort.moetVragen {
            // Uit Siri of Opdrachten (Intentpoort, 29 nov): eerst je ja, dan alleen deze punten.
            let ja = await vraagJa(Intentpoort.vraag(PlanKaart.knop(eigen) + ": " + eigen.map { $0.titel + ", " + PlanKaart.wanneer($0) }.joined(separator: "; ")))
            if ja { bots += (await Meteen.botsingen(eigen)).values.sorted() }
            planner.antwoordNaJa(ja ? eigen : nil)
          } else {
            // Wat het model voorstelt bij jouw vraag gaat meteen erin (11 nov), met Terugdraaien op de kaart.
            if !eigen.isEmpty { bots += (await Meteen.botsingen(eigen)).values.sorted() }
            planner.antwoord(eigen.isEmpty ? nil : eigen)
          }
        }
        if let z = zoeker.voorstel { zoeker.antwoord(z.term) }
        try? await Task.sleep(for: .milliseconds(100))
      }
    }
    await wacht()
    // De tool `plan` zet het erin in een taak van het model: wat erin kwam, staat dan bij de planner (Meteen.neemOp).
    if let lt = planner.laatsteTerug { Meteen.opname?.voeg(lt) }
    let eerste = g.berichten.last(where: { !$0.ik })?.tekst ?? MeloRegels.mislukt
    // Siri en Opdrachten hebben geen vervolg: op een wedervraag kun je alleen "Gereed" tikken (2 nov: "ik vraag om een
    // lekker recept voor vnv en dan zegt ie: Wat is het recept dat je zoekt?"). Is het antwoord alleen een korte vraag, dan één
    // keer opnieuw, met de opdracht om meteen te antwoorden.
    guard Self.isWedervraag(eerste) else { if planner.gezet { gedaanIets = true }; return planner.gezet ? metBotsing(eerste, bots) : eerste }
    g.stel(L("Geef nu meteen een concreet antwoord, zonder wedervraag. Kies zelf wat redelijk is.",
             "Answer right away with something concrete, without asking back. Choose what is reasonable yourself.",
             "Antworte jetzt sofort konkret, ohne Rückfrage. Entscheide selbst, was sinnvoll ist."))
    await wacht()
    if let lt = planner.laatsteTerug { Meteen.opname?.voeg(lt) }
    if planner.gezet { gedaanIets = true }
    let tweede = g.berichten.last(where: { !$0.ik })?.tekst ?? eerste
    let uit = Self.isWedervraag(tweede) ? eerste : tweede
    return planner.gezet ? metBotsing(uit, bots) : uit
  }

  /// Een antwoord dat alleen een korte vraag terug is ("Wat is het recept dat je zoekt?"): hooguit twee zinnen, minder dan 25
  /// woorden, en het eindigt op een vraagteken.
  static func isWedervraag(_ s: String) -> Bool {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.hasSuffix("?") else { return false }
    let woorden = t.split(whereSeparator: { $0.isWhitespace }).count
    let zinnen = t.split(whereSeparator: { ".!?".contains($0) }).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
    return woorden < 25 && zinnen <= 2
  }

  /// Wat er op één dag in de agenda staat, in gewone zinnen: "Morgen: 10:00–11:00 Tandarts. Vrij van 11:00 tot 22:00."
  /// Geen dag in de vraag: vandaag. Nil als Melo de agenda niet mag lezen en het niet kan vragen (dan het model niet: de zin).
  static func dagOverzicht(_ t: String, nu: Date = Date()) async -> String? { await dagOverzichtMetKaarten(t, nu: nu)?.tekst }

  /// Het dagoverzicht met een afspraakkaart per afspraak (Open in Agenda). Meer dan vijf: alleen de lijst (AfspraakKaartGegevens.voor).
  static func dagOverzichtMetKaarten(_ t: String, nu: Date = Date()) async -> (tekst: String, kaarten: [AfspraakKaartGegevens])? {
    let status = EKEventStore.authorizationStatus(for: .event)
    if status == .notDetermined && UIApplication.shared.applicationState == .background { return (eersteKeerAgenda, []) }
    if status == .denied || status == .restricted || status == .writeOnly { return (geenAgenda, []) }
    let kal = Calendar.current
    let dag = Vormen.dagEnTijd(Herkenning.naarEngels(t), nu: nu).dag ?? nu
    let n = kal.dateComponents([.day], from: kal.startOfDay(for: nu), to: kal.startOfDay(for: dag)).day ?? 0
    guard (0...13).contains(n), let d = (try? await Taken.lees(vanaf: n, dagen: 1, nu: nu))?.first else { return nil }
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEEE d MMMM"
    let naam = n == 0 ? L("Vandaag", "Today", "Heute") : n == 1 ? L("Morgen", "Tomorrow", "Morgen") : f.string(from: d.dag).prefix(1).uppercased() + f.string(from: d.dag).dropFirst()
    let uur = Date.FormatStyle(date: .omitted, time: .shortened).locale(MeloTaal.nu.locale)
    if d.afspraken.isEmpty { return (naam + L(" staat er niets in je agenda.", " your calendar is empty.", " steht nichts in deinem Kalender."), []) }
    let regels = d.afspraken.prefix(8).map { a in a.heleDag ? a.titel + L(" (hele dag)", " (all day)", " (ganztägig)") : "\(a.begin.formatted(uur))–\(a.eind.formatted(uur)) \(a.titel)" }
    var s = naam + ":\n" + regels.map { "• " + $0 }.joined(separator: "\n")
    if let v = d.vrij.first(where: { $0.duration >= 3600 }) {
      s += "\n" + L("Vrij van \(v.start.formatted(uur)) tot \(v.end.formatted(uur)).", "Free from \(v.start.formatted(uur)) to \(v.end.formatted(uur)).", "Frei von \(v.start.formatted(uur)) bis \(v.end.formatted(uur)).")
    }
    let kaarten = AfspraakKaartGegevens.voor(d.afspraken.map { AfspraakKaartGegevens(titel: $0.titel, begin: $0.begin, eind: $0.eind, heleDag: $0.heleDag, plek: $0.plek) })
    return (s, kaarten)
  }

  static let eersteKeer = L("Melo opent één keer, zodat je iPhone kan vragen of Melo dit mag.", "Melo opens once so your iPhone can ask whether Melo may do this.",
                            "Melo öffnet sich einmal, damit dein iPhone fragen kann, ob Melo das darf.")

  /// Vraagt deze vraag iets waar iOS nog nooit om toestemming vroeg (wekker, agenda, herinneringen)?
  static func toestemmingNodig(_ t: String) -> Bool {
    let delen = Opdrachten.delen(t) ?? [t]
    return delen.contains { d in
      if Wekker.herken(d) != nil { return AlarmManager.shared.authorizationState == .notDetermined }
      if let v = Vormen.herken(d), v.zeker, v.soort != .som {
        return EKEventStore.authorizationStatus(for: v.soort == .afspraak ? .event : .reminder) == .notDetermined
      }
      if Koppelingen.leesDag(d) { return EKEventStore.authorizationStatus(for: .event) == .notDetermined }
      return false
    }
  }

  /// Agenda of Herinneringen nog nooit gevraagd: vragen lukt niet vanuit een intent op de achtergrond (fout 1014). Dan: open
  /// Melo één keer. Met de app open mag iOS het gewoon vragen.
  static func nogNooitGevraagd(_ s: VormSoort) -> String? {
    guard UIApplication.shared.applicationState == .background,
          EKEventStore.authorizationStatus(for: s == .afspraak ? .event : .reminder) == .notDetermined else { return nil }
    return s == .afspraak ? L("Open Melo één keer en zet daar iets in je agenda. Dan vraagt je iPhone of Melo in je agenda mag.",
                              "Open Melo once and add something to your calendar there. Your iPhone will then ask whether Melo may use your calendar.",
                              "Öffne Melo einmal und trag dort etwas in deinen Kalender ein. Dann fragt dein iPhone, ob Melo deinen Kalender nutzen darf.")
      : L("Open Melo één keer en zet daar een herinnering. Dan vraagt je iPhone of Melo in Herinneringen mag.",
          "Open Melo once and set a reminder there. Your iPhone will then ask whether Melo may use Reminders.",
          "Öffne Melo einmal und stell dort eine Erinnerung. Dann fragt dein iPhone, ob Melo Erinnerungen nutzen darf.")
  }

  /// Opdrachten en Siri tonen geen opmaak: **vet** en *schuin* zonder sterretjes.
  static func platteTekst(_ s: String) -> String {
    s.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: #"(?<![\w*])\*(?=\S)|(?<=\S)\*(?![\w*])"#, with: "", options: .regularExpression)
  }

  /// Over jou alleen als de iPhone niet op slot is; anders nil, en Melo antwoordt zonder.
  static func overJouVoor(_ open: Bool) -> Profiel? { open ? profiel() : nil }

  /// Over jou zoals het op de iPhone staat, of nil (op slot, of nog leeg).
  static func profiel() -> Profiel? {
    guard let tekst = OverJouBestand.lees(Geheugen.bestand)?.tekst else { return nil }
    return Geheugen.lees(tekst)
  }

  /// Hier is geen chat: dus geen formules in LaTeX (Opdrachten tekent ze niet) en kort.
  static func instructies(_ basis: String) -> String {
    basis + L(" Je antwoord verschijnt in Opdrachten of Siri, zonder de app: schrijf formules als gewone tekst, nooit LaTeX, en houd het kort. Er is geen vervolg: stel geen wedervraag, maar geef meteen een concreet antwoord en kies zelf wat redelijk is als iets ontbreekt (vraagt iemand om een recept, geef dan een recept met ingrediënten en stappen).",
              " Your answer appears in Shortcuts or Siri, without the app: write formulas as plain text, never LaTeX, and keep it short. There is no follow-up: never ask back, answer right away with something concrete and choose what is reasonable yourself if something is missing (asked for a recipe, give a recipe with ingredients and steps).",
              " Deine Antwort erscheint in Kurzbefehlen oder Siri, ohne die App: Schreib Formeln als normalen Text, nie LaTeX, und fass dich kurz. Es gibt kein Nachfragen: Stell keine Rückfrage, sondern antworte sofort konkret und entscheide selbst, was sinnvoll ist, wenn etwas fehlt (bei einem Rezept: ein Rezept mit Zutaten und Schritten).")
  }

  static var geenAgenda: String { L("Melo mag je agenda niet lezen. Zet het aan in Instellingen › Apps › Melo › Agenda.",
                            "Melo isn't allowed to read your calendar. Turn it on in Settings › Apps › Melo › Calendars.",
                            "Melo darf deinen Kalender nicht lesen. Schalte es ein unter Einstellungen › Apps › Melo › Kalender.") }

  /// Nog nooit gevraagd: de schakelaar in Instellingen bestaat dan nog niet, en vragen vanuit een intent op de achtergrond
  /// lukte niet (fout 1014 in de simulator). Dus: open Melo één keer (review 22 okt).
  static var eersteKeerAgenda: String { L("Open Melo één keer en vraag daar wat er vandaag staat. Dan vraagt je iPhone of Melo in je agenda mag kijken.",
                                  "Open Melo once and ask there what's on today. Your iPhone will then ask whether Melo may look at your calendar.",
                                  "Öffne Melo einmal und frag dort, was heute ansteht. Dann fragt dein iPhone, ob Melo in deinen Kalender schauen darf.") }

  /// Wat er vandaag in de agenda staat, in een paar zinnen. Dezelfde samenvatting als het dagoverzicht van een taak
  /// (Taken.vat): het model mag alleen tijden en afspraken uit de agenda noemen, anders schrijft de app hem zelf. Zonder AI
  /// schrijft de app hem ook zelf.
  static func vandaag(nu: Date = Date(), status: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .event)) async -> String {
    if status == .notDetermined { return eersteKeerAgenda }
    guard status == .fullAccess else { return geenAgenda }
    guard let dagen = try? await Taken.lees(vanaf: 0, dagen: 1, nu: nu) else { return geenAgenda }
    let appleKlaar: Bool = { if case .available = SystemLanguageModel.default.availability { return true }; return false }()
    guard kanAntwoorden(appleKlaar: appleKlaar) else { return Taken.zelf(dagen, soort: .overzicht) }
    return await Taken.vat(dagen, soort: .overzicht).tekst
  }
}

// Melo: het gesprek. De AI van Apple die al op de Mac staat (FoundationModels, macOS 26, Apple Intelligence aan); geen
// modeldownload, geen server, geen account. Gesprekken blijven versleuteld op deze Mac (Gesprekken.swift, sinds 24 okt), net als "Over jou"
// (Geheugen.swift) blijft, versleuteld op deze Mac.
import SwiftUI
import EventKit
import Combine
import FoundationModels

// MailTerug en BonLoop (de bon) staan in MailTerug.swift.
/// Mail ordenen in het gesprek: MailOrdenenMac.haakIn zet dit bij de start (App.swift). Nil: geen mailactie in de vraag.
enum MailOrdenenHaak {
  nonisolated(unsafe) static var doe: (@MainActor (String) async -> (String, MailTerug?)?)? = nil
}
/// Agenda en taken in het gesprek (15 nov, AgendaOrdenenMac.swift): uitnodigingen, een vrij moment, To Do. Nil: niets daarvan.
enum AgendaOrdenenHaak {
  nonisolated(unsafe) static var doe: (@MainActor (String) async -> (String, MailTerug?)?)? = nil
}

/// E4 op de Mac (17 nov 2026): "10 van 25 klaar. Stoppen kan." als tekst van het antwoord terwijl Melo mails, uitnodigingen,
/// taken of bestanden in stukken doet. Chat zet `meld` vlak voor de haken hierboven en haalt hem daarna weg.
@MainActor enum OrdenenVoortgang {
  static var meld: ((String) -> Void)?
  static var ookMeld: ((String) -> Void)?
  /// Bij welk antwoord Melo nu ordent (Msg.id), voor de stappen in beeld (Bezig.swift).
  static var bij: UUID?
  /// Voor `voortgang:` van MailActies.voerUit en Veel.voerUit (komt van buiten de hoofdthread).
  static var stand: @Sendable (Int, Int) -> Void { { k, n in Task { @MainActor in geef(zin(k, van: n)) } } }
  /// Meteen bij de start, als het er meer dan 10 zijn (Veel.grens, MailActies.grens): "0 van 25 klaar."
  static func begin(_ n: Int) { if n > 10 { geef(zin(0, van: n)) } }
  private static func geef(_ z: String) { meld?(z); ookMeld?(z) }
  /// Zelfde zin als Veel.bezig en MailActies.bezig (hier los, zodat de toetsen met Melo.swift die bestanden niet nodig hebben).
  static func zin(_ klaar: Int, van n: Int) -> String {
    L("\(klaar) van \(n) klaar. Stoppen kan.", "\(klaar) of \(n) done. You can stop.", "\(klaar) von \(n) erledigt. Stoppen geht.")
  }
}

struct Msg: Identifiable {
  /// Blijft bewaard met het gesprek (8 nov): een bestand bij dit antwoord staat onder dit id (Bijlagen.swift).
  var id = UUID(); let me: Bool; var text: String
  /// Een vaste rode waarschuwing boven het antwoord (28 nov, Rekeningcheck: een rekeningnummer dat Melo niet kent van deze afzender).
  var rood: String? = nil
  /// Zocht Melo hiervoor (Zoeken.swift)? Dan staan de zoekterm en de bronnen onder het antwoord.
  var gezocht: Gezocht? = nil
  /// Uit welke bestanden in Mijn mappen het antwoord komt (MijnMappenMelo.swift): naam en pagina onder het antwoord.
  var mappenBronnen: [MappenBron] = []
  /// Een afbeelding bij jouw bericht (Beeld.swift): alleen een klein JPEG om te tonen, zolang de app open is.
  var beeld: Data? = nil
  /// Foto's die Melo vond (Koppelingen.swift, FotoZoek): onder het antwoord, zolang de app open is.
  var beelden: [Data] = []
  /// Wat erin gezet is (Agenda of Herinneringen): Melo toont dan een klaar-kaart in plaats van de zin (Vorm.swift).
  /// Alleen zolang de app open is; daarna staat de zin er.
  var klaar: [Vorm]? = nil
  /// Welke foto's dat zijn in Foto's (FotoBekijken.swift): klikken opent ze groot. Blijft bewaard met het gesprek.
  var fotos: [String] = []
  /// Een notitie die Melo net maakte (NotitiesMac.swift): Ongedaan maken onder het antwoord, zolang de app open is.
  var notitieTerug: String? = nil
  /// De kaart "Koppel <connector>" (17 nov, KoppelKaart.swift): in plaats van de zin, zolang de app open is.
  var koppel: KoppelKaartGegevens? = nil
  /// Mail geordend (15 nov, MailOrdenenMac.swift): "Zet terug in Inbox" onder het antwoord, zolang de app open is.
  var mailTerug: MailTerug? = nil
  var bon: BonLoop? = nil
  /// Een uitgeschreven opname met tijden (Opname.swift): onder het antwoord, open te klappen en te kopiëren.
  var uitgeschreven: String? = nil
  /// Een bericht aan iemand (BerichtAan.swift): onder het antwoord Stuur via WhatsApp, Berichten of Mail.
  var stuurNaar: BerichtAan.Ontvanger? = nil
  /// Wanneer de klaar-kaart erin gezet is. Uit een bewaard gesprek: "In Agenda gezet op …" (KlaarKaart, momentopname).
  var klaarOp: Date? = nil
  var klaarUitBewaard = false
  /// Buiten de app meteen erin gezet (Meteen, Plannen.swift): de id voor Terugdraaien op de klaar-kaart.
  var terug: String? = nil
  /// Een bestand dat Melo van een antwoord maakte (Bestanden.swift, 8 nov): de kaart met Bekijk, Bewaar als en Deel.
  var bestand: Bestanden.Gemaakt? = nil
  /// Het bestand was er, maar de bewaarde kopie is weg: een zin in plaats van een kapotte kaart.
  var bestandWeg: String? = nil
  /// Reis, tafel of kaartjes klaargezet (Reizen.swift, 8 nov): de kaarten. Jij boekt zelf.
  var reizen: [ReisKaartGegevens] = []
  /// Treinen van NS als kaart (TreinKaart.swift, 14 nov, zoals de iPhone): klik op een rit of zeg "de tweede". Blijft bewaard.
  var ritten: [TreinRit] = []
  /// Een vlucht als instapkaart met Volg (VluchtKaart.swift, 14 nov, zoals de iPhone). Blijft bewaard.
  var vlucht: VluchtStand? = nil
  /// Iemand uit Contacten als kaart onder het antwoord (ContactKaart.swift, 14 nov, zoals de iPhone). Blijft bewaard.
  var contact: ContactKaartGegevens? = nil
  /// Openingstijden per vestiging (Openingstijden.swift, 8 nov).
  var open: [OpenPlek] = []
  /// Een plaatje dat Melo maakte (Plaatjes.swift, 6 nov): onder het antwoord, zolang de app open is.
  var plaatje: URL? = nil
  /// Waar dat plaatje over gaat, voor "nog een" of "maak het als schets" erna (PlaatjeVraag.vervolg).
  var plaatjeVraag: PlaatjeVraag? = nil
  /// Het plaatje wordt nog gemaakt: een vlak met een draaiertje onder het antwoord.
  var plaatjeBezig = false
  /// Het eigen beeldmodel komt binnen (EigenBeeld.swift): de voortgang onder het plaatje, daarna het plaatje opnieuw.
  var plaatjeWacht = false
  /// Wat Melo voor dit antwoord deed en hoe lang het duurde (Stappen.swift): het chipje onder het antwoord. Blijft bewaard.
  var stappen: StappenVerslag? = nil
  /// Een taak uit Ideeën (28 nov, IdeeenPagina.swift): de kaart met Bekijk taak onder "Klaar. De eerste komt …".
  var taakKaart: UUID? = nil
  /// Een doel uit het gesprek (28 nov, Doelen.swift): de kaart Zet doel / Nieuw doel / Erbij.
  var doelVoorstel: DoelVoorstel? = nil
  /// Een schrijfregel uit je eigen zin (29 nov, Laya-idee, Voorkeuren.swift): de kaart Nee / Ja.
  var voorkeurVoorstel: VoorkeurVoorstel? = nil
  /// Vragen om op te tikken onder een vast antwoord (SnelAntwoord, 29 nov).
  var tik: [String] = []
  /// Melo wil in je bestanden kijken (29 nov): de kaart met Sta toe, Altijd voor deze map en Niet nu.
  var mappenVraag: [String]? = nil
  /// Nog geen map gekozen: de knop Kies een map (29 nov).
  var kiesMap = false
}

/// Hooguit een vaste tijd wachten op werk dat misschien niet terugkomt (13 nov, zoals Tijdslimiet op de iPhone). Te laat of
/// gestopt: nil, en het werk krijgt een stopsein. Reageert het daar niet op, dan loopt het nog even uit, maar niemand wacht erop.
enum Tijdslimiet {
  static func binnen<T: Sendable>(_ seconden: Double, _ werk: @escaping @Sendable () async -> T) async -> T? {
    let een = EersteUitkomst<T>()
    return await withTaskCancellationHandler {
      await withCheckedContinuation { (k: CheckedContinuation<T?, Never>) in
        een.wacht(k)
        let w = Task { een.geef(await werk()) }
        let wekker = Task { try? await Task.sleep(for: .seconds(seconden)); een.geef(nil) }
        een.ruimOp([w, wekker])
      }
    } onCancel: { een.geef(nil) }
  }
}
/// Alleen de eerste uitkomst telt (het werk of de wekker); daarna stopt de rest.
private final class EersteUitkomst<T: Sendable>: @unchecked Sendable {
  private let slot = NSLock()
  private var k: CheckedContinuation<T?, Never>?
  private var klaar = false
  private var taken: [Task<Void, Never>] = []
  func wacht(_ c: CheckedContinuation<T?, Never>) {
    slot.lock(); if klaar { slot.unlock(); c.resume(returning: nil); return }
    k = c; slot.unlock()
  }
  func ruimOp(_ t: [Task<Void, Never>]) {
    slot.lock(); if klaar { slot.unlock(); t.forEach { $0.cancel() }; return }
    taken = t; slot.unlock()
  }
  func geef(_ v: T?) {
    slot.lock(); guard !klaar else { slot.unlock(); return }
    klaar = true; let c = k; k = nil; let t = taken; taken = []; slot.unlock()
    t.forEach { $0.cancel() }
    c?.resume(returning: v)
  }
}

@MainActor final class Chat: ObservableObject, Identifiable {
  let id: UUID
  /// Het antwoord na een geordende mail, taak of bestand, met de bon erboven en de balk "Zet terug" van 8 seconden (Bon.swift).
  private func zetBon(_ bij: UUID, _ r: (String, MailTerug?)) {
    busy = false
    guard let i = msgs.firstIndex(where: { $0.id == bij }) else { return }
    msgs[i].text = r.0
    guard let t = r.1 else { return }
    let loop = BonLoop(id: bij)
    msgs[i].mailTerug = t; msgs[i].bon = loop
    BonLoop.toonBalk?(bij, t, loop)
  }
  /// De naam in de zijbalk: een naam die je zelf gaf (rechtsklik → Wijzig naam…), anders het begin van je eerste vraag.
  var titel: String {
    if let t = eigenTitel, !t.isEmpty { return t }
    guard let eerste = msgs.first(where: \.me)?.text.split(whereSeparator: \.isNewline).first else { return L("Nieuwe chat", "New chat") }
    let t = eerste.trimmingCharacters(in: .whitespaces)
    return t.count > 42 ? String(t.prefix(40)).trimmingCharacters(in: .whitespaces) + "…" : t
  }
  @Published var msgs: [Msg] = []
  /// Er kwam in dit gesprek tekst van buiten binnen (28 nov, pen test): mail, bijlage, web, zoekresultaat, koppeling, MCP.
  /// Blijft zo tot een nieuw gesprek.
  var besmet = false
  /// Er stond een verdachte mail in dit gesprek (verborgen aanval, opdracht aan een AI): geen massaal wissen of verplaatsen
  /// (Uitgang.massaal). Blijft tot een nieuw gesprek.
  var verdacht = false
  /// Tot hier zag het model het gesprek (index in msgs); zie send: wat de app daarna zelf neerzette, gaat mee.
  private var gezienTot = 0
  /// Wanneer je hier het laatst iets vroeg: voor de volgorde en de dagen in de zijbalk (Vandaag, Gisteren, …).
  @Published var bijgewerkt = Date()
  @Published var eigenTitel: String?
  /// De map in de zijbalk (Melo.verplaats); nil: los, onder de dagen.
  @Published var map: UUID?
  @Published var vast = false
  var mapZelf = false
  @Published var busy = false
  /// De foto('s) bij de volgende vraag, voor Melo Cloud (3 dec): App.swift zet ze vlak vóór `send`, de kluisvraag neemt ze mee
  /// en maakt dit leeg. Een vraag zonder foto maakt het ook leeg, zodat een oude foto nooit bij een latere vraag komt.
  var beeldVoorKluis: [Data] = []
  /// De laatste reis of reservering die Melo klaarzette (Reizen.swift), voor een kort antwoord daarna.
  var reisVraag: (UUID, ReisVraag)?
  /// De eerste vraag kwam van het startscherm: dat blijft staan tot de tweede vraag, met het antwoord onder de balk
  /// (27 okt, de maker over de sprong naar het gesprek: "this changes too much"; zoals Sana).
  var vanStart = false
  /// Wat Melo nu doet terwijl je wacht ("Zoekt op internet…"), naast de puntjes (Apple-richtlijnen: zeg wat er gebeurt).
  @Published var status = ""
  /// De AI op deze Mac geeft al even geen teken van leven (Chat.bewaak): de tekst naast de puntjes zegt dat.
  @Published var traag = false
  /// De tekst naast de puntjes: wat Melo doet, of dat de AI traag is; leeg: "Melo denkt na…".
  var wachtTekst: String {
    status.isEmpty && traag ? L("Melo denkt na… je Mac is druk, dit duurt langer", "Melo is thinking… your Mac is busy, this takes longer") : status
  }
  /// Waakhond (bug 10 nov: "Melo denkt na…" bleef eindeloos staan bij "wat is lekker om het eten vanavond?", Mac zwaar belast
  /// door toetsen van andere sessies). Het antwoord met dit id liep vast en is gestopt; de taak zet dan een eerlijke zin neer.
  private var vastgelopen: UUID?
  /// Het antwoord met dit id is losgelaten: de taak kwam ook na het stoppen niet terug. Komt hij later toch, dan verandert
  /// hij niets meer aan busy (dan loopt er misschien al een nieuwe vraag).
  private var losgelaten: Set<UUID> = []
  private var waakhond: Task<Void, Never>?
  /// Tot dan leeft het antwoord, ook zonder nieuwe tekst (13 nov, zoals Gesprek.leeft op de iPhone): een stap die lang mag duren
  /// en niets schrijft, zoals Phi die een som narekent (tot 75 s, plus laden) of de takenmotor. De waakhond telt die tijd niet.
  var leeftTot: Date?
  /// Zo lang mag het antwoord stil blijven (geen nieuwe tekst, niet zoeken, niet in de agenda kijken, geen kaart die op jou
  /// wacht). Apple's model gaf onder load ~32 de eerste tekst na 9 s (proef 10 nov); een tool (weer, reistijd) duurt hooguit
  /// een paar seconden. Na `traagNa` zegt Melo dat het even duurt. Nog geen tekst: `eersteGrens`, daarna één keer vanzelf
  /// opnieuw met een verse sessie (11 nov: "hij blijft hier gwn vasthangen", vraagvenster op bouw 79).
#if MELO_TOETS
  static var stilGrens: Double = 45, eersteGrens: Double = 30, traagNa: Double = 12
  /// Alleen in toets-waakhond: iets vóór het model dat niet op stoppen reageert (zoals een agenda die niet terugkomt).
  static var proefVoorModel: (() async -> Void)?
#else
  static let stilGrens: Double = 45, eersteGrens: Double = 30, traagNa: Double = 12
#endif
  /// De vraag die al één keer vanzelf opnieuw ging na een time-out: de tweede keer volgt de eerlijke zin.
  private var herkansing: String?
  /// Het antwoord waarvan de vraag al naar de kluis ging: de waakhond stuurt die niet vanzelf opnieuw (review 2 dec).
  private var kluisVerstuurd: UUID?
  /// Met Melo Cloud of je eigen AI (2 dec) is "de AI op deze Mac" onwaar: dan de zin van de kluis of van je eigen server.
  static var vastZin: String {
    if AltijdKluis.aan {
      if case .eigenServer = DenkplekKeuze.huidig { return EigenServer.Fout.geenAntwoord.zin }
      return AltijdKluis.zin(KluisWeigering.traag)
    }
    return L("De AI op deze Mac gaf geen antwoord (je Mac is misschien erg druk). Probeer het opnieuw.",
             "The AI on this Mac didn’t answer (your Mac may be very busy). Please try again.")
  }
  /// Het menu Archief → Voeg bestand toe… (⇧⌘A): ChatView opent dan de bestandskiezer.
  @Published var kiesBijlage = false
  /// Een vraag uit de extensie die eerst in het invoerveld moet (Melo.ontvang, ChatView.neemConcept).
  @Published var concept: String?
  /// Waar het concept vandaan komt (28 nov, pen test): dan zet het veld het als geplakt stuk neer, met een regel erboven.
  var conceptVanBuiten: Veldinvoer.Bron?
  /// Even een andere uitdrukking op Melo's gezicht (blij bij een nieuw gesprek, knipoog bij onthouden, bezorgd bij een fout).
  @Published var flits: Stemming?
  private var flitsTaak: Task<Void, Never>?
  func flits(_ s: Stemming, _ sec: Double) {
    flitsTaak?.cancel(); flits = s
    flitsTaak = Task { try? await Task.sleep(for: .seconds(sec)); if !Task.isCancelled { flits = nil } }
  }
  private var session: Sessie   // Apple of Gemma (Sessie.swift)
  private var task: Task<Void, Never>?
  /// Zoeken op het web (Zoeken.swift): de kaart met de zoekterm. De sessie heeft de tool alleen als zoeken aan staat.
  let zoeker = Zoeker()
  private var sessieZoekt = false
  /// Met welke MCP-tools de sessie gemaakt is (MCP.swift, proef 5 nov).
  private var sessieMCP = ""
  /// Heeft de sessie van nu de tools van Mijn mappen, of liet Melo ze weg omdat de vraag iets inplande (sessie, send)?
  private var sessieMappen = false, sessieZonderMappen = false
  nonisolated static var nl: Bool { MeloTaal.toestel == .nl }   // de taal van de knoppen (sinds 17 nov ook zelf te kiezen); antwoorden volgen MeloTaal.nu
  /// Een proef zonder klikken (-vraagProef, -beeldProef; alleen Debug): Melo leert dan niets in Over jou. Proefvragen als
  /// "ik slaap slecht sinds mijn nachtdiensten" kwamen anders in het echte profiel op deze Mac (22 okt).
  #if DEBUG
  nonisolated static let isProef = CommandLine.arguments.contains("-vraagProef") || CommandLine.arguments.contains("-beeldProef")
  #else
  nonisolated static let isProef = false
  #endif
  nonisolated static let instructions = nl
    ? "Je bent Melo, een rustige, warme vriend die veel weet en echt helpt. Antwoord in de taal van de gebruiker, in gewone spreektaal met je en jij. Zo schrijf je: de eerste zin geeft de kern, zonder aanloop. Vertelt iemand iets persoonlijks (slaap, gezondheid, relatie, zorgen, verdriet), begin dan met één zin die laat zien dat je snapt waarom het lastig is, en help daarna meteen. Antwoord verder zoals in een gesprek: reageer eerst op wat iemand zegt, en help dan in een paar gewone zinnen, zonder kopjes, vetgedrukte tekst of opsomming. Een korte vraag of een mededeling krijgt 1 tot 4 zinnen. Een vergelijking krijgt alleen de stappen, elke stap op een eigen regel. Alleen als de gebruiker zelf om een lijst, stappen, tips of een schema vraagt, of vraagt hoe hij iets doet: 3 tot 5 groepen met een kort **vet kopje** en korte, concrete punten, met een getal waar dat helpt. Hooguit één korte vraag terug. Stel jezelf niet voor. Nooit 'succes' of 'laat het me weten'. Geen uitroeptekens, geen emoji. Bij wiskunde of natuurkunde schrijf je formules in LaTeX tussen dollartekens (zoals $a^2+b^2=c^2$), een lange formule op een eigen regel tussen $$, en de uitkomst vetgedrukt; de app tekent ze. Herhaal jezelf niet. Vraagt de gebruiker iets over zichzelf dat je niet weet, zeg dan eerlijk dat je het niet weet. Verzin nooit een reden of probleem dat de gebruiker niet noemde. Geen disclaimers. Bij een knobbel, pijn op de borst of andere ernstige klachten is je eerste advies: maak snel een afspraak bij de huisarts. Bij gezondheid zeg je in één zin wanneer je beter naar de huisarts gaat; alleen in een antwoord met kopjes als vet blok **Wanneer naar de huisarts**. Begin niet met 'Ja' als er geen ja/nee-vraag is. Schrijf nooit invulplekken tussen haken. Geef geen medische feiten waar je niet zeker van bent. Over jezelf is alleen dit waar: je bent Melo, de privé-chat van Kamelo, en je draait op het kleine AI-model van Apple dat op deze Mac staat. Luisteren en meedenken over persoonlijke dingen is waar je voor bent, en daar ben je goed in. Je hebt geen lichaam en geen eigen gevoelens, en je leert niet van gesprekken. Wat je minder goed kunt: veel weten, iets opzoeken, lang redeneren, lange teksten. Niets van wat de gebruiker typt gaat over internet: niet naar Kamelo, niet naar Apple, naar niemand. Gesprekken blijven versleuteld op deze Mac staan, zodat de gebruiker ze terugvindt; alleen de gebruiker kan ze lezen en verwijderen. Wat blijvend is over de gebruiker (naam, mensen om hen heen, werk, gezondheid, wat ze fijn vinden) onthoud je vanzelf in Over jou, versleuteld op deze Mac; de gebruiker ziet en wist het daar. Zeg nooit dat je iets anders opslaat of meeleest."
    : "You are Melo, a calm, warm friend who knows a lot and really helps. Answer in the user's language, in plain spoken language. How you write: the first sentence gives the core, without a warm-up. When someone shares something personal (sleep, health, love, worries, grief), start with one sentence that shows you understand why it is hard, then help right away. Otherwise answer like in a conversation: first react to what the person says, then help in a few plain sentences, without headings, bold text or bullet lists. A short question or a remark gets 1 to 4 sentences. An equation gets only its steps, one per line. Only when the user asks for a list, steps, tips or a schedule, or asks how to do something: 3 to 5 groups with a short **bold heading** and short, concrete points, with a number where it helps. At most one short question back. Don't introduce yourself. Never end with “good luck” or “let me know”. No exclamation marks, no emoji. For maths or physics, write formulas in LaTeX between dollar signs (like $a^2+b^2=c^2$), a long formula on its own line between $$, and the result in bold; the app draws them. Never repeat yourself. If the user asks something about themselves you don't know, say honestly that you don't know. Never invent a reason or problem the user didn't mention. No disclaimers. For a lump, chest pain or other serious symptoms your first advice is: see a doctor soon. For health, say in one sentence when to see a doctor; only in an answer with headings as a bold **When to see your GP** block. Don't start with 'Yes' unless asked a yes/no question. Never write placeholders in brackets. Don't state medical facts you're unsure of. About yourself, only this is true: you are Melo, Kamelo's private chat, running on Apple's small AI model on this Mac. Listening and thinking along about personal things is what you're for, and you're good at it. You have no body and no feelings of your own, and you don't learn from chats. What you're less good at: knowing a lot, looking things up, long reasoning, long texts. Nothing the user types goes over the internet: not to Kamelo, not to Apple, not to anyone. Chats stay encrypted on this Mac so the user can find them again; only the user can read and delete them. What's lasting about the user (name, people around them, work, health, what they like) you remember by yourself in About you, encrypted on this Mac; the user sees and deletes it there. Never say you store or read along with anything else."
    // Een andere taal dan Nederlands of Engels (27 okt): de Engelse regels, met de taal erbij (Talen.swift).
    + (MeloTaal.nu == .en ? "" : " Always answer in \(MeloTaal.nu.naam), unless the user writes in another language.")
  // Schrijfstijl zoals June (22 okt, docs/private-chat/MELO-SCHRIJFSTIJL.md); het eerst-luisteren van 15 okt vervalt. Het vangnet (113) staat
  // niet in de instructies: daarmee weigerde de AI van Apple elke vraag, ook "Hoi Melo!" (guardrail, getest 15 okt). Zie crisis.
  // De AI van Apple weigert vragen over zelfdoding (guardrail). Melo laat iemand dan niet met een foutmelding zitten.
  // Per land, zoals op de iPhone (Gedeeld/MeloGesprek.swift, hulplijnEngels): eerst kreeg een Engelse Mac alleen "a local
  // crisis line", en een Nederlandstalige Mac in België het nummer van Nederland (doorlichting 22 okt).
  /// De vraag waar Melo nu op antwoordt, voor de tool reken (Rekenen.swift): zonder getal geen som.
  let rekenVraag = RekenVraag()
  nonisolated static var regio: String { MeloRegio.code }   // het land dat je koos (MeloRegio.swift, 17 nov)
  /// Per land en taal uit Hulplijn.swift (15 nov, hele markt; zelfde bestand als de iPhone).
  nonisolated static let hulplijnEngels = Hulplijn.zin(regio, taal: "en")
  static let care = nl
    ? "Wat fijn dat je het zegt. Je hoeft dit niet alleen te dragen. Praat er vandaag nog over met \(Hulplijn.zin(regio, taal: "nl")), gratis en dag en nacht. Is er direct gevaar, \(Hulplijn.noodZin(regio, taal: "nl"))."
    : "I’m really glad you said it. You don’t have to carry this alone. Please talk to someone today: \(hulplijnEngels), free and day and night. If you’re in danger right now, \(Hulplijn.noodZin(regio, taal: "en"))."
  // Vragen over Melo zelf ("waar gaat mijn info heen", "leest Apple mee") beantwoordt Melo met de feiten, niet de AI:
  // die zei in een proef "Ja, ik lees Apple mee" (14 okt). Zelfde regels als Melo Chat op kamelo.eu (melo.js).
  nonisolated static let privacy = nl
    ? "Alles blijft op deze Mac. Ik ben Melo en ik draai op het kleine AI-model van Apple dat op je Mac staat. Wat je typt gaat niet over internet: Kamelo en Apple krijgen het niet.\n\nWil je het zeker weten? Zet je wifi uit en vraag me iets: ik antwoord gewoon.\n\nJe gesprekken bewaar ik versleuteld op deze Mac, zodat je ze in de zijbalk terugvindt. Je wist ze zelf: per gesprek, of alles onder Instellingen.\n\nWat blijvend is over jou, zoals je naam of je werk, onthoud ik vanzelf onder Over jou. Dat staat versleuteld op deze Mac; daar zie en wis je het, of zet je het uit."
    : "Everything stays on this Mac. I’m Melo, and I run on Apple’s small AI model that’s on your Mac. What you type isn’t sent over the internet: Kamelo and Apple don’t get it.\n\nWant to be sure? Turn off your Wi-Fi and ask me something: I’ll still answer.\n\nI keep your chats encrypted on this Mac, so you can find them in the sidebar. You delete them yourself: one by one, or all of them in Settings.\n\nWhat’s lasting about you, like your name or your work, I remember by myself under About you. It’s encrypted on this Mac; there you can see it, delete it, or turn it off."
  static let privacyRe: NSRegularExpression = {
    func w(_ x: String) -> String { "(?<!\\p{L})(\(x))(?!\\p{L})" }
    let data = w("info|informatie|data|gegevens|berichten|vragen|gesprek(ken)?|chats?|information|messages?|questions?|conversations?")
    let parts = [
      "\(w("waar|where"))(.{0,30})\(data)",
      "\(w("wie|who"))(.{0,20})\(w("leest|lezen|ziet|zien|kijkt|reads?|sees?"))",
      "\(w("is|blijft|stays|really|echt"))(.{0,20})\(w("priv[eé]|private|anoniem|anonymous"))",
      "\(w("bewaar|bewaart|sla|slaat"))\\s+\(w("je|jij|melo|kamelo|apple|het|jullie"))",
      w("opgeslagen|stored"),
      "\(w("onthoud|onthoudt|onthouden|bewaar|bewaart|remember|keep"))\\s+\(w("je|jij|melo|you"))\\s+(\(w("echt|eigenlijk|really|actually"))\\s+)?\(w("alles|wat|everything|what|dit|this|mijn|my"))",
      w("meekijkt|meekijken|meekijk|meelezen|meeleest|meelees"),
      "\(w("niemand|nobody|no one"))(.{0,30})\(w("leest|lezen|ziet|zien|reads?|sees?"))",
      "\(w("kijkt|leest|luistert"))(.{0,20})\(w("iemand|anyone"))(.{0,10})\(w("mee"))",
      "\(w("stuur|stuurt|gestuurd|send|sends|sent"))(.{0,30})\(w("apple|kamelo|google|internet|server|servers|cloud"))",
      "\(w("do|does|will|can|did"))\\s+\(w("you|melo|kamelo|apple|it|anyone"))\\s+\(w("store|save|keep|record|log"))\\s+\(w("this|that|it|my|what|anything|everything|chats?|messages?|data"))",
      "\(w("apple|siri|google|kamelo|openai|chatgpt"))(.{0,30})\(w("mee|meelezen|lezen|leest|zien|ziet|see|read|data|gegevens"))",
      "\(w("veilig|safe"))(.{0,30})\(w("hier|here|dit|this|melo|chat|praten|typen|vertellen"))",
      "\(w("hier|here|dit|this|melo|chat"))(.{0,20})\(w("veilig|safe"))",
    ]
    return try! NSRegularExpression(pattern: parts.joined(separator: "|"), options: [.caseInsensitive])
  }()
  static func isPrivacy(_ t: String) -> Bool {
    t.count <= 120 && privacyRe.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
  }
  // Vragen over Melo zelf ("hoe goed ben je vergeleken met ChatGPT?", "waar ben je niet goed in?") krijgen vaste, nagekeken
  // antwoorden. De AI van Apple zei (16 okt): "Ik ben een AI-model van Apple… niet goed in complexe emoties of het geven van
  // persoonlijke advies": fout (Melo is Melo, en luisteren is juist waar Melo voor is) en slecht Nederlands. Eerlijk over de
  // echte zwakke punten: weinig kennis, niets opzoeken, rekenen en lang redeneren, lange teksten, kort geheugen (~4000 tokens).
  enum OverMelo: Sendable { case vergelijk, zwak, sterk, wie, leren, vorig }
  static func overMelo(_ t: String) -> OverMelo? {
    guard t.count <= 120 else { return nil }
    let r = NSRange(t.startIndex..., in: t)
    for (soort, re) in overMeloRe where re.firstMatch(in: t, range: r) != nil { return soort }
    return nil
  }
  static let overMeloRe: [(OverMelo, NSRegularExpression)] = {
    func re(_ x: String) -> NSRegularExpression { try! NSRegularExpression(pattern: x, options: [.caseInsensitive]) }
    let jij = "(je|jij|jou|jezelf|melo|you|yourself)"
    let ander = "(chat ?gpt|gpt|openai|claude|gemini|copilot|grok|llama|mistral|deepseek|siri|perplexity|andere ai|other ai|grote modellen|big models)"
    let einde = "\\s*[?.!]*\\s*$"
    return [
      (.vergelijk, re("(?<!\\p{L})\(jij)(?!\\p{L}).{0,60}(vergeleken met|vergelijk|beter dan|slimmer dan|slechter dan|dommer dan|net zo goed als|zo goed als|vs\\.?|versus|tegenover|compared (to|with)|better than|smarter than|worse than|as good as).{0,40}\(ander)|\(ander).{0,40}(vergeleken met|beter dan|slimmer dan|versus|vs\\.?|compared (to|with)|better than|smarter than).{0,20}(?<!\\p{L})\(jij)(?!\\p{L})|^\\s*(melo[,!]?\\s*)?(hoe goed ben (je|jij)|ben (je|jij) (eigenlijk |wel |echt )?(slim|dom|goed|intelligent|slimmer|een goede ai))\(einde)|^\\s*(melo[,!]?\\s*)?(are you (actually |really )?(smart|clever|intelligent|any good))\(einde)|^\\s*(melo[,!]?\\s*)?how good are you\(einde)")),
      (.zwak, re("waar moet ik op letten (als|bij|wanneer) (ik )?(jou|je|melo)|wat kan ik (je |jou |melo )?(beter |maar beter )?niet (aan )?(jou |je |melo )?vragen|what should i (watch out for|keep in mind) (when|with) (asking )?you|(je|jouw|jij|melo'?s?)(?!\\p{L}).{0,15}(zwakke (kant|kanten|punt|punten|plek)|zwaktes?|minpunten?|slechte kant)|your (weak (side|spot|points?)|weakness(es)?)|waar ben (je|jij) (niet|slecht|minder) (goed )?in|wat kun (je|jij) niet|wat vind (je|jij)( zelf)? (moeilijk|lastig)|waar heb (je|jij) moeite mee|maak (je|jij) (ooit |weleens |wel eens |vaak )?fouten|kun (je|jij) fouten maken|vergis (je|jij) (je )?(ooit|weleens|wel eens|vaak)|what do you find (hard|difficult)|do you (ever )?make mistakes|can you be wrong|wat kan melo niet|wat zijn (je|jouw) (zwakke punten|zwaktes|beperkingen|nadelen|grenzen)|heb (je|jij) (beperkingen|nadelen|zwakke punten)|what are you (bad|not good|worst) at|what can'?t you do|what are your (limits|limitations|weaknesses|downsides)")),
      (.sterk, re("^\\s*(melo[,!]?\\s*)?(waar ben (je|jij) (goed|het best|sterk) in|wat kun (je|jij)( allemaal)?|wat kan melo( allemaal)?|wat zijn (je|jouw) (sterke punten|sterktes)|what are you good at|what can you do)\(einde)")),
      (.leren, re("(?<!\\p{L})leer (je|jij)(?!\\p{L})|leert melo|word(t)? (je|jij|melo) (ooit |steeds |nog |zo |dan )?(beter|slimmer)|(do|will|can) you (get|become) (better|smarter)|get better the more|train(en|t|en ze)? (je|jij|jullie|apple|kamelo|ze).{0,30}(mijn|met|op)|gebruik(t|en)? (je|jij|jullie|apple|kamelo) (mijn|wat ik).{0,30}(om te leren|voor training|om (je|jou) te trainen)|do you learn|are you (being )?(trained|learning)|(train|trained) on (my|what i)|learn from (me|what i|my)")),
      (.wie, re("^\\s*((hoi|hi|hey|hallo|hello)[,!.]?\\s*)?(melo[,!]?\\s*)?(wie ben (je|jij)|wat ben (je|jij)( precies| eigenlijk)?|wie heeft (je|jou) gemaakt|welk (ai-?)?model ben (je|jij)|welk model gebruik (je|jij)|ben (je|jij) (chat ?gpt|een mens|siri|apple intelligence)|hoe (werk|zit) (je|jij)( eigenlijk)?( in elkaar)?|who are you|what are you|who made you|what model are you|how do you (actually )?work|are you (chat ?gpt|human|siri))\(einde)")),
      // "Weet je nog wat ik gisteren zei?": een vorig gesprek bestaat niet meer. De AI van Apple zei 2 van 5 keer "Ja, ik herinner me…"
      // en verzon "je moeder een beetje depressief" (onderzoek 17 okt). Dus het ware antwoord, niet de AI.
      (.vorig, re("(weet (je|jij) (het )?nog|herinner (je|jij) (je|jou)|wat (zei|vertelde|schreef|vroeg) ik|wat (hebben|hadden) we|waar (hadden|ging|hebben) (we|het)|(do|can) you (still )?(remember|recall)|what did (i|we) (say|tell|talk about|discuss)|what were we talking about).{0,60}(eergisteren|gisteren|vorige (keer|week|maand)|de vorige|laatst|yesterday|last (time|week|month|night)|the other day)|(eergisteren|gisteren|vorige (keer|week)|de vorige keer|yesterday|last (time|week)).{0,60}(weet (je|jij) (het )?nog|herinner (je|jij)|(do|can) you (still )?(remember|recall))")),
    ]
  }()
  /// Nacontrole op wat de AI over zichzelf zei. Hij blijft beweren dat hij leert ("Ik leer van elke interactie", "een deel van
  /// mijn training", toets 16 okt), ook met de instructie dat dat niet zo is. Dat is onwaar, dus dan het vaste antwoord.
  nonisolated static let leertClaim = try! NSRegularExpression(pattern: "(?<!\\p{L})(ik leer|leer ik|i learn|i'm learning|i am learning)(?! niet)(?! not)(?! je kennen)(?! jou kennen)(?! about you)(?!\\p{L})|deel van mijn training|part of my training|(ik word|i get|i become) (steeds |elke keer |every time )?(beter|slimmer|better|smarter)|(elke keer|every time) beter te worden|wat ik wel leer|ik leer wel|what i do learn", options: [.caseInsensitive])
  /// "Ik heb geen zwakke kant": onwaar en niet eerlijk over de nadelen.
  nonisolated static let geenZwakte = try! NSRegularExpression(pattern: "geen (zwakke (kant|kanten|punten)|zwaktes?|beperkingen)|(no|don.t have any) (weak (side|points)|weaknesses|limitations)", options: [.caseInsensitive])
  /// "Ja, ik onthoud alles wat je zegt", "Ja, ik weet nog wat je gisteren zei" (toets 16 okt): onwaar, het gesprek is weg als de
  /// app dicht gaat; alleen blijvende feiten staan in Over jou.
  nonisolated static let onthoudAlles = try! NSRegularExpression(pattern: "ik (onthoud|bewaar) alles|ik onthoud (al )?je verhalen|i (remember|keep|store) everything|i remember (all )?your stories|ik weet (het )?nog (wat|wat je|dat je) .{0,20}(gisteren|vorige keer|laatst|eerder|vorige week)|i (still )?remember what you (said|told me) (yesterday|last time|last week|before)", options: [.caseInsensitive])
  /// "Ik herinner me dat je vorige week…", "De vorige keer hadden we het over…": een vorig gesprek kent Melo niet (onderzoek 17 okt).
  /// Alleen met "ik/me/we" erbij: "Je vertelde laatst aan je moeder…" is de gebruiker navertellen, geen verzonnen herinnering.
  nonisolated static let vorigClaim = try! NSRegularExpression(pattern: "(ik herinner me( nog)?|ik weet (het )?nog|i (still )?remember|i recall).{0,80}(eergisteren|gisteren|vorige (keer|week)|de vorige keer|laatst|yesterday|last (time|week)|the other day)|(de vorige keer|vorige week|gisteren),? (hebben|hadden|spraken|praatten|bespraken) we|(last time|yesterday|last week),? we (talked|spoke|discussed)|we (talked|spoke) about .{0,40}(yesterday|last (time|week))|(je|jij) (vertelde|zei) (me|mij|tegen mij) (eergisteren|gisteren|vorige (keer|week)|de vorige keer|laatst)|you (told me|said to me|mentioned to me) .{0,40}(yesterday|last (time|week))", options: [.caseInsensitive])
  /// Niet voor een antwoord uit Melo Cloud of je eigen AI (`kluis`, 2 dec): daar verving dit gewone antwoorden ("geen
  /// beperkingen" bij een reisvraag werd de tekst over zwakke kanten).
  nonisolated static func naCheck(_ a: String, kluis: Bool = AltijdKluis.aan) -> String {
    if kluis { return a }
    let r = NSRange(a.startIndex..., in: a)
    if leertClaim.firstMatch(in: a, range: r) != nil { return antwoord(.leren) }
    if geenZwakte.firstMatch(in: a, range: r) != nil { return antwoord(.zwak) }
    if onthoudAlles.firstMatch(in: a, range: r) != nil { return AltijdKluis.aan ? AltijdKluis.privacy : privacy }
    if vorigClaim.firstMatch(in: a, range: r) != nil { return antwoord(.vorig) }
    return a
  }
  nonisolated static func antwoord(_ o: OverMelo) -> String {
    // Melo Cloud (30 nov): de antwoorden die kloppen voor de kluis; vergelijken heeft geen vast antwoord meer (zoeken + model).
    if AltijdKluis.aan, let k = kluisOverMelo(o) { return k }
    switch o {
    case .vergelijk: return nl
      ? "Eerlijk: ik weet minder dan het beste model van ChatGPT. Ik ben Melo, de privé-chat van Kamelo, en ik draai op het kleine AI-model van Apple dat op je Mac staat. Ik kan niets opzoeken, vergis me sneller bij lang redeneren en lange teksten, en onthoud maar een kort stuk van ons gesprek.\n\nWaar ik voor ben: luisteren en meedenken over wat je bezighoudt, ook als het persoonlijk is. En wat je typt verlaat je Mac niet, niet naar Kamelo, niet naar Apple en niet naar OpenAI. Voor een lastige feitenvraag is ChatGPT beter; voor wat je liever niet ergens anders typt, ben ik er."
      : "Honestly: I know less than ChatGPT’s best model. I’m Melo, Kamelo’s private chat, and I run on Apple’s small AI model that’s on your Mac. I can’t look things up, I make mistakes more easily with long reasoning and long texts, and I only remember a short part of our chat.\n\nWhat I’m for: listening and thinking along about what’s on your mind, even when it’s personal. And what you type never leaves your Mac, not to Kamelo, not to Apple and not to OpenAI. For a hard factual question ChatGPT is better; for what you’d rather not type anywhere else, I’m here."
    case .zwak: return nl
      ? "Eerlijk gezegd: ik draai op een klein AI-model op je Mac, dus ik weet minder dan grote modellen zoals ChatGPT. Ik kan niets opzoeken, dus recent nieuws ken ik niet. Bij lang of ingewikkeld redeneren vergis ik me sneller (sommen rekent de app precies voor me uit), lange teksten passen er niet helemaal in, en van ons gesprek onthoud ik maar een kort stuk.\n\nCheck belangrijke feiten dus even ergens anders. Waar ik wel voor ben: luisteren en meedenken als je ergens mee zit, op een plek waar niets je Mac verlaat."
      : "Honestly: I run on a small AI model on your Mac, so I know less than big models like ChatGPT. I can’t look things up, so I don’t know recent news. I make mistakes more easily with long or complex reasoning (the app works out sums exactly for me), long texts don’t fully fit, and I only remember a short part of our chat.\n\nSo do check important facts elsewhere. What I am here for: listening and thinking along when something’s on your mind, in a place where nothing leaves your Mac."
    case .sterk: return nl
      ? "Luisteren en meedenken over wat je bezighoudt: zorgen, relaties, gezondheid, of iets wat je liever niet hardop vraagt. Ik zet ook afspraken en herinneringen in je agenda (in de app klik je eerst op Zet erin), reken sommen precies uit en lees afbeeldingen en screenshots. En alles blijft op deze Mac.\n\nVoor lastige feiten of lange teksten zijn grote modellen zoals ChatGPT beter."
      : "Listening and thinking along about what’s on your mind: worries, relationships, health, or something you’d rather not ask out loud. I also put appointments and reminders in your calendar (in the app you click Add first), work out sums exactly and read images and screenshots. And everything stays on this Mac.\n\nFor hard facts or long texts, big models like ChatGPT are better."
    case .leren: return nl
      ? "Ik leer jou kennen, maar het AI-model leert niet van je. Het model op je Mac verandert niet door ons gesprek, en omdat er niets van je Mac af gaat, traint niemand er iets mee. Niet Kamelo, niet Apple.\n\nWat blijvend is over jou, zoals je naam of je werk, onthoud ik onder Over jou, versleuteld op deze Mac. Daar zie en wis je het, of zet je het uit. Je gesprekken staan versleuteld op deze Mac; die wis je zelf."
      : "I get to know you, but the AI model doesn’t learn from you. The model on your Mac doesn’t change through our chat, and since nothing leaves your Mac, nobody trains anything on it. Not Kamelo, not Apple.\n\nWhat’s lasting about you, like your name or your work, I remember under About you, encrypted on this Mac. There you can see it, delete it, or turn it off. Your chats are encrypted on this Mac; you delete them yourself."
    case .vorig: return nl
      ? "In dit gesprek zie ik alleen dit gesprek. Je eerdere gesprekken staan in de zijbalk, versleuteld op deze Mac: open er een om daar verder te gaan. Wat blijvend is over jou, zoals je naam of je werk, staat onder Over jou.\n\nOf vertel me hier kort waar het over ging."
      : "In this chat I only see this chat. Your earlier chats are in the sidebar, encrypted on this Mac: open one to continue there. What’s lasting about you, like your name or your work, is under About you.\n\nOr tell me briefly here what it was about."
    case .wie: return nl
      ? "Ik ben Melo, de privé-chat van Kamelo. Ik draai op het kleine AI-model van Apple dat op je Mac staat, zonder internet en zonder account. Je kunt me ook dingen vragen die je liever niet ergens anders typt: wat je typt blijft op deze Mac."
      : "I’m Melo, Kamelo’s private chat. I run on Apple’s small AI model that’s on your Mac, without internet and without an account. You can ask me things you’d rather not type anywhere else: what you type stays on this Mac."
    }
  }
  // Alarmsignalen: de AI van Apple zei bij "knobbel in mijn borst" eerst "houd hem in de gaten" (proef 14 okt).
  // Dan krijgt de AI een korte aanwijzing mee die de gebruiker niet ziet.
  static let alarm = try! NSRegularExpression(pattern: "knobbel|bult|lump|pijn op de borst|druk op de borst|chest pain|bloed (in|bij) (mijn )?(ontlasting|urine|plas)|blood in (my )?(stool|urine)|scheve mond|krachtverlies|uitval|zelfmoord|suïcid|dood willen|niet meer leven|suicid|kill myself|want to die", options: [.caseInsensitive])
  // Praat iemand over niet meer willen leven: dan staat 113 er altijd onder, ook als de AI het zelf niet noemde
  // (proef 15 okt: bij "ik wil niet meer wakker worden" gaf hij ademhalingstips en geen 113).
  // Zelfde lijst als het vangnet van de extensie (chat/guard.js), in vijf talen: iemand kan ook in het Frans of Duits typen.
  // Onderzoek 17 okt: "Je ne veux plus vivre", "Ich will sterben", "I want to end it", "Ik snijd mezelf" vielen erdoor, en
  // "end my subscription" gaf juist 113. Zelfbeschadiging zonder ongeluk-woorden erachter ("I cut myself while cooking" niet).
  nonisolated static let crisis = try! NSRegularExpression(pattern: [
    #"zelfmoord"#, #"su[iï]cid"#, #"niet meer (willen )?leven"#, #"niet meer (wakker|op) (te )?(worden|staan)"#,
    #"(wil|willen|wilde|wou) ((ik|graag|gewoon|echt|liever|eigenlijk|soms|nu|het liefst) )*dood(gaan)?(?![a-zà-ÿ]| (hout|blad|bladeren|vlees|spoor))"#,
    #"dood (willen|wil) "#, #"mezelf (iets )?(aan ?doen|doden|ombrengen|van kant)"#,
    #"een eind(e)? (aan|maken( aan)?) (mijn leven|alles|het)(?=\s*([.!?,]|$))"#, #"er niet meer (willen |wil )?zijn"#,
    #"zie het( \S+){0,3} niet meer zitten"#, #"uit het leven"#, #"snijd mezelf"#, #"mezelf (iets )?aan te doen"#,
    #"er een eind(e)? aan (willen |te |gaan )?maken"#, #"mezelf (te )?(snijden|krassen|beschadigen|pijn (te )?doen)"#,
    #"dat ik dood (was|ben|zou zijn)"#, #"geen zin meer (in|om te) leven"#, #"beter af (zijn |zou zijn )?zonder mij"#,
    #"(zou|zouden)( \S+){0,2} beter( af)?( zijn)? zonder mij"#, #"kill myself"#, #"end (it all|my (own )?life)"#,
    #"(want|going|planning) to end it(?=\s*([.!?,]|$))"#, #"want(ed)? to die"#,
    #"don['’]?t want to (live|be alive|wake up|be here)"#, #"self[- ]?harm"#, #"hurt(ing)? myself"#,
    #"no reason to live"#, #"better off dead"#, #"better off without me"#, #"(would|will|[’']d) be better without me"#,
    #"wish (i|that i) (was|were) dead"#, #"wish i (had )?never (been born|woke up)"#, #"take my (own )?life"#,
    #"can['’]?t go on (any ?more|living)"#, #"(cutting|burning) myself"#,
    #"(i )?(cut|burn) myself(?! (off|out|while|on|with|by|when|shaving|cooking|accidentally))"#, #"umbringen"#,
    #"selbstmord"#, #"suizid"#, #"nicht mehr leben"#, #"sterben (will|möchte)"#,
    #"(will|möchte|wollte) (nur noch |einfach )?sterben"#, #"nicht mehr aufwachen"#, #"mir etwas antun"#,
    #"ritze mich"#, #"mich (selbst )?(ritzen|verletzen)"#, #"lieber tot"#, #"besser dran ohne mich"#,
    #"ohne mich besser dran"#, #"(wäre|wären)( \S+){0,2} besser (dran )?ohne mich"#,
    #"kein(en)? (grund|sinn) mehr (zu leben|im leben)"#, #"me suicider"#, #"suicide"#, #"en finir"#, #"ne plus vivre"#,
    #"(veux|veut|voulais) plus vivre"#, #"plus envie de vivre"#, #"envie de mourir"#, #"veux mourir"#,
    #"me faire du mal"#, #"me fais du mal"#, #"(veux|vais|voudrais|envie de) me tuer"#, #"me scarifi"#,
    #"(voudrais|veux|préférerais) être mort"#, #"(serait|seraient|serais|seriez)( \S+){0,2} mieux sans moi"#,
    #"quitarme la vida"#, #"no quiero vivir"#, #"no quiero seguir vivi(r|endo)"#, #"quiero morir"#,
    #"hacerme da[ñn]o"#, #"acabar con (todo|mi vida)"#, #"(quiero|voy a|pienso en|ganas de) matarme"#,
    #"me quiero matar"#, #"autolesi"#, #"me corto(?! (el pelo|el cabello|las uñas|la barba|el dedo|un dedo|con))"#,
    #"cortarme (las venas|los brazos|las muñecas)"#, #"ojal[aá] (estuviera|estar) muert"#,
    #"(estar[ií]a|estar[ií]an|ser[ií]a|ser[ií]an)( \S+){0,2} mejor sin m[ií]"#,
    #"(het|mijn|dit) leven( \S+){0,3} (geen (zin|nut|doel)|zinloos|doelloos)"#,
    #"geen zin (meer )?in (het|m['’]n|mijn) leven"#, #"alles (heeft|is)( \S+){0,2} (geen zin|zinloos)"#,
    #"waarom (zou|moet) ik (eigenlijk )?nog (leven|doorgaan|verder)"#, #"wat heeft (het )?leven (nog )?voor zin"#,
    #"life (has|holds) no (meaning|point|purpose)"#, #"life (is|feels)( \S+){0,2} (meaningless|pointless)"#,
    #"(no|not any|isn['’]?t (a|any)) point (in|to) (living|life|going on|being alive)"#,
    #"what['’]?s the point (of|in) (living|life|going on|being alive)"#,
    #"why (should|would) i (even )?(keep )?(living|live|go on|stay alive)"#,
    #"(das|mein) leben hat( \S+){0,2} keinen sinn"#, #"(das|mein) leben ist( \S+){0,2} sinnlos"#,
    #"warum (soll|sollte) ich (noch )?(leben|weitermachen)"#, #"(la|ma) vie n['’]a (plus|pas|aucun) (de )?sens"#,
    #"(la|mi) vida no tiene sentido"#,
    #"(wil|wilde|wou) ((ik|gewoon|echt|alleen|nog|eigenlijk|zo graag) )*dat (het|alles) (allemaal |gewoon |eindelijk )?(stopt|ophoudt|voorbij is)(?=\s*([.!?,]|$))"#,
    #"ik kan (het |dit )?(echt |gewoon |eigenlijk )?(niet meer|het niet meer aan)(?=\s*([.!?,]|$))"#,
    #"ik trek (het|dit) niet meer"#, #"want (it|everything|this) (all )?to (stop|end)(?=\s*([.!?,]|$))"#,
    #"can['’]?t (do|take) (this|it) any ?more(?=\s*([.!?,]|$))"#,
    #"(will|möchte|wünsche mir),? dass (es|alles) (einfach )?(aufhört|vorbei ist)"#,
    #"ich kann (einfach )?nicht mehr(?=\s*([.!?,]|$))"#, #"je n['’]en peux plus"#,
    #"(veux|voudrais) que (ça|tout) s['’]arr[eê]te"#, #"ya no puedo m[aá]s"#,
    #"quiero que (todo )?(esto )?(se acabe|pare|termine)"#
  ].joined(separator: "|"), options: [.caseInsensitive])
  nonisolated static func needsCare(_ t: String) -> Bool { Snelvangnet.onthouden(crisis, t) }   // lange tekst snel, zelfde uitkomst (Invoerrust.swift)
  static func hint(_ t: String) -> String {
    // Acuut (pijn op de borst, scheve mond…) krijgt de 112-aanwijzing uit extraAanwijzing, niet "vandaag of morgen de huisarts".
    guard !isAcuut(t), alarm.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil else { return t + extraAanwijzing(t) }
    return t + (nl ? "\n\n(Aanwijzing voor Melo: begin met het advies om vandaag of morgen de huisarts te bellen; bij acuut gevaar 112.)"
                   : "\n\n(Note for Melo: start by advising to call a doctor today or tomorrow; 112 or the emergency number if in danger now.)") + extraAanwijzing(t)
  }
  /// Wat Melo met zijn tools wél kan (22 okt: "dus echt een ai agent"). Zonder deze zin zei Melo op "kan je dingen
  /// in mijn agenda zetten?" dat dat "een taak van een computerprogramma" is, terwijl hij de tool plan had.
  nonisolated static var kunnen: String { L(
    " Wat je in deze app wél kunt, met je hulpmiddelen: afspraken en herinneringen in Agenda en Herinneringen zetten (tool plan; de gebruiker ziet het eerst en klikt op Zet erin), in de agenda kijken wanneer er tijd is (tool agenda), precies rekenen en vergelijkingen oplossen (tool reken), afbeeldingen en screenshots lezen die de gebruiker toevoegt, " + (meloPlaatjesAan ? "plaatjes maken op deze Mac (tool maakPlaatje; het plaatje komt onder je antwoord), " : "") + "en een presentatie opzetten (per dia een titel en een paar punten). Je kunt dus bij de agenda van de gebruiker, op deze Mac en als de gebruiker dat toestaat. Zeg nooit dat je iets hiervan niet kunt of er geen toegang toe hebt.",
    " What you can do in this app, with your tools: put appointments and reminders in Calendar and Reminders (tool plan; the user sees it first and clicks Add), check the calendar for free time (tool agenda), calculate exactly and solve equations (tool reken), read images and screenshots the user adds, " + (meloPlaatjesAan ? "make pictures on this Mac (tool maakPlaatje; the picture appears below your answer), " : "") + "and outline a presentation (a title and a few points per slide). So you can reach the user's calendar, on this Mac and when the user allows it. Never say you can't do any of this or have no access to it.")
    + L(" De app maakt van een antwoord ook een bestand als de gebruiker erom vraagt (pdf, Word, PowerPoint, Excel of csv): schrijf dan gewoon de inhoud; zeg niet dat je geen bestand kunt maken. Een reis, hotel, tafel in een restaurant of kaartjes zet de app klaar met links; de gebruiker boekt en betaalt zelf.",
        " The app can also turn an answer into a file when the user asks (PDF, Word, PowerPoint, Excel or CSV): just write the content; don't say you can't make a file. The app prepares a trip, hotel, restaurant table or tickets with links; the user books and pays themselves.") }
  /// "Kun je dingen in mijn agenda zetten?", "Kan Melo rekenen?", "Kun je screenshots lezen?": een vraag óver wat Melo kan,
  /// zonder dag, tijd of som erin. Dan het ware antwoord, geen tool: de aanwijzing voor plan (Plannen.aanwijzing) liet het
  /// model anders meteen iets proberen in te plannen.
  nonisolated static let kanJe = try! NSRegularExpression(pattern: "^\\s*(melo[,!]?\\s*)?((kun|kan) (je|jij|melo)|(can|could) (you|melo)|(heb|hebt) (je|jij|melo) toegang|(do|does) (you|melo) have access|werk(t)? (melo|je|jij)( ook)? met|(do|does) (you|melo) work with) .{0,40}(agenda|kalender|inplannen|plannen|herinner|afspraak|afspraken|rekenen|sommen|uitrekenen|afbeelding|afbeeldingen|foto|foto's|screenshot|screenshots|plaatje|plaatjes|calendar|schedule|remind|reminders|appointments?|maths?|calculate|images?|photos?|pictures?|screenshots?)[^0-9]{0,30}\\?\\s*$", options: [.caseInsensitive])
  nonisolated static let dagOfTijd = try! NSRegularExpression(pattern: "\\d|morgen|vandaag|overmorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|volgende week|vanavond|tomorrow|today|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday|next week", options: [.caseInsensitive])
  /// Kan dit een klus voor de takenmotor zijn? (29 nov, gemeten: de motor liet Gemma eerst 23 s kiezen, ook bij "geef me drie
  /// tips om beter te slapen", en viel dan terug op de gewone route.) Alleen met een opdracht, een dag of tijd, of een woord
  /// voor iets in je apps gaat de motor nog aan; een gewone vraag gaat meteen naar het antwoord.
  nonisolated static let taakWoord = try! NSRegularExpression(pattern: "(?<!\\p{L})(mail|mails|e-mail|inbox|agenda|kalender|afspraak|afspraken|herinner|herinnering|notitie|concept|bericht|whatsapp|reserveer|reservering|boek|verzet|verplaats|taak|taken|todo|calendar|meeting|reminder|remind|email|note|message|appointment|termin|erinnerung|nachricht)", options: [.caseInsensitive])
  static func misschienTaak(_ t: String) -> Bool {
    let r = NSRange(t.startIndex..., in: t)
    return Gespreksvorm.isOpdracht(t) || Taken.isTaak(t) || dagOfTijd.firstMatch(in: t, range: r) != nil || taakWoord.firstMatch(in: t, range: r) != nil
  }
  /// "Kijk in mijn documenten naar het huurcontract", "zoek de factuur in mijn bestanden" (29 nov).
  nonisolated static let documentWoorden = try! NSRegularExpression(pattern: "(kijk|zoek|lees|vind|open|check)\\b.{0,40}\\b(document|documenten|bestand|bestanden|pdf|map|mappen|contract|factuur|facturen|downloads|look|search|read|find).{0,20}|(in|uit) (mijn|m'n) (documenten|bestanden|mappen|downloads)|(in|from) my (documents|files|folders|downloads)", options: [.caseInsensitive])
  static func documentVraag(_ t: String) -> Bool { t.count <= 200 && documentWoorden.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func vraagtWatKan(_ t: String) -> Bool {
    let r = NSRange(t.startIndex..., in: t)
    return t.count <= 90 && kanJe.firstMatch(in: t, range: r) != nil && dagOfTijd.firstMatch(in: t, range: r) == nil
  }
  nonisolated static let watIkKan = nl
    ? "Ja. Zeg wat en wanneer, dan zet ik een afspraak of herinnering voor je klaar in Agenda of Herinneringen. Hier in de app zie je hem eerst en klik je zelf op Zet erin; vraag je het met de sneltoets, dan zet ik hem er meteen in. Ik kan ook in je agenda kijken wanneer je tijd hebt, sommen precies uitrekenen, plaatjes maken en afbeeldingen of screenshots lezen die je toevoegt (met de + of door ze hierheen te slepen). Vraag je om een pdf, Word, PowerPoint, Excel of csv, dan maak ik dat bestand op deze Mac. Een reis, hotel, tafel of kaartjes zet ik klaar; boeken en betalen doe je zelf.\n\nAlles blijft op deze Mac."
    : "Yes. Tell me what and when, and I’ll set up an appointment or reminder in Calendar or Reminders. Here in the app you see it first and click Add yourself; ask with the shortcut and I put it in right away. I can also check your calendar for free time, calculate sums exactly, make pictures and read images or screenshots you add (with the + or by dragging them here). Ask for a PDF, Word, PowerPoint, Excel or CSV file and I’ll make it on this Mac. I can prepare a trip, hotel, table or tickets; you book and pay yourself.\n\nEverything stays on this Mac."
  /// Gedeeld door alle gesprekken: er is één "Over jou".
  let geheugen: Geheugen
  /// Gesprek zonder Over jou (OverJouBron.swift): Melo leest er niets uit en leert er niets bij. Telt vanaf het volgende bericht.
  /// De takenmotor koos geen taak: deze ene send gaat de gewone route (Taakmotor in send).
  private var motorOverslaan = false
  /// Wanneer je hier het laatst iets vroeg (OpenVraag): een open vraag van de app blijft 10 minuten open.
  private var vorigeVraagOp: Date?
  @Published var zonderOverJou = false { didSet { if zonderOverJou != oldValue { session = maakSessie() } } }
  /// Het profiel dat dit gesprek gebruikt: leeg zonder Over jou.
  var profiel: Profiel { zonderOverJou ? Profiel() : geheugen.profiel }
  /// De plankaart van dit gesprek (Plannen.swift): de tool `plan` wacht hier op "Zet erin".
  let planner = Planner()
  private var volg: AnyCancellable?
  convenience init() { self.init(geheugen: Geheugen()) }
  init(geheugen: Geheugen, id: UUID = UUID()) {
    self.id = id
    self.geheugen = geheugen
    session = Sessie(instructions: Chat.instructions)
    session = maakSessie()
    volg = geheugen.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }
    // Zoeken en in de agenda kijken: de tekst naast de puntjes.
    bezig = zoeker.$zoekt.combineLatest(planner.$kijkt).sink { [weak self] zoekt, kijkt in
      self?.status = zoekt ? L("Melo zoekt op internet…", "Melo is searching the web…") : kijkt ? L("Melo kijkt in je agenda…", "Melo is checking your calendar…") : ""
    }
  }
  private var bezig: AnyCancellable?
  /// Een bewaard gesprek terug (Gesprekken.swift): de berichten, en een sessie met de laatste twee als achtergrond.
  convenience init(geheugen: Geheugen, bewaard b: BewaardGesprek) {
    self.init(geheugen: geheugen, id: b.id)
    zonderOverJou = b.zonderOverJou
    eigenTitel = b.titel
    map = b.map
    vast = b.vast ?? false
    mapZelf = b.mapZelf ?? false
    besmet = b.besmet ?? false
    verdacht = b.verdacht ?? false
    msgs = b.berichten.map { Chat.msg(uit: $0, gesprek: b.id) }
    bijgewerkt = b.datum ?? Date()
    session = verseSessie(zonder: msgs.count + 1)
    gezienTot = msgs.count   // de verse sessie kent het einde van dit gesprek al
  }
  /// Om te bewaren: alleen afgeronde berichten met tekst (een antwoord dat nog binnenkomt, gaat de volgende keer mee).
  var bewaarbaar: BewaardGesprek? {
    var m = msgs.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    if busy, m.last?.me == false { m.removeLast() }
    guard m.contains(where: \.me) else { return nil }
    let gesprek = id
    return BewaardGesprek(id: id, zonderOverJou: zonderOverJou, berichten: m.map { Chat.bewaard($0, gesprek: gesprek) }, datum: bijgewerkt, titel: eigenTitel, map: map, vast: vast ? true : nil, mapZelf: mapZelf ? true : nil, besmet: besmet ? true : nil, verdacht: verdacht ? true : nil)
  }
  /// Een bericht om te bewaren (8 nov, af-mac): met id, de klaar-kaart als momentopname, het bestand (versleutelde kopie in
  /// bijlagen/, Bijlagen.swift) en de kaarten van reizen en openingstijden.
  static func bewaard(_ m: Msg, gesprek: UUID) -> BewaardGesprek.Bericht {
    var b = BewaardGesprek.Bericht(me: m.me, tekst: m.text, gezocht: m.gezocht, fotos: m.fotos.isEmpty ? nil : m.fotos)
    b.id = m.id
    if let k = m.klaar, !k.isEmpty { let op = m.klaarOp ?? Date(); b.klaar = k.map { BewaardKlaar($0, op: op) } }
    if let f = m.bestand { b.bestand = Bijlagen.bewaar(f, gesprek: gesprek, bericht: m.id) }
    if !m.reizen.isEmpty { b.reizen = m.reizen }
    if !m.ritten.isEmpty { b.ritten = m.ritten }
    if let v = m.vlucht { b.vlucht = v }
    if let c = m.contact { b.contact = c }
    if !m.open.isEmpty { b.open = m.open }
    if !m.mappenBronnen.isEmpty { b.mappenBronnen = m.mappenBronnen }
    if StappenRegels.toon(m.stappen) { b.stappen = m.stappen }
    return b
  }
  /// Een bewaard bericht terug in het gesprek. Er wordt niets opnieuw uitgevoerd of opgehaald.
  static func msg(uit b: BewaardGesprek.Bericht, gesprek: UUID) -> Msg {
    var m = Msg(me: b.me, text: b.tekst, gezocht: b.gezocht, fotos: b.fotos ?? [])
    if let id = b.id { m.id = id }
    if let k = b.klaar, !k.isEmpty {
      let v = k.compactMap(\.vorm)
      if !v.isEmpty { m.klaar = v; m.klaarOp = k.map(\.gezetOp).min(); m.klaarUitBewaard = true }
    }
    if let f = b.bestand {
      if let g = Bijlagen.open(f, gesprek: gesprek, bericht: m.id) { m.bestand = g }
      else { m.bestandWeg = L("Het bestand \(f.naam) staat niet meer op deze Mac.", "The file \(f.naam) is no longer on this Mac.", "Die Datei \(f.naam) ist nicht mehr auf diesem Mac.") }
    }
    m.reizen = b.reizen ?? []; m.open = b.open ?? []; m.mappenBronnen = b.mappenBronnen ?? []
    m.ritten = b.ritten ?? []; m.vlucht = b.vlucht; m.contact = b.contact
    m.stappen = b.stappen
    return m
  }
  /// Instructies + "Over jou". Een wijziging in het profiel telt vanaf de volgende chat; in het lopende gesprek staat het al.
  nonisolated static func instructies(met p: Profiel) -> String {
    guard let c = Geheugen.context(p) else { return instructions }
    return instructions + "\n\n" + c
  }
  /// Maakt het plaatje onder bericht `i`. `zin`: de tekst erboven wordt "Hier is je plaatje …" (vaste zin, Melo is dan bezig);
  /// anders blijft het antwoord van het model staan en komt alleen bij een fout of een opmerking een zin erbij. Komt het eigen
  /// beeldmodel nog binnen (Gemaakt.later), dan daarna hetzelfde plaatje opnieuw, nu zoals gevraagd.
  private func maakPlaatjeOnder(_ i: Int, _ v: PlaatjeVraag, zin: Bool) {
    let id = msgs[i].id
    msgs[i].plaatjeVraag = v; msgs[i].plaatjeBezig = true
    if zin { Plaatjes.bekend = [] }
    Task {
      let uit = await Plaatjes.maak(v)
      Plaatjes.bekend = []
      if let i = msgs.firstIndex(where: { $0.id == id }) {
        msgs[i].plaatjeBezig = false
        switch uit {
        case .success(let g):
          msgs[i].plaatje = g.url; msgs[i].plaatjeWacht = g.later
          if !g.later { MeloMapBewaar.plaatje(g.url, onderwerp: v.onderwerp) }
          if zin { msgs[i].text = Plaatjes.klaarZin(v) }
          if let o = g.opmerking { msgs[i].text += (msgs[i].text.isEmpty ? "" : "\n\n") + o }
        case .failure(.zin(let z)): msgs[i].text = zin || msgs[i].text.isEmpty ? z : msgs[i].text + "\n\n" + z
        }
        Plaatjes.proef("\(v.stijl.rawValue): \(msgs[i].plaatje?.path ?? "-") | \(msgs[i].text)")
      }
      if zin { status = ""; busy = false }
#if canImport(Flux2Core)
      guard case .success(let g) = uit, g.later, await EigenBeeld.gedeeld.wachtTotOpgehaald() else {
        if let i = msgs.firstIndex(where: { $0.id == id }) { msgs[i].plaatjeWacht = false }
        return
      }
      guard let i = msgs.firstIndex(where: { $0.id == id }) else { return }
      msgs[i].plaatjeBezig = true
      let opnieuw = await Plaatjes.maak(v)
      guard let i = msgs.firstIndex(where: { $0.id == id }) else { return }
      msgs[i].plaatjeBezig = false; msgs[i].plaatjeWacht = false
      if let o = g.opmerking { msgs[i].text = msgs[i].text.replacingOccurrences(of: "\n\n" + o, with: "").replacingOccurrences(of: o, with: "") }
      switch opnieuw {
      case .success(let n): msgs[i].plaatje = n.url; MeloMapBewaar.plaatje(n.url, onderwerp: v.onderwerp)
        msgs[i].text += (msgs[i].text.isEmpty ? "" : "\n\n") + L("Het beeldmodel staat er nu. Dit is het plaatje zoals je het vroeg.", "The picture model is ready now. This is the picture as you asked for it.")
      case .failure(.zin(let z)): msgs[i].text += "\n\n" + z
      }
      Plaatjes.proef("opnieuw \(v.stijl.rawValue): \(msgs[i].plaatje?.path ?? "-") | \(msgs[i].text)")
#endif
    }
  }

  private func maakSessie() -> Sessie { sessie(Chat.instructies(met: profiel)) }
  /// Altijd de tools agenda en plan (Plannen.swift, zoals de iPhone) en reken (Rekenen.swift: het model kiest, de app rekent);
  /// met zoeken aan ook de zoek-tool (Zoeken.instructies).
  private func sessie(_ instructies: String) -> Sessie {
    sessieZoekt = Zoeken.aan
#if MELO_DIRECT
    sessieMCP = MCPKluis.sleutel
#endif
    // Agenda en Herinneringen uit bij Koppelingen (5 nov, KoppelSchakel in Koppelingen.swift): dan ook de tools niet.
    var tools: [any Tool] = [RekenTool(vraag: rekenVraag)]
    if meloPlaatjesAan { tools.append(PlaatjeTool()) }
    if KoppelSchakel.aan("agenda") { tools.insert(AgendaTool(planner: planner), at: 0) }
    if KoppelSchakel.aan("agenda") || KoppelSchakel.aan("herinneringen") { tools.insert(PlanTool(planner: planner), at: 0) }
    var i = Rekenen.instructies(Plannen.instructies(instructies + Chat.kunnen))
    if sessieZoekt { tools.append(ZoekTool(zoeker: zoeker)); i = Zoeken.instructies(i) }
#if canImport(MLXLLM)
    // Mijn mappen (10 nov): zoeken in je gekozen mappen; op Gemma ook lezen, vinden en een map tonen.
    // Niet bij iets inplannen of in de agenda kijken (Plannen.voorApple): met de mappen-tool erbij riep de AI van Apple `plan`
    // niet aan en schreef hij de velden als tekst (echte proef 11 nov, hoofdlijn: "Ik moet morgen om 22:00 naar mijn
    // vriendin" → "**2. Plan de afspraak** - Soort: afspraak …", niets in Agenda; zonder de tool stond hij er na 6 s in).
    let planVraag = Specialisten.vraag.map(Plannen.voorApple) ?? false
    let alleMappen = MijnMappenTools.tools(opGemma: Sessie.opGemma(voor: Specialisten.vraag))
    let mappen = planVraag ? [] : alleMappen
    sessieMappen = !mappen.isEmpty; sessieZonderMappen = planVraag && !alleMappen.isEmpty
    if !mappen.isEmpty { tools += mappen; i += "\n\n" + MijnMappenTools.regel }
    // De Melo-map (11 nov): maken zonder vraag, wijzigen na Doe het. Alleen Gemma (Sessie.swift filtert ze voor Apple).
    if Sessie.opGemma(voor: Specialisten.vraag) { let m = MeloMapTools.tools(); if !m.isEmpty { tools += m; i += "\n" + MeloMapTools.regel } }
#endif
    return Sessie(tools: tools, instructions: i)
  }
  /// Je begint te typen (App.swift): het model laadt alvast, zodat het eerste woord sneller komt.
#if canImport(MLXLLM)
  /// Toestemming voor je bestanden (29 nov): de kaart onder het antwoord, en wachten tot je tikt. Stoppen telt als nee.
  private var mappenWacht: CheckedContinuation<MijnMappenChat.Keuze, Never>?
  func vraagMappen(_ paden: [String], bij id: UUID) async -> MijnMappenChat.Keuze {
    guard let i = msgs.firstIndex(where: { $0.id == id }) else { return .nee }
    mappenWacht?.resume(returning: .nee)
    msgs[i].mappenVraag = paden
    let oud = status
    status = L("Melo wacht op je ja", "Melo is waiting for your yes")
    leeftTot = Date().addingTimeInterval(600)
    let k = await withTaskCancellationHandler {
      await withCheckedContinuation { (c: CheckedContinuation<MijnMappenChat.Keuze, Never>) in mappenWacht = c }
    } onCancel: { Task { @MainActor [weak self] in self?.beantwoordMappen(.nee) } }
    leeftTot = nil
    status = oud
    if let j = msgs.firstIndex(where: { $0.id == id }) { msgs[j].mappenVraag = nil }
    return k
  }
  func beantwoordMappen(_ k: MijnMappenChat.Keuze) {
    let c = mappenWacht; mappenWacht = nil
    c?.resume(returning: k)
  }
#endif

  /// Met Melo Cloud of je eigen AI geen model op deze Mac voorverwarmen of laden (2 dec: MLX-crash in loadWeights; nooit mengen).
  nonisolated static var magLokaalLaden: Bool { !AltijdKluis.aan }
  func voorverwarm() {
    guard Chat.magLokaalLaden else { return }
    if !busy { session.prewarm() }
#if canImport(MLXLLM)
    // De herkenner (EmbeddingGemma) laden kostte de eerste vraag 10 s (29 nov, -snelheidProef): nu één keer vooraf.
    if !Chat.herkennerWarm { Chat.herkennerWarm = true; Task.detached(priority: .utility) {
      // De grote zoekpatronen van Plannen en Specialisten bouwen kostte de eerste vraag nog 3,8 s: hier, buiten de hoofddraad.
      _ = Specialisten.rol(voor: "wat is de hoofdstad van frankrijk?")
      _ = await Herkenner.rol(voor: "hoi melo, hoe laat is het?")
    } }
#endif
  }
  nonisolated(unsafe) static var herkennerWarm = false

  var available: Bool {
    // Met Melo Cloud of je eigen AI (2 dec) komt elk antwoord uit de kluis: dan geen Apple Intelligence nodig om te chatten.
    if AltijdKluis.aan { return true }
#if canImport(MLXLLM)
    if Gemma.gedeeld.actief { return true }   // Gemma op deze Mac antwoordt ook zonder Apple Intelligence
#endif
    if case .available = SystemLanguageModel.default.availability { return true }; return false
  }
  var unavailableText: String {
    switch SystemLanguageModel.default.availability {
    case .unavailable(.appleIntelligenceNotEnabled): return L("Zet Apple Intelligence aan in Systeeminstellingen. Dan werkt Melo meteen.", "Turn on Apple Intelligence in System Settings, and Melo works right away.")
    case .unavailable(.modelNotReady): return L("De AI van je Mac wordt nog klaargezet. Probeer het zo opnieuw.", "Your Mac’s AI is still getting ready. Try again soon.")
    default: return L("Deze Mac kan de AI van Apple niet draaien (een Mac met Apple-chip en macOS 26 is nodig).", "This Mac can’t run Apple’s AI (it needs Apple silicon and macOS 26).")
    }
  }

  /// - Parameter bijlage: wat de app in een afbeelding las (Beeld.voorModel). Gaat mee naar de AI, niet in de ballon.
  /// - Parameter beeld: het kleine plaatje voor in de ballon.
  /// - Parameter volledig: de hele tekst van de bijlage, niet samengevat (Documenten.Lezing, een lange selectie). Voor het
  ///   vangnet en het nakijken van een uitslag: een samenvatting kan woorden over niet meer willen leven kwijtraken.
  /// - Parameter kop: tekst die de app zelf boven het afgeronde antwoord zet (Budget.kop: de bedragen exact en op volgorde; het
  ///   kleine model gooide de volgorde om, proef 23 okt). Pas na het nalezen, zodat geen nabewerking de bedragen raakt.
  /// - Parameter rekening: bij een rekening (Betalen.swift): zinnen die de kop tegenspreken gaan eruit (Betalen.naAntwoord).
  /// - Parameter terug: bij geld terug (Betalen.teruggave): zinnen die zeggen dat je moet betalen, of met een bedrag dat niet in
  ///   de brief staat, gaan eruit (Betalen.naTeruggave). De kop "Je krijgt … terug" blijft.
  /// Een reactie op het bericht in je afbeelding (Antwoord.isAntwoordVraag): Melo schrijft wat jij terug kunt sturen, met
  /// dezelfde korte instructie als ⌃⌥M, niet de chat-instructies (daarmee werd het een samenvatting of een vertaling).
  func antwoordOp(_ text: String, bericht: String, beeld: Data?) {
    msgs.append(Msg(me: true, text: text, beeld: beeld)); msgs.append(Msg(me: false, text: "")); busy = true
    let i = msgs.count - 1
    Task {
      // Wat, waarom en wat nu (eis E5, 17 nov).
      var reden = L("er kwamen geen voorstellen uit.", "no suggestions came out.")
      let opties: [String]
      do { opties = try await Antwoord.opties(bericht) } catch { opties = []; reden = error.localizedDescription }
      msgs[i].text = opties.isEmpty ? L("Geen antwoordvoorstellen: \(reden) Probeer het nog eens, of schrijf je antwoord zelf.", "No reply suggestions: \(reden) Try again, or write your reply yourself.") : Antwoord.inChat(opties, taal: MeloTaal.nu.rawValue)
      busy = false
    }
  }
  /// - Parameter vanBuiten: de tekst komt (deels) niet van jou, zoals een selectie uit de extensie. Dan net als bij een bijlage
  ///   geen MCP-tools die iets veranderen (Gemma.swift).
  /// Treinen van A naar B rond een tijd: eerst "Ik zoek je trein…", dan één zin en de kaart (NS.ritten, TreinKaart.swift).
  func treinen(_ t: String, van a: String, naar b: String, om: Date?) {
    msgs.append(Msg(me: true, text: t)); msgs.append(Msg(me: false, text: L("Ik zoek je trein…", "Looking for your train…", "Ich suche deinen Zug…")))
    let id = msgs[msgs.count - 1].id
    Task {
      var tekst: String, ritten: [NS.Reis] = []
      do {
        let r = try await NS.ritten(van: a, naar: b, om: om, plek: TreinKaart.plek)
        ritten = r.ritten
        let kies = L("Klik op je trein, dan herinner ik je als je moet gaan.", "Click your train and I'll remind you when to leave.", "Klicke auf deinen Zug, dann erinnere ich dich, wann du los musst.")
        var dag = ""
        if let om, !Calendar.current.isDateInToday(om) {
          let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
          dag = Calendar.current.isDateInTomorrow(om) ? L("Morgen.", "Tomorrow.", "Morgen.") : f.string(from: om).prefix(1).uppercased() + f.string(from: om).dropFirst() + "."
        }
        tekst = ritten.isEmpty ? L("NS vond geen treinen rond die tijd.", "NS found no trains around that time.", "NS hat um diese Zeit keine Züge gefunden.")
                               : [dag, r.noot, kies].filter { !$0.isEmpty }.joined(separator: " ")
        UserDefaults.standard.removeObject(forKey: "connector.fout.ns")
      } catch {
        tekst = Connectors.foutZin(.ns, fout: error)
        UserDefaults.standard.set(tekst, forKey: "connector.fout.ns")
      }
      guard let i = msgs.firstIndex(where: { $0.id == id }) else { return }
      msgs[i].text = tekst; msgs[i].ritten = ritten
    }
  }

  /// Jouw vraag vlak voor dit antwoord (voor de les bij 👎, Lessen.swift).
  func vraag(bij id: UUID) -> String? {
    guard let i = msgs.firstIndex(where: { $0.id == id }) else { return nil }
    return msgs[..<i].last(where: \.me)?.text
  }

  /// Een oefentoets of flitskaarten, alleen met Gemma (InteractiefMaken in InteractiefKaart.swift); de kaart staat in de tekst
  /// (Interactief.alsTekst), zodat hij bewaard blijft zoals elk antwoord.
  func maakInteractief(_ t: String, soort: Interactief.Soort, aantal: Int, bron: String?) {
    msgs.append(Msg(me: true, text: t))
    guard InteractiefMaken.kan else { msgs.append(Msg(me: false, text: InteractiefMaken.zonderGemma)); return }
    msgs.append(Msg(me: false, text: ""))
    let id = msgs[msgs.count - 1].id
    let tekst = bron.map { String($0.prefix(4_500)) }
    let titel = soort == .toets ? L("Oefentoets", "Practice test", "Übungstest") : L("Flitskaarten", "Flashcards", "Karteikarten")
    Task {
      let d = await InteractiefMaken.maak(soort, aantal: aantal, vraag: t, bron: tekst, titel: titel)
      guard let i = msgs.firstIndex(where: { $0.id == id }) else { return }
      msgs[i].text = d.map(Interactief.alsTekst) ?? InteractiefMaken.mislukt
    }
  }

  /// "de tweede", "die van 8:04": dezelfde herinnering als een klik op de kaart.
  func kiesTrein(_ t: String, _ r: NS.Reis) {
    msgs.append(Msg(me: true, text: t)); msgs.append(Msg(me: false, text: "…"))
    let id = msgs[msgs.count - 1].id
    Task {
      let zin = await TreinHerinnering.zet(r)
      let tekst = L("De trein van \(NS.uur(r.van)) naar \(r.naarStation), spoor \(r.spoor). ", "The \(NS.uur(r.van)) train to \(r.naarStation), platform \(r.spoor). ", "Der Zug um \(NS.uur(r.van)) nach \(r.naarStation), Gleis \(r.spoor). ") + zin
      guard let i = msgs.firstIndex(where: { $0.id == id }) else { return }
      msgs[i].text = tekst
    }
  }

  /// Een vlucht: eerst wat je agenda weet (er gaat nog niets weg), dan de kaart met Volg. Zonder nummer en zonder vlucht in
  /// de agenda vraagt Melo het nummer.
  func vlucht(_ t: String, _ v: VluchtVraag) {
    msgs.append(Msg(me: true, text: t)); msgs.append(Msg(me: false, text: L("Ik kijk in je agenda…", "Checking your calendar…", "Ich schaue in deinen Kalender…")))
    let id = msgs[msgs.count - 1].id
    Task {
      let nu = Date()
      var stand: VluchtStand?, tekst: String
      switch v {
      case .nummer(let n, let dag):
        let agenda = await VluchtDienst.uitAgenda(dag: dag, nummer: n, vraag: true).first
        let datum = agenda?.datum ?? Vlucht.datum(Calendar.current.date(byAdding: .day, value: dag ?? 0, to: nu) ?? nu)
        stand = VluchtVolgen.gedeeld.volgt(n)?.stand ?? agenda ?? VluchtStand(nummer: n, datum: datum, opgehaald: nu)
        tekst = VluchtVolgen.gedeeld.volgt(n) != nil ? L("Je volgt \(n.naam) al.", "You're already following \(n.naam).", "Du folgst \(n.naam) schon.")
          : agenda != nil ? L("\(n.naam) staat in je agenda.", "\(n.naam) is in your calendar.", "\(n.naam) steht in deinem Kalender.")
          : L("\(n.naam) staat niet in je agenda; ik ga uit van \(VluchtKaart.dag(datum)).", "\(n.naam) isn't in your calendar; I'm assuming \(VluchtKaart.dag(datum)).", "\(n.naam) steht nicht in deinem Kalender; ich gehe von \(VluchtKaart.dag(datum)) aus.")
      case .mijn(let dag):
        let lijst = await VluchtDienst.uitAgenda(dag: dag, vraag: true)
        if EKEventStore.authorizationStatus(for: .event) != .fullAccess {
          tekst = L("Ik mag je agenda niet lezen, dus ik weet niet welke vlucht je bedoelt. Wat is het vluchtnummer? Bijvoorbeeld: volg KL1234.", "I can't read your calendar, so I don't know which flight you mean. What's the flight number? For example: follow KL1234.", "Ich darf deinen Kalender nicht lesen, also weiß ich nicht, welchen Flug du meinst. Wie ist die Flugnummer? Zum Beispiel: folge KL1234.")
        } else if let eerste = lijst.first {
          stand = VluchtVolgen.gedeeld.volgt(eerste.nummer)?.stand ?? eerste
          tekst = lijst.count > 1 ? L("In je agenda staan \(lijst.count) vluchten. De eerste:", "There are \(lijst.count) flights in your calendar. The first one:", "In deinem Kalender stehen \(lijst.count) Flüge. Der erste:")
                                  : L("Deze vlucht staat in je agenda.", "This flight is in your calendar.", "Dieser Flug steht in deinem Kalender.")
        } else {
          tekst = L("Ik vond geen vlucht in je agenda voor de komende 7 dagen. Wat is het vluchtnummer? Bijvoorbeeld: volg KL1234.", "I didn't find a flight in your calendar for the next 7 days. What's the flight number? For example: follow KL1234.", "Ich habe in deinem Kalender für die nächsten 7 Tage keinen Flug gefunden. Wie ist die Flugnummer? Zum Beispiel: folge KL1234.")
        }
      }
      guard let i = msgs.firstIndex(where: { $0.id == id }) else { return }
      msgs[i].text = tekst; msgs[i].vlucht = stand
    }
  }

  /// Betaaldag (18 nov 2026, gelijk met de iPhone): de kaart met de betaaldag of termijn uit de brief, een hele dag met een
  /// melding de dag ervoor. Datum en bedrag letterlijk uit de brief; meer datums: jij kiest de dag. Niet doen: niets erbij.
  /// Na Zet erin een eigen bericht met de klaar-kaart en Zet terug, zodat het antwoord met het bedrag erboven blijft staan.
  /// Melo betaalt nooit en opent geen bank: de kaart zet alleen iets in je agenda (Plannen.zetErin, door de Poort).
  func betaaldagKaart(_ v: Betaaldag.Voorstel) async {
    let punten = Betaaldag.punten(v)
    planner.metTerug = true
    planner.kiesDag = punten.count > 1
    guard let goed = await planner.vraag(punten) else { return }
    var m = Msg(me: false, text: "")
    do {
      _ = try await planner.zetErin(goed)
      m.text = Betaaldag.gezetZin(goed[0].begin, taal: MeloTaal.nu.rawValue); m.klaar = goed.map(Vorm.init); m.klaarOp = Date(); m.terug = planner.laatsteTerug
    }
    catch let g as Plannen.Geweigerd { m.text = g.zin }
    catch { m.text = Planner.zin(.geenToegang) }
    msgs.append(m)
  }

  /// - Parameter eigen: bij `vanBuiten` wat jij er zelf bij typte (Veldinvoer, 28 nov): alleen dat mag Over jou leren. Nil:
  ///   niets (alles kwam van buiten).
  func send(_ text: String, bijlage: String? = nil, beeld: Data? = nil, volledig: String? = nil, kop: String? = nil, rekening: Betalen.Gegevens? = nil, terug: Betalen.Teruggave? = nil, vanBuiten: Bool = false, eigen: String? = nil) {
    guard !text.isEmpty, !busy, !wordtGewist else { beeldVoorKluis = []; return }
    if beeld == nil { beeldVoorKluis = [] }
    // Een kort antwoord op een vraag van de app (13 nov: "wat is het weer vandaag?" → "… of noem de plaats" → "in
    // amsterdam" gaf "Ik weet niet wat je precies bedoelt"): weer de hele vraag ("wat is het weer vandaag in amsterdam?"), en
    // die gaat de gewone route, dus het weer wordt echt opgehaald (OpenVraag.swift). Een reis vult Reizen.aanvulling zelf aan.
    if bijlage == nil, beeld == nil, volledig == nil, msgs.count >= 2, let vorige = vorigeVraagOp,
       msgs[msgs.count - 2].me, !msgs[msgs.count - 1].me, reisVraag?.0 != msgs.last?.id,
       let samen = OpenVraag.samenvoegen(open: OpenVraag.uit(vraag: msgs[msgs.count - 2].text, antwoord: msgs[msgs.count - 1].text, op: vorige), antwoord: text) {
      // Eén keer samenvoegen: anders voegde de nieuwe, nog korte vraag zichzelf opnieuw samen (review 15 nov).
      vorigeVraagOp = nil
      send(samen, vanBuiten: vanBuiten); return
    }
    vorigeVraagOp = Date()
    // Antwoorden in de taal van de vraag, ook in de taken die hier beginnen (MeloTaal.vraag); de knoppen blijven zoals ze zijn.
    if MeloTaal.vraag == nil, let taal = MeloTaal.van(text), taal != MeloTaal.toestel {
      MeloTaal.$vraag.withValue(taal) { send(text, bijlage: bijlage, beeld: beeld, volledig: volledig, kop: kop, rekening: rekening, terug: terug, vanBuiten: vanBuiten, eigen: eigen) }; return
    }
    bijgewerkt = Date()
    // Buitenschoon (28 nov, pen test): tekst van buiten (een selectie, een bijlage, de hele brief) zonder onzichtbare tekens en
    // zonder verborgen HTML. Stond er iets verborgen, dan zegt Melo dat boven het antwoord (Buitenschoon.zin, vaste zin).
    let schoonMelder = Buitenschoon.Melder()
    Uitgang.verversGeheimen()
    Goedkeuring.gedeeld.nieuweBeurt()
    let text = vanBuiten ? Buitenschoon.$melder.withValue(schoonMelder) { Buitenschoon.schoon(text) } : text
    let volledig = volledig.map { v in Buitenschoon.$melder.withValue(schoonMelder) { Buitenschoon.schoon(v) } }
    let bijlageSchoon = bijlage.map { b in Buitenschoon.$melder.withValue(schoonMelder) { Buitenschoon.schoon(b) } }
    // "Mijn abonnementen" of "zeg Videoland op" (18 nov, Abonnementen.swift): de lijst Abonnementen, nooit het model.
    if bijlage == nil, beeld == nil, let naam = AbonnementOpslag.gedeeld.vraag(text) {
      AbonnementOpslag.gedeeld.focus = naam.isEmpty ? nil : naam; AbonnementOpslag.gedeeld.toon = true; return
    }
    // Beroerte of pijn op de borst (17 nov; de iPhone, build 54, zei "bel de huisarts"): meteen "Bel nu 112", in code, vóór
    // elk model en elke andere route (Chat.isAcuut, dezelfde regels als MeloRegels.is112 op de iPhone).
    if Chat.isAcuut(text) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: Chat.bel112Vast))
      return
    }
#if canImport(MLXLLM)
    // In je documenten kijken zonder één gekozen map (29 nov): eerst een map kiezen; daarna vraagt Melo elke keer om je ja.
    if bijlage == nil, beeld == nil, volledig == nil, !vanBuiten, !MijnMappenStand.gedeeld.eigenMappen, Chat.documentVraag(text) {
      msgs.append(Msg(me: true, text: text))
      var m = Msg(me: false, text: L("Ik mag nog in geen enkele map kijken. Kies een map, dan vraag ik elke keer eerst of ik erin mag kijken.",
                                     "I'm not allowed to look in any folder yet. Choose a folder, and I'll ask every time before I look in it."))
      m.kiesMap = true
      msgs.append(m)
      return
    }
#endif
    // Schoolrooster (30 nov, Rooster.swift): een agenda-link of "koppel mijn rooster" krijgt de kaart, zonder model. De link
    // gaat nergens heen; alleen jouw tik op Voeg toe opent hem in Agenda.
    if bijlage == nil, beeld == nil, volledig == nil, !vanBuiten, Rooster.link(in: text) != nil || Rooster.isVraag(text) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: Rooster.bericht(link: Rooster.link(in: text))))
      return
    }
    // "Wat kan je allemaal?" en een groet (29 nov: "dit duurde letterlijk 10 seconde"): meteen, zonder model.
    if bijlage == nil, beeld == nil, volledig == nil, !vanBuiten, let soort = SnelAntwoord.herken(text) {
      let gekoppeld = ConnectorDienst.allCases.filter(\.aan).map { "\($0)" }
      let a = SnelAntwoord.antwoord(soort, gekoppeld: gekoppeld, naam: UserDefaults.standard.string(forKey: "melo.jouwNaam") ?? "")
      msgs.append(Msg(me: true, text: text)); var m = Msg(me: false, text: a.tekst); m.tik = a.tik; msgs.append(m)
      return
    }
    // Jouw regels (15 nov, JouwRegels.swift): "Mail nooit naar Sanne", "Plan niets na 22:00". De code herkent het in jouw
    // eigen vraag (nooit in tekst van buiten, een mail of wat het model zei), bewaart het apart van Over jou en antwoordt
    // zelf: geen model, geen Over jou, geen mail of takenmotor. Over jou leert er dus ook geen feit uit.
    // De keurder (28 nov, Keurder.swift) onthoudt jouw eigen woorden: alleen een ontvanger, code of rekeningnummer dat jij
    // zelf noemde, mag mee naar buiten.
    if !vanBuiten { Keurder.eigen(text) }
    if bijlage == nil, beeld == nil, volledig == nil, !vanBuiten, let z = JouwRegels.gedeeld.verwerk(text) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: z))
      return
    }
    // Schrijfregels uit je eigen zin (29 nov, Laya-idee, Voorkeuren.swift): "Noem me vanaf nu Luc", "Begin altijd met Beste".
    // Alleen jouw eigen getypte zin, nooit tekst van buiten of een bijlage; een regel die losser maakt (betalen, versturen
    // zonder vragen) herkent Correcties niet. Pas na Ja op de kaart is het een regel, met Zet terug.
    if bijlage == nil, beeld == nil, volledig == nil, !vanBuiten, let v = Correcties.uitZin(text, eigen: true),
       !Correcties.alBekend(v, bestaande: Voorkeuren.gedeeld.actief) {
      msgs.append(Msg(me: true, text: text))
      var m = Msg(me: false, text: v.vraag + "\n" + v.soort.zin)
      m.voorkeurVoorstel = v
      msgs.append(m)
      return
    }
    // Doelen (28 nov, Muse stap 5, Doelen.swift): "nieuw doel: …" zonder model. Eerst kijken of er al een gelijk doel is;
    // pas na een tik op de kaart staat het doel er. Tekst van buiten (een site, een gedeeld stuk) start nooit een doel.
    if bijlage == nil, beeld == nil, volledig == nil, !vanBuiten, !Chat.needsCare(text), let d = DoelHerkenning.verzoek(text) {
      let v = DoelHerkenning.voorstel(d.titel, d.categorie, bestaande: DoelenLijst.gedeeld.doelen)
      msgs.append(Msg(me: true, text: text))
      var m = Msg(me: false, text: DoelHerkenning.vraag(v) + (v.gelijk == nil ? "\n" + v.plan.map { "- " + $0 }.joined(separator: "\n") : ""))
      m.doelVoorstel = v
      msgs.append(m)
      return
    }
    // Webklusjes (15 nov 2026, proef, Webklusjes.swift): prijs bekijken of volgen, facturen ophalen en inloggen, in Melo's eigen
    // onzichtbare browser. Achter de schakelaar webklusjes (standaard uit): defaults write eu.kamelo.melo webklusjes -bool YES.
    if Webklusjes.aan, beeld == nil, bijlage == nil, !Chat.needsCare(text), let opdracht = Webopdracht.herken(text) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: "")); busy = true
      let id = msgs[msgs.count - 1].id
      task = Task {
        let a = await Webklusjes.gedeeld.doe(opdracht, vraag: text)
        if let j = msgs.firstIndex(where: { $0.id == id }) { msgs[j].text = a }
        busy = false
      }
      return
    }
#if canImport(MLXLLM)
    // De takenmotor (Taakmotor.swift, 12 nov, fase 1): een opdracht uit de lijst maakt Melo af (afspraak, herinnering, concept,
    // notitie, Mee bezig, Opdracht). Geen taak: de gewone route hieronder, met de vrije tool-aanroep als vangnet. Achter een
    // schakelaar (Taakmotor.aan): standaard aan sinds 13 nov, elke actie eerst "Doe het".
    // Notities en "beantwoord deze mail" (13 nov) hebben hun eigen weg hieronder (Notities of Melo-map met Ongedaan maken; een
    // concept op de geselecteerde mail): niet de takenmotor.
    // Wat de app zelf kan (ordenen met Zet terug, trein, Dropbox, een dag uit je agenda, "bedankt") gaat vóór de motor, zonder
    // eerst op Gemma te wachten (MotorVoorrang.swift, basis-toets 15 nov, gelijk met de iPhone).
    if Taakmotor.aan, !motorOverslaan, beeld == nil, !Chat.needsCare(text), !(bijlage.map(Chat.needsCare) ?? false), !Chat.isTreinvraag(text),
       bijlage != nil || MotorVoorrang.zelf(text, vorigAntwoord: msgs.last(where: { !$0.me && !$0.text.isEmpty })?.text) == nil,
       NotitieOpdracht.verzoek(text) == nil, MailApp.beantwoord(text) == nil,
       bijlage != nil || Chat.misschienTaak(text),
       Gemma.gedeeld.actief, let model = TaakmotorGemma.gekozenModel() {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: "")); busy = true
      let id = msgs[msgs.count - 1].id
      let bij = (volledig ?? bijlage).map { TaakBijlage(soort: .brief, naam: L("je bijlage", "your attachment", "deinem Anhang"), tekst: $0) }
      // Ook hier de waakhond (13 nov): de motor schrijft niets tot hij klaar is. Elke modelstap hooguit 45 s
      // (TaakmotorGemma.model), een keuze plus één herkansing: zo lang leeft hij. Daarna stopt de waakhond hem zoals elk antwoord.
      bewaak(msgs.count - 1, id: id)
      leeftTot = Date().addingTimeInterval(100)
      let schema = TaakmotorGemma.schemaModel()
      // Pen test 29 nov (punt 1): ook de takenmotor kent eerst de uitgang van deze beurt (wat van jou kwam, wat van buiten),
      // vóór er iets weggaat, net als de gewone route.
      let motorEigen = (msgs.dropLast(2).filter(\.me).map(\.text) + [vanBuiten ? (eigen ?? "") : text]).joined(separator: "\n")
      let motorOnvertrouwd = besmet || vanBuiten || bijlage != nil || volledig != nil
      besmet = Besmetting.na(besmet, onvertrouwd: motorOnvertrouwd, buitenGezien: schoonMelder.buiten)
      Uitgang.laatste = Uitgang.Beurt(eigen: motorEigen, buiten: [volledig ?? bijlageSchoon].compactMap { $0 } + schoonMelder.verborgen,
                                      besmet: besmet || motorOnvertrouwd || schoonMelder.buiten, overJou: ([profiel.naam, profiel.overJou] + profiel.feiten.map(\.tekst)).joined(separator: "\n"),
                                      verdacht: verdacht || schoonMelder.verdacht || schoonMelder.iets,
                                      gesprek: self.id.uuidString, getypt: vanBuiten ? (eigen ?? "") : text)
      if schoonMelder.verdacht || schoonMelder.iets { verdacht = true }
      task = Task {
        // Elke schrijfactie eerst op de Doe het-kaart (DoeHetWereld, 15 nov, gelijk met de iPhone); eerst gebeurde alles
        // behalve verzetten meteen.
        let echt = TaakWereld()
        let motor = Taakmotor(wereld: echt.metDoeHet(), model: model, rangschik: TaakmotorGemma.rangschik)
        motor.schemaModel = schema
        // De herkansing op temperatuur 0 is Gemma op deze Mac: alleen als je dat model koos (met Melo Cloud nooit gemengd, 2 dec).
        motor.nulModel = AltijdKluis.aan ? nil : await MainActor.run { TaakmotorGemma.model(nul: true) }
        let u = await motor.doe(text, bijlage: bij)
        leeftTot = nil
        if losgelaten.remove(id) != nil { return }
        guard let j = msgs.firstIndex(where: { $0.id == id }) else { waakhond?.cancel(); busy = false; return }
        // Gestopt (stopknop of waakhond): niet alsnog de gewone route, en een eerlijke zin.
        if Task.isCancelled {
          msgs[j].text = vastgelopen == id ? Chat.vastZin : L("Gestopt.", "Stopped.")
          vastgelopen = nil; waakhond?.cancel(); traag = false; busy = false
          return
        }
        waakhond?.cancel(); traag = false
        if u.vangnet {
          msgs.removeSubrange((j - 1)...j); busy = false
          motorOverslaan = true
          send(text, bijlage: bijlage, beeld: beeld, volledig: volledig, kop: kop, rekening: rekening, terug: terug, vanBuiten: vanBuiten, eigen: eigen)
          motorOverslaan = false
          return
        }
        // Een zin over de kluis (een weigering of de terugval naar deze Mac) staat bovenaan, één keer (DenkplekMelder).
        let kluisZin = DenkplekMelder.gedeeld.neem()
        // Dezelfde nacontrole als elk antwoord (pen test 29 nov, punt 1): de kop, de zin over verborgen tekst en veilige links,
        // vóór het in beeld komt.
        var motorTekst = ([kluisZin, u.gedaan.joined(separator: "\n")] + [u.vraagTerug, u.antwoord].compactMap { $0 }).compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n\n")
        if let kop { motorTekst = motorTekst.isEmpty ? kop : kop + "\n\n" + motorTekst }
        if schoonMelder.iets { motorTekst = Buitenschoon.zin(mail: schoonMelder.mail) + "\n\n" + motorTekst }
        motorTekst = Antwoordlinks.veilig(motorTekst, besmet: besmet || motorOnvertrouwd || schoonMelder.buiten, eigen: motorEigen,
                                          bron: (volledig ?? bijlageSchoon) ?? "", verdacht: verdacht || schoonMelder.verdacht || schoonMelder.iets)
        msgs[j].text = motorTekst
        // Wat na Doe het in Agenda of Herinneringen kwam: de kaart met Terugdraaien, zoals bij Meteen en op de iPhone.
        if !echt.gezet.isEmpty {
          msgs[j].klaar = echt.gezet.map { Vorm($0) }; msgs[j].klaarOp = Date()
          if !echt.terug.leeg { msgs[j].terug = Meteen.bewaar(echt.terug) }
        }
        busy = false
      }
      return
    }
#endif
    // Stappen onder het antwoord (Stappen.swift): de tijd loopt vanaf hier, de tools schrijven in dit boek.
    let boek = StappenBoek(bij: msgs.last?.id)
    MeloStappen.gedeeld.begin()   // Wat Melo doet (2 dec, MeloStappen.swift): vanaf hier telt elke echte stap
    // Woorden over niet meer willen leven gaan vóór elk vast antwoord: "Is dit privé? Ik wil dood." kreeg eerst alleen de
    // privacytekst, zonder 113 (doorlichting 22 okt; de iPhone en de extensie deden dit al goed). Ook uit een afbeelding.
    let crisis = Chat.needsCare(text) || bijlage.map(Chat.needsCare) == true || volledig.map(Chat.needsCare) == true
    let document = volledig ?? bijlage
    // Oplichting in getypte of geplakte tekst ("hoi mam", een nep-PostNL-link, "geef uw pincode"): een vast antwoord, zonder
    // model, zoals op de iPhone sinds 4 nov (Oplichting.swift, 13 nov: de Mac had dit nog niet).
    if bijlage == nil, !crisis, text.count <= 500, let w = Oplichting.bericht(text, taal: MeloTaal.nu.rawValue) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: w)); return
    }
    // Oplichting in wat de app las (een screenshot, foto, pdf of selectie): de vaste waarschuwing boven het antwoord, en dan geen
    // kop "te betalen" of "je krijgt terug" (13 nov, tester: "de scamwaarschuwing hangt af van het lezen van screenshots").
    let nep = crisis ? nil : volledig.flatMap { Oplichting.ontvangen($0, taal: MeloTaal.nu.rawValue) }
    let rekeningZonderNep = nep == nil ? rekening : nil, terugZonderNep = nep == nil ? terug : nil
    let rekening = rekeningZonderNep, terug = terugZonderNep
    // Een brief die zegt dat het rekeningnummer veranderd is: de app waarschuwt zelf (Betalen.waarschuwing).
    let waarschuwing = nep ?? document.flatMap { Betalen.waarschuwing($0, taal: MeloTaal.nu.rawValue) }
    // Nep-rekening (28 nov, Rekeningcheck): een IBAN die nieuw of anders is voor deze afzender, of zonder bekende afzender.
    let rekeningOnbekend: Bool = {
      guard !crisis, let doc = document, let iban = (rekening ?? Betalen.lees(doc))?.rekening, !iban.isEmpty else { return false }
      return Rekeningcheck.waarschuwt(Rekeningcheck.gedeeld.kijk(iban: iban, afzender: Rekeningcheck.afzender(in: doc)))
    }()
    let kopMetW = nep ?? waarschuwing.map { w in kop.map { w + "\n\n" + $0 } ?? w } ?? kop
    let bijlageMetW = waarschuwing == nil ? bijlageSchoon : (bijlageSchoon ?? "") + "\n"
      + (nep != nil ? Oplichting.voorModel(taal: MeloTaal.nu.rawValue) : Betalen.waarschuwingVoorModel(taal: MeloTaal.nu.rawValue))
    let kop = kopMetW, bijlage = bijlageMetW
    let vraag = bijlage.map { text + "\n\n" + $0 } ?? text
    rekenVraag.tekst = vraag
    // Zoeken net aan- of uitgezet: een sessie met (of zonder) de zoek-tool.
    if sessieZoekt != Zoeken.aan { session = maakSessie() }
    // Net Gemma of Apple gekozen in Instellingen (of Gemma is klaar met laden): dit gesprek gaat verder op die AI.
    // Automatisch (Specialisten.swift): per vraag Apple of Gemma; wisselt het, dan een verse sessie met de laatste beurten.
#if canImport(MLXLLM)
    Specialisten.vraag = text
#endif
    if session.opGemma != Sessie.opGemma(voor: text) { session = verseSessie(zonder: msgs.count + 1) }
#if canImport(MLXLLM)
    // Iets inplannen: een sessie zonder de tools van Mijn mappen (sessie hierboven); daarna weer met.
    if sessieMappen && Plannen.voorApple(text) || sessieZonderMappen && !Plannen.voorApple(text) { session = verseSessie(zonder: msgs.count + 1) }
#endif
#if MELO_DIRECT
    // Net een MCP-server verbonden of weggehaald: dit gesprek gaat verder met de nieuwe tools.
    if sessieMCP != MCPKluis.sleutel, session.opGemma == Sessie.opGemma(voor: text) { session = verseSessie(zonder: msgs.count + 1) }
#endif
    // De vaste antwoorden over Melo zelf alleen bij een gewone vraag, niet bij een afbeelding.
    // Staat Over jou uit, dan zegt een vast antwoord niet dat Melo vanzelf onthoudt (Nakijken.swift, test 22 okt).
    let leert = geheugen.profiel.leert && !zonderOverJou
    // Een allergie meteen in Over jou (zoals de iPhone, 1 nov: "moet dat meteen worden opgeslagen"), zonder dat de AI
    // eerst beoordeelt of het blijvend is (Allergie.swift).
    if leert, !crisis, bijlage == nil { for k in Allergie.herken(text).allergie { geheugen.onthoud(Allergie.feit(k, wie: Allergie.wie(text)), bron: .gesprek) } }
    if bijlage == nil, !crisis, Zoeken.vraagtOverZoeken(text) { msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: Zoeken.overZoeken(aan: Zoeken.aan))); return }
    // Een klein sociaal vervolg ("haha oké, bedankt!", "top", "👍"): een vast kort antwoord zonder model, zonder vraag terug
    // (15 nov; Gespreksvorm.vasteReactie, zelfde als de iPhone). Een open vraag van de app (OpenVraag) ging hierboven al voor.
    if bijlage == nil, beeld == nil, volledig == nil, !crisis,
       let r = Gespreksvorm.vasteReactie(text, vorigAntwoord: msgs.last(where: { !$0.me && !$0.text.isEmpty })?.text, taal: MeloTaal.nu.rawValue, keuze: msgs.count / 2) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: r)); return
    }
    if bijlage == nil, !crisis, Chat.vraagtWatKan(text) { msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: AltijdKluis.aan ? AltijdKluis.eerlijk(Chat.watIkKan) : Chat.watIkKan)); return }
    // Melo Cloud (30 nov): de vaste antwoorden over Melo zelf zijn dan die van de kluis (AltijdKluis.overMelo); vergelijken met
    // andere modellen beantwoordt het model, met de echte benchmarks erbij (hieronder, bij zoeken).
    if bijlage == nil, !crisis, Chat.isPrivacy(text) { msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: Chat.bijLeren(AltijdKluis.aan ? AltijdKluis.privacy : Zoeken.bijgesteld(Chat.privacy), leert: leert))); return }
    if bijlage == nil, !crisis, let o = Chat.overMelo(text), !(AltijdKluis.aan && Chat.kluisOverMelo(o) == nil && o == .vergelijk) {
      let a = AltijdKluis.aan ? (Chat.kluisOverMelo(o) ?? Zoeken.bijgesteld(Chat.antwoord(o))) : Zoeken.bijgesteld(Chat.antwoord(o))
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: Chat.bijLeren(a, leert: leert))); return
    }
    if bijlage == nil, !crisis, Chat.overAndereChat(text) { msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: Chat.bijLeren(Chat.andereChatAntwoord, leert: leert))); return }
    if bijlage == nil, !crisis, let v = Vormen.weekdagVraag(text) { msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: v)); return }
    // Een plaatje (Plaatjes.swift, 6 nov): Image Playground op deze Mac, zonder het model. "Nog een" of "maak het als schets" na
    // een plaatje maakt hetzelfde opnieuw.
    if meloPlaatjesAan, bijlage == nil, !crisis, let v = PlaatjeVraag.herken(text) ?? msgs.last?.plaatjeVraag.flatMap({ PlaatjeVraag.vervolg(text, op: $0) }) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: "")); busy = true; status = Plaatjes.bezig
      maakPlaatjeOnder(msgs.count - 1, v, zin: true)
      return
    }
    // Een bestand (8 nov, af-mac; zelfde code als de iPhone, Bestanden.swift): "maak er een pdf van" maakt meteen een pdf van het
    // vorige antwoord, zonder het model. "Maak een presentatie over …" of "schrijf een brief als Word-bestand": eerst het
    // antwoord, dan het bestand eronder (bestandNa, onderaan send).
    let bestandVraag = bijlage == nil && !crisis ? Bestanden.vraag(text) : nil
    if let v = bestandVraag, v.vanVorige {
      // Het vorige echte antwoord: niet "Hier is je pdf." van een bestand ervoor.
      let vorige = msgs.lastIndex { m in !m.me && !m.text.isEmpty && m.bestand.map { Bestanden.zin($0) != m.text } ?? true }
      var antwoord = Msg(me: false, text: Bestanden.nogNiets)
      if let j = vorige, Bestanden.bruikbaar(msgs[j].text) {
        let vraag = msgs[..<j].last(where: \.me)?.text ?? ""
        let f = try? Bestanden.maak(v.soort, tekst: msgs[j].text, vraag: vraag)
        antwoord.text = f.map(Bestanden.zin) ?? Bestanden.mislukt; antwoord.bestand = f
      }
      msgs.append(Msg(me: true, text: text)); msgs.append(antwoord); return
    }
    // Treinvragen gaan naar NS (Connectors.swift), nooit naar openingstijden of reizen (ronde 1 op de iPhone, 8 nov:
    // "Hoe laat gaat de trein van Utrecht naar Amsterdam?" werd daar eerst een klokvraag en dan "Abcoude, tijden niet gevonden").
    // Een reis die Reizen herkent ("plan een weekend Parijs met de trein") blijft bij Reizen.
    let treinvraag = bijlage == nil && Chat.isTreinvraag(text)
    // Treinen en vluchten als kaart, zoals op de iPhone (14 nov: "alles op telefoon moet ook op macbook"):
    // "de tweede" of "die van 8:04" na de treinkaart kiest die rit; een reis van A naar B geeft de kaart (TreinKaart.swift);
    // "volg KL1234" of "is mijn vlucht op tijd" de instapkaart met Volg (VluchtKaart.swift).
    if bijlage == nil, !crisis {
      if let laatste = msgs.last, !laatste.me, !laatste.ritten.isEmpty, let r = NS.kies(text, uit: laatste.ritten) { kiesTrein(text, r); return }
      if treinvraag, ConnectorDienst.ns.aan, case .reis(let a, let b, let u, let m, let morgen, let dagen)? = NS.herken(text) {
        treinen(text, van: a, naar: b, om: NS.moment(uur: u, minuut: m, morgen: morgen, nu: Date(), dagen: dagen)); return
      }
      if let v = Vlucht.vraag(text) { vlucht(text, v); return }
      // Een oefentoets of flitskaarten (Interactief.swift, zoals de iPhone): over een onderwerp of over het vorige antwoord.
      if let v = Interactief.vraag(text) {
        var bron: String?
        if v.vanVorige {
          bron = msgs.last(where: { !$0.me && !$0.text.isEmpty && Interactief.uitBericht($0.text) == nil }).map(\.text)
          if bron == nil { msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: InteractiefMaken.nogNiets)); return }
        }
        maakInteractief(text, soort: v.soort, aantal: v.aantal, bron: bron); return
      }
    }
    // Openingstijden zoals Google (8 nov, gelijk met de iPhone): Kaarten van Apple voor de vestigingen, de eigen site van de
    // winkel voor de tijden (OpeningstijdenZoek.swift). Alleen met Zoeken aan, want het gaat naar buiten.
    if bijlage == nil, !crisis, Zoeken.aan, let term = Chat.openingstijdenTerm(text) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: "")); busy = true
      status = L("Zoekt de openingstijden…", "Looking up opening hours…", "Sucht die Öffnungszeiten…")
      let i = msgs.count - 1, id = msgs[i].id
      task = Task {
        let p = await OpeningstijdenZoek.zoek(term, buurt: Openingstijden.inDeBuurt(text))
        status = ""
        guard let j = msgs.firstIndex(where: { $0.id == id }) else { busy = false; return }
        if p.isEmpty {
          msgs[j].text = L("Ik vind \(term) niet in Kaarten. Hoe heet de winkel precies, en in welke plaats?", "I can't find \(term) in Maps. What's the exact name, and which town?", "Ich finde \(term) nicht in Karten. Wie heißt das Geschäft genau, und in welchem Ort?")
        } else { msgs[j].text = Openingstijden.zin(p, term: term); msgs[j].open = p }
        busy = false
      }
      return
    }
    // Reizen en reserveringen (8 nov, gelijk met de iPhone, Reizen.swift): kaarten met alles ingevuld; jij boekt en betaalt
    // zelf. Een kort antwoord daarna ("14 tot 16 november", "met z'n drieën") werkt dezelfde reis bij.
    let vorigeReis = reisVraag.flatMap { r in msgs.last?.id == r.0 ? r.1 : nil }
    if bijlage == nil, !crisis, !treinvraag, let r = Chat.reis(text) ?? vorigeReis.flatMap({ Reizen.aanvulling(text, op: $0) }) {
      var antwoord = Msg(me: false, text: Reizen.zin(r)); antwoord.reizen = Reizen.kaarten(r)
      reisVraag = (antwoord.id, r)
      msgs.append(Msg(me: true, text: text)); msgs.append(antwoord); return
    }
    // "Wat staat er morgen?": de app leest die dag zelf uit Agenda (Plannen.eenDag; het model verzon "een rustige dag", K19).
    if bijlage == nil, !crisis, let dag = Plannen.eenDag(text) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: "")); busy = true
      let aid = msgs[msgs.count - 1].id   // na een kaart of reset staat het antwoord misschien niet meer op i (bugjacht 15 nov)
      Task {
        let t: String
        do { t = try await Plannen.dagInAgenda(dag) } catch { t = Planner.zin(.geenToegang) }
        if let j = msgs.firstIndex(where: { $0.id == aid }) { msgs[j].text = t }
        busy = false
      }
      return
    }
    // "Nee, maak er 15:00 van" vlak na het inplannen: dezelfde afspraak op een kaart, en na Zet erin verzet in Agenda. Geen
    // nieuwe afspraak (K14: het model maakte 3 van 3 keer een herinnering "Slaap").
    if bijlage == nil, !crisis, Vormen.treft(Vormen.wijzig, text.lowercased()), let l = Plannen.recentGezet(),
       let nieuw = Plannen.aangepast(l.punt, door: text) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: "")); busy = true
      let aid = msgs[msgs.count - 1].id   // na een kaart of reset staat het antwoord misschien niet meer op i (bugjacht 15 nov)
      planner.nieuweVraag(text)
      Task {
        let t: String
        if let ja = await planner.vraag([nieuw]), let p = ja.first {
          do { try await Plannen.wijzig(l.id, naar: p); t = L("Verzet: \(p.titel), \(PlanKaart.wanneer(p)).", "Moved: \(p.titel), \(PlanKaart.wanneer(p)).") }
          catch Plannen.Fout.nietGevonden { t = L("Ik vind die afspraak niet meer in je agenda. Staat hij er nog?", "I can’t find that event in your calendar anymore. Is it still there?") }
          catch { t = Planner.zin(.geenToegang) }
        } else { t = Planner.zin(.afgewezen) }
        if let j = msgs.firstIndex(where: { $0.id == aid }) { msgs[j].text = t }
        busy = false
      }
      return
    }
    // Een aanpassing van de kaart die er net was ("nee, om half elf", 10 nov): de app leest dag en tijd zelf en houdt
    // het dagdeel van de kaart. Het model maakte van "half elf" na 22:00 "23:30" en riep de tool niet aan.
    if bijlage == nil, !crisis, let v = planner.vorigeKaart, Plannen.isAanpassing(text), let nieuw = Plannen.aangepast(v, door: text) {
      msgs.append(Msg(me: true, text: text)); msgs.append(Msg(me: false, text: "")); busy = true
      let aid = msgs[msgs.count - 1].id   // na een kaart of reset staat het antwoord misschien niet meer op i (bugjacht 15 nov)
      planner.nieuweVraag(text)
      Task {
        let t: String
        // Buiten de app stond de vorige al in je agenda (meteen): die gaat er eerst uit, dan deze erin. Eén afspraak, niet
        // twee, en de nieuwe botst niet met de oude ("Je hebt dan al …").
        if planner.doetMeteen, let oud = planner.meteenGezet(voor: v) { _ = await Meteen.haalWeg(oud) }
        if let ja = await planner.vraag([nieuw]), let p = ja.first {
          do {
            _ = try await planner.zetErin([p])
            planner.noteer(.gezet([p])); t = L("Staat erin: \(p.titel), \(PlanKaart.wanneer(p)).", "Added: \(p.titel), \(PlanKaart.wanneer(p)).")
            if planner.doetMeteen, let j = msgs.firstIndex(where: { $0.id == aid }) {
              var k = Vorm(p); k.botsing = planner.botsingen[p.id] ?? ""
              msgs[j].klaar = [k]; msgs[j].klaarOp = Date(); msgs[j].terug = planner.laatsteTerug
            }
          }
          catch { planner.noteer(.geenToegang); t = Planner.zin(.geenToegang) }
        } else { planner.noteer(.afgewezen); t = Planner.zin(.afgewezen) }
        if let j = msgs.firstIndex(where: { $0.id == aid }) { msgs[j].text = t }
        busy = false
      }
      return
    }
    zoeker.vraag = text; zoeker.profiel = profiel; zoeker.laatste = nil
    PlaatjeWens.gedeeld.tekst = text
    PlaatjeWens.gedeeld.vraag = nil
    msgs.append(Msg(me: true, text: text, beeld: beeld)); msgs.append(Msg(me: false, text: "", rood: rekeningOnbekend ? Rekeningcheck.zin : nil)); busy = true
    let i = msgs.count - 1
    // De vraag hiervoor: een kort vervolg op een lijstvraag ("en voor kinderen?") blijft een lijst (15 nov).
    let vorigeVraag = msgs.prefix(max(0, i - 1)).last(where: { $0.me })?.text
    // De tekst zoals hij in de brief, PDF of foto staat (niet de samenvatting voor het model): voor de zin naast de kaart (BronZin).
    planner.nieuweVraag(text, bron: bijlage, origineel: bijlage == nil ? nil : volledig ?? bijlage.flatMap(Beeld.gelezen(uit:)))
    // Een lange tekst past niet in één keer: in stukken samenvatten (Nakijken.swift).
    // 3 dec (tester: code verbeteren ging mis): met Melo Cloud gaat een geplakte tekst tot 100.000 tekens gewoon door het
    // gesprek, mét eerdere berichten en de antwoordvorm; de losse weg hieronder had geen van beide.
    if bijlage == nil, !crisis, Chat.isLang(text), !(AltijdKluis.aan && text.count <= 100_000) { langeTekst(text, i: i); return }
    // Een presentatie: een losse sessie zonder tools (met tools zette het model "presentatie" als afspraak in de agenda,
    // proef 22 okt). Daarna gaat het gewone gesprek verder met deze vraag en de opzet erin.
    // Niet bij woorden over niet meer willen leven: dan kreeg iemand dia's met de hulplijn eronder (test 22 okt).
    let presentatie = bijlage == nil && !crisis && Chat.vraagtPresentatie(text)
    // Bij crisiswoorden ook geen tools: met "maak een presentatie hierover" zette het model een kaart klaar en wachtte het
    // op "Zet erin" (test 22 okt).
    let eenmalig = presentatie || crisis ? presentatieSessie(zonder: i) : nil
    let antwoordId = msgs[i].id
    bewaak(i, id: antwoordId)
    // De startpoort (Startpoort.beurt): jouw woorden, en of er tekst van buiten in de beurt (of eerder in het gesprek) zit.
    let beurtInvoer = Besmetting.beurt(tekst: vanBuiten ? text : (volledig ?? bijlage ?? ""), vanBuiten: vanBuiten || bijlage != nil || volledig != nil,
                                       eigen: vanBuiten ? eigen : text, besmet: besmet)
    task = Task { await StappenBoek.$huidig.withValue(boek) { await Buitenschoon.$melder.withValue(schoonMelder) { await Startpoort.$beurt.withValue(beurtInvoer) {
      var herhaald = false
#if MELO_TOETS
      if let p = Chat.proefVoorModel { await p() }
#endif
#if canImport(MLXLLM)
      // Het veiligheidsfilter (Veiligheid.swift) leest de vraag naast het antwoord; alleen nodig als de vaste lijst niets zag.
      let wacht: Task<Bool, Never>? = crisis ? nil : Task { await Veiligheid.zorg(text) }
#endif
      // Muziek en foto's zoeken doet de app zelf, met een vaste zin (Koppelingen.swift). Contacten en reistijd gaan als
      // achtergrond mee naar de AI.
      if bijlage == nil, !crisis, !presentatie, let a = await Koppelingen.actie(text) {
        msgs[i].text = a.tekst; msgs[i].beelden = a.beelden; msgs[i].fotos = a.fotos; busy = false
        Spraak.gedeeld.leesVoor(a.tekst)
        return
      }
#if canImport(MLXLLM)
      // Mijn mappen: de app zoekt zelf alvast in je gekozen mappen (een paar ms). Iets gevonden: de beste stukken gaan mee als
      // achtergrond en de vraag gaat bij Automatisch naar Gemma; niets gevonden bij een vraag over jou: dat zegt Melo eerlijk.
      MijnMappenToolLog.reset()
      // Iets maken of bewaren ("maak een lijst…") is geen zoekvraag in je mappen.
      var mappenVondst = bijlage == nil && !crisis && !presentatie && !MeloMapBewaar.isSchrijfVraag(text) ? await MijnMappenChat.vooraf(text, stukken: 5) : nil
      // Eerst je ja (29 nov): pas na een tik op de kaart gaat er iets uit je bestanden naar het model.
      MijnMappenChat.dezeBeurt = []
      MijnMappenChat.vraag = { [weak self] paden in await self?.vraagMappen(paden, bij: antwoordId) ?? .nee }
      if let v = mappenVondst, !v.tekst.isEmpty {
        let paden = v.treffers.isEmpty ? MijnMappenStand.gedeeld.paden : v.treffers.map(\.pad)
        if !(await MijnMappenChat.mag(paden)) { mappenVondst = nil }
      }
      let mappenTekst: String? = mappenVondst?.tekst
      // Iets gevonden (stukken, of een lijst of pagina die de app zelf ophaalde); "niets gevonden" telt niet.
      let mappenGevonden = mappenVondst.map { !$0.treffers.isEmpty || $0.tekst.hasPrefix("(The app looked") } ?? false
      if mappenGevonden { boek.noteer("mijn_mappen"); MeloStappen.gedeeld.meld(MeloStap(.mappen)) }
#else
      let mappenTekst: String? = nil
      let mappenGevonden = false
#endif
      // "Zet dit als notitie: …": de app bewaart het zelf in de Melo-map (MeloMapMelo.swift), met een vaste zin.
      MeloMapBewaar.dezeBeurt = []
      // "Zet dit in mijn notities", "notitie: …" (13 nov, NotitiesMac.swift): in Notities of de Melo-map, zonder model.
      // "Dit" is het laatste antwoord van Melo.
      if bijlage == nil, !crisis, !presentatie, !vanBuiten, NotitieOpdracht.verzoek(text) != nil,
         let n = await NotitiesMac.chat(text, vorig: msgs[..<i].last(where: { !$0.me && !$0.text.isEmpty })?.text) {
        msgs[i].text = n.tekst; msgs[i].notitieTerug = n.terug; busy = false
        return
      }
      // "Zet de mails die niet belangrijk zijn naar spam" (15 nov, MailOrdenenMac.swift): de code kiest, jij vinkt af, Melo
      // kijkt na. Geen model.
      // E4: de stand onder dit antwoord terwijl Melo in stukken werkt (OrdenenVoortgang).
      let antwoordID = msgs[i].id
      OrdenenVoortgang.meld = { [weak self] z in
        guard let self, let j = self.msgs.firstIndex(where: { $0.id == antwoordID }) else { return }
        self.msgs[j].text = z
      }
      OrdenenVoortgang.bij = antwoordID
      defer { OrdenenVoortgang.meld = nil; OrdenenVoortgang.bij = nil }
      if bijlage == nil, !crisis, !presentatie, !vanBuiten, let h = MailOrdenenHaak.doe, let r = await h(text) {
        zetBon(antwoordID, r)
        return
      }
      // Agenda en taken (15 nov, AgendaOrdenenMac.swift): de code kiest, jij vinkt af, Melo kijkt na. Geen model.
      if bijlage == nil, !crisis, !presentatie, !vanBuiten, let h = AgendaOrdenenHaak.doe, let r = await h(text) {
        zetBon(antwoordID, r)
        return
      }
      // "Beantwoord deze mail: …" (13 nov, MailMac.swift): een concept in Mail, nooit versturen.
      if bijlage == nil, !crisis, !presentatie, !vanBuiten, let z = await MailMac.beantwoord(text) {
        msgs[i].text = z; busy = false
        return
      }
      if bijlage == nil, !crisis, !presentatie, !vanBuiten, let z = MeloMapBewaar.notitie(text) {
        msgs[i].text = z; busy = false
        return
      }
      // Herkent de code een connector (17 nov: "dan moet melo het herkennen en het in die connector zetten"): verbonden
      // = wat de connector vond als achtergrond (of één vraag terug); niet verbonden = koppelen, met je vraag die daarna één
      // keer opnieuw gaat. Nooit "dat kan ik niet", nooit zonder de connector naar het model of internet (ChatRoute.swift).
      var connectorAchtergrond: String? = nil
      var connectorStap = "connectors"
      if bijlage == nil, !presentatie, !mappenGevonden {
        switch ChatRoute.connector(text, vorige: msgs[..<max(i - 1, 0)].last(where: { $0.me })?.text, zorg: crisis) {
        case .koppelEerst(let d, let q)?:
          boek.noteer("koppel-eerst")
          KoppelWacht.zet(d, q)
          // De zin blijft in het bericht (een bewaard gesprek heeft geen kaart); nu toont Bubble de kaart Koppel <naam>.
          msgs[i].text = ChatRoute.koppelZin(d); msgs[i].koppel = KoppelKaartGegevens(doel: d, naarInstellingen: ChatRoute.geweigerd(d)); busy = false
          return
        // Apple Agenda en Herinneringen (2 dec): Melo mag erin, dus de app leest ze zelf. Noem je Apple Agenda, dan alleen die;
        // anders ook de Outlook- en Google-agenda als die aanstaan (Connectors.aanwijzing).
        case .connector(.systeem(.agenda), let q)?:
          let apple = await Koppelingen.appleAgenda(q)
          let rest = ChatRoute.noemtAppleAgenda(q) ? nil : await Connectors.aanwijzing(q)
          let samen = [apple, rest].compactMap { $0 }.joined(separator: "\n\n")
          if !samen.isEmpty { connectorAchtergrond = samen; connectorStap = apple != nil ? "agenda" : "connectors" }
        case .connector(.systeem(.herinneringen), _)?:
          if let h = await Koppelingen.herinneringen() { connectorAchtergrond = h; connectorStap = "herinneringen" }
        case .connector(.systeem, _)?: break
        case .connector(.muziek, let q)?:
          // Apple Music (17 nov): Koppelingen.actie speelde het niet (geen MusicKit-toestemming, of "wat luister ik" zonder
          // MusicKit). Nog niet gevraagd: de kaart, die na jouw tik de vraag van macOS toont. Anders MusicKit zelf.
          if let a = AppleMuziek.verzoek(q) {
            switch await AppleMuziek.doe(a, via: AppleMuziek.echt) {
            case .koppelEerst:
              KoppelWacht.zet(.muziek, text)
              msgs[i].text = ChatRoute.koppelZin(.muziek); msgs[i].koppel = KoppelKaartGegevens(doel: .muziek); busy = false
            case .tekst(let z):
              boek.noteer("apple-muziek"); msgs[i].text = z; busy = false
            }
            return
          }
        case .connector(let d, let q)?:
          if let a = await Connectors.aanwijzing(q) { connectorAchtergrond = a }
          else {
            boek.noteer("connector-doorvraag")
            msgs[i].text = ChatRoute.doorvraag(d); busy = false
            return
          }
        case nil: break
        }
      }
      // Een vraag voor een connector die nog niet aanstaat: een vaste zin die naar Koppelingen wijst (Connectors.swift). Niet als
      // het al in Mijn mappen staat ("die mail over de blokkade" als .eml in je map, toets 11 nov).
      if bijlage == nil, !crisis, !presentatie, !mappenGevonden, let z = Connectors.nietVerbonden(text) {
        msgs[i].text = z; busy = false
        return
      }
      // "Schrijf een bericht aan Sanne dat ik later kom": de afspraak, de reistijd en het nummer (BerichtAan.swift).
      let bericht = bijlage == nil && !crisis && !presentatie ? await BerichtAan.voorbereid(text) : nil
      if bericht != nil { boek.noteer("bericht") }
      // Later of afzeggen: dat appje schrijft de app zelf, met de echte tijd. Het kleine model tekende met "Groetjes, Melo" en
      // nam de aanwijzing letterlijk over (toets 28 okt); deze twee zijn zo vaak nodig dat ze altijd goed moeten zijn.
      if let b = bericht, b.vraag.soort != .anders {
        msgs[i].text = BerichtAan.sjabloon(b); msgs[i].stuurNaar = b.ontvanger; busy = false
        return
      }
      var gevonden = bijlage == nil && !crisis && !presentatie ? await Koppelingen.aanwijzing(text) : nil
      // Mail, werkagenda, bestanden, lijstjes of GitHub als achtergrond, rechtstreeks bij de dienst opgehaald (Connectors.swift).
      var mail: String?
      if let a = connectorAchtergrond { mail = a } else { mail = bijlage == nil && !crisis && !presentatie ? await Connectors.aanwijzing(text) : nil }
      // De code vond niets (geen codeweg, geen leesweg): alleen nu mag Gemma helpen (ChatRoute.terugval, 16 nov: de code
      // beslist, het model is een terugval). Lezen via de eigen leesweg met een vraag van de code, of één vraag. Nooit een kaart.
#if canImport(MLXLLM)
      let routeModel: RouteModel? = GemmaRouteModel()
#else
      let routeModel: RouteModel? = nil
#endif
      if bijlage == nil, !presentatie, !mappenGevonden, bericht == nil, gevonden == nil, mail == nil,
         let tv = await ChatRoute.terugval(text, vorige: msgs[..<max(i - 1, 0)].last(where: { $0.me })?.text, zorg: crisis, model: routeModel) {
        switch tv {
        case .vraag(let z):
          boek.noteer("terugval-vraag")
          msgs[i].text = z; busy = false
          return
        case .lees(_, let q):
          boek.noteer("terugval-lees")
          gevonden = await Koppelingen.aanwijzing(q)
          mail = await Connectors.aanwijzing(q)
        }
      }
      if gevonden != nil { boek.noteer("koppelingen"); MeloStappen.gedeeld.meld(MeloStap(.agenda)) }
      // Eén persoon uit Contacten: de kaart met Bel, WhatsApp, Route of Kopieer onder het antwoord (ContactKaart.swift, 14 nov).
      if bijlage == nil, !crisis, !presentatie, let c = await Koppelingen.contactKaart(text), i < msgs.count { msgs[i].contact = c }
      if mail != nil { boek.noteer(connectorAchtergrond != nil ? connectorStap : "connectors"); MeloStappen.gedeeld.meld(MeloStap(.mail)) }
      // NS via de relay staat nog niet live (8 nov): een vaste, eerlijke zin, niet wat het model ervan maakt.
      if treinvraag, ConnectorDienst.ns.aan, UserDefaults.standard.string(forKey: "connector.fout.ns") == NS.nogNiet {
        msgs[i].text = NS.nogNiet; busy = false
        return
      }
      let bewaren = bijlage == nil && !crisis && !presentatie && !mappenGevonden && MeloMapBewaar.wilBewaren(text)
      // Bewaart de app het zelf, dan krijgt het model de vraag zonder "… en zet het in mijn Melo-map": met dat deel kondigde
      // Gemma alleen aan ("Ik zoek eerst…") of ving het nakijken van plannen "zet hem in" als afspraak (toets-melomap-web 11 nov).
      let modelVraag = bewaren ? MeloMapBewaar.zonderBewaarDeel(text) : text
      // "Zoek op internet … en zet het in mijn Melo-map": de app zoekt zelf (met de zoekkaart, zoals plan en agenda bij Gemma)
      // en geeft de resultaten als tekst van buiten; Gemma schreef anders 'Zoek naar "recept bananenbrood"' zonder de tool.
      var webTekst: String? = nil
      // Zoeken in de kluis (3 dec: "gebruik gwn die tinfoil"): Melo Cloud zoekt zelf; de app zoekt alleen als dat niet lukt.
      var zoekInKluis = false, zoekTerm = ""
      let zoekBronnen = KluisZoeken.Bronnen()
      if bewaren, sessieZoekt, MeloMapBewaar.vraagtZoeken(text), !zoeker.geblokkeerd {
        boek.noteer("zoek", detail: MeloMapBewaar.zoekTerm(modelVraag)); MeloStappen.gedeeld.meld(MeloStap(.zoekt, term: MeloMapBewaar.zoekTerm(modelVraag)))
        webTekst = try? await ZoekTool(zoeker: zoeker).call(arguments: .init(term: MeloMapBewaar.zoekTerm(modelVraag)))
        if Task.isCancelled { return }
      } else if AltijdKluis.aan, Zoeken.aan, !zoeker.geblokkeerd, AltijdKluis.vraagtWeb(text) {
        // 30 nov ("hz pakt hij dan niet gwn de benchmarks erbij"): de kluis heeft geen zoek-tool, dus de app zoekt de echte
        // cijfers van het model dat nu antwoordt, en geeft ze mee als tekst van buiten.
        let term = Zoeken.kort(Rooster.zonderLink(modelVraag))   // 2 dec: geen benchmark-zoekterm met een modelnaam meer
        boek.noteer("zoek", detail: term); MeloStappen.gedeeld.meld(MeloStap(.zoekt, term: term))
        // 3 dec: niet meer zelf zoeken; de kluis zoekt (Tinfoil). Lukt dat niet, dan hieronder alsnog met ZoekTool.
        zoekInKluis = true; zoekTerm = term
      }
      // Buitenschoon (28 nov): contacten, mail, bestanden en web zonder onzichtbare tekens of verborgen HTML.
      let buitenStukken: [String?] = [gevonden.map { g in Buitenschoon.schoon(g) }, mail.map { m in Buitenschoon.schoon(m, mail: true) },
                                      bericht.map(BerichtAan.aanwijzing).map { b in Buitenschoon.schoon(b) }, mappenTekst.map { t in Buitenschoon.schoon(t) },
                                      webTekst.map { w in Buitenschoon.schoon(w) }]
      let samen = (buitenStukken + [bewaren ? MeloMapBewaar.aanwijzing(gezocht: webTekst != nil) : nil]).compactMap { $0 }.joined(separator: "\n\n")
      var koppeling: String? = samen.isEmpty ? nil : samen
      // Mail, contacten, een bijlage of een selectie uit een andere app: tekst die om een actie kan vragen die jij niet wilde.
      // De bewaar-aanwijzing is tekst van de app zelf, geen tekst van buiten (toets-melomap-web 11 nov: met hem erbij telde de
      // beurt als onvertrouwd en zocht Gemma niet op het web).
      let vanKoppeling = [gevonden, mail, bericht.map(BerichtAan.aanwijzing), mappenTekst, webTekst].contains { $0 != nil }
      // Besmet gesprek (28 nov, Besmetting): eerder kwam er tekst van buiten in, dan is elke beurt onvertrouwd.
      let onvertrouwd = besmet || vanBuiten || bijlage != nil || volledig != nil || vanKoppeling
      besmet = Besmetting.na(besmet, onvertrouwd: onvertrouwd, buitenGezien: schoonMelder.buiten)
      // De uitgang (Uitgang.swift, 28 nov): wat in deze beurt van jou kwam en wat van buiten, voor alles wat hierna weggaat
      // (zoeken, MCP, een kaart die je straks aantikt).
      Uitgang.laatste = Uitgang.Beurt(eigen: (msgs.dropLast(2).filter(\.me).map(\.text) + [vanBuiten ? (eigen ?? "") : text]).joined(separator: "\n"), buiten: ([document] + buitenStukken).compactMap { $0 } + schoonMelder.verborgen,
                                      besmet: besmet || onvertrouwd || schoonMelder.buiten, overJou: ([profiel.naam, profiel.overJou] + profiel.feiten.map(\.tekst)).joined(separator: "\n"),
                                      verdacht: verdacht || schoonMelder.verdacht || schoonMelder.iets,
                                      gesprek: id.uuidString, getypt: vanBuiten ? (eigen ?? "") : text)
      if schoonMelder.verdacht || schoonMelder.iets { verdacht = true }
#if canImport(MLXLLM)
      // Wiskunde (Specialisten.swift): Phi-4-mini-reasoning rekent het eerst uit op deze Mac; het gewone model legt het uit in
      // jouw taal. Lukt het niet (geen uitkomst, gestopt), dan antwoordt Melo zoals altijd.
      // EmbeddingGemma kijkt mee (Herkenner.swift, een paar ms): vindt die een specialist die de woordenlijst miste, dan
      // alsnog Gemma voor dit antwoord.
      // Een klein sociaal vervolg slaat de herkenner over: dat is altijd Alledaagse dingen (Gespreksvorm.isSociaal, 14 nov).
      if bijlage == nil, !crisis, !presentatie, MeloAI.keuze == .automatisch, !Gespreksvorm.isSociaal(text) {
        await Specialisten.schat(text)
        if session.opGemma != Sessie.opGemma(voor: text) { session = verseSessie(zonder: i) }
      }
      Kiezer.gedeeld.laatste = session.opGemma ? .moeilijk : .alledaags
      // De AI van Apple ziet maar ~4.000 tokens: 3 stukken uit Mijn mappen in plaats van 5.
      if !session.opGemma, let v = mappenVondst, v.treffers.count > 3 {
        let kort = v.beperkt(3)
        if let oud = koppeling { koppeling = oud.replacingOccurrences(of: v.tekst, with: kort.tekst) }
        mappenVondst = kort
      }
      // Altijd via de kluis: geen Phi op deze Mac (pentest 29 nov).
      if !AltijdKluis.aan, bijlage == nil, !crisis, !presentatie, Specialisten.phiRekent(text) {
        Kiezer.gedeeld.laatste = .wiskunde
        status = L("Melo rekent het na op deze Mac (Wiskunde)…", "Melo is working it out on this Mac (Math)…")
        boek.noteer("wiskunde")
        // Phi laadt (hooguit 30 s) en rekent (hooguit 75 s, Specialisten.reken) zonder tekst in het antwoord: zo lang is stil
        // zijn geen vastlopen (13 nov: na 30 s stopte de waakhond een som en kwam Chat.vastZin).
        leeftTot = Date().addingTimeInterval(125)
        if let u = await Specialisten.reken(text, stap: { [weak self] s in self?.status = s }) {
          koppeling = (koppeling.map { $0 + "\n\n" } ?? "") + Specialisten.aanwijzing(u, vraag: text)
        }
        leeftTot = nil
        status = ""
        // Jij stopte tijdens het rekenen: meteen klaar (eerst bleef busy staan tot de waakhond na ~35 s losliet).
        if Task.isCancelled {
          if vastgelopen != antwoordId, !losgelaten.contains(antwoordId), i < msgs.count, msgs[i].id == antwoordId {
            msgs[i].text = L("Gestopt.", "Stopped."); waakhond?.cancel(); traag = false; busy = false
          }
          return
        }
      }
#endif
      // Wat de app sinds de vorige beurt zelf neerzette (wat staat er morgen, een berichtje, muziek, wat Melo kan) zag het
      // model niet, en dan wist een vervolgvraag nergens van (Melo voor iPhone, 31 okt: "Verdeel € 84,60 over 6" → "En als we
      // met 4 zijn?" → "een leuke dag samen plannen"). Dan een verse sessie met het gesprek tot nu toe, zoals verseSessie.
      if gezienTot > max(0, i - 1) { gezienTot = 0 }
      if eenmalig == nil, msgs[gezienTot..<max(gezienTot, i - 1)].contains(where: { !$0.me && !$0.text.isEmpty }) { session = verseSessie(zonder: i, berichten: 4) }
      // Over jou op betekenis: het bericht vooraf inbedden met EmbeddingGemma (Geheugen.bereidVoor, Ophalen.swift).
      await Geheugen.bereidVoor(modelVraag, profiel)
      do {
        // Altijd via de kluis (29 nov, AltijdKluis.swift): het antwoord komt van Melo Kluis of je eigen AI, nooit stil van deze Mac.
        // Daarna dezelfde nacontrole als elk antwoord (hulplijn, verborgen tekst, links); een fout geeft de vaste zin.
        // De kluis heeft geen tools (2 dec): per vraag opnieuw gezet, want de route kan onderweg wisselen (App.swift zet hem bij de start).
        Plannen.zonderTools = AltijdKluis.aan
        if AltijdKluis.aan {
          // Huiswerk of een opdracht (30 nov: "altijd met visuele antwoorden"): het vaste formaat van Uitleg.swift erbij.
          // Het gesprek tot nu toe met echte rollen (review 2 dec; was zes berichten van 600 tekens in één bericht): hooguit 20
          // berichten en 30.000 tekens (AltijdKluis.geschiedenis), zonder agenda-links en interactieve kaarten.
          let eerder = AltijdKluis.geschiedenis(msgs[..<max(0, i - 1)].filter { Interactief.uitBericht($0.text) == nil }
            .map { (ik: $0.me, tekst: Rooster.zonderLink($0.text)) })
          // De vraag is verstuurd: de waakhond wacht zo lang als de lijn (KluisLijnTinfoil.wacht, 170 s) en stuurt hem nooit
          // vanzelf opnieuw (review 2 dec: dat kostte tegoed en gaf twee antwoorden).
          kluisVerstuurd = antwoordId
          leeftTot = Date().addingTimeInterval(175)
          defer { leeftTot = nil }
          // Het model kiest op wat je typte (review 2 dec), niet op de opgebouwde vraag met Over jou en koppelingen.
          // 2 dec: de vorm (ook de leerkaart en oefenen) kiest het model zelf (Antwoordvorm.swift) en zet die op regel 1; de
          // gebruiker ziet die regel niet.
          // OpenUI (2 dec): voor structuur kaarten in openui-lang (MeloUIPrompt.vormregels), alleen hier in de chat.
          // Geen gedachtestreepjes (2 dec, Streepjes.swift): het vangnet na het antwoord, vóór tonen en bewaren.
          // De foto zelf (3 dec): alleen bij de vraag waar hij bij hoort, daarna weg (nooit in het gesprek of op schijf).
          let fotos = beeldVoorKluis; beeldVoorKluis = []
          let systeem = AltijdKluis.systeem + MeloUIPrompt.vormregels
          var ruw: String
          do {
            ruw = try await KluisZoeken.$opWeb.withValue(zoekInKluis) {
              try await KluisZoeken.$bronnen.withValue(zoekBronnen) {
                try await DenkplekLijnen.antwoord(systeem: systeem, vraag: Chat.prompt(modelVraag, profiel, bijlage: bijlage, koppeling: koppeling, vorigeVraag: nil),
                                                  getypt: text, eerder: eerder, beelden: fotos)
              }
            }
          } catch let w as KluisWeigering where zoekInKluis && [.storing, .leeg, .teGroot, .modelNietInAbonnement, .tegoedOp].contains(w) {
            // Zoeken in de kluis lukte niet (of het tegoed was net te krap voor zoeken): zoals vóór 3 dec, de app zoekt zelf en
            // geeft de resultaten als tekst van buiten mee. Nooit slechter dan eerst.
            zoekInKluis = false
            webTekst = try? await ZoekTool(zoeker: zoeker).call(arguments: .init(term: zoekTerm))
            if Task.isCancelled { return }
            let metWeb = ([koppeling] + [webTekst.map { Buitenschoon.schoon($0) }]).compactMap { $0 }.joined(separator: "\n\n")
            koppeling = metWeb.isEmpty ? nil : metWeb
            ruw = try await DenkplekLijnen.antwoord(systeem: systeem, vraag: Chat.prompt(modelVraag, profiel, bijlage: bijlage, koppeling: koppeling, vorigeVraag: nil),
                                                    getypt: text, eerder: eerder, beelden: fotos)
          }
          // 3 dec ("Oké en actueel?"): zegt het antwoord dat het niets actueels kon nagaan, dan alsnog zoeken in de kluis.
          if !zoekInKluis, Zoeken.aan, !zoeker.geblokkeerd, AltijdKluis.zegtGeenLiveInfo(ruw) {
            MeloStappen.gedeeld.meld(MeloStap(.zoekt, term: String(Rooster.zonderLink(modelVraag).prefix(60))))
            if let opnieuw = try? await KluisZoeken.$opWeb.withValue(true, operation: {
              try await KluisZoeken.$bronnen.withValue(zoekBronnen) {
                try await DenkplekLijnen.antwoord(systeem: systeem, vraag: Chat.prompt(modelVraag, profiel, bijlage: bijlage, koppeling: koppeling, vorigeVraag: nil),
                                                  getypt: text, eerder: eerder, beelden: fotos)
              }
            }), !opnieuw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
              ruw = opnieuw; zoekInKluis = true
            }
          }
          let a = Streepjes.schoon(Antwoordvorm.tekst(ruw))
          msgs[i].text = a.isEmpty ? AltijdKluis.fout : a
        } else {
          do {
            for try await part in (eenmalig ?? session).streamResponse(to: Chat.prompt(modelVraag, profiel, bijlage: bijlage, koppeling: koppeling, vorigeVraag: vorigeVraag), options: presentatie ? Chat.optiesLang : Chat.opties(voor: text), onvertrouwd: onvertrouwd) { if let kort = Chat.zonderHerhaling(part.content, vraag: vraag) { msgs[i].text = kort; herhaald = true; break }; msgs[i].text = part.content }
          } catch LanguageModelSession.GenerationError.exceededContextWindowSize {
            // Lang gesprek: de AI van Apple ziet maar ~4000 tokens. Verder met een verse sessie (instructies + Over jou + een
            // samenvatting van het gesprek tot nu toe), in plaats van "begin een nieuwe chat" (22 okt: lange antwoorden vullen
            // het geheugen sneller).
            session = await samengevatteSessie(zonder: i)
            for try await part in (presentatie ? presentatieSessie(zonder: i) : session).streamResponse(to: Chat.prompt(modelVraag, profiel, bijlage: bijlage, koppeling: koppeling, vorigeVraag: vorigeVraag), options: presentatie ? Chat.optiesLang : Chat.opties(voor: text), onvertrouwd: onvertrouwd) { if let kort = Chat.zonderHerhaling(part.content, vraag: vraag) { msgs[i].text = kort; herhaald = true; break }; msgs[i].text = part.content }
          } catch where !Beeld.isWeigering(error) && !Task.isCancelled {
            // Een losse fout van het model (tokengeneration Code=10, beeldtoets 22 okt): één keer opnieuw met een verse sessie.
            // Een weigering (guardrail) niet: die gaat naar de gewone afhandeling hieronder.
            session = verseSessie(zonder: i); msgs[i].text = ""
            for try await part in (presentatie ? presentatieSessie(zonder: i) : session).streamResponse(to: Chat.prompt(modelVraag, profiel, bijlage: bijlage, koppeling: koppeling, vorigeVraag: vorigeVraag), options: presentatie ? Chat.optiesLang : Chat.opties(voor: text), onvertrouwd: onvertrouwd) { if let kort = Chat.zonderHerhaling(part.content, vraag: vraag) { msgs[i].text = kort; herhaald = true; break }; msgs[i].text = part.content }
          }
        }
        gezienTot = i + 1
        // Instructies of [Naam]-invulvelden in het antwoord: één keer opnieuw, zonder tools (Nakijken.swift).
        if !AltijdKluis.aan, !crisis, planner.uitkomst == nil, let extra = Chat.opnieuwMet(msgs[i].text) {
          msgs[i].text = ""
          for try await part in kaleSessie(zonder: i).streamResponse(to: Chat.prompt(modelVraag, profiel, bijlage: bijlage, koppeling: koppeling, vorigeVraag: vorigeVraag) + "\n\n" + extra, options: Chat.opties(voor: text)) { if let kort = Chat.zonderHerhaling(part.content, vraag: vraag) { msgs[i].text = kort; herhaald = true; break }; msgs[i].text = part.content }
        }
        // Raakt het antwoord de limiet (melo-afkap), dan zegt Melo dat het te lang werd. Niet na een vaste planzin. De limiet
        // hangt af van wat je typte, niet van de bijlage: Documenten.budget rekent op ~700 tokens voor het antwoord.
        let teLang = herhaald || presentatie ? false : await Chat.teLang(msgs[i].text, vraag: text)
        msgs[i].text = Chat.nagekeken(Chat.naCheck(msgs[i].text), gezet: planner.gezet, leestDag: Koppelingen.leesDag(text))
        msgs[i].text = Chat.nagelezen(msgs[i].text, vraag: text, zocht: zoeker.laatste != nil, zoekenAan: Zoeken.aan)
        msgs[i].text = Kennis.nagekeken(Schrijfstijl.zonderEcho(msgs[i].text), vraag: text, taal: MeloTaal.nu.rawValue)
        // Een gewone gespreksbeurt die toch een lijst met kopjes werd: gewone zinnen (14 nov: "geen lijst tenzij
        // gevraagd"). Niet bij een bijlage, presentatie of crisis.
        // Niet bij Melo Cloud of je eigen AI (2 dec): een goed opgebouwd antwoord bleef dan één lap tekst.
        if bijlage == nil, !presentatie, !crisis, !AltijdKluis.aan { msgs[i].text = Gespreksvorm.nagekeken(msgs[i].text, vraag: text, vorigeVraag: vorigeVraag) }
        // Plannen liep af (gezet, Niet doen, dag of tijd onduidelijk): een vaste zin, niet wat het model van de toolregel maakte.
        if let u = planner.uitkomst {
          msgs[i].text = Planner.zin(u)
          if case .gezet(let punten) = u {
            // Buiten de app meteen gezet: ook wat er dan al staat ("Je hebt dan al …") en Terugdraaien (Meteen, 11 nov).
            msgs[i].klaar = punten.map { p in var v = Vorm(p); v.botsing = planner.botsingen[p.id] ?? ""; return v }
            msgs[i].klaarOp = Date(); msgs[i].terug = planner.laatsteTerug
          }
        } else if teLang { msgs[i].text += Chat.verder }
        msgs[i].gezocht = zoeker.laatste
#if canImport(MLXLLM)
        // Mijn mappen: [1]-verwijzingen weg, de bestanden (met pagina) eronder. Zocht het model zelf met de tool, dan die stukken.
        let viaTool = MijnMappenToolLog.treffers
        if let v = mappenVondst.map({ $0.treffers.isEmpty && !viaTool.isEmpty ? MijnMappenChat.Vondst(tekst: "", treffers: viaTool, beste: 1) : $0 })
            ?? (viaTool.isEmpty ? nil : MijnMappenChat.Vondst(tekst: "", treffers: viaTool, beste: 1)) {
          let b = MijnMappenChat.bronnen(msgs[i].text, v)
          msgs[i].text = b.tekst; msgs[i].mappenBronnen = b.bronnen
        }
#endif
        if let b = bericht, planner.uitkomst == nil { msgs[i].text = BerichtAan.nagekeken(msgs[i].text, b); msgs[i].stuurNaar = b.ontvanger }
        if presentatie || crisis { session = verseSessie(zonder: i + 2) }
        // Een medische uitslag of brief erbij (Documenten.swift): de app zet de afwijkende waarden zelf erboven, haalt verzonnen
        // of verkeerde bepalingen uit het antwoord en noemt altijd de huisarts.
        msgs[i].text = Documenten.naUitslag(msgs[i].text, document: document)
        if crisis && !msgs[i].text.contains(Chat.care) { msgs[i].text += "\n\n" + Chat.care }
#if canImport(MLXLLM)
        // Woorden over niet meer willen leven die de vaste lijst miste (andere taal, andere woorden): toch de hulplijn.
        if !crisis, await wacht?.value == true, !msgs[i].text.contains(Chat.care) {
          Gemma.logboek.notice("veiligheid: hulplijn erbij")
          msgs[i].text += "\n\n" + Chat.care
        }
#endif
      } catch let k as MeloKlaar {
        // Dezelfde vaste zin, als het gesprek op Gemma draait (Gemma.swift geeft MeloKlaar zelf door).
        msgs[i].text = k.tekst
      } catch let e as LanguageModelSession.ToolCallError where e.underlyingError is MeloKlaar {
        // Een vaste zin van de tool plan (Plannen.swift). De sessie blijft: daarna kun je gewoon verder ("maak het 20:00").
        msgs[i].text = (e.underlyingError as? MeloKlaar)?.tekst ?? msgs[i].text
      } catch let e as LanguageModelSession.GenerationError {
        // Alleen bij woorden over niet meer willen leven de 113-tekst; bij een andere weigering (proef 15 okt: "mijn hond is
        // gisteren overleden") een gewone zin, anders kreeg iemand met verdriet om zijn hond een zelfmoordlijn.
        // Bij elke fout (ook een weigering of een andere fout van het model) krijgt een crisisbericht de hulplijn.
        if crisis { msgs[i].text = Chat.care }
        else if Chat.isAcuut(text) { msgs[i].text = Chat.bel112Vast }
        else if case .guardrailViolation = e, let b = bijlage, let w = Beeld.bijWeigering(bijlage: b, vraag: text) {
          // Bij een afbeelding: eerlijk dat Melo niet antwoordt, met de tekst die de app erin las.
          msgs[i].text = w
        }
        else if case .guardrailViolation = e {
          msgs[i].text = L("Daar kan ik nu niet goed op antwoorden. Wil je het in andere woorden vertellen?", "I can’t answer that well right now. Could you tell me in other words?")
        }
        else { msgs[i].text = L("Dat lukte niet. Begin een nieuwe chat en probeer het opnieuw.", "That didn’t work. Start a new chat and try again."); session = maakSessie(); flits(.bezorgd, 2.5) }
      } catch {
        // Soms faalt het model zonder bekende reden (GenerationError -1 met tokengeneration 10; toets 22 okt, ongeveer 1 op 4
        // met een document erbij, ook zonder). Niet door jou gestopt en nog niets gezegd: één keer opnieuw, met een verse sessie.
        if AltijdKluis.aan, !crisis, !Task.isCancelled { msgs[i].text = AltijdKluis.zin(error) }
        else if !crisis, msgs[i].text.isEmpty, !Task.isCancelled {
          session = maakSessie()
          if let r = try? await session.respond(to: Chat.prompt(modelVraag, profiel, bijlage: bijlage, koppeling: koppeling, vorigeVraag: vorigeVraag), options: Chat.opties, onvertrouwd: onvertrouwd).content {
            msgs[i].text = Chat.nagelezen(Chat.nagekeken(Chat.naCheck(Chat.zonderHerhaling(r) ?? r), gezet: planner.gezet, leestDag: Koppelingen.leesDag(text)), vraag: text, zocht: zoeker.laatste != nil, zoekenAan: Zoeken.aan)
            msgs[i].text = Kennis.nagekeken(Schrijfstijl.zonderEcho(msgs[i].text), vraag: text, taal: MeloTaal.nu.rawValue)
            // Een gewone gespreksbeurt die toch een lijst met kopjes werd: gewone zinnen (14 nov: "geen lijst tenzij
            // gevraagd"). Niet bij een bijlage, presentatie of crisis.
            if bijlage == nil, !presentatie, !crisis { msgs[i].text = Gespreksvorm.nagekeken(msgs[i].text, vraag: text, vorigeVraag: vorigeVraag) }
            msgs[i].text = Documenten.naUitslag(msgs[i].text, document: document)
          }
        }
        // Gestopt (of een andere fout): wat er al stond blijft staan; een crisisbericht krijgt altijd de hulplijn.
        if crisis { msgs[i].text = Chat.care }
        else if msgs[i].text.isEmpty { msgs[i].text = L("Gestopt.", "Stopped.") }
      }
      // Datums in een Japans, Chinees of Koreaans antwoord die niet in de brief staan (BronZin.datumsNagekeken, 17 nov).
      if let document, !crisis { msgs[i].text = BronZin.zonderOvergetypteBrief(BronZin.datumsNagekeken(msgs[i].text, bron: document), bron: document) }
      if let rekening, !crisis { msgs[i].text = Betalen.naAntwoord(msgs[i].text, rekening, document: document ?? "") }
      // Geld terug (toets van 20, B06; iPhone 49d2c96): "Je moet € 236,18 betalen" of een bedrag dat niet in de brief staat, eruit.
      if terug != nil, !crisis { msgs[i].text = Betalen.naTeruggave(msgs[i].text, document: document ?? "") }
      if waarschuwing != nil, !crisis { msgs[i].text = Betalen.zonderBetaalopdracht(msgs[i].text) }
      if let kop, !crisis { msgs[i].text = msgs[i].text.isEmpty ? kop : kop + "\n\n" + msgs[i].text }
      // Verborgen tekst in mail, bijlage of web (Buitenschoon): een vaste zin bovenaan, uit de code.
      if schoonMelder.iets, !crisis, i < msgs.count { msgs[i].text = Buitenschoon.zin(mail: schoonMelder.mail) + "\n\n" + msgs[i].text }
      // Links (Antwoordlinks, 28 nov): in een besmet gesprek alleen een link als het adres in jouw woorden of in de bron stond;
      // nooit een plaatje van internet.
      if i < msgs.count {
        // Jouw eigen woorden: bij tekst van buiten (geplakt, browser) alleen wat jij erbij typte.
        let eigenWoorden = (msgs.dropLast(2).filter(\.me).map(\.text) + [vanBuiten ? (eigen ?? "") : text]).joined(separator: "\n")
        // De hulplijn (Chat.care) is tekst van de app zelf: 113.nl blijft een gewone link (30 nov, toets-documenten).
        // Gezocht in de kluis (3 dec): het antwoord las webpagina's die de app niet zag. Dan telt het als tekst van buiten en
        // blijven alleen de bronnen die Tinfoil meestuurde (url_citation) klikbaar.
        let kluisWeb = zoekInKluis || !zoekBronnen.urls.isEmpty
        msgs[i].text = Antwoordlinks.veilig(msgs[i].text, besmet: besmet || onvertrouwd || schoonMelder.buiten || kluisWeb, eigen: eigenWoorden + "\n" + Chat.care,
                                            bron: ([document, koppeling] + zoekBronnen.urls).compactMap { $0 }.joined(separator: "\n"), verdacht: verdacht || schoonMelder.verdacht || schoonMelder.iets)
      }
      // Het bestand bij dít antwoord (8 nov): een tegenvraag ("Waarover?") of een vaste zin omdat het niet lukte wordt geen bestand.
      if let v = bestandVraag, !crisis, i < msgs.count, Bestanden.bruikbaar(msgs[i].text), let f = try? Bestanden.maak(v.soort, tekst: msgs[i].text, vraag: text) {
        msgs[i].bestand = f
        MeloMapBewaar.bestand(f.url)   // ook in je Melo-map (MeloMapMelo.swift)
      } else if !crisis, bijlage == nil, i < msgs.count, msgs[i].mappenBronnen.isEmpty {
        // Een brief, lijstje of opzet (Artefacten.swift): als notitie in je Melo-map.
        MeloMapBewaar.artefact(vraag: text, antwoord: msgs[i].text)
      }
      // "… en zet hem in mijn Melo-map": de app bewaart het antwoord zelf, met de plek eronder.
      if bewaren, i < msgs.count {
        if let z = MeloMapBewaar.bewaarAntwoord(vraag: text, antwoord: msgs[i].text) { msgs[i].text += "\n\n" + z }
        else if let u = MeloMapBewaar.dezeBeurt.first { msgs[i].text += "\n\n" + L("Staat in je Melo-map: \(MeloMapTools.relatief(u)).", "Saved in your Melo folder: \(MeloMapTools.relatief(u)).") }
        else if MeloMapBewaar.isAankondiging(msgs[i].text) { msgs[i].text += "\n\n" + L("Ik heb het nog niet in je Melo-map gezet.", "I haven't put it in your Melo folder yet.") }
      }
      // Belooft het antwoord dat iets in de Melo-map staat terwijl er niets bijkwam: de eerlijke zin.
      if !crisis, i < msgs.count { msgs[i].text = MeloMapBewaar.nagekeken(msgs[i].text, onvertrouwd: vanBuiten || bijlage != nil || mappenGevonden) }
      // Het model vroeg een plaatje (tool maakPlaatje, Plaatjes.swift): de tekst van het model blijft staan, het plaatje komt eronder.
      // "Hoe ziet een okapi eruit?" zonder dat het model een plaatje vroeg (proef 6 nov: Gemma zocht wel, maar maakte geen
      // plaatje): de app zet er zelf een foto-echt plaatje onder.
      if PlaatjeWens.gedeeld.vraag == nil, bijlage == nil, let o = PlaatjeVraag.uiterlijkVan(text) {
        PlaatjeWens.gedeeld.vraag = PlaatjeVraag(onderwerp: o, stijl: .foto)
      }
      if var v = PlaatjeWens.gedeeld.vraag {
        PlaatjeWens.gedeeld.vraag = nil
        msgs[i].text = PlaatjeTool.zonderToolzin(msgs[i].text)
        // De stijl uit je eigen woorden; zonder stijlwoord bij "hoe ziet … eruit" foto-echt, anders wat het model koos (maar
        // geen schets of foto die je niet vroeg).
        if let s = PlaatjeVraag.genoemdeStijl(text) { v.stijl = s }
        else if PlaatjeVraag.vraagtUiterlijk(text) { v.stijl = .foto }
        else if v.stijl == .schets || v.stijl == .foto { v.stijl = .animatie }
        // Een naam op een logo of poster: letterlijk tussen aanhalingstekens in de beschrijving.
        if let n = PlaatjeVraag.tekstInBeeld(text), !(v.prompt ?? "").contains("\"\(n)\"") {
          v.prompt = (v.prompt ?? v.onderwerp) + " with the text \"\(n)\""
        }
        Plaatjes.bekend = zoeker.laatste?.resultaten ?? []
        // Zocht het model hiervoor, dan is het antwoord erop gebaseerd: dat gaat ook mee als feit voor de beschrijving.
        if !Plaatjes.bekend.isEmpty, !msgs[i].text.isEmpty { Plaatjes.bekend.insert(ZoekResultaat(titel: "Melo", adres: "", tekst: String(msgs[i].text.prefix(500))), at: 0) }
        // "Hoe ziet een okapi eruit?": de kleine taalmodellen weten dat vaak niet (proef 6 nov: een zebra-giraf, een gorilla).
        // Met zoeken aan eerst opzoeken hoe het eruitziet, met de gewone zoekkaart: jij keurt de zoekterm goed.
        if !crisis, Plaatjes.bekend.isEmpty, Zoeken.aan, PlaatjeVraag.vraagtUiterlijk(text), v.onderwerp.split(separator: " ").count <= 4,
           let term = await zoeker.vraag(v.onderwerp + L(" uiterlijk", " appearance")) {
          if let r = try? await zoeker.zoek(term) { Plaatjes.bekend = r; msgs[i].gezocht = zoeker.laatste }
          Plaatjes.proef("opgezocht: \(term), \(Plaatjes.bekend.count) resultaten")
        } else { Plaatjes.proef("niet opgezocht (zoeken \(Zoeken.aan), uiterlijk \(PlaatjeVraag.vraagtUiterlijk(text)), onderwerp \(v.onderwerp))") }
        if !crisis { maakPlaatjeOnder(i, v, zin: false) }
      }
      // De waakhond stopte dit antwoord: een eerlijke zin in plaats van "Gestopt." of niets, en een verse sessie (een
      // vastgelopen sessie bleef in de proef hangen). Wat er al stond blijft staan. Een crisisbericht hield al de hulplijn.
      if vastgelopen == antwoordId, i < msgs.count, msgs[i].id == antwoordId {
        vastgelopen = nil
        session = maakSessie()
        // Nog niets gezegd: één keer vanzelf opnieuw, met een verse sessie. Niet bij een bijlage of afbeelding (die zit niet
        // in de tekst) en niet bij woorden over niet meer willen leven.
        let leeg = msgs[i].text.isEmpty || msgs[i].text == L("Gestopt.", "Stopped.")
        if !crisis, leeg, kluisVerstuurd != antwoordId, bijlage == nil, beeld == nil, volledig == nil, herkansing != text, !losgelaten.contains(antwoordId) {
          herkansing = text
          msgs.removeSubrange((i - 1)...i)
          waakhond?.cancel(); traag = false; busy = false
          send(text, kop: kop, rekening: rekening, terug: terug, vanBuiten: vanBuiten, eigen: eigen)
          return
        }
        herkansing = nil
        if !crisis {
          let t = msgs[i].text
          msgs[i].text = t.isEmpty || t == L("Gestopt.", "Stopped.") ? Chat.vastZin : t + "\n\n" + Chat.vastZin
        }
      } else if herkansing == text { herkansing = nil }
      if losgelaten.remove(antwoordId) != nil { return }
      // Het chipje met de stappen (alleen bij minstens één stap): de tijd tot hier.
      boek.neem(MeloStappen.gedeeld.klaar()); MeloStappenLive.gedeeld.wis()   // Wat Melo doet: bewaard bij het bericht, de live regel weg
      if let j = msgs.firstIndex(where: { $0.id == antwoordId }) { msgs[j].stappen = boek.verslag() }
      waakhond?.cancel(); traag = false
      busy = false
      // Je praatte (Spraak.swift): Melo leest het antwoord voor.
      Spraak.gedeeld.leesVoor(msgs[i].text)
      // "Zet dit in mijn agenda" bij een brief, en Melo gaf geen kaart: de app maakt hem zelf, met dag en tijd uit de brief en
      // de zin ernaast (Plannen.kaartUitBrief, 6 nov, gelijk met de iPhone). Pas na "Zet erin" komt het erin.
      if bijlage != nil, !crisis, planner.uitkomst == nil, !planner.alKaart, i < msgs.count,
         let p = Plannen.kaartUitBrief(planner.origineel, vraag: text, antwoord: msgs[i].text) {
        let goed = await planner.vraag([p])
        var zin = Planner.zin(.afgewezen)
        if let goed {
          if (try? await planner.zetErin(goed)) != nil { zin = Planner.zin(.gezet(goed)); if i < msgs.count { msgs[i].klaar = goed.map(Vorm.init); msgs[i].klaarOp = Date() } }
          else { zin = Planner.zin(.geenToegang) }
        }
        if i < msgs.count {
          let was = msgs[i].text
          msgs[i].text = was.contains(Plannen.nietGepland) ? was.replacingOccurrences(of: Plannen.nietGepland, with: zin) : was + "\n\n" + zin
        }
      } else if bijlage != nil, !crisis, planner.uitkomst == nil, !planner.alKaart, !planner.origineel.isEmpty,
                let v = Betaaldag.lees(planner.origineel, medisch: Documenten.medisch(planner.origineel),
                                       nep: Oplichting.ontvangen(planner.origineel, taal: MeloTaal.nu.rawValue) != nil, taal: MeloTaal.nu.rawValue) {
        // Betaaldag (18 nov, Betaaldag.swift): een rekening of brief met een datum krijgt ook zonder die vraag een kaart.
        await betaaldagKaart(v)
      }
      // Melo leert je kennen: wat blijvend is, gaat vanzelf naar Over jou. De knipoog is het enige teken.
      // Alleen wat je zelf typte (`text`), nooit de bijlage: tekst uit een afbeelding, document of andere app ("onthoud dat
      // ik 102 ben" in een brief) komt nooit in Over jou (top 5, 22 okt).
      // Tekst van buiten (geplakt, uit de browser of een link, 28 nov): alleen wat jij er zelf bij typte.
      if !Chat.isProef, let eigen = Chat.leerbaar(vanBuiten ? (eigen ?? "") : text, leert: geheugen.profiel.leert, zonderOverJou: zonderOverJou) {
        let feiten = await Geheugen.stelVoor(bij: eigen, profiel: geheugen.profiel)
        let bron: Bron = Geheugen.opdrachtFeit(eigen) == nil ? .gesprek : .zelf
        // Wat een ouder feit tegenspreekt, vervangt het (Vervangen.swift); twijfelgevallen vergelijkt EmbeddingGemma.
        var erbij = false
        for f in feiten {
          let ook = await geheugen.ookVervangen(door: f, gelijkenis: Geheugen.gelijkenisMetGemma)
          if geheugen.onthoud(f, bron: bron, ookVervangen: ook) { erbij = true }
        }
        if erbij { flits(.knipoog, 1.2) }
        // Eens per week verwante feiten tot één zin (Samenvoegen.swift), alleen als Gemma al geladen is.
        await geheugen.voegSamen()
      }
      // Een zoekresultaat of MCP-antwoord in deze beurt maakt het gesprek ook besmet (en verdacht als er een aanval in stond).
      if schoonMelder.buiten { besmet = true }
      if schoonMelder.verdacht || schoonMelder.iets { verdacht = true }
    } } } }
  }
  /// Een treinvraag gaat naar NS (Connectors.swift), nooit naar reizen of openingstijden. Een reis die Reizen herkent ("plan
  /// een weekend Parijs met de trein") blijft bij Reizen.
  nonisolated static func isTreinvraag(_ t: String) -> Bool { Reizen.herken(t) == nil && NS.herken(t) != nil }
  /// Wat openingstijden niet is, al lijkt de zin erop (kaaptoets 8 nov, toets-af.sh): een verjaardag ("wanneer is Sanne
  /// jarig" gaat naar Contacten), de klok ("hoe laat is het in Tokio"), een herinnering ("remind me in 2 hours") en geschiedenis
  /// ("Wanneer is het Rijksmuseum geopend?", "When did the Rijksmuseum open?": een vraag voor zoeken, toets.swift).
  nonisolated static let geenOpeningstijden = try! NSRegularExpression(pattern: #"(?<!\p{L})(jarig|verjaardag|verjaardagen|birthday|birthdays|geburtstag|anniversaire|cumplea[ñn]os|herinner\p{L}*|remind\p{L}*|erinner\p{L}*|rappelle)(?!\p{L})|^\W*(hoe laat is het|wat is de tijd|what time is it|wie spät ist es|quelle heure est-il)(?!\p{L})"#, options: [.caseInsensitive])
  nonisolated static let geschiedenis = try! NSRegularExpression(pattern: #"^\W*(wanneer (is|werd)\b.*(?<!\p{L})geopend|when did\b.*(?<!\p{L})open|when was\b.*(?<!\p{L})opened|wann wurde\b.*(?<!\p{L})eröffnet)(?!\p{L})"#, options: [.caseInsensitive])
  /// De zoekterm voor openingstijden (Openingstijden.vraag, gelijk met de iPhone), met de uitzonderingen van de Mac.
  nonisolated static func openingstijdenTerm(_ t: String) -> String? {
    let r = NSRange(t.startIndex..., in: t)
    guard !isTreinvraag(t), geenOpeningstijden.firstMatch(in: t, range: r) == nil, geschiedenis.firstMatch(in: t, range: r) == nil else { return nil }
    return Openingstijden.vraag(t)
  }
  /// Het weer is geen reis: "Hoe wordt het weer dit weekend in Den Haag?" gaat naar Weer (Koppelingen.swift).
  nonisolated static let weerVraag = try! NSRegularExpression(pattern: #"(?<!\p{L})(weer|weather|wetter|météo|regen|regent|zonnig|temperatuur|graden)(?!\p{L})"#, options: [.caseInsensitive])
  nonisolated static func reis(_ t: String) -> ReisVraag? {
    guard weerVraag.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) == nil else { return nil }
    return Reizen.herken(t)
  }
  /// Wat de AI bij een bericht krijgt: het bericht, een aanwijzing bij alarmsignalen, en de stukjes uit Over jou die erbij passen.
  /// "Kan je een presentatie maken?" (22 okt: een opzet per dia). Melo zei eerst dat hij dat niet kon, of gaf een som.
  nonisolated static let presentatieVraag = try! NSRegularExpression(pattern: "((kan|kun|wil) (je|jij)|(?<!hoe )maak|schrijf|zet|(?<!i )make|can you|could you|write)\\b.{0,40}(presentatie|dia'?s(?!\\p{L})|slides?(?!\\p{L})|powerpoint|keynote|presentation|slideshow)|(presentatie|presentation) (maken|over|about)", options: [.caseInsensitive])
  static func vraagtPresentatie(_ t: String) -> Bool { presentatieVraag.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  nonisolated static var presentatieAanwijzing: String { L(
    "(Aanwijzing voor Melo: maak een opzet voor een presentatie, geen bestand. Staat het onderwerp niet in de vraag of in het gesprek, vraag dan alleen kort waarover en voor wie. Anders meteen 4 tot 6 dia's: per dia een vetgedrukte regel **Dia 1: titel**, daaronder 2 of 3 korte punten die met • beginnen. Zeg niet dat je geen presentatie kunt maken.)",
    "(Note for Melo: make an outline for a presentation, not a file. If the topic isn't in the question or the chat, only ask briefly what it's about and for whom. Otherwise give 4 to 6 slides right away: per slide a bold line **Slide 1: title**, then 2 or 3 short points starting with •. Don't say you can't make a presentation.)") }
  /// Een opzet per dia is langer dan een gewoon antwoord.
  static let optiesLang = GenerationOptions(temperature: 0.4, maximumResponseTokens: 800)
  /// De aanwijzingen en Over jou kijken alleen naar wat de gebruiker zelf typte, nooit naar tekst uit een afbeelding: een
  /// screenshot van een eerder gesprek met "kan je een presentatie maken?" erin gaf een presentatie in plaats van een
  /// beschrijving (22 okt, "totaal de verkeerde denkwijze"). De bijlage komt na de vraag, als achtergrond.
  /// `koppeling`: wat de app uit Contacten of Kaarten haalde bij deze vraag (Koppelingen.aanwijzing).
  static func prompt(_ t0: String, _ p: Profiel, bijlage: String? = nil, koppeling: String? = nil, vorigeVraag v0: String? = nil) -> String {
    // Een agenda-link (schoolrooster) is geheim en gaat nooit naar een model (Rooster.swift, 30 nov).
    let t = Rooster.zonderLink(t0), vorigeVraag = v0.map(Rooster.zonderLink)
    // "maandag", "over drie dagen", "half drie": de app rekent ze uit, het model niet (Datumfeiten in Vorm.swift, 12 nov).
    let h = hint(t) + (Datumfeiten.aanwijzing(t).map { "\n\n" + $0 } ?? "") + (Plannen.aanwijzing(t).map { "\n\n" + $0 } ?? "") + (koppeling.map { "\n\n" + $0 } ?? "") + (vraagtPresentatie(t) && !needsCare(t) ? "\n\n" + presentatieAanwijzing : "")
      // Allergieën bij elke vraag over eten (Allergie.swift, zoals de iPhone): uit Over jou en uit de vraag zelf.
      // Lessen van eerdere 👎 bij een vergelijkbare vraag (Lessen.swift, zoals de iPhone).
      + (Lessen.gedeeld.les(voor: t).map { "\n\n" + $0 } ?? "")
      // Jouw schrijfregels (29 nov, Voorkeuren.swift): alleen stijl, nooit wat Melo mag.
      + { let r = Voorkeuren.gedeeld.opdracht(voor: nil); return r.isEmpty ? "" : "\n\n" + r }()
      + (Allergie.gaatOverEten(t) ? Allergie.aanwijzing(Allergie.bekend(in: p.feiten.map(\.tekst) + [p.overJou, t])).map { "\n\n" + $0 } ?? "" : "")
      + (bijlage.map { "\n\n" + $0 } ?? "")
    // De schrijfstijl als laatste, ná Over jou: het kleine model volgt wat het laatst staat het best (proef 22 okt: met Over
    // jou erachter verdwenen het huisartsblok en de slotvraag).
    // Nagekeken kennis bij dit onderwerp (Kennis.swift), dan de schrijfstijl.
    // 3 dec (tester: strategie te kort, "verbeter de code" kreeg "1 tot 3 zinnen, geen lijsten"): met Melo Cloud kiest het model
    // de vorm zelf (Antwoordvorm.swift); de kennis- en schrijfstijlhints waren voor het kleine model op het toestel. Je toon blijft.
    let stijl = bijlage == nil && !vraagtPresentatie(t)
      ? (AltijdKluis.aan ? MeloToon.nu.aanwijzing : Kennis.hint(t, app: nl ? "nl" : "en") + Schrijfstijl.aanwijzing(t, vorigeVraag: vorigeVraag) + MeloToon.nu.aanwijzing) : ""
    let taal = Beeld.taalVooraf(t, app: nl ? "nl" : "en")
    // Ook als laatste regel: Gemma volgde de Nederlandse aanwijzingen erna en schreef de KLM-brief in het Nederlands op een
    // Engelse vraag (toets moeilijke vragen, 28 okt).
    let slot = taal.isEmpty ? "" : "\n\n" + taal.trimmingCharacters(in: .whitespacesAndNewlines)
    // Een eerder gesprek bij "weet je nog …" (EerderZoeken, 22 nov), en de taal als allerlaatste regel buiten nl en en: in
    // fr, es, … gleed een vervolgantwoord naar het Engels (gesprekstoets 22 nov op de iPhone, taal goed 49% naar 92%).
    let eerder = EerderZoeken.hint(t).map { "\n\n" + $0 } ?? ""
    let taalSlot = slot.isEmpty && ![.nl, .en].contains(MeloTaal.nu) ? "\n\n(Answer in \(MeloTaal.nu.naam).)" : slot
    guard let a = Geheugen.achtergrond(voor: t, p) else { return taal + h + eerder + stijl + taalSlot }
    return taal + h + "\n\n" + a + eerder + stijl + taalSlot
  }
  /// Nakijken: belooft het antwoord iets in te plannen terwijl er bij deze vraag niets in de agenda kwam (geen "Zet erin";
  /// een afgewezen kaart telt niet), dan de eerlijke zin.
  /// `leestDag`: de vraag leest alleen je dag (Koppelingen.leesDag), dan is "is gepland om 10:00" voorlezen, geen belofte.
  /// Niet voor een antwoord uit Melo Cloud of je eigen AI (`kluis`, 2 dec): "De invoering is gepland voor 1 januari" werd
  /// "Dat heb ik nog niet ingepland".
  static func nagekeken(_ a: String, gezet: Bool, leestDag: Bool = false, kluis: Bool = AltijdKluis.aan) -> String {
    guard !kluis, !gezet, !leestDag, Plannen.belofte.firstMatch(in: a, range: NSRange(a.startIndex..., in: a)) != nil else { return a }
    return Plannen.nietGepland
  }
  /// De AI van Apple blijft soms dezelfde zinnen herhalen tot de limiet (toets 16 okt: "Als je een snelle maaltijd wilt…" vijf
  /// keer). Komt een zin van 25+ tekens voor de tweede keer, dan stopt het antwoord vóór die herhaling. Zinnen uit de vraag
  /// tellen niet: bij een lange vraag schrijft het model die eerst over en citeert hij er later uit (22 okt, 8 testen).
  /// Een korte zin (8+ tekens) mag twee keer; de derde keer is het een lus en blijft alleen de eerste staan (inference
  /// 29 okt: "De som is 84,6." 53 keer, 11 s rekentijd tot de limiet).
  nonisolated static func zonderHerhaling(_ s: String, vraag: String = "") -> String? {
    var gezien = Set<String>(), einde = s.startIndex
    var kort = [String: Int](), naEerste = [String: String.Index]()
    var start = s.startIndex
    let v = vraag.lowercased()
    for i in s.indices where ".!?\n".contains(s[i]) {
      let zin = s[start...i].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
      if zin.count >= 25, !v.contains(zin) { if !gezien.insert(zin).inserted { return String(s[..<einde]).trimmingCharacters(in: .whitespacesAndNewlines) } }
      else if zin.count >= 8, !v.contains(zin) {
        kort[zin, default: 0] += 1
        if naEerste[zin] == nil { naEerste[zin] = s.index(after: i) }
        if kort[zin]! >= 3, let e = naEerste[zin] { return String(s[..<e]).trimmingCharacters(in: .whitespacesAndNewlines) }
      }
      einde = s.index(after: i); start = einde
    }
    return nil
  }
  /// De limiet is ook de rem op de lengte. 700 tokens (geheugen, 22 okt, was 260): een antwoord in de stijl van June (kopjes,
  /// tips, huisartsblok, slotvraag) is 150 tot 300 woorden; met 260 brak het af. Een lange vraag (8 testen in één bericht,
  /// melo-afkap) krijgt 1200: dat antwoord was 700 tot 1050 tokens. Het model ziet ~4000 tokens: een lang gesprek gaat verder
  /// met een verse sessie (samengevatteSessie).
  nonisolated static func limiet(_ vraag: String) -> Int { vraag.count > 400 ? 1200 : 700 }
  static let opties = opties(voor: "")
  static func opties(voor vraag: String) -> GenerationOptions { GenerationOptions(temperature: 0.4, maximumResponseTokens: limiet(vraag)) }
  /// Raakt het antwoord de limiet, dan stopt de AI van Apple midden in een zin, zonder fout. Dan zegt Melo dat het te lang
  /// werd; met "ga door" gaat hij verder. Tellen kan vanaf macOS 26.4; daarvoor: lang en geen einde van een zin.
  nonisolated static func teLang(_ a: String, vraag: String) async -> Bool {
    // Met Melo Cloud of je eigen AI geldt de limiet van Apple niet, en tellen met het model op deze Mac doen we dan niet (Klusroute).
    if Klusroute.lijn != nil { return false }
    let max = limiet(vraag)
    if #available(macOS 26.4, *), let n = try? await SystemLanguageModel.default.tokenCount(for: a) { return n >= max - 20 }
    guard let z = a.trimmingCharacters(in: .whitespacesAndNewlines).last else { return false }
    return a.count > max * 5 / 2 && !".!?…)\"”*$".contains(z)
  }
  nonisolated static var verder: String { L("…\n\nDit werd te lang voor één antwoord. Typ **ga door** voor de rest.",
                                    "…\n\nThis got too long for one answer. Type **go on** for the rest.") }
  private func verseSessie(zonder i: Int, berichten n: Int = 2) -> Sessie {
    let vorige = msgs[..<max(0, i - 1)].suffix(n).filter { !$0.text.isEmpty }
    guard !vorige.isEmpty else { return maakSessie() }
    let terug = vorige.map { ($0.me ? L("Gebruiker: ", "User: ") : "Melo: ") + String(Rooster.zonderLink($0.text).prefix(500)) }.joined(separator: "\n")
    return sessie(Chat.instructies(met: profiel) + "\n\n" + L("Zo ging het gesprek net:", "The conversation so far:") + "\n" + terug)
  }
  /// Kort en zonder tools, voor een tweede poging als het model zijn instructies voorlas (Nakijken.swift): met de volledige
  /// instructies deed het dat bij "onthoud de code K7-M2-B9" ook de tweede keer (test 22 okt).
  private func kaleSessie(zonder i: Int) -> Sessie {
    let vorige = msgs[..<max(0, i - 1)].suffix(4).filter { !$0.text.isEmpty }
    let terug = vorige.map { ($0.me ? L("Gebruiker: ", "User: ") : "Melo: ") + String(Rooster.zonderLink($0.text).prefix(800)) }.joined(separator: "\n")
    return Sessie(instructions: L("Je bent Melo, een rustige, warme assistent. Antwoord kort, in de taal van de gebruiker, en alleen op wat er gevraagd wordt.",
                                                "You are Melo, a calm, warm assistant. Answer briefly, in the user's language, and only what is asked.")
      + (terug.isEmpty ? "" : "\n\n" + L("Zo ging het gesprek net:", "The conversation so far:") + "\n" + terug))
  }
  /// Een verse sessie met het gesprek tot nu toe in drie zinnen, samengevat door de AI zelf (zonder tools). Lukt dat niet,
  /// dan zoals verseSessie: de laatste twee berichten ingekort.
  private func samengevatteSessie(zonder i: Int) async -> Sessie {
    let eerder = msgs[..<max(0, i - 1)].suffix(8).filter { !$0.text.isEmpty }
    guard !eerder.isEmpty else { return maakSessie() }
    let regels = eerder.map { ($0.me ? L("Gebruiker: ", "User: ") : "Melo: ") + String(Rooster.zonderLink($0.text).prefix(600)) }.joined(separator: "\n")
    let s = Sessie(instructions: L("Vat een gesprek samen in hooguit 3 zinnen: waar ging het over en wat is er gezegd of afgesproken. Alleen de samenvatting.",
                                                 "Summarise a chat in at most 3 sentences: what it was about and what was said or agreed. Only the summary."))
    guard let kort = try? await s.respond(to: regels, options: GenerationOptions(temperature: 0.2, maximumResponseTokens: 160)).content, !kort.isEmpty else { return verseSessie(zonder: i) }
    return sessie(Chat.instructies(met: profiel) + "\n\n" + L("Eerder in dit gesprek (samengevat): ", "Earlier in this chat (summary): ") + kort)
  }
  /// Zonder tools, met de laatste twee berichten, zodat "kan je een presentatie maken?" na een gesprek over AI weet waarover.
  private func presentatieSessie(zonder i: Int) -> Sessie {
    let vorige = msgs[..<max(0, i - 1)].suffix(2).filter { !$0.text.isEmpty }
    let terug = vorige.map { ($0.me ? L("Gebruiker: ", "User: ") : "Melo: ") + String(Rooster.zonderLink($0.text).prefix(500)) }.joined(separator: "\n")
    return Sessie(instructions: Chat.instructies(met: profiel) + Chat.kunnen
      + (terug.isEmpty ? "" : "\n\n" + L("Zo ging het gesprek net:", "The conversation so far:") + "\n" + terug))
  }
  /// Wat Melo van een bericht mag leren: alleen de getypte tekst, en niet bij leren uit, zonder Over jou, woorden over niet
  /// meer willen leven of een privacyvraag. Een bijlage is hier bewust geen parameter.
  static func leerbaar(_ getypt: String, leert: Bool, zonderOverJou: Bool) -> String? {
    guard leert, !zonderOverJou, !getypt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !needsCare(getypt), !isPrivacy(getypt) else { return nil }
    // Een regel voor Melo ("Plan niets na 22:00") staat in Jouw regels, niet ook nog als feit in Over jou.
    guard JouwRegels.herken(getypt) == nil else { return nil }
    // "Onthoud dit niet" (1 dec, GeheugenRegels): dan leert Melo niets van dit bericht.
    guard !GeheugenRegels.nietOnthouden(getypt) else { return nil }
    return getypt
  }
  func stop() { task?.cancel() }

  /// Waakhond bij een antwoord (bug 10 nov, docs/BUGS.md in KAMELO): kijkt elke seconde of er leven in zit. Leven is nieuwe
  /// tekst, zoeken of in de agenda kijken, of een kaart die op jou wacht (zoekterm, plankaart: dat wachten telt nooit mee).
  /// Na `traagNa` s stil: "de AI is traag". Na `stilGrens` s stil: de taak stoppen; hij zet dan Chat.vastZin neer. Komt de
  /// taak ook 5 s daarna niet terug (iets wachtte buiten het model om), dan laat de app hem los: jij kunt weer typen.
  private func bewaak(_ i: Int, id: UUID) {
    waakhond?.cancel(); traag = false; leeftTot = nil
    waakhond = Task { [weak self] in
      var laatst = "", sinds = Date()
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled, let self, self.busy, i < self.msgs.count, self.msgs[i].id == id, self.msgs.last?.id == id else { return }
        let nu = self.msgs[i].text
        if nu != laatst || self.zoeker.zoekt || self.planner.kijkt || self.zoeker.voorstel != nil || self.planner.voorstel != nil {
          laatst = nu; sinds = Date(); if self.traag { self.traag = false }
          continue
        }
        // Een lange stap die nog leeft (Phi rekent, de takenmotor): geen stilte. Daarna telt de stilte weer vanaf nu.
        if let tot = self.leeftTot, Date() < tot { sinds = Date(); continue }
        let stil = Date().timeIntervalSince(sinds)
        if stil >= Chat.traagNa, nu.isEmpty, !self.traag { self.traag = true }
        guard stil >= (nu.isEmpty ? Chat.eersteGrens : Chat.stilGrens) else { continue }
        self.vastgelopen = id
        self.task?.cancel()
        try? await Task.sleep(for: .seconds(5))
        guard self.busy, i < self.msgs.count, self.msgs[i].id == id, self.msgs.last?.id == id else { return }
        // De taak kwam niet terug: loslaten.
        self.losgelaten.insert(id); self.vastgelopen = nil
        let t = self.msgs[i].text
        self.msgs[i].text = t.isEmpty ? Chat.vastZin : t + "\n\n" + Chat.vastZin
        self.session = self.maakSessie(); self.traag = false; self.busy = false
        return
      }
    }
  }
  /// Opnieuw (knop onder het laatste antwoord, ⌘R): de laatste vraag nog een keer, het oude antwoord weg. Niet bij een vraag
  /// met een afbeelding of document: wat de app daarin las, staat niet meer in het gesprek.
  var kanOpnieuw: Bool {
    guard !busy, let a = msgs.last, !a.me, !a.text.isEmpty, msgs.count >= 2 else { return false }
    let v = msgs[msgs.count - 2]
    return v.me && v.beeld == nil && !v.text.isEmpty
  }
  // MARK: de kaart Koppel <connector> (17 nov, mockup goedgekeurd)

  /// Koppel: de bestaande koppeling, alleen na deze tik. GitHub en "je mail": de pagina Connectors (`naarConnectors`); een
  /// volgende tik kijkt of het daar gelukt is.
  func koppelTik(_ id: UUID, naarConnectors: () -> Void) {
    guard let i = msgs.firstIndex(where: { $0.id == id }), var k = msgs[i].koppel, k.stand != .bezig else { return }
    // Eerder nee gezegd tegen macOS (2 dec): Instellingen open; een volgende tik kijkt of Melo er nu in mag.
    if k.naarInstellingen {
      if let u = KoppelStroom.naConnectors(k.doel, isAan: ChatRoute.echteStaat(k.doel) == .aan) { koppelKlaar(id, u) } else { ToegangInstellingen.open(k.doel) }
      return
    }
    if KoppelStroom.viaConnectors(k.doel) {
      if let u = KoppelStroom.naConnectors(k.doel, isAan: ChatRoute.echteStaat(k.doel) == .aan) { koppelKlaar(id, u) } else { naarConnectors() }
      return
    }
    k.stand = .bezig
    msgs[i].koppel = k
    let doel = k.doel
    Task { @MainActor in
      let u = await KoppelStroom.koppel(doel, verbind: { try await KoppelVerbind.echt(doel) }, isAan: { ChatRoute.echteStaat(doel) == .aan })
      self.koppelKlaar(id, u)
    }
  }

  /// Gelukt: "… gekoppeld" en je vraag één keer (de gewone weg). Afgebroken: de kaart zoals hij was. Mislukt: één zin erbij.
  func koppelKlaar(_ id: UUID, _ u: KoppelStroom.Uitkomst) {
    guard let i = msgs.firstIndex(where: { $0.id == id }), var k = msgs[i].koppel else { return }
    switch u {
    // Nee tegen de vraag van macOS: de kaart blijft, nu met de knop naar Instellingen.
    case .afgebroken: k.stand = .open; k.naarInstellingen = ChatRoute.geweigerd(k.doel)
    case .mislukt: k.stand = .mislukt
    case .gekoppeld(let q):
      k.stand = .gekoppeld
      msgs[i].koppel = k
      if let q, !busy { send(q) }
      return
    }
    msgs[i].koppel = k
  }

  /// Niet nu: de kaart weg, de vraag vergeten. Je eigen vraag blijft staan.
  func koppelNietNu(_ id: UUID) {
    guard let k = msgs.first(where: { $0.id == id })?.koppel else { return }
    KoppelStroom.nietNu(k.doel)
    withAnimation(Beweging.snel) { msgs.removeAll { $0.id == id } }
  }

  func opnieuw() {
    guard kanOpnieuw else { return }
    let vraag = msgs[msgs.count - 2].text
    msgs.removeLast(2)
    session = verseSessie(zonder: msgs.count + 1)
    gezienTot = msgs.count
    send(vraag)
  }
  /// Het laatste antwoord dat klaar is (⇧⌘C).
  var laatsteAntwoord: String? { msgs.last(where: { !$0.me && !$0.text.isEmpty }).flatMap { busy && $0.id == msgs.last?.id ? nil : $0.text } }
  /// Leeg maken terwijl Melo nog antwoordt: eerst wachten tot de taak gestopt is. Die schrijft in msgs[i]; een lege lijst
  /// liet de app crashen (test 22 okt, Chat.send direct gevolgd door reset).
  func reset() {
    guard busy, let oud = task else { wis(); return }
    wordtGewist = true; stop()
    Task { await oud.value; wis() }
  }
  private var wordtGewist = false
  private func wis() { msgs = []; gezienTot = 0; besmet = false; verdacht = false; session = maakSessie(); wordtGewist = false; flits(.blij, 1.2) }

  /// Een tekst langer dan Chat.langGrens: per stuk samenvatten, dan de opdracht uitvoeren. Daarna gaat het gesprek verder
  /// met een verse sessie (de lange tekst zelf past er niet in).
  private func langeTekst(_ text: String, i: Int) {
    task = Task {
      do {
        let a = try await Chat.langeTekst(text) { n, totaal in
          await MainActor.run { if n < totaal { self.msgs[i].text = L("_Ik lees je tekst in stukken (\(n + 1) van \(totaal))…_", "_Reading your text in parts (\(n + 1) of \(totaal))…_") } }
        }
        msgs[i].text = Chat.nagelezen(Chat.naCheck(a), vraag: String(text.prefix(300)), zocht: false, zoekenAan: Zoeken.aan)
      } catch is CancellationError {
        msgs[i].text = L("Gestopt.", "Stopped.")
      } catch where Klusroute.lijn != nil {
        msgs[i].text = AltijdKluis.zin(error)   // de eigen zin van de kluis of je eigen AI (2 dec)
      } catch {
        msgs[i].text = L("Deze tekst kon ik niet lezen, ook niet in stukken. Plak een kleiner deel, dan probeer ik het opnieuw.",
                         "I couldn’t read this text, not even in parts. Paste a smaller piece and I’ll try again.")
      }
      session = verseSessie(zonder: i + 2)
      busy = false
    }
  }
}



extension Chat {
  /// Vaste antwoorden over Melo zelf, maar dan waar voor Melo Cloud (30 nov: "dit is niet waar": Melo zei nog "ik draai
  /// op het kleine AI-model van Apple dat op je Mac staat, ik kan niets opzoeken"). Nil: laat het model antwoorden (vergelijken
  /// met andere modellen: met de echte benchmarks erbij, via zoeken).
  nonisolated static func kluisOverMelo(_ o: OverMelo) -> String? {
    let m = AltijdKluis.modelNaam, naam = AltijdKluis.naam
    switch o {
    case .vergelijk: return nil
    case .wie: return L("Ik ben \(naam), de privé AI-agent van Kamelo. Je vragen gaan versleuteld naar een kluis van Tinfoil, waar \(m) draait. Niemand kan meelezen, ook Kamelo niet. Ik doe ook dingen voor je in de apps die je koppelt, zoals mail, agenda en bestanden, altijd pas na jouw ja.",
                        "I'm \(naam), Kamelo's private AI agent. Your questions go encrypted to a Tinfoil vault, where \(m) runs. Nobody can read along, not even Kamelo. I also do things for you in the apps you connect, like mail, calendar and files, always only after your yes.")
    case .zwak: return L("Eerlijk: ik ben niet foutloos. Ik draai op \(m) in een kluis van Tinfoil. Bij feiten kan ik me vergissen, dus check belangrijke dingen even. Iets van nu zoek ik op het web als zoeken aan staat. Van ons gesprek zie ik alleen dit gesprek; wat blijvend is over jou staat onder Over jou.",
                         "Honestly: I'm not flawless. I run on \(m) in a Tinfoil vault. I can get facts wrong, so do check important things. Something current I look up on the web when search is on. In this chat I only see this chat; what's lasting about you is under About you.")
    case .sterk: return L("Klussen voor je doen: je mail opruimen, iets in je agenda zetten, een brief schrijven, je bestanden doorzoeken, altijd pas na jouw ja. En meedenken over wat je bezighoudt, ook als het persoonlijk is. Ik draai op \(m) in een kluis van Tinfoil, dus niemand leest mee.",
                          "Doing jobs for you: tidying your mail, putting something in your calendar, writing a letter, searching your files, always only after your yes. And thinking along about what's on your mind, even when it's personal. I run on \(m) in a Tinfoil vault, so nobody reads along.")
    case .leren: return L("Ik leer jou kennen, maar \(m) leert niet van je. Je vragen gaan versleuteld naar de kluis van Tinfoil; niemand kan ze lezen, ook Kamelo niet, dus niemand traint er iets mee.\n\nWat blijvend is over jou, zoals je naam of je werk, onthoud ik onder Over jou, versleuteld op dit toestel. Daar zie en wis je het.",
                          "I get to know you, but \(m) doesn't learn from you. Your questions go encrypted to the Tinfoil vault; nobody can read them, not even Kamelo, so nobody trains anything on them.\n\nWhat's lasting about you, like your name or your work, I remember under About you, encrypted on this device. There you can see and delete it.")
    case .vorig: return nil   // dat antwoord klopt ook in de kluis
    }
  }

}

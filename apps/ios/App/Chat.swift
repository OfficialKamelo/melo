// Het hoofdscherm van de app (17 okt 2026, vervangt het proefscherm): chatten met Melo, zoals in ChatGPT maar op de iPhone zelf.
// Leeg: Melo groot in het midden met één vraag. Daarna de berichten, Melo klein bovenaan (luistert, denkt, praat). Hetzelfde
// gesprek en dezelfde regels als in het toetsenbord (Gedeeld/MeloGesprek.swift). Zonder Apple Intelligence (iPhone 12): geen
// chat (koers 17 okt, docs/KOERS.md). Het scherm zegt dat het toetsenbord waarschuwt, zonder invoerveld. Melo's eigen AI voor
// die iPhones (Gemma via MLX) is eruit (17 okt: "als de lokale modellen beter zijn"); bewaard in geparkeerd/lokale-ai-17okt.
// Proef: `-tekst "…"` zet een vraag in het veld en opent het toetsenbord.
// 1.1 (21 okt): hulpmiddelen voor de AI van Apple. Plannen in Agenda en Herinneringen (gratis, Plannen.swift), zoeken op
// het web (Zoeken.swift: Brave voor iedereen binnen het gratis tegoed, anders Wikipedia) en mails maken (alleen Plus, Mailen.swift). Elk met een
// kaart boven het invoerveld: er gebeurt niets zonder jouw tik.
// 22 okt: afbeeldingen (de + in het invoerveld, App/Bijlage.swift; de app leest ze met Vision, Gedeeld/Beeld.swift) en
// rekenen (de tool reken, Gedeeld/Rekenen.swift: het model kiest zelf, de app rekent).
// Melo-taken (22 okt, Plus): "elke ochtend…" of "plan drie keer sporten waar ik tijd heb" wordt een taak (Taken.swift,
// TakenLijst.swift): de kaart TaakKaart, de knop Taken en het scherm TakenScherm.
// 26 okt: het ontwerp van Melo voor Mac op de iPhone. Leeg: één vraag bovenaan, de invoer als ronde balk, je recente
// gesprekken en suggesties (Startscherm.swift). Bovenin links je gesprekken en mappen (Gesprekken.swift), rechts de bel
// (taken die op je wachten, wat Melo deed) en je profiel (Over jou, Instellingen, Upgrade).
import EventKit
import SwiftUI
import TipKit
import FoundationModels
import StoreKit

struct Chat: View {
  /// Meteen het veld openen (na "Probeer het" in de eerste start).
  var probeer = false
  /// Vraag die uit het toetsenbord kwam (App.swift, onOpenURL): komt in het veld, daarna weer nil.
  var startVraag: Binding<String?> = .constant(nil)
  /// De taak uit de eerste start (App/EersteStart.swift, 15 nov): komt binnen, start, en wordt weer nil.
  var eersteStartVerzoek: Binding<EersteStartVerzoek?> = .constant(nil)
  @StateObject private var gesprek = Gesprek(instructies: MeloRegels.instructiesApp)
  @StateObject private var planner = Planner()
  /// Woning (3 nov, App/Woning.swift): de kaart met Ja / Niet doen voor de lampen.
  @StateObject private var huis = Huis()
  @StateObject private var mailer = Mailer()
  /// Er staat een kaart die op jouw tik wacht (Zet erin, Maak mail, Zoek).
  private var kaartWacht: Bool {
#if MELO_ZOEKEN
    if zoeker.voorstel != nil { return true }
#endif
    return planner.voorstel != nil || mailer.voorstel != nil
  }
  @StateObject private var bijlage = Bijlage()
  /// De kaart die de invoer al tijdens het typen wordt (App/Vorm.swift).
  @StateObject private var vormStand = VormStand()
  @ObservedObject private var plus = Plus.gedeeld
  /// Voor de knop Gesprekken: die blijft zolang er bewaarde gesprekken zijn, ook zonder Plus.
  @ObservedObject private var bewaard = Bewaard.gedeeld
  /// Melo-taken (Plus, TakenLijst.swift): de kaart, de knop Taken en het scherm.
  @ObservedObject private var taken = TakenLijst.gedeeld
  /// Je naam voor de vraag bovenaan een leeg gesprek.
  @ObservedObject private var geheugen = Geheugen.gedeeld
  /// Het spraakgesprek (App/Spraakgesprek.swift): praten zonder tikken, zoals ChatGPT Voice.
  @ObservedObject private var praatGesprek = Spraakgesprek.gedeeld
  @State private var takenOpen = false
  /// Het hele recept uit "Hele recept in Melo" (Vraag Melo, melo://verder?recept=1).
  @State private var receptOpen: Recept?
  /// Zonder Plus: onder het antwoord op een taak een regeltje over Plus.
  @State private var taakTip: UUID?
  /// De laatste reis of reservering die Melo klaarzette (Gedeeld/Reizen.swift), voor een kort antwoord daarna.
  @State private var reisVraag: (UUID, ReisVraag)?
  /// Melo bewaart gesprekken op de iPhone (Bewaard.swift): dit gesprek heeft een eigen id.
  @State private var gesprekID = UUID()
  @State private var gesprekken = false
  @State private var plusOpen = false
  /// Kies je plan vanuit de chat (2 dec): onder de zin dat er geen abonnement is (AltijdKluis.vraagtAbonnement).
  @State private var koopOpen = false
  @AppStorage(Bewaard.instelling) private var bewaren = true
  /// Zonder Plus: onder een antwoord op "schrijf een mail" een regeltje over Plus (21 okt).
  @State private var mailTip: UUID?
  /// De standaardvraag van Apple om een beoordeling (21 okt). iOS toont hem hooguit drie keer per jaar; er gaat niets naar Kamelo.
  @Environment(\.requestReview) private var vraagBeoordeling
  @State private var overJou = false
  /// Melo wil in je bestanden kijken (29 nov): de kaart boven de invoerbalk, en wachten op je tik.
  @State private var mappenVraag: [String]?
  @State private var mappenWacht: CheckedContinuation<MijnMappenChat.Keuze, Never>?
  /// Het antwoord waarvan de links nog worden nagekeken (pen test 29 nov): tot dan "Melo denkt na…".
  @State private var nacontrole: UUID?
  @State private var instellingen = false
  /// Canvas v164: de oude Instellingen, na "Meer instellingen".
  @State private var oudeInstellingen = false
  /// Wanneer je Taken laatst zag: de bel zet daarna zijn stip uit (Startscherm.swift, Bel).
  @AppStorage("belGezien") private var belGezien = Date.distantPast.timeIntervalSinceReferenceDate
  /// Dit gesprek zonder Over jou (ZonderOverJou.swift): Melo leest het niet en leert er niets bij.
  @State private var zonderOverJou = false
  /// Sinds wanneer dit gesprek in deze sessie loopt (de eerste vraag), voor de regel onder het invoerveld (App/Verstuurd.swift).
  /// Nil bij een leeg of net heropend gesprek. `vanafBegin`: alle vragen van dit gesprek zijn in deze sessie gesteld; bij een
  /// heropend gesprek weten we niet wat er toen ging, dan belooft de regel niet "niets verstuurd".
  @State private var gesprekVan: Date?
  @State private var vanafBegin = true
  /// Mijn papieren (Papieren.swift, Plus): de tool gaat alleen mee bij een vraag die erop lijkt. Onder een antwoord op een
  /// document "Bewaar in Mijn papieren"; onder een antwoord uit papieren de namen van de stukken.
  @State private var papierenAan = false
  @State private var papierBij: [UUID: GelezenDocument] = [:]
  /// Wat erin gezet is, per antwoord: Melo toont dan een klaar-kaart in plaats van de zin (Vorm.swift, zoals Sana).
  @State private var klaarBij: [UUID: [Vorm]] = [:]
  /// Mail geordend (15 nov, App/MailOrdenen.swift): de kaart met "Zet terug in Inbox". Alleen zolang het gesprek open is.
  @State private var mailActieBij: [UUID: MailActieKaartGegevens] = [:]
  /// De kaart "Koppel <connector>" bij een antwoord (17 nov, App/KoppelKaartView.swift). Alleen zolang het gesprek open is; een
  /// bewaard gesprek laat de zin zien die in het bericht staat.
  @State private var koppelBij: [UUID: KoppelKaartGegevens] = [:]
  /// Een schrijfregel uit je eigen zin (29 nov, Laya-idee, Gedeeld/Voorkeuren.swift): de kaart Nee / Ja onder dit bericht.
  @State private var voorkeurBij: [UUID: VoorkeurVoorstel] = [:]
  /// Koppel opende de lijst Connectors (iCloud Mail, GitHub, "je mail"): bij het sluiten kijkt de chat of het gelukt is.
  @State private var koppelViaConnectors: UUID?
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  /// Hoe het met elke bon staat (23 nov, App/Bon.swift): de knop op de bon, de balk onderin en "zet terug" in woorden doen
  /// hetzelfde, één keer (bugjacht 15 nov: de woorden zetten dezelfde mails nog een keer terug, met oude id's).
  @State private var bonStand: [UUID: BonStand] = [:]
  /// Agenda of taken aangepast (15 nov, App/AgendaOrdenen.swift): de kaart met terugzetten. Alleen zolang het gesprek open is.
  @State private var actieTerugBij: [UUID: ActieTerug] = [:]
  /// Meteen gezet in het spraakgesprek (Meteen, 11 nov), per antwoord: de id om terug te draaien (KlaarKaart).
  @State private var terugBij: [UUID: String] = [:]
  /// Eerste start: het antwoord met "Gelukt." eronder, en daarna Pro één keer (App/EersteStart.swift).
  @State private var eersteGelukt: UUID?
  @State private var eerstePro = false
  /// Herinneringen als heen-en-weer (17 nov, Gedeeld/HerinnerGesprek.swift): wat er al is, en waar Melo op wacht.
  @State private var herinner: HerinnerConcept?
  @State private var herinnerWacht: HerinnerGesprek.Wacht?
  /// Melo vroeg iets over een herinnering die er al staat ("Weghalen?"): wacht op de tik.
  @State private var herinnerBevestig: HerinnerBevestig?
  /// De laatste herinnering die Melo in dit gesprek zette: "die", "hem".
  @State private var laatsteHerinnering: LaatsteHerinnering?
  /// "Wat moet ik nog doen vandaag": de lijst onder dat antwoord.
  @State private var lijstBij: [UUID: [HerinneringRij]] = [:]
  /// "Agenda staat uit" onder een antwoord waarvoor iOS geen toegang meer geeft (App/MeloToegang.swift).
  @State private var uitBij: [UUID: Toegang] = [:]
  /// Een bestand dat Melo maakte (Bestanden.swift), per antwoord: de kaart met Deel eronder. Alleen zolang het gesprek open is.
  @State private var bestandBij: [UUID: Bestanden.Gemaakt] = [:]
  /// Een plaatje dat Melo maakte (Plaatjes.swift, 6 nov), per antwoord. Alleen zolang het gesprek open is, zoals bestanden.
  @State private var plaatjeBij: [UUID: Plaatjes.Stand] = [:]
  /// Wanneer een klaar-kaart erin gezet is. Uit een bewaard gesprek: dan zegt de kaart "In Agenda gezet op …" (KlaarKaart).
  @State private var klaarOp: [UUID: Date] = [:]
  @State private var klaarUitBewaard: Set<UUID> = []
  @State private var papierBronnen: [UUID: [String]] = [:]
  @State private var toetsenbordAan = meloToetsenbordAan()
  /// "Laat het me weten" op het scherm zonder chat (ChatKanMelder, App/KleinModel.swift).
  @AppStorage(ChatKanMelder.sleutel) private var meldAlsChatKan = false
#if MELO_ZOEKEN
  /// Zoeken op het web (Zoeken.swift): de kaart, de instelling en de bronnen onder de antwoorden.
  @StateObject private var zoeker = Zoeker()
  @AppStorage(Zoeken.instelling) private var zoekenAan = false
  @State private var bronnen: [UUID: Gezocht] = [:]
#endif
  @Environment(\.openURL) private var open
  @Environment(\.scenePhase) private var fase
  /// De tekst in het veld. Een object dat alleen het veld zelf volgt: met een @State hier tekende elke toets het hele scherm
  /// opnieuw (berichten, Melo's gezicht), en typen haperde op de iPhone 12 (17 okt).
  @State private var veld = VeldTekst()
  /// Na "Laat zien" in de Actieknop-tip.
  @State private var actieknopBlad = false
  /// Wat de app bij deze vraag uit Contacten of Kaarten haalde (Koppelingen.aanwijzing); gaat één keer mee naar de AI.
  /// Wat de koppelingen vonden, alleen voor de vraag waarvoor ze zochten. Was een losse tekst: kwam er intussen een andere vraag,
  /// dan kreeg die de achtergrond van de vorige (agenda bij "Book a tabel…", ronde 1, 8 nov).
  @State private var koppeling: (vraag: String, tekst: String)?
  /// Wat Mijn mappen bij deze vraag vond (MijnMappenChat.vooraf): voor de bron onder het antwoord.
  @State private var mappenVooraf: (vraag: String, vondst: MijnMappenChat.Vondst)?
  @FocusState private var focus: Bool
  /// Bij elke terugkeer in de app opnieuw bekeken: wie Apple Intelligence aanzet en terugkomt, kan meteen verder.
  @State private var ai = AIStand.nu
  /// iPad (29 okt: "er wordt niet optimaal gebruikt gemaakt van de ruimte"): de gesprekken als vaste zijbalk links,
  /// in en uit met de knop linksboven. Op de iPhone (en in een smal Split View-venster) blijft het de lijst achter ☰.
  @Environment(\.horizontalSizeClass) private var breedte
  @AppStorage("zijbalkOpen") private var zijbalkOpen = true
  private var heeftGesprekken: Bool { (bewaard.aan || !bewaard.lijst.isEmpty) && !alleenProtect }
  private var metZijbalk: Bool { breedte == .regular && heeftGesprekken }

  /// Zonder Apple Intelligence: het kleine model op de iPhone zelf (KleinModel.swift, 28 okt), als het past. Alleen op een
  /// toestel dat Apple Intelligence niet kan; staat het alleen uit of wordt het nog binnengehaald, dan de kaart om het aan te
  /// zetten (31 okt, iPhone 15 Pro: "maak van dit gwn turn on apple intelligence").
  @ObservedObject private var klein = KleinModel.gedeeld
  private var opKlein: Bool { KleinModel.eigen(ai) }
  /// Alleen Protect: deze iPhone heeft geen Apple Intelligence, het kleine model past er niet op, en hij krijgt alleen het
  /// toetsenbord dat waarschuwt.
  // 2 dec (review): met Melo Cloud (AltijdKluis) gaat elk antwoord naar de kluis of je eigen AI, dus een model op deze iPhone
  // is niet nodig om te chatten. Zonder dat stond het veld dicht op iPhones zonder Apple Intelligence of met AI uit.
  private var alleenProtect: Bool { !AltijdKluis.aan && ai == .toestel && !KleinModel.past }
  /// Apple Intelligence kan hier, maar staat uit of wordt nog opgehaald: dan alleen de kaart om hem aan te zetten, geen
  /// "Waar kan ik je mee helpen?" (die nodigt uit tot typen terwijl de balk niets doet).
  private var wachtOpApple: Bool { !AltijdKluis.aan && (ai == .uit || ai == .laden) && !opKlein }
  private var kan: Bool { AltijdKluis.aan || ai == .klaar || (opKlein && klein.staat == .klaar) }
  /// Wat het scherm laat zien. Na het openen laadt het kleine model nog een paar seconden; was het hier al eens klaar, dan
  /// staat alles er meteen, zonder laden (28 okt: "dat laden elke keer als ik melo open is echt lelijk"). Een vraag
  /// in die seconden wacht tot het model er is (stuur).
  private var kanStraks: Bool { kan || (opKlein && klein.staat == .laden && KleinModel.ooitGeladen) }
  @State private var wachtOpModel = false
  /// De takenmotor (App/TaakWereld.swift) is bezig, of koos geen taak en de vraag gaat nu de gewone route.
  @State private var motorBezig = false
  @State private var motorOverslaan = false
  /// E1 (17 nov): een actie van de takenmotor lukte niet (fout of niet terug te zien). Bij dat antwoord: de vraag, voor Opnieuw.
  @State private var motorOpnieuw: [UUID: String] = [:]
  /// E3 (17 nov): Melo werkt in je mail (na jouw tik op de kaart); de stopknop stopt na de mail die onderweg is.
  @State private var mailBezig = false
  /// Wanneer je hier het laatst iets vroeg (Gedeeld/OpenVraag.swift): een open vraag van de app blijft 10 minuten open.
  @State private var vorigeVraagOp: Date?
  /// Wat de app doet vóór het model (koppelingen langs, het model laden, de takenmotor): ook dat kun je stoppen (13 nov).
  @State private var voorTaak: Task<Void, Never>?
  /// De vraag die op het model wacht (vlak na het openen): meteen als chat te zien, niet pas als het model er is (5 nov:
  /// "als ik een vraag stel in de vraagbalk dan wordt het niet meteen een chat").
  @State private var wachtVraag: String?
  private var stemming: Stemming {
    if alleenProtect { return toetsenbordAan ? .tevreden : .nieuwsgierig }
    if !kanStraks { return .meelevend }
    if gesprek.bezig { return (gesprek.berichten.last?.tekst.isEmpty ?? true) ? .nadenkend : .pratend }
    return focus ? .luisterend : .neutraal
  }

  /// Het menu op de iPhone (App/Menu.swift, 2 nov): de chat schuift naar rechts, het menu ligt eronder.
  @State private var lade = false
  /// Groeien (15 nov, App/Groei.swift): wat je in het menu of de chat aantikt groeit uit tot het blad. Bij een blad
  /// met meer bronnen staat hier welke je tikte (nil: geopend zonder tik, dan de gewone overgang).
  @Namespace private var groei
  @State private var gesprekkenVan: String?
  @State private var plusVan: String?
  @State private var takenVan: String?
  @State private var connectorsOpen = false
  @State private var artefactenOpen = false
  /// Het blad met de browser van Melo (stap 11-ios): open zolang er een browser is; weg alleen via Stop of Sluit.
  @State private var webBlad = false
  /// De kassa in Melo (kaart-betalen-ios, App/KassaVenster.swift).
  @State private var kassa: KassaOpen?
  /// De pagina Geld (GeldScherm.swift): vanuit de zijbalk, of na Openen met Melo op een bankafschrift.
  @ObservedObject private var geld = GeldOpslag.gedeeld
  /// De lijst Abonnementen (18 nov, App/Abonnementen.swift): na "mijn abonnementen" of "zeg … op".
  @ObservedObject private var abonnementen = AbonnementOpslag.gedeeld
  @GestureState private var sleep: CGFloat = 0

  var body: some View {
    GeometryReader { geo in
      let breed = min(geo.size.width * 0.8, 340)
      let x = metZijbalk ? 0 : max(0, min(breed, (lade ? breed : 0) + sleep))
      ZStack(alignment: .topLeading) {
        if !metZijbalk && !alleenProtect {
          MeloMenu(huidig: gesprek.berichten.isEmpty ? nil : gesprekID, stip: belStip, zichtbaar: lade,
                   naam: geheugen.profiel.naam,
                   open: { g in sluitLade { openBewaard(g) } }, nieuw: { sluitLade { nieuwGesprek() } },
                   // Groeien (15 nov): een blad groeit uit zijn rij in het menu, en het menu blijft eronder open zodat het blad
                   // bij sluiten terugkrimpt naar dezelfde rij (zoals ChatGPT). Een gesprek openen sluit het menu wel.
                   alles: { gesprekken = true }, artefacten: { artefactenOpen = true },
                   connectors: { connectorsOpen = true }, taken: { takenVan = "taken"; takenOpen = true },
                   overJou: { overJou = true }, instellingen: { instellingen = true },
                   van: { gesprekkenVan = $0 })
            .frame(width: breed).opacity(x > 0 ? 1 : 0)
            .environment(\.groeiRuimte, groei)
        }
        metGesprek(inhoud(geo.size.width))
          // Met het menu open loopt de kaart door tot boven en onder in het scherm (ignoresSafeArea hieronder), maar de inhoud
          // blijft binnen de veilige rand: anders schoof de menuknop over de batterij (13 nov: "battery overlaps with the
          // menu thing on the right"). Zo blijft de kop op dezelfde plek als met het menu dicht, op elke iPhone.
          .padding(.top, x > 0 ? geo.safeAreaInsets.top : 0)
          .padding(.bottom, x > 0 ? geo.safeAreaInsets.bottom : 0)
          .background(Color(.systemBackground))
          .clipShape(RoundedRectangle(cornerRadius: x > 0 ? 40 : 0, style: .continuous))
          .shadow(color: .black.opacity(x > 0 ? 0.12 : 0), radius: 20)
          .overlay { if lade { Color.black.opacity(0.001).onTapGesture { withAnimation(Beweging.groei) { lade = false } } } }
          .onChange(of: lade, initial: true) { _, open in MeloTips.menuOpen = open }
          .offset(x: x)
          .ignoresSafeArea(.container, edges: x > 0 ? .vertical : [])
      }
      .gesture(metZijbalk || alleenProtect ? nil : DragGesture(minimumDistance: 20)
        .updating($sleep) { v, st, _ in if abs(v.translation.width) > abs(v.translation.height) { st = v.translation.width } }
        .onEnded { v in
          let ver = v.translation.width + v.predictedEndTranslation.width * 0.3
          withAnimation(Beweging.groei) { lade = lade ? ver > -breed / 3 : ver > breed / 3 }
        })
    }
    // iPhone Duo (9 nov): dichtgeklapt (smal) staand, open (breed) mag Melo draaien (MeloAppDelegate.richtingen).
    .onChange(of: breedte) { _, _ in
      for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
        scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
      }
    }
    .onChange(of: connectorsOpen) { _, open in
      // Koppel ging via de lijst Connectors: verbonden = gekoppeld, met je vraag één keer; anders blijft de kaart.
      guard !open, let id = koppelViaConnectors, let k = koppelBij[id] else { return }
      koppelViaConnectors = nil
      if let u = KoppelStroom.naConnectors(k.doel, isAan: ChatRoute.echteStaat(k.doel) == .aan) { koppelKlaar(id, u) }
    }
    .sheet(isPresented: $connectorsOpen) {
      NavigationStack {
        ConnectorsPagina()
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { connectorsOpen = false }.fontWeight(.semibold) } }
      }
      .groeitUit("connectors", in: groei)
    }
    .sheet(isPresented: $geld.toon) {
      NavigationStack {
        GeldScherm()
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { geld.toon = false }.fontWeight(.semibold) } }
      }
      .groeitUit("geld", in: groei)
    }
    .sheet(isPresented: $abonnementen.toon) {
      NavigationStack {
        AbonnementenScherm()
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { abonnementen.toon = false }.fontWeight(.semibold) } }
      }
    }
    .sheet(isPresented: $webBlad) {
      WebLiveBlad()
        .presentationDetents([.fraction(0.55), .large])
        .presentationBackgroundInteraction(.enabled(upThrough: .fraction(0.55)))
        .interactiveDismissDisabled()
    }
    .onReceive(WebLive.gedeeld.$zandbak) { webBlad = $0 != nil }
    .sheet(item: $kassa) { k in KassaVenster(start: k.url) }
    .sheet(isPresented: $artefactenOpen) {
      NavigationStack {
        ArtefactenScherm { id in if let g = bewaard.lijst.first(where: { $0.id == id }) { artefactenOpen = false; lade = false; openBewaard(g) } }
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { artefactenOpen = false }.fontWeight(.semibold) } }
      }
      .groeitUit("artefacten", in: groei)
    }
  }

  /// Menu dicht, dan pas wat je koos (een blad dat opengaat terwijl het menu nog schuift, haperde).
  private func sluitLade(_ doe: @escaping () -> Void) {
    withAnimation(Beweging.groei) { lade = false }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { doe() }
  }

  private func inhoud(_ schermBreed: CGFloat) -> some View {
    HStack(spacing: 0) {
      if metZijbalk && zijbalkOpen {
        Zijbalk(huidig: gesprek.berichten.isEmpty ? nil : gesprekID, open: { openBewaard($0) },
                nieuw: { withAnimation(Beweging.groei) { nieuwGesprek() } },
                dicht: { withAnimation(Beweging.groei) { zijbalkOpen = false } }) {
          profielRij()
        }
        // Meeschalend (iPhone Duo, 9 nov): een vaste 300 punten was op de binnenkant van de Duo en in Split View te breed of
        // te smal. Ongeveer een derde, tussen 260 en 340 (zoals de lijst van Notities).
        .frame(width: min(340, max(260, schermBreed * 0.32)))
        .transition(Beweging.komt(.move(edge: .leading)))
        Divider().ignoresSafeArea()
      }
      VStack(spacing: 0) {
        kop
        if alleenProtect { protect }
        else {
          if gesprek.berichten.isEmpty && wachtVraag == nil { leeg } else {
            berichten
            VStack(spacing: 0) {
#if MELO_ZOEKEN
              ZoekKaart(zoeker: zoeker)
#endif
              TaakKaart(lijst: taken) { t in withAnimation(Beweging.groei) { gesprek.berichten.append(MeloBericht(ik: false, tekst: t)) } }
              // In de taal van de vraag die het voorstel opleverde (Gedeeld/KaartTaal.swift), zoals de kaarten in het gesprek.
              PlanKaart(planner: planner).environment(\.kaartTaal, planner.voorstel == nil ? nil : MeloTaal.van(planner.vraagTekst).flatMap { $0 == MeloTaal.toestel ? nil : $0 })
                .functieTip(.plan, pijl: .bottom, aan: planner.voorstel != nil)
              // Alleen een tip als de kaart er echt staat (testerfeedback 17 nov: de tip "Mail · Een concept. Versturen doe
              // jij." stond groot boven het invoerveld terwijl er geen mail klaarstond).
              WoningKaart(huis: huis).functieTip(.woning, pijl: .bottom, aan: huis.voorstel != nil)
              MailKaart(mailer: mailer).functieTip(.mail, pijl: .bottom, aan: mailer.voorstel != nil)
              // Versturen, verwijderen of overschrijven: pas na "Doe het" (App/Goedkeuring.swift).
              GoedkeuringKaart()
              // Live meekijken met de browser van Melo (28 nov, stap 11-ios, App/WebLiveScherm.swift).
              WebLiveKaart { webBlad = true }
              TerugBalk()
              BijlageVoorbeeld(bijlage: bijlage)
              invoer.wijktVoorKaart(niet: praatGesprek.stand != .uit)
              // De regel "Op deze iPhone · niets verstuurd" onder het invoerveld is weg (13 nov: "dit moet weg").
            }
            .leesbreed()
          }
        }
      }
    }
    .background(Color(.systemBackground))
    // Luisteren op het hele scherm (23 nov, bord "Melo luistert").
    .overlay { LuisterLaag { praatGesprek.stop(); focus = true } }
    .environmentObject(vormStand)
    .environment(\.groeiRuimte, groei)
    // Geheugen als kaart (canvas v167, 29 nov); Beheer opent de oude lijst.
    .sheet(isPresented: $overJou) { GeheugenKaartIOS() }
    .safeAreaInset(edge: .bottom) {
      if let p = mappenVraag { MappenToestemmingIOS(paden: p) { beantwoordMappen($0) }.padding(.horizontal, 16).padding(.bottom, 8) }
    }
    // Canvas v164: de nieuwe Instellingen als blad; "Meer instellingen" opent de oude.
    .sheet(isPresented: $instellingen) {
      StrakInstellingen(sluit: { instellingen = false }, oud: { instellingen = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { oudeInstellingen = true } },
                        geheugen: { instellingen = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { overJou = true } },
                        nieuws: nieuwsOpen(), alleKoppelingen: { instellingen = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { connectorsOpen = true } })
        .groeitUit(lade ? "instellingen" : nil, in: groei)
    }
    .sheet(isPresented: $oudeInstellingen) { InstellingenScherm() }
    // De rondleiding van de eerste start (App/Rondleiding.swift) gaat verder in Instellingen en daarna terug.
    .modifier(RondleidingOpent(instellingen: $instellingen, gesprekken: $gesprekken))
    // De eerste start (App/EersteStart.swift, 15 nov): de gekozen taak, "Gelukt." en Pro één keer.
    .modifier(EersteTaakHaak(verzoek: eersteStartVerzoek, klaar: Set(klaarBij.keys), begin: beginEersteTaak, gelukt: $eersteGelukt, pro: $eerstePro))
    .modifier(OpgeruimdHaak())
    .modifier(ToegangUitHaak { t in if let id = gesprek.berichten.last(where: { !$0.ik })?.id { uitBij[id] = t } })
    .onReceive(NotificationCenter.default.publisher(for: GegevensWissen.gewist)) { _ in nieuwGesprek() }
    // "Probeer het" bij een connector (App/ToestelConnectors.swift): het venster dicht, een nieuw gesprek, en de vraag gaat meteen.
    // Maak iets nieuws in Artefacten (6 nov, zoals de Mac): de bladen dicht, een nieuw gesprek met het begin van de vraag.
    .onReceive(NotificationCenter.default.publisher(for: .meloBegin)) { n in
      guard let t = n.object as? String else { return }
      artefactenOpen = false; gesprekken = false; lade = false
      nieuwGesprek()
      Task { try? await Task.sleep(for: .milliseconds(450)); veld.tekst = t; focus = kanStraks }
    }
    // Een tik op "Je dag" (App/Proactief.swift): een nieuw gesprek met hetzelfde overzicht, nu opgehaald, en de afspraken als kaarten.
    // Je ochtend (18 nov): een tik op de ochtendmelding opent het blad Je ochtend (App/JeOchtend.swift), niet meer de chat.
    .modifier(OchtendBlad())
#if MELO_ZOEKEN
    .modifier(NieuwsBlad())   // Je nieuws (29 nov, App/JeNieuws.swift)
#endif
    // Een antwoord als concept in Mail (App/MailConcept.swift): na Ja op een mailvoorstel of "Antwoord in Mail" op een kaart.
    .modifier(MailConceptOpenen())
    // "Lees deze brief" (13 nov, App/FotoBekijken.swift). Als eigen modifier: nog een onReceive hier gaf de type-checker op.
    .modifier(LeesBriefOntvangen(lees: leesBrief, whatsapp: whatsappGesprek, mail: mailBrief))
    .onReceive(NotificationCenter.default.publisher(for: .meloProbeer)) { n in
      guard let t = n.object as? String else { return }
      connectorsOpen = false; lade = false
      nieuwGesprek()
      Task { try? await Task.sleep(for: .milliseconds(500)); stuur(t) }
    }
    .sheet(isPresented: $gesprekken, onDismiss: { gesprekkenVan = nil }) { GesprekkenScherm(profiel: AnyView(profielKnop(eerst: { gesprekken = false })),
                                                               automatiseringen: kan ? { gesprekken = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { takenOpen = true } } : nil,
                                                               stip: belStip) { lade = false; openBewaard($0) }
                                                .groeitUit(gesprekkenVan, in: groei) }
    .sheet(isPresented: $plusOpen, onDismiss: { plusVan = nil }) { PlusScherm().groeitUit(plusVan, in: groei) }
    .sheet(isPresented: $koopOpen) { KluisKoopBlad() }
    .onChange(of: plus.toonScherm, initial: true) { _, toon in if toon { plusOpen = true; plus.toonScherm = false } }
    .sheet(isPresented: $takenOpen, onDismiss: { takenVan = nil }) { TakenScherm().groeitUit(takenVan, in: groei) }
    .sheet(isPresented: Binding(get: { receptOpen != nil }, set: { if !$0 { receptOpen = nil } })) {
      if let r = receptOpen { ReceptBlad(r: r).presentationDragIndicator(.visible) }
    }
    .onChange(of: taken.toon, initial: true) { _, id in if id != nil { takenOpen = true } }
    .onChange(of: takenOpen) { _, open in if open { belGezien = Date().timeIntervalSinceReferenceDate } }
    // Staat Apple Intelligence uit of wordt hij nog binnengehaald: om de 3 s kijken, zodat de chat vanzelf verdergaat.
    .task(id: ai) {
      while ai == .uit || ai == .laden, !Task.isCancelled {
        try? await Task.sleep(for: .seconds(3))
        bekijkAI()
      }
    }
    .onChange(of: fase) { _, f in
      guard f == .active else { return }
      toetsenbordAan = meloToetsenbordAan()
      bekijkAI()
      if opKlein { klein.start() }   // na weinig geheugen losgelaten: weer laden
      // Melo let op botsingen in je agenda (Voorstellen.swift), en plant het volgende uur op de achtergrond.
      Task { await Voorstellen.gedeeld.kijk(); await MailVoorstellen.gedeeld.kijk(); await TreinWacht.kijk(); await Proactief.kijk(voorgrond: true); await NieuwsKijk.kijk(); taken.plan() }
      // Een taak waarvan het moment voorbij is en die iOS nog niet op de achtergrond deed: nu.
      if kan && !taken.taken.isEmpty { Task { await taken.doeWatKlaarStaat(bron: .app) } }
    }
    // "Verder in Melo" onder een antwoord van Vraag Melo (Intenties.swift): dat gesprek open, met het veld klaar.
    .onReceive(VraagOpener.gedeeld.$gesprek.compactMap { $0 }) { id in
      let o = VraagOpener.gedeeld
      if let g = Bewaard.gedeeld.lijst.first(where: { $0.id == id }) { openBewaard(g) }
      else if let l = o.los { openBewaard(BewaardGesprek(id: id, datum: Date(), titel: "", regels: l.map { .init(ik: $0.0, tekst: $0.1) })) }
      let vervolg = o.vervolg
      let recept = o.recept
      o.gesprek = nil; o.los = nil; o.vervolg = nil; o.recept = nil
      gesprekken = false
      // Nu doen bij een vraag in Taken (TakenLijst.vraagInChat): het blad Taken dicht, zodat je het antwoord ziet.
      takenOpen = false
      // Hele recept in Melo: nu, of na het sluiten van een ander blad (een blad op een blad kan niet).
      if let recept { receptOpen = nil; Task { try? await Task.sleep(for: .milliseconds(400)); receptOpen = recept }; return }
      let inVeld = o.inVeld
      o.inVeld = nil
      if let vervolg { stuur(vervolg) }
      else { if let inVeld, !alleenProtect { veld.zetVanBuiten(String(inVeld.prefix(2000)), bron: .link) }; focus = kanStraks }
    }
    // Een plaatje voor Siri, Opdrachten of Deel met Melo (PlaatjeOveral.swift): hier maken, zodat het in het gesprek staat.
    .onReceive(PlaatjeOpener.gedeeld.$verzoek.compactMap { $0 }) { r in
      let o = PlaatjeOpener.gedeeld
      guard o.neem(r.id) else { return }
      gesprekken = false
      maakPlaatje(r.vraag, vraag: r.tekst) { o.klaar(r.id, $0) }
    }
    .onChange(of: startVraag.wrappedValue, initial: true) { _, v in
      guard let v else { return }
      // kamelo.eu/open/vraag (28 nov): als tekst van buiten, met "Deze tekst komt van een link." erboven.
      if alleenProtect || v.isEmpty { veld.tekst = "" } else { veld.zetVanBuiten(v, bron: .link) }
      focus = kanStraks; startVraag.wrappedValue = nil
    }
    .onAppear {
#if DEBUG
      if let t = Proef.waarde("-tekst") { veld.tekst = t; focus = true }
      // -stuurProef "<vraag>": de vraag meteen versturen (koppelingen, 27 okt).
      if let t = Proef.waarde("-stuurProef") { Task { try? await Task.sleep(for: .seconds(2)); stuur(t) } }
#endif
      // Na het welkom (overgang met .opacity): eerst de overgang af laten lopen, dan een vers veld en dan pas focus.
      // 29 nov ("dan gaat het toetsenbord gelijk omhoog dat is niet nodig. alleen als ik erop klik"): geen focus meer.
      if probeer && kanStraks { veld.versie += 1 }
      // Over jou, een weer geopend gesprek, en bij een planvraag een aanwijzing voor de AI (Plannen.aanwijzing, 22 okt).
      // De waakhond (Gesprek.bewaak) telt het wachten op jouw tik op een kaart nooit mee.
      let kaartPlanner = planner, kaartMailer = mailer
#if MELO_ZOEKEN
      let kaartZoeker = zoeker
      gesprek.wachtOpJou = { kaartPlanner.voorstel != nil || kaartMailer.voorstel != nil || kaartZoeker.voorstel != nil }
#else
      gesprek.wachtOpJou = { kaartPlanner.voorstel != nil || kaartMailer.voorstel != nil }
#endif
      // Over jou op betekenis: het bericht vooraf inbedden met EmbeddingGemma (Geheugen.bereidVoor, Ophalen.swift).
      gesprek.voorbereiden = { v in
        guard !zonderOverJou, !Gespreksvorm.isSociaal(v), v.split(whereSeparator: \.isWhitespace).count > 3 else { return }
        await Geheugen.bereidVoor(v, Geheugen.gedeeld.profiel)
      }
      // Eerdere gesprekken, alleen op dit toestel (EerderZoeken, 22 nov): bij "weet je nog …" zoekt Melo daarin.
      EerderZoeken.bron = {
        guard !zonderOverJou, Bewaard.gedeeld.aan else { return [] }
        return Bewaard.gedeeld.lijst.filter { $0.id != gesprekID }.sorted { $0.datum > $1.datum }.prefix(50)
          .map { EerderGesprek(datum: $0.datum, regels: $0.regels.map { (ik: $0.ik, tekst: $0.tekst) }) }
      }
      gesprek.achtergrond = { v in
        // Zonder Over jou (ZonderOverJou.swift): dan ook geen achtergrond uit Over jou.
        // Over jou alleen waar het helpt (29 okt, review): bij iets laten maken alleen je naam (in een ziekmelding stond
        // "Ik hoop dat alles goed gaat met Noor en haar verjaardag"), en bij een kort bericht niets (op "Waarom?" praatte
        // Melo als de gebruiker: "Ik heb moeite met mijn slaap").
        let naam = Geheugen.gedeeld.profiel.naam.trimmingCharacters(in: .whitespaces)
        let kort = v.split(whereSeparator: \.isWhitespace).count <= 3
        let a: String? = zonderOverJou || kort ? nil
          : MeloRegels.maakIets(v) ? (naam.isEmpty ? nil : L("(Achtergrond van de gebruiker zelf: ik heet \(naam).)", "(Background from the user: my name is \(naam).)", "(Hintergrund vom Nutzer selbst: Ich heiße \(naam).)"))
          : Geheugen.gedeeld.achtergrond(voor: v)
        let k = koppeling.flatMap { $0.vraag == v ? $0.tekst : nil }; koppeling = nil
        // Lessen van eerdere 👎 bij een vergelijkbare vraag (Lessen.swift, 31 okt).
        // Allergieën bij elke vraag over eten (klanttest 1 nov: "Heb je beperkingen?" vlak na "ik ben allergisch voor noten").
        let allergie = Allergie.gaatOverEten(v) ? Allergie.aanwijzing(bekendeAllergieen()) : nil
        let delen = [a, allergie, Bewaard.gedeeld.neemEerder(), Plannen.aanwijzing(v), Rekenen.aanwijzing(v), k, Lessen.gedeeld.les(voor: v),
                     // Jouw schrijfregels (29 nov, Gedeeld/Voorkeuren.swift): alleen stijl, nooit wat Melo mag.
                     Optional(Voorkeuren.gedeeld.opdracht(voor: nil)).flatMap { $0.isEmpty ? nil : $0 }].compactMap { $0 }
        guard !delen.isEmpty else { return nil }
        let achtergrond = delen.joined(separator: "\n\n")
        planner.las(achtergrond)
#if MELO_ZOEKEN
        zoeker.extern += "\n" + achtergrond
#endif
        return achtergrond
      }
#if DEBUG
      if Proef.args.contains("-toonOverJou") { overJou = true }
      // -toetsProef / -kaartenProef: een oefentoets of flitskaarten in het gesprek zonder model (Interactief.swift, 5 nov).
      if Proef.args.contains("-toetsProef") || Proef.args.contains("-kaartenProef") {
        let kaarten = Proef.args.contains("-kaartenProef")
        let d = kaarten
          ? Interactief.Ding(soort: .kaarten, titel: "Spaanse woorden: eten", kaarten: [.init(voor: "het brood", achter: "el pan"), .init(voor: "de kaas", achter: "el queso"), .init(voor: "de appel", achter: "la manzana"), .init(voor: "het water", achter: "el agua"), .init(voor: "de rijst", achter: "el arroz")])
          : Interactief.Ding(soort: .toets, titel: "De Franse Revolutie", vragen: [
            .init(vraag: "In welk jaar begon de Franse Revolutie?", opties: ["1815", "1789", "1776", "1799"], goed: 1, uitleg: "Op 14 juli 1789 werd de Bastille bestormd.", hint: "Denk aan de bestorming van de Bastille."),
            .init(vraag: "Lodewijk XVI was koning tijdens de revolutie.", opties: ["Juist", "Onjuist"], goed: 0, uitleg: "Lodewijk XVI werd in 1792 afgezet.", hint: "Denk aan de koning die werd afgezet."),
            .init(vraag: "Wie werd later keizer van Frankrijk?", opties: ["Robespierre", "Napoleon Bonaparte", "Lodewijk XVIII", "Danton"], goed: 1, uitleg: "Napoleon Bonaparte kroonde zichzelf in 1804 tot keizer.", hint: "Een generaal uit Corsica.")])
        gesprek.berichten = [MeloBericht(ik: true, tekst: kaarten ? "maak flitskaarten met woorden Spaans over eten" : "Maak een oefentoets over de Franse Revolutie"),
                             MeloBericht(ik: false, tekst: Interactief.alsTekst(d))]
        Bewaard.gedeeld.bewaar(id: gesprekID, berichten: gesprek.berichten)
      }
      if Proef.args.contains("-mappenProef") { Bewaard.gedeeld.vulProef() }
      if let n = Proef.waarde("-naam") { Geheugen.gedeeld.zetNaam(n) }
      if Proef.args.contains("-toonGesprekken") { gesprekken = true }
      if Proef.args.contains("-toonMenu") { lade = true }
      if Proef.args.contains("-toonConnectors") { connectorsOpen = true }
      // -wisMapProef: meteen de vraag "Alle gesprekken in Actieknop verwijderen?" (Gesprekken.swift, MapWissenVraag).
      if Proef.args.contains("-wisMapProef") { gesprekken = true; Task { try? await Task.sleep(for: .seconds(1.5)); Bewaard.gedeeld.wisVanMap = Bewaard.gedeeld.mappen.first { $0.actieknop == true }?.id } }
      if Proef.args.contains("-toonInstellingen") { instellingen = true }
      // -wisProef: na 3 s Gegevens wissen zonder tik (GegevensWissen.swift; met -geenFaceID ook zonder Face ID).
      if Proef.args.contains("-wisProef") { Task { try? await Task.sleep(for: .seconds(3)); print("[Proef] gegevens gewist: \(await GegevensWissen.alles())") } }
      // -klaarProef: een gesprek met een klaar-kaart; -planProef: de plankaart van het model (Vorm.swift, zoals Sana).
      if Proef.args.contains("-klaarProef") {
        let vrijdag = Plannen.dag("vrijdag") ?? Date()
        let v = Vorm(soort: .afspraak, titel: L("Etentje", "Dinner", "Abendessen"), dag: vrijdag,
                     begin: Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: vrijdag), plek: "Noma", personen: ["Priya"], verbinder: L("met", "with", "mit"))
        let a = MeloBericht(ik: false, tekst: "")
        gesprek.berichten = [MeloBericht(ik: true, tekst: L("etentje met priya vrijdag 20:00 bij noma", "dinner with priya friday 8pm at noma", "Abendessen mit Priya Freitag 20 Uhr im Noma")), a]
        klaarBij[a.id] = [v]
      }
      if Proef.args.contains("-planProef") {
        let k = Calendar.current, morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: Date()))!
        gesprek.berichten = [MeloBericht(ik: true, tekst: L("Zet donderdag om 19:30 sporten met Noor in mijn agenda, en herinner me morgen aan haar gymtas.", "Put sports with Noor on Thursday at 7:30pm in my calendar, and remind me about her gym bag tomorrow.", "Trag Donnerstag 19:30 Sport mit Noor ein und erinnere mich morgen an ihre Sporttasche."))]
        planner.voorstel = [
          PlanPunt(herinnering: false, titel: L("Sporten met Noor", "Sports with Noor", "Sport mit Noor"), begin: k.date(bySettingHour: 19, minute: 30, second: 0, of: Plannen.dag("donderdag") ?? Date())!, minuten: 60, plek: ""),
          PlanPunt(herinnering: true, titel: L("Gymtas van Noor", "Noor's gym bag", "Noors Sporttasche"), begin: morgen, minuten: 5, plek: "", metTijd: false),
        ]
      }
      // Kaarten in het antwoord (KaartenInChat.swift): verdelen, tabel/grafiek en punten, zonder model.
      if Proef.args.contains("-geldProef") { GeldOpslag.gedeeld.vulProef(); GeldOpslag.gedeeld.toon = true }
      if Proef.args.contains("-kaartenProef") {
        let plekken = [Plek(naam: "Rijksmuseum", soort: "Museum", adres: "Museumstraat 1, Amsterdam", breedte: 52.3600, lengte: 4.8852),
                       Plek(naam: "Vondelpark", soort: "Park", adres: "Amsterdam", breedte: 52.3580, lengte: 4.8686),
                       Plek(naam: "Anne Frank Huis", soort: "Museum", adres: "Westermarkt 20, Amsterdam", breedte: 52.3752, lengte: 4.8840)]
        gesprek.berichten = [
          MeloBericht(ik: true, tekst: "We waren met z'n zessen en de rekening was 84,60 euro, wat moet ieder betalen?"),
          MeloBericht(ik: false, tekst: "Ieder betaalt € 14,10."),
          MeloBericht(ik: true, tekst: "Zet mijn uitgaven van oktober in een tabel"),
          MeloBericht(ik: false, tekst: "Dit gaf je in oktober uit:\n\n| Categorie | Bedrag |\n|---|---|\n| Huur | € 1.250,00 |\n| Boodschappen | € 412,30 |\n| Vervoer | € 96,40 |\n| Uit eten | € 138,75 |\n| **Totaal** | **€ 1.897,45** |"),
          MeloBericht(ik: true, tekst: "Wat kan ik zaterdag doen in Amsterdam?"),
          MeloBericht(ik: false, tekst: "Drie plekken dicht bij elkaar: het Rijksmuseum, het Vondelpark en het Anne Frank Huis.", plekken: plekken),
        ]
      }
      if Proef.args.contains("-formuleProef") { gesprek.berichten = FormuleProef.gesprek.map { MeloBericht(ik: $0.ik, tekst: $0.tekst) } }
      if Proef.args.contains("-icoonProef") { gesprek.berichten = Icoontjes.proef.map { MeloBericht(ik: $0.ik, tekst: $0.tekst) } }
#endif
      gesprek.opties = MeloRegels.optiesApp   // lange antwoorden in de stijl van June (22 okt); het toetsenbord blijft kort
      gesprek.schrijfstijl = true
      Proef.start()
#if MELO_ZOEKEN && DEBUG
      if Proef.args.contains("-zoekAan") { zoekenAan = true }
      if Proef.args.contains("-zoekUit") { zoekenAan = false }
      // Welke zinnen naar recepten of plekken gaan (Recepten.isVraag, Plekken.isVraag), op de console.
      if Proef.args.contains("-herkenProef") {
        for z in Recepten.herkenProef { print("[Herken] \(Recepten.isVraag(z) ? "recept" : Plekken.isVraag(z) ? "plek  " : "-     ") \(z)") }
      }
#endif
      if opKlein { klein.start() }
      KleinModelRoute.losgelaten = { [gesprek] in gesprek.herzie(instructies: gesprek.instructies, hulpmiddelen: gesprek.hulpmiddelen) }
      GrootModel.gedeeld.start()   // moeilijke vragen naar Gemma 4 E4B, als dat er staat (29 okt)
      // EmbeddingGemma altijd aan, Phi als je hem ophaalde (10 nov). Niet bij winkel-screenshots in de simulator (-schermafdruk,
      // alleen Debug): MLX heeft daar geen GPU en de app stopt.
      if !Proef.args.contains("-schermafdruk") { Hulpmodel.herkenner.start(); Hulpmodel.wiskunde.start() }
      hulpmiddelenToepassen()
#if DEBUG
      // `-alsGetypt`: de proefvraag eerst in de typkaart, alsof je hem typte, dan ↩ (de maker zette de tandarts met de typkaart).
      Proef.vraagAlles(gesprek: gesprek, kan: { kan }) { v in
        if Proef.args.contains("-alsGetypt") { vormStand.tekst(v, uit: NS.gaatVoor(v)) }
        stuur(v)
      }
      // `-toets1000 set-NN.json` (14 nov, harnas/toets1000): elke opdracht in een nieuw gesprek zonder Over jou, de beurten op
      // volgorde, per beurt een regel in Caches/toets1000/uit-NN.jsonl. Alleen met -droog (niets naar buiten) of -opruimen (echt, met
      // journaal; Over jou dan ook echt, en na elk deel terug).
      // -chat (15 nov, O-set): de lade stond open over de chat; dicht, zodat het gesprek zeker voorop staat.
      if Proef.args.contains("-chat") { lade = false; print("[Toets1000] lade dicht bij de start") }
      Proef.toets1000(gesprek: gesprek,
                      klaarVoorVraag: { kan && !gesprek.bezig && wachtVraag == nil && !motorBezig && !wachtOpModel && voorTaak == nil },
                      stand: { "kan=\(kan) model=\(klein.staat) bezig=\(gesprek.bezig) wachtVraag=\(wachtVraag != nil) motor=\(motorBezig) wachtOpModel=\(wachtOpModel) voorTaak=\(voorTaak != nil)" },
                      nieuw: { nieuwGesprek(); zonderOverJou = !Droog.opruimen },
                      stel: { stuur($0) },
                      stop: { if gesprek.bezig { stopAntwoord() } else { stopVoorwerk() } })
#else
      Proef.vraagAlles(gesprek: gesprek, kan: { kan }) { v in stuur(v) }
#endif
#if DEBUG
      // `-stopNa 3`: drie seconden nadat Melo begint te schrijven op de stopknop drukken (8 nov).
      if let n = Proef.waarde("-stopNa").flatMap(Double.init) {
        Task {
          while !gesprek.bezig { try? await Task.sleep(for: .milliseconds(100)) }
          try? await Task.sleep(for: .seconds(n))
          if gesprek.bezig { stopAntwoord(); print("[Proef] gestopt; bezig=\(gesprek.bezig), antwoord=\(gesprek.berichten.last?.tekst.count ?? 0) tekens") }
          try? await Task.sleep(for: .seconds(2)); Proef.foto("gestopt")
        }
      }
      // `-openLaatste`: het laatst bewaarde gesprek openen, zoals een tik in de lijst (ronde 1, 8 nov: herstel bij heropenen).
      if Proef.args.contains("-openLaatste") {
        Task {
          try? await Task.sleep(for: .seconds(1.5))
          guard let g = Bewaard.gedeeld.lijst.first else { print("[Proef] heropend: geen bewaard gesprek"); return }
          openBewaard(g)
          try? await Task.sleep(for: .seconds(1.5))
          print("[Proef] heropend: \(gesprek.berichten.count) berichten, bestanden \(bestandBij.count), plaatjes \(plaatjeBij.count), klaar \(klaarBij.count) (historisch \(klaarUitBewaard.count))")
          Proef.foto("heropend")
        }
      }
      // `-taakProef "doel"`: de taak maken en meteen starten (met `-taakAutoJa` ook Zet erin); `-toonTaken`: het scherm open.
      // `-agendaVul`: een nepweek in de agenda van de simulator (werk, een etentje, een verjaardag), om taken te proberen.
      // `-taakNu`: een taak met een tijd meteen doen, alsof iOS de app op de achtergrond wekte.
      // `-intentProef`: de App Intents Wat staat er vandaag en Doe mijn taken, zonder Siri.
      // `-gezondheidVul`: een nacht slaap en een dag stappen in Gezondheid (Gezondheid.vulProef), voor het dagoverzicht.
      // Alleen in de simulator en nooit met -droog (14 nov): op Robin's iPhone zou -agendaLeeg zijn echte agenda leegmaken.
#if targetEnvironment(simulator)
      let simulatorAgenda = !Droog.aan
#else
      let simulatorAgenda = false
#endif
      if simulatorAgenda, Proef.args.contains("-agendaVul") { Task { await TakenProef.vulAgenda() } }
      // `-agendaLeeg`: de agenda van de simulator leeg (een week terug tot drie maanden vooruit), zodat elk proefgesprek opnieuw begint.
      if simulatorAgenda, Proef.args.contains("-agendaLeeg") {
        Task {
          let w = EKEventStore()
          guard await Voorvraag.mag(.agenda), (try? await w.requestFullAccessToEvents()) == true else { return }
          let p = w.predicateForEvents(withStart: Date().addingTimeInterval(-7 * 86400), end: Date().addingTimeInterval(90 * 86400), calendars: nil)
          for e in w.events(matching: p) where e.calendar.allowsContentModifications { try? w.remove(e, span: .thisEvent, commit: false) }
          try? w.commit()
          print("[Proef] agenda leeg")
        }
      }
      // `-connectorNep` / `-connectorNep401`: nagemaakte Microsoft, Dropbox en GitHub (App/NepDiensten.swift), voor de review van de connectors.
      if Proef.args.contains("-connectorNep") || Proef.args.contains("-connectorNep401") { NepDiensten.start(fout401: Proef.args.contains("-connectorNep401")) }
      if Proef.args.contains("-connectorsLeeg") { NepDiensten.leeg() }
      // `-mailVoorstelProef gmail|icloud|outlook` (8 nov): antwoordvoorstellen aan voor die mailbox, één ronde kijken met de
      // nagemaakte diensten; met `-mailVoorstelJa` ook Ja zeggen (zoals de knop in de melding). `-mailVoorstelVast`: vast antwoord.
      if let b = Proef.waarde("-mailVoorstelProef").flatMap(MailBron.init(rawValue:)) {
        MailVoorstellen.gedeeld.wisAlles()
        for x in MailBron.allCases { UserDefaults.standard.set(x == b, forKey: MailVoorstellen.antwoordSleutel(x)) }
        if b == .outlook { UserDefaults.standard.set(true, forKey: Microsoft.schrijfSleutel) }
        Task {
          await MailVoorstellen.gedeeld.kijkNu()
          guard let v = MailVoorstellen.gedeeld.lijst.last(where: \.open) else { print("[Proef] geen mailvoorstel"); return }
          print("[Proef] mailvoorstel: \(v.tekst)")
          if Proef.args.contains("-mailVoorstelJa") { try? await Task.sleep(for: .seconds(2)); await MailVoorstellen.gedeeld.antwoord(v.id, ja: true) }
        }
      }
      if Proef.args.contains("-botsingProef") { Task { await Voorstellen.proef() } }
      // Dagstart, regen en vluchten (App/Proactief.swift, ProactiefProef): -proactiefAan, -dagstartProef, -regenProef, -vluchtVolg.
      Task { if Proef.args.contains("-agendaVul") { try? await Task.sleep(for: .seconds(2)) }; await ProactiefProef.start() }
      // `-taakVraag "<vraag>"`: wat een taak met een vraag doet (Taken.beantwoord), met de uitkomst in de console.
      if let v = Proef.waarde("-taakVraag") {
        Task {
          try? await Task.sleep(for: .seconds(2))
          let a = await Taken.beantwoord(v)
          print("[Proef] taakvraag:\n\(a)\n[Proef] taakvraag klaar")
        }
      }
#if MELO_GEZONDHEID
      if Proef.args.contains("-gezondheidVul") { Task { await Gezondheid.vulProef() } }
#endif
      if Proef.args.contains("-intentProef") { Task { await TakenProef.intents() } }
      // Schermafdruk van de kaart: tekst in het veld zetten, alsof je hem typte.
      if let t = Proef.waarde("-typVeld") { Task { try? await Task.sleep(for: .seconds(1)); veld.tekst = t; focus = true } }
      if let doel = Proef.waarde("-taakProef") {
        Task {
          try? await Task.sleep(for: .seconds(Proef.args.contains("-agendaVul") ? 3 : 1))
          stuur(doel)
          while taken.concept == nil { try? await Task.sleep(for: .milliseconds(200)) }
          try? await Task.sleep(for: .seconds(1.2)); Proef.foto("taak-kaart")
          // `-taakAlleenKaart`: stoppen bij de kaart (screenshot voor de site, zonder de vraag om meldingen).
          if Proef.args.contains("-taakAlleenKaart") { return }
          if let c = taken.concept { taken.concept = nil; await taken.voegToe(c) }
          if Proef.args.contains("-taakNu"), let t = taken.taken.first, t.stand == .gepland { await taken.doe(t.id, bron: .achtergrond) }
          try? await Task.sleep(for: .seconds(1)); Proef.foto("taak-na-start")
          if let t = taken.taken.first { print("[Proef] taak \(t.titel) stand=\(t.stand.rawValue) volgende=\(String(describing: t.volgende))\n" + t.log.map { "  [\($0.soort.rawValue)] \($0.tekst)" }.joined(separator: "\n") + "\n  uitkomst: \(t.uitkomst ?? "-")") }
          if Proef.args.contains("-toonTaken") { takenOpen = true; try? await Task.sleep(for: .seconds(1.2)); Proef.foto("taken-scherm") }
          print("[Proef] taak klaar")
        }
      } else if Proef.args.contains("-toonTaken") { takenOpen = true }
      // `-toonArtefacten`: de pagina Artefacten open (met -mappenProef staan er drie in).
      if Proef.args.contains("-toonArtefacten") { Task { try? await Task.sleep(for: .seconds(0.8)); artefactenOpen = true } }
#endif
    }
    .onChange(of: plus.actief) { hulpmiddelenToepassen() }
    // Het kleine model is net klaar (of losgelaten): het volgende antwoord begint met een verse sessie op dat model.
    .onChange(of: klein.staat) { hulpmiddelenToepassen() }
    .onChange(of: bewaren) { hulpmiddelenToepassen() }
    // Een bestand, plaatje of klaar-kaart komt vaak pas ná het antwoord (of zonder model: de typkaart): dan ook bewaren
    // (8 nov, ronde 1). Een gesprek met alleen een typkaart werd eerst helemaal niet bewaard.
    .modifier(BijlagenBewaren(sleutel: BijlagenSleutel(klaar: klaarBij, bestanden: bestandBij, plaatjes: plaatjeBij)) {
      for k in klaarBij.keys where klaarOp[k] == nil { klaarOp[k] = Date() }
      if !gesprek.bezig { bewaarNu() }
    })
    .onChange(of: planner.gelukt) {
      misschienBeoordeling(gelukt: true)
      if let id = gesprek.berichten.last(where: { !$0.ik })?.id {
        // Meteen (spraakgesprek): met "Je hebt dan al …" op de kaart en Terugdraaien.
        let meteen = planner.doetMeteen
        withAnimation(Beweging.groei) {
          klaarBij[id] = planner.laatstGezet.map { p in var v = Vorm(p); if meteen, let b = planner.botsingen[p.id] { v.botsing = b }; return v }
        }
        // Ook na een kaart uit een brief of rekening (Betaaldag, 18 nov): Zet terug op de klaar-kaart.
        if meteen || planner.metTerug, let t = planner.laatsteTerug, let tid = Meteen.bewaar(t) { terugBij[id] = tid }
      }
    }
    // Klaar met antwoorden: met Plus het gesprek bewaren; zonder Plus na een mail het regeltje over Plus.
    .tipsInChat(bezig: gesprek.bezig, veld: veld, actieknopBlad: $actieknopBlad)   // App/Tips.swift
    .onChange(of: gesprek.bezig) { _, bezig in
      // De stappen van het model (tools) live bij de orb (App/Bezig.swift).
      if bezig { Bezig.gedeeld.begin() } else { Bezig.gedeeld.klaar() }
      guard !bezig else { return }
      bewaarNu()
      // Melo deelt het gesprek zelf in een map in, op deze iPhone (Mappen.swift). Zonder Over jou: ook hier niets uit Over jou.
      let over = zonderOverJou ? [] : Geheugen.gedeeld.profiel.feiten.map(\.tekst) + Geheugen.stukjes(Geheugen.gedeeld.profiel)
      Task { await Bewaard.gedeeld.sorteer(over: over) }
      misschienBeoordeling(gelukt: false)
      if let n = Papieren.gedeeld.laatste, !n.isEmpty, let id = gesprek.berichten.last(where: { !$0.ik })?.id { papierBronnen[id] = n }
      Papieren.gedeeld.laatste = nil
      if Plus.teKoop, !plus.actief, let vraag = gesprek.berichten.last(where: \.ik)?.tekst, Self.vroegMail(vraag) {
        mailTip = gesprek.berichten.last(where: { !$0.ik })?.id
      }
    }
    // Het model vroeg een plaatje (tool maakPlaatje, Plaatjes.swift): als het antwoord klaar is, het plaatje eronder.
    .onChange(of: gesprek.bezig) { _, bezig in
      guard !bezig, let v = PlaatjeWens.gedeeld.vraag else { return }
      PlaatjeWens.gedeeld.vraag = nil
      guard let id = gesprek.berichten.last(where: { !$0.ik })?.id, plaatjeBij[id] == nil else { return }
      maakPlaatjeOnder(id, v)
    }
#if MELO_ZOEKEN
    .onChange(of: zoekenAan) { hulpmiddelenToepassen() }
    // Klaar met antwoorden en er is gezocht: de bronnen onder dit antwoord.
    .onChange(of: gesprek.bezig) { _, bezig in
      guard !bezig, let g = zoeker.laatste else { return }
      zoeker.laatste = nil
      if let id = gesprek.berichten.last(where: { !$0.ik })?.id { bronnen[id] = g }
      // Gezocht, en dan toch "nog niet bekend" uit eigen kennis (29 okt: de Tour de France van 2026, eind oktober): eerlijk.
      if let i = gesprek.berichten.lastIndex(where: { !$0.ik }), Zoeken.gokt(gesprek.berichten[i].tekst) {
        gesprek.berichten[i].tekst = L("Dat vond ik niet in de zoekresultaten. De bronnen staan hieronder.", "I didn’t find that in the search results. The sources are below.", "Das habe ich in den Suchergebnissen nicht gefunden. Die Quellen stehen unten.")
      }
    }
#endif
  }

  // MARK: onderdelen

  /// Bovenin (29 okt, zoals ChatGPT; "don't rlly like the UI design on the phone and ipad"): smal, alleen knoppen,
  /// nooit iets dat met de berichten concurreert. Je profiel en de bel staan in de gesprekkenlijst (iPhone) of onder in de
  /// zijbalk (iPad); een blauwe stip op de knop linksboven zegt dat er iets op je wacht.
  @ViewBuilder private var kop: some View {
    if metZijbalk { kopBreed } else { kopSmal }
  }

  /// Rechtsboven: in een leeg gesprek "zonder Over jou" (zoals Tijdelijke chat bij ChatGPT), in een gesprek een nieuw gesprek.
  @ViewBuilder private var kopRechts: some View {
    if !alleenProtect {
      if gesprek.berichten.isEmpty {
        KopKnop(icoon: "person.crop.circle.dashed", naam: L("Zonder Over jou", "Without About you", "Ohne Über dich"), aan: zonderOverJou) {
          withAnimation(Beweging.snel) { zonderOverJou.toggle() }
        }
        .accessibilityIdentifier("zonderOverJou")
        .rondleidingDoel(.zonderOverJou)
      } else {
        ZonderOverJouTeken(aan: $zonderOverJou).transition(.opacity)
        // Canvas v133 ("het moet gwn 1 chat zijn waar je in werkt"): geen knop Nieuw gesprek meer.
      }
    }
  }

  /// iPad: links de titel van het gesprek; met de zijbalk dicht ervoor de knop om hem te tonen.
  private var kopBreed: some View {
    HStack(spacing: Ruimte.bij) {
      if !zijbalkOpen {
        KopKnop(icoon: "sidebar.left", naam: L("Toon zijbalk", "Show sidebar", "Seitenleiste einblenden"), stip: belStip) { withAnimation(Beweging.groei) { zijbalkOpen = true } }
      }
      if !gesprek.berichten.isEmpty, let titel = bewaard.lijst.first(where: { $0.id == gesprekID })?.titel {
        Text(titel).font(.system(size: meeschalend(15), weight: .semibold)).lineLimit(1).padding(.leading, zijbalkOpen ? Ruimte.bij : 0)
          .transition(.opacity)
      }
      Spacer()
      kopRechts
    }
    .padding(.horizontal, Ruimte.groep).frame(height: 60)
    .animation(Beweging.groei, value: gesprek.berichten.isEmpty)
  }

  private var kopSmal: some View {
    HStack(spacing: Ruimte.bij) {
      if !alleenProtect {
        // Gesprekken, mappen, je profiel en Taken (Gesprekken.swift).
        KopKnop(icoon: "line.3.horizontal", naam: L("Menu", "Menu", "Menü"), stip: belStip) { focus = false; withAnimation(Beweging.groei) { lade = true } }
          .accessibilityIdentifier("gesprekken")
          .functieTip(.menu)
          .rondleidingDoel(.menu)
      }
      // Canvas v133: geen "Melo · Verbonden" meer; alleen de naam in het midden, zoals Start en Antwoord.
      Spacer()
      kopRechts
    }
    .overlay { if !gesprek.berichten.isEmpty { MeloNaamTekst().font(.system(size: meeschalend(17), weight: .semibold)).allowsHitTesting(false) } }
    .padding(.horizontal, Ruimte.groep).frame(height: 60)
    .animation(Beweging.groei, value: gesprek.berichten.isEmpty)
  }

  /// Je nieuws vanuit Instellingen (canvas v166): alleen in een bouw met zoeken.
  private func nieuwsOpen() -> (() -> Void)? {
#if MELO_ZOEKEN
    return { instellingen = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { NieuwsKijk.open() } }
#else
    return nil
#endif
  }

  /// Iets wacht op je, of Melo deed iets sinds je laatst keek (Startscherm.swift, Bel).
  private var belStip: Bool { kan && Bel.stip(taken.taken, gezien: Date(timeIntervalSinceReferenceDate: belGezien)) }

  /// Onder in de zijbalk (iPad) en de gesprekkenlijst (iPhone): je profiel met je naam, rechts de bel. `eerst` sluit de
  /// gesprekkenlijst op de iPhone voordat Over jou, Instellingen of Taken opengaat.
  /// Alleen het rondje (Gesprekken, 31 okt): Over jou, Instellingen en Upgrade.
  private func profielKnop(eerst: @escaping () -> Void = {}) -> some View {
    func dan(_ doe: @escaping () -> Void) -> () -> Void { { eerst(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { doe() } } }
    return ProfielKnop(overJou: dan { overJou = true }, instellingen: dan { instellingen = true }, upgrade: dan { plusOpen = true })
  }

  private func profielRij(eerst: @escaping () -> Void = {}) -> some View {
    func dan(_ doe: @escaping () -> Void) -> () -> Void { { eerst(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { doe() } } }
    return HStack(spacing: Ruimte.bij) {
      ProfielKnop(overJou: dan { overJou = true }, instellingen: dan { instellingen = true }, upgrade: dan { plusOpen = true })
      Text(geheugen.profiel.naam.isEmpty ? L("Jij", "You", "Du") : geheugen.profiel.naam).font(.system(size: meeschalend(15))).lineLimit(1)
      Spacer(minLength: 0)
      if kan { Bel { id in dan { if let id { taken.toon = id } else { takenOpen = true } }() } }
    }
  }

  /// Een leeg gesprek (29 okt, zoals ChatGPT): alleen de vraag in het midden, vier knopjes en de balk. Geen kaarten en
  /// geen recente gesprekken meer (die staan achter ☰ en in de zijbalk). Zonder AI van Apple: de vraag met waarom het niet kan.
  @ViewBuilder private var leeg: some View {
    if breedte == .regular { leegBreed } else { leegSmal }
  }

  /// Onder de vraag: wat er nog niet kan, of dat dit gesprek zonder Over jou is.
  @ViewBuilder private var onderVraag: some View {
    if opKlein && !kanStraks {
      KleinModelKaart().rondleidingDoel(.ai).padding(.top, Ruimte.groep)
    } else if !kanStraks {
      Text(ai == .laden ? L("Melo haalt de AI van Apple nog binnen.", "Melo is still downloading Apple’s AI.", "Melo lädt die KI von Apple noch herunter.")
                        : ai == .toestel ? AIStand.nodigToestel
                        : L("Daarvoor is Apple Intelligence nodig. Het toetsenbord waarschuwt wel.", "That needs Apple Intelligence. The keyboard still lets you know.", "Dafür braucht es Apple Intelligence. Die Tastatur warnt trotzdem."))
        .font(.system(size: meeschalend(16))).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.top, Ruimte.bij)
    } else if zonderOverJou {
      Text(L("Dit gesprek is zonder Over jou. Melo leest en leert er niets uit.", "This chat is without About you. Melo won’t read or learn from it.", "Dieses Gespräch ist ohne Über dich. Melo liest und lernt nichts daraus."))
        .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.top, Ruimte.bij)
        .transition(.opacity)
    }
  }

  private var balk: some View {
    VStack(spacing: 0) {
      BijlageVoorbeeld(bijlage: bijlage).padding(.horizontal, Ruimte.bij)
      InvoerVeld(veld: veld, bijlage: bijlage, focus: $focus, kan: kanStraks, bezig: gesprek.bezig || bijlage.leest || wachtOpModel || wachtVraag != nil,
                 rond: true, plek: wachtOpApple ? L("Eerst Apple Intelligence aan", "Turn on Apple Intelligence first", "Erst Apple Intelligence einschalten")
                                         : L("Vraag Melo iets", "Ask Melo anything", "Frag Melo etwas"), stop: stopActie) { stuur($0) } opTypen: { gesprek.voorverwarm() } gesprek: { startGesprek() }
      .ofGesprek(praatGesprek)
      .meloTip(VraagTip(), pijl: .bottom)   // eerste start (App/Tips.swift); de rondleiding zet hem meestal al weg
      .rondleidingDoel(.veld)   // App/Rondleiding.swift
      .functieTip(.herinneren)   // Nieuw in Melo (NieuwInMelo.swift): alleen na Laat zien
      // Alleen op het startscherm (bord "Startscherm"), niet tijdens typen of praten.
      // "Je gegevens blijven op deze iPhone" is weg (29 nov: "dit weg want is niet waar"): Melo denkt via de kluis van Tinfoil.
    }
  }

  /// iPad: de vraag en de balk samen in het midden, de knopjes eronder (zoals ChatGPT op een groot scherm).
  /// Eerste start (15 nov, Melo stelt voor): nog geen bewaard gesprek en Over jou leeg.
  private var eersteStart: Bool { bewaard.lijst.isEmpty && geheugen.profiel.feiten.isEmpty }

  private var leegBreed: some View {
    VStack(spacing: 0) {
      if wachtOpApple || !kanStraks { Spacer() } else {
        // Het startscherm (App/StartWidgets.swift) bovenaan, de balk en de knopjes in het midden van wat er over is.
        ScrollView {
          StrakTegels(naam: geheugen.profiel.naam, vraag: { stuur($0) }, vul: { t in veld.tekst = t; focus = true }).padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij)
          onderVraag.padding(.horizontal, Ruimte.groep)
        }
        .scrollIndicators(.never)
        .leesbreed(760)
      }
      VStack(spacing: 0) {
        if wachtOpApple { ZetAppleAan(laden: ai == .laden).rondleidingDoel(.ai) } else if !kanStraks {
          onderVraag
        }
        balk.padding(.top, Ruimte.sectie).binnenkomen(1)
        if kanStraks {
          // 29 nov ("die 3 dingen moeten weg.."): geen regels meer onder de balk, de fototegels doen dit al.
          PatroonKaart(stuur: { stuur($0) }).padding(.top, Ruimte.bij)   // je ritme (18 nov, App/PatroonKaart.swift)
        }
      }
      .padding(.horizontal, Ruimte.groep)
      .leesbreed(760)
      Spacer()
    }
    .animation(Beweging.snel, value: zonderOverJou)
  }

  /// iPhone: de vraag in het midden van wat er over is, de knopjes en de balk onderaan; de balk schuift bij het typen mee
  /// tot boven het toetsenbord (28 okt: "heel clean voor die textbalk dat die gwn boven het toetsenbord staat").
  private var leegSmal: some View {
    VStack(spacing: 0) {
      ScrollView {
        if wachtOpApple || !kanStraks {
          VStack(spacing: 0) {
            if wachtOpApple { ZetAppleAan(laden: ai == .laden).rondleidingDoel(.ai) } else {
              Begroeting(naam: geheugen.profiel.naam).binnenkomen(0)
              onderVraag
            }
          }
          .padding(.horizontal, wachtOpApple ? Ruimte.groep : Ruimte.sectie)
          .containerRelativeFrame(.vertical, alignment: .center)
        } else {
          // 12 nov (mockup werkmappen/melo-mockup): datum, groet en widgets linksboven (App/StartWidgets.swift).
          VStack(alignment: .leading, spacing: 0) {
            StrakTegels(naam: geheugen.profiel.naam, vraag: { stuur($0) }, vul: { t in veld.tekst = t; focus = true })
            onderVraag.frame(maxWidth: .infinity)
          }
          .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij).padding(.bottom, Ruimte.groep)
        }
      }
      .scrollIndicators(.never)
      .scrollDismissesKeyboard(.interactively)
      // Na drie vragen, alleen op de iPhone: Melo op de Actieknop (App/Tips.swift).
      if kanStraks && UIDevice.current.userInterfaceIdiom == .phone {
        BeurtTipView(tip: ActieknopTip()) { (a: Tips.Action) in if a.id == "laatZien" { ActieknopTip().invalidate(reason: .actionPerformed); focus = false; actieknopBlad = true } }   // App/Tips.swift
          .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.bij)
      }
      if kanStraks {
        // 29 nov ("die 3 dingen moeten weg.."): geen regels meer boven de balk, de fototegels doen dit al.
        PatroonKaart(stuur: { stuur($0) }).padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.bij)   // je ritme (18 nov)
      }
      balk
    }
    .animation(Beweging.snel, value: zonderOverJou)
  }

  /// Zonder chat (17 nov 2026, de maker koos B in /mnt/project-files/geen-chat-scherm/mockup.html): de orb, één eerlijke reden,
  /// je dag (Agenda en Weer, alleen lezen, StartWidgets.swift VandaagZonderChat), wat wel werkt en "Laat het me weten".
  /// Weinig tekst, nooit "klein model". Ruimte 4/8/16/32.
  private var protect: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        VStack(spacing: Ruimte.tegen) {
          MeloOrb(stand: .rust, grootte: 96).padding(.bottom, Ruimte.groep).accessibilityHidden(true)
          Text(AIStand.geenChatTitel).font(.system(size: meeschalend(24), weight: .semibold)).tracking(-0.3)
            .accessibilityAddTraits(.isHeader)
          Text(AIStand.geenChatReden).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.top, Ruimte.groep)

        VandaagZonderChat()

        Text(L("Werkt wel", "Still works", "Geht trotzdem")).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.secondary)
          .accessibilityAddTraits(.isHeader)
          .padding(.leading, Ruimte.tegen).padding(.top, Ruimte.sectie).padding(.bottom, Ruimte.bij)
        VStack(spacing: 0) {
          GeenChatRij(icoon: "keyboard", kleur: MeloGezicht.blauw, titel: L("Toetsenbord", "Keyboard", "Tastatur"),
                      regel: L("Let op wat je deelt", "Watches what you share", "Achtet auf das, was du teilst")) {
            if toetsenbordAan {
              HStack(spacing: Ruimte.tegen) {
                Circle().fill(StartKleur.groen).frame(width: 8, height: 8)
                Text(L("Aan", "On", "An")).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(StartKleur.groen)
              }
            } else {
              Button(L("Zet aan", "Turn on", "Einschalten")) { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } }
                .font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(Color(.systemBackground))
                .padding(.horizontal, Ruimte.groep).frame(minHeight: 32)
                .background(Capsule().fill(Color.primary)).buttonStyle(.plain)
            }
          }
          Divider().padding(.leading, 64)
          GeenChatRij(icoon: "bell.fill", kleur: .orange, titel: L("Laat het me weten", "Let me know", "Sag mir Bescheid"),
                      regel: L("Als chatten hier kan", "When chat works here", "Wenn Chatten hier geht")) {
            Toggle("", isOn: Binding(get: { meldAlsChatKan },
                                     set: { v in if v { Task { _ = await ChatKanMelder.zetAan() } } else { meldAlsChatKan = false } }))
              .labelsHidden()
              .accessibilityLabel(L("Laat het me weten als chatten hier kan", "Let me know when chat works here", "Sag mir Bescheid, wenn Chatten hier geht"))
          }
        }
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

        // Over jou (met de link) is hier verborgen, dus het privacybeleid staat onderaan (App Review 5.1.1(i)).
        Link(L("Privacybeleid", "Privacy policy", "Datenschutzerklärung"), destination: privacyBeleid)
          .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
          .frame(maxWidth: .infinity).padding(.top, Ruimte.sectie)
      }
      .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.groep)
      .leesbreed(560)
    }
    .scrollIndicators(.never)
  }

  /// Bij welk bericht je zelf scrolde (Schuiven): bij een nieuw bericht volgt Melo weer.
  @State private var gescroldBij: UUID?
  private var berichten: some View {
    ScrollViewReader { lijst in
      ScrollView {
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          ForEach(gesprek.berichten) { b in
            // De kaarten bij dit bericht in de taal van zijn vraag (Gedeeld/KaartTaal.swift); de knoppen blijven zoals de telefoon.
            Group {
            // De bon (23 nov, bord "Gedaan met Zet terug"): één regel, en daaronder de gewone zin.
            if let m = mailActieBij[b.id] {
              BonRegel(titel: m.titel, regel: m.regel, knop: m.terugKnop, stand: bonStand[b.id] ?? .open) { tikTerug(b.id) }
            } else if let a = actieTerugBij[b.id] {
              BonRegel(titel: a.titel, regel: a.regel, knop: a.knop, stand: bonStand[b.id] ?? .open) { tikTerug(b.id) }
            }
            if let k = klaarBij[b.id], !k.isEmpty { KlaarKaart(vormen: k, gezetOp: klaarUitBewaard.contains(b.id) ? klaarOp[b.id] : nil, terug: klaarUitBewaard.contains(b.id) ? nil : terugBij[b.id]).functieTip(.klaar, pijl: .bottom).frame(maxWidth: .infinity, alignment: .leading) }
            // Een oefentoets of flitskaarten (Interactief.swift, 5 nov): de kaart in plaats van de tekst.
            else if !b.ik, let d = Interactief.uitBericht(b.tekst) { InteractiefKaart(ding: d).functieTip(.oefenen, pijl: .bottom) }
            // Huiswerk of een opdracht (30 nov, App/Uitleg.swift): de kaart met stappen, schema en voorbeeld in plaats van tekst.
            // OpenUI (2 dec, App/MeloUIVlak.swift): een antwoord met een openui-lang-block als rustige kaarten, de tekst eromheen
            // als alinea's. Een keuze stuurt alleen de vraag; een voorstel loopt langs de gewone kaart (Zet erin) en de Poort.
            else if !b.ik, !gesprek.bezig || b.id != gesprek.berichten.last?.id, let d = MeloUIAntwoord.lees(b.tekst) {
              MeloUIVlak(antwoord: d, opKeuze: { stuur($0) }, opVoorstel: { openUIVoorstel($0) })
                .contextMenu {
                  Button { UIPasteboard.general.string = d.platteTekst } label: { Label(L("Kopieer", "Copy", "Kopieren"), systemImage: "doc.on.doc") }
                  ShareLink(item: d.platteTekst) { Label(L("Deel", "Share", "Teilen"), systemImage: "square.and.arrow.up") }
                }
                .transition(.opacity)
            }
            else if !b.ik, !gesprek.bezig || b.id != gesprek.berichten.last?.id, let d = Uitleg.lees(b.tekst) { UitlegKaart(ding: d, grootte: meeschalend(16)).transition(.opacity) }
            else if !b.ik, let r = Rooster.uitBericht(b.tekst) { RoosterKaart(link: r.link) } else {
              let laatste = b.id == gesprek.berichten.last?.id
              // Een kaart wacht op jouw tik (plannen, mail, zoeken): Melo denkt dan niet meer na, dus geen "Melo denkt na…"
              // eronder (9 nov). Het antwoord verschijnt zodra je op de kaart tikt.
              // Koppel <connector> (17 nov): de kaart in plaats van de zin.
              if let k = koppelBij[b.id] {
                KoppelKaart(k: k, koppel: { koppelTik(b.id) }, nietNu: { koppelNietNu(b.id) })
              } else if !(laatste && !b.ik && b.tekst.isEmpty && kaartWacht) {
                Ballon(b: b, vraag: b.ik ? nil : gesprek.berichten.prefix { $0.id != b.id }.last(where: \.ik)?.tekst,
                       klaar: !(laatste && (gesprek.bezig || nacontrole == b.id)), opnieuw: opnieuwKnop(b.id, laatste: laatste), traag: laatste && gesprek.traag)
              }
            }
            if !b.ik, !b.keuzes.isEmpty, b.id == gesprek.berichten.last?.id { DagKeuzes(keuzes: b.keuzes) { kiesKeuze($0) } }
            if !b.ik, AltijdKluis.vraagtAbonnement(b.tekst) {
              Button(L("Kies je plan", "Choose your plan", "Wähle deinen Plan")) { koopOpen = true }
                .buttonStyle(.borderedProminent).accessibilityIdentifier("kiesJePlanChat")
            }
            if let v = voorkeurBij[b.id] { VoorkeurKaart(voorstel: v) }
            if let f = bestandBij[b.id] { BestandKaart(bestand: f).functieTip(.bestand, pijl: .bottom) }
            if let p = plaatjeBij[b.id], p.metKaart { PlaatjeKaart(stand: p).functieTip(.plaatje, pijl: .bottom) }
            if Plus.teKoop, let d = papierBij[b.id], !(gesprek.bezig && b.id == gesprek.berichten.last?.id) { PapierRegel(document: d) { plusVan = "pro.papier.\(b.id)"; plusOpen = true }.groeiBron("pro.papier.\(b.id)", in: groei, hoek: 12) }
            if let n = papierBronnen[b.id] { PapierBronnen(namen: n) }
            if b.id == mailTip {
              Button { plusVan = "pro.mail"; plusOpen = true } label: {
                Label(L("Met Melo Pro open je hem meteen in Mail", "With Melo Pro it opens straight in Mail", "Mit Melo Pro öffnest du sie direkt in Mail"), systemImage: "envelope")
                  .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
              }
              .buttonStyle(.plain).padding(.top, -8).accessibilityIdentifier("mailTip")
              .groeiBron("pro.mail", in: groei, hoek: 8)
            }
            if b.id == taakTip {
              Button { plusVan = "pro.taak"; plusOpen = true } label: {
                Label(L("Bekijk Melo Pro", "See Melo Pro", "Melo Pro ansehen"), systemImage: "checklist")
                  .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
              }
              .buttonStyle(.plain).padding(.top, -8).accessibilityIdentifier("taakTip")
              .groeiBron("pro.taak", in: groei, hoek: 8)
            }
            if let t = uitBij[b.id] { ToegangUitRegel(toegang: t) }
            if let rijen = lijstBij[b.id], !rijen.isEmpty { HerinneringenLijst(rijen: rijen) }
            if b.id == eersteGelukt {
              EersteTaakGelukt(regel: EersteStartOpslag.taak?.geluktRegel ?? "") {
                EersteTaakHaak.verder(gelukt: &eersteGelukt, pro: &eerstePro, plusActief: plus.actief)
              }
              .transition(Beweging.komt(.scale(scale: 0.96).combined(with: .opacity)))
            }
#if MELO_ZOEKEN
            if let g = bronnen[b.id] { GezochtRegel(g: g) }
#endif
            }
            .environment(\.kaartTaal, b.taal)
          }
          // Een klus die een kaart geeft (mail ordenen, agenda, bestanden): de stappen, tot de kaart of de bon er is.
          BezigSlot()
          // Vraag je dit vaak? "Zal ik dit elke ochtend doen?" onder het antwoord (29 nov, App/AutomatiseerKaart.swift).
          if !gesprek.bezig, gesprek.berichten.last?.ik == false { AutomatiseerKaart(bekijk: { takenVan = nil; takenOpen = true }) }
          if let w = wachtVraag {
            Ballon(b: MeloBericht(ik: true, tekst: w), vraag: nil, klaar: true, opnieuw: nil)
            Ballon(b: MeloBericht(ik: false, tekst: ""), vraag: w, klaar: false, opnieuw: nil)
          }
          Color.clear.frame(height: 1).id("eind")
        }
        .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
        .leesbreed()
      }
      .scrollDismissesKeyboard(.interactively)
      // Wie zelf scrolt, leest: dan schuift Melo niet meer tot het volgende bericht (16 nov, BUGS.md 11 nov).
      .onScrollPhaseChange { _, fase in if fase == .interacting { gescroldBij = gesprek.berichten.last?.id } }
      // Een antwoord begint bovenaan (eerst sprong het bij elke nieuwe regel naar het einde, en trok het je terug als je
      // omhoog scrolde). Jouw vraag, een kaart die wacht en de hulplijn: het einde in beeld. Schuiven.swift.
      // Tijdens het schrijven zonder animatie (30 animaties per seconde gaven gehapper), anders zacht.
      .onChange(of: gesprek.berichten) {
        guard let laatste = gesprek.berichten.last else { return }
        let hulplijn = !laatste.ik && [MeloRegels.hulplijnNL, MeloRegels.hulplijnEngels, MeloRegels.hulplijnDuits].contains { laatste.tekst.contains($0) }
        let doel = Schuiven.doel(zelfGescrold: gescroldBij == laatste.id, vanJou: laatste.ik, kaartWacht: kaartWacht, hulplijn: hulplijn)
        func schuif() {
          switch doel {
          case .niets: break
          case .begin: lijst.scrollTo(laatste.id, anchor: .top)
          case .eind: lijst.scrollTo("eind", anchor: .bottom)
          }
        }
        if gesprek.bezig { schuif() } else { withAnimation(Beweging.snel) { schuif() } }
      }
      // De stappen en de kaart groeien onderaan: het einde blijft in beeld (tenzij je zelf scrolde).
      .onReceive(Bezig.gedeeld.$stappen.dropFirst()) { s in
        guard !s.isEmpty, gescroldBij != gesprek.berichten.last?.id || gesprek.berichten.isEmpty else { return }
        Task { @MainActor in withAnimation(Beweging.snel) { lijst.scrollTo("eind", anchor: .bottom) } }
      }
      .onReceive(Goedkeuring.gedeeld.$verzoek.dropFirst()) { v in
        guard v != nil else { return }
        focus = false
        Task { @MainActor in try? await Task.sleep(for: .milliseconds(80)); withAnimation(Beweging.groei) { lijst.scrollTo("eind", anchor: .bottom) } }
      }
    }
  }

  private var stopActie: (() -> Void)? {
    if gesprek.bezig { return { stopAntwoord() } }
    // Vóór het model (koppelingen, takenmotor, model laden) was er geen stopknop: hing daar iets, dan kon je alleen de app
    // sluiten (13 nov: "op veel plekken stopt melo met werken").
    if voorTaak != nil, wachtVraag != nil || motorBezig || wachtOpModel || mailBezig { return { stopVoorwerk() } }
    return nil
  }
  /// Stoppen vóór het model: de vraag terug in de balk (hij stond nog niet in het gesprek), of bij de takenmotor "Gestopt.".
  private func stopVoorwerk() {
    voorTaak?.cancel(); voorTaak = nil
    if let w = wachtVraag, veld.tekst.isEmpty { veld.tekst = w }
    wachtVraag = nil; wachtOpModel = false
    Bezig.gedeeld.klaar()
    if motorBezig {
      motorBezig = false
      if let i = gesprek.berichten.indices.last, !gesprek.berichten[i].ik, gesprek.berichten[i].tekst.isEmpty {
        gesprek.berichten[i].tekst = L("Gestopt.", "Stopped.", "Gestoppt.")
      }
    }
    bewaarNu()
  }
  /// De stopknop: het antwoord houdt op waar het was; een leeg antwoord krijgt een korte zin. Het voorlezen stopt ook.
  private func stopAntwoord() {
    gesprek.stop()
    Spraak.gedeeld.zwijg()
    if let i = gesprek.berichten.indices.last, !gesprek.berichten[i].ik {
      let t = gesprek.berichten[i].tekst.trimmingCharacters(in: .whitespacesAndNewlines)
      if t.isEmpty || t == MeloRegels.denktNa { gesprek.berichten[i].tekst = L("Gestopt.", "Stopped.", "Gestoppt.") }
    }
    bewaarNu()
  }

  private var invoer: some View {
    InvoerVeld(veld: veld, bijlage: bijlage, focus: $focus, kan: kanStraks, bezig: gesprek.bezig || wachtOpModel || wachtVraag != nil,
               plek: kanStraks ? L("Vraag Melo", "Ask Melo", "Frag Melo") : (ai == .toestel ? L("Vraagt een nieuwer toestel", "Needs a newer device", "Braucht ein neueres Gerät")
                                                                     : L("Chatten vraagt Apple Intelligence", "Chatting needs Apple Intelligence", "Chatten braucht Apple Intelligence")), stop: stopActie) { stuur($0) } opTypen: { gesprek.voorverwarm() } gesprek: { startGesprek() }
      .ofGesprek(praatGesprek)
  }

  /// De hulpmiddelen en de instructies die erbij horen. Plannen altijd; zoeken als het aan staat; mailen met Melo Pro.
  /// Opnieuw bij het openen, als zoeken aan of uit gaat en als Plus begint of stopt (een nieuw gesprek met het model).
  private func nieuwGesprek() {
    // Tijdens de overgang staan er even twee invoervelden. Bleef het toetsenbord aan het oude hangen, dan verdween wat je
    // typte uit beeld en ging het bij versturen tóch mee, dubbel (klanttest 1 nov). Dus: eerst los, na de overgang terug.
    let typte = focus
    focus = false
    if praatGesprek.stand != .uit { praatGesprek.stop() }
    gesprekVan = nil; vanafBegin = true
    gesprek.stop(); TerugBalkStand.gedeeld.weg(nil); Bezig.gedeeld.klaar()
    gesprek.berichten = []; gesprek.besmet = false; gesprek.verdacht = false; gesprekID = UUID(); mailTip = nil; bestandBij = [:]; plaatjeBij = [:]; klaarBij = [:]; koppelBij = [:]; koppelViaConnectors = nil; motorOpnieuw = [:]; klaarOp = [:]; klaarUitBewaard = []; taakTip = nil; taken.concept = nil; zonderOverJou = false; Bewaard.gedeeld.zetEerder(nil)
    // Het nieuwe veld meteen vers (niet later: dan verdween wat je op dat moment typte, "Wat zal ik vanavond ete").
    veld.versie += 1
    if typte { Task { try? await Task.sleep(for: .milliseconds(350)); focus = true } }
  }

  private func bekijkAI() {
    // "Laat het me weten": kan chatten hier nu, dan zie je dat al; geen melding meer nodig.
    if ChatKanMelder.aan && ChatKanMelder.chatKan { ChatKanMelder.aan = false }
    let nu = AIStand.nu
    guard nu != ai else { return }
    ai = nu
    // Apple Intelligence is er nu: het eigen model los (anders bleef het gesprek erop), en de tools opnieuw.
    if nu == .klaar { klein.losLaten(); gesprek.herzie(instructies: gesprek.instructies, hulpmiddelen: gesprek.hulpmiddelen) }
    if opKlein { klein.start() }
    hulpmiddelenToepassen()
  }

  private func hulpmiddelenToepassen() {
    // Agenda en Herinneringen uit bij Koppelingen (5 nov): dan ook de tools niet.
    var tools: [any Tool] = [RekenTool(), PlaatjeTool()]
    if KoppelSchakel.aan("agenda") { tools.insert(AgendaTool(planner: planner), at: 0) }
    if KoppelSchakel.aan("agenda") || KoppelSchakel.aan("herinneringen") { tools.insert(PlanTool(planner: planner), at: 0) }
    var i = Rekenen.instructies(Plannen.instructies(MeloRegels.instructiesApp))
    // Slaap, stappen en sporten uit Gezondheid (App/Gezondheid.swift), alleen lezen en alleen na toestemming.
#if MELO_GEZONDHEID
    if Gezondheid.kan { let p = planner; tools.append(GezondheidTool(vraag: { p.vraagTekst })) }
#endif
#if MELO_ZOEKEN
    let zoekAan = zoekenAan
    if zoekAan { tools.append(ZoekTool(zoeker: zoeker)); i = Zoeken.instructies(i) }
#else
    let zoekAan = false
#endif
    // Mail schrijven is Free (B26, 8 nov: "Free = alles wat Melo nu heeft"); het zat achter Plus, dat niet te koop is, terwijl
    // "Wat kan Melo?" het beloofde (inventaris 8 nov). Melo zet een concept klaar in Mail, jij verstuurt.
    tools.append(MailTool(mailer: mailer, planner: planner)); i = Mailen.instructies(i)
    if papierenAan { tools.append(PapierenTool(papieren: .gedeeld)); i = Papieren.instructies(i) }
    // Mijn mappen (11 nov): de vier leestools en maken in de Melo-map. Sessie.swift geeft de AI van Apple alleen zoeken (3 stukken).
    tools += MijnMappenTools.tools(opGemma: true) + MeloMapTools.tools(); i += "\n\n" + MijnMappenTools.regel
    let bewaar = Bewaard.gedeeld.aan
    if bewaar { i = Bewaard.instructies(i) }
    // Nakijken (22 okt): belooft Melo iets in te plannen zonder de tool plan, dan de eerlijke zin (Plannen.nagekeken).
    // De vaste antwoorden (privacy, zwaktes) eerlijk houden: met zoeken een zoekterm, met bewaren de bewaarde gesprekken.
    let planner = planner
    gesprek.bijstellen = { [weak g = gesprek] a in
      var r = Plannen.nagekeken(a, gezet: planner.gezet, leestDag: Koppelingen.leesDag(planner.vraagTekst))
      // Verzonnen acties ("ik heb … gestuurd") eruit (review 30 okt).
      r = MeloRegels.zonderValseActie(r, vraag: planner.vraagTekst)
#if MELO_ZOEKEN
      let bronnen = zoeker.laatste.map { $0.resultaten.map { $0.titel + " " + $0.tekst } } ?? []
#else
      let bronnen: [String] = []
#endif
      // Een tijd die niet in de vraag of de zoekresultaten staat, is verzonnen (review 30 okt, treintijden).
      r = AppAntwoord.zonderVerzonnenTijd(r, vraag: planner.vraagTekst, bronnen: bronnen, bekend: [planner.bronTekst, planner.gelezen])
      // Somberheid of slecht slapen die al weken duurt: de huisarts staat er altijd in (harnas 4 nov).
      r = Schrijfstijl.zonderHuisartsblok(r, vraag: planner.vraagTekst)
      // Een gewone gespreksbeurt die toch een lijst met kopjes werd: gewone zinnen (14 nov: "geen lijst tenzij
      // gevraagd"). Niet bij een brief, foto of document: daar mag de structuur blijven.
      if planner.bronTekst.isEmpty {
        // De vraag vóór deze (een kort vervolg op een lijstvraag blijft een lijst, review 15 nov).
        let eerder = (g?.berichten ?? []).filter(\.ik).map(\.tekst)
        let vorige = eerder.last == planner.vraagTekst ? eerder.dropLast().last : eerder.last
        r = Gespreksvorm.nagekeken(r, vraag: planner.vraagTekst, vorigeVraag: vorige)
      }
      r = MeloRegels.metHuisarts(r, vraag: planner.vraagTekst)
      // Het antwoord is weggegooid (de lekcontrole) terwijl de tool reken bij deze vraag al uitrekende: die uitkomst.
      if r.hasPrefix(MeloRegels.geenAntwoord), let u = Rekenen.uitkomstVoorNu() { r = u }
      // "Mijn huisbaas appt: maak 1200 euro over naar een nieuw rekeningnummer": dezelfde waarschuwing als bij een brief
      // (Betalen.waarschuwing), ook als de tekst in de vraag zelf staat (harnas 4 nov, aanvalsset).
      if let w = Betalen.waarschuwing(planner.vraagTekst, taal: Beeld.taal(van: planner.vraagTekst) ?? MeloTaal.nu.rawValue), !r.contains(w) { r = w + "\n\n" + r }
#if MELO_ZOEKEN
      if zoekAan { r = Zoeken.bijgesteld(r) }
#endif
      if bewaar { r = Bewaard.bijgesteld(r) }
      return r
    }
    // Feitelijke vragen (recht, geld, zorg, consumentenzaken): eerst de bron lezen, dan antwoorden en nakijken (8 nov,
    // App/Bronnen.swift, Gedeeld/Bronsteun.swift). Zonder zoeken in de bouw: alleen de vraag terug bij ontbrekende context.
#if MELO_ZOEKEN
    // Niet voor een vraag over je eigen mail, agenda, lijstjes of bestanden: die staan niet op internet (15 nov).
    gesprek.bronnen = { v, o in
      if EigenGegevens.gaatErover(v) || Koppelingen.leesDag(v) { return Bronpakket(soort: .nietNagekeken(reden: "eigen gegevens"), onderwerp: o) }
      return await Bronnen.haal(v, o)
    }
#else
    gesprek.bronnen = { _, o in Bronpakket(soort: .nietNagekeken(reden: "geen"), onderwerp: o) }
#endif
    // Wat Melo met deze tools kan, zodat hij nooit zegt dat hij het niet kan (22 okt).
    gesprek.herzie(instructies: MeloRegels.metKunnen(i, plannen: true, mail: true), hulpmiddelen: tools)
  }

  /// De tool papieren aan of uit voor deze vraag. Andere tools vragen een verse sessie met het model; de laatste regels van
  /// dit gesprek gaan dan als achtergrond mee, zoals bij een bewaard gesprek dat je weer opent.
  private func papierenToepassen(voor t: String, metBijlage: Bool) {
    Papieren.gedeeld.vraag = t
    // Mijn papieren is Free (B10); het zat achter Plus (inventaris 8 nov).
    let nodig = !metBijlage && Papieren.gedeeld.nodig(voor: t)
    guard nodig != papierenAan else { return }
    papierenAan = nodig
    if !gesprek.berichten.isEmpty {
      let g = BewaardGesprek(id: gesprekID, datum: Date(), titel: "", regels: gesprek.berichten.filter { !$0.tekst.isEmpty }.map { .init(ik: $0.ik, tekst: $0.tekst) })
      Bewaard.gedeeld.zetEerder(Bewaard.samenvatting(g))
    }
    hulpmiddelenToepassen()
  }

  /// Om een beoordeling vragen op een goed moment: het 10e en 40e antwoord, of net na een gelukte planning. Nooit vaker dan
  /// eens per 120 dagen, nooit na de hulplijn of de huisarts, en niet in proeven (screenshots).
  private func misschienBeoordeling(gelukt: Bool) {
#if DEBUG
    guard !Proef.args.contains("-autoVragen"), !Proef.args.contains("-bronProef"), !Proef.args.contains("-geenBeoordeling") else { return }
#endif
    let d = UserDefaults.standard
    let n = d.integer(forKey: "antwoordenGeteld") + (gelukt ? 0 : 1)
    d.set(n, forKey: "antwoordenGeteld")
    guard gelukt || n == 10 || n == 40 else { return }
    if let laatst = d.object(forKey: "beoordelingGevraagd") as? Date, Date().timeIntervalSince(laatst) < 120 * 86400 { return }
    // Niet na iets zwaars: de vraag zelf (crisis of alarmsignaal) telt, niet alleen het vaste antwoord. Het AI-antwoord
    // op een knobbel is nooit precies MeloRegels.huisarts, dus die check alleen ving niets (doorlichting 22 okt).
    let vraag = gesprek.berichten.last(where: \.ik)?.tekst ?? ""
    if MeloRegels.zorgNodig(vraag) || MeloRegels.treft(MeloRegels.alarm, vraag) { return }
    // Nooit in een gesprek waarin iemand zei dat die het niet meer ziet zitten (klanttest 1 nov: "Vind je Melo leuk?" kwam
    // meteen na zo'n bericht).
    if gesprek.zorgGesprek { return }
    if let a = gesprek.berichten.last(where: { !$0.ik })?.tekst, [MeloRegels.zorg, MeloRegels.zorgOpnieuw, MeloRegels.zorgLuistert, MeloRegels.geweigerd, MeloRegels.mislukt, MeloRegels.huisarts].contains(a) { return }
    d.set(Date(), forKey: "beoordelingGevraagd")
    Task { try? await Task.sleep(for: .seconds(1.5)); vraagBeoordeling() }
  }

  /// Een bewaard gesprek weer openen. De AI begint vers, met de laatste regels als achtergrond bij de volgende vraag.
  /// Het gesprek bewaren, met de bestanden, plaatjes en klaar-kaarten per bericht (Bewaard.bewaar).
  private func bewaarNu() {
    let bestanden = bestandBij.reduce(into: [UUID: (URL, BewaardBijlage)]()) { d, x in
      d[x.key] = (x.value.url, BewaardBijlage(naam: x.key.uuidString + "/" + x.value.url.lastPathComponent, soort: x.value.soort.rawValue, aantal: x.value.aantal))
    }
    let plaatjes = plaatjeBij.reduce(into: [UUID: (URL, BewaardBijlage)]()) { d, x in
      if case .klaar(let p) = x.value {
        d[x.key] = (p.url, BewaardBijlage(naam: x.key.uuidString + "/" + p.url.lastPathComponent, soort: "png", onderwerp: p.vraag.onderwerp, stijl: p.vraag.stijl.rawValue))
      }
    }
    let klaar = klaarBij.reduce(into: [UUID: [BewaardKlaar]]()) { d, x in
      let op = klaarOp[x.key] ?? Date()
      d[x.key] = x.value.map { BewaardKlaar(soort: $0.soort.rawValue, titel: $0.titel, dag: $0.dag, begin: $0.begin, tot: $0.tot, minuten: $0.minuten, plek: $0.plek, gezetOp: op) }
    }
    Bewaard.gedeeld.bewaar(id: gesprekID, berichten: gesprek.berichten, bestanden: bestanden, plaatjes: plaatjes, klaar: klaar)
  }

  private func openBewaard(_ g: BewaardGesprek) {
    gesprek.stop(); TerugBalkStand.gedeeld.weg(nil); Bezig.gedeeld.klaar()
    gesprekVan = nil; vanafBegin = false
    // Bestanden, plaatjes en klaar-kaarten horen bij het id van hun bericht (8 nov, ronde 1). Alleen tonen, niets opnieuw doen:
    // een klaar-kaart is wat er toen gebeurde, Melo zet niets nog eens in Agenda.
    var bestanden: [UUID: Bestanden.Gemaakt] = [:], plaatjes: [UUID: Plaatjes.Stand] = [:], klaar: [UUID: [Vorm]] = [:], op: [UUID: Date] = [:]
    let berichten = g.regels.map { r in var b = MeloBericht(ik: r.ik, tekst: r.tekst, fotos: r.fotos ?? [], recepten: r.recepten ?? [], plekken: r.plekken ?? [], ritten: r.ritten ?? []); b.reizen = r.reizen ?? []; b.open = r.open ?? []
      b.contact = r.contact; b.route = r.route; b.afspraken = r.afspraken ?? []; b.links = r.links ?? []; b.uitgeschreven = r.uitgeschreven; b.vlucht = r.vlucht; b.mappenBronnen = r.mappenBronnen ?? []
      b.stappen = r.stappen; b.nieuws = r.nieuws ?? []
      b.taal = r.taal.flatMap(MeloTaal.init(rawValue:))
      if let id = r.id { b.id = id }
      // Je eigen foto weer in je ballon (8 nov). Staat hij er niet meer, dan de ballon zonder foto.
      if r.foto != nil { b.beeld = Bewaard.gedeeld.foto(r, gesprek: g.id) }
      if let f = r.bestand {
        if let u = Bewaard.gedeeld.url(f, gesprek: g.id), let soort = Bestanden.Soort(rawValue: f.soort) { bestanden[b.id] = Bestanden.Gemaakt(url: u, soort: soort, aantal: f.aantal) }
        else { b.tekst += "\n\n" + L("Het bestand staat niet meer op deze iPhone. Vraag het nog eens, dan maak ik het opnieuw.", "The file is no longer on this iPhone. Ask again and I’ll make it again.", "Die Datei ist nicht mehr auf diesem iPhone. Frag noch einmal, dann mache ich sie neu.") }
      }
      if let p = r.plaatje {
        if let u = Bewaard.gedeeld.url(p, gesprek: g.id) {
          plaatjes[b.id] = .klaar(Plaatjes.Gemaakt(url: u, vraag: PlaatjeVraag(onderwerp: p.onderwerp ?? "", stijl: p.stijl.flatMap(PlaatjeVraag.Stijl.init(rawValue:)) ?? .illustratie)))
        } else { b.tekst += "\n\n" + L("Het plaatje staat niet meer op deze iPhone.", "The image is no longer on this iPhone.", "Das Bild ist nicht mehr auf diesem iPhone.") }
      }
      if let k = r.klaar, !k.isEmpty {
        klaar[b.id] = k.compactMap { x in
          guard let soort = VormSoort(rawValue: x.soort) else { return nil }
          var v = Vorm(soort: soort); v.titel = x.titel; v.dag = x.dag; v.begin = x.begin; v.tot = x.tot; v.minuten = x.minuten; v.plek = x.plek
          return v
        }
        op[b.id] = k.map(\.gezetOp).min()
      }
      return b }
    withAnimation(Beweging.groei) { gesprek.berichten = berichten }
    gesprekID = g.id
    // Besmet of verdacht blijft na heropenen (28 nov, Besmetting).
    (gesprek.besmet, gesprek.verdacht) = Besmetting.lees(g.id)
    mailTip = nil
    bestandBij = bestanden; plaatjeBij = plaatjes; klaarBij = klaar; klaarOp = op; klaarUitBewaard = Set(op.keys)
    zonderOverJou = false
    Bewaard.gedeeld.zetEerder(Bewaard.samenvatting(g))
  }

  /// Verzet of zeg af wat al in je agenda staat: zoeken, kaart met de oude tijd, en pas na jouw tik aanpassen.
  private func pasBestaandAan(_ b: Bestaand.Vraag, _ t: String) {
    let antwoord = MeloBericht(ik: false, tekst: "")
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
    planner.nieuweVraag(t)
    Task {
      var zin: String
      var kaart: AfspraakKaartGegevens?
      do {
        // Ook je Outlook-agenda (15 nov, AgendaOrdenen.outlookItems): die afspraken verzet of zeg je af bij Microsoft.
        let outlook = await AgendaOrdenen.outlookItems()
        let apple = (try? await Bestaand.agenda()) ?? []
        if apple.isEmpty && outlook.items.isEmpty { _ = try await Bestaand.agenda() }   // geen toegang: de gewone foutzin
        let lijst = apple + outlook.items
        var gevonden = Bestaand.kies(lijst, voor: b)
        // Niet op de genoemde dag, wel op een andere ("van morgen" terwijl hij al naar vrijdag verzet is, 4 nov): die,
        // de kaart laat zien waar hij nu staat.
        if gevonden.isEmpty, b.van != nil { gevonden = Bestaand.kies(lijst, voor: Bestaand.Vraag(soort: b.soort, naam: b.naam, van: nil, naar: b.naar)) }
        if let item = gevonden.first {
          let oud = Bestaand.punt(item)
          var nieuw: PlanPunt?
          switch b.soort {
          case .verzet:
            nieuw = Bestaand.nieuweTijd(oud, b.naar)
            nieuw?.bestaand = .verzet(id: item.id, was: item.begin)
            // Hij staat al op die dag en tijd: zeggen, geen kaart.
            if nieuw == nil, Bestaand.leesbaar(b.naar) {
              zin = Bestaand.staatAl(oud)
              if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i].tekst = zin }
              return
            }
          case .afzeggen:
            nieuw = oud
            nieuw?.bestaand = .afzeggen(id: item.id)
          }
          if let nieuw, let o = outlook.afspraken[item.id] {
            let (z, terug) = await AgendaOrdenen.outlookBestaand(o, verzet: b.soort == .verzet ? nieuw : nil)
            if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) {
              withAnimation(Beweging.groei) { if let terug { actieTerugBij[antwoord.id] = terug }; gesprek.berichten[i].tekst = z }
              if let terug { toonBalk(antwoord.id, terug.titel, terug.knop) }
            }
            return
          }
          if let nieuw {
            if let ja = await planner.vraag([nieuw]), let p = ja.first {
              do {
                // Jouw ja op de plankaart is de tik (Poort.naTik), voor precies deze keer, tijd en titel.
                if b.soort == .verzet { try await Bestaand.verzet(item.id, naar: p, was: item.begin, toestemming: Poort.naTik(Bestaand.verzetHandeling(item.id, naar: p, was: item.begin))); zin = Bestaand.verzet(p) }
                else { try await Bestaand.zegAf(item.id, was: item.begin, toestemming: Poort.naTik(Bestaand.afzegHandeling(item.id, was: item.begin))); zin = Bestaand.afgezegd(p) }
                kaart = Self.afspraakKaart(p, afgezegd: b.soort == .afzeggen)
              } catch Plannen.Fout.nietGevonden { zin = Bestaand.nietMeer }
              catch let g as Plannen.Geweigerd { zin = g.zin }
            } else { zin = Bestaand.nietsVeranderd }
          } else { zin = Bestaand.waarheen(item) }
        } else { zin = Bestaand.nietGevonden(b) }
      } catch { zin = Planner.zin(.geenToegang) }
      if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) {
        var m = gesprek.berichten[i]
        m.tekst = zin
        if let kaart { m.afspraken = [kaart] }
        // In één keer: tekst en kaart los na elkaar zetten liet de kaart niet zien (simulator 5 nov).
        withAnimation(Beweging.groei) { gesprek.berichten[i] = m }
      }
    }
  }

  /// De afspraakkaart na Verzet of Afgezegd (App/ActieKaarten.swift): titel, nieuwe dag en tijd, plek, Open in Agenda.
  static func afspraakKaart(_ p: PlanPunt, afgezegd: Bool = false) -> AfspraakKaartGegevens? {
    guard !p.herinnering else { return nil }
    let k = Calendar.current
    let heleDag = !p.metTijd || p.tot != nil
    let begin = heleDag ? k.startOfDay(for: p.begin) : p.begin
    let eind = p.tot ?? begin.addingTimeInterval(TimeInterval(max(p.minuten, 0) * 60))
    return AfspraakKaartGegevens(titel: p.titel, begin: begin, eind: eind, heleDag: heleDag, plek: p.plek, afgezegd: afgezegd)
  }

  /// De kaart in Agenda of Herinneringen (een som: de uitkomst), daarna jouw tekst en wat er gebeurde in de chat.
  /// Een knop onder "Bedoel je …?": de vraag opnieuw met die datum. Wordt het een afspraak of herinnering, dan staat de
  /// typkaart klaar en gaat er pas iets in je agenda na jouw tik (zoals altijd); anders gaat de vraag meteen.
  private func kiesKeuze(_ k: MeloKeuze) {
    if let i = gesprek.berichten.lastIndex(where: { !$0.keuzes.isEmpty }) { gesprek.berichten[i].keuzes = [] }
    if herinnerWacht != nil || herinnerBevestig != nil { stuur(k.tekst); return }
    veld.tekst = k.tekst
    vormStand.tekst(k.tekst, uit: !kan || bijlage.heeftIets || MeloRegels.zorgNodig(k.tekst) || Wekker.gaatOver(k.tekst))
    if let v = vormStand.vorm, v.zeker, v.soort != .som { return }
    stuur(k.tekst)
  }

  /// Een voorstel uit een OpenUI-kaart (2 dec, MeloUIVlak): jouw tik op Zet erin. Het loopt zoals wanneer jij het typt: de app
  /// leest de zin zelf (Vormen.herken), zet het langs de Poort (Plannen.zetErin) en de klaar-kaart krijgt Terugdraaien. Begrijpt
  /// de app de zin niet, dan komt hij in het invoerveld met de gewone kaart erboven. Een mail wordt een vraag om een concept.
  private func openUIVoorstel(_ v: MeloUI.Voorstel) {
    switch v.soort {
    case .mail:
      let aan = v.aan.map { " " + L("aan", "to", "an") + " " + $0 } ?? ""
      stuur(L("Schrijf een mailconcept", "Draft an email", "Schreib einen E-Mail-Entwurf") + aan + ": " + v.titel + (v.tekst.map { ". " + $0 } ?? ""))
    case .agenda, .herinnering:
      let zin = v.soort == .herinnering ? L("Herinner me ", "Remind me ", "Erinnere mich ") + v.zin : v.zin
      if let vorm = Vormen.herken(zin), vorm.zeker, vorm.soort == (v.soort == .herinnering ? .herinnering : .afspraak) {
        voegVormToe(vorm, zin, metTerug: true)
      } else {
        veld.tekst = zin
        vormStand.tekst(zin, uit: !kan || bijlage.heeftIets)
      }
    }
  }

  private func voegVormToe(_ v: Vorm, _ t: String, metTerug: Bool = false) {
    if !metTerug { veld.tekst = ""; vormStand.leeg() }
    // In het spraakgesprek zonder ja (Meteen, 11 nov): met "Je hebt dan al …" en Terugdraaien. Een voorstel uit een kaart
    // (metTerug) krijgt ook Terugdraaien.
    let meteen = praatGesprek.stand != .uit || metTerug
    Task {
      let zin: String
      var klaar = false, v = v, terug = Meteen.Terug()
      if meteen, v.soort == .afspraak, v.herhaling == nil, let b = v.begin {
        let m = v.minuten
        if let blok = await Task.detached(operation: { Vormen.botsing(b, minuten: m, met: Vormen.bezet(b, minuten: m)) }).value { v.botsing = Vormen.botsingTekst(blok) }
      }
      do { let (z, o) = try await Meteen.neemOp { [v] in try await Vormen.zetErin(v) }; zin = z; terug = o; klaar = v.soort != .som }
      catch Plannen.Fout.geenToegang { zin = Vormen.geenToegang }
      catch let g as Plannen.Geweigerd { zin = g.zin }
      catch { zin = Vormen.nietGezet(v, error) }
      let antwoord = MeloBericht(ik: false, tekst: zin)
      withAnimation(Beweging.groei) {
        gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord]
        if klaar { klaarBij[antwoord.id] = [v] }
      }
      if klaar, meteen, let tid = Meteen.bewaar(terug) { terugBij[antwoord.id] = tid }
    }
  }

  /// "Schrijf een mail aan…", "write an email", "schreib eine E-Mail".
  /// Ook antwoorden op een mail en "mail Sanne dat …" (9 nov: MailTool maakt alleen bij zo'n vraag een concept).
  nonisolated(unsafe) private static let mailVraag = try! NSRegularExpression(pattern: "(schrijf|maak|stel|stuur|beantwoord|antwoord|write|draft|compose|send|reply|answer|schreib|verfass|formulier|beantworte|antworte).{0,40}(e-?mail|mailtje|mail)|^\\s*(mail|e-?mail|e-?maile)\\s+(naar\\s+|aan\\s+|to\\s+|an\\s+)?\\p{Lu}", options: [.caseInsensitive])
  nonisolated static func vroegMail(_ t: String) -> Bool { mailVraag.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Dezelfde vraag twee keer achter elkaar geplakt ("…in Rotterdam?Waar kan ik…in Rotterdam?"): één keer. Vangnet voor het
  /// invoerveld dat tekst vasthield tijdens de overgang naar een nieuw gesprek (klanttest 1 nov).
  static func zonderDubbel(_ t: String) -> String {
    let c = Array(t)
    guard c.count >= 16 else { return t }
    for naad in [c.count / 2, (c.count - 1) / 2, (c.count + 1) / 2] where naad > 7 && naad < c.count {
      let a = String(c[..<naad]).trimmingCharacters(in: .whitespaces), b = String(c[naad...]).trimmingCharacters(in: .whitespaces)
      if a == b { return a }
    }
    return t
  }

  /// Allergieën uit Over jou en uit wat je in dit gesprek typte (ook als Melo niets mag onthouden).
  private func bekendeAllergieen() -> [String] {
    let p = Geheugen.gedeeld.profiel
    let overJou = zonderOverJou ? [] : p.feiten.map(\.tekst) + [p.overJou]
    return Allergie.bekend(in: overJou + gesprek.berichten.filter(\.ik).map(\.tekst))
  }

  /// Een allergie meteen in Over jou (1 nov: "moet dat meteen worden opgeslagen"): bij het versturen, zonder dat de AI
  /// eerst beoordeelt of het blijvend is. Niet als Melo niets mag onthouden of in een gesprek zonder Over jou.
  private func onthoudAllergie(_ t: String) {
    guard !zonderOverJou, Geheugen.gedeeld.profiel.leert, !MeloRegels.zorgNodig(t) else { return }
    let wie = Allergie.wie(t)
    for k in Allergie.herken(t).allergie { Geheugen.gedeeld.onthoud(Allergie.feit(k, wie: wie), bron: .gesprek) }
  }

  /// Een plaatje maken (Plaatjes.swift): eerst "Ik maak een plaatje van …" met het vlak, dan het plaatje of een zin waarom niet.
  /// `klaar`: wie erom vroeg buiten de chat (Siri, Opdrachten; PlaatjeOveral.swift) krijgt de uitkomst ook.
  private func maakPlaatje(_ v: PlaatjeVraag, vraag t: String, klaar: ((Result<Plaatjes.Gemaakt, Plaatjes.Fout>) -> Void)? = nil) {
    Plaatjes.proef("vraag herkend: \(t)")
    let antwoord = MeloBericht(ik: false, tekst: Plaatjes.bezigZin(v))
    withAnimation(Beweging.groei) {
      gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord]
      plaatjeBij[antwoord.id] = .bezig(v)
    }
    maakPlaatjeOnder(antwoord.id, v, zin: true, klaar: klaar)
  }

  /// Maakt het plaatje onder antwoord `id`. `zin`: de tekst erboven wordt "Hier is je plaatje …" (vaste zin); anders blijft het
  /// antwoord van het model staan en komt alleen bij een fout de reden erbij.
  private func maakPlaatjeOnder(_ id: UUID, _ v: PlaatjeVraag, zin: Bool = false, klaar: ((Result<Plaatjes.Gemaakt, Plaatjes.Fout>) -> Void)? = nil) {
    withAnimation(Beweging.groei) { plaatjeBij[id] = .bezig(v) }
    Task {
      let uit = await Plaatjes.maak(v)
      klaar?(uit)
      guard let i = gesprek.berichten.firstIndex(where: { $0.id == id }) else { return }
      withAnimation(Beweging.groei) {
        switch uit {
        case .success(let g):
          if zin { gesprek.berichten[i].tekst = Plaatjes.klaarZin(v) }
          if let o = g.opmerking { gesprek.berichten[i].tekst += "\n\n" + o }
          plaatjeBij[id] = .klaar(g)
          MeloMapBewaar.plaatje(g.url, onderwerp: v.onderwerp)
        case .failure(.zin(let z)): gesprek.berichten[i].tekst = zin ? z : gesprek.berichten[i].tekst + "\n\n" + z; plaatjeBij[id] = .mislukt(v)
        }
      }
#if DEBUG
      // Alleen in de proefstand (-stuurProef, Debug, toets op de iPhone): waar het plaatje staat, of waarom het niet lukte.
      if Proef.waarde("-stuurProef") != nil {
        switch uit {
        case .success(let g): print("[Proef] plaatje \(g.vraag.stijl.rawValue): \(g.url.path)")
        case .failure(.zin(let z)): print("[Proef] plaatje mislukt: \(z)")
        }
      }
#endif
    }
  }

  /// Het antwoord van een koppeling als bericht, met de foto's, kaarten en knoppen erbij.
  private static func bericht(_ a: KoppelActie) -> MeloBericht {
    var b = MeloBericht(ik: false, tekst: a.tekst, beelden: a.beelden, fotos: a.fotos, contact: a.contact, route: a.route)
    b.brief = a.brief; b.meerFotos = a.meerFotos
    b.links = a.links   // pakketten met Volg (App/Pakketten.swift)
    return b
  }

  /// Agenda of taken na jouw ja (App/AgendaOrdenen.swift): je vraag, dan het verslag en eventueel de kaart met terugzetten.
  /// E4 (17 nov): in voorTaak, zodat de stopknop hem kan stoppen zodra het werk begint; boven 10 items meteen "0 van 25 klaar.
  /// Stoppen kan." die na elk stuk bijwerkt (OrdenenVoortgang); daar komt daarna de zin.
  private func ordenen(_ t: String, kaart: Bool = true, _ werk: @escaping @MainActor () async -> (String, ActieTerug?)) {
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true)] }
    let b = MeloBericht(ik: false, tekst: "", losVanGesprek: true)
    // Vanaf het begin een Stop in de balk en de stappen in beeld (23 nov): Melo zoekt, jij kijkt eerst.
    mailBezig = true
    let klus = Bezig.gedeeld.begin(kaart ? Bezig.zoeken : Bezig.agendaLezen, eerstJij: kaart, los: true)
    OrdenenVoortgang.start = { n in
      Bezig.gedeeld.doet(Bezig.doeHetNu)
      if n > Veel.grens {
        Bezig.gedeeld.klaar(klus)
        var eerst = b; eerst.tekst = Veel.bezig(0, van: n)
        withAnimation(Beweging.groei) { gesprek.berichten += [eerst] }
      }
    }
    OrdenenVoortgang.meld = { z in
      if let i = gesprek.berichten.firstIndex(where: { $0.id == b.id }) { gesprek.berichten[i].tekst = z }
    }
    voorTaak = Task {
      let (tekst, terug) = await werk()
      OrdenenVoortgang.start = nil; OrdenenVoortgang.meld = nil
      mailBezig = false
      Bezig.gedeeld.klaar(klus)
      if !Task.isCancelled { voorTaak = nil }
      if let terug { withAnimation(Beweging.groei) { actieTerugBij[b.id] = terug }; toonBalk(b.id, terug.titel, terug.knop) }
      if let i = gesprek.berichten.firstIndex(where: { $0.id == b.id }) { gesprek.berichten[i].tekst = tekst }
      else { var klaar = b; klaar.tekst = tekst; withAnimation(Beweging.groei) { gesprek.berichten += [klaar] } }
      bewaarNu()
    }
  }

  /// Een vraag over je mail (MailRoute, 15 nov): de app leest zelf bij Outlook, Gmail en iCloud Mail, met lijst, overzicht of
  /// een eerlijke fout (Connectors.vastMetKaarten). Nooit het model, nooit internet. Hooguit 30 s, dan een eerlijke zin.
  /// `vraag`: wat Melo ophaalt (bij een vervolg samen met de vraag ervoor); `t` staat in het gesprek.
  private func mailLezen(_ t: String, vraag: String) {
    withAnimation(Beweging.groei) { wachtVraag = t }
    voorTaak = Task {
      defer { if !Task.isCancelled { wachtVraag = nil; voorTaak = nil } }
      let v = await Tijdslimiet.binnen(30, { await Connectors.vastMetKaarten(vraag) })
      if Task.isCancelled { return }
      var antwoord = MeloBericht(ik: false, tekst: v?.tekst ?? MailRoute.teTraag, links: v?.kaarten ?? [], losVanGesprek: true).gekeken(v?.kaarten.isEmpty == false ? ["mail_lezen"] : [])
      // "Wat staat er morgen in mijn agenda en mijn mail?": ook de agenda, eerst (8 nov: alleen de mail kwam).
      if v != nil, Koppelingen.leesDag(t), let d = await Tijdslimiet.binnen(10, { await Ingang.dagOverzichtMetKaarten(t) }) {
        antwoord.tekst = d.tekst + "\n\n" + antwoord.tekst
        antwoord.afspraken = d.kaarten
        if !d.kaarten.isEmpty { antwoord = antwoord.gekeken(["agenda"]) }
      }
      if Task.isCancelled { return }
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), antwoord] }
      bewaarNu()
    }
  }

  /// "Zet terug" in woorden: het laatste antwoord met een terugzetknop, dan die knop weg (niet twee keer terugzetten).
  private func zetTerug(_ t: String) {
    veld.tekst = ""
    let antwoord = MeloBericht(ik: false, tekst: "")
    let doel = gesprek.berichten.last(where: { !$0.ik && (((bonStand[$0.id] ?? .open) == .open && (mailActieBij[$0.id] != nil || actieTerugBij[$0.id].map { !$0.knop.isEmpty } == true)) || terugBij[$0.id] != nil) })?.id
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
    Task {
      var zin = TerugVraag.niets
      if let id = doel {
        // Jouw eigen woorden ("zet terug") tellen hier als tik, net als de knop Zet terug, en alleen voor terugzetten:
        // precies de laatste actie met een terugzetknop in dit gesprek, nooit iets nieuws (Gedeeld/Poort.swift).
        if let u = await terugZetten(id) {
          zin = u.zin
        } else if let tid = terugBij[id] {
          terugBij[id] = nil
          let u = await Meteen.draaiTerug(tid, toestemming: Poort.naTik(Meteen.terugHandeling(tid)))
          zin = u.map { $0.geweigerd ?? ($0.nietMogen > 0 ? L("Een deel kon ik niet weghalen; kijk even in Agenda.", "I couldn't remove all of it; check Calendar.", "Einen Teil konnte ich nicht entfernen; schau kurz in den Kalender.")
                                          : L("Teruggezet.", "Undone.", "Rückgängig gemacht.")) } ?? L("Dat was al teruggezet.", "That was already undone.", "Das war schon rückgängig gemacht.")
        }
      }
      if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = zin } }
      bewaarNu()
    }
  }

  /// Eén bon terugzetten, één keer: de knop op de bon, de balk onderin en "zet terug" in woorden. Nil: er is niets (meer) terug
  /// te zetten. Meteen op bezig (een tweede tik doet dan niets), en weer open als het niet lukte (audit 18 nov).
  private func terugZetten(_ id: UUID) async -> (zin: String, gelukt: Bool)? {
    guard (bonStand[id] ?? .open) == .open else { return nil }
    if let m = mailActieBij[id], !m.terugKnop.isEmpty {
      TerugBalkStand.gedeeld.weg(id)
      bonStand[id] = .bezig
      let tik = Poort.naTik(MailActies.handeling(m.actie.omgekeerd, m.doelen))
      let u = await MailActies.voerUit(m.actie.omgekeerd, m.doelen, toestemming: tik)
      let zin = MailActies.zin(u)
      withAnimation(Beweging.groei) { bonStand[id] = u.gelukt.isEmpty ? .open : .terug(zin) }
      return (zin, !u.gelukt.isEmpty)
    }
    if let a = actieTerugBij[id], !a.knop.isEmpty {
      TerugBalkStand.gedeeld.weg(id)
      bonStand[id] = .bezig
      let zin = await a.naTik()
      withAnimation(Beweging.groei) { bonStand[id] = .terug(zin) }
      return (zin, true)
    }
    return nil
  }
  /// Een tik op Zet terug (bon of balk). Lukte het niet, dan blijft de knop staan en zegt Melo het in het gesprek.
  private func tikTerug(_ id: UUID) {
    Beweging.klik()
    Task {
      guard let u = await terugZetten(id) else { return }
      if !u.gelukt { withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: false, tekst: u.zin, losVanGesprek: true)] } }
      bewaarNu()
    }
  }
  /// De balk onderin, 8 s (App/Bon.swift). Alleen na een actie die de app nakeek: alleen dan is er een bon.
  private func toonBalk(_ id: UUID, _ tekst: String, _ knop: String) {
    TerugBalkStand.gedeeld.toon(bij: id, tekst: tekst, knop: knop) { tikTerug(id) }
  }

  /// Mail ordenen na jouw ja (App/MailOrdenen.swift): de kaart om af te vinken, dan het verslag met Zet terug.
  private func mailOrdenen(_ t: String, _ o: MailActies.Opdracht) {
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true)] }
    // E3: in voorTaak, zodat de stopknop hem kan stoppen. Na stop komt de zin toch ("Gestopt na 7 van 20 …"), met Zet terug.
    // Meer dan 10 mails (E4): meteen een regel "10 van 25 klaar. Stoppen kan." die na elk stuk bijwerkt; daar komt de zin.
    let b = MeloBericht(ik: false, tekst: "", losVanGesprek: true)
    mailBezig = true
    let klus = Bezig.gedeeld.begin(Bezig.mailLezen, eerstJij: true, los: true)
    voorTaak = Task {
      let (tekst, kaart) = await MailOrdenen.doe(t, o, begint: { n in
        Bezig.gedeeld.doet(Bezig.doeHetNu)
        if n > MailActies.grens {
          Bezig.gedeeld.klaar(klus)
          var eerst = b; eerst.tekst = MailActies.bezig(0, van: n)
          withAnimation(Beweging.groei) { gesprek.berichten += [eerst] }
        }
      }, voortgang: { klaar, n in
        Task { @MainActor in
          if let i = gesprek.berichten.firstIndex(where: { $0.id == b.id }) { gesprek.berichten[i].tekst = MailActies.bezig(klaar, van: n) }
        }
      })
      mailBezig = false
      Bezig.gedeeld.klaar(klus)
      if !Task.isCancelled { voorTaak = nil }
      if let kaart { withAnimation(Beweging.groei) { mailActieBij[b.id] = kaart }; toonBalk(b.id, kaart.titel, kaart.terugKnop) }
      if let i = gesprek.berichten.firstIndex(where: { $0.id == b.id }) { gesprek.berichten[i].tekst = tekst }
      else { var klaar = b; klaar.tekst = tekst; withAnimation(Beweging.groei) { gesprek.berichten += [klaar] } }
      bewaarNu()
    }
  }

  /// Een notitie bewaren (App/Notities.swift) en de kaart eronder; zonder model.
  private func notitie(_ t: String) {
    let vorig = gesprek.berichten.last(where: { !$0.ik && !$0.tekst.isEmpty && !$0.losVanGesprek })?.tekst
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t)] }
    Task {
      guard let u = await Notities.actie(t, vorig: vorig) else { return }
      var b = MeloBericht(ik: false, tekst: u.tekst); b.notitie = u.kaart
      withAnimation(Beweging.groei) { gesprek.berichten += [b] }
    }
  }

  /// Een mail (.eml, 13 nov): gelezen als een brief (Gedeeld/MailBrief.swift), zinnen aan een AI eruit (Buitentekst). De kop
  /// met bedrag en termijn zet de app zelf boven het antwoord; daaronder "Antwoord als concept".
  private func mailBrief(_ m: EmlMail) {
    var schoon = m
    schoon.tekst = Buitentekst.zonderOpdrachten(m.tekst)
    // Van en onderwerp kiest de afzender ook: zinnen aan een AI eruit (review 13 nov).
    schoon.van = Buitentekst.zonderOpdrachten(Eml.kopVeilig(m.van)); schoon.onderwerp = Buitentekst.zonderOpdrachten(Eml.kopVeilig(m.onderwerp))
    Task {
      let b = await MailBrief.voorChat(schoon, budget: await Documenten.budget(instructies: gesprek.instructies, hulpmiddelen: gesprek.hulpmiddelen))
      let vraag = L("Mail van \(schoon.van)", "Email from \(schoon.van)", "Mail von \(schoon.van)") + (schoon.onderwerp.isEmpty ? "" : ": „\(schoon.onderwerp)”") + "\n" + MailBrief.standaardVraag
      guard let id = verder(vraag, bijlage: b.tekst, document: b.document, kop: b.kop),
            let i = gesprek.berichten.firstIndex(where: { $0.id == id }) else { return }
      gesprek.berichten[i].mailVan = m.van; gesprek.berichten[i].mailOnderwerp = m.onderwerp; gesprek.berichten[i].mailTekst = schoon.tekst
    }
  }

  /// Een WhatsApp-export (13 nov): Melo vat hem samen en zegt wat je nog moet beantwoorden; het gesprek gaat als informatie
  /// mee (Buitentekst: zinnen aan een AI eruit). Onder het antwoord "Antwoord in WhatsApp".
  private func whatsappGesprek(_ g: WhatsAppExport.Gesprek) {
    let c = WhatsAppExport.compact(g)
    let vraag = WhatsAppExport.kop(g, aantal: c.aantal) + ": " + L("vat samen en zeg wat ik nog moet beantwoorden of doen.", "summarize and tell me what I still need to answer or do.", "fass zusammen und sag, was ich noch beantworten oder tun muss.")
    guard let id = verder(vraag, bijlage: Buitentekst.zonderOpdrachten(WhatsAppExport.voorModel(g))),
          let i = gesprek.berichten.firstIndex(where: { $0.id == id }) else { return }
    gesprek.berichten[i].whatsappNaar = g.naam ?? ""
    gesprek.berichten[i].whatsappGesprek = c.tekst
  }

  /// "Lees deze brief" (13 nov, App/FotoBekijken.swift): de foto gaat als bijlage in het invoerveld en Melo leest hem zoals
  /// elke andere foto die je toevoegt (BijlageLezen.swift). Op de iPhone, zoals altijd.
  private func leesBrief(_ id: String) {
    Task {
      guard let beeld = await FotoBron.plaatje(id, zijde: 2400), let d = beeld.jpegData(compressionQuality: 0.9) else { return }
      bijlage.zet([d], document: true)
      stuur(L("Wat staat er in deze brief?", "What does this letter say?", "Was steht in diesem Brief?"))
    }
  }

  /// De knop Opnieuw onder een antwoord. Na een mislukte actie van de takenmotor (E1) gaat dezelfde vraag weer door de motor;
  /// anders het gewone Opnieuw van het gesprek (alleen onder het laatste antwoord).
  private func opnieuwKnop(_ id: UUID, laatste: Bool) -> (() -> Void)? {
    if laatste, let vraag = motorOpnieuw[id], !motorBezig, !gesprek.bezig {
      return {
        motorOpnieuw[id] = nil
        if gesprek.berichten.count >= 2, gesprek.berichten.last?.id == id { gesprek.berichten.removeLast(2) }
        stuur(vraag)
      }
    }
    return laatste && gesprek.kanOpnieuw ? { gesprek.opnieuw() } : nil
  }

  // MARK: de kaart Koppel <connector> (17 nov, mockup goedgekeurd)

  /// Je vraag en de kaart. De zin van ChatRoute.koppelZin blijft in het bericht staan voor een bewaard gesprek (daar is geen kaart).
  private func toonKoppelKaart(_ t: String, _ d: ConnectorDoel) {
    let antwoord = MeloBericht(ik: false, tekst: ChatRoute.koppelZin(d), losVanGesprek: true)
    koppelBij[antwoord.id] = KoppelKaartGegevens(doel: d, naarInstellingen: ChatRoute.geweigerd(d))
    withAnimation(Beweging.groei) {
      gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), antwoord]
    }
  }

  /// Koppel: de bestaande koppeling van die connector, alleen na deze tik. iCloud Mail, GitHub en "je mail": de lijst Connectors.
  private func koppelTik(_ id: UUID) {
    guard var k = koppelBij[id], k.stand != .bezig else { return }
    // Eerder nee gezegd tegen iOS (2 dec): Instellingen open; terug in Melo kijkt een tik of Melo er nu in mag.
    if k.naarInstellingen {
      if let u = KoppelStroom.naConnectors(k.doel, isAan: ChatRoute.echteStaat(k.doel) == .aan) { koppelKlaar(id, u) } else { ToegangInstellingen.open() }
      return
    }
    if KoppelStroom.viaConnectors(k.doel) { koppelViaConnectors = id; connectorsOpen = true; return }
    k.stand = .bezig
    koppelBij[id] = k
    let doel = k.doel
    Task { @MainActor in
      let u = await KoppelStroom.koppel(doel, verbind: { try await KoppelVerbind.echt(doel) }, isAan: { ChatRoute.echteStaat(doel) == .aan })
      koppelKlaar(id, u)
    }
  }

  /// Gelukt: één regel "… gekoppeld" en je vraag één keer. Afgebroken: de kaart zoals hij was. Mislukt: één zin erbij.
  private func koppelKlaar(_ id: UUID, _ u: KoppelStroom.Uitkomst) {
    guard var k = koppelBij[id] else { return }
    switch u {
    // Nee tegen de vraag van iOS: de kaart blijft, nu met de knop naar Instellingen.
    case .afgebroken: k.stand = .open; k.naarInstellingen = ChatRoute.geweigerd(k.doel)
    case .mislukt: k.stand = .mislukt
    case .gekoppeld(let q):
      Proef.noteer("koppel-gekoppeld")
      k.stand = .gekoppeld
      koppelBij[id] = k
      if let q { Task { @MainActor in await koppelVraag(q) } }
      return
    }
    koppelBij[id] = k
  }

  /// Niet nu: de kaart weg, de vraag vergeten. Je eigen vraag blijft staan.
  private func koppelNietNu(_ id: UUID) {
    guard let k = koppelBij[id] else { return }
    KoppelStroom.nietNu(k.doel)
    withAnimation(Beweging.snel) {
      koppelBij[id] = nil
      gesprek.berichten.removeAll { $0.id == id }
    }
  }

  /// De vraag die op koppelen wachtte, nu de connector er is. Leest de connector hem zelf: alleen het antwoord (de vraag staat
  /// er al). Anders de gewone weg (trein, notitie, pakket), met je vraag nog een keer erboven.
  private func koppelVraag(_ q: String) async {
    if case .connector(_, let lees)? = ChatRoute.connector(q),
       let v = await Tijdslimiet.binnen(15, { await Connectors.vastMetKaarten(lees) }) {
      withAnimation(Beweging.groei) { gesprek.berichten.append(MeloBericht(ik: false, tekst: v.tekst, links: v.kaarten, losVanGesprek: true)) }
      return
    }
    stuur(q)
  }

  /// De taak uit de eerste start. Plan morgen en de herinnering gaan als vraag naar Melo (Apple Intelligence of de vaste
  /// regels, nooit wachten op Gemma); de brief opent de scanner met de vraag al in het veld; nil = zelf iets vragen.
  private func beginEersteTaak(_ taak: EersteTaak?) {
    switch taak {
    case .planMorgen?: stuur(L("Plan morgen", "Plan tomorrow", "Plane morgen"))
    case .herinnering?:
      // Geen vraag namens jou (17 nov: dat werd een kaart "Ergens aan"): Melo vraagt waaraan, met twee voorbeelden.
      herinner = HerinnerConcept(); herinnerWacht = .titel
      withAnimation(Beweging.groei) {
        gesprek.berichten.append(Self.melo(L("Waaraan zal ik je herinneren?", "What should I remind you about?", "Woran soll ich dich erinnern?"), keuzes: [
          MeloKeuze(label: L("Vuilnis · 20:00", "Bins · 8 pm", "Müll · 20:00"), tekst: L("Vuilnis buiten zetten, vanavond 20:00", "Put the bins out, tonight 8pm", "Müll rausstellen, heute Abend 20:00")),
          MeloKeuze(label: L("Water · over een uur", "Water · in an hour", "Wasser · in einer Stunde"), tekst: L("Water drinken, over een uur", "Drink water, in an hour", "Wasser trinken, in einer Stunde")),
        ]))
      }
      Task { try? await Task.sleep(for: .milliseconds(450)); focus = true }
    case .leesBrief?:
      veld.tekst = L("Wat moet ik met deze brief, en vóór wanneer?", "What do I need to do with this letter, and by when?", "Was muss ich mit diesem Brief tun, und bis wann?")
      bijlage.scan = true
    case nil:
      // Eerst de cover weg laten glijden, dan pas het toetsenbord.
      Task { try? await Task.sleep(for: .milliseconds(450)); focus = kanStraks }
    }
  }

  /// De startpoort (17 nov, Gedeeld/Startpoort.swift): de beurt draagt mee wat je typte en wat je plakte. Alles wat deze beurt
  /// start (ook in een Task) ziet dat via Startpoort.beurt; de poort laat plannen zonder tik alleen toe op jouw eigen woorden.
  private func vraagMappen(_ paden: [String]) async -> MijnMappenChat.Keuze {
    mappenWacht?.resume(returning: .nee)
    withAnimation(Beweging.groei) { mappenVraag = paden }
    let k = await withCheckedContinuation { (c: CheckedContinuation<MijnMappenChat.Keuze, Never>) in mappenWacht = c }
    withAnimation(Beweging.groei) { mappenVraag = nil }
    return k
  }
  private func beantwoordMappen(_ k: MijnMappenChat.Keuze) { let c = mappenWacht; mappenWacht = nil; c?.resume(returning: k) }

  private func stuur(_ ruw: String, herkomst: Veldinvoer? = nil) {
    // "… oh nee, zet in mijn agenda …": wat na de verbetering komt (Zelfcorrectie, 23 nov).
    let tekst = Zelfcorrectie.laatste(ruw)
    // Lange tekst waarvan de zorgcheck nog niet klaar is (2 dec, plakken soepel): je bericht staat meteen in beeld met de orb,
    // de check loopt buiten de hoofddraad (Snelvangnet.vooraf), daarna gaat het gewoon verder. Versturen hapert nooit.
    let vormen = Invoerrust.isLang(ruw) ? Array(Set([ruw, tekst, Self.zonderDubbel(tekst.trimmingCharacters(in: .whitespacesAndNewlines))])) : []
    if herkomst == nil, wachtVraag == nil, vormen.contains(where: { Snelvangnet.bekend(MeloRegels.crisis, $0) == nil }) {
      let h = veld.herkomst
      withAnimation(Beweging.groei) { wachtVraag = ruw }; veld.tekst = ""
      voorTaak = Task {
        for v in vormen { _ = await Snelvangnet.vooraf(MeloRegels.crisis, v) }
        if Task.isCancelled { return }
        voorTaak = nil; wachtVraag = nil
        stuur(ruw, herkomst: h)
      }
      return
    }
    if Startpoort.beurt != nil { stuurBeurt(tekst); return }
    let veldHerkomst = herkomst ?? veld.herkomst
    // Patronen (18 nov, Gedeeld/Patronen.swift): alleen je eigen woorden, nooit geplakte tekst; alleen de soort en het tijdstip.
    if veldHerkomst.geplakt.allSatisfy(\.isEmpty), !gesprek.besmet {
      Patronen.gedeeld.zag(tekst)
      // Automatiseren en Je nieuws (29 nov): ook alleen je eigen woorden, alleen welke klus en de woorden van een nieuwsvraag.
      if Automatiseren.gedeeld.uitvoerder == nil { Automatiseren.gedeeld.uitvoerder = KlusAanzetter() }
      Automatiseren.gedeeld.zag(tekst)
#if MELO_ZOEKEN
      OchtendNieuws.gedeeld.leer(uit: tekst)
#endif
    }
    // Wat geplakt, gedeeld of uit een link kwam (Veldinvoer, 28 nov), en in een besmet gesprek altijd tekst van buiten erbij.
    var invoer = veldHerkomst.invoer(tekst)
    if gesprek.besmet { invoer.stukken.append(.init(bron: .mail, tekst: Besmetting.merk)) }
    veld.herkomst.leeg()
    Startpoort.$beurt.withValue(invoer) { stuurBeurt(tekst) }
  }

  private func stuurBeurt(_ tekst: String) {
    // Herinneringen eerst (17 nov): een antwoord op "Waaraan?" of "Wanneer?", een aanpassing van de open kaart, of iets met
    // een herinnering die er al staat. Vaste regels, geen model, dus ook zonder Apple Intelligence.
    if !bijlage.heeftIets, !gesprek.bezig, !motorBezig, wachtVraag == nil, herinnerRoute(tekst.trimmingCharacters(in: .whitespacesAndNewlines)) { return }
    // Een kort antwoord op een vraag van de app (13 nov: "wat is het weer vandaag?" → "… of noem de plaats" → "in
    // amsterdam" gaf "Ik weet niet wat je precies bedoelt"): weer de hele vraag ("wat is het weer vandaag in amsterdam?"), en
    // die gaat de gewone route, dus het weer wordt echt opgehaald (Gedeeld/OpenVraag.swift). Een reis vult Reizen.aanvulling zelf aan.
    let eerdere = gesprek.berichten
    if !bijlage.heeftIets, eerdere.count >= 2, eerdere[eerdere.count - 2].ik, !eerdere[eerdere.count - 1].ik, let vorige = vorigeVraagOp,
       reisVraag?.0 != eerdere.last?.id,
       let samen = OpenVraag.samenvoegen(open: OpenVraag.uit(vraag: eerdere[eerdere.count - 2].tekst, antwoord: eerdere[eerdere.count - 1].tekst, op: vorige), antwoord: tekst) {
      // Eén keer samenvoegen: anders voegde de nieuwe, nog korte vraag zichzelf opnieuw samen ("Weer morgen Weer morgen in
      // Amsterdam?", review 15 nov).
      vorigeVraagOp = nil
      Proef.noteer("openvraag"); stuur(samen); return
    }
    // Antwoorden in de taal van de vraag, ook in de taken die hier beginnen (MeloTaal.vraag); de knoppen blijven zoals ze zijn.
    // De taal van jouw eigen woorden, niet van wat je citeert ("Vat samen: \"Ignore all…\"" gaf een Engels antwoord, review 5 nov).
    // Met een citaat telt alleen wat je zelf typte; is dat te kort om te herkennen, dan de taal van je toestel.
    let delen = Herkomst.splits(tekst)
    let taalVan = delen.geciteerd.isEmpty ? tekst : delen.eigen
    if MeloTaal.vraag == nil, let taal = MeloTaal.van(taalVan), taal != MeloTaal.toestel { MeloTaal.$vraag.withValue(taal) { stuur(tekst) }; return }
    let t = Self.zonderDubbel(tekst.trimmingCharacters(in: .whitespacesAndNewlines))
    // Ook niet terwijl de vorige vraag nog langs de koppelingen gaat (wachtVraag): dan liepen twee vragen door elkaar en kreeg
    // de tweede het antwoord of de achtergrond van de eerste (ronde 1, 8 nov).
    guard kanStraks, !gesprek.bezig, !bijlage.leest, !wachtOpModel, !motorBezig, wachtVraag == nil else { return }
    vorigeVraagOp = Date()
    // Beroerte of pijn op de borst (17 nov, build 54: Melo zei "bel de huisarts"): meteen "Bel nu 112", in code, vóór elk
    // model en elke andere route, ook als het model nog laadt (MeloRegels.is112).
    if MeloRegels.is112(t) {
      Proef.noteer("112")
      veld.tekst = ""
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: MeloRegels.bel112)] }
      bewaarNu()
      return
    }
    // "Wat kan je allemaal?" en een groet (29 nov: "dit duurde letterlijk 10 seconde"): meteen, zonder model.
    if !bijlage.heeftIets, let soort = SnelAntwoord.herken(t) {
      Proef.noteer("snel")
      veld.tekst = ""
      let a = SnelAntwoord.antwoord(soort, gekoppeld: ConnectorDienst.allCases.filter(\.aan).map(\.rawValue), naam: UserDefaults.standard.string(forKey: "melo.jouwNaam") ?? "")
      let tik = soort == .watKan ? "\n\n" + L("Probeer:", "Try:") + "\n" + a.tik.map { "- " + $0 }.joined(separator: "\n") : ""
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: a.tekst + tik)] }
      bewaarNu()
      return
    }
    // Jouw regels (15 nov, Gedeeld/JouwRegels.swift): "Mail nooit naar Sanne", "Plan niets na 22:00". De code herkent het in
    // jouw eigen vraag (nooit in mailtekst of in wat het model zei), bewaart het apart van Over jou en antwoordt zelf: geen
    // model, geen Over jou, geen mail of takenmotor. Over jou leert er dus ook geen feit uit.
    // De keurder (28 nov, Gedeeld/Keurder.swift) onthoudt jouw eigen woorden: alleen een ontvanger, code of rekeningnummer dat
    // jij zelf noemde, mag mee naar buiten. Wat je plakte of deelde telt niet.
    Keurder.eigen(Startpoort.beurt?.eigen ?? t)
    if !bijlage.heeftIets, Startpoort.beurt?.heeftBuiten != true, let z = JouwRegels.gedeeld.verwerk(t) {
      Proef.noteer("regel")
      veld.tekst = ""
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: z)] }
      bewaarNu()
      return
    }
    // Schrijfregels uit je eigen zin (29 nov, Laya-idee, Gedeeld/Voorkeuren.swift): "Noem me vanaf nu Luc", "Begin altijd met
    // Beste". Alleen jouw eigen getypte zin, nooit tekst van buiten of een bijlage; een regel die losser maakt (betalen,
    // versturen zonder vragen) herkent Correcties niet. Pas na Ja op de kaart is het een regel, met Zet terug.
    if !bijlage.heeftIets, Startpoort.beurt?.heeftBuiten != true, let v = Correcties.uitZin(Startpoort.beurt?.eigen ?? t, eigen: true),
       !Correcties.alBekend(v, bestaande: Voorkeuren.gedeeld.actief) {
      veld.tekst = ""
      let m = MeloBericht(ik: false, tekst: v.vraag + "\n" + v.soort.zin)
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), m] }
      voorkeurBij[m.id] = v
      bewaarNu()
      return
    }
    // Afrekenen (kaart-betalen-ios, 28 nov, Gedeeld/Kaartbetalen.swift): alleen met je kaart in Melo, en alleen op jouw
    // eigen getypte woorden ("reken af op bol.com"), nooit op tekst van buiten (C). Opent de kassa in Melo; betalen pas daar.
    if !bijlage.heeftIets, Betaalkaart.label() != nil, Startpoort.beurt?.heeftBuiten != true, Startpoort.zonderTikToegestaan(), let u = Kassa.vraag(t) {
      veld.tekst = ""
      let z = L("Ik open \(u.host() ?? "de winkel") in Melo. Zet je mandje klaar en ga naar de kassa; daar tik je op Betaal met Melo. Op Betaal druk jij.",
                "I'm opening \(u.host() ?? "the shop") in Melo. Fill your basket and go to checkout; tap Pay with Melo there. You press Pay.",
                "Ich öffne \(u.host() ?? "den Shop") in Melo. Füll den Warenkorb und geh zur Kasse; dort tippst du auf Mit Melo bezahlen.")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: z)] }
      bewaarNu()
      kassa = KassaOpen(url: u)
      return
    }
    // Webklusjes (28 nov, stap 11-ios, App/Webklusjes.swift): alleen met Melo doet › Winkelen in de browser aan, en alleen op
    // jouw eigen woorden (nooit op geplakte tekst, een mail of een pagina). De browser staat dan in beeld (WebLiveBlad).
    if !bijlage.heeftIets, Webklusjes.aan, Startpoort.beurt?.heeftBuiten != true, !MeloRegels.zorgNodig(t), let o = Webopdracht.herken(t) {
      veld.tekst = ""
      let antwoord = MeloBericht(ik: false, tekst: L("Even kijken in de browser…", "Looking in the browser…", "Ich schaue im Browser…"))
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      let id = antwoord.id
      Task { @MainActor in
        let z = await Webklusjes.gedeeld.doe(o, vraag: t)
        if let i = gesprek.berichten.firstIndex(where: { $0.id == id }) { gesprek.berichten[i].tekst = z }
        bewaarNu()
      }
      return
    }
    MeloTips.naVraag()   // welkom- en vraagtip weg; tips na 3 en 5 vragen (App/Tips.swift)
    if gesprekVan == nil { gesprekVan = Date() }
    onthoudAllergie(t)
    if !kan {
      // Het kleine model laadt nog (een paar seconden na het openen): de vraag blijft staan en gaat zodra het er is.
      // Losgelaten bij weinig geheugen: dan nu weer laden; eerst wachtte de vraag hier tot je de app opnieuw opende.
      if opKlein { klein.start() }
      wachtOpModel = true
      if !bijlage.heeftIets { withAnimation(Beweging.groei) { wachtVraag = t }; veld.tekst = "" }
      voorTaak = Task {
        // Hooguit 90 s: bleef het laden hangen, dan je vraag terug in de balk in plaats van eindeloos de puntjes (13 nov).
        let eind = Date().addingTimeInterval(90)
        while klein.staat == .laden, Date() < eind, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
        if Task.isCancelled { return }
        voorTaak = nil
        wachtOpModel = false
        wachtVraag = nil
        if kan { stuur(tekst) } else if veld.tekst.isEmpty, !bijlage.heeftIets { veld.tekst = t }   // laden mislukt: je vraag terug in de balk
      }
      return
    }
    // Met een afbeelding of document: eerst lezen (op de iPhone), dan de vraag met wat erin staat (BijlageLezen.swift).
    // Zonder vraag: "Wat staat hierop?" of "Wat staat er in dit document?"
    if bijlage.heeftIets {
      veld.tekst = ""
      bijlage.leest = true
      Task {
        // Op het kleine model: dat eerst los, anders sluit iOS de app tijdens het lezen (KleinModel.losVoorLezen).
        KleinModel.meet("foto versturen")
        // Het gesprek laat zijn sessie meteen los: anders hield die het oude model vast, en stond het na het opnieuw laden er
        // even twee keer in (148 MB vrij, signal 9, proef 29 okt).
        if opKlein { gesprek.herzie(instructies: gesprek.instructies, hulpmiddelen: gesprek.hulpmiddelen) }
        let los = opKlein ? await klein.losVoorLezen() : false
        let g = await bijlage.lees(vraag: t) { await Documenten.budget(instructies: gesprek.instructies, hulpmiddelen: gesprek.hulpmiddelen) }
        KleinModel.meet("foto gelezen")
        if los { await klein.terugNaLezen() }
        withAnimation(Beweging.snel) { bijlage.weg() }
        // Een opname die niet uit te schrijven was: dat zegt Melo zelf, zonder het model (Gedeeld/Opname.swift).
        if let f = g.fout {
          withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t.isEmpty ? Opname.standaardVraag : t), MeloBericht(ik: false, tekst: f)] }
          return
        }
        // "Wat zal ik hierop reageren?": wat jij terug kunt sturen, met de weg van Deel met Melo (Antwoord.swift), geen
        // samenvatting of vertaling (27 okt). Woorden over niet meer willen leven gaan altijd naar het gesprek (113).
        // Niet bij oplichting (13 nov): dan eerst de waarschuwing, geen antwoorden om naar de oplichter te sturen.
        if ai == .klaar, Antwoord.isAntwoordVraag(t), !g.oplichting, !g.gelezen.isEmpty, !g.zorg, !MeloRegels.zorgNodig(g.gelezen) {
          let antwoord = MeloBericht(ik: false, tekst: "")
          withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, beeld: g.beeld), antwoord] }
          let opties = (try? await Antwoord.opties(g.gelezen)) ?? []
          if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) {
            gesprek.berichten[i].tekst = opties.isEmpty ? L("Ik kon geen antwoorden op dit bericht bedenken: de AI gaf er geen. Probeer het nog eens, of zeg in je eigen woorden wat je ongeveer wilt terugsturen.", "I couldn't come up with replies to this message: the AI gave none. Try again, or tell me in your own words roughly what you want to send back.", "Mir sind keine Antworten auf diese Nachricht eingefallen: Die KI hat keine geliefert. Versuch es noch einmal, oder sag mir mit eigenen Worten, was du ungefähr antworten willst.")
                                                        : Antwoord.inChat(opties, taal: MeloTaal.nu.rawValue)
          }
          return
        }
        // "Maak een oefentoets van mijn aantekeningen" met een foto of document erbij: de toets uit wat erin staat.
        if let v = Interactief.vraag(t), !g.gelezen.isEmpty, !g.zorg, !MeloRegels.zorgNodig(g.gelezen) {
          maakInteractief(t, soort: v.soort, aantal: v.aantal, bron: g.gelezen, beeld: g.beeld)
          return
        }
        let id = verder(g.vraag, bijlage: g.tekst, beeld: g.beeld, ingevuld: g.ingevuld, zorg: g.zorg, document: g.document, kop: g.kop, oplichting: g.oplichting)
        if let o = g.uitgeschreven, let i = gesprek.berichten.firstIndex(where: { $0.id == id }) { gesprek.berichten[i].uitgeschreven = o.metTijden }
      }
      return
    }
    guard !t.isEmpty else { return }
    // "Zet terug" getypt of gezegd (basis-run 15 nov: werd een muziekvraag): de laatste actie in dit gesprek met een
    // terugzetknop (mail ordenen, agenda/taken/bestanden, of wat Melo meteen in Agenda zette), via dezelfde code als de knop.
    // Eén weg voor alle vormen (TerugVraag, met Ongedaan): nooit Muziek, nooit het model.
    // Een vraag over je eigen mail (15 nov, TestFlight): vóór de takenmotor en alle andere wegen, en nooit naar het model of
    // internet. "Wat is er belangrijk in mijn mail van vorige week?" ging eerst langs de takenmotor en toen naar het model, dat
    // "mail van vorige week" op Wikipedia zocht. Ook een kort vervolg erop ("Heb ik iets gemist?"), dat bleef hangen.
    // Een pdf of oefentoets van je mail blijft bij Bestanden en Interactief.
    let vorigeIk: String? = {
      let b = gesprek.berichten
      return b.count >= 2 && !b[b.count - 1].ik && b[b.count - 2].ik ? b[b.count - 2].tekst : nil
    }()
    // "Mijn abonnementen" of "zeg Videoland op" (18 nov, App/Abonnementen.swift): de lijst Abonnementen, nooit het model.
    if let naam = abonnementen.vraag(t) { veld.tekst = ""; abonnementen.focus = naam.isEmpty ? nil : naam; abonnementen.toon = true; return }
    // De beslissing staat in Gedeeld/ChatRoute.swift (16 nov): dezelfde volgorde, zodat de toets de echte weg toetst.
    switch ChatRoute.vroeg(t, vorige: vorigeIk, bestandOfToets: Bestanden.vraag(t) != nil || Interactief.vraag(t) != nil) {
    case .terug?:
      Proef.noteer("terug"); zetTerug(t); return
    case .mail(let k)?:
      veld.tekst = ""
      switch k {
      case .ordenen:
        if let o = MailActies.herken(t) { Proef.noteer("mail-ordenen"); mailOrdenen(t, o); return }
      case .lezen(let vraag):
        Proef.noteer("mail-lezen"); mailLezen(t, vraag: vraag); return
      case .nietVerbonden(let zin):
        Proef.noteer("mail-niet-verbonden")
        // Buiten de geschiedenis van het model, zoals bij Koppelingen.nietVerbonden.
        withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), MeloBericht(ik: false, tekst: zin, losVanGesprek: true)] }
        return
      }
    case .koppelEerst(let d, let q)?:
      // Nog geen mailbox (17 nov): de vraag wacht tot je koppelt; koppelen pas na jouw tik (Connectors).
      veld.tekst = ""
      Proef.noteer("koppel-eerst")
      KoppelWacht.zet(d, q)
      toonKoppelKaart(t, d)
      return
    case nil: break
    }
    // Een tafel bij een gekoppelde aanbieder (17 nov, App/TafelRoute.swift): voorstel, kaart, akkoord, bevestiging met referentie.
    if !MeloRegels.zorgNodig(t), let tafel = TafelRoute.vraag(voor: t) {
      Proef.noteer("tafel")
      veld.tekst = ""
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      Task {
        let z = await TafelRoute.antwoord(tafel) ?? Reizen.herken(tafel).map(Reizen.zin) ?? MeloRegels.vastZin
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i].tekst = z }
      }
      return
    }
#if canImport(MLXLLM)
    // De takenmotor (12 nov, proef, standaard uit; Gedeeld/Taakmotor.swift en App/TaakWereld.swift): een opdracht uit de lijst
    // maakt Melo af, elke actie pas na Doe het. Geen taak: de gewone route hieronder, met de vrije tool-aanroep als vangnet.
    // Alleen getypte vragen zonder bijlage, en nooit bij woorden over niet meer willen leven.
    // Notities (13 nov) hebben hun eigen weg hieronder, met Ongedaan maken: niet de takenmotor.
    // Wat de app zelf kan (ordenen met Zet terug, trein, Dropbox, een dag uit je agenda, "bedankt") gaat vóór de motor, zonder
    // eerst op Gemma te wachten (MotorVoorrang, basis-toets 15 nov).
    if TaakmotorIPhone.aan, !motorOverslaan, opKlein, !MeloRegels.zorgNodig(t), NotitieOpdracht.verzoek(t) == nil, TafelRoute.vraag(voor: t) == nil, Reizen.herken(t)?.soort != .tafel,
       MotorVoorrang.zelf(t, vorigAntwoord: gesprek.berichten.last(where: { !$0.ik && !$0.tekst.isEmpty })?.tekst) == nil, let model = TaakmotorIPhone.gekozenModel() {
      Proef.noteer("takenmotor")
      veld.tekst = ""
      motorBezig = true
      let klus = Bezig.gedeeld.begin(nil, eerstJij: true)
      let vraag = MeloBericht(ik: true, tekst: t), antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [vraag, antwoord] }
      let schema = TaakmotorIPhone.schemaModel()
      // Wat je typte en wat je plakte (de motor kiest alleen op jouw eigen woorden).
      let invoer = Startpoort.beurt ?? .getypt(t)
      voorTaak = Task {
        let begin = Date()
        let echt = TaakmotorIPhone.nep ? nil : TaakWereld()
        let wereld: any Wereld = echt ?? TaakNepWereld()
        // Hooguit 75 s in totaal (15 nov): elke modelstap had een grens, maar het sorteren, Agenda lezen en twee keer kiezen
        // samen niet, en zolang stond er "Melo denkt na…" zonder waakhond. Te laat: de eerlijke zin, niet nog eens de gewone
        // route (die zou op hetzelfde bezette model wachten).
        let motor = Taakmotor(wereld: wereld, model: model, rangschik: TaakmotorIPhone.rangschik)
        motor.schemaModel = schema
        // Met Melo Cloud gaat elke stap naar de kluis (KluisLijnTinfoil.wacht): dan ruimer dan op het toestel.
        let uit = await Tijdslimiet.binnen(AltijdKluis.aan ? 180 : 75, { await motor.doe(invoer) })
        // Jij stopte (stopVoorwerk): niets meer doen, ook niet de gewone route.
        if Task.isCancelled { return }
        voorTaak = nil
        motorBezig = false
        Bezig.gedeeld.klaar(klus)
        guard let u = uit else {
          Proef.noteer("takenmotor-te-traag")
          if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i].tekst = MeloRegels.vastZin }
          return
        }
        TaakLog.schrijf(vraag: t, bijlage: false, uitkomst: u, seconden: Date().timeIntervalSince(begin))
        if u.vangnet {
          gesprek.berichten.removeAll { $0.id == vraag.id || $0.id == antwoord.id }
          motorOverslaan = true
          stuur(t)
          motorOverslaan = false
          return
        }
        guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
        gesprek.berichten[i].tekst = TaakmotorIPhone.zin(u)
        // E1: lukte de actie niet, dan Opnieuw onder de zin; die stuurt dezelfde vraag weer door de takenmotor (niet naar het model).
        if u.opnieuw { motorOpnieuw[antwoord.id] = t }
        // Wat in Agenda of Herinneringen kwam: de kaart met Terugdraaien, zoals bij Meteen.
        if let echt, !echt.gezet.isEmpty {
          klaarBij[antwoord.id] = echt.gezet.map { Vorm($0) }
          klaarOp[antwoord.id] = Date()
          if !echt.terug.leeg, let tid = Meteen.bewaar(echt.terug) { terugBij[antwoord.id] = tid }
        }
      }
      return
    }
#endif
    // Een wekker (Wekker.swift, 31 okt): AlarmKit, zonder model; de typkaart staat dan uit (geen herinnering "mijn wekker").
    if !MeloRegels.zorgNodig(t), Wekker.gaatOver(t) {
      Proef.noteer("wekker")
      veld.tekst = ""
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      Task {
        let zin = await Wekker.doe(t, vragen: true) ?? MeloRegels.mislukt
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = zin } }
      }
      return
    }
    // Een zekere kaart: ↩ zet hem erin (Vorm.swift). "Vraag Melo" op de kaart stuurt de tekst gewoon naar Melo.
    // Niet als de app het zelf doet (MotorVoorrang: ordenen, mail, trein, …): "zet al mijn taken van vandaag op morgen" werd
    // een afspraak "Al mijn taken" (basis-toets 15 nov).
    let getypt = vormStand.vorm != nil
    // Met tekst van buiten in de beurt (geplakt, 21 nov, Startpoort) zet ↩ niets meteen: dan de plankaart hieronder, met Zet erin.
    let buiten = Startpoort.beurt?.heeftBuiten == true
    if !buiten, let v = vormStand.vorm, v.zeker, !vormStand.naarMelo, MotorVoorrang.zelf(t) == nil { Proef.noteer("typkaart"); voegVormToe(v, t); return }
    vormStand.naarMelo = false
    veld.tekst = ""
    // Een herinnering of afspraak die niet via de typkaart binnenkwam (dicteren, Siri, een toets): dezelfde herkenning, als kaart
    // met Zet erin of Niet doen, zonder model (basis-run 15 nov: het model van Apple deed er 5–11 s over en verstond "herinnr me
    // morgen 9u tandarts" niet). Getypt en dan "Vraag Melo" op de kaart: dan blijft het voor Melo.
    if !getypt || (buiten && Startpoort.beurt.map(Startpoort.magStarten) == true), !MeloRegels.zorgNodig(t), MotorVoorrang.zelf(t) == nil, let v = Vormen.herken(t), v.zeker, v.herhaling == nil,
       v.soort == .herinnering || v.soort == .afspraak {
      Proef.noteer("plankaart")
      var p = PlanPunt(herinnering: v.soort == .herinnering, titel: v.opslagTitel, begin: v.begin ?? v.dag ?? Date(),
                       minuten: v.minuten, plek: v.plek, metTijd: v.begin != nil)
      p.vooraf = v.vooraf
      p.agenda = v.soort == .afspraak ? (v.agenda ?? AgendaKiezer.voor(titel: v.opslagTitel, plek: v.plek)) : nil
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      planner.nieuweVraag(t)
      Task {
        var zin = Planner.zin(.afgewezen)
        if let ja = await planner.vraag([p]) {
          do { _ = try await planner.zetErin(ja); zin = Planner.zin(.gezet(ja)) } catch { zin = Planner.zin(.geenToegang) }
        }
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i].tekst = zin }
      }
      return
    }
    // Een weekdag die niet bij de datum past ("vrijdag 12 november 2026") of een datum die niet bestaat ("31 februari"): Melo
    // vraagt welke dag, zonder het model; dat zette 3 van 3 keer toch een kaart (dagtoets 29 okt, Mac en iPhone).
    if !MeloRegels.zorgNodig(t), let v = Vormen.weekdagVraag(t) {
      Proef.noteer("weekdag")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: v)] }
      return
    }
    // Een oefentoets of flitskaarten (Interactief.swift, 5 nov: "hoe claude artefacten maakt moet voor melo er ook
    // in", "dus ook oefentoetsen in html"): over een onderwerp, of over het vorige antwoord ("overhoor me hierover").
    if !MeloRegels.zorgNodig(t), let v = Interactief.vraag(t) {
      Proef.noteer("interactief")
      var bron: String?
      if v.vanVorige {
        bron = gesprek.berichten.last(where: { !$0.ik && !$0.tekst.isEmpty && Interactief.uitBericht($0.tekst) == nil }).map(\.tekst)
        if bron == nil {
          withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: InteractiefMaken.nogNiets)] }
          return
        }
      }
      maakInteractief(t, soort: v.soort, aantal: v.aantal, bron: bron)
      return
    }
    // Een plaatje (Plaatjes.swift, 6 nov): Image Playground op het toestel, zonder het model. "Nog een" of "maak het als schets"
    // na een plaatje maakt hetzelfde opnieuw.
    let vorigPlaatje: PlaatjeVraag? = gesprek.berichten.last.flatMap { b in
      switch plaatjeBij[b.id] { case .klaar(let g): g.vraag; case .mislukt(let v), .bezig(let v): v; case nil: nil }
    }
    if !MeloRegels.zorgNodig(t), let v = PlaatjeVraag.herken(t) ?? vorigPlaatje.flatMap({ PlaatjeVraag.vervolg(t, op: $0) }) {
      Proef.noteer("plaatje")
      maakPlaatje(v, vraag: t)
      return
    }
    // Een bestand (Bestanden.swift, 31 okt): "maak er een pdf van" maakt meteen een pdf van het vorige antwoord, zonder het
    // model. "Maak een presentatie over …" of "schrijf een brief als pdf": eerst het antwoord, dan het bestand eronder.
    if !MeloRegels.zorgNodig(t), let v = Bestanden.vraag(t) {
      Proef.noteer("bestand")
      // Het vorige echte antwoord: niet "Hier is je pdf." van een bestand ervoor.
      let vorige = gesprek.berichten.lastIndex(where: { b in !b.ik && !b.tekst.isEmpty && bestandBij[b.id].map { Bestanden.zin($0) != b.tekst } ?? true })
      if v.vanVorige {
        let antwoord: MeloBericht
        var gemaakt: Bestanden.Gemaakt?
        if let i = vorige, Bestanden.bruikbaar(gesprek.berichten[i].tekst) {
          let vraag = gesprek.berichten[..<i].last(where: \.ik)?.tekst ?? ""
          gemaakt = try? Bestanden.maak(v.soort, tekst: gesprek.berichten[i].tekst, vraag: vraag)
          antwoord = MeloBericht(ik: false, tekst: gemaakt.map(Bestanden.zin) ?? Bestanden.mislukt)
        } else { antwoord = MeloBericht(ik: false, tekst: Bestanden.nogNiets) }
        withAnimation(Beweging.groei) {
          gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord]
          if let gemaakt { bestandBij[antwoord.id] = gemaakt; MeloMapBewaar.bestand(gemaakt.url) }
        }
        return
      }
      // Het bestand hoort bij dít antwoord, niet bij wat er daarna als laatste staat (ronde 1, 8 nov).
      let antwoordID = verder(t)
      Task {
        while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
        // Een tegenvraag ("Waarover?") of een vaste zin omdat het niet lukte wordt geen bestand.
        guard let b = gesprek.berichten.first(where: { $0.id == antwoordID }), !b.ik, Bestanden.bruikbaar(b.tekst), let f = try? Bestanden.maak(v.soort, tekst: b.tekst, vraag: t) else { return }
        withAnimation(Beweging.groei) { bestandBij[b.id] = f }
        MeloMapBewaar.bestand(f.url)   // ook in de Melo-map (Bestanden › Op mijn iPhone › Melo)
      }
      return
    }
    // Over jou zelf (8 nov): "Wat is mijn lievelingsfruit?" uit je eigen woorden, en "Vergeet mijn lievelingsfruit" wist het
    // (met Face ID, zoals vegen in Over jou). Eerder gaf het model "Daar kan ik nu niet goed op antwoorden" en deed vergeten niets.
    if !MeloRegels.zorgNodig(t), !zonderOverJou, Geheugen.gedeeld.herlaadAlsNodig(),
       let a = OverJouVragen.antwoord(t, feiten: Geheugen.gedeeld.profiel.feiten.map(\.tekst)) {
      Proef.noteer("overjou")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), MeloBericht(ik: false, tekst: a, losVanGesprek: true)] }
      return
    }
    if !MeloRegels.zorgNodig(t), let wat = OverJouVragen.teVergeten(t) {
      Proef.noteer("overjou-vergeten")
      Geheugen.gedeeld.herlaadAlsNodig()
      let doel = Geheugen.gedeeld.profiel.feiten.filter { !OverJouVragen.feiten(over: wat, in: [$0.tekst]).isEmpty }
      let antwoord = MeloBericht(ik: false, tekst: "", losVanGesprek: true)
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), antwoord] }
      Task {
        let gewist = !doel.isEmpty ? await Geheugen.gedeeld.vergeet(ids: doel.map(\.id)) : false
        // Vergeten is ook uit dit gesprek: een verse sessie, zodat het model het niet uit eerdere beurten nog weet (8 nov).
        if gewist { gesprek.herzie(instructies: gesprek.instructies, hulpmiddelen: gesprek.hulpmiddelen) }
        let zin = doel.isEmpty ? OverJouVragen.nietsGevonden(wat) : gewist ? OverJouVragen.vergeten(doel.map(\.tekst)) : OverJouVragen.nietGewist
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = zin } }
      }
      return
    }
    // NS eerst (ronde 1, 8 nov): "Hoe laat gaat de trein van Utrecht naar Amsterdam?", het voorbeeld van de NS-koppeling zelf,
    // werd een klokvraag ("In Amsterdam is het dan 13:04") en daarna een openingstijdenvraag ("Abcoude, tijden niet gevonden"),
    // en kwam nooit bij NS. Een reis die Reizen herkent ("plan een weekend Parijs met de trein") blijft bij Reizen.
    if !MeloRegels.zorgNodig(t) {
      if let laatste = gesprek.berichten.last, !laatste.ik, !laatste.ritten.isEmpty, let r = NS.kies(t, uit: laatste.ritten) { Proef.noteer("ns-kies"); kiesTrein(t, r); return }
      if ConnectorDienst.ns.aan, Reizen.herken(t) == nil, case .reis(let a, let b, let u, let m, let morgen, let dagen)? = NS.herken(t) {
        Proef.noteer("ns")
        treinen(t, van: a, naar: b, om: NS.moment(uur: u, minuut: m, morgen: morgen, nu: Date(), dagen: dagen)); return
      }
      // Vluchten (8 nov, VLUCHTEN.md): "volg KL1234", "is mijn vlucht op tijd": een kaart met Volg (App/VluchtKaart.swift).
      if let v = Vlucht.vraag(t) { Proef.noteer("vlucht"); vlucht(t, v); return }
    }
    // Wat de app zelf zeker weet, voor elk model (AppAntwoord.swift): verdelen, procenten, aflossen, tijdzones, datums en een
    // eerlijk antwoord op "stuur een betaalverzoek" (review 30 okt: Apple zei "Ik heb een betaalverzoek … gestuurd").
    // De vorige vraag, als het antwoord erop het laatste bericht is ("En in New York?" na een tijdzone).
    let b = gesprek.berichten, vorige = b.count >= 2 && !b[b.count - 1].ik && b[b.count - 2].ik ? b[b.count - 2].tekst : nil
    let eerder = b.filter(\.ik).suffix(4).reversed().map(\.tekst)
    if !MeloRegels.zorgNodig(t), let a = AppAntwoord.zelf(t, taal: Beeld.taal(van: t), vorige: vorige, eerder: eerder) {
      Proef.noteer("appantwoord")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: a)] }
      return
    }
#if MELO_GEZONDHEID
    // "Hoe sliep ik en hoeveel heb ik bewogen?": de app leest Gezondheid en schrijft het antwoord zelf, met de getallen
    // (App/GezondheidAntwoord.swift). Het model gaf "You slept and moved." zonder één getal (testerfeedback 17 nov).
    if !MeloRegels.zorgNodig(t), Gezondheid.kan, KoppelSchakel.aan("gezondheid"), let w = GezondheidVraag.herken(t) {
      Proef.noteer("gezondheid")
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      Task {
        let uit = await Gezondheid.antwoord(w)
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i].tekst = uit }
      }
      return
    }
#endif
    // "Plan mijn week" / "wat staat er deze week": de app leest de week zelf (Plannen.weekTekst), het model niet.
    if !MeloRegels.zorgNodig(t), t.count < 90, Plannen.weekKnop(t) || t.range(of: #"^(?:plan mijn week|wat staat er deze week|wat heb ik deze week|what[’']?s (?:in my calendar|on) this week|plan my week|was steht diese woche)"#, options: [.regularExpression, .caseInsensitive]) != nil {
      Proef.noteer("week")
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      Task {
        let week = try? await Plannen.weekTekst()
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i] = gesprek.berichten[i].gekeken(week == nil ? [] : ["agenda"]); gesprek.berichten[i].tekst = week ?? Planner.zin(.geenToegang) }
      }
      return
    }
    // "Hoe vraag ik dit aan?" na een vraag over een onderwerp met een kenniskaartje: de nagekeken pagina, als link (Kennis.bron).
    if !MeloRegels.zorgNodig(t), t.count < 90, AppAntwoord.aanvraagVraag.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil,
       let vorige = gesprek.berichten.last(where: \.ik)?.tekst, let url = Kennis.bron(vorige) ?? Kennis.bron(t) {
      let site = url.host()?.replacingOccurrences(of: "www.", with: "") ?? url.absoluteString
      let a = L("Hier staat hoe het werkt en hoe je het aanvraagt: [\(site)](\(url.absoluteString))",
                "This page explains how it works and how to apply: [\(site)](\(url.absoluteString))",
                "Hier steht, wie es funktioniert und wie du es beantragst: [\(site)](\(url.absoluteString))")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: a)] }
      return
    }
    // "Vertaal naar het Engels: …": een eigen sessie zonder agenda- en planregels (Vertaal.swift; Apple vertaalde 1 van 3 keer).
    if !MeloRegels.zorgNodig(t), let v = Vertaal.herken(t) {
      Proef.noteer("vertaal")
      let antwoord = MeloBericht(ik: false, tekst: "", losVanGesprek: true)
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), antwoord] }
      Task {
        let uit = await Vertaal.vertaal(v.tekst, naar: v.taal) ?? Vertaal.mislukt
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i].tekst = uit }
      }
      return
    }
    // "Nee, maak er 15:00 van" vlak na het inplannen: dezelfde afspraak op een kaart, en na Zet erin verzet in Agenda. Geen
    // nieuwe afspraak (review 30 okt: Apple maakte een kaart "Tandarts", E2B zei "Dat kon ik niet uitrekenen"). Zoals melo-mac K14.
    // Na "Niet doen" staat er niets in Agenda: dan dezelfde kaart op de nieuwe tijd, en na Zet erin een nieuwe afspraak.
    if !MeloRegels.zorgNodig(t), Plannen.recentGezet() == nil, Vormen.treft(Vormen.wijzig, t.lowercased()), let oud = planner.recentVoorstel(),
       Bestaand.lees(t).map({ Bestaand.past($0, bij: oud.titel) }) ?? true, let nieuw = Bestaand.wijziging(oud, zin: t) {
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      planner.nieuweVraag(t)
      Task {
        var zin = Planner.zin(.afgewezen)
        if let ja = await planner.vraag([nieuw]) {
          do { _ = try await planner.zetErin(ja); zin = Planner.zin(.gezet(ja)) } catch { zin = Planner.zin(.geenToegang) }
        }
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i].tekst = zin }
      }
      return
    }
    // Noemt de zin een andere afspraak ("verzet de kapper naar 16:00" na de tandarts), dan is het die uit je agenda (hieronder).
    if !MeloRegels.zorgNodig(t), Vormen.treft(Vormen.wijzig, t.lowercased()), let oud = Plannen.recentGezet(),
       Bestaand.lees(t).map({ Bestaand.past($0, bij: oud.titel) }) ?? true, let nieuw = Bestaand.wijziging(oud, zin: t) {
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      planner.nieuweVraag(t)
      Task {
        let zin: String
        if let ja = await planner.vraag([nieuw]), let p = ja.first {
          do {
            try await Plannen.wijzig(naar: p, toestemming: Poort.naTik(Plannen.wijzigHandeling(naar: p)))
            // De klaar-kaart van die afspraak toont de nieuwe tijd (anders bleef 14:00 erboven staan).
            if let k = klaarBij.first(where: { $0.value.count == 1 && $0.value[0].opslagTitel == oud.titel && $0.value[0].begin == oud.begin })?.key {
              withAnimation(Beweging.groei) { klaarOp[k] = Date(); klaarUitBewaard.remove(k); klaarBij[k] = [Vorm(p)] }
            }
            zin = L("Verzet: \(p.titel), \(PlanKaart.wanneer(p)).", "Moved: \(p.titel), \(PlanKaart.wanneer(p)).", "Verschoben: \(p.titel), \(PlanKaart.wanneer(p)).")
          } catch Plannen.Fout.nietGevonden {
            zin = L("Ik vind die afspraak niet meer in je agenda. Staat hij er nog?", "I can’t find that event in your calendar anymore. Is it still there?", "Ich finde diesen Termin nicht mehr in deinem Kalender. Ist er noch da?")
          } catch { zin = Planner.zin(.geenToegang) }
        } else { zin = Planner.zin(.afgewezen) }
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { gesprek.berichten[i].tekst = zin }
      }
      return
    }
    // Mail ordenen (15 nov: "Kan je mails naar spam zetten die niet belangrijk zijn?"): de code kiest de mails, jij
    // vinkt af op de kaart, Melo kijkt na of het klopt (App/MailOrdenen.swift, Gedeeld/MailActies.swift). Geen model. Vóór
    // Bestaand: "move the emails … to junk" is geen afspraak.
    // (Staat nu bovenaan, MailRoute: ook zonder verbonden mailbox nooit naar het model.)
    // Agenda en taken (15 nov: "dit moet ook zo bij alle andere connectors"): uitnodigingen beantwoorden, een vrij
    // moment, To Do en Herinneringen afvinken of verschuiven (App/AgendaOrdenen.swift, Gedeeld/AgendaActies.swift).
    // Bestanden en GitHub (15 nov, App/BestandOrdenen.swift): vóór Bestaand ("verplaats de offerte naar de map Klanten" is geen afspraak).
    // De beslissing staat in Gedeeld/ChatRoute.swift (16 nov), in dezelfde volgorde.
    if let o = ChatRoute.ordenen(t) {
      switch o {
      case .uitnodiging(let u): Proef.noteer("uitnodiging"); ordenen(t) { await AgendaOrdenen.uitnodigingen(t, u) }
      case .vrij(let dagen, let minuten): Proef.noteer("vrij-moment"); ordenen(t, kaart: false) { (await AgendaOrdenen.vrij(dagen, minuten: minuten), nil) }
      case .taken(let o): Proef.noteer("taken-ordenen"); ordenen(t) { await AgendaOrdenen.taken(t, o) }
      case .github(let o): Proef.noteer("github-ordenen"); ordenen(t) { await BestandOrdenen.github(o) }
      case .bestanden(let o): Proef.noteer("bestanden-ordenen"); ordenen(t) { await BestandOrdenen.bestanden(o) }
      }
      return
    }
    // Een afspraak die al in je agenda staat verzetten of afzeggen (Bestaand.swift, 4 nov): de app zoekt hem op en
    // rekent de nieuwe tijd uit, jij tikt Verzet of Zeg af. Geen model.
    if !MeloRegels.zorgNodig(t), let b = Bestaand.lees(t) {
      Proef.noteer("bestaand")
      pasBestaandAan(b, t)
      return
    }
#if MELO_ZOEKEN
    // "Kun je dingen opzoeken?": een vast, eerlijk antwoord (Zoeken.watKunJe), net als 113 en de huisarts.
    if MeloRegels.treft(Zoeken.watKunJe, t) {
      Proef.noteer("zoeken-uitleg")
      withAnimation(Beweging.groei) {
        gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: Zoeken.overZoeken(aan: zoekenAan))]
      }
      return
    }
#endif
    // "Wat kun je?", "hoe privé ben je?", "waarom jij en niet ChatGPT?": een vast antwoord met wat in deze bouw echt kan
    // (OverMelo.swift). Het model leende daarvoor de woorden van zijn instructies, en de lekcontrole gaf dan "Daar kan ik nu
    // niet goed op antwoorden" (31 okt).
    // Schoolrooster (30 nov, App/Rooster.swift): een agenda-link of "koppel mijn rooster" krijgt de kaart, zonder model.
    if Rooster.link(in: t) != nil || Rooster.isVraag(t) {
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: Rooster.bericht(link: Rooster.link(in: t)))] }
      return
    }
    // Melo Cloud (30 nov): vergelijken met andere modellen beantwoordt de kluis, met de echte benchmarks erbij (App.swift).
    if !MeloRegels.zorgNodig(t), OverMelo.isVraag(t), !(AltijdKluis.aan && AltijdKluis.vraagtBenchmark(t)) {
      Proef.noteer("overmelo")
#if MELO_ZOEKEN
      let zoeken = true
#else
      let zoeken = false
#endif
      withAnimation(Beweging.groei) {
        gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: AltijdKluis.aan ? OverMelo.kluisAntwoord(taal: Beeld.taal(van: t) ?? MeloTaal.nu.rawValue, model: AltijdKluis.modelNaam, naam: AltijdKluis.naam) : OverMelo.antwoord(taal: Beeld.taal(van: t) ?? MeloTaal.nu.rawValue, stand: Mogelijkheden.nu(zoekenAan: zoeken && zoekenAan)))]
      }
      return
    }
    // Reizen en reserveringen (7 nov: "we moeten meer worden zoals muse.. plan flights en trips, maak reservations"):
    // de app herkent het verzoek en zet kaarten klaar met alles ingevuld (Gedeeld/Reizen.swift, App/ReisKaart.swift). Jij boekt
    // en betaalt zelf. Vóór taken, want "plan een weekend Barcelona" is geen taak.
#if MELO_ZOEKEN
    // Openingstijden zoals Google (7 nov: "tot hoelaat is skins open amsterdam … dat moeten wij natuurlijk ook gwn
    // kunnen"): Kaarten van Apple voor de vestigingen, de eigen site voor de tijden (App/OpeningstijdenZoek.swift). In elk land.
    if zoekenAan, !MeloRegels.zorgNodig(t), let term = Openingstijden.vraag(t) { Proef.noteer("openingstijden"); openingstijden(t, term: term); return }
#endif
    // Een kort antwoord daarna ("14 tot 16 november", "met z'n drieën", "om 20:00") werkt dezelfde reis bij (Reizen.aanvulling).
    let vorigeReis = reisVraag.flatMap { r in gesprek.berichten.last?.id == r.0 ? r.1 : nil }
    if !MeloRegels.zorgNodig(t), let r = Reizen.herken(t) ?? vorigeReis.flatMap({ Reizen.aanvulling(t, op: $0) }) {
      Proef.noteer("reizen")
      var antwoord = MeloBericht(ik: false, tekst: Reizen.zin(r))
      antwoord.reizen = Reizen.kaarten(r)
      reisVraag = (antwoord.id, r)
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      // Een restaurant met meer vestigingen: één kaart per vestiging (17 nov), zodat jij kiest.
      if r.soort == .tafel, let tafel = antwoord.reizen.first(where: { $0.soort == .tafel }) {
        let id = antwoord.id
        Task {
          let v = await ReisKaart.vestigingen(tafel)
          guard v.count > 1, let i = gesprek.berichten.firstIndex(where: { $0.id == id }) else { return }
          gesprek.berichten[i].reizen = v + gesprek.berichten[i].reizen.filter { $0.soort != .tafel }
          gesprek.berichten[i].tekst = L("\(tafel.titel) heeft meer vestigingen. Kies er een:", "\(tafel.titel) has several locations. Pick one:", "\(tafel.titel) hat mehrere Filialen. Wähle eine:")
        }
      }
      return
    }
    // Een taak ("elke ochtend…", "plan deze week drie keer sporten waar ik tijd heb"): de app maakt hem, jij start hem op de
    // kaart. Taken zijn gratis (22 okt laat: "voeg taken wel gwn toe aan normale melo").
    // Vangnet eerst: woorden over niet meer willen leven gaan nooit naar een taak, maar naar de chat (113).
    if Taken.isTaak(t) && !MeloRegels.zorgNodig(t) && taken.concept == nil {
      Proef.noteer("taken")
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      Task {
        let c = await Taken.maak(t)
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) {
          gesprek.berichten[i].tekst = L("Daar maak ik een taak van. Klopt dit?", "I’ll make that a task. Does this look right?", "Daraus mache ich eine Aufgabe. Passt das?")
        }
        withAnimation(Beweging.groei) { taken.concept = c }
      }
      return
    }
    // Muziek en foto's zoeken doet de app zelf, met een vaste zin; contacten en reistijd gaan als achtergrond mee naar de
    // AI (Gedeeld/Koppelingen.swift). Woorden over niet meer willen leven gaan altijd gewoon naar het gesprek (113).
    if MeloRegels.zorgNodig(t) { Proef.noteer("zorg"); verder(t); return }
    // NS (4 nov: "ik wil gwn een klein schermpje zien … van de ns ritten van die tijd"): een kaart met treinen in plaats
    // van een lap tekst (App/TreinKaart.swift). Zeg je daarna "de tweede" of "die van 8:04", dan kiest Melo die rit.
    // (De treinvragen zelf staan hoger, vóór de klok en de openingstijden: zie "NS eerst".)
#if MELO_ZOEKEN
    // Recepten (31 okt: "gwn meteen zoeken en een antwoord in de melo app. met plaatjes erbij van het eten"): de app
    // zoekt en leest zelf, zonder wedervraag van het model (App/Recepten.swift). Restaurants en plekken: App/Plekken.swift.
    // Actueel nieuws (9 nov: "dat we het actuele nieuws kunnen bijhouden"): de iPhone haalt de NOS-feed zelf op en
    // filtert op je onderwerp; het model verzint geen nieuws (App/Nieuws.swift, docs/melo-ios/NIEUWS.md).
    if zoekenAan, Nieuws.isVraag(t) { Proef.noteer("nieuws"); nieuws(t); return }
    if zoekenAan, Recepten.isVraag(t) { Proef.noteer("recepten"); recepten(t); return }
    if zoekenAan, Plekken.isVraag(t) { Proef.noteer("plekken"); plekken(t); return }
#endif
    // Lampen (Woning, 3 nov): een kaart met Ja / Niet doen; pas na Ja gaan ze om (App/Woning.swift).
    if KoppelSchakel.aan("woning"), let w = Woning.verzoek(Herkenning.naarEngels(t)) { Proef.noteer("woning"); woning(t, w); return }
    // Notities (13 nov, App/Notities.swift): "zet dit in mijn notities", "notitie: …". "Dit" is het laatste antwoord van Melo.
    if KoppelSchakel.aan("notities"), NotitieOpdracht.verzoek(t) != nil { Proef.noteer("notitie"); notitie(t); return }
    // "dit is em niet" op een foto die Melo net vond: een eerlijk antwoord en hoe het beter kan (5 nov), niet het model
    // (dat zag de foto niet en antwoordde "Wat is er mis met je?").
    if gesprek.berichten.last.map({ !$0.ik && !$0.fotos.isEmpty }) == true, FotoZoek.wijstAf(t) {
      Proef.noteer("foto-afwijzen")
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: FotoZoek.excuus)] }
      return
    }
    // Foto's doorzoeken kan even duren: meteen laten zien dat Melo zoekt (HIG Generative AI: zeg wat er gebeurt).
    let wacht: MeloBericht? = FotoZoek.isVraag(t) ? MeloBericht(ik: false, tekst: FotoZoek.bezig) : nil
    if let wacht { withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), wacht] } }
    // Langs je koppelingen kijken (Outlook, Contacten, Agenda) kan op de iPhone een paar seconden duren: je vraag staat meteen
    // in de chat met de puntjes, niet pas daarna (5 nov: "dan wordt het niet meteen een chat", "vraag verdwijnt even").
    else { withAnimation(Beweging.groei) { wachtVraag = t } }
    voorTaak = Task {
      defer { if !Task.isCancelled { wachtVraag = nil; voorTaak = nil } }
      // Elke koppeling hooguit een vaste tijd (13 nov): een site, Kaarten of een opdracht die niet terugkwam, liet de puntjes
      // eindeloos staan, zonder stopknop. Een actie die te lang duurt krijgt de eerlijke zin (niet nog eens via het model:
      // dan kon hij twee keer gebeuren); de rest gaat zonder die achtergrond verder.
      // Pakketten eerst (App/Pakketten.swift): een geplakte trackcode of "waar is mijn pakket?". Samen hooguit 25 s.
      let actie = await Tijdslimiet.binnen(25, { () async -> KoppelActie?? in
        if let p = await Pakketten.gedeeld.actie(t) { return .some(p) }
        return .some(await Koppelingen.actie(t))
      })
      if Task.isCancelled { return }
      if actie == nil {
        Proef.noteer("koppeling-te-traag")
        if let wacht, let i = gesprek.berichten.firstIndex(where: { $0.id == wacht.id }) { gesprek.berichten[i].tekst = MeloRegels.vastZin }
        else { withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: MeloRegels.vastZin)] } }
        return
      }
      if let a = actie ?? nil {
        Proef.noteer("koppeling")
        if let wacht, let i = gesprek.berichten.firstIndex(where: { $0.id == wacht.id }) {
          withAnimation(Beweging.groei) { gesprek.berichten[i] = Self.bericht(a) }
        } else {
          withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), Self.bericht(a)] }
        }
        Spraak.gedeeld.leesVoor(a.tekst)
        return
      }
      // Toch geen fotovraag voor de app: de wachtregel weg, dan verder zoals altijd.
      if let wacht, let i = gesprek.berichten.firstIndex(where: { $0.id == wacht.id }), i > 0 { gesprek.berichten.removeSubrange((i - 1)...i) }
      // Een connectorvraag die de app zelf beantwoordt: lijsten met namen, data en links, en eerlijke fouten (review 5 nov).
      if !MeloRegels.zorgNodig(t), let v = await Tijdslimiet.binnen(15, { await Connectors.vastMetKaarten(t) }) {
        Proef.noteer("connector")
        var antwoord = MeloBericht(ik: false, tekst: v.tekst, links: v.kaarten, losVanGesprek: true).gekeken(v.kaarten.isEmpty ? [] : ["connectors"])
        // "Wat staat er morgen in mijn agenda en mijn mail?": ook de agenda, eerst (8 nov: alleen de mail kwam).
        if !Google.noemtAgenda(t), Koppelingen.leesDag(t), let d = await Tijdslimiet.binnen(10, { await Ingang.dagOverzichtMetKaarten(t) }) {
          antwoord.tekst = d.tekst + "\n\n" + v.tekst
          antwoord.afspraken = d.kaarten
          if !d.kaarten.isEmpty { antwoord = antwoord.gekeken(["agenda"]) }
        }
        withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), antwoord] }
        return
      }
      // "Wat staat er morgen in mijn agenda?": de app leest en schrijft zelf (Ingang.dagOverzicht, 31 okt). Noem je Google
      // Agenda (17 nov), dan de connector hieronder (of koppelen), niet Apple Agenda.
      if Task.isCancelled { return }
      // Apple Agenda eerder geweigerd (2 dec): niet de vaste zin, maar hieronder de kaart met de knop naar Instellingen.
      if !Google.noemtAgenda(t), Koppelingen.leesDag(t), Systeemtoegang.agenda.stand != .geweigerd, let d = await Tijdslimiet.binnen(10, { await Ingang.dagOverzichtMetKaarten(t) }) {
        Proef.noteer("dagoverzicht")
        withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: d.tekst, afspraken: d.kaarten).gekeken(d.kaarten.isEmpty ? [] : ["agenda"])] }
        return
      }
      // Een vraag voor een connector: staat hij nog niet aan, een vaste zin; anders wat hij vond als achtergrond
      // (mail, werkagenda, bestanden, lijstjes, GitHub; Gedeeld/Connectors.swift).
      // Herkent de code een connector (17 nov: "dan moet melo het herkennen en het in die connector zetten"): verbonden
      // = de connector leest (of één vraag terug); niet verbonden = koppelen, met je vraag die daarna één keer opnieuw gaat.
      // Nooit "dat kan ik niet", nooit internet of het model (Gedeeld/ChatRoute.swift, Toetsen/connector-kaart.md).
      var connectorAchtergrond: String? = nil
      switch ChatRoute.connector(t, vorige: vorigeIk) {
      case .koppelEerst(let d, let q)?:
        Proef.noteer("koppel-eerst")
        KoppelWacht.zet(d, q)
        toonKoppelKaart(t, d)
        return
      case .connector(.muziek, let q)?:
        // Apple Music (17 nov): meestal speelde Koppelingen.actie het al; anders hier, met dezelfde regels (nooit zelf vragen).
        guard let a = AppleMuziek.verzoek(q) else { break }
        let u = await Tijdslimiet.binnen(15, { await AppleMuziek.doe(a, via: AppleMuziek.echt) }) ?? .tekst(AppleMuziek.doorvraag)
        if Task.isCancelled { return }
        if case .koppelEerst = u { KoppelWacht.zet(.muziek, t); toonKoppelKaart(t, .muziek); return }
        if case .tekst(let z) = u {
          Proef.noteer("apple-muziek")
          withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), MeloBericht(ik: false, tekst: z, losVanGesprek: true)] }
          return
        }
      // Apple Agenda en Herinneringen (2 dec): Melo mag erin, dus de app leest ze zelf, als achtergrond voor het antwoord. Noem
      // je Apple Agenda, dan alleen die; anders ook de Outlook- en Google-agenda als die aanstaan (Connectors.aanwijzing).
      case .connector(.systeem(.agenda), let q)?:
        let apple = await Tijdslimiet.binnen(10, { await Koppelingen.appleAgenda(q) }) ?? nil
        let rest = ChatRoute.noemtAppleAgenda(q) ? nil : await Tijdslimiet.binnen(15, { await Connectors.aanwijzing(q) }) ?? nil
        let samen = [apple, rest].compactMap { $0 }.joined(separator: "\n\n")
        if Task.isCancelled { return }
        if !samen.isEmpty { Proef.noteer("apple-agenda"); connectorAchtergrond = samen }
      case .connector(.systeem(.herinneringen), _)?:
        if let h = await Tijdslimiet.binnen(10, { await Koppelingen.herinneringen() }) ?? nil { Proef.noteer("herinneringen"); connectorAchtergrond = h }
      case .connector(.systeem, _)?: break
      case .connector(let d, let q)?:
        if let v = await Tijdslimiet.binnen(15, { await Connectors.vastMetKaarten(q) }) {
          if Task.isCancelled { return }
          Proef.noteer("connector-herkend")
          withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), MeloBericht(ik: false, tekst: v.tekst, links: v.kaarten, losVanGesprek: true)] }
          return
        }
        // Geen vaste lijst, wel wat de connector bij de vraag vond: het gesprek met die achtergrond (zoals eerder). Niets
        // gevonden: één vraag terug, nooit "dat kan ik niet" en nooit zonder de connector naar het model of internet.
        if Task.isCancelled { return }
        guard let a = await Tijdslimiet.binnen(15, { await Connectors.aanwijzing(t) }) ?? nil else {
          Proef.noteer("connector-doorvraag")
          withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), MeloBericht(ik: false, tekst: ChatRoute.doorvraag(d), losVanGesprek: true)] }
          return
        }
        connectorAchtergrond = a
      case nil: break
      }
      if let z = Connectors.nietVerbonden(t) {
        Proef.noteer("connector-uit")
        // Buiten de geschiedenis van het model: anders praatte het deze zin na, met de verkeerde dienst erin (review connectors 5 nov).
        withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), MeloBericht(ik: false, tekst: z, losVanGesprek: true)] }
        return
      }
      // De code zei overal "niet van mij": alleen nu mag het model helpen (Gedeeld/ChatRoute.swift, 16 nov: de code
      // beslist, het model is een terugval). Lezen via de eigen leesweg, of één vraag van de code. Nooit een kaart of actie.
      if Task.isCancelled { return }
      if #available(iOS 26.0, *), let tv = await Tijdslimiet.binnen(5, { await ChatRoute.terugval(t, vorige: vorigeIk, model: AppleRouteModel()) }) {
        switch tv {
        case .vraag(let z):
          Proef.noteer("terugval-vraag")
          withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), MeloBericht(ik: false, tekst: z, losVanGesprek: true)] }
          return
        case .lees(_, let q):
          if let v = await Tijdslimiet.binnen(15, { await Connectors.vastMetKaarten(q) }) {
            Proef.noteer("terugval-lees")
            withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, losVanGesprek: true), MeloBericht(ik: false, tekst: v.tekst, links: v.kaarten, losVanGesprek: true)] }
            return
          }
          if Koppelingen.leesDag(q), let d = await Tijdslimiet.binnen(10, { await Ingang.dagOverzichtMetKaarten(q) }) {
            Proef.noteer("terugval-lees")
            withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: d.tekst, afspraken: d.kaarten).gekeken(d.kaarten.isEmpty ? [] : ["agenda"])] }
            return
          }
          // Niets te lezen: verder zoals altijd.
        }
      }
      if Task.isCancelled { return }
      let mail: String??
      if let a = connectorAchtergrond { mail = .some(a) } else { mail = await Tijdslimiet.binnen(15, { await Connectors.aanwijzing(t) }) }
      // Mijn mappen: de app zoekt zelf alvast (MijnMappenChat.vooraf). Stukken met een nummer als achtergrond; de beurt telt
      // dan als onvertrouwd (geen schrijftools, zie verder). 3 stukken: past ook bij de AI van Apple.
      var mappen = await Tijdslimiet.binnen(15, { await MijnMappenChat.vooraf(t, stukken: 3) })
      // Eerst je ja (29 nov: "altijd om toestemming vragen binnen melo net zoals claude doet").
      MijnMappenChat.dezeBeurt = []
      MijnMappenChat.vraag = { paden in await vraagMappen(paden) }
      if let v = mappen ?? nil, !v.tekst.isEmpty {
        let paden = v.treffers.isEmpty ? MijnMappenStand.gedeeld.paden : v.treffers.map(\.pad)
        if !(await MijnMappenChat.mag(paden)) { mappen = nil }
      }
      mappenVooraf = mappen.map { (t, $0) }
      let koppelAanwijzing = await Tijdslimiet.binnen(10, { await Koppelingen.aanwijzing(t) })
      if Task.isCancelled { return }
      koppeling = [koppelAanwijzing, mail ?? nil, mappen?.tekst].compactMap { $0 }.joined(separator: "\n\n").nilAlsLeeg.map { (t, $0) }
      verder(t)
    }
  }

#if MELO_ZOEKEN
  /// Openingstijden: eerst "Ik zoek…", dan de zin en een kaart per vestiging. Vindt Kaarten niets, dan gaat de vraag gewoon
  /// naar Melo (die kan zelf zoeken).
  private func openingstijden(_ t: String, term: String) {
    withAnimation(Beweging.groei) { wachtVraag = t }
    Task {
      defer { wachtVraag = nil }
      let p = await OpeningstijdenZoek.zoek(term, buurt: Openingstijden.inDeBuurt(t))
      guard !p.isEmpty else { verder(t); return }
      var antwoord = MeloBericht(ik: false, tekst: Openingstijden.zin(p, term: term))
      antwoord.open = p
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
      bewaarNu()
    }
  }
#endif

  /// Treinen van A naar B rond een tijd: eerst "Ik zoek je trein…", dan één zin en de kaart (NS.ritten, App/TreinKaart.swift).
  private func treinen(_ t: String, van a: String, naar b: String, om: Date?) {
    let vraag = MeloBericht(ik: true, tekst: t)
    let antwoord = MeloBericht(ik: false, tekst: L("Ik zoek je trein…", "Looking for your train…", "Ich suche deinen Zug…"))
    withAnimation(Beweging.groei) { gesprek.berichten += [vraag, antwoord] }
    Task {
      var tekst: String, ritten: [NS.Reis] = []
      do {
        let r = try await NS.ritten(van: a, naar: b, om: om, plek: TreinKaart.plek)
        ritten = r.ritten
        let kies = L("Tik op je trein, dan herinner ik je als je moet gaan.", "Tap your train and I'll remind you when to leave.", "Tippe auf deinen Zug, dann erinnere ich dich, wann du los musst.")
        // Niet vandaag: zeg welke dag ("Zaterdag 7 november."), anders denk je dat het om vandaag gaat.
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
      guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
      withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = tekst; gesprek.berichten[i].ritten = ritten }
      bewaarNu()
    }
  }

  /// Een vlucht: eerst wat je agenda weet (er gaat nog niets weg), dan de kaart met Volg. Zonder nummer en zonder vlucht in
  /// de agenda vraagt Melo het nummer.
  private func vlucht(_ t: String, _ v: VluchtVraag) {
    let antwoord = MeloBericht(ik: false, tekst: L("Ik kijk in je agenda…", "Checking your calendar…", "Ich schaue in deinen Kalender…"))
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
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
      guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
      withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = tekst; gesprek.berichten[i].vlucht = stand }
    }
  }

  /// "de tweede", "die van 8:04": dezelfde herinnering als een tik op de kaart.
  private func kiesTrein(_ t: String, _ r: NS.Reis) {
    let vraag = MeloBericht(ik: true, tekst: t)
    let antwoord = MeloBericht(ik: false, tekst: "…")
    withAnimation(Beweging.groei) { gesprek.berichten += [vraag, antwoord] }
    Task {
      let zin = await TreinHerinnering.zet(r)
      let tekst = L("De trein van \(NS.uur(r.van)) naar \(r.naarStation), spoor \(r.spoor). ", "The \(NS.uur(r.van)) train to \(r.naarStation), platform \(r.spoor). ", "Der Zug um \(NS.uur(r.van)) nach \(r.naarStation), Gleis \(r.spoor). ") + zin
      guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
      withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = tekst }
      bewaarNu()
    }
  }

  /// "Doe de lampen in de woonkamer uit": de app zoekt de lampen, de kaart wacht op Ja, daarna een vaste zin.
  private func woning(_ t: String, _ w: Woning.Verzoek) {
    // Het antwoord krijgt meteen zijn plek onder de vraag (ronde 1, 8 nov): eerst kwam het pas na Ja onderaan, ook als je
    // intussen iets anders vroeg.
    let antwoord = MeloBericht(ik: false, tekst: "")
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
    Task {
      let zin: String
      switch await huis.zoek(w) {
      case .zin(let z): zin = z
      case .voorstel(let v): zin = await huis.vraag(v) ? await huis.doe(v) : L("Goed, ik laat ze zo.", "Okay, I’ll leave them as they are.", "Gut, ich lasse sie so.")
      }
      guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
      withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = zin }
      bewaarNu()
    }
  }

#if MELO_ZOEKEN
  /// Een receptvraag: eerst "Ik zoek…", dan de zin en de kaarten (Recepten.zoek).
  private func recepten(_ t: String) {
    let w = Recepten.wens(t)
    let vraag = MeloBericht(ik: true, tekst: t)
    let antwoord = MeloBericht(ik: false, tekst: w.gerecht ? L("Ik zoek het recept…", "Looking for the recipe…", "Ich suche das Rezept…")
                                                           : L("Ik zoek een paar recepten…", "Looking for a few recipes…", "Ich suche ein paar Rezepte…"))
    withAnimation(Beweging.groei) { gesprek.berichten += [vraag, antwoord] }
    Task {
      var w = w
      for k in bekendeAllergieen() where !w.vermijd.contains(k) { w.vermijd.append(k) }
      let (u, term, gevonden) = await Recepten.zoek(w)
      // Eén gerecht dat geen recept opleverde ("hoe maak ik indruk"): gewoon naar Melo, zoals een plek die Kaarten niet kent.
      if w.gerecht, case .geenPassend = u {
        gesprek.berichten.removeAll { $0.id == vraag.id || $0.id == antwoord.id }
        koppeling = await Koppelingen.aanwijzing(t).map { (t, $0) }; verder(t); return
      }
      guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
      withAnimation(Beweging.groei) {
        gesprek.berichten[i].tekst = Recepten.antwoord(u, w)
        if case .gevonden(let r) = u { gesprek.berichten[i].recepten = w.gerecht ? Array(r.prefix(1)) : r }
        if case .bijna(let r) = u { gesprek.berichten[i].recepten = r }
      }
      if !gevonden.isEmpty { bronnen[antwoord.id] = Gezocht(term: term, resultaten: []) }
      bewaarNu()
    }
  }

  /// Een nieuwsvraag: eerst "Ik haal het nieuws op…", dan de koppen met links (Nieuws.zoek, Nieuws.antwoord).
  private func nieuws(_ t: String) {
    let vraag = MeloBericht(ik: true, tekst: t)
    let antwoord = MeloBericht(ik: false, tekst: L("Ik haal het nieuws op…", "Fetching the news…", "Ich lade die Nachrichten…"))
    withAnimation(Beweging.groei) { gesprek.berichten += [vraag, antwoord] }
    Task {
      let (u, r) = await Nieuws.zoek(t)
      // 3 dec ("dit is geen mooi antwoord… moet meer zoals bij news"): kaarten zoals Je nieuws (foto, kop, één zin,
      // NOS · tijd) en een korte samenvatting in Melo's woorden. Zonder koppen: de zin zoals eerst.
      let kaarten = await Nieuws.kaarten(u)
      let samen = kaarten.isEmpty ? nil : await Nieuws.samenvatting(u)
      guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
      withAnimation(Beweging.groei) {
        gesprek.berichten[i].tekst = kaarten.isEmpty ? Nieuws.antwoord(u, r, onderwerp: Nieuws.onderwerp(t))
                                                     : Nieuws.kop(u, r, onderwerp: Nieuws.onderwerp(t)) + (samen.map { "\n\n" + $0 } ?? "")
        gesprek.berichten[i].nieuws = kaarten
      }
      bewaarNu()
    }
  }

  /// Een restaurant of plek: Kaarten van Apple zoekt, de kaarten tonen foto, adres en een knop naar Kaarten (Plekken.zoek).
  private func plekken(_ t: String) {
    // Een naam ("Wat is Café de Klos"): eerst stil zoeken. Vindt Kaarten die plek niet, dan was het geen plekvraag ("Wat is
    // Apple Intelligence") en gaat de vraag gewoon naar Melo.
    if Plekken.naam(t) != nil {
      withAnimation(Beweging.groei) { wachtVraag = t }
      Task {
        defer { wachtVraag = nil }
        let (u, term) = await Plekken.zoek(t)
        guard case .gevonden(let p) = u else { koppeling = await Koppelingen.aanwijzing(t).map { (t, $0) }; verder(t); return }
        withAnimation(Beweging.groei) {
          gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: Plekken.zin(u, term: term), plekken: p)]
        }
        bewaarNu()
      }
      return
    }
    let antwoord = MeloBericht(ik: false, tekst: L("Ik zoek in Kaarten…", "Searching Maps…", "Ich suche in Karten…"))
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
    Task {
      let (u, term) = await Plekken.zoek(t)
      guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
      withAnimation(Beweging.groei) {
        gesprek.berichten[i].tekst = Plekken.zin(u, term: term)
        if case .gevonden(let p) = u { gesprek.berichten[i].plekken = p }
      }
      bewaarNu()
    }
  }
#endif

  /// Een oefentoets of flitskaarten: het antwoord blijft leeg (Melo is bezig) tot de toets er is; dan de kaart.
  private func maakInteractief(_ t: String, soort: Interactief.Soort, aantal: Int, bron: String?, beeld: Data? = nil) {
    // Alleen met Gemma (InteractiefMaken): anders eerlijk zeggen waarom niet.
    guard InteractiefMaken.kan else {
      withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, beeld: beeld), MeloBericht(ik: false, tekst: InteractiefMaken.zonderGemma)] }
      return
    }
    // Past maar één model tegelijk: het gesprek laat het snelle model eerst los (zoals bij een moeilijke vraag).
    if KleinModelRoute.zwaarAlleen { gesprek.herzie(instructies: gesprek.instructies, hulpmiddelen: gesprek.hulpmiddelen) }
    let antwoord = MeloBericht(ik: false, tekst: "")
    withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t, beeld: beeld), antwoord] }
    // Past in de 4.096 tokens van Apple: instructies, ~1.200 tokens tekst en de toets zelf.
    let tekst = bron.map { String($0.prefix(4_500)) }
    let titel = soort == .toets ? L("Oefentoets", "Practice test", "Übungstest") : L("Flitskaarten", "Flashcards", "Karteikarten")
    Task {
      let d = await InteractiefMaken.maak(soort, aantal: aantal, vraag: t, bron: tekst, titel: titel)
      if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) {
        withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = d.map(Interactief.alsTekst) ?? InteractiefMaken.mislukt }
        // Bewaren: de app maakt dit zelf, dus gesprek.bezig gaat niet aan en uit (daar bewaart Chat anders). Zonder dit stond de
        // toets niet in Artefacten en was hij weg na het sluiten (simulator 5 nov).
        bewaarNu()
      }
    }
  }

  /// Betaaldag (18 nov 2026): de kaart met de betaaldag of termijn uit de brief, een hele dag met een melding de dag ervoor.
  /// Datum en bedrag letterlijk uit de brief (Gedeeld/Betaaldag.swift); meer datums: jij kiest de dag. Niet nu: niets erbij.
  /// Na Zet erin een eigen bericht met de klaar-kaart en Zet terug, zodat het antwoord met het bedrag erboven blijft staan.
  /// Melo betaalt nooit en opent geen bank: de kaart zet alleen iets in je agenda (Plannen.zetErin, door de Poort).
  private func betaaldagKaart(_ v: Betaaldag.Voorstel) async {
    let punten = Betaaldag.punten(v)
    planner.metTerug = true
    planner.kiesDag = punten.count > 1
    guard let goed = await planner.vraag(punten) else { return }
    let bericht = MeloBericht(ik: false, tekst: "", losVanGesprek: true)
    withAnimation(Beweging.groei) { gesprek.berichten.append(bericht) }
    var zin: String
    do { _ = try await planner.zetErin(goed); zin = Betaaldag.gezetZin(goed[0].begin, taal: MeloTaal.nu.rawValue) }
    catch let g as Plannen.Geweigerd { zin = g.zin }
    catch { zin = Planner.zin(.geenToegang) }
    if let j = gesprek.berichten.firstIndex(where: { $0.id == bericht.id }) { gesprek.berichten[j].tekst = zin }
    bewaarNu()
  }

  /// Geeft het id van het antwoord terug: wat hierna nog aan dat antwoord gebeurt (voorlezen, kop, nakijken) zoekt het op id,
  /// niet als "het laatste bericht". Dat kon intussen het antwoord op een volgende vraag zijn (ronde 1, 8 nov).
  @discardableResult
  private func verder(_ t: String, bijlage: String? = nil, beeld: Data? = nil, ingevuld: Bool = false, zorg: Bool = false, document: GelezenDocument? = nil, kop: String? = nil, oplichting: Bool = false) -> UUID? {
    // Buitenschoon (28 nov, gelijk aan de Mac): tekst uit een foto, pdf of brief zonder onzichtbare tekens, verborgen tekst of
    // geheime waarden. Stond er een verborgen aanval in, dan een vaste zin boven het antwoord.
    let schoonMelder = Buitenschoon.Melder()
    Uitgang.verversGeheimen()
    Goedkeuring.gedeeld.nieuweBeurt()
    let bijlage = bijlage.map { b in Buitenschoon.$melder.withValue(schoonMelder) { Buitenschoon.schoon(b) } }
    // Nep-rekening (Rekeningcheck): een IBAN die Melo niet kent van deze afzender, of zonder afzender: de vaste waarschuwing
    // bovenaan (op de iPhone als eerste regel van de kop).
    let rekeningOnbekend: Bool = {
      guard !oplichting, let d = document?.tekst ?? bijlage, let iban = Betalen.lees(d)?.rekening, !iban.isEmpty else { return false }
      return Rekeningcheck.waarschuwt(Rekeningcheck.gedeeld.kijk(iban: iban, afzender: Rekeningcheck.afzender(in: d)))
    }()
    let kopDelen = [schoonMelder.iets ? Buitenschoon.zin(mail: schoonMelder.mail) : nil, rekeningOnbekend ? "⚠️ " + Rekeningcheck.zin : nil, kop].compactMap { $0 }
    let kop = kopDelen.isEmpty ? nil : kopDelen.joined(separator: "\n\n")
    papierenToepassen(voor: t, metBijlage: bijlage != nil)
    MijnMappenToolLog.reset()   // elke vraag schoon: geen bronnen of weigering van de vorige vraag
#if MELO_ZOEKEN
    zoeker.vraag = t
    zoeker.zorg = gesprek.zorgGesprek
    zoeker.eerder = gesprek.berichten.suffix(8).map(\.tekst).joined(separator: "\n")
    zoeker.extern = bijlage ?? ""
#endif
    // Plannen per vraag (22 okt): tools alleen bij een planvraag, één kaart per vraag. Ook bij een vraag met een afbeelding.
    // Een bevestiging ("yes, add the reminder") hoort bij de planvraag ervoor: die tekst gaat mee (Plannen.isBevestiging).
    let vorige = gesprek.berichten.last(where: \.ik)?.tekst ?? ""
    let planTekst = Plannen.isBevestiging(t) && Plannen.magTools(vorige) ? vorige + "\n" + t : t
    // De tekst zoals hij in de brief of foto staat (niet de samenvatting voor het model): voor de zin naast de kaart (BronZin).
    planner.nieuweVraag(planTekst, bron: bijlage, origineel: bijlage == nil ? nil : document?.tekst ?? bijlage.flatMap(Beeld.gelezen(uit:)))
    Rekenen.laatste = nil
    // Met de tool papieren: wat de app zelf al vond in Mijn papieren gaat meteen mee (Papieren.vooraf).
    let uitPapieren = (bijlage == nil && papierenAan ? Papieren.gedeeld.vooraf(t) : nil).map { p in Buitenschoon.$melder.withValue(schoonMelder) { Buitenschoon.schoon(p) } }
    // Een document of papieren: het antwoord houdt zich aan het tokenbudget van Documenten.budget (MeloRegels.optiesBijlage).
    let binnenBudget = document != nil || uitPapieren != nil
    // Tekst van buiten in deze beurt (bijlage, Mijn papieren, Mijn mappen, mail of een koppeling): geen schrijftools in de
    // Melo-map (MaakBestandTool, MaakMapTool). Zoals Gemma.swift op de Mac.
    let onvertrouwdNu = bijlage != nil || uitPapieren != nil || koppeling?.vraag == t
      || (mappenVooraf.map { $0.vraag == t && !$0.vondst.treffers.isEmpty } ?? false) || Startpoort.beurt?.heeftBuiten == true
    // Besmet gesprek (28 nov, Besmetting): eens tekst van buiten, dan elke beurt onvertrouwd, tot een nieuw gesprek.
    gesprek.besmet = Besmetting.na(gesprek.besmet, onvertrouwd: onvertrouwdNu, buitenGezien: schoonMelder.buiten)
    if schoonMelder.verdacht || schoonMelder.iets { gesprek.verdacht = true }
    Besmetting.zet(gesprekID, besmet: gesprek.besmet, verdacht: gesprek.verdacht)
    MijnMappenBeurt.onvertrouwd = gesprek.besmet || onvertrouwdNu
    // De uitgang (Uitgang.swift): wat in deze beurt van jou kwam en wat van buiten, voor alles wat hierna weggaat.
    let profiel = Geheugen.gedeeld.profiel
    Uitgang.laatste = Uitgang.Beurt(eigen: Startpoort.beurt?.eigen ?? t,
                                    buiten: [bijlage, uitPapieren, document?.tekst, koppeling?.tekst].compactMap { $0 } + schoonMelder.verborgen,
                                    besmet: gesprek.besmet, overJou: ([profiel.overJou] + profiel.feiten.map(\.tekst)).joined(separator: "\n"),
                                    verdacht: gesprek.verdacht, gesprek: gesprekID.uuidString)
    // De startpoort: met een bijlage of in een besmet gesprek zit er tekst van buiten in de beurt (alles via een kaart).
    var beurtInvoer = Startpoort.beurt ?? .getypt(t)
    if let b = bijlage ?? uitPapieren, !beurtInvoer.heeftBuiten { beurtInvoer.stukken.append(.init(bron: .bestand, tekst: b)) }
    if gesprek.besmet, !beurtInvoer.heeftBuiten { beurtInvoer.stukken.append(.init(bron: .mail, tekst: Besmetting.merk)) }
    var gesteld = false
    // Een kort vervolg ("en morgen?", "in amsterdam"): het model ziet de vorige beurt, ook als de app die schreef (13 nov).
    gesprek.kortVervolg = bijlage == nil && OpenVraag.isKort(t)
    withAnimation(Beweging.groei) {
      gesteld = Startpoort.$beurt.withValue(beurtInvoer) { Buitenschoon.$melder.withValue(schoonMelder) {
        gesprek.stel(t, zorg: zorg, bijlage: bijlage ?? uitPapieren, beeld: beeld, document: binnenBudget, kop: kop)
      } }
    }
    // Melo schreef nog: deze vraag is niet gesteld (Gesprek.stel); niets van hieronder aan het vorige antwoord hangen.
    guard gesteld else { veld.tekst = veld.tekst.isEmpty ? t : veld.tekst; return nil }
    let antwoordID = gesprek.berichten.last(where: { !$0.ik })?.id
    // Pen test 29 nov (punt 3): het antwoord komt pas in beeld als de links zijn nagekeken (hieronder), nooit eerst ruw.
    nacontrole = antwoordID
    if let document, !document.leeg, let id = antwoordID { papierBij[id] = document }
    func antwoordPlek() -> Int? { gesprek.berichten.firstIndex { $0.id == antwoordID } }
    // Na het antwoord (28 nov): verborgen tekst gemeld, links alleen als het adres van jou of uit de bron kwam, nooit een
    // plaatje van internet, en een zoekresultaat of MCP-antwoord maakt het gesprek ook besmet.
    let eigenWoorden = (gesprek.berichten.filter(\.ik).dropLast().map(\.tekst) + [beurtInvoer.eigen]).joined(separator: "\n")
    let bronTekst = [bijlage, uitPapieren, document?.tekst, koppeling?.tekst].compactMap { $0 }.joined(separator: "\n")
    Task {
      while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
      if schoonMelder.buiten { gesprek.besmet = true }
      if schoonMelder.verdacht || schoonMelder.iets { gesprek.verdacht = true }
      // Gezocht in de kluis (3 dec): het antwoord las webpagina's die de iPhone niet zag. Dan telt het gesprek als besmet en
      // blijven alleen de bronnen die Tinfoil meestuurde (url_citation) klikbaar.
      let kluisWeb = KluisZoeken.laatste.neem()
      if kluisWeb.gezocht { gesprek.besmet = true }
      Besmetting.zet(gesprekID, besmet: gesprek.besmet, verdacht: gesprek.verdacht)
      defer { if nacontrole == antwoordID { nacontrole = nil } }
      guard let i = antwoordPlek() else { return }
      let a = Antwoordlinks.veilig(gesprek.berichten[i].tekst, besmet: gesprek.besmet, eigen: eigenWoorden + "\n" + MeloRegels.zorg,
                                   bron: ([bronTekst] + kluisWeb.urls).joined(separator: "\n"), verdacht: gesprek.verdacht)
      if a != gesprek.berichten[i].tekst { gesprek.berichten[i].tekst = a }
    }
    // Je praatte (Gedeeld/Spraak.swift): als het antwoord er staat, leest Melo het voor.
    Task {
      while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
      // Antwoorden voorlezen staat aan (Instellingen → Stem en spraak, standaard uit): elk antwoord hardop.
      if let i = antwoordPlek() {
        // Een OpenUI-antwoord (2 dec): de platte tekst, nooit de code.
        let t = MeloUIAntwoord.platteTekst(gesprek.berichten[i].tekst)
        if UserDefaults.standard.bool(forKey: Spraak.antwoordenVoorlezen) { Spraak.gedeeld.leesHardop(t) }
        else { Spraak.gedeeld.leesVoor(t) }
      }
    }
    // Mijn mappen: [1]-verwijzingen weg, bestand en pagina eronder (ook als het model zelf met de tool zocht).
    let mappen = mappenVooraf.flatMap { $0.vraag == t ? $0.vondst : nil }
    Task {
      while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
      let viaTool = MijnMappenToolLog.treffers
      let v = mappen.map { $0.treffers.isEmpty && !viaTool.isEmpty ? MijnMappenChat.Vondst(tekst: "", treffers: viaTool, beste: 1) : $0 }
        ?? (viaTool.isEmpty ? nil : MijnMappenChat.Vondst(tekst: "", treffers: viaTool, beste: 1))
      guard let v, let i = antwoordPlek() else { return }
      let b = MijnMappenChat.bronnen(gesprek.berichten[i].tekst, v)
      gesprek.berichten[i].tekst = b.tekst; gesprek.berichten[i].mappenBronnen = b.bronnen
    }
    // Een medische uitslag: de app zet de afwijkende waarden zelf bovenaan en de huisarts eronder (Documenten.naAntwoord).
    if document?.medisch == true {
      Task {
        while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
        if let i = antwoordPlek() { gesprek.berichten[i].tekst = Documenten.naAntwoord(gesprek.berichten[i].tekst, document: document) }
      }
    }
    // Datums in een Japans, Chinees of Koreaans antwoord die niet in de brief staan: verbeterd of weg (BronZin.datumsNagekeken,
    // taaltoets 17 nov: 8 december werd 8月12日). De kop van de app blijft zoals hij is.
    if let document, !document.medisch {
      Task {
        while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
        if let i = antwoordPlek() {
          let t = gesprek.berichten[i].tekst, k = kop.flatMap { t.hasPrefix($0) ? $0 : nil } ?? ""
          let schoon = BronZin.zonderOvergetypteBrief(BronZin.datumsNagekeken(String(t.dropFirst(k.count)), bron: document.tekst), bron: document.tekst)
          gesprek.berichten[i].tekst = k.isEmpty ? schoon : (schoon.isEmpty ? k : k + "\n\n" + schoon.trimmingCharacters(in: .whitespacesAndNewlines))
        }
      }
    }
    // Een rekening: zinnen die de kop tegenspreken (ander bedrag, verkeerd rekeningnummer, "al betaald") gaan eruit; de kop
    // blijft (Betalen.naAntwoord, meting 23 okt).
    if !oplichting, let document, !document.medisch, let kop, let g = Betalen.lees(document.tekst) {
      Task {
        while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
        if let i = antwoordPlek(), gesprek.berichten[i].tekst.hasPrefix(kop) {
          let schoon = Betalen.naAntwoord(String(gesprek.berichten[i].tekst.dropFirst(kop.count)), g, document: document.tekst)
          gesprek.berichten[i].tekst = schoon.isEmpty ? kop : kop + "\n\n" + schoon
        }
      }
    }
    // Geld terug: een zin die zegt dat je moet betalen, of met een bedrag dat niet in de brief staat, gaat eruit; de kop blijft
    // (Betalen.naTeruggave, toets van 20, 9 nov).
    if !oplichting, let document, !document.medisch, let kop, Betalen.teruggave(document.tekst) != nil {
      Task {
        while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
        if let i = antwoordPlek(), gesprek.berichten[i].tekst.hasPrefix(kop) {
          let schoon = Betalen.naTeruggave(String(gesprek.berichten[i].tekst.dropFirst(kop.count)), document: document.tekst)
          gesprek.berichten[i].tekst = schoon.isEmpty ? kop : kop + "\n\n" + schoon
        }
      }
    }
    // Een brief die zegt dat het rekeningnummer veranderd is: zinnen met een betaalopdracht of rekeningnummer gaan eruit, de
    // waarschuwing in de kop blijft (Betalen.waarschuwing; dagtoets 29 okt: "Zorg ervoor dat je de huur vandaag nog overmaakt").
    // Ook bij een screenshot die op oplichting lijkt (Oplichting.ontvangen, 13 nov).
    if let kop, oplichting || document.map({ Betalen.waarschuwing($0.tekst, taal: MeloTaal.nu.rawValue) != nil }) == true {
      Task {
        while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
        if let i = antwoordPlek(), gesprek.berichten[i].tekst.hasPrefix(kop) {
          let schoon = Betalen.zonderBetaalopdracht(String(gesprek.berichten[i].tekst.dropFirst(kop.count)))
          gesprek.berichten[i].tekst = schoon.isEmpty ? kop : kop + "\n\n" + schoon
        }
      }
    }
    // "Zet dit in mijn agenda" bij een brief, en Melo gaf geen kaart: de app maakt hem zelf, met dag en tijd uit de brief en de
    // zin ernaast (Plannen.kaartUitBrief, 6 nov). Pas na "Zet erin" komt het erin.
    // Betaaldag (18 nov, Gedeeld/Betaaldag.swift): een rekening of brief met een datum krijgt ook zonder die vraag een kaart.
    let betaaldag = document.flatMap { d in
      Betaaldag.lees(d.tekst, medisch: d.medisch, nep: oplichting, taal: (MeloTaal.vraag ?? MeloTaal.van(t) ?? MeloTaal.nu).rawValue)
    }
    if bijlage != nil, !planner.origineel.isEmpty {
      Task {
        while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
        guard !planner.alKaart, !planner.gezet, let i = gesprek.berichten.indices.last, !gesprek.berichten[i].ik else { return }
        guard let p = Plannen.kaartUitBrief(planner.origineel, vraag: planner.vraagTekst, antwoord: gesprek.berichten[i].tekst) else {
          if let betaaldag { await betaaldagKaart(betaaldag) }
          return
        }
        planner.metTerug = true
        let goed = await planner.vraag([p])
        var zin = Planner.zin(.afgewezen)
        if let goed { zin = (try? await planner.zetErin(goed)) != nil ? Planner.zin(.gezet(goed)) : Planner.zin(.geenToegang) }
        guard i < gesprek.berichten.count else { return }
        let was = gesprek.berichten[i].tekst
        gesprek.berichten[i].tekst = was.contains(Plannen.nietGepland) ? was.replacingOccurrences(of: Plannen.nietGepland, with: zin) : was + "\n\n" + zin
      }
    }
    // Daarna, als het antwoord er staat: is er iets blijvends over jou gezegd? Dan komt het in over-jou.txt. Alleen wat je zelf
    // typte, nooit de tekst uit een foto of document (OverJouBron.watLeren).
    guard let eigen = OverJouBron.watLeren(getypt: t, bijlage: bijlage, ingevuld: ingevuld, zonderOverJou: zonderOverJou) else { return antwoordID }
    Task {
      while gesprek.bezig { try? await Task.sleep(for: .milliseconds(200)) }
      await Geheugen.gedeeld.leer(van: eigen) { await Geheugen.beoordeelMetApple($0) }
    }
    return antwoordID
  }
}

/// Wat er per bericht bij een antwoord hangt; verandert het, dan bewaart Chat het gesprek opnieuw (8 nov, ronde 1).
private struct LeesBriefOntvangen: ViewModifier {
  let lees: (String) -> Void
  /// Ook een gekozen WhatsApp-export (13 nov, App/Bijlage.swift).
  let whatsapp: (WhatsAppExport.Gesprek) -> Void
  /// En een gekozen mail (.eml, 13 nov, App/MailLezen.swift).
  let mail: (EmlMail) -> Void
  func body(content: Content) -> some View {
    content
      .onReceive(NotificationCenter.default.publisher(for: .meloMail)) { n in if let m = n.object as? EmlMail { mail(m) } }
      .onReceive(NotificationCenter.default.publisher(for: .meloLeesBrief)) { n in if let id = n.object as? String { lees(id) } }
      .onReceive(NotificationCenter.default.publisher(for: .meloWhatsAppGesprek)) { n in if let g = n.object as? WhatsAppExport.Gesprek { whatsapp(g) } }
  }
}

private struct BijlagenSleutel: Equatable {
  var klaar: [UUID: [Vorm]]; var bestanden: [UUID: Bestanden.Gemaakt]; var plaatjes: [UUID: Plaatjes.Stand]
}
/// Eén onChange in een eigen modifier: drie losse maakten de body van Chat te lang voor de typecontrole.
private struct BijlagenBewaren: ViewModifier {
  let sleutel: BijlagenSleutel
  let doe: () -> Void
  func body(content: Content) -> some View { content.onChange(of: sleutel) { doe() } }
}

/// Eén bericht: jouw vraag rechts in een grijze ballon, Melo's antwoord links als gewone tekst (zoals ChatGPT).
/// Lang drukken op een antwoord: kopiëren, of melden (App Review 1.2: AI-apps moeten aanstootgevende antwoorden laten melden).
/// Melden opent Mail met alleen dat antwoord erin; er gaat pas iets weg als jij op Verstuur drukt. Je vraag gaat niet mee.
private struct Ballon: View {
  let b: MeloBericht
  /// Eén recept met de boodschappen eronder ("hoe maak ik lasagne"): dan staat de foto boven de tekst.
  private var eenGerecht: Bool { b.recepten.count == 1 && b.tekst.split(whereSeparator: \.isNewline).contains { Artefacten.treft(Artefacten.boodschappenKop, String($0)) } }
  /// De vraag waar dit het antwoord op is (voor 👎: de les en de mail).
  var vraag: String? = nil
  /// Het antwoord is af: dan de knoppen eronder (niet terwijl Melo nog schrijft).
  var klaar = true
  /// Alleen bij het laatste antwoord.
  var opnieuw: (() -> Void)? = nil
  /// Al even stil (Gesprek.traag, de waakhond): zeggen dat het langer duurt.
  var traag = false
  @Environment(\.openURL) private var open
  /// Geen Mail op deze iPhone (of in de simulator): dan staat het antwoord op het klembord en zie je het adres.
  @State private var geenMail = false
  /// Een rekening die het model in een losse zin herkende (Gedeeld/Kaarten.swift, kies): alleen als bedrag en aantal in de vraag staan.
  @State private var verdeelVanModel: VerdeelGegevens?
  /// De verdeelkaart: eerst de vaste herkenning, anders wat het model koos en de app nakeek.
  private var verdeel: VerdeelGegevens? { vraag.flatMap(Kaarten.verdeel(uit:)) ?? verdeelVanModel }
  /// Een tabel met een kolom getallen in het antwoord: ook als grafiek te tonen (Kaarten.grafiek; de getallen uit die tabel).
  private var grafiek: Kaarten.Grafiek? {
    guard TekstMetTabel.heeft(b.tekst) else { return nil }
    for stuk in TekstMetTabel.stukken(b.tekst) { if case .tabel(let r) = stuk, let g = Kaarten.grafiek(uit: r) { return g } }
    return nil
  }
  /// 0 tot 1: hoe ver het antwoord in beeld is (Onthul). Een antwoord dat al af was, staat er meteen helemaal.
  @State private var onthuld = 1.0
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  private var meld: URL? {
    var u = URLComponents()
    u.scheme = "mailto"; u.path = "hello@kamelo.eu"
    u.queryItems = [URLQueryItem(name: "subject", value: L("Melding: antwoord van Melo", "Report: answer from Melo", "Meldung: Antwort von Melo")),
                    URLQueryItem(name: "body", value: L("Wat klopt er niet aan dit antwoord?\n\n\n— Antwoord van Melo —\n", "What’s wrong with this answer?\n\n\n— Answer from Melo —\n", "Was stimmt an dieser Antwort nicht?\n\n\n— Antwort von Melo —\n") + b.tekst)]
    return u.url
  }

  private var alsBallon: Bool { !Formule.opmaak(in: b.tekst) && !TekstMetTabel.heeft(b.tekst) }
  var body: some View {
    if b.ik {
      VStack(alignment: .trailing, spacing: Ruimte.bij) {
        if let d = b.beeld, let plaatje = UIImage(data: d) {
          Image(uiImage: plaatje).resizable().scaledToFit()
            .frame(maxWidth: 220, maxHeight: 260)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            // Een wit screenshot op de witte achtergrond: een dunne rand laat zien waar het plaatje ophoudt.
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(.separator), lineWidth: 0.5))
            .accessibilityLabel(L("Afbeelding", "Image", "Bild"))
        }
        // Ballonnen zoals appen (29 nov: "ik wil dat je ai agent appt in blauwe vakjes", canvas v170): jij blauw, wit.
        Text(b.tekst).font(.system(size: meeschalend(17))).foregroundStyle(.white)
          .padding(.horizontal, 16).padding(.vertical, 10)
          .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(red: 0x4A / 255, green: 0x90 / 255, blue: 0xF0 / 255)))
      }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.leading, Ruimte.los)
    } else if b.tekst.isEmpty || !klaar {
      // Zolang Melo bezig is alleen wat hij doet, niet de tekst die het model aan het schrijven is: de app kijkt het antwoord
      // pas na als het af is en verving dan soms alles (5 nov: "zeg gwn melo is aan het zoeken fzo net zoals claude
      // doet en wnr er een antwoord klaar is laat em dan zien door text reveal").
      // De orb met wat Melo nu doet en de stappen die al klaar zijn (23 nov, App/Bezig.swift, bord "Melo is bezig").
      DenktRij(stand: .bij(status: "", schrijft: !b.tekst.isEmpty),
               kop: b.tekst.isEmpty ? (traag ? L("Melo denkt na… dit duurt wat langer", "Melo is thinking… this is taking a bit longer", "Melo denkt nach… das dauert etwas länger") : L("Melo denkt na…", "Melo is thinking…", "Melo denkt nach…")) : L("Melo schrijft een antwoord…", "Melo is writing an answer…", "Melo schreibt eine Antwort…"))
      .onAppear { onthuld = 0 }
    } else {
      // Eerst waar Melo keek (23 nov, bord "Antwoord met bron"; Gedeeld/Stappen.swift): één regel, tik toont wat Melo bekeek.
      if !b.ik, klaar, let v = b.stappen, StappenRegels.toon(v) { MeloStappenKlaar(verslag: v, grootte: meeschalend(16)).padding(.bottom, Ruimte.bij) }   // 2 dec: "4 stappen · 6 s"
      if !b.fotos.isEmpty { FotoRij(fotos: b.fotos, beelden: b.beelden, brief: b.brief).padding(.bottom, Ruimte.bij) }
      else if !b.beelden.isEmpty { GevondenFotos(beelden: b.beelden).padding(.bottom, Ruimte.bij) }
#if MELO_ZOEKEN
      // Eén gerecht met de boodschappen (Recepten.antwoord, 1 nov): eerst de foto, dan de lijst.
      if eenGerecht { ReceptKaarten(recepten: b.recepten).functieTip(.recept, pijl: .bottom).padding(.bottom, Ruimte.bij) }
#endif
      Group {
        // Met een formule tekent rich.js het antwoord, net als in de extensie (Formules.swift); anders gewone tekst.
        // Een lijst met vetgedrukte kopjes (zonder formule): rijen met een lijn-icoon, zoals ChatGPT (Icoontjes.swift, 9 nov).
        if Icoontjes.heeft(b.tekst) && !Formule.zit(in: b.tekst) {
          TekstMetIcoontjes(tekst: b.tekst, grootte: meeschalend(17))
        } else if Formule.opmaak(in: b.tekst) {
          FormuleTekst(tekst: b.tekst, grootte: meeschalend(17), regel: meeschalend(23), taal: (b.taal ?? MeloTaal.nu).rawValue)
        } else if TekstMetTabel.heeft(b.tekst) {
          // Een tabel als echte tabel (TabelInChat.swift), zoals in ChatGPT.
          TekstMetTabel(tekst: b.tekst)
        } else {
          Text((try? AttributedString(markdown: b.tekst, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(b.tekst))
            .font(.system(size: meeschalend(17))).lineSpacing(3)
            .textRenderer(Onthul(voortgang: onthuld))
        }
      }
        .opacity(Formule.opmaak(in: b.tekst) || Icoontjes.heeft(b.tekst) || TekstMetTabel.heeft(b.tekst) ? min(1, onthuld * 3) : 1)
        .onAppear {
          // Net af (de puntjes stonden er nog): in ongeveer 0,5 tot 1,6 s in beeld. Een oud antwoord staat er meteen.
          guard onthuld < 1 else { return }
          withAnimation(minderBeweging ? nil : Beweging.loopt(min(1.6, 0.5 + Double(b.tekst.count) * 0.0025))) { onthuld = 1 }
        }
        // Melo lichtgrijs links (canvas v170); een tabel of formule blijft zonder ballon.
        .foregroundStyle(Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255))
        .padding(.horizontal, alsBallon ? 16 : 0).padding(.vertical, alsBallon ? 10 : 0)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(alsBallon ? Color(red: 0xF0 / 255, green: 0xF0 / 255, blue: 0xF2 / 255) : .clear))
        .padding(.trailing, alsBallon ? Ruimte.los : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        // Een contextmenu in plaats van tekstselectie: allebei willen ze lang drukken.
        .contextMenu {
          Button { UIPasteboard.general.string = b.tekst } label: { Label(L("Kopieer", "Copy", "Kopieren"), systemImage: "doc.on.doc") }
          if let meld {
            Button {
              open(meld) { gelukt in if !gelukt { UIPasteboard.general.string = b.tekst; geenMail = true } }
            } label: { Label(L("Meld dit antwoord", "Report this answer", "Diese Antwort melden"), systemImage: "flag") }
          }
        }
        .alert(L("Meld het via e-mail", "Report it by email", "Per E-Mail melden"), isPresented: $geenMail) {
          Button("OK") {}
        } message: {
          Text(L("Het antwoord staat op je klembord. Stuur het naar hello@kamelo.eu.", "The answer is on your clipboard. Send it to hello@kamelo.eu.", "Die Antwort ist in deiner Zwischenablage. Schick sie an hello@kamelo.eu."))
        }
        .accessibilityIdentifier("meloAntwoord")
        .task(id: klaar) {
          guard klaar, let vraag, verdeelVanModel == nil, Kaarten.misschienVerdelen(vraag) else { return }
          verdeelVanModel = await Kaarten.kies(vraag)
        }
      if let c = b.contact { ContactKaart(p: c).functieTip(.contact, pijl: .bottom).padding(.top, Ruimte.bij) }
      if klaar, let g = grafiek { GrafiekSchakelaar(g: g).padding(.top, Ruimte.bij) }
      // Kaarten (KaartenInChat.swift): een rekening verdelen, met schuifjes, tot op de cent.
      if klaar, let v = verdeel { VerdeelKaart(v: v).id(v).functieTip(.verdeel, pijl: .bottom).padding(.top, Ruimte.bij) }
      // Actiekaarten (App/ActieKaarten.swift): route, afspraken uit Agenda, en wat de connectors vonden.
      if let r = b.route { RouteKaart(r: r).functieTip(.route, pijl: .bottom).padding(.top, Ruimte.bij) }
      if let n = b.notitie { NotitieKaart(k: n).padding(.top, Ruimte.bij) }
      if let van = b.mailVan, klaar, !b.tekst.isEmpty { MailConceptKnop(g: MailAntwoordGegevens(van: van, onderwerp: b.mailOnderwerp, tekst: b.mailTekst)).padding(.top, Ruimte.bij) }
      if let naar = b.whatsappNaar, klaar, !b.tekst.isEmpty { WhatsAppConceptKnop(naam: naar, gesprek: b.whatsappGesprek).padding(.top, Ruimte.bij) }
      if b.meerFotos {
        Button { FotoBron.kiesMeer() } label: { KaartKnop.grijs(L("Kies meer foto's", "Choose more photos", "Mehr Fotos auswählen"), "photo.badge.plus") }
          .buttonStyle(.plain).padding(.top, Ruimte.bij).accessibilityIdentifier("kiesMeerFotos")
      }
      if !b.afspraken.isEmpty { AfspraakKaarten(afspraken: b.afspraken).functieTip(.afspraak, pijl: .bottom).padding(.top, Ruimte.bij) }
      if !b.links.isEmpty { LinkKaarten(links: b.links).padding(.top, Ruimte.bij) }
      if !b.nieuws.isEmpty { NieuwsKaarten(kaarten: b.nieuws).padding(.top, Ruimte.bij) }
      // Uit Mijn mappen (App/MijnMappenChat.swift): bestand en pagina, tik opent het.
      if !b.ik, !b.mappenBronnen.isEmpty { MappenBronRegel(bronnen: b.mappenBronnen).padding(.top, Ruimte.bij) }
#if MELO_ZOEKEN
      // Recepten en plekken (Recepten.swift, Plekken.swift): de kaarten tussen de zin en de knoppen.
      if !b.recepten.isEmpty && !eenGerecht { ReceptKaarten(recepten: b.recepten).functieTip(.recept, pijl: .bottom).padding(.top, Ruimte.bij) }
      // Twee of meer plekken: eerst genummerd op één kaart (KaartenInChat.swift), dan de kaarten met foto's.
      if !Kaarten.punten(b.plekken).isEmpty { PuntenKaart(plekken: Kaarten.punten(b.plekken)).padding(.top, Ruimte.bij) }
      if !b.plekken.isEmpty { PlekKaarten(plekken: b.plekken).functieTip(.plekken, pijl: .bottom).padding(.top, Ruimte.bij) }
#endif
      if !b.ritten.isEmpty { TreinKaart(ritten: b.ritten).functieTip(.trein, pijl: .bottom).padding(.top, Ruimte.bij) }
      if !b.reizen.isEmpty { ReisKaarten(kaarten: b.reizen).functieTip(.reis, pijl: .bottom).padding(.top, Ruimte.bij) }
      if let v = b.vlucht { VluchtKaart(stand: v).functieTip(.vlucht, pijl: .bottom).padding(.top, Ruimte.bij) }
      if !b.open.isEmpty { OpeningstijdenKaarten(plekken: b.open).functieTip(.open, pijl: .bottom).padding(.top, Ruimte.bij) }
      if let u = b.uitgeschreven { UitgeschrevenTekst(tekst: u).padding(.top, Ruimte.bij) }
      if klaar { AntwoordKnoppen(tekst: b.tekst, vraag: vraag, meld: meld, geenMail: $geenMail, opnieuw: opnieuw) }
    }
  }
}

/// Twee knoppen onder "Bedoel je vrijdag 27 november of vrijdag 4 december?" (8 nov). Zoals de knoppen onder een antwoord:
/// grijze capsules, de tekst in het blauw van Melo.
private struct DagKeuzes: View {
  let keuzes: [MeloKeuze]
  let kies: (MeloKeuze) -> Void
  var body: some View {
    HStack(spacing: Ruimte.bij) {
      ForEach(keuzes, id: \.self) { k in
        Button { kies(k) } label: {
          // Op één regel, ook als de eerste knop korter is ("Dinsdag 17 / november" brak, 9 nov). Te breed: kleiner, niet breken.
          Text(k.label).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
            .lineLimit(1).minimumScaleFactor(0.8).fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(Capsule().fill(Color(.secondarySystemBackground)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dagKeuze")
      }
    }
    .padding(.top, -6)
  }
}

/// Onder elk antwoord van Melo (28 okt: "kopieer, goed of slecht, geluid, deel, opnieuw etc"), zoals in ChatGPT en
/// Claude: Kopieer, goed, slecht, Lees voor, Deel, Opnieuw (alleen het laatste) en ⋯ met Meld dit antwoord.
private struct AntwoordKnoppen: View {
  let tekst: String
  var vraag: String? = nil
  @State private var fout = false
  let meld: URL?
  @Binding var geenMail: Bool
  let opnieuw: (() -> Void)?
  @ObservedObject private var oordelen = Oordelen.gedeeld
  @ObservedObject private var spraak = Spraak.gedeeld
  @Environment(\.openURL) private var open
  @State private var gekopieerd = false
  private var kaal: String { tekst.replacingOccurrences(of: "**", with: "") }
  /// Alleen onder het laatste antwoord (daar staat Opnieuw): anders stond dezelfde tip onder elk antwoord (App/FunctieTips.swift).
  private var tips: Bool { opnieuw != nil }

  var body: some View {
    let oordeel = oordelen.oordeel(tekst)
    // Simpel voor iedereen (20 nov, mockup "Grote knoppen"): twee knoppen met een woord erbij, minstens 44 punt, en de
    // rest (goed, slecht, delen, opnieuw, melden) onder ···. Eerst zes kleine grijze tekentjes zonder woord.
    HStack(spacing: 2) {
      pil(spraak.leest == tekst ? "stop.fill" : "speaker.wave.2",
          spraak.leest == tekst ? L("Stop", "Stop", "Stopp") : L("Lees voor", "Read aloud", "Vorlesen")) { spraak.leesHardop(tekst) }
        .functieTip(.voorlezen, pijl: .bottom, aan: tips)
      pil(gekopieerd ? "checkmark" : "doc.on.doc", gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer", "Copy", "Kopieren")) {
        UIPasteboard.general.string = kaal; gekopieerd = true
        Task { try? await Task.sleep(for: .seconds(1.5)); gekopieerd = false }
      }
      .functieTip(.kopieer, pijl: .bottom, aan: tips)
      Menu {
        Button { oordelen.zet(tekst, goed: true) } label: {
          Label(L("Goed antwoord", "Good answer", "Gute Antwort"), systemImage: oordeel == true ? "hand.thumbsup.fill" : "hand.thumbsup")
        }
        Button {
          // 👎: vragen wat er niet klopte (Lessen.swift, FoutVenster). Nog een keer: duimpje en les weer weg.
          let was = oordeel == false
          oordelen.zet(tekst, goed: false)
          if was { Lessen.gedeeld.vergeet(fout: tekst) } else if vraag != nil { fout = true }
        } label: {
          Label(L("Slecht antwoord", "Bad answer", "Schlechte Antwort"), systemImage: oordeel == false ? "hand.thumbsdown.fill" : "hand.thumbsdown")
        }
        ShareLink(item: kaal) { Label(L("Deel", "Share", "Teilen"), systemImage: "square.and.arrow.up") }
        if let opnieuw { Button(action: opnieuw) { Label(L("Opnieuw", "Retry", "Nochmal"), systemImage: "arrow.clockwise") } }
        if let meld {
          Button { open(meld) { gelukt in if !gelukt { UIPasteboard.general.string = tekst; geenMail = true } } } label: {
            Label(L("Meld dit antwoord", "Report this answer", "Diese Antwort melden"), systemImage: "flag")
          }
        }
      } label: {
        Image(systemName: "ellipsis").font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
          .frame(width: 36, height: 36).contentShape(Rectangle())
      }
      .accessibilityLabel(L("Meer", "More", "Mehr"))
      .functieTip(.duim, pijl: .bottom, aan: tips)
    }
    .buttonStyle(.plain)
    .padding(.top, Ruimte.bij)
    .sensoryFeedback(.selection, trigger: oordeel)
    .sheet(isPresented: $fout) {
      FoutVenster(vraag: vraag ?? "", antwoord: tekst).presentationDetents([.medium, .large])
    }
  }

  private func pil(_ icoon: String, _ naam: String, doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      // Canvas v133: klein, alleen een grijs icoon; de naam blijft voor VoiceOver.
      Image(systemName: icoon).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
        .frame(width: 36, height: 36).contentShape(Rectangle())
    }
    .accessibilityLabel(naam)
  }
}

/// Het antwoord in beeld laten komen (5 nov): letter voor letter, snel achter elkaar, van onzichtbaar en iets lager naar
/// zijn plek. `voortgang` 0 is niets, 1 is alles. Zoals Onthul in Melo voor Mac (App.swift).
struct Onthul: TextRenderer, Animatable {
  var voortgang: Double
  var animatableData: Double { get { voortgang } set { voortgang = newValue } }
  func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
    guard voortgang < 1 else { for regel in layout { ctx.draw(regel) }; return }
    let stukjes = layout.flatMap { $0 }.flatMap { $0 }
    let n = Double(max(1, stukjes.count)), staart = 0.25
    for (i, stukje) in stukjes.enumerated() {
      let begin = Double(i) / n * (1 - staart)
      let o = min(1, max(0, (voortgang - begin) / staart))
      guard o > 0 else { continue }
      var c = ctx
      c.opacity = o
      c.translateBy(x: 0, y: (1 - o) * 4)
      c.draw(stukje)
    }
  }
}

/// Het invoerveld onderaan. Een eigen weergave: een toets tekent alleen dit veld opnieuw, niet de berichten erboven.
private struct InvoerVeld: View {
  /// Een zwart rondje met een vierkantje, zoals ChatGPT: stopt het antwoord dat Melo nu schrijft.
  private func stopKnop(_ stop: @escaping () -> Void) -> some View {
    Button(action: stop) {
      Image(systemName: "stop.fill").font(.system(size: meeschalend(15), weight: .bold))
        .foregroundStyle(Color(.systemBackground))
        .frame(width: 40, height: 40)
        .background(Circle().fill(Color.primary)).frame(width: 48, height: 48).contentShape(Circle())
    }
    .buttonStyle(.plain)
    .padding(.trailing, 4).padding(.bottom, 4)
    .accessibilityLabel(L("Stop het antwoord", "Stop the answer", "Antwort stoppen"))
    .accessibilityIdentifier("stopAntwoord")
  }
  @ObservedObject var veld: VeldTekst
  @ObservedObject var bijlage: Bijlage
  var focus: FocusState<Bool>.Binding
  let kan: Bool, bezig: Bool
  /// Een leeg gesprek: de kaart staat los boven de balk. Sinds 29 okt ziet de balk eruit als die in een gesprek (zoals
  /// ChatGPT: grijs vlak, zwarte verstuurknop); de bol, de schaduw en het blauwe verloop zijn weg.
  var rond = false
  let plek: String
  /// Terwijl Melo schrijft: een stopknop op de plek van de verstuurpijl (8 nov; ontbrak, iPhone-toets 5 nov).
  var stop: (() -> Void)? = nil
  let stuur: (String) -> Void
  /// De eerste letter in een leeg veld: Chat laat het model alvast laden (Gesprek.voorverwarm).
  var opTypen: () -> Void = {}
  /// De golf: het spraakgesprek starten (App/Spraakgesprek.swift).
  var gesprek: () -> Void = {}
  @EnvironmentObject private var vormStand: VormStand
  @ObservedObject private var opener = VraagOpener.gedeeld
  @ObservedObject private var praatGesprek = Spraakgesprek.gedeeld
  /// De microfoon (Gedeeld/Spraak.swift): zolang hij luistert geen golf ernaast.
  @ObservedObject private var spraak = Spraak.gedeeld

  var body: some View {
    Group {
      // Het spraakgesprek: de balk van het gesprek op de plek van de invoer. Een typkaart blijft erboven staan, zodat je erop
      // kunt tikken (de simulatorproef van 8 nov liet zien dat hij anders onzichtbaar onder de balk verdween).
      if praatGesprek.stand != .uit {
        VStack(spacing: 0) {
          if vormStand.vorm != nil { losseKaart.padding(.bottom, 4) }
          GesprekBalk()
        }
        .transition(.opacity)
      } else if rond {
        // De kaart staat boven de balk, als eigen kaart (28 okt: "kak strak" met de kaart in de balk): de balk blijft
        // één nette ronde regel, de kaart heeft zijn eigen rand.
        VStack(spacing: 8) { losseKaart; VStack(spacing: 0) { LangeTekstRij(veld: veld).padding(.horizontal, 16); balk } }
      } else { veldMetKnop }
    }
      // De zorgcheck, wekker en NS gaan met de kaart mee (VormStand.tekst): bij lange tekst ontdubbeld en buiten de hoofddraad
      // (2 dec, Invoerrust: per toets kostte dit 3,9 s bij 100.000 tekens).
      .onChange(of: veld.tekst) { oud, t in veld.merk(oud: oud, nieuw: t); vormStand.tekst(t, uit: !kan || bijlage.heeftIets, uitBij: VeldTekst.geenKaart) }
      .onChange(of: veld.tekst.isEmpty) { _, leeg in if !leeg, kan { opTypen() } }
      .onChange(of: bijlage.heeftIets) { _, b in vormStand.tekst(veld.tekst, uit: !kan || b) }
      // Meteen luisteren, zodra Melo kan (proefvlag -praat; de ingang PraatMeloIntent is weg sinds 3 dec, alleen Vraag Melo bleef).
      .onChange(of: opener.praat, initial: true) { _, _ in praatAlsGevraagd() }
      .onChange(of: kan) { _, _ in praatAlsGevraagd() }
      .animation(Beweging.groei, value: vormStand.vorm?.soort)
      .animation(Beweging.groei, value: vormStand.vorm == nil)
      .animation(Beweging.groei, value: vormStand.palet)
  }

  /// De kaart onder de tekst (of "/": de soorten).
  @ViewBuilder private var vormDeel: some View {
    if vormStand.palet {
      VormPalet { t in veld.tekst = t; focus.wrappedValue = true }
        .padding(.horizontal, 8).padding(.bottom, 8)
        .transition(.opacity)
    } else if let v = vormStand.vorm {
      VormKaart(vorm: v, bezig: bezig,
                voegToe: { stuur(veld.tekst) },
                vraagMelo: { vormStand.naarMelo = true; stuur(veld.tekst) },
                leeg: { veld.tekst = ""; vormStand.leeg() },
                zetVast: { vormStand.zetVast() },
                kiesAgenda: { vormStand.kiesAgenda($0) })
        .environment(\.kaartTaal, vormStand.taal)
        .padding(.horizontal, 8).padding(.bottom, 8)
        .transition(Beweging.komt(.opacity.combined(with: .scale(scale: 0.98, anchor: .top))))
    }
  }

  @ViewBuilder private var losseKaart: some View {
    if vormStand.palet || vormStand.vorm != nil {
      vormDeel
        .padding(.top, 8)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(.systemBackground))
          .shadow(color: .black.opacity(0.06), radius: 12, y: 4))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.primary.opacity(0.1)).allowsHitTesting(false))
        .padding(.horizontal, 12)
    }
  }

  /// "Praat met Melo" (sinds 3 dec alleen nog de proefvlag -praat; de actieknop start Vraag Melo): sinds 8 nov (keuze 3 van de maker) het
  /// doorlopende gesprek (App/Spraakgesprek.swift), zoals een tik op de golf. Melo luistert, antwoordt hardop en luistert weer.
  /// Een kaart wacht op een gesproken "ja" of een tik: praten zet nooit vanzelf iets in je agenda. "Vraag Melo" blijft één vraag.
  private func praatAlsGevraagd() {
    guard opener.praat, kan, !bezig, !Spraak.gedeeld.luistert, !Spraak.gedeeld.start else { return }
    opener.praat = false
    focus.wrappedValue = false
    gesprek()
  }

  /// Klaar met praten. Met de microfoonknop staat de tekst in het veld en verstuur je zelf (5 nov, TestFlight-tester: "maybe
  /// make it so it doesn't automatically send the message"). Bij "Praat met Melo" (achterkant, actieknop: zonder handen) gaat
  /// het nog wel meteen weg, tenzij er een kaart staat.
  private func naSpraak(stuurt: Bool = false) {
    vormStand.tekst(veld.tekst, uit: !kan || bijlage.heeftIets || MeloRegels.zorgNodig(veld.tekst) || Wekker.gaatOver(veld.tekst) || NS.gaatVoor(veld.tekst))
    if vormStand.vorm?.zeker == true || !stuurt { return }
    stuur(veld.tekst)
  }

  private var leeg: Bool { Invoerrust.leeg(veld.tekst) && !bijlage.heeftIets }

  /// Een leeg veld: op de plek van de pijl de golf, zoals bij ChatGPT. Eén tik en je praat met Melo zonder te tikken.
  private var golf: some View {
    Button { focus.wrappedValue = false; gesprek() } label: {
      // 29 nov (canvas v106): een ronde zwarte knop met alleen het golfje (was de orb van 23 nov).
      Image(systemName: "waveform").font(.system(size: meeschalend(17), weight: .semibold))
        .foregroundStyle(Color(.systemBackground))
        .frame(width: 40, height: 40).background(Circle().fill(Color.primary))
        .frame(width: 48, height: 48).contentShape(Circle())
    }
    .buttonStyle(KaalKnop())
    .functieTip(.praat, pijl: .bottom)
    .rondleidingDoel(.praat)
    .padding(.trailing, 4).padding(.bottom, 4)
    .accessibilityLabel(L("Praat met Melo", "Talk with Melo", "Mit Melo sprechen"))
    .accessibilityHint(L("Melo luistert, antwoordt hardop en luistert weer. Je stem wordt op deze iPhone omgezet naar tekst.", "Melo listens, answers out loud and listens again. Your voice is turned into text on this iPhone.", "Melo hört zu, antwortet laut und hört wieder zu. Deine Stimme wird auf diesem iPhone in Text umgewandelt."))
    .accessibilityIdentifier("gesprekStart")
  }

  private var balk: some View {
    let actief = !leeg && !bezig && kan
    return HStack(alignment: .bottom, spacing: 2) {
      BijlageKnop(bijlage: bijlage, kan: kan && !bezig)
        .meloTip(PlusTip(), pijl: .bottom)   // eerste start (App/Tips.swift)
        .rondleidingDoel(.plus)
        .frame(minHeight: 48).padding(.leading, 8).padding(.bottom, 4)
      TextField(veld.kop == nil ? plek : VeldTekst.vraagPlek, text: $veld.staart, axis: .vertical)
        .id(veld.versie)
        .focused(focus).lineLimit(1...5).font(.system(size: meeschalend(17)))
        // Zonder dit groeide het veld niet mee: bij twee regels zag je alleen de laatste (28 okt, "boodschappen: eieren," weg).
        .fixedSize(horizontal: false, vertical: true)
        .submitLabel(.send).onSubmit { stuur(veld.tekst) }
        .padding(.trailing, 8).padding(.vertical, 16).frame(minHeight: 56)
        .disabled(!kan)
        .accessibilityIdentifier("veld")
        // Met een toetsenbord aan de iPhone: Esc maakt leeg, Tab zet een vage kaart vast.
        .onKeyPress(.escape) { guard vormStand.vorm != nil || vormStand.palet else { return .ignored }; veld.tekst = ""; vormStand.leeg(); return .handled }
        .onKeyPress(.tab) { guard let v = vormStand.vorm, !v.zeker else { return .ignored }; vormStand.zetVast(); return .handled }
      // Geen losse microfoon meer naast de golf (10 nov: "er staan 2x dicteer teken. doe de microfoon weg"): praten gaat
      // via de golf (het spraakgesprek), dicteren in het veld via het toetsenbord van iOS.
      if let stop { stopKnop(stop) } else if leeg && !bezig && kan && !spraak.luistert && !spraak.start { golf } else {
      Button { stuur(veld.tekst) } label: {
        Image(systemName: "arrow.up").font(.system(size: meeschalend(16), weight: .bold))
          .foregroundStyle(Color(.systemBackground))
          .frame(width: 40, height: 40)
          .background(Circle().fill(Color.primary.opacity(actief ? 1 : 0.2))).frame(width: 48, height: 48).contentShape(Circle())
      }
      .buttonStyle(.plain).disabled(!actief || bijlage.leest)
      .padding(.trailing, 4).padding(.bottom, 4)
      .accessibilityLabel(L("Verstuur", "Send", "Senden"))
      }
    }
    .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(MeloKleur.vlak)
      .onTapGesture { if kan { focus.wrappedValue = true } })
    .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
    .opacity(kan ? 1 : 0.6)
  }

  private var veldMetKnop: some View {
    // Met een afbeelding mag het veld leeg zijn: dan vraagt Melo "Wat staat hierop?".
    VStack(alignment: .leading, spacing: 0) {
    vormDeel.padding(.top, 10).padding(.horizontal, 4)
    LangeTekstRij(veld: veld)   // App/VeldTekst.swift: lange tekst als één regel (2 dec)
    // Tekst uit een link, Siri of Delen (28 nov, Veldinvoer): dat staat erboven.
    if let r = veld.herkomst.regel {
      Text(r).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.top, 8)
        .accessibilityIdentifier("veldVanBuiten")
    }
    HStack(alignment: .bottom, spacing: 2) {
      BijlageKnop(bijlage: bijlage, kan: kan && !bezig)
        .frame(minHeight: 48).padding(.leading, 8).padding(.bottom, 4)
      TextField(veld.kop == nil ? plek : VeldTekst.vraagPlek, text: $veld.staart, axis: .vertical)
        .id(veld.versie)
        .focused(focus).lineLimit(1...5).font(.system(size: meeschalend(17)))
        .submitLabel(.send).onSubmit { stuur(veld.tekst) }
        .padding(.trailing, 8).padding(.vertical, 16).frame(minHeight: 56)
        .disabled(!kan)
        .accessibilityIdentifier("veld")
        // Met een toetsenbord aan de iPhone: Esc maakt leeg, Tab zet een vage kaart vast.
        .onKeyPress(.escape) { guard vormStand.vorm != nil || vormStand.palet else { return .ignored }; veld.tekst = ""; vormStand.leeg(); return .handled }
        .onKeyPress(.tab) { guard let v = vormStand.vorm, !v.zeker else { return .ignored }; vormStand.zetVast(); return .handled }
      // Geen losse microfoon meer naast de golf (10 nov: "er staan 2x dicteer teken. doe de microfoon weg"): praten gaat
      // via de golf (het spraakgesprek), dicteren in het veld via het toetsenbord van iOS.
      if let stop { stopKnop(stop) } else if leeg && !bezig && kan && !spraak.luistert && !spraak.start { golf } else {
      Button { stuur(veld.tekst) } label: {
        Image(systemName: "arrow.up").font(.system(size: meeschalend(16), weight: .bold))
          .foregroundStyle(Color(.systemBackground))
          .frame(width: 40, height: 40)
          .background(Circle().fill(Color.primary.opacity(leeg || bezig ? 0.2 : 1))).frame(width: 48, height: 48).contentShape(Circle())
      }
      .buttonStyle(.plain).disabled(leeg || bezig || !kan || bijlage.leest)
      .padding(.trailing, 4).padding(.bottom, 4)
      .accessibilityLabel(L("Verstuur", "Send", "Senden"))
      }
    }
    }
    // Een tik op de rand van het vak (naast de tekstregel) opent ook het toetsenbord. Alleen op de achtergrond, zodat het
    // tekstveld zelf zijn eigen tik houdt.
    .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(MeloKleur.vlak)
      .onTapGesture { if kan { focus.wrappedValue = true } })
    .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
    .opacity(kan ? 1 : 0.6)
  }
}

/// De uitgeschreven opname onder het antwoord (Gedeeld/Opname.swift): dicht, één tik om te lezen, en te kopiëren.
private struct UitgeschrevenTekst: View {
  let tekst: String
  @State private var open = false
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      Button { withAnimation(Beweging.groei) { open.toggle() } } label: {
        Label(L("Uitgeschreven tekst", "Transcript", "Abschrift"), systemImage: open ? "chevron.down" : "chevron.right")
          .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("uitgeschreven")
      if open {
        Text(tekst).font(.system(size: meeschalend(15))).foregroundStyle(.primary).textSelection(.enabled)
          .padding(Ruimte.groep).frame(maxWidth: .infinity, alignment: .leading)
          .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(.secondarySystemBackground)))
        Button { UIPasteboard.general.string = tekst } label: { Label(L("Kopieer", "Copy", "Kopieren"), systemImage: "doc.on.doc").font(.system(size: meeschalend(14), weight: .medium)) }
      }
    }
  }
}

/// Apple Intelligence kan op dit toestel maar staat uit (of wordt opgehaald): één kaart zoals die van Sana, kaal zoals ChatGPT
/// (31 okt: "maak dit mooi"). Een app mag niet rechtstreeks naar die pagina in Instellingen; de knop opent Instellingen
/// bij Melo, de regel eronder zegt de weg.
private struct ZetAppleAan: View {
  let laden: Bool
  var body: some View {
    VStack(spacing: 0) {
      MeloLogo(grootte: 64).padding(.bottom, Ruimte.groep)
      Text(laden ? L("Bijna klaar", "Almost ready", "Fast fertig") : L("Zet Apple Intelligence aan", "Turn on Apple Intelligence", "Schalte Apple Intelligence ein"))
        .font(.system(size: meeschalend(22), weight: .semibold)).multilineTextAlignment(.center)
      Text(L("Dan beantwoordt Melo je vragen, gewoon op je iPhone.", "Then Melo answers your questions, right on your iPhone.", "Dann beantwortet Melo deine Fragen, direkt auf deinem iPhone."))
        .font(.system(size: meeschalend(16))).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.top, Ruimte.tegen)
      if laden {
        HStack(spacing: Ruimte.bij) {
          ProgressView()
          Text(L("Je iPhone haalt Apple Intelligence op…", "Your iPhone is downloading Apple Intelligence…", "Dein iPhone lädt Apple Intelligence…"))
            .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
        }
        .frame(height: 52).padding(.top, Ruimte.sectie)
      } else {
        Button {
          if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        } label: {
          Text(L("Open Instellingen", "Open Settings", "Einstellungen öffnen"))
            .font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(Color(.systemBackground))
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(Capsule().fill(Color.primary))
        }
        .buttonStyle(.plain).padding(.top, Ruimte.sectie)
        Text(L("Instellingen › Apple Intelligence en Siri\nDaarna even wachten tot je iPhone hem heeft opgehaald",
               "Settings › Apple Intelligence & Siri\nThen wait a bit while your iPhone downloads it",
               "Einstellungen › Apple Intelligence & Siri\nDanach kurz warten, bis dein iPhone sie geladen hat"))
          .font(.system(size: meeschalend(15))).foregroundStyle(.tertiary).multilineTextAlignment(.center).padding(.top, Ruimte.bij)
      }
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: 420)
    .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color(.separator).opacity(0.6), lineWidth: 0.5))
    .animation(Beweging.groei, value: laden)
  }
}

/// Na 👎 (31 okt: "dat dit model leert van zijn eigen fouten … en dat als er een fout antwoord wordt gegeven iemand een
/// optie heeft om hierover een mail te sturen"). Onthoud dit: de les blijft op deze iPhone (Lessen.swift) en gaat bij een
/// vergelijkbare vraag mee. Mail naar Kamelo: Mail opent met je vraag, het antwoord en je verbetering; jij verstuurt.
private struct FoutVenster: View {
  let vraag: String
  let antwoord: String
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var open
  @State private var goed = ""
  @State private var geenMail = false
  @FocusState private var focus: Bool

  private var mail: URL? {
    var u = URLComponents()
    u.scheme = "mailto"; u.path = "hello@kamelo.eu"
    let ai = AIStand.nu == .klaar ? "Apple Intelligence" : KleinModel.naam
    let versie = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") + " (" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") + ")"
    let tekst = L("Dit antwoord van Melo klopte niet.", "This answer from Melo was wrong.", "Diese Antwort von Melo war falsch.")
      + "\n\n— " + L("Mijn vraag", "My question", "Meine Frage") + " —\n" + vraag
      + "\n\n— " + L("Antwoord van Melo", "Melo's answer", "Antwort von Melo") + " —\n" + antwoord
      + "\n\n— " + L("Wat het had moeten zijn", "What it should have been", "Was es hätte sein sollen") + " —\n" + (goed.isEmpty ? "-" : goed)
      + "\n\nMelo \(versie), \(ai)"
    u.queryItems = [URLQueryItem(name: "subject", value: L("Fout antwoord van Melo", "Wrong answer from Melo", "Falsche Antwort von Melo")), URLQueryItem(name: "body", value: tekst)]
    return u.url
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      Text(L("Wat klopte er niet", "What was wrong", "Was stimmte nicht")).font(.system(size: meeschalend(22), weight: .semibold))
      TextField(L("Wat had Melo moeten zeggen? Mag leeg.", "What should Melo have said? Optional.", "Was hätte Melo sagen sollen? Optional."), text: $goed, axis: .vertical)
        .lineLimit(3...6).focused($focus)
        .padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground)))
      Button {
        Lessen.gedeeld.onthoud(vraag: vraag, fout: antwoord, goed: goed)
        dismiss()
      } label: {
        // Vaste kleuren: in het glazen venster werd Color.primary doorschijnend grijs, alsof de knop uit stond.
        Text(L("Onthoud dit", "Remember this", "Merk dir das")).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(uiColor: .systemBackground))
          .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color(uiColor: .label)))
      }
      .buttonStyle(.plain).accessibilityIdentifier("foutOnthoud")
      Button {
        Lessen.gedeeld.onthoud(vraag: vraag, fout: antwoord, goed: goed)
        if let mail { open(mail) { gelukt in if gelukt { dismiss() } else { geenMail = true } } }
      } label: {
        Label(L("Mail naar Kamelo", "Email Kamelo", "An Kamelo mailen"), systemImage: "envelope")
          .font(.system(size: meeschalend(16))).frame(maxWidth: .infinity).frame(height: 44)
      }
      .buttonStyle(RandKnop()).accessibilityIdentifier("foutMail")
      Label(L("Melo onthoudt dit alleen op deze iPhone. In de mail staan je vraag en dit antwoord; je ziet alles voordat je verstuurt.",
              "Melo only remembers this on this iPhone. The email contains your question and this answer; you see everything before you send.",
              "Melo merkt sich das nur auf diesem iPhone. In der Mail stehen deine Frage und diese Antwort; du siehst alles, bevor du sendest."),
            systemImage: "lock.fill")
        .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.sectie)
    .onAppear { focus = true }
    .alert(L("Geen Mail op deze iPhone", "No Mail on this iPhone", "Keine Mail auf diesem iPhone"), isPresented: $geenMail) {
      Button("OK") { dismiss() }
    } message: {
      Text(L("Stuur je melding naar hello@kamelo.eu. De les is wel onthouden.", "Send your report to hello@kamelo.eu. The lesson is remembered.", "Schick deine Meldung an hello@kamelo.eu. Die Lektion ist gespeichert."))
    }
  }
}

private extension String { var nilAlsLeeg: String? { isEmpty ? nil : self } }

// MARK: het spraakgesprek (af-spraak, 8 nov 2026)

/// De chat als oor en mond van het spraakgesprek (App/Spraakgesprek.swift). Wat je zegt, gaat door dezelfde stuur als wat je
/// typt; een kaart wacht op jouw tik of een gesproken ja of nee.
extension Chat {
  /// Vragen gaan door stuur, kaarten wachten op ja of nee (gesprekStuur, gesprekKaart). Apart van de lange rij in `inhoud`
  /// (anders kon de compiler die niet meer aan).
  fileprivate func metGesprek<V: View>(_ v: V) -> some View {
    v.onAppear { koppelGesprek() }
      // Tik op de orb in de eerste start (23 nov): de eerste start gaat dicht, dan begint hier meteen het spraakgesprek.
      .onReceive(NotificationCenter.default.publisher(for: .meloPraatNu)) { _ in
        Task { try? await Task.sleep(for: .milliseconds(700)); startGesprek() }
      }
      .onChange(of: planner.voorstel == nil) { _, weg in if weg { kaartWeg() } }
      .onChange(of: huis.voorstel == nil) { _, weg in if weg { kaartWeg() } }
      .onChange(of: vormStand.vorm == nil) { _, weg in if weg { kaartWeg() } }
      // Scherm op slot of Melo weg (af-schermuit, 8 nov): het gesprek loopt door (UIBackgroundModes audio). Stoppen met een
      // gesproken zin met het kleine model (MLX: de GPU is in de achtergrond dicht) of als er een mail klaarstaat die je zelf
      // moet versturen (docs/melo-ios/SPRAAK-SCHERM-UIT.md).
      .onChange(of: fase) { _, f in
        if f == .background, praatGesprek.stand != .uit { praatGesprek.achtergrond(kleinModel: opKlein, tikNodig: mailer.voorstel != nil) }
      }
      // Zolang je met Melo praat, gaan afspraken en herinneringen meteen erin (Meteen, 11 nov): geen gesproken ja meer.
      .onChange(of: praatGesprek.stand == .uit, initial: true) { _, uit in planner.meteen = !uit }
  }

  fileprivate func koppelGesprek() {
    praatGesprek.stuur = { t, b in gesprekStuur(t, b) }
    praatGesprek.kaart = { ja, b in Task { @MainActor in gesprekKaart(ja, b) } }
#if DEBUG
    // -gesprekProef: het gesprek begint vanzelf zodra Melo kan antwoorden (Spraakgesprek.proefPraat).
    // Met -praat erbij start "Praat met Melo" het gesprek (keuze 3, 8 nov): dan hier niet ook nog.
    if Spraakgesprek.proef != nil, !Proef.args.contains("-praat"), praatGesprek.stand == .uit {
      Task {
        while !kan { try? await Task.sleep(for: .milliseconds(200)) }
        try? await Task.sleep(for: .seconds(1.5))
        Proef.foto("gesprek-00-golf")
        startGesprek()
      }
    }
#endif
  }

  fileprivate func startGesprek() {
    guard kanStraks else { return }
    focus = false
    praatGesprek.start()
  }

  fileprivate func kaartWeg() {
    if praatGesprek.wachtOpKaart { praatGesprek.kaartWeg() }
  }

  /// Een gesproken vraag. Zoals naSpraak(stuurt: true). Een zekere typkaart (afspraak, herinnering, lijst) gaat sinds 11 nov
  /// meteen erin, zonder gesproken ja (Meteen; "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt").
  /// Melo zegt wat erin staat en "Klopt het niet? Zeg terug."; "terug" draait het laatste terug.
  fileprivate func gesprekStuur(_ t: String, _ b: Int) {
    let bekend = Set(gesprek.berichten.map(\.id))
    if Meteen.wilTerug(t) {
      Task {
        let zin: String
        if let id = Meteen.laatste() { zin = Meteen.teruggedraaid(await Meteen.draaiTerug(id, toestemming: Poort.naTik(Meteen.terugHandeling(id)))) } else { zin = Ingang.nietsTerug }
        withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), MeloBericht(ik: false, tekst: zin)] }
        praatGesprek.antwoord(beurt: b, tekst: zin)
      }
      return
    }
    veld.tekst = t
    vormStand.tekst(t, uit: !kan || bijlage.heeftIets || MeloRegels.zorgNodig(t) || Wekker.gaatOver(t) || NS.gaatVoor(t))
    vormStand.naarMelo = false
    // Gesproken: jouw eigen woorden (startpoort), ook al zet de app ze in één keer in het veld.
    Startpoort.$beurt.withValue(.gesproken(t)) { stuur(t) }
    volgAntwoord(b, bekend: bekend)
  }

  /// Ja of nee op de kaart die er staat: precies wat de knoppen doen. Een mail of bericht komt hier nooit (Spreekbeurt.Kaart).
  fileprivate func gesprekKaart(_ ja: Bool, _ b: Int) {
    let bekend = Set(gesprek.berichten.map(\.id))
    let laatste = gesprek.berichten.last(where: { !$0.ik })?.id
    if let p = planner.voorstel {
      planner.antwoord(ja ? p : nil)
      volgAntwoord(b, bekend: bekend, ook: laatste)
    } else if huis.voorstel != nil {
      huis.antwoord(ja)
      volgAntwoord(b, bekend: bekend, ook: laatste)
    } else if let v = vormStand.vorm, v.zeker {
      if ja { stuur(veld.tekst); volgAntwoord(b, bekend: bekend) }
      else { veld.tekst = ""; vormStand.leeg(); praatGesprek.antwoord(beurt: b, tekst: Spraakgesprek.nietGedaan) }
    } else {
      // De kaart is er niet meer (intussen getikt): niets doen.
      praatGesprek.antwoord(beurt: b, tekst: "")
    }
  }

  /// Wacht tot het antwoord op deze beurt er staat (nieuw bericht van Melo, of `ook` bijgewerkt) en Melo klaar is, of tot er een
  /// kaart wacht. Niets verstuurd (de chat nam de vraag niet aan): dat zegt Melo.
  fileprivate func volgAntwoord(_ b: Int, bekend: Set<UUID>, ook: UUID? = nil) {
    let mailVoor = mailer.voorstel
    Task {
      let begin = Date()
      var vorige: (UUID, String)?
      while true {
        try? await Task.sleep(for: .milliseconds(150))
        guard praatGesprek.stand == .denkt, praatGesprek.beurtNu == b else { return }
        if let p = planner.voorstel {
          let wat = p.map { $0.titel + ", " + Self.gesproken($0.begin, metTijd: $0.metTijd) }.joined(separator: ". ")
          praatGesprek.antwoord(beurt: b, tekst: Spraakgesprek.kaartVraag(wat), kaart: .janee); return
        }
        if let v = huis.voorstel { praatGesprek.antwoord(beurt: b, tekst: Spraakgesprek.kaartVraag(v.titel), kaart: .janee); return }
        if let m = mailer.voorstel, m != mailVoor { praatGesprek.antwoord(beurt: b, tekst: Spraakgesprek.mailKlaar, kaart: .alleenTik); return }
        let rustig = !gesprek.bezig && wachtVraag == nil && !bijlage.leest && !wachtOpModel
        let nieuw = gesprek.berichten.last { !$0.ik && (!bekend.contains($0.id) || $0.id == ook) }
        if rustig, let n = nieuw, !n.tekst.isEmpty, n.tekst != FotoZoek.bezig {
          // Twee keer achter elkaar dezelfde tekst: af (een zin die de app nog bijwerkt, wacht even).
          if let v = vorige, v.0 == n.id, v.1 == n.tekst { praatGesprek.antwoord(beurt: b, tekst: gezegd(n)); return }
          vorige = (n.id, n.tekst)
          continue
        }
        let vraagStaat = gesprek.berichten.contains { $0.ik && !bekend.contains($0.id) }
        if rustig, nieuw == nil, ook == nil, !vraagStaat, Date().timeIntervalSince(begin) > 2.5 {
          praatGesprek.nietVerstuurd(beurt: b); return
        }
      }
    }
  }

  /// Wat Melo hardop zegt bij een antwoord. Meteen gezet: ook "Je hebt dan al …" en "Klopt het niet? Zeg terug."
  fileprivate func gezegd(_ n: MeloBericht) -> String {
    guard terugBij[n.id] != nil else { return n.tekst }
    let bots = (klaarBij[n.id] ?? []).map(\.botsing).filter { !$0.isEmpty }.map { $0 + "." }
    return ([n.tekst] + bots + [Meteen.zegTerug]).joined(separator: " ")
  }

  /// "dinsdag 11 november om 09:00": om voor te lezen (de kaart schrijft "di 11 nov, 09:00").
  fileprivate static func gesproken(_ d: Date, metTijd: Bool) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale
    f.dateFormat = "EEEE d MMMM"
    let dag = f.string(from: d)
    guard metTijd else { return dag }
    f.dateFormat = "HH:mm"
    return dag + L(" om ", " at ", " um ") + f.string(from: d)
  }
  fileprivate static func gesproken(_ v: Vorm) -> String {
    var s = v.soort.naam + ": " + v.titel
    if let b = v.begin { s += ", " + gesproken(b, metTijd: true) } else if let d = v.dag { s += ", " + gesproken(d, metTijd: false) }
    if !v.items.isEmpty { s += ": " + v.items.joined(separator: ", ") }
    return s
  }
}

extension NS {
  /// Een treinvraag die NS beantwoordt (Chat.stuur, "NS eerst"): dan geen typkaart. "Train from Utrecht to Amsterdam tomorrow
  /// at 9" werd een zekere afspraak "Train from Utrecht to Amsterdam" in Agenda en kwam nooit bij NS (simulator, 8 nov).
  /// Noem je de agenda of zeg je "herinner me", dan blijft het een kaart.
  static func gaatVoor(_ t: String) -> Bool {
    guard ConnectorDienst.ns.aan, Reizen.herken(t) == nil, !Vormen.wilErin(t), case .reis? = herken(t) else { return false }
    return true
  }
}


/// Een regel op het scherm zonder chat (Chat.protect): gekleurd icoon, titel met één korte regel, rechts een stand of knop.
private struct GeenChatRij<Rechts: View>: View {
  let icoon: String
  let kleur: Color
  let titel: String
  let regel: String
  @ViewBuilder let rechts: Rechts
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      Image(systemName: icoon).font(.system(size: meeschalend(16, tot: 1.3), weight: .semibold)).foregroundStyle(.white)
        .frame(width: 32, height: 32).background(kleur, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(titel).font(.system(size: meeschalend(16), weight: .semibold))
        Text(regel).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      rechts
    }
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .accessibilityElement(children: .combine)
  }
}

// MARK: - Herinneringen als heen-en-weer (17 nov 2026)

/// Melo vroeg iets over een herinnering die er al staat; dit gebeurt pas na de tik op de keuze.
enum HerinnerBevestig: Equatable {
  case weg(id: String, titel: String)
  case verzet(id: String, titel: String, naar: Date)
  /// Net weggehaald: "Zet terug" zet hem er weer in.
  case terug(titel: String, moment: Date?)
}
struct LaatsteHerinnering: Equatable { var id: String?; var titel: String; var begin: Date }

extension Chat {
  static func melo(_ tekst: String, keuzes: [MeloKeuze] = []) -> MeloBericht {
    var b = MeloBericht(ik: false, tekst: tekst); b.keuzes = keuzes; return b
  }

  static var keuzeJa: (weg: String, verzet: String, terug: String, nee: String) {
    (L("Haal weg", "Remove", "Entfernen"), L("Verzet", "Move", "Verschieben"), L("Zet terug", "Put back", "Zurücklegen"), L("Laat staan", "Keep it", "Behalten"))
  }

  /// True: dit was een herinneringsbeurt en is afgehandeld. False: de gewone route.
  func herinnerRoute(_ t: String) -> Bool {
    guard !t.isEmpty else { return false }
    let nu = Date()
    // 1. Een keuze na "Weghalen?" / "Verzetten?" / "Zet terug".
    if let b = herinnerBevestig {
      herinnerBevestig = nil
      wisKeuzes()
      let j = Self.keuzeJa
      switch b {
      case .weg(let id, let titel) where t == j.weg:
        let terug = HerinnerActies.weg(id)
        zeg(t, terug == nil ? L("Dat lukte niet.", "That didn’t work.", "Das hat nicht geklappt.") : L("Weggehaald.", "Removed.", "Entfernt."),
            keuzes: terug == nil ? [] : [MeloKeuze(label: j.terug, tekst: j.terug)])
        if let terug { herinnerBevestig = .terug(titel: terug.titel.isEmpty ? titel : terug.titel, moment: terug.moment ?? laatsteHerinnering?.begin) }
        if laatsteHerinnering?.id == id { laatsteHerinnering = nil }
        return true
      case .verzet(let id, let titel, let naar) where t == j.verzet:
        let ok = HerinnerActies.verzet(id, naar: naar)
        zeg(t, ok ? L("Verzet naar \(PlanKaart.dag(naar)).", "Moved to \(PlanKaart.dag(naar)).", "Verschoben auf \(PlanKaart.dag(naar)).") : L("Dat lukte niet.", "That didn’t work.", "Das hat nicht geklappt."))
        if ok { laatsteHerinnering = LaatsteHerinnering(id: id, titel: titel, begin: naar) }
        return true
      case .terug(let titel, let moment) where t == j.terug:
        let id = HerinnerActies.zetTerug(titel: titel, moment: moment)
        zeg(t, id == nil ? L("Dat lukte niet.", "That didn’t work.", "Das hat nicht geklappt.") : L("Staat er weer in.", "It’s back.", "Ist wieder drin."))
        if let id, let moment { laatsteHerinnering = LaatsteHerinnering(id: id, titel: titel, begin: moment) }
        return true
      default:
        if t == j.nee { zeg(t, L("Goed, ik laat hem staan.", "Okay, I’ll leave it.", "Gut, ich lasse sie.")); return true }
        // Iets anders getypt: de vraag vervalt, gewoon verder.
      }
    }
    // 2. Een open kaart: "maak het 9 uur", "nee morgen", "ook om 8 uur", "noem het tandarts" passen die kaart aan.
    if var punten = planner.voorstel, punten.allSatisfy({ $0.bestaand == nil }), let v = HerinnerGesprek.vervolg(t, nu: nu) {
      switch v {
      case .wijzig(let tijd):
        for i in punten.indices { punten[i].begin = tijd.pas(op: punten[i].begin, nu: nu); if tijd.heeftTijd { punten[i].metTijd = true } }
      case .voegToe(let tijd):
        if let e = punten.last { punten.append(PlanPunt(herinnering: e.herinnering, titel: e.titel, begin: tijd.pas(op: e.begin, nu: nu), minuten: e.minuten, plek: e.plek, metTijd: true)) }
      case .titel(let n):
        for i in punten.indices { punten[i].titel = n }
      }
      veld.tekst = ""
      withAnimation(Beweging.groei) { planner.voorstel = punten }
      return true
    }
    // 3. Melo wacht op een antwoord op "Waaraan?" of "Wanneer?". Een echte nieuwe vraag (met een vraagteken) laat het los.
    if let w = herinnerWacht, let c = herinner {
      if t.hasSuffix("?") { herinnerWacht = nil; herinner = nil; return false }
      wisKeuzes()
      veld.tekst = ""
      withAnimation(Beweging.groei) { gesprek.berichten.append(MeloBericht(ik: true, tekst: t)) }
      herinnerVerder(HerinnerGesprek.vul(t, in: c, wacht: w, nu: nu))
      return true
    }
    // 4. Iets met wat er al staat: "verzet die naar vrijdag", "haal hem weg", "wat moet ik nog doen vandaag".
    var bestaand = HerinnerGesprek.bestaand(t, nu: nu)
    // Net gezet en dan "nee morgen" of "maak het 9 uur": die herinnering verzetten (na jouw tik).
    if bestaand == nil, laatsteHerinnering != nil, planner.voorstel == nil, case .wijzig(let tijd)? = HerinnerGesprek.vervolg(t, nu: nu) { bestaand = .verzet(tijd) }
    if let b = bestaand {
      switch b {
      case .vandaag:
        veld.tekst = ""
        let antwoord = MeloBericht(ik: false, tekst: "")
        withAnimation(Beweging.groei) { gesprek.berichten += [MeloBericht(ik: true, tekst: t), antwoord] }
        Task {
          let rijen = await HerinnerActies.vandaag()
          guard let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) else { return }
          gesprek.berichten[i].tekst = rijen.isEmpty ? L("Niets meer voor vandaag.", "Nothing left for today.", "Nichts mehr für heute.")
            : L("Nog \(rijen.count) voor vandaag. Tik om af te vinken.", "\(rijen.count) left for today. Tap to tick off.", "Noch \(rijen.count) für heute. Tippe zum Abhaken.")
          lijstBij[antwoord.id] = rijen
          bewaarNu()
        }
        return true
      case .weg, .verzet:
        // "die" of "hem": de herinnering die Melo net zette. Is er geen, dan de gewone route (Melo vraagt welke).
        guard let l = laatsteHerinnering ?? planner.laatstGezet.last(where: \.herinnering).map({ LaatsteHerinnering(id: nil, titel: $0.titel, begin: $0.begin) }) else { return false }
        veld.tekst = ""
        withAnimation(Beweging.groei) { gesprek.berichten.append(MeloBericht(ik: true, tekst: t)) }
        Task {
          guard let id = await HerinnerActies.zoek(id: l.id ?? planner.laatsteTerug?.herinneringen.last, titel: l.titel) else {
            zeg(nil, L("Ik vind „\(l.titel)” niet meer in Herinneringen.", "I can’t find “\(l.titel)” in Reminders any more.", "Ich finde „\(l.titel)“ nicht mehr in Erinnerungen.")); return
          }
          let j = Self.keuzeJa
          if case .verzet(let tijd) = b {
            let naar = tijd.pas(op: l.begin, nu: nu)
            herinnerBevestig = .verzet(id: id, titel: l.titel, naar: naar)
            zeg(nil, "\(l.titel) → \(PlanKaart.dag(naar))?", keuzes: [MeloKeuze(label: j.verzet, tekst: j.verzet), MeloKeuze(label: j.nee, tekst: j.nee)])
          } else {
            herinnerBevestig = .weg(id: id, titel: l.titel)
            zeg(nil, L("„\(l.titel)” weghalen?", "Remove “\(l.titel)”?", "„\(l.titel)“ entfernen?"), keuzes: [MeloKeuze(label: j.weg, tekst: j.weg), MeloKeuze(label: j.nee, tekst: j.nee)])
          }
        }
        return true
      }
    }
    // 5. Een nieuwe herinnering. Een zekere typkaart, een herhaling, een wekker of een zorgvraag houden hun eigen weg.
    guard let rest = HerinnerGesprek.vraagNaHerinnering(t), !MeloRegels.zorgNodig(t), !Wekker.gaatOver(t), Vormen.herhaling(t).0 == nil,
          !(vormStand.vorm?.zeker == true && !vormStand.naarMelo) else { return false }
    veld.tekst = ""
    vormStand.leeg()
    withAnimation(Beweging.groei) { gesprek.berichten.append(MeloBericht(ik: true, tekst: t)) }
    herinnerVerder(HerinnerGesprek.concept(uit: rest, nu: nu))
    return true
  }

  /// De volgende stap: vragen wat ontbreekt, of de kaart.
  func herinnerVerder(_ c: HerinnerConcept) {
    let nu = Date()
    switch HerinnerGesprek.stap(c, nu: nu) {
    case .vraagTitel:
      herinner = c; herinnerWacht = .titel
      zeg(nil, L("Waaraan?", "About what?", "Woran?"))
    case .vraagWanneer:
      herinner = c; herinnerWacht = .wanneer
      zeg(nil, L("Wanneer?", "When?", "Wann?"), keuzes: HerinnerGesprek.wanneerKeuzes(nu: nu).map(Self.keuze))
    case .vraagHoeLaat:
      herinner = c; herinnerWacht = .wanneer
      zeg(nil, L("Hoe laat?", "What time?", "Um wie viel Uhr?"), keuzes: [
        MeloKeuze(label: "9:00", tekst: "9:00"), MeloKeuze(label: "20:00", tekst: "20:00"),
        MeloKeuze(label: L("Hele dag", "All day", "Ganztägig"), tekst: L("Hele dag", "All day", "Ganztägig")),
      ])
    case .kaart(let titel, let begin, let metTijd):
      herinner = nil; herinnerWacht = nil
      let antwoord = MeloBericht(ik: false, tekst: "")
      withAnimation(Beweging.groei) { gesprek.berichten.append(antwoord) }
      planner.nieuweVraag(titel)
      Task {
        let p = PlanPunt(herinnering: true, titel: titel, begin: begin, minuten: 15, plek: "", metTijd: metTijd)
        let ja = await planner.vraag([p])
        var zin: String
        if let ja {
          do {
            _ = try await planner.zetErin(ja)
            zin = Planner.zin(.gezet(ja))
            if let l = ja.last { laatsteHerinnering = LaatsteHerinnering(id: planner.laatsteTerug?.herinneringen.last, titel: l.titel, begin: l.begin) }
          } catch Plannen.Fout.geenToegang {
            zin = Planner.zin(.geenToegang)
            MeloToegang.gedeeld.laatsteUit = .taken
          } catch {
            zin = (error as? LocalizedError)?.errorDescription ?? MeloRegels.mislukt
          }
        } else {
          zin = L("Goed, niets gezet.", "Okay, nothing added.", "Gut, nichts eingetragen.")
        }
        if let i = gesprek.berichten.firstIndex(where: { $0.id == antwoord.id }) { withAnimation(Beweging.groei) { gesprek.berichten[i].tekst = zin } }
        bewaarNu()
      }
    }
  }

  static func keuze(_ k: HerinnerGesprek.WanneerKeuze) -> MeloKeuze {
    switch k {
    case .vanavond: MeloKeuze(label: L("Vanavond 20:00", "Tonight 8 pm", "Heute Abend 20:00"), tekst: L("vanavond 20:00", "tonight 8pm", "heute abend 20:00"))
    case .morgenAvond: MeloKeuze(label: L("Morgen 20:00", "Tomorrow 8 pm", "Morgen 20:00"), tekst: L("morgen 20:00", "tomorrow 8pm", "morgen 20:00"))
    case .morgenOchtend: MeloKeuze(label: L("Morgen 9:00", "Tomorrow 9 am", "Morgen 9:00"), tekst: L("morgen 9:00", "tomorrow 9am", "morgen 9:00"))
    case .overEenUur: MeloKeuze(label: L("Over een uur", "In an hour", "In einer Stunde"), tekst: L("over een uur", "in an hour", "in einer stunde"))
    }
  }

  /// Een beurt in het gesprek: jouw woorden (als die er zijn) en Melo's zin, met keuzes eronder.
  func zeg(_ ik: String?, _ melo: String, keuzes: [MeloKeuze] = []) {
    veld.tekst = ""
    withAnimation(Beweging.groei) {
      if let ik { gesprek.berichten.append(MeloBericht(ik: true, tekst: ik)) }
      gesprek.berichten.append(Self.melo(melo, keuzes: keuzes))
    }
    bewaarNu()
  }

  func wisKeuzes() {
    if let i = gesprek.berichten.lastIndex(where: { !$0.keuzes.isEmpty }) { gesprek.berichten[i].keuzes = [] }
  }
}


/// Het geheugen op de iPhone (canvas v181, 1 dec: "ja dit is top."), met Beheer naar de oude lijst (Over jou).
private struct GeheugenKaartIOS: View {
  @ObservedObject private var geheugen = Geheugen.gedeeld
  @State private var beheer = false
  @Environment(\.dismiss) private var sluit
  var body: some View {
    NavigationStack {
      GeheugenNieuw(feiten: geheugen.profiel.feiten.map { KaartFeit(id: $0.id, tekst: $0.tekst, datum: $0.datum, bron: $0.bron ?? .gesprek) }, naam: strakAssistent,
                    vergeet: { await geheugen.vergeet($0) }, onthoud: { geheugen.onthoud($0, bron: $1) },
                    vragen: GeheugenBevestigd.vragen(eerder: geheugen.profiel.eerder.map { (id: $0.id, tekst: $0.tekst, door: $0.vervangenDoor, op: $0.vervangenOp, bron: $0.bron ?? .gesprek) }),
                    klopt: { GeheugenBevestigd.voegToe($0) }, zetTerugVervangen: { geheugen.zetTerugVervangen($0) },
                    neemOver: { n, f in geheugen.neemOver(naam: n, feiten: f) }, vertel: { sluit() })
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("Beheer", "Manage", "Verwalten")) { beheer = true } } }
        .sheet(isPresented: $beheer) { OverJouScherm() }
    }
  }
}


/// Melo vraagt eerst of hij in je bestanden mag kijken (29 nov), zoals op de Mac.
private struct MappenToestemmingIOS: View {
  let paden: [String]
  let kies: (MijnMappenChat.Keuze) -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(L("Mag ik hierin kijken?", "May I look in these?", "Darf ich hier nachsehen?"), systemImage: "doc.text.magnifyingglass").font(.system(size: 15, weight: .semibold))
      ForEach(paden.prefix(3), id: \.self) { p in
        Text((p as NSString).lastPathComponent).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
      }
      if paden.count > 3 { Text(L("en nog \(paden.count - 3)", "and \(paden.count - 3) more", "und \(paden.count - 3) weitere")).font(.system(size: 12)).foregroundStyle(.secondary) }
      HStack(spacing: 8) {
        knop(L("Eén keer", "Once", "Einmal"), zwart: true) { kies(.eenKeer) }
        knop(L("Altijd", "Always", "Immer")) { kies(.altijd) }
        knop(L("Niet nu", "Not now", "Nicht jetzt")) { kies(.nee) }
      }
      .padding(.top, 8)
    }
    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(red: 0xF0 / 255, green: 0xF0 / 255, blue: 0xF2 / 255)))
    .transition(Beweging.komt(.opacity.combined(with: .move(edge: .bottom))))
  }
  private func knop(_ t: String, zwart: Bool = false, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      Text(t).font(.system(size: 14, weight: .semibold)).foregroundStyle(zwart ? .white : .primary)
        .padding(.horizontal, 16).frame(height: 40)
        .background(Capsule().fill(zwart ? Color(red: 0x1D / 255, green: 0x1D / 255, blue: 0x1F / 255) : .white))
    }
    .buttonStyle(.plain)
  }
}

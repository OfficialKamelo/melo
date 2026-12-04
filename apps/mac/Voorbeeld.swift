// Plaatjes van de schermen zonder schermopname (sh voorbeeld.sh [map]): tekent de echte views in een echt venster (met werkbalk
// en zijbalk), in licht en donker, met een verzonnen profiel in een tijdelijke kluis. Alleen voor ontwerpwerk; zit niet in Melo.app.
#if VOORBEELD
import SwiftUI
import AppKit
import CryptoKit

@main @MainActor struct Voorbeeld {
  /// Zonder venster (voor losse onderdelen zoals de tabbladen van Instellingen).
  static func foto<V: View>(_ v: V, _ grootte: CGSize, _ pad: String) {
    let host = NSHostingView(rootView: v.environment(\.controlActiveState, .key).frame(width: grootte.width, height: grootte.height).background(Color(nsColor: .windowBackgroundColor)))
    let w = NSWindow(contentRect: CGRect(origin: .zero, size: grootte), styleMask: [.borderless], backing: .buffered, defer: false)
    w.contentView = host
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.8))
    let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: pad))
    print(pad)
  }
  /// Zoals het echte venster: verborgen titelbalk (zoals MeloApp), met de verkeerslichtjes.
  static func venster<V: View>(_ v: V, _ grootte: CGSize, _ pad: String, donker: Bool) {
    let w = NSWindow(contentRect: CGRect(origin: .zero, size: grootte), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
    w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden
    w.appearance = NSAppearance(named: donker ? .darkAqua : .aqua)
    w.contentView = NSHostingView(rootView: v.environment(\.controlActiveState, .key))
    w.setContentSize(grootte)
    let frame = w.contentView!.superview!
    frame.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.8))
    let rep = frame.bitmapImageRepForCachingDisplay(in: frame.bounds)!
    frame.cacheDisplay(in: frame.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: pad))
    print(pad)
  }

  static func main() {
    let app = NSApplication.shared; app.setActivationPolicy(.prohibited); app.appearance = NSAppearance(named: .aqua)
    let uit = CommandLine.arguments.dropFirst().first ?? ".toets"
    if let icoon = NSImage(contentsOfFile: "AppIcon.icns") { app.applicationIconImage = icoon }  // zoals in Melo.app
    let k = SymmetricKey(size: .bits256)
    Kluis.map = FileManager.default.temporaryDirectory.appendingPathComponent("melo-voorbeeld-\(UUID().uuidString)"); Kluis.sleutel = { k }; Kluis.vergeetSleutel = {}

    // Leeg: één nieuwe chat, nog niets over jou.
    let leeg = Melo(geheugen: Geheugen(), bewaar: false); leeg.geheugen.vergeetAlles()

    // Vol: drie gesprekken van deze keer, een profiel.
    let vol = Melo(geheugen: Geheugen(), bewaar: false)
    vol.geheugen.zetNaam("Sanne")
    vol.geheugen.zetOverJou("Ik ben 34. Ik werk in de zorg en draai veel nachtdiensten.")
    ["Ik heet Sanne.", "Mijn dochter heet Noor.", "Ik heb diabetes type 1."].forEach { vol.geheugen.onthoud($0) }
    vol.geheugen.onthoud("Ik krijg liever geen lijstjes met tips.", bron: .zelf)  // bron per feit (top 5, 22 okt)
    vol.geheugen.neemOver(naam: nil, feiten: ["Ik woon in Utrecht."])
    let eerste = vol.gesprekken[0]
    eerste.msgs = [Msg(me: true, text: "Hoe leg ik mijn baas uit dat ik minder nachtdiensten wil?"), Msg(me: false, text: "Dat is een goede stap.")]
    let tweede = Chat(geheugen: vol.geheugen)
    tweede.msgs = [Msg(me: true, text: "Waarom slaap ik zo slecht na een dienst?"), Msg(me: false, text: "Je biologische klok…")]
    let gesprek = Chat(geheugen: vol.geheugen)
    gesprek.msgs = [
      Msg(me: true, text: "Mijn dochter Noor is net 6 geworden en ze slaapt slecht sinds we verhuisd zijn."),
      Msg(me: false, text: "Wat lief dat je zo op haar let. Een verhuizing is voor een kind van 6 een grote verandering, en slecht slapen hoort daar vaak even bij. Hoe gaat het met jou, nu je zelf ook minder slaapt?"),
      Msg(me: true, text: "Wat kan ik vanavond snel eten na mijn dienst?"),
      Msg(me: false, text: "Na een nachtdienst wil je iets wat snel klaar is en je bloedsuiker rustig houdt. Bijvoorbeeld **volkorenbrood met ei en tomaat**, of **Griekse yoghurt met noten**. Wil je iets warms, of liever iets kouds?"),
    ]
    // Zoeken: een antwoord met bronnen, en de kaart voor de volgende zoekterm.
    let zoek = Chat(geheugen: vol.geheugen)
    zoek.msgs = [Msg(me: true, text: "Sinds wanneer bestaat het Rijksmuseum?"),
                 Msg(me: false, text: "Het Rijksmuseum werd in 1800 opgericht in Den Haag en verhuisde in 1808 naar Amsterdam. Het huidige gebouw van Cuypers is uit 1885.",
                     gezocht: Gezocht(term: "Rijksmuseum geschiedenis", resultaten: [ZoekResultaat(titel: "Rijksmuseum Amsterdam", adres: "https://nl.wikipedia.org/wiki/Rijksmuseum_Amsterdam", tekst: "")])),
                 Msg(me: true, text: "Hoe laat gaat de apotheek in Utrecht op zondag open?")]
    zoek.zoeker.voorstel = Zoeker.Voorstel(term: "dienstapotheek Utrecht zondag", overJou: [])
    // Plannen (22 okt): de kaart van de tool `plan` boven het invoerveld.
    let plan = Chat(geheugen: vol.geheugen)
    plan.msgs = [Msg(me: true, text: "Zet donderdag om 19:30 sporten met Noor in mijn agenda, en herinner me morgen aan haar gymtas."), Msg(me: false, text: "")]
    plan.busy = true
    let kal = Calendar.current, morgen = kal.date(byAdding: .day, value: 1, to: kal.startOfDay(for: Date()))!
    plan.planner.voorstel = [
      PlanPunt(herinnering: false, titel: "Sporten met Noor", begin: kal.date(bySettingHour: 19, minute: 30, second: 0, of: Plannen.dag("donderdag") ?? Date())!, minuten: 60, plek: ""),
      PlanPunt(herinnering: true, titel: "Gymtas van Noor", begin: morgen, minuten: 5, plek: "", metTijd: false),
    ]
    // Klaar (27 okt avond, zoals Sana): wat erin kwam staat als kaart in het gesprek, niet als zin.
    let klaar = Chat(geheugen: vol.geheugen)
    let vrijdag = Plannen.dag("vrijdag") ?? Date()
    let etentje = Vorm(soort: .afspraak, titel: "Etentje", dag: vrijdag, begin: kal.date(bySettingHour: 20, minute: 0, second: 0, of: vrijdag),
                       plek: "Noma", personen: ["Priya"], verbinder: "met")
    klaar.msgs = [Msg(me: true, text: "etentje met priya vrijdag 20:00 bij noma"),
                  Msg(me: false, text: "Staat in Agenda: Etentje met Priya, vrijdag om 20:00.", klaar: [etentje])]
    // Eerste vraag vanaf het startscherm (27 okt): de balk blijft staan, het antwoord komt eronder.
    let start = Chat(geheugen: vol.geheugen)
    start.msgs = [Msg(me: true, text: "hi"), Msg(me: false, text: "Hoi Sanne. Waar kan ik je mee helpen?")]; start.vanStart = true
    let startKaart = Chat(geheugen: vol.geheugen)
    startKaart.msgs = [Msg(me: true, text: "etentje met priya vrijdag 20:00 bij noma"), Msg(me: false, text: "Staat in Agenda.", klaar: [etentje])]; startKaart.vanStart = true
    // Wachten (25 okt, Apple-richtlijnen): naast de puntjes staat wat Melo doet.
    let wacht = Chat(geheugen: vol.geheugen)
    wacht.msgs = [Msg(me: true, text: "Hoe laat gaat de dienstapotheek in Utrecht vandaag open?"), Msg(me: false, text: "")]
    wacht.busy = true; wacht.status = L("Melo zoekt op internet…", "Melo is searching the web…")
    // Een bericht aan iemand (BerichtAan.swift, 28 okt): het appje met de tijd uit Kaarten en de knoppen eronder.
    let later = Chat(geheugen: vol.geheugen)
    later.msgs = [Msg(me: true, text: "Schrijf een kort bericht aan Sanne dat ik later kom"),
                  Msg(me: false, text: "Hoi Sanne, ik ben wat later, rond 14:20 ben ik er. Sorry!", stuurNaar: .init(naam: "Sanne de Vries", telefoon: "06 12345678", mail: "sanne@example.nl"))]
    // Icoontjes bij kopjes in het antwoord (Icoontjes.swift, 9 nov).
    let ico = Chat(geheugen: vol.geheugen)
    ico.msgs = Icoontjes.proef.map { Msg(me: $0.ik, text: $0.tekst) }
    vol.gesprekken = [zoek, gesprek, tweede, eerste, plan, klaar, wacht, start, startKaart, later, ico]
    // Mappen (26 okt): Noor met twee gesprekken, één vastgezet; Werk dicht.
    let noor = vol.nieuweMap(L("Noor", "Noor")), werk = vol.nieuweMap(L("Werk", "Work"))
    gesprek.map = noor.id; plan.map = noor.id; plan.vast = true; eerste.map = werk.id; vol.klap(map: werk.id)
    // Over een paar dagen verspreid, voor de zijbalk per dag (24 okt).
    let nu = Date()
    zoek.bijgewerkt = nu; gesprek.bijgewerkt = nu.addingTimeInterval(-3600); plan.bijgewerkt = nu.addingTimeInterval(-7200)
    tweede.bijgewerkt = kal.date(byAdding: .day, value: -1, to: nu)!; eerste.bijgewerkt = kal.date(byAdding: .day, value: -4, to: nu)!

    // KLUIS=1 (28 nov): Waar Melo denkt, het label boven het gesprek, het bewijsblad, Profielen en "Wie ben jij?", licht en donker.
    if ProcessInfo.processInfo.environment["KLUIS"] != nil {
      UserDefaults.standard.set("0123456789abcdef0123456789abcdef0123456789abcdef", forKey: "zoekbewijs")   // nep, alleen voor het plaatje
      DenkplekKeuze.huidig = .standaard
      DenkplekStand.gedeeld.bewijs = .voorbeeld
      Profielen.lijst = [MeloProfiel(id: MeloProfiel.hoofdID, naam: "Sanne", slot: .touchID),
                         MeloProfiel(id: "noor", naam: "Noor", slot: .code, codeHash: "x", zout: "y"),
                         MeloProfiel(id: "tom", naam: "Tom", slot: .code, codeHash: "x", zout: "y")]
      for donker in [false, true] {
        let d = donker ? "donker" : "licht"
        NSApplication.shared.appearance = NSAppearance(named: donker ? .darkAqua : .aqua)
        vol.keuze = .instellingen
        for o in [InstOnderdeel.denkplek, .profielen, .algemeen, .privacy, .taken, .ai, .iphone, .pro, .over] {
          UserDefaults.standard.set(o.rawValue, forKey: "instOnderdeel")
          venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1100, height: 760), "\(uit)/kluis-inst-\(o.rawValue)-\(d).png", donker: donker)
        }
        vol.keuze = .gesprek(gesprek.id)
        venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1100, height: 760), "\(uit)/kluis-gesprek-\(d).png", donker: donker)
        venster(BewijsBlad(), CGSize(width: 460, height: 470), "\(uit)/kluis-bewijsblad-\(d).png", donker: donker)
        venster(WieBenJij(), CGSize(width: 900, height: 560), "\(uit)/kluis-wie-ben-jij-\(d).png", donker: donker)
      }
      UserDefaults.standard.removeObject(forKey: "zoekbewijs"); Profielen.lijst = []
      try? FileManager.default.removeItem(at: Kluis.map)
      return
    }
    // BREED=1: alleen Instellingen in donker op een breed, een heel breed en een smal venster (5 nov, hele breedte).
    if ProcessInfo.processInfo.environment["BREED"] != nil {
      NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
      vol.keuze = .instellingen
      for o in [InstOnderdeel.verbindingen, .privacy, .algemeen] {
        UserDefaults.standard.set(o.rawValue, forKey: "instOnderdeel")
        for (naam, b, h) in [("breed", 1520.0, 1000.0), ("heelbreed", 2200.0, 1000.0), ("smal", 900.0, 700.0)] {
          venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: b, height: h), "\(uit)/breed-\(o.rawValue)-\(naam).png", donker: true)
        }
      }
      try? FileManager.default.removeItem(at: Kluis.map)
      return
    }
    // INST=1: alleen Instellingen in het hoofdvenster, licht en donker (9 nov, nieuw ontwerp met ronde iconen).
    if ProcessInfo.processInfo.environment["INST"] != nil {
      vol.keuze = .instellingen
      for donker in [false, true] {
        for o in [InstOnderdeel.privacy, .overJou, .taken] {
          UserDefaults.standard.set(o.rawValue, forKey: "instOnderdeel")
          venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1100, height: 760), "\(uit)/inst-\(o.rawValue)-\(donker ? "donker" : "licht").png", donker: donker)
        }
      }
      try? FileManager.default.removeItem(at: Kluis.map)
      return
    }
    for donker in [false, true] {
      let d = donker ? "donker" : "licht"
      // Het startscherm (24 okt): een nieuwe chat met Sanne en haar gesprekken in de zijbalk.
      vol.nieuw()
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1100, height: 760), "\(uit)/0-start-\(d).png", donker: donker)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1800, height: 1100), "\(uit)/0b-start-breed-\(d).png", donker: donker)   // breed venster (27 okt)
      leeg.keuze = .gesprek(leeg.gesprekken[0].id)
      venster(Hoofd().environmentObject(leeg).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/1-leeg-\(d).png", donker: donker)
      vol.keuze = .gesprek(gesprek.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/2-gesprek-\(d).png", donker: donker)
      vol.keuze = .gesprek(ico.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/2b-icoontjes-\(d).png", donker: donker)
      vol.keuze = .gesprek(plan.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/2b-plankaart-\(d).png", donker: donker)
      vol.keuze = .gesprek(klaar.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/2d-klaar-\(d).png", donker: donker)
      vol.keuze = .gesprek(start.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1800, height: 1100), "\(uit)/2e-start-antwoord-\(d).png", donker: donker)
      vol.keuze = .gesprek(startKaart.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1800, height: 1100), "\(uit)/2f-start-kaart-\(d).png", donker: donker)
      vol.keuze = .gesprek(wacht.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/2c-wacht-\(d).png", donker: donker)
#if MELO_DIRECT
      if MCP.gedeeld.servers.isEmpty {   // twee MCP-servers als voorbeeld (proef 5 nov)
        MCP.gedeeld.voegToe(naam: "DeepWiki", adres: "https://mcp.deepwiki.com/mcp", token: nil)
        MCP.gedeeld.voegToe(naam: "Echo", adres: "python3 -I '\(FileManager.default.currentDirectoryPath)/toets-mcp-echo.py'", token: nil, goedgekeurd: true)
      }
      var mcpKlaar = false
      Task { await MCP.gedeeld.vernieuwAlles(); mcpKlaar = true }
      while !mcpKlaar { RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }
#endif
      vol.keuze = .connectors   // alle connectors (5 nov)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1200, height: 900), "\(uit)/6-connectors-\(d).png", donker: donker)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1200, height: 1900), "\(uit)/6b-connectors-lang-\(d).png", donker: donker)
      leeg.keuze = .taken   // lege pagina Taken met voorbeelden (5 nov)
      venster(Hoofd().environmentObject(leeg).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/5-taken-leeg-\(d).png", donker: donker)
      venster(Hoofd().environmentObject(leeg).environmentObject(Browsers()), CGSize(width: 1500, height: 900), "\(uit)/5b-taken-leeg-groot-\(d).png", donker: donker)
      // Een kaart aangeklikt (Sporten inplannen): het blad begint bij de vragen van die keuze.
      venster(NieuweAutomatisering(begin: "sport").frame(width: 560, height: 640), CGSize(width: 560, height: 640), "\(uit)/5c-taken-kaart-sport-\(d).png", donker: donker)
      vol.keuze = .artefacten   // Artefacten zoals in Claude (6 nov)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 1500, height: 900), "\(uit)/7-artefacten-\(d).png", donker: donker)
      leeg.keuze = .artefacten
      venster(Hoofd().environmentObject(leeg).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/7b-artefacten-leeg-\(d).png", donker: donker)
      vol.keuze = .overJou
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/3-over-jou-\(d).png", donker: donker)
      // Instellingen in het hoofdvenster (26 okt, "moet als 1 app voelen").
      let wasKeuze = vol.keuze
      UserDefaults.standard.set(InstOnderdeel.verbindingen.rawValue, forKey: "instOnderdeel")
      vol.keuze = .instellingen
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/3d-instellingen-\(d).png", donker: donker)
      vol.keuze = wasKeuze
      // Over jou nakijken (top 5): de lijst open, met bron en gevoelig per feit; en een gesprek zonder Over jou.
      venster(OverJou(geheugen: vol.geheugen, pagina: true, toonFeiten: true).frame(width: 700, height: 720), CGSize(width: 700, height: 720), "\(uit)/3b-over-jou-bron-\(d).png", donker: donker)
      tweede.zonderOverJou = true; vol.keuze = .gesprek(tweede.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/3c-zonder-over-jou-\(d).png", donker: donker)
      tweede.zonderOverJou = false
      NSApplication.shared.appearance = NSAppearance(named: donker ? .darkAqua : .aqua)
      vol.keuze = .gesprek(zoek.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/8-zoeken-\(d).png", donker: donker)
      vol.keuze = .gesprek(later.id)
      venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 980, height: 720), "\(uit)/9-bericht-\(d).png", donker: donker)
      // Instellingen (24 okt): de zijbalk met elk onderdeel open. Met WHATSAPP=1 (voorbeeld.sh) als de kamelo.eu-versie.
      for (i, o) in InstOnderdeel.allCases.enumerated() {
        UserDefaults.standard.set(o.rawValue, forKey: "instOnderdeel")
        foto(Instellingen().environmentObject(vol).environmentObject(Browsers()), CGSize(width: 820, height: 620), "\(uit)/4\(i)-instellingen-\(o.rawValue)-\(d).png")   // Form tekent alleen zo (venster: leeg)
      }
      foto(SlotUitleg(), CGSize(width: 300, height: 170), "\(uit)/7-slot-\(d).png")
      NSApplication.shared.appearance = NSAppearance(named: .aqua)
    }
    try? FileManager.default.removeItem(at: Kluis.map)
  }
}
#endif

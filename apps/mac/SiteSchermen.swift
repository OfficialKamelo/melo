// Schermen voor het tabsblok op kamelo.eu: de echte views van Melo voor Mac, met Engelse voorbeelden.
// sh site-schermen.sh <map>: Engels en Nederlands, licht en donker, als <naam>-<taal>-<licht/donker>.png. Zit niet in Melo.app.
#if SITE
import SwiftUI
import AppKit
import CryptoKit

func T(_ en: String, _ nl: String) -> String { MeloTaal.nu == .nl ? nl : en }

@main @MainActor struct Site {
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
    let uit = CommandLine.arguments.dropFirst().first ?? "."
    let k = SymmetricKey(size: .bits256)
    Kluis.map = FileManager.default.temporaryDirectory.appendingPathComponent("melo-site-\(UUID().uuidString)"); Kluis.sleutel = { k }; Kluis.vergeetSleutel = {}

    let vol = Melo(geheugen: Geheugen(), bewaar: false)
    vol.geheugen.zetNaam("Sanne")
    vol.geheugen.zetOverJou(T("I’m 34. I work in healthcare and do a lot of night shifts. My daughter Noor is 6.", "Ik ben 34. Ik werk in de zorg en draai veel nachtdiensten. Mijn dochter Noor is 6."))
    [T("My name is Sanne.", "Ik heet Sanne."), T("My daughter is called Noor.", "Mijn dochter heet Noor."), T("I live in Utrecht.", "Ik woon in Utrecht.")].forEach { vol.geheugen.onthoud($0) }
    vol.geheugen.onthoud(T("I’d rather not get lists of tips.", "Ik krijg liever geen lijstjes met tips."), bron: .zelf)

    let kal = Calendar.current
    func volgende(_ weekdag: Int) -> Date {   // 1 = zondag … 7 = zaterdag
      kal.nextDate(after: Date(), matching: DateComponents(weekday: weekdag), matchingPolicy: .nextTime)!
    }
    let morgen = kal.date(byAdding: .day, value: 1, to: kal.startOfDay(for: Date()))!

    // Plan: de kaart boven het invoerveld.
    let plan = Chat(geheugen: vol.geheugen)
    plan.msgs = [Msg(me: true, text: T("Put swimming with Noor in my calendar on Thursday at 7:30 pm, and remind me tomorrow about her gym bag.", "Zet donderdag om 19:30 zwemmen met Noor in mijn agenda, en herinner me morgen aan haar gymtas.")), Msg(me: false, text: "")]
    plan.busy = true
    plan.planner.voorstel = [
      PlanPunt(herinnering: false, titel: T("Swimming with Noor", "Zwemmen met Noor"), begin: kal.date(bySettingHour: 19, minute: 30, second: 0, of: volgende(5))!, minuten: 60, plek: ""),
      PlanPunt(herinnering: true, titel: T("Noor’s gym bag", "Gymtas van Noor"), begin: morgen, minuten: 5, plek: "", metTijd: false),
    ]
    // Write: het appje, jij verstuurt het.
    let schrijf = Chat(geheugen: vol.geheugen)
    schrijf.msgs = [Msg(me: true, text: T("Text Priya that I’m running 15 minutes late", "App Priya dat ik een kwartier later ben")),
                    Msg(me: false, text: T("Hi Priya, I’m running about 15 minutes late. See you soon, sorry!", "Hoi Priya, ik ben een kwartiertje later. Tot zo, sorry!"),
                        stuurNaar: .init(naam: "Priya Shah", telefoon: "06 12345678", mail: "priya@example.com"))]
    // Look up: antwoord met bron.
    let zoek = Chat(geheugen: vol.geheugen)
    zoek.msgs = [Msg(me: true, text: T("When was the Rijksmuseum founded?", "Sinds wanneer bestaat het Rijksmuseum?")),
                 Msg(me: false, text: T("The Rijksmuseum was founded in 1800 in The Hague and moved to Amsterdam in 1808. Its current building, designed by Pierre Cuypers, opened in 1885.", "Het Rijksmuseum werd in 1800 opgericht in Den Haag en verhuisde in 1808 naar Amsterdam. Het huidige gebouw van Pierre Cuypers is uit 1885."),
                     gezocht: Gezocht(term: T("Rijksmuseum history", "Rijksmuseum geschiedenis"), resultaten: [ZoekResultaat(titel: "Rijksmuseum", adres: T("https://en.wikipedia.org/wiki/Rijksmuseum", "https://nl.wikipedia.org/wiki/Rijksmuseum_Amsterdam"), tekst: "")]))]
    // Done: wat erin kwam, als kaart.
    let klaar = Chat(geheugen: vol.geheugen)
    let vrijdag = volgende(6)
    let etentje = Vorm(soort: .afspraak, titel: T("Dinner", "Etentje"), dag: vrijdag, begin: kal.date(bySettingHour: 20, minute: 0, second: 0, of: vrijdag),
                       plek: "Noma", personen: ["Priya"], verbinder: T("with", "met"))
    klaar.msgs = [Msg(me: true, text: T("dinner with priya friday 8pm at noma", "etentje met priya vrijdag 20:00 bij noma")),
                  Msg(me: false, text: T("Added to Calendar.", "Staat in Agenda."), klaar: [etentje])]
    // Ask: een gewoon gesprek dat je kent.
    let gesprek = Chat(geheugen: vol.geheugen)
    gesprek.msgs = [
      Msg(me: true, text: T("What can I eat quickly tonight after my shift?", "Wat kan ik vanavond snel eten na mijn dienst?")),
      Msg(me: false, text: T("After a night shift you want something that’s ready fast and keeps your energy steady. For example **wholegrain toast with egg and tomato**, or **Greek yoghurt with nuts**. Would you like something warm or cold?", "Na een nachtdienst wil je iets wat snel klaar is en je energie rustig houdt. Bijvoorbeeld **volkorenbrood met ei en tomaat**, of **Griekse yoghurt met noten**. Wil je iets warms of liever iets kouds?")),
    ]
    let oud1 = Chat(geheugen: vol.geheugen); oud1.msgs = [Msg(me: true, text: T("Why do I sleep so badly after a shift?", "Waarom slaap ik zo slecht na een dienst?")), Msg(me: false, text: "…")]
    let oud2 = Chat(geheugen: vol.geheugen); oud2.msgs = [Msg(me: true, text: T("Rename my invoices in Downloads", "Geef mijn facturen in Downloads een naam")), Msg(me: false, text: "…")]

    vol.gesprekken = [plan, schrijf, zoek, klaar, gesprek, oud1, oud2]
    let nu = Date()
    plan.bijgewerkt = nu; schrijf.bijgewerkt = nu.addingTimeInterval(-60); zoek.bijgewerkt = nu.addingTimeInterval(-120)
    klaar.bijgewerkt = nu.addingTimeInterval(-180); gesprek.bijgewerkt = nu.addingTimeInterval(-240)
    oud1.bijgewerkt = kal.date(byAdding: .day, value: -1, to: nu)!; oud2.bijgewerkt = kal.date(byAdding: .day, value: -2, to: nu)!

    let maat = CGSize(width: 1200, height: 760)
    for donker in [false, true] {
      let d = donker ? "donker" : "licht"
      NSApplication.shared.appearance = NSAppearance(named: donker ? .darkAqua : .aqua)
      for (naam, keuze) in [("plan", Melo.Keuze.gesprek(plan.id)), ("schrijf", .gesprek(schrijf.id)), ("zoek", .gesprek(zoek.id)),
                            ("klaar", .gesprek(klaar.id)), ("gesprek", .gesprek(gesprek.id)), ("overjou", .overJou)] {
        vol.keuze = keuze
        venster(Hoofd().environmentObject(vol).environmentObject(Browsers()), maat, "\(uit)/\(naam)-\(MeloTaal.nu.rawValue)-\(d).png", donker: donker)
      }
    }
    try? FileManager.default.removeItem(at: Kluis.map)
  }
}
#endif

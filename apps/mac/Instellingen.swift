// Instellingen (⌘,). 5 nov 2026: zoals de Claude-app, met groepen in de zijbalk en een pagina per onderdeel (zie InstOnderdeel).
// Daarvoor: opnieuw ingedeeld op 24 okt 2026 ("dit moet echt beter hoor", na onderzoek naar Instinct, ChatGPT,
// Claude, Perplexity, Raycast, LM Studio en Locally AI). Zoals Systeeminstellingen: een zijbalk met zeven onderdelen, van
// persoonlijk naar technisch. Elke verbinding laat zien of hij aan staat; onder elke schakelaar één regel uitleg; Privacy zegt
// per onderdeel eerlijk wat deze Mac verlaat (met WhatsApp gaat er wel iets via de server van Kamelo).
import SwiftUI
import EventKit
import ServiceManagement
import UserNotifications
import FoundationModels
import AVFoundation

/// De onderdelen, in groepen zoals de Claude-app (5 nov: "ik wil dus dat die settings veel beter worden. kijk bij claude
/// zelf hoe je dat doet"): eerst wat over jou gaat, dan wat Melo doet, dan deze Mac, dan Kamelo. Elk onderdeel een eigen
/// korte pagina; geen tabs meer. De rawValue staat in "instOnderdeel": oude waarden blijven dus geldig.
enum InstOnderdeel: String, CaseIterable, Identifiable {
  case algemeen, profielen, overJou, privacy, regels, betalen, taken, mijnMappen, verbindingen, iphone, whatsapp, remote, denkplek, ai, updates, pro, over
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .algemeen: L("Algemeen", "General")
    case .profielen: L("Profielen", "Profiles", "Profile")   // 28 nov, ProfielScherm.swift
    case .overJou: L("Over jou", "About you")
    case .privacy: L("Privacy", "Privacy")
    case .regels: L("Regels", "Rules", "Regeln")
    case .betalen: L("Betalen", "Payments", "Bezahlen")   // 28 nov, BetaalKaart.swift
    case .taken: L("Taken en meldingen", "Tasks and notifications")
    case .mijnMappen: L("Mijn mappen", "My folders")
    case .verbindingen: L("Koppelingen", "Connections", "Verbindungen")   // 5 nov ("dit zijn connectors")
    case .iphone: "iPhone"   // 17 nov: koppelen met één scan (IPhoneKoppeling.swift)
    case .whatsapp: "WhatsApp"
    case .remote: "Remote control"
    case .denkplek: L("Waar Melo denkt", "Where Melo thinks", "Wo Melo denkt")   // 28 nov, DenkplekScherm.swift
    case .ai: "AI"
    case .updates: L("Updates", "Updates")
    case .pro: "Upgrade"   // 24 okt: "maak er niet melo pro van maar upgrade"
    case .over: L("Over Melo", "About Melo")
    }
  }
  /// Eén regel onder de kop van de pagina.
  var uitleg: String {
    switch self {
    case .algemeen: L("Hoe je Melo opent en wat Melo doet als je de Mac aanzet.", "How you open Melo and what it does when your Mac starts.")
    case .profielen: L("Wie Melo op deze Mac gebruikt, ieder met een eigen profiel.", "Who uses Melo on this Mac, each with their own profile.", "Wer Melo auf diesem Mac nutzt, jeder mit eigenem Profil.")
    case .overJou: L("Wat Melo van je onthoudt. Alleen op deze Mac.", "What Melo remembers about you. Only on this Mac.")
    case .privacy: L("Wat er op deze Mac blijft en wat er naar buiten gaat.", "What stays on this Mac and what goes out.")
    case .regels: L("Wat Melo nooit doet, in jouw woorden. Melo kijkt ernaar vóór elke actie.", "What Melo never does, in your words. Melo checks them before every action.", "Was Melo nie tut, in deinen Worten. Melo prüft sie vor jeder Aktion.")
    case .betalen: L("Of Melo met je kaart mag betalen. Standaard uit; elke betaling eerst jouw ja en Touch ID.", "Whether Melo may pay with your card. Off by default; every payment needs your yes and Touch ID.", "Ob Melo mit deiner Karte bezahlen darf.")
    case .taken: L("Wat Melo op een vast moment voor je doet, en wanneer je dat hoort.", "What Melo does for you at a set time, and when you hear about it.")
    case .mijnMappen: L("Melo zoekt in de mappen die jij kiest. Alleen op deze Mac.", "Melo searches the folders you choose. Only on this Mac.")
    case .verbindingen: L("Koppel je apps en diensten, zodat Melo ermee kan werken.", "Connect your apps and services so Melo can work with them.")
    case .iphone: L("Taken van je iPhone doen op deze Mac, rechtstreeks via je wifi.", "Do tasks from your iPhone on this Mac, directly over your Wi-Fi.", "Aufgaben von deinem iPhone auf diesem Mac, direkt über dein WLAN.")
    case .whatsapp: L("Vraag Melo iets in WhatsApp; deze Mac schrijft het antwoord.", "Ask Melo in WhatsApp; this Mac writes the answer.")
    case .remote: L("Je Mac thuis doet het werk, jij appt de opdracht.", "Your Mac at home does the work while you text the task.")
    case .denkplek: L("Alles hier is privé. Versleuteld in een kluis, of op deze Mac.", "Everything here is private. Encrypted in a vault, or on this Mac.", "Alles hier ist privat. Verschlüsselt in einem Tresor oder auf diesem Mac.")
    case .ai: L("Welke AI Melo gebruikt. Allebei draaien op deze Mac.", "Which AI Melo uses. Both run on this Mac.")
    case .updates: L("Nieuwe versies van kamelo.eu.", "New versions from kamelo.eu.")
    case .pro: L("Je abonnement en je gezin.", "Your plan and your family.")   // 28 nov: geen Melo Free meer
    case .over: L("Versie, hulp en het privacybeleid.", "Version, help and the privacy policy.")
    }
  }
  /// Het teken in het ronde icoon in de zijbalk (9 nov, zoals het Settings-voorbeeld van de maker).
  var icoon: String {
    switch self {
    case .algemeen: "gearshape.fill"
    case .profielen: "person.2.fill"
    case .overJou: "person.fill"
    case .privacy: "lock.fill"
    case .regels: "checklist"
    case .betalen: "creditcard.fill"
    case .taken: "bell.fill"
    case .mijnMappen: "folder.fill"
    case .verbindingen: "puzzlepiece.extension.fill"
    case .iphone: "iphone"
    case .whatsapp: "message.fill"
    case .remote: "laptopcomputer.and.iphone"
    case .denkplek: "lock.shield.fill"
    case .ai: "cpu"
    case .updates: "arrow.down.circle.fill"
    case .pro: "star.fill"
    case .over: "info"
    }
  }
  /// Eén kameleontint per groep (9 nov: "zes kameleontinten").
  var tint: Color {
    switch self {
    case .algemeen, .profielen, .overJou, .privacy, .regels, .betalen: InstKleur.blauw
    case .taken, .mijnMappen, .verbindingen, .iphone, .whatsapp, .remote: InstKleur.teal
    case .denkplek, .ai, .updates: InstKleur.groen
    case .pro, .over: InstKleur.amber
    }
  }
  /// Alleen wat deze bouw heeft: WhatsApp en Remote control in de kamelo.eu-versie, Updates met Sparkle.
  var zichtbaar: Bool {
    switch self {
#if !MELO_WHATSAPP
    case .whatsapp, .remote: false
#endif
#if !canImport(Sparkle)
    case .updates: false
#endif
#if !canImport(MLXLLM)
    case .mijnMappen: false   // de zoekmotor gebruikt EmbeddingGemma (MLX): alleen in de kamelo.eu-versie
#endif
    default: true
    }
  }
  static var groepen: [(kop: String?, onderdelen: [InstOnderdeel])] {
    [(L("Jij", "You"), [.algemeen, .profielen, .overJou, .privacy, .regels, .betalen]),
     (L("Wat Melo doet", "What Melo does"), [.taken, .mijnMappen, .verbindingen, .iphone, .whatsapp, .remote]),
     (L("Deze Mac", "This Mac"), [.denkplek, .ai, .updates]),
     ("Kamelo", [.pro, .over])]
      .map { ($0.0, $0.1.filter(\.zichtbaar)) }.filter { !$0.1.isEmpty }
  }
}

/// Instellingen los (alleen nog voor de plaatjes in Voorbeeld.swift). In de app staan ze in het hoofdvenster (Hoofd, App.swift).
struct Instellingen: View {
  @EnvironmentObject var melo: Melo
  @AppStorage("instOnderdeel") var keuze: InstOnderdeel = .algemeen
  var body: some View {
    InstPagina()
    .navigationTitle(keuze.naam)
    .frame(width: 820, height: 620)
  }
}

/// De onderdelen van Instellingen in de zijbalk. 9 nov ("settings moeten er ook beter uitzien. zo snap je", met een
/// Settings-scherm van appsnipp.com): groepen met een klein grijs kopje, elke rij een
/// rond icoon in de kameleontint van de groep, en onderaan het versienummer. Daarvoor (5 nov) tekst zonder iconen zoals Claude.
struct InstLijst: View {
  @AppStorage("instOnderdeel") var keuze: InstOnderdeel = .algemeen
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        // Over jou gewoon als rij bij Algemeen en Privacy (9 nov: "die over jou moet net zoals algemeen en privacy
        // staan"); de profielrij bovenaan (InstProfielRij) is daarmee weg.
        ForEach(InstOnderdeel.groepen, id: \.onderdelen) { g in
          let rijen = g.onderdelen
          if !rijen.isEmpty {
            if let kop = g.kop { Kopje(titel: kop) }
            ForEach(rijen) { o in
              InstZijRij(onderdeel: o, gekozen: keuze == o) { keuze = o }
                .accessibilityAddTraits(keuze == o ? .isSelected : [])
            }
          }
        }
        Text("Melo " + InstOver.versie).font(.system(size: 11)).foregroundStyle(.tertiary)
          .frame(maxWidth: .infinity).padding(.top, 32).padding(.bottom, Ruimte.groep)
      }
    }
    .scrollIndicators(.never)
  }
}

/// De zes kameleontinten, gelijk aan de iPhone (melo-ios App/Instellingen.swift). Eerst rustig (OKLCH L .58 C .14, zoals de
/// kameleon in studio/remotion/src/woordwiel/Woordwiel.tsx); 9 nov: "kleurtjes moeten wat vibranter". Nu OKLCH L ≈ .64
/// met zoveel kleur als sRGB toelaat (C .15–.20), blauw = het Melo-blauw. Wit erop is overal ongeveer 3:1 of meer.
enum InstKleur {
  static let blauw = Color(hex: 0x1A8CFF)
  static let teal = Color(hex: 0x00A7A8)
  static let groen = Color(hex: 0x25AB3A)
  static let amber = Color(hex: 0xC57800)
  static let oranje = Color(hex: 0xE15F0A)
  static let roze = Color(hex: 0xE64887)
}

/// Een rond icoon in een kameleontint met een wit teken.
struct InstIcoon: View {
  let naam: String
  let tint: Color
  var maat: CGFloat = 24
  var body: some View {
    Image(systemName: naam).font(.system(size: maat * 0.46, weight: .semibold)).foregroundStyle(.white)
      .frame(width: maat, height: maat).background(Circle().fill(tint))
      .accessibilityHidden(true)
  }
}

/// Eén onderdeel in de zijbalk van Instellingen: rond icoon, naam, licht grijs als hij gekozen is.
struct InstZijRij: View {
  let onderdeel: InstOnderdeel
  let gekozen: Bool
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      HStack(spacing: Ruimte.bij) {
        InstIcoon(naam: onderdeel.icoon, tint: onderdeel.tint)
        Text(onderdeel.naam).font(.system(size: 13, weight: .medium)).lineLimit(1)
        Spacer(minLength: 0)
      }
      .padding(.horizontal, Ruimte.bij).padding(.vertical, Ruimte.tegen)
      .background(gekozen ? Color.primary.opacity(0.08) : boven ? Color.primary.opacity(0.04) : .clear,
                  in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { boven = $0 }
  }
}

/// De pagina van het gekozen onderdeel: over de hele breedte, met de naam als kop, één regel uitleg, en daaronder de rijen.
struct InstPagina: View {
  @EnvironmentObject var melo: Melo
  @AppStorage("instOnderdeel") var keuze: InstOnderdeel = .algemeen
  var body: some View {
    let o = keuze.zichtbaar ? keuze : .algemeen
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: Ruimte.groep) {
        InstIcoon(naam: o.icoon, tint: o.tint, maat: 34)
        Text(o.naam).font(.system(size: 22, weight: .semibold)).tracking(-0.3)
      }
      Text(o.uitleg).font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, Ruimte.tegen)
      Group {
        switch o {
        case .algemeen: InstAlgemeen()
        case .profielen: InstProfielen()
        case .betalen: InstBetalen()
        case .overJou: InstOverJou(geheugen: melo.geheugen)
        case .privacy: InstPrivacy()
        case .regels: InstRegels()
        case .taken: InstTaken()
#if canImport(MLXLLM)
        case .mijnMappen: InstMijnMappen()
#else
        case .mijnMappen: EmptyView()
#endif
        case .verbindingen: ConnectorsOverzicht(kop: false)
        case .iphone: InstVorm { InstIPhone() }
#if MELO_WHATSAPP
        case .whatsapp: InstVorm { WhatsAppSecties() }
        case .remote: InstVorm { InstRemoteControl() }
#else
        case .whatsapp, .remote: EmptyView()
#endif
        case .denkplek: InstDenkplek()
        case .ai: InstAI()
        case .updates: InstUpdates()
        case .pro: InstPro()
        case .over: InstOver()
        }
      }
      // Geen eigen ruimte meer: het eerste kopje van InstVorm staat er zelf Ruimte.sectie onder (spacing, 15 nov).
    }
    // De hele breedte van het venster, links en rechts dezelfde marge (5 nov: "gebruik het gehele scherm in de settings").
    .padding(.horizontal, Ruimte.los).padding(.top, 32)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .id(o)
  }
}

/// De rijen van een onderdeel: per Section een klein kopje, dan de rijen samen in één kaart met dunne lijnen ertussen
/// (28 nov: "maak het design strakker ... de gehele melo app", naar Mobbin: Descript, AirOps, Base44). Eerst stond elke rij
/// los op de pagina met een lijn eronder (15 nov).
struct InstVorm<Inhoud: View>: View {
  @ViewBuilder var inhoud: Inhoud
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(sections: inhoud) { s in
          if !s.header.isEmpty {
            VStack(alignment: .leading, spacing: 0) { s.header }
              .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
              .padding(.top, Ruimte.groep + 8).padding(.bottom, Ruimte.bij).padding(.horizontal, 4)
          } else {
            Spacer().frame(height: Ruimte.groep + 8)
          }
          VStack(alignment: .leading, spacing: 0) {
            ForEach(subviews: s.content) { rij in
              if rij.id != s.content.first?.id { Divider().padding(.leading, 12) }
              rij.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 10)
            }
          }
          .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(nsColor: .textBackgroundColor)))
          .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.09)))
          if !s.footer.isEmpty {
            VStack(alignment: .leading, spacing: 0) { s.footer }.font(.system(size: 12)).foregroundStyle(.secondary)
              .padding(.top, Ruimte.bij).padding(.horizontal, 4)
          }
        }
      }
      .padding(.bottom, Ruimte.los)
      .buttonStyle(RandKnop())
    }
    .scrollIndicators(.never)
  }
}

/// Een knop zoals bij ElevenLabs: wit, dunne rand, ronde hoeken.
struct RandKnop: ButtonStyle {
  @Environment(\.isEnabled) private var aan
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font(.system(size: 13, weight: .medium))
      .foregroundStyle(aan ? (c.role == .destructive ? Color.red : Color.primary) : Color.secondary.opacity(0.6))
      .padding(.horizontal, 14).padding(.vertical, 7)
      .background(Color(nsColor: .textBackgroundColor).opacity(c.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.primary.opacity(c.isPressed ? 0.25 : 0.14)))
      .shadow(color: .black.opacity(0.04), radius: 1, y: 1)
  }
}

/// Een schakelaar als rij: links de naam (en eventueel een tweede regel), rechts de schakelaar.
struct RijSchakel: ToggleStyle {
  func makeBody(configuration c: Configuration) -> some View {
    HStack(spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) { c.label }.font(.system(size: 13.5))
      Spacer(minLength: Ruimte.groep)
      Toggle("", isOn: c.$isOn).labelsHidden().toggleStyle(.switch).tint(Color(hex: 0x1A8CFF))
    }
  }
}

struct InstSchakel<Extra: View>: View {
  let icoon: String
  let kleur: Color
  let titel: String
  let uitleg: String
  @Binding var aan: Bool
  @ViewBuilder var extra: Extra
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(titel).font(.system(size: 13, weight: .medium))
        Text(uitleg).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: Ruimte.groep)
      extra
      Toggle("", isOn: $aan).labelsHidden().toggleStyle(.switch).tint(Color(hex: 0x1A8CFF))
    }
  }
}
extension InstSchakel where Extra == EmptyView {
  init(icoon: String, kleur: Color, titel: String, uitleg: String, aan: Binding<Bool>) {
    self.init(icoon: icoon, kleur: kleur, titel: titel, uitleg: uitleg, aan: aan) { EmptyView() }
  }
}

/// Een rij: links de naam met daaronder wat er staat (of de uitleg), rechts een status of knop.
struct InstRij<Rechts: View>: View {
  let titel: String
  /// Onder de naam, zoals bij ElevenLabs (26 okt); `regel` gaat voor (een melding of de prijs).
  var uitleg: String? = nil
  var regel: String? = nil
  @ViewBuilder var rechts: Rechts
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(titel).font(.system(size: 13, weight: .medium))
        if let tweede = regel ?? uitleg { Text(tweede).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
      }
      Spacer(minLength: Ruimte.groep)
      rechts
    }
  }
}

/// Een korte status rechts in een rij, als grijze tekst zoals in Systeeminstellingen (1 nov: "dit moet cleaner", geen
/// gekleurde pillen meer). `goed` blijft voor de aanroepers, maar kleurt niet meer.
struct InstStand: View {
  let tekst: String
  var goed = true
  var body: some View {
    Text(tekst).font(.system(size: 13)).foregroundStyle(.secondary)
  }
}

/// Een rij die een pagina opent: de hele rij is de knop, rechts een klein pijltje (1 nov, in plaats van losse knoppen).
struct InstLink: View {
  let titel: String
  var uitleg: String? = nil
  let url: String
  var body: some View {
    Link(destination: URL(string: url)!) {
      InstRij(titel: titel, uitleg: uitleg) {
        Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .medium)).foregroundStyle(.tertiary)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}

// MARK: Algemeen

struct InstAlgemeen: View {
  @State private var bijInloggen = SMAppService.mainApp.status == .enabled
  @State private var inlogFout: String?
  var body: some View {
    InstVorm {
      // Taal en land (17 nov, TaalRegio.swift): dezelfde kiezer als de pil op het welkomscherm.
      Section { TaalRegioKiezer().nieuwTip(.taalRegio) } header: { Text(L("Taal en land", "Language and region", "Sprache und Land")) }
      // Een eigen naam voor Melo (28 nov, Kennismaken.swift): Melo, drie voorstellen of je eigen naam.
      Section { NaamKiezer() } header: { Text(L("Naam", "Name")) }
      Section {
        SneltoetsKeuze().functieTip(.snelVragen)
#if MELO_DIRECT
        DicteerKeuze()   // dicteer overal: Fn vasthouden, praten, loslaten (Dicteren.swift)
#endif
        Toggle(isOn: Binding(get: { bijInloggen }, set: zetInloggen)) {
          Text(L("Open bij inloggen", "Open at login"))
#if MELO_WHATSAPP
          Text(inlogFout ?? L("Zo blijven WhatsApp en je taken werken na een herstart.", "So WhatsApp and your tasks keep working after a restart.")).font(.system(size: 13)).foregroundStyle(inlogFout == nil ? Color.secondary : Color.red)
#else
          Text(inlogFout ?? L("Zo draaien je taken op tijd, ook na een herstart.", "So your tasks run on time, even after a restart.")).font(.system(size: 13)).foregroundStyle(inlogFout == nil ? Color.secondary : Color.red)
#endif
        }
        .toggleStyle(RijSchakel())
#if MELO_WHATSAPP
        .help(L("Zo blijven WhatsApp en je taken werken na een herstart.", "So WhatsApp and your tasks keep working after a restart."))
#else
        .help(L("Zo draaien je taken op tijd, ook na een herstart.", "So your tasks run on time, even after a restart."))
#endif
      }
      Section { MenubalkRij() }
      // Welke kaarten het beginscherm toont (14 nov, StartWidgets.swift). Weghalen kan ook met rechtsklik op een kaart.
      Section { BeginschermSchakelaars() } header: { Text(L("Beginscherm", "Start screen")) } footer: {
        Text(L("Een kaart staat er alleen als er iets te tonen is. Rechtsklik op een kaart om hem weg te halen.", "A card only shows when there's something to show. Right-click a card to remove it."))
      }
      // Je ochtend (18 nov, JeOchtend.swift): welke groepen het scherm toont.
      Section { OchtendSchakelaars() } header: { Text(L("Je ochtend", "Your morning")) }
      // De stem van Melo (10 nov, stem-supertonic): de natuurlijke stem ophalen en kiezen (Supertonic.swift, Stembron.swift).
      if SupertonicModel.beschikbaar { InstStem().functieTip(.stem) }
    }
  }
  func zetInloggen(_ aan: Bool) {
    do {
      if aan { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
      inlogFout = nil
    } catch {
      inlogFout = L("Dat lukte niet. Zet Melo aan in Systeeminstellingen → Algemeen → Inlogonderdelen.", "That didn’t work. Turn on Melo in System Settings → General → Login Items.")
    }
    bijInloggen = SMAppService.mainApp.status == .enabled
  }
}

struct LeertSchakelaar: View {
  @ObservedObject var geheugen: Geheugen
  var body: some View {
    Toggle(isOn: Binding(get: { geheugen.profiel.leert }, set: { geheugen.zetLeert($0) })) {
      Text(L("Melo leert je kennen", "Melo gets to know you"))
      Text(L("Onthoudt vanzelf wat blijvend is, zoals je naam of werk. Uit: er komt niets bij.", "Remembers what’s lasting, like your name or work. Off: nothing new is added.")).font(.system(size: 13)).foregroundStyle(.secondary)
    }
    .toggleStyle(RijSchakel())
    .help(L("Onthoudt vanzelf wat blijvend is, zoals je naam of werk. Uit: er komt niets bij.", "Remembers what’s lasting, like your name or work. Off: nothing new is added."))
  }
}

// MARK: Over jou

struct InstOverJou: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject var geheugen: Geheugen
  @Environment(\.openWindow) private var openWindow
  @State private var vraagWis = false
  var body: some View {
    let n = geheugen.profiel.feiten.count
    // Ook als Over jou leeg is maar er gesprekken, taken of WhatsApp-gegevens staan (data-audit 5 nov, D-09).
    let kanWissen = !geheugen.leeg || Kluis.heeftIets
    InstVorm {
      Section { LeertSchakelaar(geheugen: geheugen) }
      Section {
        InstRij(titel: n == 0 ? L("Nog niets onthouden", "Nothing remembered yet") : n == 1 ? L("1 ding onthouden", "1 thing remembered") : L("\(n) dingen onthouden", "\(n) things remembered"),
                uitleg: L("Bekijk wat Melo weet, met waar het vandaan komt. Pas aan of vergeet één ding.", "See what Melo knows and where it came from. Change or forget one thing.")) {
          Button(L("Bekijk", "View")) { melo.keuze = .overJou; openWindow(id: "melo") }
        }
        InstRij(titel: L("Versleuteld op deze Mac", "Encrypted on this Mac"),
                uitleg: Sleutel.plek.map { L("Over jou en je gesprekken. Sleutel: \($0) van deze Mac; zonder die sleutel zijn de bestanden onleesbaar.", "About you and your chats. Key: this Mac’s \($0); without it the files can’t be read.") } ?? L("Nog niets bewaard.", "Nothing saved yet.")) {
          Button(L("Toon in Finder", "Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([Kluis.bestand]) }
            .disabled(!FileManager.default.fileExists(atPath: Kluis.bestand.path))
        }
      }
      // Download je gegevens (28 nov, GegevensDownload.swift), naast importeren (Overnemen) en Vergeet alles.
      Section { GegevensDownloadRij(geheugen: geheugen) }
      Section {
        Button(L("Vergeet alles…", "Forget everything…"), role: .destructive) { vraagWis = true }
          .foregroundStyle(kanWissen ? Color.red : Color.secondary).disabled(!kanWissen)
      }
    }
    .alert(L("Alles vergeten wat Melo over je weet?", "Forget everything Melo knows about you?"), isPresented: $vraagWis) {
      Button(L("Annuleer", "Cancel"), role: .cancel) {}
      Button(L("Vergeet alles", "Forget everything"), role: .destructive) { geheugen.vergeetAlles() }
    } message: {
      Text(L("Je eigen woorden, alles wat Melo onthield, je gesprekken en taken, wat Melo voor WhatsApp bijhield en de sleutel worden van deze Mac gewist. Er is geen kopie, dus dit kan niet ongedaan worden gemaakt.",
             "Your own words, everything Melo remembered, your chats and tasks, what Melo kept for WhatsApp and the key are erased from this Mac. There is no copy, so this can’t be undone."))
    }
  }
}

// MARK: Verbindingen

/// In welke agenda Melo afspraken zet (Plannen.agenda). Elke agenda die op deze Mac staat, ook Google of Exchange (toegevoegd
/// in Systeeminstellingen → Internetaccounts). Kiezen kan pas als Melo je agenda mag lezen; anders de standaard van Apple Agenda.
struct AgendaKeuze: View {
  @AppStorage(Plannen.agendaKeuze) private var keuze = ""
  @State private var agendas: [(id: String, naam: String)] = []
  @State private var mag = EKEventStore.authorizationStatus(for: .event) == .fullAccess
  var body: some View {
    InstRij(titel: L("Nieuwe afspraken", "New events"),
            uitleg: mag ? L("Ook Google Agenda, als die op deze Mac staat (Systeeminstellingen → Internetaccounts).", "Google Calendar too, if it's on this Mac (System Settings → Internet Accounts).")
                        : L("In je standaardagenda. Kiezen kan zodra Melo je agenda mag zien.", "In your default calendar. You can choose once Melo may see your calendar.")) {
      if mag {
        Picker("", selection: $keuze) {
          Text(L("Standaard", "Default")).tag("")
          ForEach(agendas, id: \.id) { Text($0.naam).tag($0.id) }
        }
        .labelsHidden().fixedSize()
      } else {
        Button(L("Geef toegang", "Allow")) { Task { mag = (try? await EKEventStore().requestFullAccessToEvents()) == true; laad() } }
      }
    }
    .onAppear(perform: laad)
  }
  private func laad() {
    guard mag else { return }
    let w = EKEventStore()
    agendas = w.calendars(for: .event).filter(\.allowsContentModifications)
      .sorted { ($0.source.title, $0.title) < ($1.source.title, $1.title) }
      .map { ($0.calendarIdentifier, $0.source.title.isEmpty ? $0.title : "\($0.title) · \($0.source.title)") }
  }
}

// InstVerbindingen is sinds 5 nov ConnectorsOverzicht (ConnectorsOverzicht.swift).

// MARK: Taken

struct InstTaken: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var lijst = TakenLijst.gedeeld
  @Environment(\.openWindow) private var openWindow
  @State private var meldingen: UNAuthorizationStatus?
  var body: some View {
    let n = lijst.taken.count
    InstVorm {
      Section {
        InstRij(titel: n == 0 ? L("Nog geen taken", "No tasks yet") : n == 1 ? L("1 taak", "1 task") : L("\(n) taken", "\(n) tasks"),
                uitleg: L("Wat Melo op een vast moment voor je doet. Vraag het in de chat: “Zet elke ochtend mijn dag klaar.”", "What Melo does for you at a set time. Ask in the chat: “Prepare my day every morning.”")) {
          Button(L("Bekijk", "View")) { melo.keuze = .taken; openWindow(id: "melo") }
        }
        InstRij(titel: L("Meldingen", "Notifications"), uitleg: L("Melo laat weten wanneer een taak klaar is.", "Melo tells you when a task is done.")) {
          InstStand(tekst: meldingen == .authorized || meldingen == .provisional ? L("Aan", "On") : L("Uit", "Off"), goed: meldingen == .authorized || meldingen == .provisional)
          if meldingen == .denied {
            Button(L("Zet aan", "Turn on")) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!) }
          }
        }
      }
#if MELO_WHATSAPP
      // Melo let voor je op (28 okt): botsingen, vluchten, verjaardagen; als melding, of als appje met WhatsApp Pro.
      Section { InstVoorstellen() } header: { Text(L("Melo let voor je op", "Melo looks out for you")) }
#endif
      Section {
        InstRij(titel: L("Melo vraagt eerst", "Melo asks first"),
                uitleg: L("Een afspraak, herinnering of mail gaat pas weg of in je agenda als jij ja zegt.", "An appointment, reminder or email only goes out or into your calendar after you say yes.")) {
          Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
        }
      }
    }
    // Zonder app-bundel (voorbeeld.sh) bestaat het meldingencentrum niet.
    .task { if Bundle.main.bundleIdentifier != nil { meldingen = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus } }
  }
}

// MARK: Privacy

struct InstPrivacy: View {
  @AppStorage(Zoeken.instelling) var zoeken = false
  @EnvironmentObject var melo: Melo
  @EnvironmentObject var browsers: Browsers
  /// Delete data (GegevensWissen.swift, 28 okt).
  @State private var vraagWis = false
  @State private var wist = false
  /// Je apparaten (canvas v150): een subpagina binnen Privacy, met terug.
  @State private var apparaten = false
#if MELO_WHATSAPP
  @ObservedObject private var wa = WhatsAppMac.gedeeld
#endif
  var body: some View {
    if apparaten {
      VStack(alignment: .leading, spacing: 0) {
        Button { withAnimation(Beweging.veer(0.42, 0.1)) { apparaten = false } } label: {
          HStack(spacing: 4) { Image(systemName: "chevron.left"); Text(L("Privacy", "Privacy")) }.font(.system(size: 15, weight: .semibold)).contentShape(.rect)
        }
        .buttonStyle(.plain).padding(.leading, 24).padding(.top, 16)
        StrakApparaten(mac: true)
      }
      .transition(Beweging.komt(.move(edge: .trailing).combined(with: .opacity)))
    } else {
      lijst.transition(Beweging.komt(.move(edge: .leading).combined(with: .opacity)))
    }
  }
  private var lijst: some View {
    InstVorm {
      Section {
        InstRij(titel: L("Je apparaten", "Your devices"), uitleg: L("Welke apparaten je chats kunnen lezen.", "Which devices can read your chats.")) {
          Button(L("Bekijk", "View")) { withAnimation(Beweging.veer(0.42, 0.1)) { apparaten = true } }
        }
      } header: { Text(L("Je account", "Your account")) }
      Section {
        // 29 nov: de chat gaat nu via de privé-cloud (Tinfoil), dus niet meer "blijven hier".
        InstRij(titel: L("Je vragen in Melo", "Your questions in Melo"), uitleg: L("Gaan versleuteld naar de privé-cloud. Wij kunnen niet lezen wat je vraagt.", "Go encrypted to the private cloud. We can’t read what you ask.")) {
          InstStand(tekst: L("Versleuteld", "Encrypted"))
        }
        InstRij(titel: L("Gesprekken", "Chats"), uitleg: L("Blijven versleuteld op deze Mac. Verwijder er één met de rechtermuisknop in de zijbalk.", "Stay encrypted on this Mac. Delete one with a right-click in the sidebar.")) {
          InstStand(tekst: L("Versleuteld", "Encrypted"))
        }
        InstRij(titel: L("Over jou", "About you"), uitleg: L("Versleuteld op deze Mac, met een sleutel die alleen deze Mac heeft.", "Encrypted on this Mac, with a key only this Mac has.")) {
          InstStand(tekst: L("Versleuteld", "Encrypted"))
        }
        InstRij(titel: L("Browser", "Browser"), uitleg: L("Een vraag uit de browser gaat rechtstreeks naar Melo op deze Mac.", "A question from the browser goes straight to Melo on this Mac.")) {
          InstStand(tekst: L("Blijft hier", "Stays here"))
        }
      } header: {
        Text(L("Wat deze Mac verlaat", "What leaves this Mac"))
      }
      Section {
        InstRij(titel: L("Zoeken op het web", "Web search"),
                uitleg: zoeken ? L("Alleen de zoekterm die jij goedkeurt gaat naar \(Zoeken.motorKort). ", "Only the query you approve goes to \(Zoeken.motorKort). ") + Zoeken.ipZin
                               + (Zoeken.viaRelay && Zoekbewijs.heeft ? L(" Met Pro: onbeperkt.", " With Pro: unlimited.") : "")
                               : L("Uit: er gaat niets heen.", "Off: nothing goes anywhere.")) {
          InstStand(tekst: zoeken ? L("Zoekterm", "Query") : L("Uit", "Off"), goed: !zoeken)
        }
#if MELO_WHATSAPP
        InstRij(titel: "WhatsApp",
                uitleg: wa.gekoppeld ? L("Via WhatsApp (Meta) en de server van Kamelo. Die bewaart je nummer versleuteld en het gesprek een dag, zonder IBAN of e-mail. Mac uit: de server antwoordt.",
                                         "Through WhatsApp (Meta) and Kamelo’s server. It keeps your number encrypted and the chat for a day, without IBAN or email. Mac off: the server answers.")
                                     : L("Niet gekoppeld: er gaat niets heen.", "Not linked: nothing goes anywhere.")) {
          InstStand(tekst: wa.gekoppeld ? L("Via Kamelo", "Via Kamelo") : L("Uit", "Off"), goed: !wa.gekoppeld)
        }
#endif
#if canImport(Sparkle)
        InstRij(titel: L("Updates", "Updates"), uitleg: L("Melo vraagt kamelo.eu of er een nieuwe versie is. Daarbij gaat alleen het versienummer mee.", "Melo asks kamelo.eu if there’s a new version. Only the version number is sent.")) {
          InstStand(tekst: L("Versienummer", "Version"), goed: false)
        }
#endif
      } header: {
        Text(L("Alleen wat jij goedkeurt of aanzet", "Only what you approve or turn on"))
      }
      // iCloud-sync (12 nov, ICloudSync.swift): standaard uit, Over jou en de Melo-map, nooit gesprekken.
      ICloudSyncSectie()
      Section {
        InstRij(titel: L("Geen account", "No account"), uitleg: L("Er is niets om in te loggen. Kamelo weet niet wie je bent.", "There’s nothing to sign in to. Kamelo doesn’t know who you are.")) {
          Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
        }
      } footer: {
        Link(L("Lees hoe het werkt op kamelo.eu/security", "Read how it works at kamelo.eu/security"), destination: URL(string: "https://kamelo.eu/security")!)
          .font(.system(size: 11))
      }
      Section {
        InstRij(titel: L("Gegevens wissen", "Delete data"),
                uitleg: L("Alles wat Melo van je bewaart op deze Mac: gesprekken, Over jou, taken, rekeningen, WhatsApp en je instellingen.",
                          "Everything Melo keeps about you on this Mac: chats, About you, tasks, bills, WhatsApp and your settings.")) {
          Button(L("Wis…", "Delete…"), role: .destructive) { vraagWis = true }.disabled(wist)
        }
      }
    }
    .alert(L("Alle gegevens wissen?", "Delete all data?"), isPresented: $vraagWis) {
      Button(L("Annuleer", "Cancel"), role: .cancel) {}
      Button(L("Wis alles", "Delete everything"), role: .destructive) {
        wist = true
        Task { await GegevensWissen.wis(geheugen: melo.geheugen, browsers: browsers); wist = false }
      }
    } message: {
      Text(L("Je gesprekken, Over jou, taken, duimpjes, rekeningen, de WhatsApp-koppeling en je instellingen gaan van deze Mac. Er is geen kopie, dus dit kan niet ongedaan worden gemaakt.",
             "Your chats, About you, tasks, ratings, bills, the WhatsApp link and your settings are erased from this Mac. There is no copy, so this can’t be undone."))
    }
  }
}

// MARK: Melo Pro

struct InstPro: View {
#if MELO_WHATSAPP
  @ObservedObject private var wa = WhatsAppMac.gedeeld
  var actief: Bool { wa.pro }
#else
  var actief: Bool { false }
#endif
  var body: some View {
    InstVorm {
      Section {
#if MELO_WHATSAPP
        // 28 nov ("eerste 7 dagen 5,99 en daarna gwn normaal"): geen gratis proef. Betalen gaat via Naar betalen hieronder.
        InstRij(titel: "Melo Pro", uitleg: L("Opzeggen kan elke maand.", "Cancel any month."),
                regel: L("De eerste 7 dagen € 5,99, daarna € 6,99 per maand.", "€5.99 for the first 7 days, then €6.99 a month.")) {
          InstStand(tekst: actief ? L("Actief", "Active") : L("Niet actief", "Not active"), goed: actief)
        }
#else
        // In de App Store-versie geen link om buiten de App Store te kopen (regels van Apple).
        InstRij(titel: "Melo Pro", uitleg: L("Melo op WhatsApp. Melo op deze Mac blijft gratis.", "Melo on WhatsApp. Melo on this Mac stays free.")) {
          InstStand(tekst: L("Binnenkort", "Coming soon"), goed: false)
        }
        // Herstel aankopen (2 dec, App Review 3.1.1): de App Store opnieuw vragen wat je hebt, dan het bewijs (KluisToegang).
        InstRij(titel: L("Herstel aankopen", "Restore purchases"), regel: herstelMelding) {
          Button(L("Herstel", "Restore")) {
            Task { let s = await KluisToegang.herstel(); herstelMelding = s == .ok ? L("Je abonnement is hersteld.", "Your subscription has been restored.") : KluisToegang.klaarTekst(s, plan: "Pro", testFlight: false).regel }
          }.controlSize(.small)
        }
#endif
      }
#if MELO_WHATSAPP
      // Betalen op de Mac (28 nov): kies het abonnement, betaal via Stripe in de browser. Prijzen staan op de betaalpagina zelf,
      // zodat ze op één plek staan (wa.kamelo.eu) zolang de prijskaart nog niet vastligt.
      Section(L("Abonnement", "Plan")) {
        InstRij(titel: L("Abonnement", "Plan"), uitleg: wa.niveau.map { String(format: L("Nu: %@", "Now: %@"), Self.naam($0)) }) {
          Picker("", selection: $keuze) { ForEach(KluisNiveau.allCases, id: \.self) { Text(Self.naam($0)).tag($0) } }
            .labelsHidden().fixedSize()
        }
        InstRij(titel: L("Betaal per", "Pay per")) {
          Picker("", selection: $perJaar) { Text(L("Maand", "Month")).tag(false); Text(L("Jaar", "Year")).tag(true) }
            .labelsHidden().pickerStyle(.segmented).fixedSize()
        }
        InstRij(titel: L("Betalen", "Pay"), regel: betaalMelding) {
          Button(bezig ? L("Even geduld…", "One moment…") : L("Naar betalen", "Go to payment")) { betaal() }
            .buttonStyle(.borderedProminent).controlSize(.small).disabled(bezig)
        }
      }
      // Gezin zoals Netflix: wie betaalt, nodigt uit; ieder ander lid doet mee met de code, op zijn eigen account.
      Section(L("Gezin", "Family")) {
        if wa.gezinBetaler {
          InstRij(titel: L("Nodig iemand uit", "Invite someone"), regel: uitnodigCode.map { String(format: L("Code: %@ (7 dagen, één keer)", "Code: %@ (7 days, once)"), $0) }) {
            Picker("", selection: $uitnodigOuder) { Text(L("Kind", "Child")).tag(false); Text(L("Ouder", "Parent")).tag(true) }
              .labelsHidden().pickerStyle(.segmented).fixedSize()
            Button(L("Maak code", "Make code")) { Task { uitnodigCode = await wa.gezinUitnodig(ouder: uitnodigOuder) ?? L("lukte niet", "didn’t work"); leden = await wa.gezinLeden() } }
              .controlSize(.small)
          }
          ForEach(leden) { l in
            InstRij(titel: l.naam, uitleg: l.rol == "ouder" ? L("Ouder", "Parent") : L("Kind", "Child")) {
              Button(L("Haal weg", "Remove")) { Task { await wa.gezinWeg(l.id); leden = await wa.gezinLeden() } }.controlSize(.small)
            }
          }
        } else {
          InstRij(titel: L("Code van je gezin", "Your family’s code"), regel: doeMeeMelding) {
            TextField(L("Je naam", "Your name"), text: $doeMeeNaam).frame(width: 110)
            TextField("ABCD-EFGH", text: $doeMeeCode).frame(width: 100)
            Button(L("Doe mee", "Join")) { doeMee() }.controlSize(.small).disabled(doeMeeCode.count < 8 || !wa.gekoppeld)
          }
        }
      }
      .task { if wa.gezinBetaler { leden = await wa.gezinLeden() } }
#endif
      Section(L("Wat Pro erbij doet", "What Pro adds")) {
        // Zoeken is gratis in de app (DuckDuckGo vanaf deze Mac, 28 okt); in WhatsApp zoekt Melo alleen met Pro.
        punt("message", L("Melo op WhatsApp, waar je ook bent, ook om te zoeken", "Melo on WhatsApp, wherever you are, search included"))
#if MELO_WHATSAPP
        punt("laptopcomputer.and.iphone", L("Remote control: je Mac doet het werk, jij appt", "Remote control: your Mac does the work while you text"))
        punt("bell.badge", L("Melo appt jou: je dag, herinneringen, voorstellen", "Melo messages you: your day, reminders, suggestions"))
#endif
      }
    }
  }
  func punt(_ icoon: String, _ tekst: String) -> some View {
    Label { Text(tekst) } icon: { Image(systemName: icoon).foregroundStyle(Color.meloBlauw) }
  }
  static func naam(_ n: KluisNiveau) -> String {
    switch n {
    case .pro: "Pro"
    case .max: "Max"
    case .gezin: L("Gezin", "Family")
    case .gezinplus: L("Gezin Plus", "Family Plus")
    }
  }
#if !MELO_WHATSAPP
  @State private var herstelMelding: String?
#endif
#if MELO_WHATSAPP
  @State private var keuze: KluisNiveau = .pro
  @State private var perJaar = false
  @State private var bezig = false
  @State private var betaalMelding: String?
  @State private var uitnodigOuder = false
  @State private var uitnodigCode: String?
  @State private var leden: [WhatsAppMac.GezinsLid] = []
  @State private var doeMeeNaam = ""
  @State private var doeMeeCode = ""
  @State private var doeMeeMelding: String?
  private func doeMee() {
    Task {
      switch await wa.gezinDoeMee(code: doeMeeCode, naam: doeMeeNaam) {
      case 200: doeMeeMelding = L("Je hoort nu bij het gezin.", "You’re now part of the family."); doeMeeCode = ""
      case 404: doeMeeMelding = L("Die code ken ik niet, of hij is al gebruikt.", "I don’t know that code, or it has already been used.")
      case 409: doeMeeMelding = L("Het gezin is vol, of dit is je eigen gezin.", "The family is full, or this is your own family.")
      case 402: doeMeeMelding = L("Dat gezin betaalt nu niet.", "That family isn’t paying right now.")
      case nil: doeMeeMelding = L("Geen verbinding. Probeer het zo nog eens.", "No connection. Try again in a moment.")
      default: doeMeeMelding = L("Koppel eerst WhatsApp (Instellingen › WhatsApp). Je abonnement hoort bij je account.", "Link WhatsApp first (Settings › WhatsApp). Your plan belongs to your account.")
      }
    }
  }
  private func betaal() {
    bezig = true; betaalMelding = nil
    Task {
      let r = await wa.betaalLink(keuze, jaar: perJaar)
      bezig = false
      switch r {
      case .success(let url): NSWorkspace.shared.open(url); betaalMelding = L("Betaal in je browser. Daarna staat het hier vanzelf.", "Pay in your browser. It shows up here by itself after that.")
      case .failure(.nietGekoppeld): betaalMelding = L("Koppel eerst WhatsApp (Instellingen › WhatsApp). Je abonnement hoort bij je account.", "Link WhatsApp first (Settings › WhatsApp). Your plan belongs to your account.")
      case .failure(.nietTeKoop): betaalMelding = L("Betalen kan nog niet.", "Payment isn’t available yet.")
      case .failure(.geenVerbinding): betaalMelding = L("Geen verbinding. Probeer het zo nog eens.", "No connection. Try again in a moment.")
      }
    }
  }
#endif
}

// MARK: Over Melo

struct InstOver: View {
  static var versie: String {
    let i = Bundle.main.infoDictionary
    guard let v = i?["CFBundleShortVersionString"] as? String else { return "1.1" }   // voorbeeld.sh: geen Info.plist
    return "\(v) (\(i?["CFBundleVersion"] as? String ?? "?"))"
  }
  var body: some View {
    InstVorm {
      Section {
        HStack(spacing: Ruimte.groep) {
          Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(width: 56, height: 56)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text("Melo").font(.system(size: 17, weight: .semibold))
#if MELO_DIRECT
            Text(L("Versie \(Self.versie), van kamelo.eu", "Version \(Self.versie), from kamelo.eu")).foregroundStyle(.secondary)
#else
            Text(L("Versie \(Self.versie)", "Version \(Self.versie)")).foregroundStyle(.secondary)
#endif
          }
        }
        .padding(.vertical, Ruimte.tegen)
      }
      Section {
        InstLink(titel: L("Hulp", "Help"), url: "https://kamelo.eu/help")
        MeldenRij()   // 28 nov: Probleem melden (MeldenBlad.swift)
        InstLink(titel: L("Vragen en ideeën", "Questions and ideas"), uitleg: "Discord", url: "https://discord.gg/m5fhtmmrk2")
        InstLink(titel: L("Privacybeleid", "Privacy policy"), url: "https://kamelo.eu/privacy")
        // Licenties (10 nov): Supertonic (MIT + OpenRAIL-M) en ONNX Runtime (MIT) moeten met de app mee (Licenties.txt).
        InstRij(titel: L("Licenties", "Licences")) { Button(L("Toon", "Show")) { licenties = true } }
      }
    }
    .sheet(isPresented: $licenties) {
      VStack(spacing: 0) {
        ScrollView {
          Text(Bundle.main.url(forResource: "Licenties", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
            .font(.system(size: 11, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(Ruimte.groep)
        }
        HStack { Spacer(); Button(L("Klaar", "Done")) { licenties = false }.keyboardShortcut(.defaultAction) }.padding(Ruimte.groep)
      }
      .frame(width: 640, height: 560)
    }
  }
  @State private var licenties = false
}

/// De stem van Melo (10 nov 2026, stem-supertonic): eerst een vraag of je de natuurlijke stem (Supertonic, 397 MB) wilt ophalen,
/// daarna twee stemmen met een proefknop. Uit = de stem van Apple (Stem.swift), zoals voorheen. Zelfde keuze als op de iPhone.
struct InstStem: View {
  // 11 nov ("gebruik die beter stemmen als standaard"): Automatisch bovenaan met de stem die het nu is. Automatisch
  // kiest een stem van Apple in Premium of Verbeterd, anders Supertonic als die er staat (Stem.bron). Het ophalen van
  // Supertonic staat eronder, niet meer als hoofdweg.
  @ObservedObject private var download = SupertonicDownload.gedeeld
  @State private var keuze = Spreekstem.keuze ?? "auto"
  /// De stemmen van Apple voor deze taal, de beste eerst (Stem.lijst; 14 nov, zoals Instellingen › Stem op de iPhone).
  @State private var stemmen: [AVSpeechSynthesisVoice] = []
  @State private var speelt: String?
  @State private var vraagDownload = false
  @State private var vraagWis = false
  private let taal = Spraak.taal.identifier
  private var proefZin: String { L("Hoi, ik ben Melo. Zo klink ik als ik je antwoord voorlees.", "Hi, I'm Melo. This is how I sound when I read your answer aloud.") }
  /// Wat Automatisch nu kiest, als naam.
  private var automatischNaam: String {
    let b = Stem.bron(keuze: nil, besteApple: Stem.beste(taal)?.quality.rawValue, model: download.stand == .klaar,
                      taalKan: SupertonicModel.talen.contains(String(taal.prefix(2))))
    if case .supertonic(let s) = b { return Spreekstem.naam(s) }
    return Stem.naam(taal)
  }
  var body: some View {
    Section {
      Picker(selection: Binding(get: { keuze }, set: { kies($0) })) {
        Text(L("Automatisch", "Automatic")).tag("auto")
        ForEach(stemmen, id: \.identifier) { v in
          Text(v.name + (Stem.soortNaam(v).map { " (\($0.lowercased()))" } ?? "") + " · " + Stem.land(v)).tag("apple:" + v.identifier)
        }
        if download.stand == .klaar {
          ForEach(SupertonicModel.stemmen, id: \.self) { s in Text(Spreekstem.naam(s)).tag(s) }
        }
      } label: {
        Text(L("Stem", "Voice"))
        if keuze == "auto" { Text(L("Nu: ", "Now: ") + automatischNaam).font(.system(size: 13)).foregroundStyle(.secondary) }
      }
      InstRij(titel: L("Luister", "Listen")) {
        Button(speelt == nil ? L("Speel", "Play") : L("Stop", "Stop")) { speelt == nil ? speel(keuze) : stop() }
      }
      if Stem.kanBeter(taal), keuze != "M5", keuze != "F3" {
        Text(Stem.tip).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      switch download.stand {
      case .klaar:
        InstRij(titel: L("Natuurlijke stem", "Natural voice"), uitleg: "Supertonic, \(SupertonicModel.grootteTekst)") {
          Button(L("Verwijder…", "Remove…"), role: .destructive) { vraagWis = true }
        }
      case .bezig(let deel):
        InstRij(titel: L("Natuurlijke stem ophalen…", "Downloading natural voice…")) {
          HStack(spacing: Ruimte.bij) { ProgressView(value: deel).frame(width: 140); Button(L("Stop", "Stop")) { download.stop() } }
        }
      case .geen, .fout:
        InstRij(titel: L("Natuurlijke stem", "Natural voice"),
                uitleg: { if case .fout(let f) = download.stand { return f }; return L("Supertonic: een stem die klinkt als een mens, op deze Mac en zonder internet.", "Supertonic: a voice that sounds like a person, on this Mac and without internet.") }()) {
          Button(L("Download (\(SupertonicModel.grootteTekst))…", "Download (\(SupertonicModel.grootteTekst))…")) { vraagDownload = true }
        }
      }
    } header: { Text(L("Stem", "Voice")) }
    .onAppear { download.ververs(); Stem.vergeet(); stemmen = Stem.lijst(taal); keuze = huidige() }
    .onDisappear { stop() }
    .onChange(of: download.stand == .klaar) { _, klaar in if !klaar, keuze == "M5" || keuze == "F3" { keuze = "auto"; Spreekstem.kies(nil) } }
    .alert(L("Natuurlijke stem ophalen?", "Download the natural voice?"), isPresented: $vraagDownload) {
      Button(L("Annuleer", "Cancel"), role: .cancel) {}
      Button(L("Download", "Download")) { download.begin() }
    } message: {
      Text(L("Er gaat niets van jou mee. Daarna kun je deze stem kiezen; hij werkt op deze Mac, ook zonder internet.",
             "Nothing of yours is sent. After that you can pick this voice; it works on this Mac, also without internet."))
    }
    .alert(L("Natuurlijke stem verwijderen?", "Remove the natural voice?"), isPresented: $vraagWis) {
      Button(L("Annuleer", "Cancel"), role: .cancel) {}
      Button(L("Verwijder", "Remove"), role: .destructive) { stop(); download.verwijder() }
    } message: { Text(L("Dan leest Melo weer voor met de stem van Apple.", "Melo then reads aloud with the Apple voice again.")) }
  }
  /// Wat er nu gekozen is, als tag van de lijst: "auto", "M5"/"F3", of "apple:<id>" voor een stem van Apple.
  private func huidige() -> String {
    switch Spreekstem.keuze {
    case nil: return "auto"
    case "M5", "F3": return Spreekstem.keuze!
    default:
      let id = Stem.keuze(taal).flatMap { id in stemmen.contains { $0.identifier == id } ? id : nil } ?? stemmen.first?.identifier
      return id.map { "apple:" + $0 } ?? "auto"
    }
  }
  private func kies(_ k: String) {
    keuze = k
    if k.hasPrefix("apple:") { Stem.kies(String(k.dropFirst(6)), taal: taal); Spreekstem.kies("uit") }
    else { Stem.kies(nil, taal: taal); Spreekstem.kies(k == "auto" ? nil : k) }
    speel(k)
  }
  /// Speelt de proefzin met wat er nu gekozen is: "M5"/"F3" met Supertonic, anders zoals Melo zelf kiest (Stembron).
  private func speel(_ k: String) {
    speelt = k
    Voorlezer.gedeeld.speel([Voorlezen.Stuk(tekst: proefZin, pauze: 0)], taal: taal, stem: k == "M5" || k == "F3" ? k : nil) { speelt = nil }
  }
  private func stop() { Voorlezer.gedeeld.stop(); speelt = nil }
}

/// In de menubalk (was bij Taken): Melo blijft daar zodra je een taak hebt.
struct MenubalkRij: View {
  @ObservedObject private var lijst = TakenLijst.gedeeld
  var body: some View {
    InstRij(titel: L("In de menubalk", "In the menu bar"),
            uitleg: lijst.inMenubalk ? L("Melo blijft daar als je het venster sluit, zodat je taken op tijd draaien.", "Melo stays there when you close the window, so your tasks run on time.")
                                     : L("Zodra je een taak hebt, blijft Melo in de menubalk.", "Once you have a task, Melo stays in the menu bar.")) {
      InstStand(tekst: lijst.inMenubalk ? L("Aan", "On") : L("Uit", "Off"), goed: lijst.inMenubalk)
    }
  }
}

// MARK: AI

/// Welke AI Melo gebruikt (eigen pagina sinds 5 nov; was een rij in Algemeen) en of de AI van Apple klaar is (was in Over Melo).
struct InstAI: View {
  var model: (String, String, Bool) {
    switch SystemLanguageModel.default.availability {
    case .available: (L("Klaar", "Ready"), L("Draait op deze Mac.", "Runs on this Mac."), true)
    case .unavailable(.appleIntelligenceNotEnabled): (L("Staat uit", "Off"), L("Zet Apple Intelligence aan in Systeeminstellingen.", "Turn on Apple Intelligence in System Settings."), false)
    case .unavailable(.modelNotReady): (L("Wordt geladen", "Loading"), L("macOS zet het model nog op deze Mac.", "macOS is still setting up the model on this Mac."), false)
    case .unavailable(.deviceNotEligible): (L("Niet op deze Mac", "Not on this Mac"), L("Deze Mac kan Apple Intelligence niet draaien.", "This Mac can’t run Apple Intelligence."), false)
    default: (L("Niet beschikbaar", "Unavailable"), "", false)
    }
  }
  var body: some View {
    InstVorm {
#if canImport(MLXLLM)
      Section { SpecialistenKeuze() }   // Apple Intelligence of Gemma 4 op deze Mac (Gemma.swift, 27 okt)
#endif
      Section {
        let m = model
        InstRij(titel: L("AI van Apple", "Apple’s AI"), uitleg: m.1, regel: m.2 ? nil : m.1) { InstStand(tekst: m.0, goed: m.2) }
      }
    }
  }
}

// MARK: Updates

struct InstUpdates: View {
#if canImport(Sparkle)
  @State private var automatisch = Updates.gedeeld.automatisch
  @State private var beta = Updates.beta
#endif
  var body: some View {
    InstVorm {
#if canImport(Sparkle)
      Section {
        Toggle(isOn: Binding(get: { automatisch }, set: { automatisch = $0; Updates.gedeeld.automatisch = $0 })) {
          Text(L("Melo houdt zichzelf bij", "Melo keeps itself up to date"))
          Text(L("Van kamelo.eu, ondertekend door Kamelo en gecontroleerd door Apple.", "From kamelo.eu, signed by Kamelo and checked by Apple.")).font(.system(size: 13)).foregroundStyle(.secondary)
        }
        .toggleStyle(RijSchakel())
        .help(L("Van kamelo.eu, ondertekend door Kamelo en gecontroleerd door Apple.", "From kamelo.eu, signed by Kamelo and checked by Apple."))
        Toggle(isOn: Binding(get: { beta }, set: { beta = $0; Updates.beta = $0 })) {
          Text(L("Testversies ontvangen", "Get test versions"))
          Text(L("De nieuwste bouw zodra die klaar is, net als in TestFlight. Kan soms een foutje hebben.",
                 "The newest build as soon as it's ready, like in TestFlight. May sometimes have a bug.")).font(.system(size: 13)).foregroundStyle(.secondary)
        }
        .toggleStyle(RijSchakel())
        InstRij(titel: L("Versie", "Version") + " " + InstOver.versie) {
          Button(L("Zoek nu", "Check now")) { Updates.gedeeld.zoek() }
        }
      }
#endif
    }
  }
}

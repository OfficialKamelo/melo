// Startscherm met zes fototegels (29 nov 2026, canvas "Melo strakker", bord Mac · Start; "zet dit live dat ik het
// kan uittesten"). Groet en datum, twee kolommen met een gekleurde tegel en een foto rechts, daaronder de invoer.
// Een klik stelt de vraag (mail, week, geld) of zet het begin van een vraag in het veld (zoeken, tekst, iets anders).
// Foto's uit het canvas (Figma "Melo knoppen foto's"): Assets.xcassets › Tegel….
import SwiftUI

struct StartTegels: View {
  let naam: String
  var nu = Date()
  let vraag: (String) -> Void
  let vul: (String) -> Void
  let brief: (String) -> Void

  private struct Tegel { let titel: String; let foto: String; let kleur: UInt32; let doe: () -> Void }

  private var tegels: [Tegel] {
    [Tegel(titel: L("Ruim mijn mail op", "Tidy up my mail"), foto: "TegelMail", kleur: 0xE35549) { vraag(L("Ruim mijn mail op", "Tidy up my mail")) },
     Tegel(titel: L("Plan mijn week", "Plan my week"), foto: "TegelWeek", kleur: 0x5194E2) {
       vraag(L("Wat staat er deze week in mijn agenda, en wanneer heb ik tijd?", "What’s in my calendar this week, and when do I have time?")) },
     Tegel(titel: L("Zoek iets voor me uit", "Look something up for me"), foto: "TegelZoek", kleur: 0x8978D4) { vul(L("Zoek voor me uit: ", "Find out for me: ")) },
     Tegel(titel: L("Schrijf een tekst", "Write a text"), foto: "TegelTekst", kleur: 0xE9AF31) { vul(L("Schrijf een tekst over ", "Write a text about ")) },
     Tegel(titel: L("Wat kost me geld", "What costs me money"), foto: "TegelGeld", kleur: 0x3AAD9C) { vraag(L("Welke abonnementen heb ik?", "Which subscriptions do I have?")) },
     Tegel(titel: L("Iets anders", "Something else"), foto: "TegelAnders", kleur: 0xF48848) { vul("") }]
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 32) {
      VStack(alignment: .leading, spacing: 8) {
        Text(groet).font(.system(size: 40, weight: .semibold)).tracking(-0.8).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
        Text(datum).font(.system(size: 17)).foregroundStyle(.secondary)
      }
      LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
        ForEach(Array(tegels.enumerated()), id: \.offset) { _, t in StartTegel(titel: t.titel, foto: t.foto, kleur: Color(hex: t.kleur), actie: t.doe) }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var groet: String {
    let u = Calendar.current.component(.hour, from: nu)
    let v = (naam.isEmpty ? strakJouwNaam : naam).split(separator: " ").first.map(String.init) ?? ""   // 29 nov: je echte voornaam
    let g = u < 6 ? L("Goedenacht", "Good night") : u < 12 ? L("Goedemorgen", "Good morning") : u < 18 ? L("Goedemiddag", "Good afternoon") : L("Goedenavond", "Good evening")
    return v.isEmpty ? g : "\(g), \(v)"
  }
  private var datum: String {
    let f = DateFormatter(); f.locale = Locale(identifier: L("nl_NL", "en_GB")); f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    let t = f.string(from: nu); return t.prefix(1).uppercased() + t.dropFirst()
  }
}

private struct StartTegel: View {
  let titel: String
  let foto: String
  let kleur: Color
  let actie: () -> Void
  @State private var boven = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  var body: some View {
    Button(action: actie) {
      ZStack(alignment: .bottomLeading) {
        kleur
        GeometryReader { g in
          Image(foto).resizable().scaledToFill()
            .frame(width: g.size.width, height: g.size.height, alignment: .trailing)
            .scaleEffect(boven && !minderBeweging ? 1.05 : 1)
        }
        .clipped().accessibilityHidden(true)
        Text(titel).font(.system(size: 22, weight: .semibold)).tracking(-0.3).foregroundStyle(.white)
          .lineLimit(2).fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 200, alignment: .leading)
          .padding(.leading, 20).padding(.bottom, 18)
      }
      .frame(height: 152).frame(maxWidth: .infinity)
      .clipShape(.rect(cornerRadius: 20, style: .continuous))
      .scaleEffect(boven && !minderBeweging ? 1.02 : 1)
      .contentShape(.rect(cornerRadius: 20))
    }
    .buttonStyle(.plain)
    .onHover { h in withAnimation(Beweging.uit(0.2)) { boven = h } }
  }
}

/// De naam die je Melo gaf in het welkom van de eerste start (29 nov: "als je een andere naam als melo hebt ingevuld
/// moet dat wel worden aangepast hierboven"). Melo als je niets invulde. In de proef (-welkom) alleen in het geheugen.
enum MeloNaamKeuze {
  static let sleutel = "melo.eigenNaam"
  /// In de proef (-welkom) een eigen sleutel, zodat de naam na herstarten blijft (29 nov) en je echte naam niet raakt.
  static let proefSleutel = "melo.eigenNaam.proef"
  static var naam: String {
    let n = UserDefaults.standard.string(forKey: EersteStartOpslag.welkomProef ? proefSleutel : sleutel) ?? ""
    return n.isEmpty ? "Melo" : n.prefix(1).uppercased() + n.dropFirst()   // altijd met een hoofdletter (canvas v132)
  }
  static func zet(_ n: String) {
    let schoon = n.trimmingCharacters(in: .whitespacesAndNewlines)
    UserDefaults.standard.set(schoon, forKey: EersteStartOpslag.welkomProef ? proefSleutel : sleutel)
    NotificationCenter.default.post(name: .meloNaamVeranderd, object: nil)
  }
}
extension Notification.Name { static let meloNaamVeranderd = Notification.Name("meloNaamVeranderd") }

/// De naam van Melo als tekst die meeverandert zodra je hem in het welkom kiest.
struct MeloNaamTekst: View {
  @State private var naam = MeloNaamKeuze.naam
  var body: some View {
    Text(verbatim: naam).onReceive(NotificationCenter.default.publisher(for: .meloNaamVeranderd)) { _ in naam = MeloNaamKeuze.naam }
  }
}

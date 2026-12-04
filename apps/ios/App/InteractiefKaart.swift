// Oefentoets en flitskaarten ín het antwoord (Interactief.swift), zoals ChatGPT ze toont (5 nov: "kijk vooral naar hoe
// chatgpt design in antwoorden geeft. dat is belangrijk om te gebruiken"; referentie bewijs-interactief/chatgpt-*.jpg):
// een kop en één zin boven een wit vlak met een haarlijn, en daarin de toets zelf. Geen kaart die een nieuw scherm opent.
// - Toets: ‹ 1 van 8 › en een lampje voor de hint bovenaan; de vraag; opties met een letter in een rondje; meteen goed of
//   fout met uitleg; Volgende rechtsonder; aan het eind de score, de gemiste vragen, Alleen de foute en Opnieuw.
// - Kaarten: "Kaart 1 van 12" en een percentage, een balk in vakjes, een grijze kaart die je omdraait (tik of Toon antwoord),
//   Vorige en Volgende.
// Onder het vlak: Kopieer (de vragen als tekst) en Deel (een .html die in Safari werkt, Interactief.pagina).
// Afwijkingen van ChatGPT: geen labels of emoji (memory clean-een-kleur), Melo-blauw voor voortgang en het omgedraaide woord.
import SwiftUI
import FoundationModels

struct InteractiefKaart: View {
  let ding: Interactief.Ding
  private var taal: String { MeloTaal.nu.rawValue }

  static func intro(_ d: Interactief.Ding) -> String { Interactief.intro(d, taal: MeloTaal.nu.rawValue) }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(ding.titel).font(.system(size: meeschalend(22), weight: .semibold)).tracking(-0.3)
        .fixedSize(horizontal: false, vertical: true)
      Text(Self.intro(ding)).font(.system(size: meeschalend(16))).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      Group {
        if ding.soort == .toets { ToetsVlak(ding: ding) } else { KaartenVlak(ding: ding) }
      }
      .padding(18)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(uiColor: .systemBackground)))
      .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
      .padding(.top, 4)
      InteractiefAfsluiter(ding: ding, taal: taal)
    }
    .frame(maxWidth: 560, alignment: .leading)
    .frame(maxWidth: .infinity, alignment: .leading)
    .transition(.opacity)
    .accessibilityIdentifier("interactiefKaart")
  }
}

/// Kopieer en Deel onder het vlak, zoals onder een antwoord.
struct InteractiefAfsluiter: View {
  let ding: Interactief.Ding
  let taal: String
  @State private var gekopieerd = false
  @State private var bestand: URL?
  var body: some View {
    HStack(spacing: 18) {
      Button { UIPasteboard.general.string = Interactief.leesbaar(ding, taal: taal).replacingOccurrences(of: "**", with: ""); gekopieerd = true } label: {
        Image(systemName: gekopieerd ? "checkmark" : "doc.on.doc")
      }
      .accessibilityLabel(L("Kopieer", "Copy", "Kopieren"))
      if let bestand {
        ShareLink(item: bestand) { Image(systemName: "square.and.arrow.up") }
          .accessibilityLabel(L("Deel", "Share", "Teilen")).accessibilityIdentifier("interactiefDeel")
      }
    }
    .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).buttonStyle(.plain)
    .task { bestand = try? Interactief.bestand(ding, taal: taal) }
  }
}

// MARK: oefentoets

struct ToetsVlak: View {
  let ding: Interactief.Ding
  /// De vragen van deze ronde (alles, of alleen de foute).
  @State private var lijst: [Int] = []
  @State private var plek = 0
  /// Gekozen antwoord per vraag (index in ding.vragen).
  @State private var gekozen: [Int: Int] = [:]
  @State private var hintOpen: Set<Int> = []
  @State private var klaar = false

  private var nummer: Int { lijst.indices.contains(plek) ? lijst[plek] : 0 }
  private var fout: [Int] { lijst.filter { gekozen[$0] != nil && gekozen[$0] != ding.vragen[$0].goed } }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      // Elke vraag een eigen identiteit, zonder overgang: anders schoven de oude en de nieuwe vraag door elkaar (simulator 5 nov).
      if klaar { score } else if !lijst.isEmpty { vraag(ding.vragen[nummer], nummer).id("\(plek)-\(nummer)").transition(.identity) }
    }
    .onAppear { if lijst.isEmpty { lijst = Array(ding.vragen.indices) } }
  }

  private func vraag(_ v: Interactief.Vraag, _ n: Int) -> some View {
    let antwoord = gekozen[n]
    return VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 6) {
        Button { plek = max(0, plek - 1) } label: { Image(systemName: "chevron.left").frame(width: 28, height: 36).contentShape(Rectangle()) }.disabled(plek == 0)
          .accessibilityLabel(L("Vorige vraag", "Previous question", "Vorherige Frage"))
        Text(L("\(plek + 1) van \(lijst.count)", "\(plek + 1) of \(lijst.count)", "\(plek + 1) von \(lijst.count)"))
          .font(.system(size: meeschalend(14))).monospacedDigit().foregroundStyle(.secondary)
        Button { plek = min(lijst.count - 1, plek + 1) } label: { Image(systemName: "chevron.right").frame(width: 28, height: 36).contentShape(Rectangle()) }.disabled(antwoord == nil || plek + 1 >= lijst.count)
          .accessibilityLabel(L("Volgende vraag", "Next question", "Nächste Frage"))
        Spacer(minLength: 0)
        if !v.hint.isEmpty, antwoord == nil {
          Button { hintOpen.formSymmetricDifference([n]) } label: {
            Image(systemName: hintOpen.contains(n) ? "lightbulb.fill" : "lightbulb").frame(width: 44, height: 36).contentShape(Rectangle())
          }
            .accessibilityLabel(L("Hint", "Hint", "Tipp")).accessibilityIdentifier("toetsHint")
        }
      }
      .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary).buttonStyle(.plain)

      Text(v.vraag).font(.system(size: meeschalend(18), weight: .medium)).fixedSize(horizontal: false, vertical: true)
      if hintOpen.contains(n), antwoord == nil {
        Text(v.hint).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          .transition(.opacity)
      }

      VStack(alignment: .leading, spacing: 4) {
        ForEach(Array(v.opties.enumerated()), id: \.offset) { j, o in
          Button { if antwoord == nil { gekozen[n] = j } } label: { optie(j, o, v: v, antwoord: antwoord) }
            .buttonStyle(.plain)   // niet .disabled: dan worden ook het groene en rode rondje vaag
            .accessibilityIdentifier("optie\(j)")
        }
      }

      if let a = antwoord {
        VStack(alignment: .leading, spacing: 3) {
          Text(a == v.goed ? L("Goed", "Correct", "Richtig") : L("Niet goed", "Not quite", "Nicht richtig"))
            .font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(a == v.goed ? Color.green : Color.red)
          if !v.uitleg.isEmpty { Text(v.uitleg).font(.system(size: meeschalend(15))).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .transition(.opacity)
      }

      HStack {
        Spacer()
        Button {
          if plek + 1 < lijst.count { plek += 1 } else { klaar = true }
        } label: {
          Text(plek + 1 < lijst.count ? L("Volgende", "Next", "Weiter") : L("Bekijk je score", "See your score", "Ergebnis ansehen"))
        }
        .buttonStyle(PilKnop(vol: antwoord != nil)).disabled(antwoord == nil)
        .accessibilityIdentifier("toetsVolgende")
      }
    }
    // Alleen het antwoord binnen deze vraag animeert; een andere vraag of de score komt er meteen (geen vervaging door elkaar).
    .animation(Beweging.snel, value: antwoord)
    .animation(Beweging.snel, value: hintOpen)
  }

  private func optie(_ j: Int, _ o: String, v: Interactief.Vraag, antwoord: Int?) -> some View {
    let isGoed = antwoord != nil && j == v.goed
    let isFout = antwoord == j && j != v.goed
    let letter = String(UnicodeScalar(65 + j)!)
    return HStack(spacing: 14) {
      ZStack {
        Circle().strokeBorder(Color.primary.opacity(isGoed || isFout ? 0 : 0.15))
          .background(Circle().fill(isGoed ? Color.green : isFout ? Color.red : .clear))
        if isGoed { Image(systemName: "checkmark").font(.system(size: meeschalend(15), weight: .bold)).foregroundStyle(.white) }
        else if isFout { Image(systemName: "xmark").font(.system(size: meeschalend(15), weight: .bold)).foregroundStyle(.white) }
        else { Text(letter).font(.system(size: meeschalend(14), weight: .medium)).foregroundStyle(.secondary) }
      }
      .frame(width: 32, height: 32)
      Text(o).font(.system(size: meeschalend(17)))
        .foregroundStyle(antwoord == nil || isGoed || isFout ? Color.primary : Color.secondary)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .padding(.vertical, 6)
    .contentShape(Rectangle())
  }

  private var score: some View {
    let goed = lijst.count - fout.count
    return VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("\(goed)/\(lijst.count)").font(.system(size: meeschalend(44), weight: .bold)).tracking(-1).monospacedDigit()
        Text(fout.isEmpty ? L("alles goed", "all correct", "alles richtig") : L("goed", "correct", "richtig"))
          .font(.system(size: meeschalend(17))).foregroundStyle(.secondary)
      }
      ForEach(fout, id: \.self) { x in
        let v = ding.vragen[x]
        VStack(alignment: .leading, spacing: 3) {
          Text(v.vraag).font(.system(size: meeschalend(15))).fixedSize(horizontal: false, vertical: true)
          Text(v.opties[v.goed]).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(Color.green)
        }
        .padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1).offset(y: -6) }
      }
      HStack(spacing: 10) {
        Spacer()
        if !fout.isEmpty {
          Button(L("Alleen de foute", "Only the wrong ones", "Nur die falschen")) { begin(fout) }.buttonStyle(PilKnop(vol: false))
        }
        Button(L("Opnieuw", "Try again", "Nochmal")) { begin(Array(ding.vragen.indices)) }.buttonStyle(PilKnop(vol: true))
      }
    }
  }

  private func begin(_ l: [Int]) {
    for x in l { gekozen[x] = nil }
    hintOpen = []; lijst = l; plek = 0; klaar = false
  }
}

// MARK: flitskaarten

struct KaartenVlak: View {
  let ding: Interactief.Ding
  @State private var plek = 0
  @State private var om = false

  var body: some View {
    let n = ding.kaarten.count, k = ding.kaarten[min(plek, n - 1)]
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(L("Kaart \(plek + 1) van \(n)", "Card \(plek + 1) of \(n)", "Karte \(plek + 1) von \(n)"))
          .font(.system(size: meeschalend(16), weight: .semibold)).monospacedDigit()
        Spacer()
        Text("\(Int((Double(plek + 1) / Double(n) * 100).rounded()))%").font(.system(size: meeschalend(15))).foregroundStyle(.secondary).monospacedDigit()
      }
      // Een balk in vakjes, zoals ChatGPT; bij veel kaarten één doorlopende balk.
      GeometryReader { g in
        if n <= 16 {
          HStack(spacing: 4) {
            ForEach(0..<n, id: \.self) { i in
              Capsule().fill(i <= plek ? MeloGezicht.blauw : Color.primary.opacity(0.1)).frame(height: 4)
            }
          }
        } else {
          ZStack(alignment: .leading) {
            Capsule().fill(Color.primary.opacity(0.1))
            Capsule().fill(MeloGezicht.blauw).frame(width: g.size.width * CGFloat(plek + 1) / CGFloat(n))
          }
          .frame(height: 4)
        }
      }
      .frame(height: 4)

      Button { om.toggle() } label: {
        VStack(spacing: 10) {
          if om {
            Text(k.achter).font(.system(size: meeschalend(28), weight: .semibold)).foregroundStyle(MeloGezicht.blauw)
            Text(k.voor).font(.system(size: meeschalend(19), weight: .medium))
          } else {
            Text(k.voor).font(.system(size: meeschalend(28), weight: .semibold))
            Text(L("Tik om te draaien", "Tap to flip", "Tippen zum Umdrehen"))
              .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
              .padding(.horizontal, 10).padding(.vertical, 4).background(MeloGezicht.blauw.opacity(0.1), in: Capsule())
          }
        }
        .multilineTextAlignment(.center).padding(24)
        .frame(maxWidth: .infinity, minHeight: 210)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain).accessibilityIdentifier("kaartDraai")

      Button { om.toggle() } label: {
        Text(om ? L("Verberg antwoord", "Hide answer", "Antwort verbergen") : L("Toon antwoord", "Show answer", "Antwort zeigen"))
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(PilKnop(vol: false, breed: true))

      HStack {
        Button { om = false; plek = max(0, plek - 1) } label: { Label(L("Vorige", "Previous", "Zurück"), systemImage: "chevron.left") }
          .buttonStyle(PilKnop(vol: false)).disabled(plek == 0)
        Spacer()
        Button { om = false; plek = plek + 1 < n ? plek + 1 : 0 } label: {
          if plek + 1 < n { Label(L("Volgende", "Next", "Weiter"), systemImage: "chevron.right").labelStyle(TekstDanIcoon()) }
          else { Label(L("Opnieuw", "Start over", "Nochmal"), systemImage: "arrow.counterclockwise").labelStyle(TekstDanIcoon()) }
        }
        .buttonStyle(PilKnop(vol: true)).accessibilityIdentifier("kaartVolgende")
      }
    }
  }
}

// MARK: knoppen

/// Zwart vol (de hoofdknop) of met een rand, zoals in ChatGPT; uitgeschakeld wordt hij lichter.
struct PilKnop: ButtonStyle {
  var vol: Bool
  var breed = false
  @Environment(\.isEnabled) private var aan
  func makeBody(configuration c: Configuration) -> some View {
    c.label
      .font(.system(size: meeschalend(15), weight: .medium))
      .foregroundStyle(vol ? Color(uiColor: .systemBackground) : (aan ? Color.primary : Color.secondary))
      .padding(.horizontal, 18).frame(height: 40)
      .frame(maxWidth: breed ? .infinity : nil)
      .background(Capsule().fill(vol ? Color(uiColor: .label).opacity(aan ? 1 : 0.25) : .clear))
      .overlay(Capsule().strokeBorder(vol ? .clear : Color.primary.opacity(0.14)))
      .opacity(c.isPressed ? 0.7 : (aan || vol ? 1 : 0.4))
  }
}

struct TekstDanIcoon: LabelStyle {
  func makeBody(configuration c: Configuration) -> some View { HStack(spacing: 6) { c.title; c.icon } }
}

/// Een oefentoets of flitskaarten maken, alleen met Gemma 4 E4B (5 nov). Het model van Apple haalde het niet: in de modelproef
/// mislukten 3 van de 9 toetsen, kwamen er Engelse vragen bij Nederlandse aantekeningen, stond de aarde als vijfde planeet en
/// werden woordjes twaalf keer "tortilla de …". Gemma haalde elke keer (bijna) het gevraagde aantal, met kloppende vragen.
/// Eerst een eigen sessie met alleen de opdracht (zoals Vertaal), dan lezen, nakijken (Interactief.netjes) en schudden.
enum InteractiefMaken {
  /// Staat Gemma klaar: als het grotere model naast Apple (zwaar), of als het snelle model zelf (zonder Apple Intelligence).
  /// Met Melo Cloud of je eigen AI (Klusroute, 2 dec) maakt dat model het, nooit Gemma op dit toestel.
  @MainActor static var kan: Bool { Klusroute.lijn != nil || KleinModelRoute.zwaar != nil || KleinModelRoute.maak != nil }

  /// Eén antwoord: via de lijn als je Melo Cloud of je eigen AI koos, anders met Gemma. Nil als het niet lukt.
  @MainActor static func vraag(_ instructies: String, _ tekst: String, _ opties: GenerationOptions) async -> String? {
    if let lijn = Klusroute.lijn { return try? await lijn(instructies, tekst) }
    guard let s = await sessie(instructies) else { return nil }
    return try? await s.respond(to: tekst, options: opties).content
  }

  @MainActor static func sessie(_ instructies: String) async -> Sessie? {
    if let z = KleinModelRoute.zwaar, let k = await z(instructies, []) { return Sessie(klein: k) }
    if KleinModelRoute.maak != nil { let s = Sessie(tools: [], instructions: instructies); if s.opKlein { return s } }
    return nil
  }

  @MainActor static func maak(_ soort: Interactief.Soort, aantal: Int, vraag: String, bron: String?, titel: String) async -> Interactief.Ding? {
    defer { KleinModelRoute.naZwaar?() }
    let taal = Beeld.taal(van: vraag) ?? MeloTaal.nu.rawValue
    var bron = bron
    // Een toets over alleen een onderwerp: eerst een korte uitleg, dan de vragen daaruit (Interactief.uitlegInstructies).
    if soort == .toets, bron == nil {
      guard let u = await Self.vraag(Interactief.uitlegInstructies(taal: taal), "Topic: \(vraag)", GenerationOptions(temperature: 0.3, maximumResponseTokens: 700)) else { return nil }
      bron = u
    }
    let opdracht = Interactief.opdracht(vraag, bron: bron, taal: taal, soort: soort)
    // Twee meer dan nodig: dubbele en onjuiste vallen eruit (Interactief.netjes), daarna afgekapt. Lukt het niet, één keer koeler.
    for temperatuur in [0.5, 0.2] {
      let opties = GenerationOptions(temperature: temperatuur, maximumResponseTokens: soort == .toets ? 2_400 : 1_600)
      guard let uit = await Self.vraag(Interactief.instructies(soort, aantal: aantal + 2, taal: taal, vraag: vraag), opdracht, opties),
            var d = Interactief.lees(uit, soort: soort, standaardTitel: titel) else { continue }
      d.vragen = Array(d.vragen.prefix(aantal)); d.kaarten = Array(d.kaarten.prefix(aantal))
      return soort == .toets ? Interactief.geschud(d) : d
    }
    return nil
  }

  /// Zonder Gemma: eerlijk zeggen waarom niet, en wat er gebeurt (het model klaarzetten op wifi, GrootModel.zetKlaar).
  @MainActor static var zonderGemma: String {
    let toestel = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    let waarom = L("Oefentoetsen en flitskaarten maak ik met het slimmere model op je \(toestel); het snelle model maakt daarbij te veel fouten.",
                   "I make practice tests and flashcards with the smarter model on your \(toestel); the fast model makes too many mistakes with them.",
                   "Übungstests und Karteikarten mache ich mit dem klügeren Modell auf deinem \(toestel); das schnelle Modell macht dabei zu viele Fehler.")
    guard GrootModel.past else {
      return waarom + " " + L("Dat model past niet op deze \(toestel) (vanaf iPhone 15 Pro).", "That model doesn’t fit on this \(toestel) (iPhone 15 Pro or newer).", "Dieses Modell passt nicht auf dieses \(toestel) (ab iPhone 15 Pro).")
    }
    if let k = KleinModelRoute.klaarzetten?() {
      return waarom + " " + L("Ik zet het klaar; vraag het daarna nog eens.", "I’m setting it up; ask again after that.", "Ich richte es ein; frag danach noch einmal.") + "\n\n" + k
    }
    return waarom + " " + L("Zet het aan in Instellingen › Melo slimmer maken.", "Turn it on in Settings › Make Melo smarter.", "Schalte es in den Einstellungen ein: Melo klüger machen.")
  }

  static var mislukt: String {
    L("Dat lukte niet. Probeer het nog eens, of noem het onderwerp wat preciezer.",
      "That didn't work. Try again, or name the topic a bit more precisely.",
      "Das hat nicht geklappt. Versuch es noch einmal oder nenne das Thema etwas genauer.")
  }
  static var nogNiets: String {
    L("Waarover wil je oefenen? Noem een onderwerp, of stuur je aantekeningen mee.",
      "What do you want to practise? Name a topic, or attach your notes.",
      "Was möchtest du üben? Nenne ein Thema oder hänge deine Notizen an.")
  }
}

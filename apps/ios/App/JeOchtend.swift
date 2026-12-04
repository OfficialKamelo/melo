// Je ochtend als scherm (18 nov 2026: "ja top." op de mockup https://claude.ai/artifact/Pb4seGpugz1wb5zVV4UoJD).
// Een tik op de ochtendmelding opent dit blad, niet meer de chat met een blok tekst. Vier groepen, in de volgorde van de maker:
// Agenda, Belangrijke mail, Pakketten, Weer. Een groep zonder iets erin staat er niet. Alles is alleen lezen.
// - Agenda: de afspraken van vandaag (DagstartMelding.dagGegevens), met plek.
// - Mail en pakketten: dezelfde regels als de melding (Gedeeld/Ochtend.swift, DagstartMelding.ochtendMail/ochtendPakketten).
// - Weer: wat het beginscherm al heeft (StartLader), met het merk van Apple Weer (verplicht bij WeatherKit).
// - Rekeningen en abonnementen (18 nov): wat Melo in nieuwe mail vond (App/MailVondstenInbox.swift), onder de mail. Een tik
//   opent de kaart met vinkjes; pas Zet erin zet het in je agenda. Niet in de melding zelf.
// - Te doen (18 nov, dagfuncties): een vraag aan jou uit dezelfde mail als hierboven (MailBron.opvolgen), als klus met een
//   deadline als die er letterlijk staat (Gedeeld/TeDoen.swift). Het rondje = klaar: weg uit Je ochtend (OchtendKlaar, alleen
//   op deze iPhone). Wat in Te doen staat, staat niet ook nog onder Belangrijke mail.
// - Voor je agenda: één rij per vondst met datum-tegel en een plus. De plus opent de kaart met Zet erin en Zet terug
//   (MailVondstenKaart); Wordt duurder opent de kaart met Zeg op en Prima (DuurderKaart).
// - Nog geen antwoord (Gedeeld/WachtOpAntwoord.swift) staat er nog niet: verstuurde mail ophalen bestaat nog niet.
// - Volgorde (mockup 18 nov): Te doen, Voor je agenda, Agenda, Belangrijke mail, Pakketten, Weer.
// - Elk deel kan uit in Instellingen › Meldingen › Je ochtend; dan staat de groep hier ook niet.
// Ruimte: 4 / 8 / 16 / 32 (App/Ruimte.swift). Geen verloop, weinig tekst.
import SwiftUI
import Combine

struct OchtendGegevens: Equatable {
  var afspraken: [Dagstart.Afspraak] = []
  var mail: [Ochtend.Mail] = []
  var pakketten: [Ochtend.Pakket] = []
  var weer: StartWeer? = nil
  var vondsten: [MailVondst] = []
  var teDoen: [OchtendKlus] = []
  var leeg: Bool { afspraken.isEmpty && mail.isEmpty && vondsten.isEmpty && teDoen.isEmpty && pakketten.isEmpty && weer == nil }
}

/// Een klus uit een mail (TeDoen.Klus) met de mail erbij, voor Je ochtend.
struct OchtendKlus: Equatable, Identifiable {
  var id: String
  var klus: TeDoen.Klus
  var onderwerp: String
}

/// Klussen die je met het rondje afvinkte: weg uit Je ochtend. Alleen op deze iPhone, de laatste 200.
enum OchtendKlaar {
  static let sleutel = "ochtend.tedoen.klaar"
  static func lees() -> Set<String> { Set(UserDefaults.standard.stringArray(forKey: sleutel) ?? []) }
  static func voeg(_ id: String) {
    var l = UserDefaults.standard.stringArray(forKey: sleutel) ?? []
    l.removeAll { $0 == id }; l.append(id)
    UserDefaults.standard.set(Array(l.suffix(200)), forKey: sleutel)
  }
}

@MainActor final class OchtendLader: ObservableObject {
  @Published private(set) var g = OchtendGegevens()
  @Published private(set) var geladen = false

  func laad(nu: Date = Date(), dag: Date? = nil) async {
    var n = OchtendGegevens()
    if Ochtend.aan(.agenda) {
      n.afspraken = await DagstartMelding.dagGegevens(dag: dag ?? nu).0
        .sorted { ($0.heleDag ? 0 : 1, $0.begin) < ($1.heleDag ? 0 : 1, $1.begin) }
    }
    n.pakketten = DagstartMelding.ochtendPakketten(nu: nu)
    // Eerst wat er al is (agenda en pakketten gaan snel), daarna mail en weer.
    g = n; geladen = true
    if Ochtend.aan(.weer) {
      await StartLader.gedeeld.laad(nu: nu)
      g.weer = StartLader.gedeeld.g.weer
    }
    // Mail die op jouw antwoord wacht: een vraag met een klus gaat naar Te doen, de rest naar Belangrijke mail.
    let ruw = Ochtend.aan(.mail) || Ochtend.aan(.teDoen) ? await DagstartMelding.ochtendMailRuw(nu: nu) : []
    let klaar = OchtendKlaar.lees()
    var klussen: [OchtendKlus] = [], weg = klaar
    if Ochtend.aan(.teDoen) {
      for m in ruw where m.label == .vraag {
        let id = Self.id(m)
        guard !klaar.contains(id) else { continue }
        let afzender = m.adres.isEmpty ? m.van : "\(m.van) <\(m.adres)>"
        guard let k = TeDoen.lees(TeDoen.Mail(afzender: afzender, onderwerp: m.onderwerp, tekst: m.stukje, datum: m.datum)) else { continue }
        klussen.append(OchtendKlus(id: id, klus: k, onderwerp: m.onderwerp))
        weg.insert(id)
      }
    }
    // Met een deadline eerst (de vroegste bovenaan), dan de rest.
    g.teDoen = Array(klussen.sorted { ($0.klus.deadline ?? .distantFuture) < ($1.klus.deadline ?? .distantFuture) }.prefix(5))
    if Ochtend.aan(.mail) {
      g.mail = Ochtend.kiesMail(ruw.filter { !weg.contains(Self.id($0)) }.map { Ochtend.Mail(van: $0.van, onderwerp: $0.onderwerp, datum: $0.datum) }, nu: nu)
    }
    if Ochtend.aan(.voorAgenda) { g.vondsten = await MailVondsten.uitInbox(nu: nu) }
  }

  static func id(_ m: Outlook.Mail) -> String { m.id.isEmpty ? m.van + "|" + m.onderwerp + "|\(m.datum.timeIntervalSince1970)" : m.id }

  /// Rondje: klaar. Weg uit Je ochtend, ook morgen.
  func klaar(_ k: OchtendKlus) {
    OchtendKlaar.voeg(k.id)
    g.teDoen.removeAll { $0.id == k.id }
  }

  /// Afgehandeld op de kaart: niet meer bewaard en niet meer in de groep.
  func haalWeg(_ weg: [MailVondst]) {
    VondstenBewaar.gedeeld.haalWeg(weg)
    let s = Set(weg.map(\.sleutel))
    g.vondsten.removeAll { s.contains($0.sleutel) }
  }
}

struct JeOchtendScherm: View {
  /// Van het startscherm: "Je ochtend", "Je middag" of "Morgen". Van de melding: "Je ochtend".
  var titel: String? = nil
  /// 's Avonds van het startscherm: de agenda van morgen.
  var dag: Date? = nil
  /// Van het startscherm: een tik vraagt het aan Melo. Dan staan onderaan ook de andere kaartjes (StartMeer).
  var vraag: ((String) -> Void)? = nil
  @StateObject private var lader = OchtendLader()
  @ObservedObject private var start = StartLader.gedeeld
  @Environment(\.dismiss) private var sluit
  @Environment(\.openURL) private var open
  /// Wat het blad toont: de kaart met Zet erin, of Wordt duurder. Vastgezet bij het openen: de kaart verandert niet onder je vinger.
  @State private var blad: OchtendBladInhoud?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Ruimte.sectie) {
        kop
        let g = lader.g
        if !g.teDoen.isEmpty { teDoen(g.teDoen) }
        if !g.vondsten.isEmpty { vondsten(g.vondsten) }
        if !g.afspraken.isEmpty { agenda(g.afspraken) }
        if !g.mail.isEmpty { mail(g.mail) }
        if !g.pakketten.isEmpty { pakketten(g.pakketten) }
        if let w = g.weer { weer(w) }
        if let vraag { StartMeer(vraag: vraag) }
        // De ochtendkrant (28 nov, App/FeedScherm.swift): de schakelaar staat in de Feed.
        if lader.geladen && g.leeg && vraag == nil {
          Text(L("Niets voor vandaag.", "Nothing for today.", "Nichts für heute."))
            .font(.body).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center).padding(.top, Ruimte.sectie)
        }
      }
      .padding(.horizontal, Ruimte.groep)
      .padding(.top, Ruimte.sectie)
      .padding(.bottom, Ruimte.sectie)
      .animation(Beweging.groei, value: lader.g)
    }
    .background(Color(.systemBackground))
    .task { await lader.laad(dag: dag) }
    .sheet(item: $blad) { b in
      ScrollView {
        switch b {
        case .kaart(let k):
          MailVondstenKaart(vondsten: k, afgehandeld: { lader.haalWeg($0) }, klaar: { blad = nil })
            .padding(Ruimte.groep)
        case .duurder(let v, let w):
          DuurderKaart(vondst: v, wijziging: w, afgehandeld: { lader.haalWeg($0) }, klaar: { blad = nil })
            .padding(Ruimte.groep)
        }
      }
      .presentationDetents([.medium, .large])
      .presentationDragIndicator(.visible)
    }
    .accessibilityIdentifier("jeOchtend")
  }

  private var kop: some View {
    HStack(alignment: .top) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(titel ?? L("Je ochtend", "Your morning", "Dein Morgen")).font(.largeTitle.bold())
        Text((dag ?? Date()).formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.subheadline).foregroundStyle(.secondary)
      }
      Spacer()
      Button { sluit() } label: {
        Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(.secondary)
          .frame(width: 44, height: 44).background(Circle().fill(Color(.secondarySystemBackground)))
      }
      .buttonStyle(.plain)
      .accessibilityLabel(L("Sluit", "Close", "Schließen"))
    }
  }

  private func groep<Inhoud: View>(_ titel: String, _ aantal: Int?, @ViewBuilder _ inhoud: () -> Inhoud) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      Text(aantal.map { "\(titel) · \($0)" } ?? titel).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
        .accessibilityAddTraits(.isHeader)
      VStack(alignment: .leading, spacing: Ruimte.groep) { inhoud() }
        .padding(Ruimte.groep)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground)))
    }
  }

  private func agenda(_ a: [Dagstart.Afspraak]) -> some View {
    groep(L("Agenda", "Calendar", "Kalender"), a.count) {
      ForEach(Array(a.prefix(6).enumerated()), id: \.offset) { _, e in
        HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
          Text(e.heleDag ? L("Hele dag", "All day", "Ganztägig") : Dagstart.hhmm(e.begin))
            .font(.subheadline.weight(.semibold)).monospacedDigit()
            .frame(minWidth: 48, alignment: .leading)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(e.titel).font(.body.weight(.semibold))
            if !e.plek.isEmpty { Text(Dagstart.kort(e.plek)).font(.subheadline).foregroundStyle(.secondary) }
          }
        }
        .opacity(!e.heleDag && e.eind < Date() ? 0.45 : 1)
      }
    }
    .contentShape(Rectangle())
    .onTapGesture { if let u = URL(string: "calshow:\(Date().timeIntervalSinceReferenceDate)") { open(u) } }
  }

  private func mail(_ m: [Ochtend.Mail]) -> some View {
    groep(L("Belangrijke mail", "Important mail", "Wichtige Mails"), m.count) {
      ForEach(Array(m.prefix(3).enumerated()), id: \.offset) { _, r in
        HStack(alignment: .center, spacing: Ruimte.groep) {
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(r.van).font(.body.weight(.semibold)).lineLimit(1)
            Text(r.onderwerp).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
          }
          Spacer(minLength: 0)
          Text(wanneer(r.datum)).font(.footnote).foregroundStyle(.secondary)
        }
      }
    }
  }

  private func vondsten(_ v: [MailVondst]) -> some View {
    groep(L("Voor je agenda", "For your calendar", "Für deinen Kalender"), v.count) {
      ForEach(v.prefix(5), id: \.sleutel) { r in
        DagRij(dag: r.dag, titel: r.titel, regel: r.regel) {
          OchtendKnop(icoon: "plus", label: L("Zet in agenda", "Add to calendar", "In Kalender eintragen")) { toon(r) }
        }
        .contentShape(Rectangle())
        .onTapGesture { toon(r) }
      }
    }
    .accessibilityIdentifier("ochtendVondsten")
  }

  /// Plus of tik op een rij: Wordt duurder krijgt zijn eigen kaart, de rest de kaart met Zet erin (één vondst).
  private func toon(_ r: MailVondst) {
    if case .duurder(_, let w) = r { blad = .duurder(r, w) } else { blad = .kaart([r]) }
  }

  private func teDoen(_ t: [OchtendKlus]) -> some View {
    groep(L("Te doen", "To do", "Zu erledigen"), t.count) {
      ForEach(t) { k in
        DagRij(dag: k.klus.deadline, tegel: k.klus.deadline != nil, titel: k.klus.titel,
               regel: k.klus.deadlineTekst.map { L("Van \(k.klus.van) · \($0)", "From \(k.klus.van) · \($0)", "Von \(k.klus.van) · \($0)") }
                 ?? TeDoen.kort(TeDoen.zonderRe(k.onderwerp), 50)) {
          OchtendKnop(icoon: "circle", label: L("Klaar", "Done", "Erledigt")) { withAnimation(Beweging.snel) { lader.klaar(k) } }
        }
      }
    }
    .accessibilityIdentifier("ochtendTeDoen")
  }

  private func wanneer(_ d: Date) -> String {
    let k = Calendar.current
    if k.isDateInToday(d) { return Dagstart.hhmm(d) }
    if k.isDateInYesterday(d) { return L("gisteren", "yesterday", "gestern") }
    return d.formatted(.dateTime.weekday(.abbreviated))
  }

  private func pakketten(_ p: [Ochtend.Pakket]) -> some View {
    groep(L("Pakketten", "Parcels", "Pakete"), p.count) {
      ForEach(Array(p.prefix(3).enumerated()), id: \.offset) { _, r in
        HStack(spacing: Ruimte.groep) {
          let k = OchtendKleur.pakket(r.vervoerder)
          Image(systemName: "shippingbox").font(.system(size: 18, weight: .semibold)).foregroundStyle(k.icoon)
            .frame(width: 40, height: 40).background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(k.vlak))
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(r.status.map { Ochtend.kort($0, 60) } ?? L("Onderweg", "On its way", "Unterwegs")).font(.body.weight(.semibold)).lineLimit(2)
            Text(r.titel == r.vervoerder ? r.vervoerder : "\(r.vervoerder) · \(r.titel)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
          }
        }
      }
    }
  }

  private func weer(_ w: StartWeer) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      groep(w.plaats.map { L("Weer · \($0)", "Weather · \($0)", "Wetter · \($0)") } ?? L("Weer", "Weather", "Wetter"), nil) {
        HStack(spacing: Ruimte.groep) {
          Image(systemName: w.symbool).symbolRenderingMode(.multicolor).font(.system(size: 30)).frame(width: 40)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(w.regel).font(.body.weight(.semibold)).lineLimit(2)
            Text(w.advies.map { "\(w.laag)° " + L("tot", "to", "bis") + " \(w.hoog)° · \($0)" } ?? "\(w.laag)° " + L("tot", "to", "bis") + " \(w.hoog)°")
              .font(.subheadline).foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
          Text("\(w.temp)°").font(.title.weight(.semibold)).monospacedDigit()
        }
      }
      WeerMerk(bron: start.weerBron)
    }
  }
}

/// De kleur van de bezorger, zonder logo (merkregels, zoals op het beginscherm). Geen verloop.
enum OchtendKleur {
  static func pakket(_ naam: String) -> (vlak: Color, icoon: Color) {
    let n = naam.lowercased()
    if n.contains("dhl") { return (Color(hex: 0xFFCC00), Color(hex: 0xD40511)) }
    if n.contains("postnl") { return (Color(hex: 0xFF6200), .white) }
    if n.contains("dpd") { return (Color(hex: 0xDC0032), .white) }
    if n.contains("ups") { return (Color(hex: 0x351C15), Color(hex: 0xFFB500)) }
    if n.contains("gls") { return (Color(hex: 0x061AB1), Color(hex: 0xFFD100)) }
    return (Color(hex: 0x1A8CFF), .white)
  }
}

/// Een tik op de ochtendmelding (DagstartOpener): het blad Je ochtend. Een eigen modifier, zodat Chat.swift er maar één regel
/// bij krijgt (de type-checker van Chat geeft snel op).
struct OchtendBlad: ViewModifier {
  @State private var open = false
  func body(content: Content) -> some View {
    content
      .onReceive(DagstartOpener.gedeeld.$open.filter { $0 }) { _ in DagstartOpener.gedeeld.open = false; open = true }
      .sheet(isPresented: $open) { JeOchtendScherm().presentationDragIndicator(.visible) }
  }
}

/// Wat het blad van Je ochtend toont.
enum OchtendBladInhoud: Identifiable {
  case kaart([MailVondst])
  case duurder(MailVondst, Prijswijzigingen.Wijziging)
  var id: String {
    switch self {
    case .kaart(let k): "kaart|" + k.map(\.sleutel).joined(separator: ",")
    case .duurder(let v, _): "duurder|" + v.sleutel
    }
  }
}

// Op de Mac (14 nov 2026: "alles op telefoon moet ook op macbook"): dezelfde instapkaart als melo-ios App/VluchtKaart.swift.
// Verschil: Schiphol (gate en vertraging) gaat op de iPhone via App Attest naar zoek.kamelo.eu/vlucht; die route is er voor de
// Mac nog niet, dus hier alleen de agenda en adsb.lol (positie, in de lucht, geland), met een eerlijke noot. Gevolgde vluchten
// staan in UserDefaults; ReisWacht (TreinKaart.swift) kijkt elke 3 minuten zolang Melo loopt.
// Vluchten volgen (8 nov 2026, docs/melo-ios/VLUCHTEN.md). "Volg KL1234", "is mijn vlucht op tijd?" of "waar is KL1234" geeft
// een kaart. Vóór Volg toont de kaart alleen wat in je agenda staat; er gaat niets weg. Na een tik op Volg:
// - Schiphol (gate, vertraging, boarding, geannuleerd) via zoek.kamelo.eu/vlucht: alleen vluchtnummer en datum, de sleutel
//   blijft op de relay (ZoekDienst.vlucht). Zonder sleutel op de relay zegt de kaart dat eerlijk.
// - adsb.lol (open data, ODbL) rechtstreeks vanaf de iPhone: alleen de roepnaam (KLM1234). Zegt of hij vliegt of geland is.
// Daarna meldt Melo elke verandering één keer (Vlucht.wachtStap) en stopt na de landing of een annulering. iOS bepaalt wanneer
// de app op de achtergrond kijkt (TakenLijst.plan: rond 3 uur, 90, 45, 20 en 5 minuten voor vertrek); zonder pushserver kan
// een gatewissel dus een paar minuten later komen dan in de app van de maatschappij.
// Proef (alleen DEBUG): -vluchtNep (Schiphol en adsb.lol nagebootst: elke ronde een stap verder), -vluchtProef "volg KL1234".
import SwiftUI
import EventKit
import UserNotifications

/// De bronnen. `schiphol` zet de app (App.swift, ZoekDienst.vlucht); in de extensies en de toetsen is hij leeg.
@MainActor enum VluchtDienst {
  static var schiphol: ((String, String) async throws -> Data)?

  struct Uitkomst { var stand: VluchtStand; var noot: String? }

#if DEBUG
  /// -vluchtNep: een nagebootste Schiphol en adsb.lol, elke ronde een stap verder (gepland, vertraagd met gate D7,
  /// gatewissel D9 en boarding, in de lucht, geland). Alleen in de simulator om het volgen te laten zien.
  static var nepStap = 0
  static func nep(_ n: VluchtNummer, datum: String, nu: Date) -> Uitkomst {
    let k = Calendar.current, vertrek = k.date(bySettingHour: k.component(.hour, from: nu) + 2, minute: 5, second: 0, of: nu) ?? nu.addingTimeInterval(7200)
    var s = VluchtStand(nummer: n, datum: datum, van: "AMS", naar: "BCN", vertrekGepland: vertrek, aankomstGepland: vertrek.addingTimeInterval(2 * 3600 + 15 * 60), opgehaald: nu)
    s.bronnen = [.schiphol]; s.terminal = "2"
    switch nepStap {
    case 0: s.fase = .gepland
    case 1: s.fase = .vertraagd; s.gate = "D7"; s.vertrekVerwacht = vertrek.addingTimeInterval(25 * 60)
    case 2: s.fase = .boarding; s.gate = "D9"; s.vertrekVerwacht = vertrek.addingTimeInterval(25 * 60)
    case 3: s.fase = .inDeLucht; s.gate = "D9"; s.vertrekEcht = vertrek.addingTimeInterval(28 * 60); s.bronnen.append(.adsb)
            s.positie = VluchtPositie(lat: 47.9, lon: 3.1, hoogte: 36000, grond: false, snelheid: 450, gezien: nu)
    default: s.fase = .geland; s.gate = "D9"; s.vertrekEcht = vertrek.addingTimeInterval(28 * 60); s.aankomstEcht = vertrek.addingTimeInterval(2 * 3600 + 31 * 60)
    }
    nepStap += 1
    return Uitkomst(stand: s, noot: L("Nagebootste dienst (proef).", "Simulated service (test).", "Nachgebildeter Dienst (Test)."))
  }
#endif

  /// Ophalen bij Schiphol (via de relay) en adsb.lol, samen met wat de agenda weet. Lukt niets, dan de agenda met een noot.
  static func haal(_ n: VluchtNummer, datum: String, agenda: VluchtStand?, nu: Date = Date()) async -> Uitkomst {
#if DEBUG
    if CommandLine.arguments.contains("-vluchtNep") { return nep(n, datum: datum, nu: nu) }
#endif
    var noot: String?
    var sch: VluchtStand?
    if let schiphol {
      do { sch = Vlucht.schiphol(try await schiphol(n.naam, datum), nummer: n, nu: nu) }
      catch ConnectorFout.nietGeregistreerd { noot = L("Gate en vertraging komen er nog niet bij: Kamelo heeft nog geen toegang tot Schiphol.", "Gate and delays aren't available yet: Kamelo doesn't have Schiphol access yet.", "Gate und Verspätung gibt es noch nicht: Kamelo hat noch keinen Schiphol-Zugang.") }
      catch ConnectorFout.dienst(let z) { noot = z }
      catch { noot = L("Schiphol reageert nu niet.", "Schiphol isn't responding right now.", "Schiphol antwortet gerade nicht.") }
    } else {
      noot = L("Gate en vertraging van Schiphol komen op de Mac nog niet binnen; positie en landing wel.", "Schiphol gate and delays aren't on the Mac yet; position and landing are.", "Gate und Verspätung von Schiphol gibt es auf dem Mac noch nicht; Position und Landung schon.")
    }
    if sch == nil, noot == nil { noot = L("Schiphol kent deze vlucht niet (hij vliegt niet via Schiphol). Gate en vertraging vooraf heb ik dan niet.", "Schiphol doesn't know this flight (it doesn't use Schiphol), so I have no gate or delay before departure.", "Schiphol kennt diesen Flug nicht (er fliegt nicht über Schiphol). Gate und Verspätung vorab habe ich dann nicht.") }
    var pos = await adsb(n, nu: nu)
    // Geen signaal op roepnaam (KLM Cityhopper e.d.): dan op de registratie die Schiphol gaf.
    if pos == nil, let reg = sch?.registratie { pos = await adsb(registratie: reg, nu: nu) }
    return Uitkomst(stand: Vlucht.samen(agenda: agenda, schiphol: sch, positie: pos, nummer: n, datum: datum, nu: nu), noot: noot)
  }

  /// adsb.lol: geen sleutel, rechtstreeks vanaf de iPhone. Alleen de roepnaam gaat weg. Hooguit 8 seconden.
  static func adsb(_ n: VluchtNummer, nu: Date) async -> VluchtPositie? {
    guard let r = n.roepnaam, let url = URL(string: "https://api.adsb.lol/v2/callsign/\(r)") else { return nil }
    var v = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
    v.setValue("application/json", forHTTPHeaderField: "Accept")
    guard let (d, a) = try? await URLSession(configuration: .ephemeral).data(for: v), (a as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return Vlucht.adsb(d, roepnaam: r, nu: nu)
  }

  /// adsb.lol op registratie (`/v2/reg/PH-EXA`): alleen de registratie gaat weg. Hooguit 8 seconden.
  static func adsb(registratie: String, nu: Date) async -> VluchtPositie? {
    guard let r = registratie.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(["-"])), let url = URL(string: "https://api.adsb.lol/v2/reg/\(r)") else { return nil }
    var v = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
    v.setValue("application/json", forHTTPHeaderField: "Accept")
    guard let (d, a) = try? await URLSession(configuration: .ephemeral).data(for: v), (a as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return Vlucht.adsb(d, registratie: registratie, nu: nu)
  }

  /// Vluchten in je agenda, van gisteren tot over 7 dagen (of op die ene dag). Leest alleen als je Agenda al gaf; in de
  /// app mag iOS het één keer vragen (`vraag`).
  static func uitAgenda(dag: Int?, nummer: VluchtNummer? = nil, vraag: Bool, nu: Date = Date()) async -> [VluchtStand] {
    if vraag, EKEventStore.authorizationStatus(for: .event) == .notDetermined { _ = try? await EKEventStore().requestFullAccessToEvents() }
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return [] }
    let k = Calendar.current, vandaag = k.startOfDay(for: nu)
    let van = dag.map { k.date(byAdding: .day, value: $0, to: vandaag)! } ?? nu.addingTimeInterval(-12 * 3600)
    let tot = dag.map { k.date(byAdding: .day, value: $0 + 1, to: vandaag)! } ?? k.date(byAdding: .day, value: 8, to: vandaag)!
    let winkel = EKEventStore()
    return winkel.events(matching: winkel.predicateForEvents(withStart: van, end: tot, calendars: nil)).compactMap { e in
      guard let b = e.startDate, let ei = e.endDate else { return nil }
      return Vlucht.uitAgenda(titel: e.title ?? "", notitie: e.notes ?? "", plek: e.location ?? "", begin: b, eind: ei)
    }.filter { nummer == nil || $0.nummer == nummer }.sorted { ($0.vertrekGepland ?? .distantFuture) < ($1.vertrekGepland ?? .distantFuture) }
  }
}

/// De vluchten die je volgt (hooguit 3), in Lijsten/vluchten.json: versleuteld tot de eerste ontgrendeling, niet in de back-up.
@MainActor final class VluchtVolgen: ObservableObject {
  static let gedeeld = VluchtVolgen()
  static let sleutel = "vluchten.gevolgd"
  @Published private(set) var lijst: [VluchtWacht] = []
  /// De laatste stand van een vlucht die net klaar is (geland, geannuleerd): de kaart blijft die tonen zolang de app open is.
  @Published private(set) var laatst: [VluchtNummer: VluchtStand] = [:]

  private init() {
    lijst = UserDefaults.standard.data(forKey: Self.sleutel).flatMap { try? JSONDecoder().decode([VluchtWacht].self, from: $0) } ?? []
    if !lijst.isEmpty { Task { @MainActor in ReisWacht.start() } }
  }
  private func bewaar() { UserDefaults.standard.set(try? JSONEncoder().encode(lijst), forKey: Self.sleutel) }

  func volgt(_ n: VluchtNummer) -> VluchtWacht? { lijst.first { $0.stand.nummer == n } }

  /// Na Volg: de stand van nu telt als gemeld (die zie je op de kaart), dus de eerste melding komt pas bij een verandering.
  func volg(_ s: VluchtStand, nu: Date = Date()) {
    lijst.removeAll { $0.stand.nummer == s.nummer }
    var w = VluchtWacht(stand: s, sinds: nu)
    w = Vlucht.wachtStap(w, nieuw: s, nu: nu).wacht ?? w   // gate, vertraging en boarding van nu: niet nog eens melden
    lijst.insert(w, at: 0)
    if lijst.count > 3 { lijst.removeLast(lijst.count - 3) }
    bewaar()
    ReisWacht.start()
  }

  func stop(_ n: VluchtNummer) {
    lijst.removeAll { $0.stand.nummer == n }
    bewaar()
  }

  func wisAlles() { lijst = []; UserDefaults.standard.removeObject(forKey: Self.sleutel) }

  func volgende(nu: Date) -> Date? {
    guard ProactiefInstelling.vluchtAan else { return nil }
    return lijst.compactMap { Vlucht.volgende($0, nu: nu) }.min()
  }

  private var laatsteRonde = Date.distantPast

  /// Elke gevolgde vlucht één keer ophalen (hooguit elke 4 minuten) en bij nieuws één melding.
  func kijk(nu: Date, altijd: Bool = false) async {
    guard ProactiefInstelling.vluchtAan, !lijst.isEmpty, altijd || nu.timeIntervalSince(laatsteRonde) >= 4 * 60 else { return }
    laatsteRonde = nu
    for w in lijst {
      let u = await VluchtDienst.haal(w.stand.nummer, datum: w.stand.datum, agenda: w.stand.bronnen.contains(.agenda) ? w.stand : nil, nu: nu)
      // Alleen agenda (Schiphol en adsb.lol wisten niets): geen nieuwe stand, de vorige blijft.
      var nieuw: VluchtStand? = u.stand.bronnen == [.agenda] || u.stand.bronnen.isEmpty ? nil : u.stand
      // Zonder Schiphol: vloog hij de vorige keer en staat hij nu op de grond, dan is hij geland.
      if var n = nieuw, !n.bronnen.contains(.schiphol), w.stand.fase == .inDeLucht, n.positie?.grond == true { n.fase = .geland; nieuw = n }
      let stap = Vlucht.wachtStap(w, nieuw: nieuw, nu: nu)
      if let i = lijst.firstIndex(where: { $0.stand.nummer == w.stand.nummer }) {
        if let n = stap.wacht { lijst[i] = n } else { laatst[w.stand.nummer] = nieuw ?? w.stand; lijst.remove(at: i) }
      }
      if let zin = stap.melding {
        let c = UNMutableNotificationContent()
        c.title = L("Je vlucht", "Your flight", "Dein Flug")
        c.body = zin
        c.sound = .default
        c.threadIdentifier = "melo-vlucht"
        c.zet(.reisWijziging)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "vlucht-\(w.stand.nummer.naam)-\(Int(nu.timeIntervalSince1970))", content: c, trigger: nil))
        print("[Vlucht] melding: \(zin)")
      }
    }
    bewaar()
  }
}

/// De kaart in de chat, als een instapkaart (13 nov, de maker over het ontwerp: "veeeeel beter"): boven de kleur van de
/// maatschappij met de codes en een boog met het vliegtuig, onder tijden, tegels (terminal, gate, boarding) en Volg.
/// Vertraging en gatewissel in oranje.
struct VluchtKaart: View {
  @State var stand: VluchtStand
  @State private var noot: String?
  @State private var bezig = false
  @ObservedObject private var volgen = VluchtVolgen.gedeeld
  @AppStorage(ProactiefInstelling.vlucht) private var vluchtAan = true

  init(stand: VluchtStand) { _stand = State(initialValue: stand) }

  /// "vandaag", "morgen" of "maandag 9 november", voor een datum yyyy-MM-dd.
  static func dag(_ datum: String, nu: Date = Date()) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
    guard let d = f.date(from: datum) else { return datum }
    let k = Calendar.current
    if k.isDate(d, inSameDayAs: nu) { return L("vandaag", "today", "heute") }
    if k.isDateInTomorrow(d) { return L("morgen", "tomorrow", "morgen") }
    return KaartOpmaak.dagLang(d)
  }

  private var volgt: Bool { volgen.volgt(stand.nummer) != nil }
  private var getoond: VluchtStand { volgen.volgt(stand.nummer)?.stand ?? volgen.laatst[stand.nummer] ?? stand }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    let s = getoond
    let m = Maatschappij.van(s.nummer)
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      VStack(alignment: .leading, spacing: 0) {
        boven(s, m)
        onderDeel(s, m)
      }
      .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
      .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.systemBackground)))
      .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
      .shadow(color: .black.opacity(schema == .dark ? 0.3 : 0.06), radius: 12, y: 3)
      if let noot { Text(noot).font(.system(size: 13)).foregroundStyle(.secondary).padding(.horizontal, Ruimte.tegen) }
      else if !volgt && !s.klaar && vluchtAan {
        Text(L("Volg: Melo vraagt de stand bij adsb.lol (open data). Alleen het vluchtnummer gaat weg. Daarna een melding bij elke verandering, zolang Melo loopt.",
               "Follow: Melo asks adsb.lol (open data) for the status. Only the flight number is sent. Then a notification for every change, while Melo is running.",
               "Folgen: Melo fragt adsb.lol (offene Daten) nach dem Status. Nur die Flugnummer wird gesendet. Danach eine Mitteilung bei jeder Änderung, solange Melo läuft."))
          .font(.system(size: 13)).foregroundStyle(.secondary).padding(.horizontal, Ruimte.tegen)
      } else if volgt {
        Text(L("Je krijgt een melding bij vertraging, gate, boarding, annulering en landing.", "You'll get a notification for delays, gate, boarding, cancellation and landing.", "Du bekommst eine Mitteilung bei Verspätung, Gate, Boarding, Annullierung und Landung."))
          .font(.system(size: 13)).foregroundStyle(.secondary).padding(.horizontal, Ruimte.tegen)
      }
    }
  }

  @Environment(\.colorScheme) private var schema

  // MARK: Boven: de kleur van de maatschappij

  private func boven(_ s: VluchtStand, _ m: Maatschappij) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      HStack(alignment: .center, spacing: Ruimte.bij) {
        Text(verbatim: m.naam).font(.system(size: 15, weight: .bold)).lineLimit(1).layoutPriority(1)
        Text(verbatim: "·  \(s.nummer.naam)  ·  \(Self.dag(s.datum))").font(.system(size: 13, weight: .medium))
          .lineLimit(1).minimumScaleFactor(0.8)
        Spacer(minLength: Ruimte.bij)
        Text(s.bronnen.isEmpty ? L("Nog niet opgehaald", "Not fetched yet", "Noch nicht abgerufen") : Vlucht.naam(s.fase))
          .font(.system(size: 12, weight: .semibold)).lineLimit(1)
          .padding(.horizontal, 9).padding(.vertical, 4)
          .background(Capsule().fill(Color.white.opacity(0.22)))
          .accessibilityIdentifier("vluchtFase")
      }
      HStack(alignment: .center, spacing: Ruimte.bij) {
        veld(s.van, rechts: false)
        Boog(voortgang: voortgang(s), kleur: m.tekst, vliegtuig: m.accent ?? m.tekst)
          .frame(height: 44).frame(maxWidth: .infinity)
          .accessibilityHidden(true)
        veld(s.naar, rechts: true)
      }
    }
    .foregroundStyle(m.tekst)
    .padding(Ruimte.groep)
    .background(LinearGradient(colors: [Color(hex: m.van), Color(hex: m.tot)], startPoint: .topLeading, endPoint: .bottomTrailing))
  }

  /// "AMS" groot met "Amsterdam" klein eronder.
  private func veld(_ code: String?, rechts: Bool) -> some View {
    VStack(alignment: rechts ? .trailing : .leading, spacing: 0) {
      Text(code ?? "···").font(.system(size: 34, weight: .bold)).lineLimit(1).fixedSize()
      if let c = code, let stad = Self.stad(c) { Text(stad).font(.system(size: 12, weight: .medium)).opacity(0.85).lineLimit(1) }
    }
  }

  /// De stad bij een vliegveldcode, uit de stedenlijst van Reizen; onbekend: niets.
  static func stad(_ code: String) -> String? {
    guard let s = Reizen.steden.first(where: { $0.1.code == code })?.1 else { return nil }
    return L(s.naam, s.engels, s.engels)
  }

  /// Hoe ver hij is (0 tot 1): alleen in de lucht tussen vertrek en aankomst, 1 na de landing.
  private func voortgang(_ s: VluchtStand, nu: Date = Date()) -> Double? {
    if s.fase == .geland { return 1 }
    guard s.fase == .inDeLucht, let v = s.vertrekEcht ?? s.vertrekVerwacht ?? s.vertrekGepland,
          let a = s.aankomstEcht ?? s.aankomstVerwacht ?? s.aankomstGepland, a > v else { return nil }
    return min(1, max(0, nu.timeIntervalSince(v) / a.timeIntervalSince(v)))
  }

  // MARK: Onder: tijden, tegels, bron en Volg

  private func onderDeel(_ s: VluchtStand, _ m: Maatschappij) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      HStack(alignment: .bottom) {
        tijd(L("Vertrek", "Departs", "Abflug"), gepland: s.vertrekGepland, nieuw: s.vertrekEcht ?? s.vertrekVerwacht, rechts: false)
        Spacer(minLength: Ruimte.bij)
        tijd(L("Aankomst", "Arrives", "Ankunft"), gepland: s.aankomstGepland, nieuw: s.aankomstEcht ?? s.aankomstVerwacht, rechts: true)
      }
      if s.fase == .inDeLucht { inDeLucht(s, m) }
      else {
        HStack(spacing: Ruimte.bij) {
          tegel("Terminal", s.terminal ?? "–")
          tegel("Gate", s.gate ?? "–", gewisseld: gateGewisseld(s))
          tegel("Boarding", boarding(s.fase))
        }
      }
      HStack(alignment: .center, spacing: Ruimte.bij) {
        Text(onder(s)).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: Ruimte.bij)
        if s.klaar { EmptyView() }
        else if volgt {
          Button { volgen.stop(s.nummer) } label: {
            Text(L("Stop volgen", "Stop following", "Nicht mehr folgen")).font(.system(size: 14, weight: .semibold))
              .foregroundStyle(.primary).padding(.horizontal, 14).frame(minHeight: 34)
              .background(Capsule().fill(Color(.secondarySystemBackground)))
          }
          .buttonStyle(.plain).accessibilityIdentifier("vluchtStop")
        } else if vluchtAan {
          Button { Task { await volg() } } label: {
            Group { if bezig { ProgressView().controlSize(.small).tint(m.knopTekst) } else { Text(L("Volg", "Follow", "Folgen")).font(.system(size: 14, weight: .semibold)) } }
              .foregroundStyle(m.knopTekst).padding(.horizontal, 18).frame(minHeight: 34)
              .background(Capsule().fill(Color(hex: m.knop)))
          }
          .buttonStyle(.plain).disabled(bezig).accessibilityIdentifier("vluchtVolg")
        }
      }
    }
    .padding(Ruimte.groep)
  }

  /// Een tijd groot; is hij verschoven, dan de oude doorgestreept en de nieuwe in oranje.
  private func tijd(_ naam: String, gepland: Date?, nieuw: Date?, rechts: Bool) -> some View {
    let anders = gepland.flatMap { g in nieuw.map { abs($0.timeIntervalSince(g)) >= 60 } } ?? false
    return VStack(alignment: rechts ? .trailing : .leading, spacing: Ruimte.tegen) {
      Text(naam).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
        if let g = gepland, anders, let n = nieuw {
          Text(Vlucht.uur(g)).font(.system(size: 15)).monospacedDigit().strikethrough().foregroundStyle(.secondary)
          Text(Vlucht.uur(n)).font(.system(size: 24, weight: .semibold)).monospacedDigit().foregroundStyle(.orange)
        } else if let t = gepland ?? nieuw {
          Text(Vlucht.uur(t)).font(.system(size: 24, weight: .semibold)).monospacedDigit()
        } else {
          Text(L("onbekend", "unknown", "unbekannt")).font(.system(size: 15)).foregroundStyle(.secondary)
        }
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func tegel(_ naam: String, _ waarde: String, gewisseld: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.tegen) {
      Text(naam).font(.system(size: 11, weight: .medium)).foregroundStyle(gewisseld ? Color.orange : Color.secondary)
      Text(waarde).font(.system(size: 17, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        .foregroundStyle(gewisseld ? Color.orange : Color.primary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 10).padding(.vertical, 8)
    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(gewisseld ? Color.orange.opacity(schema == .dark ? 0.22 : 0.12) : Color(.secondarySystemBackground)))
    .accessibilityElement(children: .combine)
  }

  /// Een gate die Melo al eerder meldde en die nu een andere is.
  private func gateGewisseld(_ s: VluchtStand) -> Bool {
    guard let g = s.gate, let w = volgen.volgt(s.nummer) else { return false }
    return w.gemeld.contains { $0.hasPrefix("gate:") && $0 != "gate:\(g)" }
  }

  private func boarding(_ f: VluchtStand.Fase) -> String {
    switch f {
    case .boarding: L("Nu", "Now", "Jetzt")
    case .gateDicht: L("Dicht", "Closed", "Geschlossen")
    case .vertrokken, .inDeLucht, .geland: L("Klaar", "Done", "Fertig")
    default: "–"
    }
  }

  /// In de lucht: hoe lang nog, een balk in de kleur van de maatschappij en de hoogte.
  private func inDeLucht(_ s: VluchtStand, _ m: Maatschappij) -> some View {
    let a = s.aankomstEcht ?? s.aankomstVerwacht ?? s.aankomstGepland
    let nog = a.map { max(0, Int(($0.timeIntervalSinceNow / 60).rounded())) }
    return VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(alignment: .firstTextBaseline) {
        if let nog { Text(L("Nog \(nog) min", "\(nog) min to go", "Noch \(nog) Min.")).font(.system(size: 15, weight: .semibold)) }
        Spacer(minLength: Ruimte.bij)
        if let h = s.positie?.hoogte { Text("\(h) ft").font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary) }
      }
      GeometryReader { g in
        ZStack(alignment: .leading) {
          Capsule().fill(Color(.secondarySystemBackground))
          Capsule().fill(Color(hex: m.knop)).frame(width: g.size.width * (voortgang(s) ?? 0))
        }
      }
      .frame(height: 6)
    }
    .accessibilityElement(children: .combine)
  }

  /// Waar de stand vandaan komt en hoe oud hij is ("Stand van 08:12 · Schiphol · positie: adsb.lol").
  private func onder(_ s: VluchtStand) -> String {
    var d: [String] = []
    if s.bronnen == [.agenda] { return L("Uit je agenda. Gate en vertraging na Volg.", "From your calendar. Gate and delays after Follow.", "Aus deinem Kalender. Gate und Verspätung nach Folgen.") }
    if s.bronnen.isEmpty { return L("Niet in je agenda. Klik op Volg voor de stand.", "Not in your calendar. Click Follow for the status.", "Nicht in deinem Kalender. Klicke auf Folgen für den Status.") }
    d.append(L("Stand van \(Vlucht.uur(s.opgehaald))", "Status from \(Vlucht.uur(s.opgehaald))", "Stand von \(Vlucht.uur(s.opgehaald))"))
    if s.bronnen.contains(.schiphol) { d.append("Schiphol") }
    if s.bronnen.contains(.adsb) { d.append(L("positie: adsb.lol", "position: adsb.lol", "Position: adsb.lol")) }
    return d.joined(separator: " · ")
  }

  private func volg() async {
    bezig = true; defer { bezig = false }
    _ = await Meldingen.vraagToestemming()
    let u = await VluchtDienst.haal(stand.nummer, datum: stand.datum, agenda: stand.bronnen.contains(.agenda) ? stand : nil)
    stand = u.stand; noot = u.noot
    if !u.stand.klaar { volgen.volg(u.stand) }
  }
}

/// De boog tussen vertrek en aankomst: gestippeld, en in de lucht doorgetrokken tot waar het vliegtuig is.
private struct Boog: View {
  var voortgang: Double?
  var kleur: Color
  var vliegtuig: Color

  nonisolated static func punt(_ t: Double, _ r: CGRect) -> CGPoint {
    // Kwadratische kromme van links onder via het midden boven naar rechts onder.
    let p0 = CGPoint(x: r.minX + 4, y: r.maxY - 6), p1 = CGPoint(x: r.midX, y: r.minY - 10), p2 = CGPoint(x: r.maxX - 4, y: r.maxY - 6)
    let u = 1 - t
    return CGPoint(x: u * u * p0.x + 2 * u * t * p1.x + t * t * p2.x, y: u * u * p0.y + 2 * u * t * p1.y + t * t * p2.y)
  }

  private struct Kromme: Shape {
    func path(in r: CGRect) -> Path {
      var p = Path()
      p.move(to: Boog.punt(0, r))
      p.addQuadCurve(to: Boog.punt(1, r), control: CGPoint(x: r.midX, y: r.minY - 10))
      return p
    }
  }

  var body: some View {
    GeometryReader { g in
      let r = CGRect(origin: .zero, size: g.size)
      let t = voortgang ?? 0.5
      let a = Boog.punt(max(0, t - 0.01), r), b = Boog.punt(min(1, t + 0.01), r)
      let hoek = atan2(b.y - a.y, b.x - a.x)
      ZStack {
        Kromme().stroke(kleur.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 5]))
        if let v = voortgang { Kromme().trim(from: 0, to: v).stroke(kleur, style: StrokeStyle(lineWidth: 2, lineCap: .round)) }
        Circle().fill(kleur).frame(width: 5, height: 5).position(Boog.punt(0, r))
        Circle().fill(kleur).frame(width: 5, height: 5).position(Boog.punt(1, r))
        Image(systemName: "airplane").font(.system(size: 18, weight: .semibold)).foregroundStyle(vliegtuig)
          .rotationEffect(.radians(hoek)).position(Boog.punt(t, r))
      }
    }
  }
}

/// Kleur en naam van de maatschappij, op de IATA-code van het vluchtnummer. Geen logo's. Onbekend: Melo-blauw.
struct Maatschappij {
  var naam: String
  /// Verloop van linksboven naar rechtsonder.
  var van: UInt32
  var tot: UInt32
  var tekst: Color = .white
  /// Een tweede huiskleur (Lufthansa-geel), voor het vliegtuig en de Volg-knop.
  var accent: Color? = nil
  var accentHex: UInt32? = nil

  /// De Volg-knop en de voortgangsbalk.
  var knop: UInt32 { accentHex ?? van }
  var knopTekst: Color { accentHex == nil ? tekst : Color(hex: van) }

  private static func m(_ naam: String, _ van: UInt32, _ tot: UInt32, tekst: Color = .white, accent: UInt32? = nil) -> Maatschappij {
    Maatschappij(naam: naam, van: van, tot: tot, tekst: tekst, accent: accent.map { Color(hex: $0) }, accentHex: accent)
  }

  static let tabel: [String: Maatschappij] = [
    "KL": m("KLM", 0x00A1DE, 0x0077C8),
    "HV": m("Transavia", 0x00D66C, 0x00B35A),
    "TO": m("Transavia", 0x00D66C, 0x00B35A),
    "LH": m("Lufthansa", 0x05164D, 0x0A2A6E, accent: 0xFFAD00),
    "U2": m("easyJet", 0xFF6600, 0xF25500),
    "EC": m("easyJet", 0xFF6600, 0xF25500),
    "FR": m("Ryanair", 0x073590, 0x052A73, accent: 0xF1C933),
    "BA": m("British Airways", 0x0E2A5C, 0x1B3F80),
    "AF": m("Air France", 0x002157, 0x0B3478),
    "SN": m("Brussels Airlines", 0x00235F, 0x003A8C),
    "EW": m("Eurowings", 0xA6005B, 0x86004A),
    "VY": m("Vueling", 0xFFCC00, 0xF2B800, tekst: Color(hex: 0x333333)),
    "LX": m("Swiss", 0xE2001A, 0xC20016),
  ]

  static func van(_ n: VluchtNummer) -> Maatschappij {
    tabel[n.iata.uppercased()] ?? m(n.iata.uppercased(), 0x1A8CFF, 0x0A6FE0)
  }
}

/// Vluchten volgen aan of uit (op de iPhone in Instellingen › Proactief). Standaard aan.
enum ProactiefInstelling {
  static let vlucht = "proactief.vlucht"
  static var vluchtAan: Bool { UserDefaults.standard.object(forKey: vlucht) as? Bool ?? true }
}

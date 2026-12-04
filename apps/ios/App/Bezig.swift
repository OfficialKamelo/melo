// Melo is bezig (23 nov 2026, bord "Melo is bezig"): de stappen met een vinkje terwijl Melo werkt ("Je mail gelezen",
// "4 mails van Bol.com gevonden", "Kaart maken voor jou"), en bij een klus die iets verandert: "Ik doe nog niets. Eerst kijk jij."
// Elke stap is echt: de app zet hem pas neer als hij gebeurd is (MailOrdenen, AgendaOrdenen) of het model riep de tool echt aan
// (Gedeeld/Stappen.swift, StappenBoek). Geen nepvoortgang.
import SwiftUI

@MainActor final class Bezig: ObservableObject {
  static let gedeeld = Bezig()
  struct Stap: Identifiable, Equatable { let id: Int; var tekst: String; var klaar: Bool }
  @Published private(set) var stappen: [Stap] = []
  /// Een klus die straks een kaart geeft: "Ik doe nog niets. Eerst kijk jij."
  @Published private(set) var eerstJij = false
  /// Wat Melo vond, terwijl de kaart wacht: "Ik vond 4 mails van Bol.com. Kijk even mee."
  @Published private(set) var vondst: String?
  /// De stappen staan los onder het gesprek (er is nog geen leeg antwoord dat ze toont).
  @Published private(set) var los = false
  /// Er loopt iets, van de eerste stap tot de bon of het antwoord (ook terwijl de kaart wacht).
  @Published private(set) var aan = false
  /// De klus van nu: een late stap van een gestopte klus telt niet meer mee.
  private(set) var klus = 0
  private var teller = 0

  /// Een nieuwe klus, met de eerste stap waar Melo nu mee bezig is. Geeft het nummer van de klus.
  @discardableResult func begin(_ tekst: String? = nil, eerstJij: Bool = false, los: Bool = false) -> Int {
    klus += 1; stappen = []; vondst = nil; aan = true
    self.eerstJij = eerstJij; self.los = los
    if let tekst { stap(tekst) }
    return klus
  }
  /// De stap van nu is klaar (met `gedaan` als de tekst verandert: "Mail lezen" → "Je mail gelezen"), en hier begint de volgende.
  func stap(_ tekst: String, klaar gedaan: String? = nil) {
    withAnimation(Beweging.groei) {
      af(gedaan)
      teller += 1
      stappen.append(Stap(id: teller, tekst: tekst, klaar: false))
      if stappen.count > 6 { stappen.removeFirst(stappen.count - 6) }
    }
  }
  /// Een stap die al gebeurd is, zonder dat er een volgende loopt (een tool van het model).
  func gedaan(_ tekst: String) {
    guard aan, stappen.last?.tekst != tekst else { return }
    withAnimation(Beweging.groei) { teller += 1; stappen.append(Stap(id: teller, tekst: tekst, klaar: true)); if stappen.count > 6 { stappen.removeFirst() } }
  }
  /// De kaart staat er: alles af, en de zin erboven.
  func kaart(_ zin: String) { withAnimation(Beweging.groei) { af(nil); vondst = zin } }
  /// Na je ja: Melo doet het nu echt.
  func doet(_ tekst: String) { withAnimation(Beweging.groei) { vondst = nil; eerstJij = false; stappen = []; teller += 1; stappen = [Stap(id: teller, tekst: tekst, klaar: false)] } }
  /// Je tikte op de kaart: na Ja doet Melo het; na Nee stopt de regel (het antwoord komt meteen).
  func naKaart(_ ja: Bool) { if ja { doet(Self.doeHetNu) } else { withAnimation(Beweging.groei) { vondst = nil; stappen = []; eerstJij = false } } }
  func klaar(_ k: Int? = nil) {
    guard k == nil || k == klus else { return }
    withAnimation(Beweging.groei) { stappen = []; vondst = nil; eerstJij = false; aan = false; los = false }
  }
  private func af(_ tekst: String?) {
    guard let i = stappen.indices.last, !stappen[i].klaar else { return }
    if let tekst { stappen[i].tekst = tekst }
    stappen[i].klaar = true
  }

  // De woorden
  static var ikDoeNogNiets: String { L("Ik doe nog niets. Eerst kijk jij.", "I’m not doing anything yet. You look first.", "Ich mache noch nichts. Erst schaust du.") }
  static var evenKijken: String { L("Even kijken…", "Having a look…", "Ich schaue kurz…") }
  static var kaartMaken: String { L("Kaart maken voor jou", "Making a card for you", "Karte für dich machen") }
  static var kijkMee: String { L("Kijk even mee.", "Have a look.", "Schau kurz mit.") }
  static var mailLezen: String { L("Je mail lezen", "Reading your mail", "Deine Mail lesen") }
  static var mailGelezen: String { L("Je mail gelezen", "Read your mail", "Deine Mail gelesen") }
  static func mailsGevonden(_ n: Int, van: String?) -> String {
    if let van { return n == 1 ? L("1 mail van \(van) gevonden", "Found 1 email from \(van)", "1 E-Mail von \(van) gefunden") : L("\(n) mails van \(van) gevonden", "Found \(n) emails from \(van)", "\(n) E-Mails von \(van) gefunden") }
    return n == 1 ? L("1 mail gevonden", "Found 1 email", "1 E-Mail gefunden") : L("\(n) mails gevonden", "Found \(n) emails", "\(n) E-Mails gefunden")
  }
  /// "Ik vond 4 mails van Bol.com. Kijk even mee."
  static func vondMails(_ n: Int, van: String?) -> String {
    let z: String
    if let van { z = n == 1 ? L("Ik vond 1 mail van \(van).", "I found 1 email from \(van).", "Ich habe 1 E-Mail von \(van) gefunden.") : L("Ik vond \(n) mails van \(van).", "I found \(n) emails from \(van).", "Ich habe \(n) E-Mails von \(van) gefunden.") }
    else { z = n == 1 ? L("Ik vond 1 mail.", "I found 1 email.", "Ich habe 1 E-Mail gefunden.") : L("Ik vond \(n) mails.", "I found \(n) emails.", "Ich habe \(n) E-Mails gefunden.") }
    return z + " " + kijkMee
  }
  static var zoeken: String { L("Zoeken wat je bedoelt", "Finding what you mean", "Suchen, was du meinst") }
  static var agendaLezen: String { L("In je agenda kijken", "Checking your calendar", "In deinen Kalender schauen") }
  static var gevonden: String { L("Gevonden", "Found it", "Gefunden") }
  static func gevonden(_ n: Int) -> String { n == 1 ? L("1 gevonden", "Found 1", "1 gefunden") : L("\(n) gevonden", "Found \(n)", "\(n) gefunden") }
  static var bezigMet: String { L("Bezig…", "Working…", "Ich arbeite daran…") }
  static var doeHetNu: String { L("Ik doe het nu", "Doing it now", "Ich mache es jetzt") }
}

/// De losse plek onder het gesprek.
struct BezigSlot: View {
  @ObservedObject private var bezig = Bezig.gedeeld
  var body: some View { if bezig.aan, bezig.los { BezigKaart().transition(.opacity) } }
}

/// Terwijl het model of de takenmotor werkt: de orb met wat hij doet, en eronder de stappen die al klaar zijn.
struct DenktRij: View {
  let stand: OrbStand
  let kop: String
  @ObservedObject private var bezig = Bezig.gedeeld
  @ObservedObject private var live = MeloStappenLive.gedeeld
  var body: some View {
    if bezig.aan, !bezig.los, bezig.eerstJij || !bezig.stappen.isEmpty { BezigKaart(kop: bezig.eerstJij ? nil : kop, stand: stand) }
    else {
      HStack(spacing: 8) {
        MeloOrb(stand: stand, grootte: 32)
        // Wat Melo doet (2 dec, MeloStappenVlak.swift): de echte stap van nu als één rustige regel; anders de kop.
        if let s = live.nu { MeloStappenRegel(stap: s, grootte: meeschalend(16)) }
        else { Text(kop).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst).contentTransition(.opacity) }
      }
    }
  }
}

/// Orb met "Even kijken…", de stappen eronder, en de regel dat Melo nog niets doet.
struct BezigKaart: View {
  @ObservedObject var bezig = Bezig.gedeeld
  /// De kop naast de orb; leeg: "Even kijken…".
  var kop: String? = nil
  var stand: OrbStand = .denkt
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let v = bezig.vondst {
        Text(v).font(.system(size: meeschalend(17))).lineSpacing(3).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
          .transition(.opacity)
      } else {
        HStack(spacing: 8) {
          MeloOrb(stand: stand, grootte: 32)
          Text(kop ?? (bezig.eerstJij ? Bezig.evenKijken : Bezig.bezigMet))
            .font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
        }
        StapLijst(stappen: bezig.stappen)
        if bezig.eerstJij {
          Text(Bezig.ikDoeNogNiets).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).padding(.leading, 8)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("bezigKaart")
  }
}

struct StapLijst: View {
  let stappen: [Bezig.Stap]
  var body: some View {
    if !stappen.isEmpty {
      VStack(alignment: .leading, spacing: 16) {
        ForEach(stappen) { s in
          HStack(spacing: 16) {
            if s.klaar { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(MeloKleur.groen).frame(width: 20, height: 20) }
            else { DraaiRing().frame(width: 20, height: 20) }
            Text(s.tekst).font(.system(size: meeschalend(17), weight: s.klaar ? .regular : .semibold))
              .foregroundStyle(s.klaar ? MeloKleur.grijs : MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
          }
          .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
        }
      }
      .padding(.leading, 8)
    }
  }
}

/// Bezig: een open ring die draait. Met Minder beweging staat hij stil.
struct DraaiRing: View {
  @Environment(\.accessibilityReduceMotion) private var rustig
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: rustig)) { t in
      Circle().trim(from: 0, to: 0.75).stroke(MeloKleur.blauw, style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).padding(2)
        .rotationEffect(.degrees(rustig ? 0 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9 * 360))
    }
    .accessibilityHidden(true)
  }
}

#if !TOETS   // toets-borden.sh bouwt zonder het gesprek
extension MeloBericht {
  /// De app las dit zelf (geen model): de regel "Gekeken in je agenda" boven het antwoord. Alleen als er echt iets gelezen is.
  func gekeken(_ waar: [String]) -> MeloBericht {
    guard !waar.isEmpty else { return self }
    var b = self
    b.stappen = StappenVerslag(stappen: (b.stappen?.stappen ?? []) + waar.map { Stap(tool: $0) }, duur: b.stappen?.duur ?? 0)
    return b
  }
}
#endif

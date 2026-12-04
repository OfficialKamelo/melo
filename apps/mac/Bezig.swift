// Melo is bezig (23 nov 2026, bord "Melo is bezig"): de stappen met een vinkje terwijl Melo werkt ("Je mail gelezen",
// "4 mails van Bol.com gevonden", "Kaart maken voor jou"), en bij een klus die iets verandert: "Ik doe nog niets. Eerst kijk jij."
// Elke stap is echt: de app zet hem pas neer als hij gebeurd is (MailOrdenen, AgendaOrdenen) of het model riep de tool echt aan
// (Stappen.swift, StappenBoek). Geen nepvoortgang. Gelijk met App/Bezig.swift van de iPhone.
import SwiftUI

@MainActor final class Bezig: ObservableObject {
  static let gedeeld = Bezig()
  struct Stap: Identifiable, Equatable { let id: Int; var tekst: String; var klaar: Bool }
  @Published private(set) var stappen: [Stap] = []
  /// Een klus die straks een kaart geeft: "Ik doe nog niets. Eerst kijk jij."
  @Published private(set) var eerstJij = false
  /// Wat Melo vond, terwijl de kaart wacht: "Ik vond 4 mails van Bol.com. Kijk even mee."
  @Published private(set) var vondst: String?
  /// Bij welk antwoord de stappen staan (Msg.id): op de Mac kunnen meer gesprekken tegelijk bezig zijn.
  @Published private(set) var bij: UUID?
  /// Er loopt iets, van de eerste stap tot de bon of het antwoord (ook terwijl de kaart wacht).
  @Published private(set) var aan = false
  /// De klus van nu: een late stap van een gestopte klus telt niet meer mee.
  private(set) var klus = 0
  private var teller = 0

  /// Een nieuwe klus, met de eerste stap waar Melo nu mee bezig is. Geeft het nummer van de klus.
  @discardableResult func begin(_ tekst: String? = nil, eerstJij: Bool = false, bij: UUID?) -> Int {
    klus += 1; stappen = []; vondst = nil; aan = true
    self.eerstJij = eerstJij; self.bij = bij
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
  /// De stap van nu krijgt een andere tekst ("10 van 25 klaar. Stoppen kan.").
  func lopend(_ tekst: String) {
    guard aan else { return }
    if let i = stappen.indices.last, !stappen[i].klaar { stappen[i].tekst = tekst } else { doet(tekst) }
  }
  /// Je tikte op de kaart: na Ja doet Melo het; na Nee stopt de regel (het antwoord komt meteen).
  func naKaart(_ ja: Bool) { if ja { doet(Self.doeHetNu) } else { withAnimation(Beweging.groei) { vondst = nil; stappen = []; eerstJij = false } } }
  func klaar(_ k: Int? = nil) {
    guard k == nil || k == klus else { return }
    withAnimation(Beweging.groei) { stappen = []; vondst = nil; eerstJij = false; aan = false; bij = nil }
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

/// Terwijl Melo werkt aan dit antwoord: de orb met wat hij doet, en bij stappen de stappen. Zonder stappen: de gewone regel.
struct WachtRij<Gewoon: View>: View {
  let id: UUID
  let kop: String
  let stand: OrbStand
  @ViewBuilder let gewoon: Gewoon
  @ObservedObject private var bezig = Bezig.gedeeld
  var body: some View {
    if bezig.aan, bezig.bij == id, bezig.eerstJij || bezig.vondst != nil || !bezig.stappen.isEmpty { BezigKaart(kop: bezig.eerstJij ? nil : kop, stand: stand) }
    else { gewoon }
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
        Text(v).font(.system(size: 13.5)).lineSpacing(3).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
          .transition(.opacity)
      } else {
        HStack(spacing: 8) {
          MeloOrb(stand: stand, grootte: 24)
          Text(kop ?? (bezig.eerstJij ? Bezig.evenKijken : Bezig.bezigMet))
            .font(.system(size: 13.5, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
        }
        StapLijst(stappen: bezig.stappen)
        if bezig.eerstJij {
          Text(Bezig.ikDoeNogNiets).font(.system(size: 12.5)).foregroundStyle(MeloKleur.grijs).padding(.leading, 8)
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
      VStack(alignment: .leading, spacing: 8) {
        ForEach(stappen) { s in
          HStack(spacing: 8) {
            if s.klaar { Image(systemName: "checkmark").font(.system(size: 11.5, weight: .bold)).foregroundStyle(MeloKleur.groen).frame(width: 16, height: 16) }
            else { DraaiRing().frame(width: 16, height: 16) }
            Text(s.tekst).font(.system(size: 13.5, weight: s.klaar ? .regular : .semibold))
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
      Circle().trim(from: 0, to: 0.75).stroke(MeloKleur.blauw, style: StrokeStyle(lineWidth: 2, lineCap: .round)).padding(2)
        .rotationEffect(.degrees(rustig ? 0 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9 * 360))
    }
    .accessibilityHidden(true)
  }
}

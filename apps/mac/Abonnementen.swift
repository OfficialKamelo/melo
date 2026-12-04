// Je abonnementen en rekeningen uit je mail (18 nov 2026: "als je een mail binnenkrijgt met een betaalrekening of je
// sluit een abonnement af, dat die in de agenda komt; en opzeggen binnen 1 klik"). Drie stukken:
//   1. MailVondstenKaart: wat Je ochtend in nieuwe mail vond (MailVondsten), op één kaart met vinkjes. Zet erin zet de
//      aangevinkte punten in je agenda (Plannen.zetErin, door de Poort) en bewaart de abonnementen; daarna Zet terug.
//   2. AbonnementOpslag: de lijst, op deze Mac (Application Support/Melo/abonnementen.json, niet in de iCloud-back-up;
//      in een proef alleen in het geheugen, JouwRegels.inProef).
//   3. AbonnementenPaneel: wat je hebt, wat het kost, tot wanneer je kunt opzeggen, en per abonnement Zeg op: de
//      opzegpagina van de afzender in je browser, anders een opzegmail in Mail die jij verstuurt. Melo verstuurt en betaalt niets.
// Gelijk met de iPhone (App/Abonnementen.swift in melo-ios); op de Mac een paneel onder de chat in plaats van een blad.
import SwiftUI
import AppKit

@MainActor final class AbonnementOpslag: ObservableObject {
  static let gedeeld = AbonnementOpslag()
  @Published private(set) var lijst: [Abonnement] = []
  /// Het scherm Abonnementen tonen (vanuit de chat: "mijn abonnementen", "zeg Videoland op").
  @Published var toon = false
  /// Bij "zeg Videoland op": dit abonnement bovenaan, met de opzegkaart open.
  @Published var focus: String?

  private let bestand: URL?
  init(bestand: URL? = AbonnementOpslag.standaardBestand) {
    self.bestand = bestand
    if let bestand, let d = try? Data(contentsOf: bestand), let l = try? JSONDecoder().decode([Abonnement].self, from: d) { lijst = l }
  }
  nonisolated static var standaardBestand: URL? {
    guard !JouwRegels.inProef else { return nil }
    var map = URL.applicationSupportDirectory.appending(path: "Melo", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    var v = URLResourceValues(); v.isExcludedFromBackup = true; try? map.setResourceValues(v)
    return map.appending(path: "abonnementen.json")
  }

  /// Bewaren na jouw tik. Hetzelfde abonnement (naam en begin) wordt vervangen, niet dubbel.
  func voeg(_ a: Abonnement) {
    lijst.removeAll { $0.id == a.id }
    lijst.insert(a, at: 0)
    schrijf()
  }
  func wis(_ a: Abonnement) { lijst.removeAll { $0.id == a.id }; schrijf() }
  /// Delete data (audit 18 nov): ook de lijst in het geheugen, anders schreef de volgende Zet erin hem terug.
  func wisAlles() {
    lijst = []; focus = nil
    if let bestand { try? FileManager.default.removeItem(at: bestand) }
  }
  private func schrijf() {
    guard let bestand, let d = try? JSONEncoder().encode(lijst) else { return }
    try? d.write(to: bestand, options: [.atomic, .completeFileProtection])
  }

  /// "mijn abonnementen", "welke abonnementen heb ik", "zeg Videoland op". Geeft de naam bij opzeggen, of "" voor de lijst.
  func vraag(_ t: String) -> String? {
    let v = t.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    if v.range(of: #"^(?:toon |laat .{0,10}zien |open )?(?:mijn |je |m'n )?(?:abonnementen|subscriptions|abos)$|welke abonnementen|which subscriptions|welche abos"#, options: .regularExpression) != nil { return "" }
    guard v.range(of: #"\b(?:zeg|opzeggen|cancel|kündig)"#, options: .regularExpression) != nil else { return nil }
    return lijst.first { v.contains($0.naam.lowercased()) }?.naam
  }
}

extension Abonnementen {
  /// De agendapunten als plankaart-punten: een hele dag, met de melding en de notitie.
  static func planPunten(_ a: Abonnement, taal: String = MeloTaal.nu.rawValue) -> [PlanPunt] {
    punten(a, taal: taal).map { p in
      PlanPunt(herinnering: false, titel: p.titel, begin: p.dag, minuten: 24 * 60, plek: "", metTijd: false, heleDag: true,
               vooraf: p.melding, notitie: p.notitie)
    }
  }
}

extension MailVondst {
  var planPunten: [PlanPunt] {
    switch self {
    case .rekening(_, let v): Array(Betaaldag.punten(v).prefix(v.dagen.count == 1 ? 1 : 0))   // twee datums: niet vanuit mail, jij kiest in de chat
    case .abonnement(_, let a): Abonnementen.planPunten(a)
    }
  }
  var titel: String { planPunten.first?.titel ?? { if case .abonnement(_, let a) = self { a.naam } else { "" } }() }
  var regel: String {
    switch self {
    case .rekening(_, let v): return v.dagen.first.map { Vormen.dagTekst($0) + " · " + L("hele dag", "all day", "ganztägig") } ?? ""
    case .abonnement(_, let a):
      let p = Abonnementen.punten(a).first
      return [p.map { Vormen.dagTekst($0.dag) }, [a.prijs, a.per].compactMap { $0 }.joined(separator: " ")].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
  }
}

/// Wat Je ochtend in nieuwe mail vond, op één kaart met vinkjes (mockup scherm 4). Niets gaat erin zonder jouw tik.
struct MailVondstenKaart: View {
  let alle: [MailVondst]
  /// Een rekening met twee datums laat de kaart weg: daar kies jij de dag, in de chat (Betaaldag).
  private var vondsten: [MailVondst] { alle.filter { v in if case .abonnement = v { true } else { !v.planPunten.isEmpty } } }
  init(vondsten: [MailVondst], klaar: @escaping () -> Void = {}) { alle = vondsten; self.klaar = klaar }
  /// Klaar (gezet, Niet nu of mislukt): de kaart mag weg.
  var klaar: () -> Void = {}
  @State private var aan: Set<Int> = []
  @State private var bezig = false
  @State private var zin: String?
  @State private var terug: String?
  /// De abonnementen die Zet erin nieuw bewaarde: Zet terug haalt die ook weer weg (audit 18 nov).
  @State private var bewaard: [Abonnement] = []
  @ObservedObject private var opslag = AbonnementOpslag.gedeeld

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let zin {
        Text(zin).font(.system(size: CGFloat(15)))
        if let terug {
          Button { draaiTerug(terug) } label: {
            Label(L("Zet terug", "Undo", "Rückgängig"), systemImage: "arrow.uturn.backward").font(.system(size: CGFloat(13)))
              .padding(.horizontal, 12).frame(height: 30).background(Capsule().strokeBorder(Color.primary.opacity(0.15)))
          }
          .buttonStyle(.plain).accessibilityIdentifier("vondstTerug")
        }
      } else {
        Text(L("Agenda", "Calendar", "Kalender")).font(.system(size: CGFloat(13))).foregroundStyle(.secondary)
        ForEach(Array(vondsten.enumerated()), id: \.offset) { i, v in
          Button { if aan.contains(i) { aan.remove(i) } else { aan.insert(i) } } label: {
            HStack(alignment: .top, spacing: 12) {
              Image(systemName: aan.contains(i) ? "checkmark.square.fill" : "square").font(.system(size: CGFloat(20)))
              VStack(alignment: .leading, spacing: 2) {
                Text(v.titel).font(.system(size: CGFloat(15), weight: .semibold))
                Text(v.regel).font(.system(size: CGFloat(13))).foregroundStyle(.secondary)
              }
              Spacer(minLength: 0)
            }
            .padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain).accessibilityIdentifier("vondst\(i)")
        }
        HStack(spacing: 8) {
          Button(L("Niet nu", "Not now", "Nicht jetzt")) { klaar() }
            .buttonStyle(.plain).frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(Color.primary.opacity(0.08)))
          Button { zetErin() } label: {
            Text(L("Zet erin", "Add", "Eintragen") + (aan.count > 1 ? " (\(aan.count))" : "")).fontWeight(.semibold)
              .foregroundStyle(Color(nsColor: .textBackgroundColor)).frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(Color.primary))
          }
          .buttonStyle(.plain).disabled(aan.isEmpty || bezig).accessibilityIdentifier("vondstenZetErin")
        }
        .font(.system(size: CGFloat(15)))
      }
    }
    .padding(16)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
    .onAppear { aan = Set(vondsten.indices) }
  }

  private func zetErin() {
    let gekozen = aan.sorted().map { vondsten[$0] }
    let punten = gekozen.flatMap(\.planPunten)
    bezig = true
    Task {
      defer { bezig = false }
      if punten.isEmpty {
        for case .abonnement(_, let a) in gekozen { opslag.voeg(a) }
        zin = L("Bewaard bij je abonnementen.", "Saved to your subscriptions.", "Bei deinen Abos gespeichert.")
        return
      }
      do {
        // Meteen.neemOp onthoudt wat erin kwam, zodat Zet terug precies dat weghaalt.
        let (n, t) = try await Meteen.neemOp { try await Plannen.zetErin(punten) }
        for case .abonnement(_, let a) in gekozen {
          if !opslag.lijst.contains(where: { $0.id == a.id }) { bewaard.append(a) }
          opslag.voeg(a)
        }
        terug = Meteen.bewaar(t)
        zin = n == 1 ? L("Staat in je agenda.", "It’s in your calendar.", "Steht in deinem Kalender.")
                     : L("\(n) dingen staan in je agenda.", "\(n) things are in your calendar.", "\(n) Einträge stehen in deinem Kalender.")
      } catch let g as Plannen.Geweigerd { zin = g.zin }
      catch { zin = Planner.zin(.geenToegang) }
    }
  }

  private func draaiTerug(_ id: String) {
    Task {
      let u = await Meteen.draaiTerug(id)
      terug = nil
      for a in bewaard { opslag.wis(a) }
      bewaard = []
      // Alleen "teruggezet" als er echt iets weg is (audit 18 nov).
      switch u {
      case nil: zin = L("Dat was al teruggezet.", "That was already undone.", "Das war schon rückgängig gemacht.")
      case 0?: zin = L("Ik vind het niet meer in je agenda. Misschien heb je het al weggehaald.", "I can’t find it in your calendar anymore. Maybe you already removed it.", "Ich finde es nicht mehr in deinem Kalender. Vielleicht hast du es schon entfernt.")
      default: zin = L("Teruggezet. Het staat niet meer in je agenda.", "Undone. It’s no longer in your calendar.", "Rückgängig gemacht. Es steht nicht mehr in deinem Kalender.")
      }
    }
  }
}

/// Je abonnementen (mockup scherm 5 en 6), als paneel onder de chat ("mijn abonnementen", "zeg Videoland op").
/// Zeg op: de opzegpagina in je browser (alleen https van hun eigen domein), anders een opzegmail in Mail die jij verstuurt.
struct AbonnementenPaneel: View {
  @ObservedObject private var opslag = AbonnementOpslag.gedeeld

  var body: some View {
    if opslag.toon {
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text(L("Abonnementen", "Subscriptions", "Abos")).font(.system(size: 15, weight: .semibold))
          Spacer(minLength: 0)
          Button(L("Sluit", "Close", "Schließen")) { opslag.toon = false; opslag.focus = nil }.buttonStyle(.plain).foregroundStyle(.secondary)
            .keyboardShortcut(.cancelAction)
        }
        if opslag.lijst.isEmpty {
          Text(L("Nog geen abonnementen. Melo zet ze hier als je een bevestiging in je mail op Zet erin klikt.",
                 "No subscriptions yet. Melo adds them when you click Add on a confirmation from your mail.",
                 "Noch keine Abos. Melo trägt sie ein, wenn du bei einer Bestätigung aus deiner Mail auf Eintragen klickst."))
            .font(.system(size: 13)).foregroundStyle(.secondary)
        }
        ForEach(gesorteerd) { a in
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
              Text(a.naam).font(.system(size: 13, weight: .semibold))
              Text(regel(a)).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if Abonnementen.weg(a) != .geen {
              Button { zegOp(a) } label: {
                Text(L("Zeg op", "Cancel", "Kündigen")).font(.system(size: 13, weight: .medium)).foregroundStyle(.background)
                  .padding(.horizontal, 14).frame(height: 30).background(Capsule().fill(.primary))
              }
              .buttonStyle(.plain)
            }
          }
          .contextMenu { Button(L("Wis", "Delete", "Löschen"), role: .destructive) { opslag.wis(a) } }
        }
        Text(L("Uit je mail.", "From your mail.", "Aus deiner Mail."))
          .font(.system(size: 11)).foregroundStyle(.tertiary)
      }
      .padding(16)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(nsColor: .textBackgroundColor))
        .shadow(color: .black.opacity(0.07), radius: 12, y: 2))
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
      .frame(maxWidth: 720).padding(.horizontal, 20).padding(.bottom, 8)
    }
  }

  private var gesorteerd: [Abonnement] {
    guard let f = opslag.focus?.lowercased() else { return opslag.lijst }
    return opslag.lijst.filter { $0.naam.lowercased() == f } + opslag.lijst.filter { $0.naam.lowercased() != f }
  }

  private func regel(_ a: Abonnement) -> String {
    let prijs = [a.prijs, a.per].compactMap { $0 }.joined(separator: " ")
    let tot: String? = a.laatsteOpzegdag().map { L("opzeggen tot ", "cancel by ", "kündbar bis ") + Vormen.dagTekst($0) }
      ?? (a.looptijdMaanden == nil ? L("elke maand opzegbaar", "cancel any month", "monatlich kündbar") : nil)
    return [prijs.isEmpty ? nil : prijs, tot].compactMap { $0 }.joined(separator: " · ")
  }

  private func zegOp(_ a: Abonnement) {
    switch Abonnementen.weg(a) {
    case .pagina(let u): NSWorkspace.shared.open(u)
    case .mail(let adres):
      // Een opzegmail in Mail, klaar om te versturen. Jij klikt daar op Verstuur; Melo verstuurt niets.
      let b = Abonnementen.opzegBrief(a)
      var c = URLComponents(); c.scheme = "mailto"; c.path = adres
      c.queryItems = [URLQueryItem(name: "subject", value: b.onderwerp), URLQueryItem(name: "body", value: b.tekst)]
      if let u = c.url { NSWorkspace.shared.open(u) }
    case .geen: break
    }
  }
}

// Je abonnementen en rekeningen uit je mail (18 nov 2026: "als je een mail binnenkrijgt met een betaalrekening of je
// sluit een abonnement af, dat die in de agenda komt; en opzeggen binnen 1 klik"). Drie stukken:
//   1. MailVondstenKaart: wat Je ochtend in nieuwe mail vond (MailVondsten), op één kaart met vinkjes. Zet erin zet de
//      aangevinkte punten in je agenda (Plannen.zetErin, door de Poort) en bewaart de abonnementen; daarna Zet terug.
//   2. AbonnementOpslag: de lijst, op deze iPhone (Application Support/Melo/abonnementen.json, niet in de iCloud-back-up;
//      in een proef alleen in het geheugen, JouwRegels.inProef).
//   3. AbonnementenScherm: wat je hebt, wat het kost, tot wanneer je kunt opzeggen, en per abonnement Zeg op: de
//      opzegpagina van de afzender in Melo, anders een opzegmail in Mail die jij verstuurt. Melo verstuurt en betaalt niets.
import SwiftUI
import SafariServices

@MainActor final class AbonnementOpslag: ObservableObject {
  static let gedeeld = AbonnementOpslag()
  @Published private(set) var lijst: [Abonnement] = []
  /// Het scherm Abonnementen tonen (vanuit de chat: "mijn abonnementen", "zeg Videoland op").
  @Published var toon = false
  /// Bij "zeg Videoland op": dit abonnement bovenaan, met de opzegkaart open.
  @Published var focus: String?

  private let bestand: URL?
  /// Gelezen? Niet als de iPhone op slot stond toen dit begon (audit 18 nov): dan schrijft Melo niets, anders zou een leeg
  /// ingelezen lijst je abonnementen overschrijven. Opnieuw lezen na ontgrendelen (Herladen.alles), zoals de andere lijsten.
  private var geladen = false
  init(bestand: URL? = AbonnementOpslag.standaardBestand) {
    self.bestand = bestand
    herlaadAlsNodig()
  }
  @discardableResult func herlaadAlsNodig() -> Bool {
    guard !geladen else { return true }
    guard let bestand else { geladen = true; return true }
    let (l, stand) = Opslag.lees(Abonnement.self, uit: bestand)
    guard stand.geladen else { return false }
    lijst = l; geladen = true
    return true
  }
  static var standaardBestand: URL? {
    guard !JouwRegels.inProef else { return nil }
    var map = URL.applicationSupportDirectory.appending(path: "Melo", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    var v = URLResourceValues(); v.isExcludedFromBackup = true; try? map.setResourceValues(v)
    return map.appending(path: "abonnementen.json")
  }

  /// Bewaren na jouw tik. Hetzelfde abonnement (naam en begin) wordt vervangen, niet dubbel.
  func voeg(_ a: Abonnement) {
    herlaadAlsNodig()
    lijst.removeAll { $0.id == a.id }
    lijst.insert(a, at: 0)
    schrijf()
  }
  /// Gegevens wissen (audit 18 nov): de lijst en het bestand.
  func wisAlles() {
    lijst = []; geladen = true; focus = nil
    if let bestand { Opslag.wis(bestand) }
  }
  func wis(_ a: Abonnement) { herlaadAlsNodig(); lijst.removeAll { $0.id == a.id }; schrijf() }
  private func schrijf() {
    guard let bestand, geladen, let d = try? JSONEncoder().encode(lijst) else { return }
    Opslag.schrijf(d, naar: bestand)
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
      PlanPunt(herinnering: false, titel: p.titel, begin: p.dag, minuten: 24 * 60, plek: "", metTijd: false, tot: p.dag,
               vooraf: p.melding, notitie: p.notitie)
    }
  }
}

extension MailVondst {
  var planPunten: [PlanPunt] {
    switch self {
    case .rekening(_, let v): Array(Betaaldag.punten(v).prefix(v.dagen.count == 1 ? 1 : 0))   // twee datums: niet vanuit mail, jij kiest in de chat
    case .abonnement(_, let a): Abonnementen.planPunten(a)
    case .boeking(_, let b):
      [PlanPunt(herinnering: false, titel: b.titel, begin: b.begin, minuten: b.minuten, plek: b.plek, metTijd: b.metTijd,
                tot: b.tot ?? (b.metTijd ? nil : b.begin), vooraf: b.vooraf, notitie: b.notitie.isEmpty ? nil : b.notitie)]
    case .duurder(_, let w):
      [PlanPunt(herinnering: false, titel: (w.naam.isEmpty ? "" : w.naam + ": ") + Prijswijzigingen.kop(w), begin: w.per,
                minuten: 24 * 60, plek: "", metTijd: false, tot: w.per, vooraf: 7 * 86400 - 9 * 3600,
                notitie: w.notitie.isEmpty ? nil : w.notitie)]
    case .retour(_, let r):
      [PlanPunt(herinnering: false, titel: Retouren.kop(r), begin: r.tot, minuten: 24 * 60, plek: "", metTijd: false, tot: r.tot,
                vooraf: r.vooraf, notitie: r.notitie.isEmpty ? nil : r.notitie)]
    case .garantie(_, let g):
      [PlanPunt(herinnering: false, titel: Garanties.kop(g), begin: g.tot, minuten: 24 * 60, plek: "", metTijd: false, tot: g.tot,
                vooraf: g.vooraf, notitie: g.notitie.isEmpty ? nil : g.notitie)]
    case .school(_, let s):
      [PlanPunt(herinnering: false, titel: s.titel, begin: s.begin, minuten: s.minuten, plek: "", metTijd: s.metTijd,
                tot: s.metTijd ? nil : s.begin, vooraf: s.vooraf, notitie: s.notitie.isEmpty ? nil : s.notitie)]
    }
  }
  var titel: String { planPunten.first?.titel ?? { if case .abonnement(_, let a) = self { a.naam } else { "" } }() }
  /// De dag voor het datum-tegeltje (Je ochtend, Termijnen). Nil: een abonnement zonder datum.
  var dag: Date? {
    if let p = planPunten.first { return p.begin }
    if case .abonnement(_, let a) = self { return Abonnementen.punten(a).first?.dag }
    return nil
  }
  var regel: String {
    switch self {
    case .rekening(_, let v): return v.dagen.first.map { Vormen.dagTekst($0) + " · " + L("hele dag", "all day", "ganztägig") } ?? ""
    case .boeking(_, let b):
      return Vormen.dagTekst(b.begin) + (b.metTijd ? " · " + Dagstart.hhmm(b.begin) : "")
    case .duurder(_, let w):
      return L("Vanaf", "From", "Ab") + " " + Vormen.dagTekst(w.per) + (w.nieuw.map { " · " + $0 + (w.termijn.map { " " + $0 } ?? "") } ?? "")
    case .retour(_, let r):
      return L("Tot", "Until", "Bis") + " " + Vormen.dagTekst(r.tot) + (r.wettelijk ? " · " + L("wettelijke 14 dagen", "legal 14 days", "gesetzliche 14 Tage") : "")
    case .garantie(_, let g):
      return L("Tot", "Until", "Bis") + " " + Vormen.dagTekst(g.tot)
    case .school(_, let s):
      return Vormen.dagTekst(s.begin) + (s.metTijd ? " · " + Dagstart.hhmm(s.begin) : "") + (s.meenemen.map { " · " + L("mee", "bring", "mit") + ": " + $0 } ?? "")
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
  init(vondsten: [MailVondst], afgehandeld: @escaping ([MailVondst]) -> Void = { _ in }, klaar: @escaping () -> Void = {}) {
    alle = vondsten; self.afgehandeld = afgehandeld; self.klaar = klaar
  }
  /// Klaar (gezet, Niet nu of mislukt): de kaart mag weg.
  var klaar: () -> Void = {}
  /// Wat jij afhandelde (18 nov, Je ochtend): na Zet erin wat erin ging, na Niet nu alles op de kaart. Die vondsten komen
  /// niet terug (VondstenBewaar).
  var afgehandeld: ([MailVondst]) -> Void = { _ in }
  @State private var aan: Set<Int> = []
  @State private var bezig = false
  @State private var zin: String?
  @State private var terug: String?
  /// De abonnementen die Zet erin bewaarde: Zet terug haalt die ook weer weg (audit 18 nov).
  @State private var bewaard: [Abonnement] = []
  @ObservedObject private var opslag = AbonnementOpslag.gedeeld

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      if let zin {
        Text(zin).font(.system(size: meeschalend(15)))
        if let terug {
          Button { draaiTerug(terug) } label: {
            Label(Meteen.terugKnop, systemImage: "arrow.uturn.backward").font(.system(size: meeschalend(15)))
              .padding(.horizontal, 12).frame(height: 30).background(Capsule().strokeBorder(Color.primary.opacity(0.15)))
          }
          .buttonStyle(.plain).accessibilityIdentifier("vondstTerug")
        }
      } else {
        Text(L("Agenda", "Calendar", "Kalender")).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
        ForEach(Array(vondsten.enumerated()), id: \.offset) { i, v in
          Button { if aan.contains(i) { aan.remove(i) } else { aan.insert(i) } } label: {
            HStack(alignment: .top, spacing: 12) {
              Image(systemName: aan.contains(i) ? "checkmark.square.fill" : "square").font(.system(size: meeschalend(20)))
              VStack(alignment: .leading, spacing: 2) {
                Text(v.titel).font(.system(size: meeschalend(15), weight: .semibold))
                Text(v.regel).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
              }
              Spacer(minLength: 0)
            }
            .padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain).accessibilityIdentifier("vondst\(i)")
        }
        HStack(spacing: Ruimte.bij) {
          Button(L("Niet nu", "Not now", "Nicht jetzt")) { afgehandeld(vondsten); klaar() }
            .buttonStyle(.plain).frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(Color.primary.opacity(0.08)))
          Button { zetErin() } label: {
            Text(L("Zet erin", "Add", "Eintragen") + (aan.count > 1 ? " (\(aan.count))" : "")).fontWeight(.semibold)
              .foregroundStyle(Color(.systemBackground)).frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(Color.primary))
          }
          .buttonStyle(.plain).disabled(aan.isEmpty || bezig).accessibilityIdentifier("vondstenZetErin")
        }
        .font(.system(size: meeschalend(15)))
      }
    }
    .padding(16)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.secondarySystemBackground)))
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
        afgehandeld(gekozen)
        zin = L("Bewaard bij je abonnementen.", "Saved to your subscriptions.", "Bei deinen Abos gespeichert.")
        return
      }
      do {
        // Meteen.neemOp onthoudt wat erin kwam, zodat Zet terug precies dat weghaalt.
        let (n, t) = try await Meteen.neemOp { try await Plannen.zetErin(punten) }
        for case .abonnement(_, let a) in gekozen {
          if !opslag.lijst.contains(where: { $0.id == a.id }) { bewaard.append(a) }   // stond hij er al, dan laat Zet terug hem staan
          opslag.voeg(a)
        }
        afgehandeld(gekozen)
        terug = Meteen.bewaar(t)
        zin = n == 1 ? L("Staat in je agenda.", "It’s in your calendar.", "Steht in deinem Kalender.")
                     : L("\(n) dingen staan in je agenda.", "\(n) things are in your calendar.", "\(n) Einträge stehen in deinem Kalender.")
      } catch let g as Plannen.Geweigerd { zin = g.zin }
      catch { zin = Planner.zin(.geenToegang) }
    }
  }

  private func draaiTerug(_ id: String) {
    Task {
      let u = await Meteen.draaiTerug(id, toestemming: Poort.naTik(Meteen.terugHandeling(id)))
      // Alleen "teruggezet" als het echt weg is (audit 18 nov): mocht Melo het niet weghalen, dan zegt de zin dat en blijft
      // de knop staan. Gelukt: ook de abonnementen die Zet erin bewaarde gaan weer weg.
      if let u, u.nietMogen > 0 { zin = Meteen.teruggedraaid(u); return }
      for a in bewaard { opslag.wis(a) }
      bewaard = []
      terug = nil
      zin = u == nil ? L("Dat was al teruggezet.", "That was already undone.", "Das war schon rückgängig gemacht.") : Meteen.teruggedraaid(u)
    }
  }
}

/// Je abonnementen (mockup scherm 5 en 6). Zeg op: de opzegpagina in Melo, anders een opzegmail die jij verstuurt.
struct AbonnementenScherm: View {
  @ObservedObject private var opslag = AbonnementOpslag.gedeeld
  @State private var pagina: OpzegPagina?
  @State private var brief: OpzegBrief?
  /// Na de opzegpagina of -mail: vragen of de bevestiging van de dienst er is.
  @State private var bevestig: Abonnement?
  @State private var vraagBevestiging = false
  @Environment(\.openURL) private var open

  var body: some View {
    List {
      if opslag.lijst.isEmpty {
        Text(L("Nog geen abonnementen. Melo zet ze hier als je een bevestiging in je mail op Zet erin tikt.",
               "No subscriptions yet. Melo adds them when you tap Add on a confirmation from your mail.",
               "Noch keine Abos. Melo trägt sie ein, wenn du bei einer Bestätigung aus deiner Mail auf Eintragen tippst."))
          .foregroundStyle(.secondary)
      }
      // Melo stelt voor (stap 17): proef loopt binnen 3 dagen af, prijs omhoog, dubbel. Alleen een voorstel.
      let voorstellen = Opzegregels.voorstellen(opslag.lijst)
      if !voorstellen.isEmpty {
        Section(L("Voorstellen", "Suggestions", "Vorschläge")) {
          ForEach(voorstellen) { v in
            Button { if let a = opslag.lijst.first(where: { $0.id == v.abonnement }) { zegOp(a) } } label: {
              Text(v.zin).font(.system(size: meeschalend(15))).foregroundStyle(.primary).multilineTextAlignment(.leading)
            }
          }
        }
      }
      ForEach(gesorteerd) { a in
        VStack(alignment: .leading, spacing: 8) {
          Text(a.naam).font(.headline)
          Text(regel(a)).font(.subheadline).foregroundStyle(.secondary)
          if Opzegregels.weg(a) != .geen {
            Button { zegOp(a) } label: {
              Text(Opzegregels.isApple(a) ? L("Open bij Apple", "Open at Apple", "Bei Apple öffnen") : L("Zeg op", "Cancel", "Kündigen")).fontWeight(.semibold).foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(Color.primary))
            }
            .buttonStyle(.plain).accessibilityIdentifier("zegOp")
          }
        }
        .padding(.vertical, 4)
        .swipeActions { Button(L("Wis", "Delete", "Löschen"), role: .destructive) { opslag.wis(a) } }
      }
      Section {
        NavigationLink { TermijnenScherm() } label: {
          Label(L("Termijnen", "Deadlines", "Fristen"), systemImage: "calendar.badge.clock")
        }
        .accessibilityIdentifier("naarTermijnen")
      }
      Section { } footer: { Text(L("Uit je mail. Melo zegt niets op zonder jouw ja; Apple-abonnementen zeg je op bij Apple.", "From your mail. Melo cancels nothing without your yes; Apple subscriptions you cancel with Apple.", "Aus deiner Mail. Melo kündigt nichts ohne dein Ja; Apple-Abos kündigst du bei Apple.")) }
    }
    .navigationTitle(L("Abonnementen", "Subscriptions", "Abos"))
    .sheet(item: $pagina, onDismiss: { if bevestig != nil { vraagBevestiging = true } }) { SafariPagina(url: $0.url).ignoresSafeArea() }
    .sheet(item: $brief) { b in NavigationStack { OpzegBriefBlad(b: b) } }
    .onChange(of: bevestig) { if bevestig != nil, pagina == nil { vraagBevestiging = true } }
    .confirmationDialog(L("Kreeg je een bevestiging van \(bevestig?.naam ?? "")?", "Did \(bevestig?.naam ?? "") confirm?", "Hat \(bevestig?.naam ?? "") bestätigt?"),
                        isPresented: $vraagBevestiging, titleVisibility: .visible) {
      Button(L("Ja, opgezegd", "Yes, cancelled", "Ja, gekündigt")) { if let a = bevestig { opgezegd(a) }; bevestig = nil }
      Button(L("Nog niet", "Not yet", "Noch nicht"), role: .cancel) { bevestig = nil }
    } message: {
      Text(L("Opgezegd is het pas als de dienst het bevestigt, op hun pagina of in je mail.", "It's only cancelled once the service confirms it, on their page or in your mail.", "Gekündigt ist es erst, wenn der Dienst es bestätigt, auf der Seite oder per Mail."))
    }
    .museWacht()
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

  /// Zeg op (28 nov 2026, Muse-functies stap 17, Gedeeld/Opzeggen.swift): eerst de kaart met dienst, prijs, wat je kwijtraakt,
  /// tot wanneer het loopt en dat het meestal niet terug kan (Zeg op / Niet doen). Daarna zeg je zelf op: de opzegpagina van de
  /// dienst in Melo (Safari; Melo tikt daar niets aan), of de opzegmail klaar in Mail. Banken, verzekeringen, energie, telefoon,
  /// overheid en contracten met een opzegtermijn: de opzegbrief als concept. Apple: alleen de pagina van Apple.
  /// "Opgezegd" zet Melo pas in de geschiedenis als jij zegt dat de bevestiging van de dienst er is.
  private func zegOp(_ a: Abonnement) {
    switch Opzegregels.weg(a) {
    case .apple(let u): open(u)
    case .brief(let waarom): brief = OpzegBrief(abonnement: a, waarom: waarom)
    case .geen: break
    case .pagina(let u):
      Task { if await ja(a) { bevestig = a; pagina = OpzegPagina(url: u) } }
    case .mail(let adres):
      Task {
        guard await ja(a, wat: L("Een opzegmail aan \(adres) klaarzetten in Mail. Jij verstuurt.", "Prepare a cancellation email to \(adres) in Mail. You send it.", "Eine Kündigungsmail an \(adres) in Mail vorbereiten. Du sendest sie."),
                       knop: L("Zet klaar", "Prepare", "Vorbereiten")) else { return }
        // Een opzegmail in Mail, klaar om te versturen. Jij tikt daar op Versturen; Melo verstuurt niets.
        if let u = opzegMail(a, adres: adres) { bevestig = a; open(u) }
      }
    }
  }

  /// De kaart van stap 17, door de poort (Handeling verwijderen, dienst abonnement).
  private func ja(_ a: Abonnement, wat: String? = nil, knop: String = L("Zeg op", "Cancel it", "Kündigen")) async -> Bool {
    let k = Opzegregels.kaart(a)
    let host = a.opzegLink?.host() ?? a.naam
    let h = Handeling(soort: .verwijderen, dienst: "abonnement", doelen: [a.id], actie: "opzeggen", account: host)
    var v = Goedkeuring.Verzoek(soort: .verwijder, waar: host, wat: wat ?? k.regels.joined(separator: "\n"), detail: k.nietTerug, handeling: h)
    v.titel = k.titel; v.jaTekst = knop; v.neeTekst = L("Niet doen", "Don't", "Nicht machen")
    return await Goedkeuring.gedeeld.vraagMetTik(v) != nil
  }

  /// Jij zegt dat de dienst het bevestigde: dan pas "opgezegd" in de geschiedenis.
  private func opgezegd(_ a: Abonnement) {
    GoedkeuringLog.gedeeld.voeg(Beslissing(op: Date(), kop: L("\(a.naam) opgezegd", "\(a.naam) cancelled", "\(a.naam) gekündigt"), waar: a.opzegLink?.host() ?? "",
                                          wat: L("Bevestiging van \(a.naam) gezien", "Saw \(a.naam)'s confirmation", "Bestätigung von \(a.naam) gesehen"), uitkomst: .toegestaan))
  }
}

/// De opzegbrief als concept, met waarom Melo dit niet zelf opzegt. Kopieer of deel; jij verstuurt.
struct OpzegBrief: Identifiable {
  let abonnement: Abonnement
  let waarom: String
  var id: String { abonnement.id }
}

struct OpzegBriefBlad: View {
  let b: OpzegBrief
  var body: some View {
    let brief = Abonnementen.opzegBrief(b.abonnement)
    List {
      Section { Text(b.waarom).font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
      Section(brief.onderwerp) { Text(brief.tekst).font(.system(size: meeschalend(15))).textSelection(.enabled) }
      Section {
        Button(L("Kopieer", "Copy", "Kopieren")) { UIPasteboard.general.string = brief.onderwerp + "\n\n" + brief.tekst }
        ShareLink(item: brief.onderwerp + "\n\n" + brief.tekst) { Text(L("Deel", "Share", "Teilen")) }
      }
    }
    .navigationTitle(L("Opzegbrief", "Cancellation letter", "Kündigungsschreiben")).navigationBarTitleDisplayMode(.inline)
  }
}

/// Een opzegpagina om te tonen (sheet(item:) wil iets met een id).
struct OpzegPagina: Identifiable { let url: URL; var id: String { url.absoluteString } }

/// Een pagina in Melo (Safari, zonder je eigen Safari-gegevens te delen met Melo).
struct SafariPagina: UIViewControllerRepresentable {
  let url: URL
  func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
  func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}

/// Een opzegmail als mailto-link (Mail opent hem klaar om te versturen; Melo verstuurt niets).
func opzegMail(_ a: Abonnement, adres: String) -> URL? {
  let b = Abonnementen.opzegBrief(a)
  var c = URLComponents(); c.scheme = "mailto"; c.path = adres
  c.queryItems = [URLQueryItem(name: "subject", value: b.onderwerp), URLQueryItem(name: "body", value: b.tekst)]
  return c.url
}

/// Wordt duurder (18 nov, mockup): "Wordt € 4,00 duurder", de regel met datum en nieuw bedrag, en twee knoppen. Zeg op opent
/// de opzegpagina van dat abonnement in Melo (of een opzegmail in Mail), alleen als de prijswijziging bij een bewaard
/// abonnement hoort (Prijswijzigingen.zegOp). Prima: afgehandeld, de kaart komt niet terug.
struct DuurderKaart: View {
  let vondst: MailVondst
  let wijziging: Prijswijzigingen.Wijziging
  var afgehandeld: ([MailVondst]) -> Void = { _ in }
  var klaar: () -> Void = {}
  @ObservedObject private var opslag = AbonnementOpslag.gedeeld
  @State private var pagina: OpzegPagina?
  @Environment(\.openURL) private var open

  var body: some View {
    let zeg = Prijswijzigingen.zegOp(wijziging, domein: wijziging.domein, aan: opslag.lijst)
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        if !wijziging.naam.isEmpty { Text(wijziging.naam).font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
        Text(Prijswijzigingen.kop(wijziging)).font(.system(size: meeschalend(22), weight: .bold))
        Text(vondst.regel).font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
      }
      HStack(spacing: Ruimte.bij) {
        Button(L("Prima", "Fine", "Okay")) { afgehandeld([vondst]); klaar() }
          .buttonStyle(.plain).frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(Color.primary.opacity(0.08)))
          .accessibilityIdentifier("duurderPrima")
        if let z = zeg {
          Button {
            switch z.1 {
            case .pagina(let u): pagina = OpzegPagina(url: u)
            case .mail(let adres): if let u = opzegMail(z.0, adres: adres) { open(u) }
            case .geen: break
            }
          } label: {
            Text(L("Zeg op", "Cancel", "Kündigen")).fontWeight(.semibold).foregroundStyle(Color(.systemBackground))
              .frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(Color.primary))
          }
          .buttonStyle(.plain).accessibilityIdentifier("duurderZegOp")
        }
      }
      .font(.system(size: meeschalend(15)))
    }
    .padding(Ruimte.groep)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.secondarySystemBackground)))
    .sheet(item: $pagina) { SafariPagina(url: $0.url).ignoresSafeArea() }
  }
}

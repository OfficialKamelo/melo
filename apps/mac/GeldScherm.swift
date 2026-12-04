// Mac (14 nov 2026, zoals de iPhone): de pagina Geld uit melo-ios App/GeldScherm.swift, met een eigen kop, slepen en "deze Mac".
// De pagina Geld (5 nov: "doe dit sws"; plan docs/melo-ios/GELD.md, route A). Uit je eigen bankafschrift (csv of
// CAMT.053), op deze iPhone: deze maand per categorie, naast vorige maanden, tot je salaris, vaste lasten (duurder
// gemarkeerd) en dubbel betaald. Alle bedragen rekent Gedeeld/Geld.swift in code uit; het model rekent niets.
// Bewaard in de eigen map van de app, versleuteld zolang de iPhone op slot is (.completeFileProtection), met Wis alles.
// Een afschrift komt binnen via Kies afschrift of via Delen / Openen met Melo vanuit de bank-app of Bestanden.
import SwiftUI
import Charts
import UniformTypeIdentifiers
import AppKit

@MainActor final class GeldOpslag: ObservableObject {
  static let gedeeld = GeldOpslag()
  @Published private(set) var boekingen: [Geld.Boeking] = []
  @Published private(set) var saldo: Saldo?
  @Published private(set) var eigen: [String: Geld.Categorie] = [:]
  /// Open de pagina (vanuit de zijbalk of na Openen met Melo).
  @Published var toon = false
  /// Wat er net gebeurde, voor de regel bovenaan ("43 boekingen toegevoegd").
  @Published var melding: String?

  struct Saldo: Codable, Equatable { var centen: Int; var datum: String }
  private struct Bestand: Codable { var boekingen: [Geld.Boeking]; var saldo: Saldo?; var eigen: [String: Geld.Categorie] }

  private let bestand: URL
  init(map: URL = URL.applicationSupportDirectory.appending(path: "Geld", directoryHint: .isDirectory)) {
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    bestand = map.appending(path: "geld.json")
    if let d = try? Data(contentsOf: bestand), let b = try? JSONDecoder().decode(Bestand.self, from: d) {
      boekingen = b.boekingen; saldo = b.saldo; eigen = b.eigen
    }
  }

  private func bewaar() {
    guard let d = try? JSONEncoder().encode(Bestand(boekingen: boekingen, saldo: saldo, eigen: eigen)) else { return }
    try? d.write(to: bestand, options: [.atomic])
  }

  /// Een afschrift erbij. Overlap met wat er al was, telt één keer. Geeft het aantal nieuwe boekingen, of nil als het
  /// geen afschrift is.
  @discardableResult func voegToe(_ data: Data) -> Int? {
    guard let a = Geld.lees(data) else {
      melding = L("Dit bestand is geen bankafschrift dat Melo kan lezen. Exporteer een csv of CAMT.053 uit je bank-app.",
                  "This file isn't a bank statement Melo can read. Export a CSV or CAMT.053 from your bank app.",
                  "Diese Datei ist kein Kontoauszug, den Melo lesen kann. Exportiere eine CSV oder CAMT.053 aus deiner Bank-App.")
      return nil
    }
    let voor = boekingen.count
    boekingen = Geld.samen(boekingen, a.boekingen)
    if let s = a.saldo, saldo == nil || s.datum >= saldo!.datum { saldo = Saldo(centen: s.centen, datum: s.datum) }
    bewaar()
    let n = boekingen.count - voor
    melding = L("\(n) boekingen toegevoegd", "\(n) transactions added", "\(n) Buchungen hinzugefügt")
      + (a.overgeslagen > 0 ? L(", \(a.overgeslagen) regels niet gelezen", ", \(a.overgeslagen) lines not read", ", \(a.overgeslagen) Zeilen nicht gelesen") : "")
    return n
  }

  func voegToe(url: URL) {
    let open = url.startAccessingSecurityScopedResource()
    defer { if open { url.stopAccessingSecurityScopedResource() } }
    if let d = try? Data(contentsOf: url) { voegToe(d) }
  }

  func kies(_ c: Geld.Categorie, voor naam: String) { eigen[Budget.sleutel(naam)] = c; bewaar() }

  func wisAlles() {
    boekingen = []; saldo = nil; eigen = [:]; melding = nil
    try? FileManager.default.removeItem(at: bestand)
  }

#if DEBUG
  /// Proef (-geldProef): het ING-voorbeeld uit toets-geld.swift, zodat de pagina in de simulator iets laat zien.
  func vulProef() {
    wisAlles()
    var regels = ["\"Datum\";\"Naam / Omschrijving\";\"Rekening\";\"Tegenrekening\";\"Code\";\"Af Bij\";\"Bedrag (EUR)\";\"Mutatiesoort\";\"Mededelingen\";\"Saldo na mutatie\";\"Tag\""]
    let cal = Calendar.current, nu = Date()
    func dag(_ maanden: Int, _ d: Int) -> String {
      var c = cal.dateComponents([.year, .month], from: cal.date(byAdding: .month, value: maanden, to: nu)!); c.day = d
      let x = cal.date(from: c)!; let f = DateFormatter(); f.dateFormat = "yyyyMMdd"; return f.string(from: x)
    }
    let vast: [(String, String, String, Int)] = [("Woonbron", "Af", "1050,00", 1), ("Ziggo Services BV", "Af", "49,00", 2), ("Werkgever BV", "Bij", "2850,00", 25), ("Zilveren Kruis", "Af", "148,25", 1)]
    for m in -3...0 {
      for v in vast where !(m == 0 && v.3 > cal.component(.day, from: nu)) { regels.append("\"\(dag(m, v.3))\";\"\(v.0)\";\"NL01\";\"\";\"IC\";\"\(v.1)\";\"\(v.2)\";\"\";\"\";\"\";\"\"") }
      let spotify = m == 0 ? "12,99" : "11,99"
      if m < 0 || cal.component(.day, from: nu) >= 3 { regels.append("\"\(dag(m, 3))\";\"Spotify AB\";\"NL01\";\"\";\"IC\";\"Af\";\"\(spotify)\";\"\";\"\";\"\";\"\"") }
      for (i, b) in ["64,20", "31,15", "48,90", m == 0 ? "92,10" : "27,40"].enumerated() { regels.append("\"\(dag(m, min(2 + i * 6, 28)))\";\"Albert Heijn 1234\";\"NL01\";\"\";\"BA\";\"Af\";\"\(b)\";\"\";\"\";\"\";\"\"") }
      regels.append("\"\(dag(m, 9))\";\"Thuisbezorgd.nl\";\"NL01\";\"\";\"ID\";\"Af\";\"\(m == 0 ? "86,50" : "28,50")\";\"\";\"\";\"\";\"\"")
      regels.append("\"\(dag(m, 11))\";\"NS Groep\";\"NL01\";\"\";\"ID\";\"Af\";\"23,40\";\"\";\"\";\"\";\"\"")
    }
    regels.append("\"\(dag(0, 2))\";\"Ziggo Services BV\";\"NL01\";\"\";\"IC\";\"Af\";\"49,00\";\"\";\"\";\"1840,15\";\"\"")
    voegToe(Data(regels.joined(separator: "\n").utf8))
    melding = nil
  }
#endif
}

struct GeldScherm: View {
  @ObservedObject private var opslag = GeldOpslag.gedeeld
  @State private var kiezen = false
  @State private var wissen = false
  @State private var maand = ""

  private var vandaag: String { Geld.tekst(Date()) }
  private var maanden: [String] { Geld.maanden(opslag.boekingen) }
  private var huidige: String { maanden.contains(maand) ? maand : (maanden.last ?? "") }
  private func euro(_ c: Int) -> String { Budget.euro(c, taal: MeloTaal.nu == .en ? "en" : "nl") }
  private func maandNaam(_ m: String) -> String {
    guard let d = Geld.datum(m + "-01") else { return m }
    let f = DateFormatter(); f.locale = Locale(identifier: L("nl_NL", "en_GB", "de_DE")); f.dateFormat = "LLLL yyyy"; f.timeZone = TimeZone(identifier: "UTC")
    return f.string(from: d).capitalized
  }
  private func dagNaam(_ s: String) -> String {
    guard let d = Geld.datum(s) else { return s }
    let f = DateFormatter(); f.locale = Locale(identifier: L("nl_NL", "en_GB", "de_DE")); f.dateFormat = "EEE d MMM"; f.timeZone = TimeZone(identifier: "UTC")
    return f.string(from: d)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(L("Geld", "Money", "Geld")).font(.system(size: 26, weight: .semibold)).tracking(-0.3)
        .padding(.horizontal, 28).padding(.top, 18).padding(.bottom, 6)
      lijst
    }
    .fileImporter(isPresented: $kiezen, allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .xml, .plainText, .data], allowsMultipleSelection: true) { r in
      if case .success(let urls) = r { for u in urls { opslag.voegToe(url: u) } }
    }
    .confirmationDialog(L("Alles wissen?", "Erase everything?", "Alles löschen?"), isPresented: $wissen, titleVisibility: .visible) {
      Button(L("Wis alle afschriften", "Erase all statements", "Alle Auszüge löschen"), role: .destructive) { opslag.wisAlles() }
    }
    // Een afschrift op het venster slepen (Mac).
    .dropDestination(for: URL.self) { urls, _ in for u in urls { opslag.voegToe(url: u) }; return !urls.isEmpty }
    .accessibilityIdentifier("geldScherm")
  }

  private var lijst: some View {
    List {
      if opslag.boekingen.isEmpty { leeg } else {
        if let m = opslag.melding { Section { Text(m).font(.footnote).foregroundStyle(.secondary) } }
        dezeMaand
        totSalaris
        vasteLasten
        dubbel
        Section {
          Button { kiezen = true } label: { Label(L("Afschrift toevoegen", "Add statement", "Auszug hinzufügen"), systemImage: "plus") }
          Button(role: .destructive) { wissen = true } label: { Label(L("Wis alles", "Erase everything", "Alles löschen"), systemImage: "trash") }
        } footer: {
          Text(L("Je afschriften staan alleen op deze Mac. Melo rekent de bedragen zelf uit; er gaat niets naar Kamelo of een bank.",
                 "Your statements stay on this Mac. Melo calculates the amounts itself; nothing goes to Kamelo or a bank.",
                 "Deine Auszüge bleiben auf diesem Mac. Melo rechnet die Beträge selbst; nichts geht an Kamelo oder eine Bank."))
        }
      }
    }
    .listStyle(.inset)
    .scrollContentBackground(.hidden)
    .frame(maxWidth: 720)
    .frame(maxWidth: .infinity)
  }

  private var leeg: some View {
    Section {
      VStack(alignment: .leading, spacing: 10) {
        Text(L("Zie waar je geld heen gaat", "See where your money goes", "Sieh, wohin dein Geld geht")).font(.title3.weight(.semibold))
        Text(L("Exporteer een afschrift uit je bank-app (csv of CAMT.053) en sleep het hierheen of kies het. Melo zet alles in categorieën, vergelijkt met vorige maanden en zegt wat er nog afgaat tot je salaris. Kamelo kan het niet lezen.",
               "Export a statement from your bank app (CSV or CAMT.053) and drag it here or choose it. Melo sorts it into categories, compares it with earlier months and tells you what still goes out before payday. Kamelo can’t read it.",
               "Exportiere einen Auszug aus deiner Bank-App (CSV oder CAMT.053) und zieh ihn hierher oder wähle ihn. Melo sortiert alles in Kategorien, vergleicht mit früheren Monaten und sagt, was bis zum Gehalt noch abgeht. Es bleibt auf diesem Mac."))
          .foregroundStyle(.secondary)
        Button { kiezen = true } label: { Label(L("Kies afschrift", "Choose statement", "Auszug wählen"), systemImage: "doc.badge.plus") }.buttonStyle(.borderedProminent).padding(.top, 4)
        if let m = opslag.melding { Text(m).font(.footnote).foregroundStyle(.secondary) }
      }
      .padding(.vertical, 8)
    }
  }

  @ViewBuilder private var dezeMaand: some View {
    let per = Geld.perCategorie(opslag.boekingen, maand: huidige, eigen: opslag.eigen)
    let totaal = per.reduce(0) { $0 + $1.centen }
    let vgl = Dictionary(uniqueKeysWithValues: Geld.vergelijk(opslag.boekingen, maand: huidige, eigen: opslag.eigen).map { ($0.categorie, $0.gemiddeld) })
    Section {
      VStack(alignment: .leading, spacing: 6) {
        if maanden.count > 1 {
          Picker("", selection: Binding(get: { huidige }, set: { maand = $0 })) { ForEach(maanden.reversed(), id: \.self) { Text(maandNaam($0)).tag($0) } }
            .pickerStyle(.menu).labelsHidden().padding(.leading, -12)
        } else { Text(maandNaam(huidige)).font(.subheadline).foregroundStyle(.secondary) }
        Text(euro(totaal)).font(.system(size: 34, weight: .semibold)).monospacedDigit()
        Text(L("uitgegeven", "spent", "ausgegeben")).font(.subheadline).foregroundStyle(.secondary)
        // Eén balk in tinten blauw, per categorie (GELD.md: niet groen zoals ChatGPT).
        Chart(Array(per.enumerated()), id: \.offset) { i, p in
          BarMark(x: .value("", p.centen), stacking: .normalized).foregroundStyle(Color(red: 12 / 255, green: 136 / 255, blue: 254 / 255).opacity(1 - Double(i) * 0.13))
        }
        .chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 14).clipShape(Capsule()).padding(.top, 6)
      }
      .padding(.vertical, 6)
      ForEach(Array(per.enumerated()), id: \.offset) { i, p in
        HStack {
          Circle().fill(Color(red: 12 / 255, green: 136 / 255, blue: 254 / 255).opacity(1 - Double(i) * 0.13)).frame(width: 9, height: 9)
          Text(p.categorie.naam)
          Spacer()
          VStack(alignment: .trailing, spacing: 1) {
            Text(euro(p.centen)).monospacedDigit()
            // Naast het gemiddelde van de maanden ervoor, alleen als het verschil ertoe doet (≥ € 10 en ≥ 15%).
            if let g = vgl[p.categorie], g > 0, abs(p.centen - g) >= 1000, Double(abs(p.centen - g)) / Double(g) >= 0.15 {
              Text((p.centen > g ? "+" : "−") + euro(abs(p.centen - g)) + L(" t.o.v. gemiddeld", " vs average", " ggü. Schnitt"))
                .font(.caption).foregroundStyle(p.centen > g ? Color.orange : Color.secondary).monospacedDigit()
            }
          }
        }
      }
    } header: { Text(L("Deze maand", "This month", "Dieser Monat")) }
  }

  @ViewBuilder private var totSalaris: some View {
    if let t = Geld.totSalaris(opslag.boekingen, saldo: opslag.saldo?.centen, vandaag: vandaag) {
      Section {
        if let over = t.over {
          VStack(alignment: .leading, spacing: 2) {
            Text(euro(over)).font(.system(size: 28, weight: .semibold)).monospacedDigit().foregroundStyle(over < 0 ? Color.red : Color.primary)
            Text(L("over op \(dagNaam(t.salarisDatum)), als je verder niets uitgeeft", "left on \(dagNaam(t.salarisDatum)) if you spend nothing else", "übrig am \(dagNaam(t.salarisDatum)), wenn du sonst nichts ausgibst"))
              .font(.subheadline).foregroundStyle(.secondary)
          }.padding(.vertical, 4)
        }
        if t.nogAf.isEmpty {
          Text(L("Tot je salaris gaat er niets vast af.", "No fixed costs before payday.", "Bis zum Gehalt geht nichts Festes ab.")).foregroundStyle(.secondary)
        }
        ForEach(t.nogAf, id: \.naam) { v in
          HStack { Text(v.naam).lineLimit(1); Spacer(); Text(dagNaam(v.volgende)).foregroundStyle(.secondary); Text(euro(-v.centen)).monospacedDigit() }
        }
      } header: { Text(L("Tot je salaris (\(dagNaam(t.salarisDatum)))", "Until payday (\(dagNaam(t.salarisDatum)))", "Bis zum Gehalt (\(dagNaam(t.salarisDatum)))")) }
      footer: {
        Text(opslag.saldo.map { L("Saldo \(euro($0.centen)) op \(dagNaam($0.datum)), uit je laatste afschrift.", "Balance \(euro($0.centen)) on \(dagNaam($0.datum)), from your latest statement.", "Kontostand \(euro($0.centen)) am \(dagNaam($0.datum)), aus deinem letzten Auszug.") }
             ?? L("Zonder saldo in het afschrift weet Melo niet wat er overblijft.", "Without a balance in the statement Melo can't tell what's left.", "Ohne Kontostand im Auszug weiß Melo nicht, was übrig bleibt."))
      }
    }
  }

  @ViewBuilder private var vasteLasten: some View {
    let v = Geld.vast(opslag.boekingen).filter { $0.centen < 0 }
    if !v.isEmpty {
      Section {
        ForEach(v, id: \.naam) { x in
          HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
              Text(x.naam).lineLimit(1)
              Text(L("volgende: \(dagNaam(x.volgende))", "next: \(dagNaam(x.volgende))", "nächste: \(dagNaam(x.volgende))")).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
              Text(euro(-x.centen)).monospacedDigit()
              if x.duurder { Text(L("was \(euro(-x.vorige))", "was \(euro(-x.vorige))", "war \(euro(-x.vorige))")).font(.caption).foregroundStyle(.orange).monospacedDigit() }
            }
          }
          .contextMenu { ForEach(Geld.Categorie.allCases, id: \.self) { c in Button(c.naam) { opslag.kies(c, voor: x.naam) } } }
        }
      } header: { Text(L("Vaste lasten en abonnementen", "Fixed costs and subscriptions", "Fixkosten und Abos")) }
      footer: { Text(L("Samen \(euro(v.reduce(0) { $0 - $1.centen })) per maand. Klik met rechts op een regel om de categorie te kiezen.", "\(euro(v.reduce(0) { $0 - $1.centen })) a month in total. Right-click a row to pick its category.", "Zusammen \(euro(v.reduce(0) { $0 - $1.centen })) im Monat. Klicke mit rechts auf eine Zeile, um die Kategorie zu wählen.")) }
    }
  }

  @ViewBuilder private var dubbel: some View {
    let d = Geld.dubbel(opslag.boekingen)
    if !d.isEmpty {
      Section {
        ForEach(Array(d.enumerated()), id: \.offset) { _, x in
          VStack(alignment: .leading, spacing: 2) {
            Text(L("\(x.naam): twee keer \(euro(x.centen))", "\(x.naam): twice \(euro(x.centen))", "\(x.naam): zweimal \(euro(x.centen))"))
            Text(Set(x.datums).count == 1 ? L("allebei op ", "both on ", "beide am ") + dagNaam(x.datums[0]) : x.datums.map(dagNaam).joined(separator: L(" en ", " and ", " und ")))
              .font(.caption).foregroundStyle(.secondary)
          }
        }
      } header: { Text(L("Misschien dubbel betaald", "Maybe paid twice", "Vielleicht doppelt bezahlt")) }
    }
  }
}

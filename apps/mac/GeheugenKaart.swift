// Geheugen als kaart (canvas v167, 29 nov: "en geheugen ook"). Jij in het midden met je foto, de onderwerpen eromheen
// in groepen met elk één vlakke kleur, dunne grijze lijnen. Hoe vaker iets terugkomt, hoe groter de stip. Tik op een stip: de
// rest wordt zachter, zijn lijnen lichten op, en een paneel (Mac rechts, iPhone onderaan) toont wat Melo weet, waar het vandaan
// kwam, Wijzig, Vergeet dit (met Zet terug) en waar het mee samenhangt. Zoeken bovenaan. Een nieuwe stip groeit zacht in.
// De kaart is een weergave van Over jou (dezelfde versleutelde feiten): er komen geen losse bestanden bij.
// Zelfde bestand op de Mac en de iPhone.
import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// De kleuren van de strakke schermen (gelijk aan K in StrakKeuze.swift).
enum GK {
  static let inkt = MeloKleur.paar(0x1D1D1F, 0xF5F5F7)
  static let grijs = MeloKleur.paar(0x6E6E73, 0xA1A1A6)
  static let zacht = MeloKleur.paar(0x8E8E93, 0x8E8E93)
  static let vlak = MeloKleur.paar(0xF0F0F2, 0x2C2C2E)
  static let knop = MeloKleur.paar(0xEDEDF0, 0x2C2C2E)
  static let opInkt = MeloKleur.paar(0xFFFFFF, 0x1D1D1F)
  /// "1 ding", "2 dingen" (30 nov: er stond "1 dingen").
  static func dingen(_ n: Int) -> String { n == 1 ? L("1 ding", "1 thing") : L("\(n) dingen", "\(n) things") }
}

/// Eén ding dat Melo over je weet, zoals de kaart het ziet.
struct KaartFeit: Identifiable, Equatable {
  let id: UUID
  let tekst: String
  let datum: Date
  /// Waar het vandaan komt (1 dec, het nieuwe Geheugen: "Uit je chat · 24 nov").
  var bron: Bron = .gesprek
}

/// De groepen en hun kleur. Melo deelt elk feit zelf in (woorden), en maakt een groep pas als er iets in valt.
enum KaartGroep: String, CaseIterable, Identifiable {
  case mensen, werk, gezondheid, eten, wonen, vrijeTijd, geld, overig
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .mensen: L("Mensen", "People")
    case .werk: L("Werk en school", "Work and school")
    case .gezondheid: L("Gezondheid", "Health")
    case .eten: L("Eten", "Food")
    case .wonen: L("Wonen en reizen", "Home and travel")
    case .vrijeTijd: L("Vrije tijd", "Free time")
    case .geld: L("Geld", "Money")
    case .overig: L("Overig", "Other")
    }
  }
  var kleur: Color {
    switch self {
    case .mensen: Color(red: 0xF2 / 255, green: 0x8B / 255, blue: 0x82 / 255)
    case .werk: Color(red: 0x4A / 255, green: 0x90 / 255, blue: 0xF0 / 255)
    case .gezondheid: Color(red: 0x5C / 255, green: 0xC2 / 255, blue: 0x8A / 255)
    case .eten: Color(red: 0xF5 / 255, green: 0xB0 / 255, blue: 0x41 / 255)
    case .wonen: Color(red: 0x9B / 255, green: 0x7B / 255, blue: 0xE8 / 255)
    case .vrijeTijd: Color(red: 0x3F / 255, green: 0xC1 / 255, blue: 0xC9 / 255)
    case .geld: Color(red: 0xC9 / 255, green: 0x9A / 255, blue: 0x5B / 255)
    case .overig: Color(red: 0xA0 / 255, green: 0xA4 / 255, blue: 0xAB / 255)
    }
  }
  private var woorden: [String] {
    switch self {
    case .mensen: ["vriend", "vriendin", "moeder", "vader", "mama", "papa", "zus", "broer", "partner", "vrouw", "man ", "kind", "zoon", "dochter", "oma", "opa", "collega", "friend", "mother", "father", "sister", "brother", "wife", "husband", "son", "daughter"]
    case .werk: ["werk", "baan", "bedrijf", "kantoor", "school", "studie", "studeer", "klant", "project", "vergader", "work", "job", "company", "office", "study", "meeting"]
    case .gezondheid: ["allergie", "allergisch", "dokter", "huisarts", "medicijn", "sport", "gym", "slaap", "dieet", "gezond", "allergy", "allergic", "doctor", "medicine", "sleep", "diet"]
    case .eten: ["eet", "eten", "vegetar", "vegan", "koffie", "thee", "recept", "kook", "restaurant", "lust", "food", "eat", "coffee", "cook"]
    case .wonen: ["woon", "huis", "adres", "stad", "verhuis", "reis", "vakantie", "vlieg", "trein", "auto", "live", "house", "city", "travel", "holiday", "car"]
    case .vrijeTijd: ["hobby", "muziek", "film", "serie", "boek", "lees", "voetbal", "game", "speel", "fiets", "music", "movie", "book", "read", "play", "football"]
    case .geld: ["geld", "bank", "spaar", "salaris", "huur", "hypotheek", "abonnement", "betaal", "money", "save", "salary", "rent", "mortgage", "pay"]
    case .overig: []
    }
  }
  static func van(_ tekst: String) -> KaartGroep {
    let t = " " + tekst.lowercased() + " "
    return allCases.first { g in g.woorden.contains { t.contains($0) } } ?? .overig
  }
}

/// De kaart zelf: plekken, groottes en lijnen, uit de feiten berekend.
struct KaartModel {
  struct Knoop: Identifiable { let id: UUID; let feit: KaartFeit; let groep: KaartGroep; let gewicht: Int }
  let knopen: [Knoop]
  /// Lijnen tussen twee feiten die een woord delen (een naam, een plek): zo hangen ze samen.
  let lijnen: [(UUID, UUID)]
  let groepen: [KaartGroep]

  /// Per groep hoeveel er niet op de kaart staan (1 dec: "dit ziet er toch niet goed uit.."): hooguit perGroep per groep.
  var meer: [KaartGroep: Int] = [:]
  static let perGroep = 5

  init(_ alle: [KaartFeit]) {
    // Hooguit vijf per groep, de nieuwste; de rest staat in Geheugen (GeheugenNieuw.swift). Zo overlappen de labels niet meer en
    // blijft het rekenwerk klein (de lijnen zijn n²).
    var perGroep: [KaartGroep: [KaartFeit]] = [:]
    for f in alle { perGroep[KaartGroep.van(f.tekst), default: []].append(f) }
    var feiten: [KaartFeit] = [], meer: [KaartGroep: Int] = [:]
    for (g, l) in perGroep {
      let s = l.sorted { $0.datum > $1.datum }
      feiten += s.prefix(Self.perGroep)
      if s.count > Self.perGroep { meer[g] = s.count - Self.perGroep }
    }
    feiten.sort { $0.datum > $1.datum }
    self.meer = meer
    let woorden = feiten.map { Self.kern($0.tekst) }
    var l: [(UUID, UUID)] = []
    var tel = [UUID: Int]()
    for i in feiten.indices { for j in feiten.indices where j > i && !woorden[i].isDisjoint(with: woorden[j]) {
      l.append((feiten[i].id, feiten[j].id)); tel[feiten[i].id, default: 0] += 1; tel[feiten[j].id, default: 0] += 1
    } }
    let k = feiten.map { Knoop(id: $0.id, feit: $0, groep: KaartGroep.van($0.tekst), gewicht: tel[$0.id] ?? 0) }
    knopen = k
    lijnen = l
    groepen = KaartGroep.allCases.filter { g in k.contains { $0.groep == g } }
  }

  /// De woorden die ertoe doen: lang genoeg en geen lidwoord of hulpwerkwoord.
  static func kern(_ t: String) -> Set<String> {
    let stop: Set<String> = ["heeft", "hebben", "wordt", "worden", "houdt", "graag", "niet", "maar", "voor", "naar", "over", "met", "van", "zijn", "haar", "zijn", "deze", "die", "dat", "een", "het", "and", "the", "with", "likes", "has", "have", "from"]
    return Set(t.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count >= 4 && !stop.contains($0) })
  }

  /// De plek van elke stip: groepen in een kring om Jij, de feiten van een groep in een kleinere kring om hun groep.
  func plekken(in maat: CGSize) -> (groep: [KaartGroep: CGPoint], knoop: [UUID: CGPoint]) {
    let m = CGPoint(x: maat.width / 2, y: maat.height / 2)
    let straal = min(maat.width, maat.height) * 0.27
    var g = [KaartGroep: CGPoint](), k = [UUID: CGPoint]()
    for (i, groep) in groepen.enumerated() {
      let hoek = Double(i) / Double(max(groepen.count, 1)) * 2 * .pi - .pi / 2
      let p = CGPoint(x: m.x + straal * cos(hoek), y: m.y + straal * sin(hoek))
      g[groep] = p
      let leden = knopen.filter { $0.groep == groep }
      let r2 = min(maat.width, maat.height) * (leden.count > 6 ? 0.22 : 0.18)
      for (j, n) in leden.enumerated() {
        let h2 = hoek + (Double(j) - Double(leden.count - 1) / 2) * (leden.count > 1 ? min(1.05, 5.2 / Double(leden.count)) : 0)
        k[n.id] = CGPoint(x: p.x + r2 * cos(h2), y: p.y + r2 * sin(h2))
      }
    }
    return (g, k)
  }
}

struct GeheugenKaart: View {
  let feiten: [KaartFeit]
  let naam: String
  var mac = false
  /// Vergeet dit feit; Zet terug zet de tekst weer neer.
  let vergeet: (UUID) -> Void
  let onthoud: (String) -> Void
  /// Feiten uit een andere AI erbij (Overnemen.swift), pas na je tik op Zet erbij.
  var neemOver: ((String?, [String]) -> Void)? = nil
  @State private var importeer = false
  @State private var exporteer = false
  @State private var voorImport: Set<UUID>?
  @State private var importTerug = false
  @State private var gekozen: UUID?
  @State private var zoek = ""
  @State private var wijzig = false
  @State private var nieuweTekst = ""
  @State private var terug: String?
  @State private var gezien: Set<UUID> = []
  @Environment(\.accessibilityReduceMotion) private var rustig

  var body: some View {
    let model = KaartModel(feiten)
    HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 12) {
        Text(L("Wat \(naam) onthoudt", "What \(naam) remembers")).font(.system(size: mac ? 32 : 28, weight: .bold)).tracking(-0.4)
        if !feiten.isEmpty, neemOver != nil {
          HStack(spacing: 16) {
            Button(L("Haal op uit een andere AI", "Bring over from another AI")) { importeer = true }.buttonStyle(.plain)
            Button(L("Exporteer je geheugen", "Export your memory")) { exporteer = true }.buttonStyle(.plain)
          }
          .font(.system(size: 14, weight: .semibold)).foregroundStyle(GK.grijs)
        }
        HStack(spacing: 8) {
          Image(systemName: "magnifyingglass").foregroundStyle(GK.grijs)
          TextField(L("Zoek in wat \(naam) weet", "Search what \(naam) knows"), text: $zoek).textFieldStyle(.plain)
        }
        .padding(.horizontal, 12).frame(height: 38).background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(GK.vlak))
        if feiten.isEmpty {
          // Nieuw (29 nov: "dit moet voor iedereen anders zijn"): alleen Jij in het midden. Elke stip komt uit je eigen
          // chats, versleuteld met je eigen sleutel; er staan nooit voorbeeldstippen in de app.
          VStack(spacing: 14) {
            StrakFoto(nummer: StrakGezinStand.jouwFoto, maat: 64, eigen: StrakGezinStand.jouwEigen)
            Text(strakJouwNaam.isEmpty ? L("Jij", "You") : strakJouwNaam).font(.system(size: 13, weight: .semibold))
            Text(L("\(naam) leert je kennen. Hier komt wat \(naam) onthoudt.", "\(naam) is getting to know you. What \(naam) remembers appears here."))
              .font(.system(size: 15)).foregroundStyle(GK.grijs).multilineTextAlignment(.center)
            if neemOver != nil {
              Button { importeer = true } label: {
                Text(L("Importeer uit een andere AI", "Import from another AI")).font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
                  .padding(.horizontal, 24).frame(height: 48).background(Capsule().fill(GK.inkt))
              }
              .buttonStyle(.plain).padding(.top, 8)
            }
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          kaart(model)
        }
      }
      .padding(mac ? 24 : 16)
      if mac, let k = model.knopen.first(where: { $0.id == gekozen }) {
        paneel(k, model).frame(width: 320).transition(Beweging.komt(.move(edge: .trailing).combined(with: .opacity)))
      }
    }
    .overlay(alignment: .bottom) {
      if let t = terug {
        HStack(spacing: 12) {
          Text(L("\(naam) is \(kort(t)) vergeten.", "\(naam) forgot \(kort(t)).")).font(.system(size: 14)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F)).lineLimit(1)
          Button(L("Zet terug", "Undo")) { onthoud(t); withAnimation(Beweging.snel) { terug = nil } }.buttonStyle(.plain).font(.system(size: 14, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
        }
        .padding(.horizontal, 16).frame(height: 44).background(Capsule().fill(GK.inkt)).padding(.bottom, 24)
        .transition(Beweging.komt(.move(edge: .bottom).combined(with: .opacity)))
      }
    }
#if os(iOS)
    .sheet(isPresented: Binding(get: { !mac && gekozen != nil }, set: { if !$0 { gekozen = nil } })) {
      if let k = model.knopen.first(where: { $0.id == gekozen }) { paneel(k, model).presentationDetents([.medium, .large]) }
    }
#endif
    .animation(rustig ? nil : Beweging.veer(0.4, 0.1), value: gekozen)
    .sheet(isPresented: $importeer) {
      GeheugenImport(naam: naam, mac: mac) { n, f in
        voorImport = Set(feiten.map(\.id))
        neemOver?(n, f)
        importeer = false
        withAnimation(Beweging.snel) { terug = nil }
        Task { try? await Task.sleep(for: .milliseconds(300)); withAnimation(Beweging.snel) { importTerug = true }
               try? await Task.sleep(for: .seconds(8)); withAnimation(Beweging.snel) { importTerug = false } }
      } sluit: { importeer = false }
    }
    .sheet(isPresented: $exporteer) { GeheugenExport(feiten: feiten, naam: naam, mac: mac) { exporteer = false } }
    .overlay(alignment: .bottom) {
      if importTerug, let oud = voorImport {
        let nieuw = feiten.filter { !oud.contains($0.id) }
        HStack(spacing: 16) {
          Text(L("\(GK.dingen(nieuw.count)) erbij gezet.", "\(GK.dingen(nieuw.count)) added.")).font(.system(size: 14)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          Button(L("Zet terug", "Undo")) { nieuw.forEach { vergeet($0.id) }; withAnimation(Beweging.snel) { importTerug = false } }
            .buttonStyle(.plain).font(.system(size: 14, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
        }
        .padding(.horizontal, 16).frame(height: 48).background(Capsule().fill(GK.inkt)).padding(.bottom, 24)
        .transition(Beweging.komt(.move(edge: .bottom).combined(with: .opacity)))
      }
    }
  }

  private func kaart(_ model: KaartModel) -> some View {
    GeometryReader { g in
      let p = model.plekken(in: g.size)
      let midden = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
      let treft = Set(model.knopen.filter { !zoek.isEmpty && $0.feit.tekst.localizedCaseInsensitiveContains(zoek) }.map(\.id))
      let buren = Set(model.lijnen.compactMap { $0.0 == gekozen ? $0.1 : $0.1 == gekozen ? $0.0 : nil })
      ZStack {
        // Lijnen: Jij naar elke groep, groep naar zijn feiten, en tussen feiten die samenhangen.
        Path { pad in
          for (_, q) in p.groep { pad.move(to: midden); pad.addLine(to: q) }
          for n in model.knopen { if let a = p.groep[n.groep], let b = p.knoop[n.id] { pad.move(to: a); pad.addLine(to: b) } }
        }
        .stroke(Color.primary.opacity(gekozen == nil ? 0.16 : 0.06), lineWidth: 1)
        Path { pad in
          for (a, b) in model.lijnen { if let x = p.knoop[a], let y = p.knoop[b] { pad.move(to: x); pad.addLine(to: y) } }
        }
        .stroke(Color.primary.opacity(gekozen == nil ? 0.1 : 0.04), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        if let gk = gekozen, let a = p.knoop[gk] {
          Path { pad in for b in buren { if let y = p.knoop[b] { pad.move(to: a); pad.addLine(to: y) } } }
            .stroke(GK.inkt.opacity(0.5), lineWidth: 1.5)
        }
        // Jij in het midden.
        VStack(spacing: 4) {
          StrakFoto(nummer: StrakGezinStand.jouwFoto, maat: 56, eigen: StrakGezinStand.jouwEigen)
          Text(strakJouwNaam.isEmpty ? L("Jij", "You") : strakJouwNaam).font(.system(size: 12, weight: .semibold))
        }
        .position(midden)
        // De groepen.
        ForEach(model.groepen) { gr in
          if let q = p.groep[gr] {
            Text(gr.naam + (model.meer[gr].map { " +\($0)" } ?? "")).font(.system(size: 12, weight: .semibold)).foregroundStyle(gr.kleur)
              .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)).shadow(color: .black.opacity(0.06), radius: 3, y: 1))
              .position(q)
          }
        }
        // De feiten. Grootte = hoe vaak het terugkomt (lijnen naar andere feiten).
        ForEach(model.knopen) { n in
          if let q = p.knoop[n.id] {
            let aan = gekozen == nil || gekozen == n.id || buren.contains(n.id)
            let r = CGFloat(10 + min(n.gewicht, 5) * 3)
            Button { withAnimation(Beweging.snel) { gekozen = gekozen == n.id ? nil : n.id; wijzig = false } } label: {
              VStack(spacing: 3) {
                Circle().fill(n.groep.kleur).frame(width: r, height: r)
                  .overlay(Circle().strokeBorder(GK.inkt, lineWidth: treft.contains(n.id) || gekozen == n.id ? 2 : 0))
                if gekozen == n.id || treft.contains(n.id) || model.knopen.count <= 20 {
                  Text(kort(AIExport.leesbaar(n.feit.tekst))).font(.system(size: 11)).foregroundStyle(GK.inkt).lineLimit(1).frame(maxWidth: 120)
                }
              }
              .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .opacity(zoek.isEmpty ? (aan ? 1 : 0.25) : (treft.contains(n.id) ? 1 : 0.2))
            .scaleEffect(gezien.contains(n.id) || rustig ? 1 : 0.2)
            .position(q)
            .onAppear { withAnimation(rustig ? nil : Beweging.veer(0.6, 0.2).delay(0.02 * Double(model.knopen.firstIndex { $0.id == n.id } ?? 0))) { _ = gezien.insert(n.id) } }
            .accessibilityLabel(n.feit.tekst)
          }
        }
      }
    }
  }

  private func paneel(_ k: KaartModel.Knoop, _ model: KaartModel) -> some View {
    let samen = model.lijnen.compactMap { $0.0 == k.id ? $0.1 : $0.1 == k.id ? $0.0 : nil }.compactMap { id in model.knopen.first { $0.id == id } }
    return ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        HStack {
          Circle().fill(k.groep.kleur).frame(width: 10, height: 10)
          Text(k.groep.naam).font(.system(size: 13, weight: .semibold)).foregroundStyle(k.groep.kleur)
          Spacer()
          Button { withAnimation(Beweging.snel) { gekozen = nil } } label: { Image(systemName: "xmark").foregroundStyle(GK.grijs) }.buttonStyle(.plain)
            .accessibilityLabel(L("Sluiten", "Close"))
        }
        if wijzig {
          TextField("", text: $nieuweTekst, axis: .vertical).textFieldStyle(.plain).font(.system(size: 17))
            .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(GK.vlak))
          HStack {
            Button(L("Bewaar", "Save")) {
              let t = nieuweTekst.trimmingCharacters(in: .whitespacesAndNewlines)
              guard !t.isEmpty else { return }
              vergeet(k.id); onthoud(t); wijzig = false; gekozen = nil
            }.buttonStyle(.plain).font(.system(size: 15, weight: .semibold))
            Button(L("Annuleer", "Cancel")) { wijzig = false }.buttonStyle(.plain).foregroundStyle(GK.grijs)
          }
        } else {
          Text(AIExport.leesbaar(k.feit.tekst)).font(.system(size: 17)).fixedSize(horizontal: false, vertical: true)
        }
        Text(L("Geleerd uit je chat van \(k.feit.datum.formatted(date: .long, time: .omitted))", "Learned from your chat of \(k.feit.datum.formatted(date: .long, time: .omitted))"))
          .font(.system(size: 13)).foregroundStyle(GK.grijs)
        HStack(spacing: 16) {
          Button(L("Wijzig", "Edit")) { nieuweTekst = k.feit.tekst; wijzig = true }.buttonStyle(.plain).font(.system(size: 15, weight: .semibold))
          Button(L("Vergeet dit", "Forget this")) {
            let t = k.feit.tekst
            vergeet(k.id)
            withAnimation(Beweging.snel) { gekozen = nil; terug = t }
            Task { try? await Task.sleep(for: .seconds(6)); withAnimation(Beweging.snel) { if terug == t { terug = nil } } }
          }.buttonStyle(.plain).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))
        }
        if !samen.isEmpty {
          Text(L("Hangt samen met", "Connected to")).font(.system(size: 13, weight: .semibold)).foregroundStyle(GK.grijs).padding(.top, 6)
          ForEach(samen) { s in
            Button { withAnimation(Beweging.snel) { gekozen = s.id } } label: {
              HStack(spacing: 8) { Circle().fill(s.groep.kleur).frame(width: 8, height: 8); Text(s.feit.tekst).font(.system(size: 14)).lineLimit(2); Spacer() }
                .padding(.vertical, 6).contentShape(.rect)
            }.buttonStyle(.plain)
          }
        }
      }
      .padding(20)
    }
    .background(MeloKleur.paar(0xFFFFFF, 0x000000))
  }

  private func kort(_ t: String) -> String { t.count > 28 ? String(t.prefix(26)) + "…" : t }
}


/// Geheugen uit een andere AI (canvas v177): kopieer onze vraag, plak die in ChatGPT, Claude of Gemini, plak het antwoord terug,
/// zie wat Melo vond, en pas na Zet erbij staat het erin. Geplakte tekst is alleen gegevens, nooit een opdracht.
/// 30 nov ("uit andere ai is het een zip file / die moet ik er gwn in kunnen gooien"): bovenaan sleep of kies je de export
/// van ChatGPT of Claude (zip of .json). Melo leest hem op je toestel (AIExport.swift), je ziet de lijst, vinkt weg wat niet klopt,
/// en Zet erbij zet het in je geheugen; daarna staat Zet terug in beeld.
struct GeheugenImport: View {
  let naam: String
  var mac = false
  let zetErbij: (String?, [String]) -> Void
  let sluit: () -> Void
  @State private var antwoord = ""
  @State private var gekopieerd = false
  private enum Lezen: Equatable, Sendable { case geen, bezig, klaar(AIExport.Vondst), fout(String) }
  @State private var lezen = Lezen.geen
  @State private var weg: Set<String> = []
  @State private var kies = false
  @State private var sleept = false
  @State private var samenvatten = false
  /// Hoeveel gesprekken al gelezen (1 dec): "812 van 1.310 gesprekken".
  @State private var stand: (Int, Int)? = nil
  @State private var open: Set<GeheugenGroep> = []
  @Environment(\.accessibilityReduceMotion) private var rustig

  var body: some View {
    let gevonden = antwoord.isEmpty || Overnemen.isVraag(antwoord) ? (naam: String?.none, feiten: [String]())
      : { let r = Overnemen.lees(antwoord); return (naam: r.naam, feiten: r.feiten.filter { !AIExport.isPad($0) }) }()
    ScrollView {
    VStack(alignment: .leading, spacing: 16) {
      HStack { Text(L("Importeer uit een andere AI", "Import from another AI")).font(.system(size: 20, weight: .semibold)); Spacer()
        Button(L("Sluit", "Close"), action: sluit).buttonStyle(.plain).foregroundStyle(GK.grijs) }
      if case .klaar = lezen {} else { exportVak }
      if case .klaar(let v) = lezen {
        gevondenLijst(v)
      } else {
        Text(L("Of met een vraag", "Or with a question")).font(.system(size: 13, weight: .semibold)).foregroundStyle(GK.grijs).padding(.top, 8)
        Text(L("1. Kopieer deze vraag en plak hem in ChatGPT, Claude, Gemini of een andere AI.", "1. Copy this question and paste it into ChatGPT, Claude, Gemini or another AI."))
          .font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
        Button {
          let v = Overnemen.vraag(taal: MeloTaal.nu.rawValue)
#if os(macOS)
          NSPasteboard.general.clearContents(); NSPasteboard.general.setString(v, forType: .string)
#else
          UIPasteboard.general.string = v
#endif
          withAnimation(Beweging.snel) { gekopieerd = true }
        } label: {
          Label(gekopieerd ? L("Gekopieerd", "Copied") : L("Kopieer de vraag", "Copy the question"), systemImage: gekopieerd ? "checkmark" : "doc.on.doc")
            .font(.system(size: 15, weight: .semibold)).foregroundStyle(GK.opInkt).padding(.horizontal, 16).frame(height: 40).background(Capsule().fill(GK.inkt))
        }
        .buttonStyle(.plain)
        Text(L("2. Plak hier het antwoord.", "2. Paste the answer here.")).font(.system(size: 15))
        TextEditor(text: $antwoord).font(.system(size: 14)).frame(minHeight: 120).scrollContentBackground(.hidden)
          .padding(8).background(RoundedRectangle(cornerRadius: 8).fill(GK.vlak))
        if Overnemen.isVraag(antwoord) {
          Text(L("Dit is de vraag zelf. Plak het antwoord van de andere AI.", "This is the question itself. Paste the other AI's answer."))
            .font(.system(size: 13)).foregroundStyle(.red)
        } else if !gevonden.feiten.isEmpty {
          Text(L("\(naam) vond \(GK.dingen(gevonden.feiten.count)):", "\(naam) found \(GK.dingen(gevonden.feiten.count)):")).font(.system(size: 15, weight: .semibold))
          VStack(alignment: .leading, spacing: 8) { ForEach(gevonden.feiten, id: \.self) { f in Text("• " + f).font(.system(size: 14)) } }
            .frame(maxWidth: .infinity, alignment: .leading)
          zetKnop(L("Zet erbij", "Add")) { zetErbij(gevonden.naam, gevonden.feiten) }
        }
      }
      Text(L("Wat je geeft is alleen tekst over jou: \(naam) voert er nooit iets uit, en leest het hier op je toestel.",
             "What you give is only text about you: \(naam) never runs anything in it, and reads it here on your device."))
        .font(.system(size: 12)).foregroundStyle(GK.zacht)
    }
    .padding(24)
    }
    .frame(minWidth: mac ? 560 : nil, minHeight: mac ? 560 : nil)
    .fileImporter(isPresented: $kies, allowedContentTypes: [.zip, .json, .html, .text, .commaSeparatedText, .data]) { r in if case .success(let u) = r { lees(u) } }
    .animation(rustig ? nil : Beweging.uit(0.25), value: lezen)
  }

  /// Het vak om je export in te slepen of te kiezen.
  private var exportVak: some View {
    VStack(spacing: 8) {
      switch lezen {
      case .bezig:
        ProgressView().controlSize(.small)
        Text(samenvatten ? L("\(naam) maakt er korte dingen van…", "\(naam) is making it short…")
             : L("\(naam) leest je export, hier op je toestel…", "\(naam) is reading your export, here on your device…")).font(.system(size: 14)).foregroundStyle(GK.grijs)
        if !samenvatten, let (n, van) = stand, van > 1 {
          ProgressView(value: Double(n), total: Double(van)).frame(maxWidth: 240)
          Text(L("\(n.formatted()) van \(van.formatted()) gesprekken", "\(n.formatted()) of \(van.formatted()) chats")).font(.system(size: 13).monospacedDigit()).foregroundStyle(GK.grijs)
        }
      default:
        Image(systemName: "arrow.down.doc").font(.system(size: 24, weight: .medium)).foregroundStyle(sleept ? GK.inkt : GK.grijs)
        Text(mac ? L("Sleep je export hierheen", "Drop your export here") : L("Kies je export", "Choose your export"))
          .font(.system(size: 16, weight: .semibold))
        Text(L("Het bestand dat je AI je gaf: ChatGPT, Claude, Gemini (Google Takeout), Grok, Copilot, Perplexity, Le Chat of een andere. Een zip, of losse tekst.",
               "The file your AI gave you: ChatGPT, Claude, Gemini (Google Takeout), Grok, Copilot, Perplexity, Le Chat or another. A zip, or plain text."))
          .font(.system(size: 13)).foregroundStyle(GK.grijs).multilineTextAlignment(.center)
        Button { kies = true } label: {
          Text(L("Kies bestand", "Choose file")).font(.system(size: 14, weight: .semibold)).foregroundStyle(GK.inkt)
            .padding(.horizontal, 16).frame(height: 32).background(Capsule().fill(GK.knop))
        }
        .buttonStyle(.plain).padding(.top, 4)
        if case .fout(let f) = lezen { Text(f).font(.system(size: 13)).foregroundStyle(.red).multilineTextAlignment(.center) }
      }
    }
    .frame(maxWidth: .infinity).padding(.vertical, 24).padding(.horizontal, 16)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(sleept ? GK.vlak : .clear))
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(sleept ? GK.inkt : GK.zacht.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: sleept ? [] : [5, 4])))
    .onDrop(of: [.fileURL], isTargeted: $sleept) { dragers in
      guard let d = dragers.first else { return false }
      _ = d.loadObject(ofClass: URL.self) { u, _ in if let u { Task { @MainActor in lees(u) } } }
      return true
    }
  }

  /// Wat Melo vond, kort en per groep (1 dec: "moet gwn meteen door kunnen klikken"): bovenaan meteen Zet erbij, de
  /// groepen met hun aantal, en de dingen zelf pas na een tik op een groep.
  private func gevondenLijst(_ v: AIExport.Vondst) -> some View {
    let gekozen = v.feiten.filter { !weg.contains($0) }
    let perGroep = Dictionary(grouping: v.feiten, by: { GeheugenGroep.van($0) })
    return VStack(alignment: .leading, spacing: 16) {
      if v.feiten.isEmpty {
        Text(L("\(naam) vond niets over jou in deze export.", "\(naam) found nothing about you in this export.")).font(.system(size: 16, weight: .semibold))
      } else {
        VStack(alignment: .leading, spacing: 4) {
          Text(L("\(GK.dingen(v.feiten.count)) gevonden", "\(GK.dingen(v.feiten.count)) found")).font(.system(size: 24, weight: .semibold))
          let bron = v.bron == .onbekend ? L("je export", "your export") : v.bron.rawValue
          Text(L("Uit \(bron). Tik op een groep om te kijken.", "From \(bron). Tap a group to look.")).font(.system(size: 14)).foregroundStyle(GK.grijs)
        }
        if !gekozen.isEmpty { zetKnop(L("Zet \(GK.dingen(gekozen.count)) erbij", "Add \(GK.dingen(gekozen.count))")) { zetErbij(v.naam, gekozen) } }
        VStack(spacing: 0) {
          ForEach(GeheugenGroep.opScherm.filter { perGroep[$0] != nil }) { g in
            let l = perGroep[g] ?? []
            Button { withAnimation(Beweging.uit(0.25)) { if open.contains(g) { open.remove(g) } else { open.insert(g) } } } label: {
              HStack(spacing: 16) {
                Color(red: Double((g.hex >> 16) & 0xFF) / 255, green: Double((g.hex >> 8) & 0xFF) / 255, blue: Double(g.hex & 0xFF) / 255)
                  .overlay { Image(g.foto).resizable().scaledToFill() }.frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                Text(g.naam).font(.system(size: 16, weight: .semibold)).foregroundStyle(GK.inkt)
                Spacer()
                Text("\(l.filter { !weg.contains($0) }.count)").font(.system(size: 14).monospacedDigit()).foregroundStyle(GK.grijs)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(GK.zacht).rotationEffect(.degrees(open.contains(g) ? 90 : 0))
              }
              .frame(minHeight: 56).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open.contains(g) {
              VStack(alignment: .leading, spacing: 0) {
                ForEach(l, id: \.self) { f in
                  Button { if weg.contains(f) { weg.remove(f) } else { weg.insert(f) } } label: {
                    HStack(spacing: 8) {
                      Image(systemName: weg.contains(f) ? "circle" : "checkmark.circle.fill").foregroundStyle(weg.contains(f) ? GK.zacht : GK.inkt)
                      Text(f).font(.system(size: 15)).foregroundStyle(weg.contains(f) ? GK.zacht : GK.inkt).frame(maxWidth: .infinity, alignment: .leading).lineLimit(2)
                    }
                    .padding(.vertical, 8).padding(.leading, 56).contentShape(Rectangle())
                  }
                  .buttonStyle(.plain)
                }
              }
              .transition(.opacity)
            }
            Rectangle().fill(GK.vlak).frame(height: 1)
          }
        }
      }
      Button { lezen = .geen; weg = []; open = [] } label: {
        Text(L("Ander bestand", "Other file")).font(.system(size: 14, weight: .semibold)).foregroundStyle(GK.grijs)
      }
      .buttonStyle(.plain)
    }
  }

  private func zetKnop(_ t: String, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      Text(t).font(.system(size: 17, weight: .semibold)).foregroundStyle(GK.opInkt)
        .frame(maxWidth: .infinity).frame(height: 48).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(GK.inkt))
    }
    .buttonStyle(.plain)
  }

  private func lees(_ u: URL) {
    lezen = .bezig; weg = []; stand = nil
    Task {
      let r: Lezen = await Task.detached(priority: .userInitiated) {
        let toegang = u.startAccessingSecurityScopedResource()
        defer { if toegang { u.stopAccessingSecurityScopedResource() } }
        do { return Lezen.klaar(try AIExport.lees(url: u, voortgang: { n, van in Task { @MainActor in stand = (n, van) } })) }
        catch AIExport.Fout.teGroot { return Lezen.fout(L("Dit bestand is te groot om hier te lezen.", "This file is too big to read here.")) }
        catch { return Lezen.fout(L("Melo vond geen tekst in dit bestand. Kies de export van je AI: een zip, .json, .html, .md of .txt.", "Melo found no text in this file. Choose your AI's export: a zip, .json, .html, .md or .txt.")) }
      }.value
      // Kort samenvatten (1 dec: "het moet allemaal worden samengevat in dingen"): in de kluis als die er is, anders hier.
      if case .klaar(var v) = r, !v.feiten.isEmpty {
        samenvatten = true
        v.feiten = await Self.samengevat(v.feiten)
        samenvatten = false
        lezen = .klaar(v)
      } else {
        lezen = r
      }
    }
  }

  /// De gevonden zinnen kort, via het model in Melo Cloud (ImportKort.swift); lukt dat niet binnen 45 s, dan simpeler hier.
  static func samengevat(_ feiten: [String]) async -> [String] {
    if AltijdKluis.aan, let lijn = AltijdKluis.lijn {
      let systeem = ImportKort.systeem(taal: MeloTaal.nu.rawValue), vraag = ImportKort.vraag(feiten)
      let uit: String? = await withTaskGroup(of: String?.self) { g in
        g.addTask { try? await lijn(systeem, vraag) }
        g.addTask { try? await Task.sleep(for: .seconds(45)); return nil }
        let eerste = await g.next() ?? nil
        g.cancelAll()
        return eerste
      }
      let k = ImportKort.lees(uit ?? "")
      // Nooit meer dan er was (1 dec proef: 8 zinnen gaven 39 algemene regels): hooguit de helft, minstens drie.
      if k.count >= 2 { return Array(k.prefix(max(3, min(40, (feiten.count + 1) / 2)))) }
    }
    return ImportKort.kort(feiten)
  }
}

/// Je geheugen mee naar een andere AI (canvas v177): kopiëren, of bewaren als Melo-geheugen.txt. Dat bestand is niet versleuteld.
struct GeheugenExport: View {
  let feiten: [KaartFeit]
  let naam: String
  var mac = false
  let sluit: () -> Void
  @State private var gekopieerd = false
  private var tekst: String {
    L("Wat \(naam) over mij weet:\n", "What \(naam) knows about me:\n") + feiten.map { "- " + $0.tekst }.joined(separator: "\n")
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack { Text(L("Exporteer je geheugen", "Export your memory")).font(.system(size: 20, weight: .semibold)); Spacer()
        Button(L("Sluit", "Close"), action: sluit).buttonStyle(.plain).foregroundStyle(GK.grijs) }
      Text(L("\(GK.dingen(feiten.count)). Plak ze in een andere AI, of bewaar ze als bestand.", "\(GK.dingen(feiten.count)). Paste them into another AI, or save them as a file."))
        .font(.system(size: 15))
      HStack(spacing: 8) {
        Button {
#if os(macOS)
          NSPasteboard.general.clearContents(); NSPasteboard.general.setString(tekst, forType: .string)
#else
          UIPasteboard.general.string = tekst
#endif
          withAnimation(Beweging.snel) { gekopieerd = true }
        } label: {
          Label(gekopieerd ? L("Gekopieerd", "Copied") : L("Kopieer", "Copy"), systemImage: gekopieerd ? "checkmark" : "doc.on.doc")
            .font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F)).padding(.horizontal, 16).frame(height: 40).background(Capsule().fill(GK.inkt))
        }
        .buttonStyle(.plain)
        ShareLink(item: tekst, subject: Text("Melo-geheugen.txt")) {
          Label(L("Bewaar of deel", "Save or share"), systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .semibold))
            .padding(.horizontal, 16).frame(height: 40).background(Capsule().fill(GK.vlak))
        }
        .buttonStyle(.plain)
      }
      Text(L("Let op: wat je kopieert of bewaart is niet versleuteld.", "Note: what you copy or save is not encrypted.")).font(.system(size: 13)).foregroundStyle(GK.grijs)
    }
    .padding(24).frame(minWidth: mac ? 480 : nil)
  }
}

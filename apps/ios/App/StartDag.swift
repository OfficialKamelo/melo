// Startscherm (23 nov 2026, bord "Startscherm"): datum, groet, één kaart over je dag (één zin en hooguit drie regels), en onder het
// invoerveld waar alles blijft. Alle andere kaartjes van het startscherm (Gezondheid, weer, reizen, Melo stelt voor) staan in Je
// ochtend, één tik op de kaart (App/JeOchtend.swift). De regels hier zijn los te toetsen (toets-borden.sh): geen model, geen toegang.
import SwiftUI

/// Wat de kaart mag weten (gemaakt uit StartGegevens, App/StartWidgets.swift).
struct StartDag: Equatable {
  struct Afspraak: Equatable { var titel: String; var begin: Date; var heleDag = false }
  struct Brief: Equatable { var naam: String; var bedrag: String; var uiterlijk: Date }
  struct Reis: Equatable { var tekst: String; var tijd: Date; var vlucht = true }
  var nu = Date()
  /// Vanaf 18:00 gaat de kaart over morgen.
  var avond = false
  var agendaMag = false
  var afspraken: [Afspraak] = []
  var brief: Brief? = nil
  var reis: Reis? = nil
  var mails = 0
  var pakket: String? = nil
  var weer: (symbool: String, tekst: String)? = nil
  var slaap: String? = nil

  static func == (a: StartDag, b: StartDag) -> Bool {
    a.nu == b.nu && a.avond == b.avond && a.agendaMag == b.agendaMag && a.afspraken == b.afspraken && a.brief == b.brief && a.reis == b.reis
      && a.mails == b.mails && a.pakket == b.pakket && a.weer?.symbool == b.weer?.symbool && a.weer?.tekst == b.weer?.tekst && a.slaap == b.slaap
  }

  struct Regel: Equatable {
    enum Links: Equatable { case tijd(String), icoon(String) }
    var links: Links
    var tekst: String
    /// Oranje: iets met een termijn.
    var dringend = false
    var isWeer = false
  }

  /// "Je ochtend" (05:00-12:00), "Je middag", en vanaf 18:00 "Morgen".
  var titel: String {
    if avond { return L("Morgen", "Tomorrow", "Morgen") }
    let u = Calendar.current.component(.hour, from: nu)
    return u >= 12 ? L("Je middag", "Your afternoon", "Dein Nachmittag") : L("Je ochtend", "Your morning", "Dein Morgen")
  }

  /// Nog niets gezien: wat je kunt doen. De kaart blijft de weg naar je dag.
  var kaartZin: String { leeg ? L("Kies wat ik mag zien.", "Choose what I may see.", "Wähle, was ich sehen darf.") : zin }

  /// Eén zin: "Twee afspraken. Eén brief moet uiterlijk vrijdag betaald." Leeg als Melo niets weet.
  var zin: String {
    var z: [String] = []
    if let r = reis, r.vlucht { z.append(L("Je vliegt om \(Self.hhmm(r.tijd)).", "You fly at \(Self.hhmm(r.tijd)).", "Du fliegst um \(Self.hhmm(r.tijd)).")) }
    if agendaMag {
      switch afspraken.count {
      case 0: z.append(L("Geen afspraken.", "No appointments.", "Keine Termine."))
      case 1: z.append(L("Eén afspraak.", "One appointment.", "Ein Termin."))
      default: z.append(L("\(Self.woord(afspraken.count)) afspraken.", "\(Self.woord(afspraken.count)) appointments.", "\(Self.woord(afspraken.count)) Termine."))
      }
    }
    if let b = brief {
      let d = Self.dag(b.uiterlijk, nu: nu)
      z.append(b.bedrag.isEmpty ? L("Eén brief moet uiterlijk \(d) af.", "One letter is due by \(d).", "Ein Brief ist bis \(d) dran.")
                                : L("Eén brief moet uiterlijk \(d) betaald.", "One letter must be paid by \(d).", "Ein Brief muss bis \(d) bezahlt werden."))
    } else if mails > 0 {
      z.append(Self.mailZin(mails))
    }
    return z.prefix(2).joined(separator: " ")
  }

  /// Hooguit drie regels: reizen eerst, dan je afspraken, en een brief met een termijn krijgt altijd een plek.
  var regels: [Regel] {
    var uit: [Regel] = []
    if let r = reis { uit.append(Regel(links: .tijd(Self.hhmm(r.tijd)), tekst: r.tekst)) }
    let briefPlek = brief == nil ? 0 : 1
    for a in afspraken.prefix(max(0, 3 - uit.count - briefPlek)) {
      uit.append(Regel(links: a.heleDag ? .icoon("calendar") : .tijd(Self.hhmm(a.begin)), tekst: a.titel))
    }
    if let b = brief { uit.append(Regel(links: .tijd(Self.kortDag(b.uiterlijk, nu: nu)), tekst: [b.naam, b.bedrag].filter { !$0.isEmpty }.joined(separator: " · "), dringend: true)) }
    if uit.count < 3, mails > 0, brief != nil || !zin.contains(Self.mailZin(mails)) { uit.append(Regel(links: .icoon("envelope"), tekst: Self.mailRegel(mails))) }
    if uit.count < 3, let p = pakket { uit.append(Regel(links: .icoon("shippingbox"), tekst: p)) }
    if uit.count < 3, let w = weer { uit.append(Regel(links: .icoon(w.symbool), tekst: w.tekst, isWeer: true)) }
    if uit.count < 3, let s = slaap { uit.append(Regel(links: .icoon("bed.double"), tekst: s)) }
    return Array(uit.prefix(3))
  }

  /// Niets te zeggen: geen kaart.
  var leeg: Bool { zin.isEmpty && regels.isEmpty }

  // MARK: woorden

  static func mailZin(_ n: Int) -> String { n == 1 ? L("Eén mail wacht op je.", "One email is waiting for you.", "Eine E-Mail wartet auf dich.") : L("\(woord(n)) mails wachten op je.", "\(woord(n)) emails are waiting for you.", "\(woord(n)) E-Mails warten auf dich.") }
  static func mailRegel(_ n: Int) -> String { n == 1 ? L("1 mail wacht op je", "1 email is waiting", "1 E-Mail wartet") : L("\(n) mails wachten op je", "\(n) emails are waiting", "\(n) E-Mails warten") }

  /// "Twee" aan het begin van een zin, tot en met twaalf; in talen zonder zulke woorden (Japans, Koreaans, Chinees) het cijfer.
  static func woord(_ n: Int) -> String {
    guard (2...12).contains(n), ![.ja, .ko, .zh].contains(MeloTaal.nu) else { return "\(n)" }
    let f = NumberFormatter(); f.numberStyle = .spellOut; f.locale = MeloTaal.nu.locale
    guard let t = f.string(from: n as NSNumber), !t.isEmpty else { return "\(n)" }
    return t.prefix(1).uppercased(with: MeloTaal.nu.locale) + t.dropFirst()
  }
  static func hhmm(_ d: Date) -> String { let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "HH:mm"; return f.string(from: d) }
  private static func dagen(_ d: Date, nu: Date) -> Int { let k = Calendar.current; return k.dateComponents([.day], from: k.startOfDay(for: nu), to: k.startOfDay(for: d)).day ?? 0 }
  /// "vandaag", "morgen", "vrijdag", "3 december".
  static func dag(_ d: Date, nu: Date) -> String {
    switch dagen(d, nu: nu) {
    case ..<1: return L("vandaag", "today", "heute")
    case 1: return L("morgen", "tomorrow", "morgen")
    case 2...6: return vorm(d, "EEEE")
    default: return vorm(d, "dMMMM")
    }
  }
  /// "vr", "3 dec".
  static func kortDag(_ d: Date, nu: Date) -> String { (0...6).contains(dagen(d, nu: nu)) ? vorm(d, "EEE").replacingOccurrences(of: ".", with: "") : vorm(d, "dMMM").replacingOccurrences(of: ".", with: "") }
  private static func vorm(_ d: Date, _ t: String) -> String { let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate(t); return f.string(from: d) }
}

/// De ene kaart op het startscherm.
struct StartDagKaart: View {
  let dag: StartDag
  var body: some View {
    let regels = dag.regels
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text(dag.titel).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.grijs)
        Spacer(minLength: 0)
        Image(systemName: "chevron.right").font(.system(size: meeschalend(13), weight: .semibold)).foregroundStyle(MeloKleur.vinkRand).accessibilityHidden(true)
      }
      if !dag.kaartZin.isEmpty {
        Text(dag.kaartZin).font(.system(size: meeschalend(20), weight: .semibold)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
      }
      if !regels.isEmpty {
        VStack(alignment: .leading, spacing: 8) {
          ForEach(Array(regels.enumerated()), id: \.offset) { _, r in
            HStack(alignment: .firstTextBaseline, spacing: 16) {
              Group {
                switch r.links {
                case .tijd(let t): Text(t).font(.system(size: meeschalend(17), weight: r.dringend ? .semibold : .regular)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                case .icoon(let s): Image(systemName: s).font(.system(size: meeschalend(17)))
                }
              }
              .foregroundStyle(r.dringend ? MeloKleur.wachtTekst : MeloKleur.grijs)
              .frame(width: 48, alignment: .leading)
              Text(r.tekst).font(.system(size: meeschalend(17))).foregroundStyle(MeloKleur.tekst).lineLimit(1)
            }
          }
        }
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.vlak))
    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("startDag")
  }
}

/// Datum en groet.
struct StartGroet: View {
  let datum: String
  let groet: String
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(datum).font(.system(size: meeschalend(17))).foregroundStyle(MeloKleur.grijs)
      Text(groet).font(.system(size: meeschalend(34), weight: .bold)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Een grote knop: icoon, één regel, 56 hoog, een dunne rand.
struct StartKnop: View {
  let icoon: String
  let titel: String
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      HStack(spacing: 16) {
        Image(systemName: icoon).font(.system(size: meeschalend(20), weight: .medium)).frame(width: 24).accessibilityHidden(true)
        Text(titel).font(.system(size: meeschalend(17), weight: .semibold)).multilineTextAlignment(.leading)
        Spacer(minLength: 0)
      }
      .foregroundStyle(MeloKleur.tekst)
      .padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 56)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x000000)))
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MeloKleur.lijn, lineWidth: 1))
    }
    .buttonStyle(KaalKnop())
  }
}

/// Onder het invoerveld op het startscherm.
struct BlijftHier: View {
  var body: some View {
    HStack(spacing: 4) {
      Circle().fill(MeloKleur.groen).frame(width: 8, height: 8)
      Text(L("Je gegevens blijven op deze iPhone", "Your data stays on this iPhone", "Deine Daten bleiben auf diesem iPhone"))
    }
    .font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
  }
}

/// Luisteren (bord "Melo luistert"): de grote orb, "Ik luister", wat je zegt in 24 punt, een rode Stop, en rechtsboven typen.
struct LuisterScherm: View {
  let kop: String
  let tekst: String
  /// Het laatste stuk dat nog kan veranderen: grijs.
  var los = ""
  var niveau: Double = 0
  let typ: () -> Void
  let stop: () -> Void
  private var zin: AttributedString {
    let l = los.trimmingCharacters(in: .whitespaces)
    let vast = !l.isEmpty && tekst.hasSuffix(l) ? String(tekst.dropLast(l.count)) : tekst
    var a = AttributedString(vast); a.foregroundColor = MeloKleur.tekst
    if vast != tekst { var b = AttributedString(l); b.foregroundColor = MeloKleur.grijs; a += b }
    return a
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Spacer()
        Button(action: typ) {
          Image(systemName: "keyboard").font(.system(size: 18, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
            .frame(width: 44, height: 44).background(MeloKleur.vlak, in: Circle())
        }
        .buttonStyle(KaalKnop())
        .accessibilityLabel(L("Typ in plaats van praten", "Type instead of talking", "Tippen statt sprechen"))
        .accessibilityIdentifier("luisterTyp")
      }
      .frame(minHeight: 44)
      Spacer(minLength: 16)
      VStack(spacing: 48) {
        MeloOrb(stand: .luistert, grootte: 224, niveau: niveau, kleurAls: .leest)
        VStack(spacing: 8) {
          Text(kop).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.grijs)
          Text(zin).font(.system(size: meeschalend(24), weight: .semibold)).lineLimit(6).minimumScaleFactor(0.7)
            .multilineTextAlignment(.center).frame(minHeight: 64, alignment: .top)
            .accessibilityIdentifier("luisterTekst")
        }
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
      }
      Spacer(minLength: 16)
      Button(action: stop) {
        HStack(spacing: 8) {
          Image(systemName: "stop.fill").font(.system(size: meeschalend(15), weight: .bold)).accessibilityHidden(true)
          Text(L("Stop", "Stop", "Stopp")).font(.system(size: meeschalend(17), weight: .semibold))
        }
        .foregroundStyle(.white).padding(.horizontal, 32).frame(minHeight: 56).background(MeloKleur.paar(0xD70015, 0xD70015), in: .capsule)
      }
      .buttonStyle(KaalKnop())
      .accessibilityLabel(L("Stop het gesprek", "End the conversation", "Gespräch beenden"))
      .accessibilityIdentifier("luisterStop")
    }
    .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(MeloKleur.paar(0xFFFFFF, 0x000000))
    .accessibilityAddTraits(.isModal)
    .accessibilityIdentifier("luisterScherm")
  }
}

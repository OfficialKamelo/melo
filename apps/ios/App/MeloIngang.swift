// Eén ingang voor Melo buiten de app (2 dec 2026: "zorg dat als ik Opdrachten en dan de Actieknop gebruik, Melo ook
// perfect met alle features werkt en connectors"). Vraag Melo uit Opdrachten, de Actieknop en Siri gaat hierdoor, met dezelfde
// opbouw als de chat (App/Chat.swift, stuurBeurt):
//   - dezelfde route: Melo Cloud of je eigen AI via Gesprek.kluisAntwoord (App.swift zet die haak bij de start, ook als iOS de
//     app op de achtergrond start voor een intent); de kluis wordt eerst warm gemaakt en het bewijs van Pro opgehaald;
//   - dezelfde context: Over jou en het geheugen (met inbedden vooraf), allergieën, lessen, jouw schrijfregels, eerdere
//     gesprekken (EerderZoeken), plannen en rekenen, Contacten en Kaarten (Koppelingen), de connectors (mail, Outlook, Google,
//     Dropbox, GitHub…, Apple Agenda en Herinneringen) en Mijn mappen (na je ja);
//   - dezelfde takenmotor, onder dezelfde voorwaarden als in de chat;
//   - de regels van buiten de app (Gedeeld/BuitenDeApp.swift): agenda en herinneringen meteen met Terugdraaien, versturen,
//     wissen, verzetten en betalen na je ja in Siri (de Doe het-kaart beslist via Goedkeuring.buiten);
//   - korte nette tekst terug, het hele antwoord in een gesprek in de map Actieknop; te lang voor Siri: een melding.
import Foundation
import UIKit
import UserNotifications

@MainActor enum MeloIngang {
  /// De route die nu geldt, als naam (voor de opbouw en de proef).
  static var route: String {
    guard AltijdKluis.aan else { return "toestel" }
    switch DenkplekKeuze.huidig {
    case .meloKluis: return "meloKluis"
    case .eigenTinfoil: return "eigenTinfoil"
    case .eigenServer: return "eigenServer"
    case .toestel: return "toestel"
    }
  }

  /// Draait de takenmotor in de chat voor dit toestel? Dezelfde voorwaarde als Chat.stuurBeurt: aan, en het model op dit
  /// toestel (Gemma) is de weg van de chat.
  static var motorAan: Bool { TaakmotorIPhone.aan && KleinModel.eigen(AIStand.nu) }

  /// De opbouw van een vraag uit deze ingang; gelijk aan die van de chat, behalve plannen (BuitenDeApp.opbouw).
  static func opbouw(_ bron: BuitenDeApp.Bron?) -> BuitenDeApp.Opbouw { BuitenDeApp.opbouw(bron, route: route, takenmotor: motorAan) }

  /// Wat App.init en de chat klaarzetten, ook als iOS de app net op de achtergrond startte voor een intent: het bewijs van Pro,
  /// een warme kluis, en eerdere gesprekken voor "weet je nog …". Wacht hooguit 8 seconden op het bewijs.
  static func bereid() async {
    DenkplekLijnen.startToegang()
    DenkplekLijnen.houdWarm()
    if EerderZoeken.bron == nil {
      EerderZoeken.bron = {
        guard Bewaard.gedeeld.aan else { return [] }
        return Bewaard.gedeeld.lijst.sorted { $0.datum > $1.datum }.prefix(50)
          .map { EerderGesprek(datum: $0.datum, regels: $0.regels.map { (ik: $0.ik, tekst: $0.tekst) }) }
      }
    }
    if AltijdKluis.aan, case .meloKluis = DenkplekKeuze.huidig, Zoekbewijs.waarde == nil {
      _ = await Tijdslimiet.binnen(8) { await KluisToegang.zorg() }
    }
  }

  /// Eén vraag van buiten de app: de kaart voor het venster en wat er meteen in Agenda of Herinneringen kwam.
  static func kaart(_ t: String, bron: BuitenDeApp.Bron) async -> (Ingang.Kaart, Meteen.Terug) {
    await bereid()
    let invoer = BuitenDeApp.invoer(t, bron: bron)
    return await Startpoort.$beurt.withValue(invoer) {
      await Uitgang.$beurt.withValue(Uitgang.Beurt(eigen: t, buiten: [], besmet: false)) {
        await Goedkeuring.$buiten.withValue({ v in await MeloIngang.buitenJa(v) }) {
          await Meteen.neemOp { await Ingang.kaart(voor: t) }
        }
      }
    }
  }

  /// De Doe het-kaart buiten de app: maken in Agenda of Herinneringen meteen (Terugdraaien staat in het venster en de melding);
  /// al het andere eerst je ja in Siri. Met tekst van buiten in de beurt altijd je ja.
  static func buitenJa(_ v: Goedkeuring.Verzoek) async -> Bool {
    let eigen = Startpoort.beurt.map { !$0.heeftBuiten } ?? false
    if let h = v.handeling, BuitenDeApp.regel(h.soort) == .meteen, eigen, !v.vanBuiten { return true }
    return await Ingang.vraagJa(v.kop + ": " + v.wat)
  }

  // MARK: wat de chat vóór het model doet

  enum Voorwerk { case antwoord(String), achtergrond(String?) }

  /// Wat de chat bij deze vraag eerst zelf doet of ophaalt (Chat.stuurBeurt, na Pakketten en Koppelingen.actie): een vaste lijst
  /// uit een connector, je dag, een connector die eerst gekoppeld moet worden, en anders wat koppelingen, connectors en Mijn
  /// mappen vonden als achtergrond voor het model.
  static func voorwerk(_ t: String) async -> Voorwerk {
    guard !MeloRegels.zorgNodig(t) else { return .achtergrond(nil) }
    if let v = await Tijdslimiet.binnen(15, { await Connectors.vastMetKaarten(t) }) {
      if !Google.noemtAgenda(t), Koppelingen.leesDag(t), let d = await Tijdslimiet.binnen(10, { await Ingang.dagOverzicht(t) }) {
        return .antwoord(d + "\n\n" + v.tekst)
      }
      return .antwoord(v.tekst)
    }
    if !Google.noemtAgenda(t), Koppelingen.leesDag(t), let d = await Tijdslimiet.binnen(10, { await Ingang.dagOverzicht(t) }) { return .antwoord(d) }
    var connector: String?
    switch ChatRoute.connector(t, vorige: nil) {
    case .koppelEerst(let d, _)?:
      return .antwoord(ChatRoute.koppelZin(d) + " " + L("Dat doe je in Melo.", "You do that in Melo.", "Das machst du in Melo."))
    case .connector(.muziek, let q)?:
      if let a = AppleMuziek.verzoek(q) {
        switch await Tijdslimiet.binnen(15, { await AppleMuziek.doe(a, via: AppleMuziek.echt) }) ?? .tekst(AppleMuziek.doorvraag) {
        case .koppelEerst: return .antwoord(ChatRoute.koppelZin(.muziek))
        case .tekst(let z): return .antwoord(z)
        }
      }
    case .connector(.systeem(.agenda), let q)?:
      let apple = await Tijdslimiet.binnen(10, { await Koppelingen.appleAgenda(q) }) ?? nil
      let rest = ChatRoute.noemtAppleAgenda(q) ? nil : await Tijdslimiet.binnen(15, { await Connectors.aanwijzing(q) }) ?? nil
      connector = [apple, rest].compactMap { $0 }.joined(separator: "\n\n").nilAlsLeegIngang
    case .connector(.systeem(.herinneringen), _)?:
      connector = await Tijdslimiet.binnen(10, { await Koppelingen.herinneringen() }) ?? nil
    case .connector(.systeem, _)?: break
    case .connector(let d, let q)?:
      if let v = await Tijdslimiet.binnen(15, { await Connectors.vastMetKaarten(q) }) { return .antwoord(v.tekst) }
      guard let a = await Tijdslimiet.binnen(15, { await Connectors.aanwijzing(t) }) ?? nil else { return .antwoord(ChatRoute.doorvraag(d)) }
      connector = a
    case nil: break
    }
    if let z = Connectors.nietVerbonden(t) { return .antwoord(z) }
    var mail = connector
    if mail == nil { mail = await Tijdslimiet.binnen(15, { await Connectors.aanwijzing(t) }) ?? nil }
    let mappen = await mijnMappen(t)
    let koppel = await Tijdslimiet.binnen(10, { await Koppelingen.aanwijzing(t) }) ?? nil
    return .achtergrond([koppel, mail, mappen].compactMap { $0 }.joined(separator: "\n\n").nilAlsLeegIngang)
  }

  /// Mijn mappen zoals de chat (MijnMappenChat.vooraf): eerst je ja in Siri voor mappen die nog niet altijd mochten.
  static func mijnMappen(_ t: String) async -> String? {
    guard let v = await Tijdslimiet.binnen(15, { await MijnMappenChat.vooraf(t, stukken: 3) }) ?? nil, !v.tekst.isEmpty else { return nil }
    let oud = MijnMappenChat.vraag
    defer { MijnMappenChat.vraag = oud }
    MijnMappenChat.dezeBeurt = []
    MijnMappenChat.vraag = { paden in
      let namen = paden.map { ($0 as NSString).lastPathComponent }.prefix(3).joined(separator: ", ")
      return await Ingang.vraagJa(L("In je mappen kijken (\(namen))", "Look in your folders (\(namen))", "In deine Ordner schauen (\(namen))")) ? .eenKeer : .nee
    }
    let paden = v.treffers.isEmpty ? MijnMappenStand.gedeeld.paden : v.treffers.map(\.pad)
    return await MijnMappenChat.mag(paden) ? v.tekst : nil
  }

  /// De achtergrond voor het model, zoals de chat (Chat.gesprek.achtergrond): Over jou (alleen als de iPhone open is),
  /// allergieën, een vraag van eerder, plannen, rekenen, wat koppelingen vonden, lessen en jouw schrijfregels.
  static func achtergrond(_ v: String, overJou: Bool, eerder: String?, koppeling: String?) -> String? {
    let kort = v.split(whereSeparator: \.isWhitespace).count <= 3
    var a: String?
    if overJou, !kort {
      let naam = Geheugen.gedeeld.profiel.naam.trimmingCharacters(in: .whitespaces)
      a = MeloRegels.maakIets(v) ? (naam.isEmpty ? nil : L("(Achtergrond van de gebruiker zelf: ik heet \(naam).)", "(Background from the user: my name is \(naam).)", "(Hintergrund vom Nutzer selbst: Ich heiße \(naam).)"))
        : Geheugen.gedeeld.achtergrond(voor: v)
    }
    let allergie: String? = overJou && Allergie.gaatOverEten(v) ? {
      let p = Geheugen.gedeeld.profiel
      return Allergie.aanwijzing(Allergie.bekend(in: p.feiten.map(\.tekst) + [p.overJou, v]))
    }() : nil
    let voorkeur = Voorkeuren.gedeeld.opdracht(voor: nil)
    let delen = [a, allergie, eerder, Plannen.aanwijzing(v), Rekenen.aanwijzing(v), koppeling, Lessen.gedeeld.les(voor: v),
                 voorkeur.isEmpty ? nil : voorkeur].compactMap { $0 }
    return delen.isEmpty ? nil : delen.joined(separator: "\n\n")
  }

  // MARK: de takenmotor

  /// De takenmotor zoals in de chat: dezelfde voorwaarden en hetzelfde model (TaakmotorIPhone.gekozenModel). Nil: niet voor
  /// deze vraag (of het model is hier niet geladen), dan de gewone route.
  static func motor(_ t: String) async -> String? {
#if canImport(MLXLLM)
    guard motorAan, !MeloRegels.zorgNodig(t), NotitieOpdracht.verzoek(t) == nil, TafelRoute.vraag(voor: t) == nil, Reizen.herken(t)?.soort != .tafel,
          MotorVoorrang.zelf(t, vorigAntwoord: nil) == nil, let model = TaakmotorIPhone.gekozenModel() else { return nil }
    let echt = TaakmotorIPhone.nep ? nil : TaakWereld()
    let wereld: any Wereld = echt ?? TaakNepWereld()
    let motor = Taakmotor(wereld: wereld, model: model, rangschik: TaakmotorIPhone.rangschik)
    motor.schemaModel = TaakmotorIPhone.schemaModel()
    let invoer = Startpoort.beurt ?? .getypt(t)
    guard let u = await Tijdslimiet.binnen(AltijdKluis.aan ? 180 : 75, { await motor.doe(invoer) }) else { return MeloRegels.vastZin }
    if u.vangnet { return nil }
    if let echt, !echt.gezet.isEmpty { Ingang.gedaanIets = true }
    return TaakmotorIPhone.zin(u)
#else
    return nil
#endif
  }

  // MARK: te lang voor Siri

  /// De eerlijke zin als het langer duurt dan Siri wacht. Zonder meldingen: waar het antwoord straks staat.
  static func werktEraan() async -> String {
    let s = await UNUserNotificationCenter.current().notificationSettings()
    if s.authorizationStatus == .authorized || s.authorizationStatus == .provisional { return BuitenDeApp.werktEraan }
    return L("Ik werk eraan. Het antwoord staat zo in Melo, in de map Actieknop.", "I'm working on it. The answer will be in Melo shortly, in the Action button folder.",
             "Ich arbeite daran. Die Antwort steht gleich in Melo, im Ordner Aktionstaste.")
  }

  /// Het antwoord als melding: kort, met Terugdraaien als Melo iets meteen zette. Een tik opent het gesprek in Melo.
  static func meld(_ tekst: String, gesprek: UUID, terug: String?) async {
    if Droog.nep { return }
    let c = UNMutableNotificationContent()
    c.title = "Melo"
    c.body = BuitenDeApp.kort(tekst, max: 240)
    c.sound = .default
    c.threadIdentifier = "melo-ingang"
    c.userInfo = ["gesprek": gesprek.uuidString]
    if let terug { c.categoryIdentifier = Meldingen.gedaanSoort; c.userInfo["terug"] = terug }
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "ingang-" + gesprek.uuidString, content: c, trigger: nil))
  }

  /// Wat de klus maakte, op de main actor (Ingang.Kaart heeft een UIImage en is niet Sendable).
  @MainActor final class Doos {
    var kaart: Ingang.Kaart?
    var terug: String?
    var gedaan = false
  }

  /// Achtergrondtijd van iOS zolang de klus loopt nadat Siri al antwoord kreeg (meestal ongeveer 30 seconden). Duurt het nog
  /// langer, dan schort iOS Melo op en loopt de klus verder zodra Melo weer draait.
  static func houdWakker() -> Wakker {
    let w = Wakker()
    w.id = UIApplication.shared.beginBackgroundTask(withName: "Melo antwoordt") { MainActor.assumeIsolated { w.klaar() } }
    return w
  }
  @MainActor final class Wakker {
    var id = UIBackgroundTaskIdentifier.invalid
    func klaar() { if id != .invalid { UIApplication.shared.endBackgroundTask(id); id = .invalid } }
  }
}

private extension String { var nilAlsLeegIngang: String? { isEmpty ? nil : self } }

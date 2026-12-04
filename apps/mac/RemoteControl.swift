// Remote control (31 okt 2026: "op je mac heet het gwn remote control boven de whatsapp koppeling in de settings";
// plan KAMELO/docs/melo-ios/MELO-THUIS.md). Je Mac blijft thuis open aan de lader, jij appt Melo wat er moet gebeuren:
// - Deze Mac houdt zichzelf wakker zolang Remote control aan staat en de lader erin zit (geen slaap bij niets doen; het
//   scherm mag uit). Klep dicht is wel slaap: dat kan een app niet tegenhouden.
// - Een opdracht in WhatsApp ("zet tandarts dinsdag om 10 in mijn agenda") zet deze Mac meteen in Agenda of Herinneringen
//   (sinds 11 nov, Meteen in Plannen.swift; daarvoor eerst "ja"), met dezelfde kaartregels als typen in de app
//   (Vormen.herken, Vormen.zetErin). Staat er dan al iets, dan zegt het antwoord dat; "terug" draait het terug.
// - Wat Melo deed komt in "Wat Melo deed" en als verslag in WhatsApp: na elke actie, als een taak klaar is, als de lader
//   eruit gaat. "verslag" in WhatsApp geeft de lijst van vandaag.
// - De server antwoordt dan nooit meer uit de cloud voor dit nummer (route /remote), ook niet als de Mac weg is.
// Alleen met Melo Pro. Zonder Pro stuurt de knop je door: betalen op deze Mac (Stripe, via wa.kamelo.eu) of in Melo op je
// iPhone (App Store, melo://pro). Alleen met de vlag MELO_WHATSAPP (kamelo.eu-versie).
import Foundation
import IOKit.ps

/// De regels zonder app eromheen (toets-remote.sh).
enum RemoteRegels {
  /// "verslag", "wat heb je gedaan?": de lijst van vandaag.
  static func wilVerslag(_ tekst: String) -> Bool {
    let t = tekst.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " ?!.\n"))
    return ["verslag", "report", "bericht", "status", "wat heb je gedaan", "wat heb je vandaag gedaan", "what did you do", "what have you done", "was hast du gemacht"].contains(t)
      || Opdrachtwoord.isVerslag(tekst)   // het woord in alle 15 talen (17 nov)
  }

  /// Is de lader erin? (IOKit; zonder batterij, zoals een Mac mini, altijd ja.)
  static func opDeLader() -> Bool {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let bron = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? else { return true }
    return bron == kIOPMACPowerKey
  }

  /// Hoe vol de batterij is (0–100), of nil zonder batterij.
  static func batterij() -> Int? {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let lijst = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
    for b in lijst {
      guard let d = IOPSGetPowerSourceDescription(info, b)?.takeUnretainedValue() as? [String: Any],
            let nu = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
      return nu * 100 / max
    }
    return nil
  }

  /// Het voorstel in WhatsApp: wat er in Agenda of Herinneringen komt, en wat er dan al staat.
  @MainActor static func voorstel(_ v: Vorm, botsing: BezetBlok?) -> String {
    let waar: String
    switch v.soort {
    case .afspraak: waar = L("in je agenda", "in your calendar", "in deinen Kalender")
    case .lijst: waar = L("in Herinneringen", "in Reminders", "in Erinnerungen")
    default: waar = L("in Herinneringen", "in Reminders", "in Erinnerungen")
    }
    var regels = [(v.soort == .afspraak ? "📅 " : "🔔 ") + L("Zal ik dit \(waar) zetten?", "Shall I put this \(waar)?", "Soll ich das \(waar) eintragen?")]
    if v.soort == .lijst {
      regels.append("*\(v.titel.isEmpty ? L("Lijst", "List", "Liste") : v.titel)*: " + v.items.joined(separator: ", "))
    } else {
      regels.append("*\(v.opslagTitel)*")
      if let d = v.dag {
        let dag = v.herhaling.map { Vormen.kleineLetter($0.tekst(d)) } ?? Vormen.dagInZin(d)
        regels.append(dag + (v.begin.map { " " + L("om \(Vormen.tijdTekst($0))", "at \(Vormen.tijdTekst($0))", "um \(Vormen.tijdTekst($0))") } ?? ""))
      }
      if !v.plek.isEmpty { regels.append(v.plek) }
    }
    if let b = botsing { regels.append("⚠️ " + Vormen.botsingTekst(b) + ".") }
    regels.append("")
    regels.append(L("Antwoord ja of nee.", "Reply yes or no.", "Antworte ja oder nein."))
    return regels.joined(separator: "\n")
  }

  /// Meteen gedaan (11 nov: buiten de app geen "ja" meer): wat erin staat, wat er dan al staat, en hoe je het terugdraait.
  @MainActor static func gedaan(_ uit: String, botsing: BezetBlok?, terug: Bool) -> String {
    var regels = ["✅ " + uit]
    if let b = botsing { regels.append("⚠️ " + Vormen.botsingTekst(b) + ".") }
    if terug {
      regels.append("")
      regels.append(L("Typ terug om het terug te draaien.", "Type undo to undo it.", "Schreib rückgängig, um es rückgängig zu machen."))
    }
    return regels.joined(separator: "\n")
  }
}

#if MELO_WHATSAPP
import SwiftUI
import CoreImage.CIFilterBuiltins

@MainActor final class RemoteControl: ObservableObject {
  static let gedeeld = RemoteControl()
  @AppStorage("remoteAan") private(set) var aan = false
  @Published private(set) var bezig = false
  @Published private(set) var wakker = false
  @Published var melding: String?
  /// Zonder Pro: het scherm "Remote control hoort bij Melo Pro", met de betaallink van Stripe als de server die gaf.
  @Published var naarPro = false
  @Published private(set) var betaalLink: URL?

  private var activiteit: NSObjectProtocol?
  private var loopt = false
  private var laderGemeld = false, batterijGemeld = false

  private init() {}

  /// Elke minuut (App.swift): wakker houden als het moet, en de lader in de gaten houden.
  func start() {
    guard !loopt else { return }
    loopt = true
    Task { while true { await tik(); try? await Task.sleep(for: .seconds(60)) } }
  }

  func tik() async {
    let lader = RemoteRegels.opDeLader()
    houdWakker(aan && WhatsAppMac.gedeeld.gekoppeld && lader)
    guard aan, WhatsAppMac.gedeeld.gekoppeld else { laderGemeld = false; batterijGemeld = false; return }
    if lader { laderGemeld = false; batterijGemeld = false; return }
    if !laderGemeld {
      laderGemeld = true
      await verslag(L("🔌 Je Mac is van de lader gehaald. Remote control werkt tot hij in slaap valt; doe de lader erin om hem wakker te houden.",
                      "🔌 Your Mac was unplugged. Remote control works until it goes to sleep; plug it in to keep it awake.",
                      "🔌 Dein Mac ist nicht mehr am Ladegerät. Remote control läuft, bis er einschläft; schließ ihn an, damit er wach bleibt."))
    }
    if !batterijGemeld, let b = RemoteRegels.batterij(), b < 20 {
      batterijGemeld = true
      await verslag(L("🪫 De batterij van je Mac is \(b)%. Doe de lader erin, anders is Remote control straks weg.",
                      "🪫 Your Mac’s battery is at \(b)%. Plug it in, or Remote control will stop soon.",
                      "🪫 Der Akku deines Macs steht bei \(b) %. Schließ ihn an, sonst ist Remote control bald weg."))
    }
  }

  /// Zolang dit aan staat, valt de Mac niet in slaap als je niets doet (pmset -g assertions: PreventUserIdleSystemSleep "Remote control").
  private func houdWakker(_ moet: Bool) {
    if moet, activiteit == nil {
      activiteit = ProcessInfo.processInfo.beginActivity(options: [.idleSystemSleepDisabled, .automaticTerminationDisabled, .suddenTerminationDisabled],
                                                         reason: "Remote control")
    } else if !moet, let a = activiteit {
      ProcessInfo.processInfo.endActivity(a); activiteit = nil
    }
    wakker = activiteit != nil
  }

  /// De schakelaar. Aan vraagt de server (Pro?); zonder Pro het scherm met doorverwijzen naar betalen.
  func zet(_ nieuw: Bool) async {
    let wa = WhatsAppMac.gedeeld
    melding = nil
    guard wa.gekoppeld else { melding = L("Koppel eerst WhatsApp hieronder.", "Link WhatsApp below first.", "Verknüpfe zuerst WhatsApp unten."); return }
    bezig = true; defer { bezig = false }
    guard let (d, s) = await wa.getekendData("remote", ["aan": nieuw]) else {
      melding = L("Dat lukte even niet. Probeer het zo nog eens.", "That didn’t work. Try again in a moment.", "Das hat nicht geklappt. Versuch es gleich noch einmal."); return
    }
    switch s {
    case 200:
      aan = nieuw
      await tik()
    case 402:
      struct Uit: Decodable { let betaal: String? }
      betaalLink = (try? JSONDecoder().decode(Uit.self, from: d))?.betaal.flatMap(URL.init(string:)).flatMap { $0.host == "wa.kamelo.eu" ? $0 : nil }
      naarPro = true
    case 409:
      melding = L("Stuur Melo eerst één bericht in WhatsApp.", "Send Melo one message in WhatsApp first.", "Schick Melo zuerst eine Nachricht in WhatsApp.")
    default:
      melding = L("Dat lukte even niet. Probeer het zo nog eens.", "That didn’t work. Try again in a moment.", "Das hat nicht geklappt. Versuch es gleich noch einmal.")
    }
  }

  /// Na betalen (of op een andere Mac aangezet): de stand van de server (WhatsAppMac.vraagStand).
  func vanServer(_ remote: Bool, pro: Bool) {
    if aan != (remote && pro) { aan = remote && pro }
    if pro && naarPro { naarPro = false }
  }

  // MARK: WhatsApp

  /// Een bericht uit WhatsApp (WhatsAppMac.behandel). Nil als Remote control het niet oppakt: dan antwoordt Melo gewoon.
  func behandel(_ tekst: String, nu: Date = Date()) async -> String? { await behandel(.getypt(tekst), nu: nu) }

  /// Met herkomst (17 nov, Startpoort.swift): alleen jouw eigen woorden zetten iets in je agenda. Een doorgestuurd bericht of
  /// de tekst uit een pdf of foto niet, ook niet als er "zet dinsdag om 10 de tandarts erin" staat: dan antwoordt Melo gewoon.
  func behandel(_ invoer: Invoer, nu: Date = Date()) async -> String? {
    guard aan, Startpoort.magStarten(invoer), !invoer.heeftBuiten else { return nil }
    let tekst = invoer.eigen
    if RemoteRegels.wilVerslag(tekst) { return vandaag(nu: nu) }
    // Een opdracht zoals de typkaart hem leest. Vaag ("bel mama") of een som: dan antwoordt Melo gewoon.
    guard let v = Vormen.herken(tekst, nu: nu), v.zeker, v.soort != .som else { return nil }
    let begin = v.begin ?? v.dag
    // Wat er dan al staat, vóór Melo het erin zet (anders botst het nieuwe met zichzelf). Lange blokken tellen niet (Meteen.telt).
    let botsing = v.soort == .afspraak && v.minuten < Meteen.langBlok ? begin.flatMap { b in Vormen.botsing(b, minuten: v.minuten, met: Vormen.bezet(b, minuten: v.minuten)) } : nil
    // Meteen (11 nov: "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt"): geen "Antwoord ja of nee"
    // meer, maar erin, met wat er dan al staat. "terug" draait het terug (WhatsApp.swift, Meteen.wilTerug).
    do {
      let (uit, terug) = try await Meteen.neemOp { try await Vormen.zetErin(v) }
      let tid = Meteen.bewaar(terug)
      Voorstellen.gedeeld.noteer(uit)
      return RemoteRegels.gedaan(uit, botsing: botsing, terug: tid != nil)
    } catch {
      return L("Dat lukte niet: Melo mag niet in je agenda of herinneringen. Geef toegang op je Mac in Systeeminstellingen › Privacy en beveiliging.",
               "That didn’t work: Melo isn’t allowed into your calendar or reminders. Allow it on your Mac in System Settings › Privacy & Security.",
               "Das hat nicht geklappt: Melo darf nicht in deinen Kalender oder deine Erinnerungen. Erlaube es auf deinem Mac in Systemeinstellungen › Datenschutz & Sicherheit.")
    }
  }

  /// "verslag": wat Melo vandaag deed ("Wat Melo deed" en de taken).
  func vandaag(nu: Date = Date()) -> String {
    let k = Calendar.current
    let gedaan = Voorstellen.gedeeld.logboek.filter { k.isDate($0.datum, inSameDayAs: nu) }
    let taken = TakenLijst.gedeeld.taken.filter { t in (t.stand == .klaar || t.stand == .mislukt) && (t.log.last.map { k.isDate($0.tijd, inSameDayAs: nu) } ?? false) }
    let uur = DateFormatter(); uur.dateFormat = "HH:mm"
    var regels = gedaan.prefix(10).map { "• \(uur.string(from: $0.datum)) \($0.tekst.replacingOccurrences(of: "✅ ", with: ""))" }
    regels += taken.prefix(6).map { "• " + L("Taak", "Task", "Aufgabe") + " \($0.titel): \(($0.uitkomst ?? "").prefix(120))" }
    let wakker = self.wakker ? L("Je Mac is wakker en aan de lader.", "Your Mac is awake and plugged in.", "Dein Mac ist wach und am Ladegerät.")
                             : L("Je Mac staat niet aan de lader.", "Your Mac isn’t plugged in.", "Dein Mac ist nicht am Ladegerät.")
    guard !regels.isEmpty else { return L("Vandaag heb ik nog niets voor je gedaan. ", "I haven’t done anything for you yet today. ", "Heute habe ich noch nichts für dich erledigt. ") + wakker }
    return L("Vandaag gedaan:\n", "Done today:\n", "Heute erledigt:\n") + regels.joined(separator: "\n") + "\n\n" + wakker
  }

  /// Een verslag in WhatsApp (route /zelf, soort verslag), alleen met Remote control aan.
  func verslag(_ tekst: String) async {
    guard aan, WhatsAppMac.gedeeld.gekoppeld else { return }
    await WhatsAppZelf.gedeeld.stuur("verslag", tekst)
  }
}

// MARK: weergave (Instellingen → Verbindingen, boven WhatsApp)

struct InstRemoteControl: View {
  @ObservedObject private var r = RemoteControl.gedeeld
  @ObservedObject private var wa = WhatsAppMac.gedeeld
  var body: some View {
    Section {
      InstRij(titel: "Remote control",
              uitleg: L("Laat je Mac thuis openstaan aan de lader en geef Melo opdrachten via WhatsApp.",
                        "Leave your Mac open at home on the charger and give Melo tasks in WhatsApp.",
                        "Lass deinen Mac zu Hause offen am Ladegerät und gib Melo Aufgaben über WhatsApp."),
              regel: r.melding) {
        if !wa.pro { InstStand(tekst: "Pro", goed: false) }
        if r.bezig { ProgressView().controlSize(.small) }
        Toggle("", isOn: Binding(get: { r.aan }, set: { nieuw in Task { await r.zet(nieuw) } }))
          .toggleStyle(.switch).labelsHidden().disabled(r.bezig)
      }
      if r.aan {
        LabeledContent(L("Wakker", "Awake", "Wach")) {
          InstStand(tekst: r.wakker ? L("Ja, aan de lader", "Yes, plugged in", "Ja, am Ladegerät") : L("Nee, geen lader", "No, not plugged in", "Nein, kein Ladegerät"), goed: r.wakker)
        }
      }
    } footer: {
      if r.aan {
        Text(L("Laat de klep open. Wat je appt, zet Melo meteen in je agenda. App ‘terug’ om het terug te draaien en ‘verslag’ voor wat Melo vandaag deed.",
               "Keep the lid open. What you send, Melo puts in your calendar right away. Send ‘undo’ to undo it and ‘report’ for what Melo did today.",
               "Lass den Deckel offen. Was du schickst, trägt Melo sofort in deinen Kalender ein. Schick ‘rückgängig’, um es rückgängig zu machen, und ‘Bericht’ für das, was Melo heute erledigt hat."))
          .font(.system(size: 11)).foregroundStyle(.secondary)
      }
    }
    .sheet(isPresented: $r.naarPro) { RemoteProScherm() }
  }
}

/// Zonder Pro: doorverwijzen. Betalen op deze Mac (Stripe) of in Melo op je iPhone (App Store).
struct RemoteProScherm: View {
  @ObservedObject private var r = RemoteControl.gedeeld
  @Environment(\.openURL) private var openURL
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    VStack(spacing: 18) {
      Text(L("Remote control hoort bij Melo Pro", "Remote control comes with Melo Pro", "Remote control gehört zu Melo Pro")).font(.system(size: 20, weight: .semibold))
      Text(L("€ 6,99 per maand, de eerste 7 dagen gratis. Opzeggen kan altijd.", "€6.99 a month, the first 7 days free. Cancel anytime.", "6,99 € im Monat, die ersten 7 Tage kostenlos. Jederzeit kündbar."))
        .foregroundStyle(.secondary).multilineTextAlignment(.center)
      HStack(alignment: .top, spacing: 28) {
        if let link = r.betaalLink {
          VStack(spacing: 10) {
            Image(systemName: "laptopcomputer").font(.system(size: 34)).foregroundStyle(Color.meloBlauw).frame(height: 132)
            Button(L("Betaal op deze Mac", "Pay on this Mac", "Auf diesem Mac bezahlen")) { openURL(link); dismiss() }
              .buttonStyle(.borderedProminent)
            Text(L("iDEAL, kaart of PayPal", "iDEAL, card or PayPal", "iDEAL, Karte oder PayPal")).font(.system(size: 11)).foregroundStyle(.secondary)
          }
        }
        VStack(spacing: 10) {
          if let qr = Self.qr("melo://pro") { Image(nsImage: qr).interpolation(.none).resizable().frame(width: 132, height: 132) }
          Text(L("Koop in Melo op je iPhone", "Buy in Melo on your iPhone", "In Melo auf deinem iPhone kaufen")).font(.system(size: 13, weight: .medium))
          Text(L("Scan met de camera van je iPhone", "Scan with your iPhone camera", "Mit der iPhone-Kamera scannen")).font(.system(size: 11)).foregroundStyle(.secondary)
        }
      }
      Text(L("Na het betalen zet je Remote control hier aan.", "After paying, turn on Remote control here.", "Nach dem Bezahlen schaltest du Remote control hier ein."))
        .font(.system(size: 12)).foregroundStyle(.secondary)
      Button(L("Sluit", "Close", "Schließen")) { dismiss() }.keyboardShortcut(.cancelAction)
    }
    .padding(28).frame(width: 460)
    // Betaald op de iPhone of in de browser: de stand opnieuw vragen zodra je terugkomt.
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await WhatsAppMac.gedeeld.vraagStand() } }
  }

  static func qr(_ tekst: String) -> NSImage? {
    let f = CIFilter.qrCodeGenerator()
    f.message = Data(tekst.utf8); f.correctionLevel = "M"
    guard let uit = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
          let cg = CIContext().createCGImage(uit, from: uit.extent) else { return nil }
    return NSImage(cgImage: cg, size: NSSize(width: uit.extent.width, height: uit.extent.height))
  }
}
#endif

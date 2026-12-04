// Melo op WhatsApp, beantwoord door deze iPhone (23 okt 2026, stap 3; "alles op dat lokale model natuurlijk via de
// app"). wa.kamelo.eu stuurt een push met alleen een nummer (id); iOS start deze extensie, ook als Melo dicht is, en geeft
// haar ~30 seconden. De extensie haalt de vraag versleuteld op (/iphone/vraag), Apple Intelligence op de iPhone schrijft het
// antwoord, en dat gaat terug (/iphone/antwoord); de server zet het in WhatsApp. De melding zelf toont het begin van het
// antwoord. Proef in de simulator: het model draait in deze extensie.
// Sleutels en toestel-ID komen uit de sleutelhanger die de app deelt (App/WhatsApp.swift, groep eu.kamelo.melo.whatsapp).
import UserNotifications
#if MELO_WHATSAPP
import Foundation
import CryptoKit
import FoundationModels
import Security
#endif

final class NotificationService: UNNotificationServiceExtension {
  private var klaar: ((UNNotificationContent) -> Void)?
  private var inhoud: UNMutableNotificationContent?
  /// De contentHandler precies één keer (bugjacht 15 nov): liep de tijd af (serviceExtensionTimeWillExpire), dan riep de
  /// Task hem daarna nog een keer aan met het antwoord. Apple: één keer.
  private var een: EenKeer?
  final class EenKeer: @unchecked Sendable {
    private let slot = NSLock()
    private var af: ((UNNotificationContent) -> Void)?
    init(_ af: @escaping (UNNotificationContent) -> Void) { self.af = af }
    func geef(_ c: UNNotificationContent) {
      slot.lock(); let a = af; af = nil; slot.unlock()
      a?(c)
    }
  }

  override func didReceive(_ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
    klaar = contentHandler
    let een = EenKeer(contentHandler); self.een = een
    let c = (request.content.mutableCopy() as? UNMutableNotificationContent) ?? UNMutableNotificationContent()
    inhoud = c
#if MELO_WHATSAPP
    guard let wa = request.content.userInfo["wa"] as? [String: Any], let id = wa["id"] as? String, let toestel = wa["toestel"] as? String
    else { een.geef(c); return }
    nonisolated(unsafe) let m = c
    Task {
      let tekst = await WhatsAppIPhone.beantwoord(id: id, toestel: toestel)
      m.title = "Melo in WhatsApp"
      // Zonder antwoord van deze iPhone antwoordt Melo in WhatsApp zelf (de server gaat verder); "Dat lukte even niet" klopte dan niet.
      m.body = tekst.map { String($0.prefix(180)) } ?? "Melo antwoordt in WhatsApp."
      een.geef(m)
    }
#else
    een.geef(c)
#endif
  }

  override func serviceExtensionTimeWillExpire() {
    if let c = inhoud { if let een { een.geef(c) } else { klaar?(c) } }
  }
}

#if MELO_WHATSAPP
enum WhatsAppIPhone {
  static let adres = URL(string: "https://wa.kamelo.eu")!
  static let groep = "XXXXXXXXXX.eu.kamelo.melo.whatsapp"

  static func sleutel(_ naam: String) -> Data? {
    var uit: CFTypeRef?
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.whatsapp",
                            kSecAttrAccessGroup as String: groep, kSecAttrAccount as String: naam, kSecReturnData as String: true]
    return SecItemCopyMatching(q as CFDictionary, &uit) == errSecSuccess ? uit as? Data : nil
  }
  static func base64url(_ s: String) -> String {
    s.replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }

  /// Vraag ophalen, beantwoorden, terugsturen. Geeft het antwoord (voor de melding) of nil.
  static func beantwoord(id: String, toestel: String) async -> String? {
    guard let tRaw = sleutel("teken"), let kRaw = sleutel("kluis"),
          let t = try? P256.Signing.PrivateKey(rawRepresentation: tRaw), let k = try? P256.KeyAgreement.PrivateKey(rawRepresentation: kRaw)
    else { return nil }
    let s = URLSession(configuration: .ephemeral)
    let tijd = Int64(Date().timeIntervalSince1970 * 1000)
    guard let h = try? base64url(WhatsAppKluis.teken(Data("haal:\(id):\(toestel):\(tijd)".utf8), met: t)) else { return nil }
    var c = URLComponents(url: adres.appending(path: "iphone/vraag"), resolvingAgainstBaseURL: false)!
    c.queryItems = [.init(name: "id", value: id), .init(name: "toestel", value: toestel), .init(name: "tijd", value: String(tijd)), .init(name: "h", value: h)]
    guard let (d, a) = try? await s.data(from: c.url!), (a as? HTTPURLResponse)?.statusCode == 200,
          let env = try? JSONDecoder().decode(WhatsAppEnvelop.self, from: d), let v = try? WhatsAppKluis.vraag(env, met: k) else { return nil }
    // Geen antwoord (Apple Intelligence staat uit, of het lukte niet): toch terugmelden, met lege tekst. Dan wacht de server
    // niet 22 s op deze iPhone (kanaal.js WACHT_MS) maar gaat hij meteen verder (31 okt, iPhone 15 Pro zonder Apple Intelligence).
    let tekst = await antwoord(op: v)
    let body: [String: Any] = ["toestel": toestel, "tijd": Int64(Date().timeIntervalSince1970 * 1000), "id": id, "tekst": tekst ?? ""]
    guard let raw = try? JSONSerialization.data(withJSONObject: body), let hand = try? WhatsAppKluis.teken(raw, met: t) else { return nil }
    var r = URLRequest(url: adres.appending(path: "iphone/antwoord"))
    r.httpMethod = "POST"; r.httpBody = raw
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    r.setValue(hand, forHTTPHeaderField: "X-Handtekening")
    guard let (_, b) = try? await s.data(for: r), (b as? HTTPURLResponse)?.statusCode == 204, let tekst else { return nil }
    return tekst.hasPrefix("AGENDA:") ? "Afspraak klaargezet in WhatsApp" : tekst
  }

  /// Apple Intelligence op de iPhone, zoals op de Mac (melo-mac WhatsApp.swift): een afspraak als vaste structuur, anders
  /// een kort antwoord (hooguit ~500 tokens).
  static func antwoord(op v: WhatsAppVraag) async -> String? {
    guard case .available = SystemLanguageModel.default.availability else { return nil }
    let s = LanguageModelSession(instructions: v.instructies)
    if v.taak == "agenda" {
      guard let a = try? await s.respond(to: WhatsAppKluis.prompt(v), generating: WhatsAppAfspraak.self).content else { return nil }
      var veld: [String: String] = ["titel": a.titel, "start": a.tijd.isEmpty ? a.datum : "\(a.datum)T\(a.tijd)"]
      if !a.plek.isEmpty { veld["plek"] = a.plek }
      guard let d = try? JSONSerialization.data(withJSONObject: veld), let json = String(data: d, encoding: .utf8) else { return nil }
      return "AGENDA: " + json
    }
    guard let r = try? await s.respond(to: WhatsAppKluis.prompt(v), options: GenerationOptions(maximumResponseTokens: 500)) else { return nil }
    let t = r.content.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty ? nil : t
  }
}

@Generable struct WhatsAppAfspraak {
  @Guide(description: "Korte titel van de afspraak, zoals Tandarts of Verjaardag Sanne.") var titel: String
  @Guide(description: "De datum als JJJJ-MM-DD, uitgerekend met de lijst van komende dagen in je instructies.") var datum: String
  @Guide(description: "De tijd als HH:MM, of leeg als er geen tijd is genoemd.") var tijd: String
  @Guide(description: "Plaats of adres, alleen als de gebruiker die letterlijk noemt; anders leeg.") var plek: String
}
#endif

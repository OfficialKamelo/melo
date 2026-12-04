// Delete data (28 okt 2026). Een tester schreef in Discord: "you could add erase all data as well just to reassure that
// everything gets deleted if someone wants that". De maker: de knop heet gewoon "delete data" (Instellingen → Privacy).
// Eén tik haalt alles wat Melo over jou bewaart van deze Mac:
// - Over jou, gesprekken, mappen en de sleutel (Geheugen.vergeetAlles → Kluis.wis), en "Melo leert je kennen" terug naar aan;
// - taken (taken.kamelo) en alle meldingen van Melo, ook de geplande;
// - alles wat verder in de map van Melo staat (Kluis.map), behalve het lokale model (Modellen/: groot, niets over jou);
// - duimpjes (Oordeel.swift), voorstellen en "Wat Melo deed", rekeningen uit WhatsApp, de lijst van hernoemde facturen;
// - de WhatsApp-koppeling: wa.kamelo.eu hoort het (WhatsAppMac.ontkoppel) en de sleutels gaan uit de sleutelhanger;
// - de tokens van MCP-servers en van Outlook, Dropbox en GitHub in de sleutelhanger (eu.kamelo.melo.mcp en
//   eu.kamelo.melo.connector), en de MCP-servers in het geheugen (data-audit 5 nov, D-09: die bleven staan);
// - een vraag uit de browser die nog klaarligt (Brug), opnames en foto's in de tijdelijke map;
// - Chrome, Edge en Firefox los van Melo (Browsers.zet(false));
// - alle instellingen terug naar af. Blijven staan: Sparkle (SU…), welke AI Melo gebruikt (meloAI, hoort bij het model dat
//   blijft staan, anders moet je het opnieuw kiezen) en waar je in Instellingen bent (instOnderdeel).
// Er is geen kopie en geen account: wat hier weg is, is weg. Bestanden op je Mac die Melo hernoemde blijven zoals ze zijn.
// Toets: toets-wissen.sh (met -D WISTOETS: alleen de stukken hieronder die niets van de app nodig hebben, in een eigen map).
import Foundation
import Security

enum GegevensWissen {
  /// Sleutelhangerdiensten met tokens van Melo die bij Delete data weg moeten.
  static let diensten = ["eu.kamelo.melo.mcp", "eu.kamelo.melo.connector"]

  /// Alle items van een dienst weg, welk account ook. Per keer tot er niets meer staat (op macOS wist één SecItemDelete in de
  /// oude sleutelhanger niet altijd alles). Geeft terug hoeveel rondes er iets weg ging.
  @discardableResult static func wisSleutelhanger(dienst: String) -> Int {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst]
    var n = 0
    while n < 200, Sleutelkast.wis(q as CFDictionary) == errSecSuccess { n += 1 }
    return n
  }

  /// Deze instellingen blijven na Delete data staan.
  static func blijft(_ sleutel: String) -> Bool {
    sleutel.hasPrefix("SU") || ["meloAI", "instOnderdeel"].contains(sleutel)
  }

  /// Alles in de map van Melo weg, behalve het lokale model.
  static func leegMap(_ map: URL) {
    let fm = FileManager.default
    for url in (try? fm.contentsOfDirectory(at: map, includingPropertiesForKeys: nil)) ?? [] where url.lastPathComponent != "Modellen" {
      try? fm.removeItem(at: url)
    }
  }

  /// Opnames, foto's en bijlagen uit WhatsApp in de tijdelijke map. Alleen wat Melo daar zelf neerzette: buiten de zandbak
  /// (kamelo.eu-versie) delen andere apps die map.
  static func leegTijdelijk(_ map: URL) {
    let fm = FileManager.default
    for url in (try? fm.contentsOfDirectory(at: map, includingPropertiesForKeys: nil)) ?? [] {
      let n = url.lastPathComponent
      if n == "Melo-opname" || n == "Melo-foto" || n.hasPrefix("melo-") { try? fm.removeItem(at: url) }
    }
  }

  /// Alle instellingen van Melo terug naar af, per sleutel (dan zien @AppStorage en de schakelaars het meteen).
  static func zetInstellingenTerug(_ d: UserDefaults, domein: String) {
    for k in (d.persistentDomain(forName: domein) ?? [:]).keys where !blijft(k) { d.removeObject(forKey: k) }
  }
}

#if !WISTOETS
import UserNotifications

extension GegevensWissen {
  @MainActor static func wis(geheugen: Geheugen, browsers: Browsers) async {
#if MELO_WHATSAPP
    // Eerst: ontkoppelen heeft de sleutels en het toestel uit de instellingen nodig.
    await WhatsAppMac.gedeeld.wisAlles()
    WhatsAppZelf.gedeeld.wisAlles()
    Voorstellen.gedeeld.wisAlles()
#endif
    TakenLijst.gedeeld.wisAlles()
#if MELO_DIRECT
    MCP.gedeeld.wisAlles()   // servers en verbindingen uit het geheugen, mcp.kamelo weg (MCP.swift)
#endif
    for d in diensten { wisSleutelhanger(dienst: d) }
    let meldingen = UNUserNotificationCenter.current()
    meldingen.removeAllPendingNotificationRequests(); meldingen.removeAllDeliveredNotifications()
    Oordelen.gedeeld.wisAlles()
    Buitengeheugen.wis()   // wat eerder van buiten kwam (29 nov, Uitgang.swift)
    Facturen.gedeeld.wisAlles()
    Inlogkluis.gedeeld.wisAlles()   // de logins van webklusjes (Kluis.swift)
    GeldOpslag.gedeeld.wisAlles()   // de pagina Geld (14 nov)
    AbonnementOpslag.gedeeld.wisAlles()   // abonnementen uit je mail (audit 18 nov)
    Lessen.gedeeld.wisAlles()
    Voorkeuren.gedeeld.wisAlles()        // schrijfregels uit correcties (29 nov)
    KlaarKaarten.gedeeld.wisAlles()      // klaarstaande antwoorden (29 nov)
    SamenhangOpslag.gedeeld.wisAlles()   // kenmerken en verbanden voor de geheugenkaart (29 nov)
    UserDefaults.standard.removeObject(forKey: "vluchten.gevolgd")
    // Over jou, gesprekken, mappen en de sleutel; stuurt .meloVergeten, dan worden de gesprekken in het venster leeg.
    geheugen.vergeetAlles(ookKeuzes: true)
    leegMap(Kluis.map)
    if let vraag = Brug.bestand { try? FileManager.default.removeItem(at: vraag) }
    leegTijdelijk(FileManager.default.temporaryDirectory)
    if browsers.aan { browsers.zet(false) }
    if let id = Bundle.main.bundleIdentifier { zetInstellingenTerug(.standard, domein: id) }
  }
}
#endif

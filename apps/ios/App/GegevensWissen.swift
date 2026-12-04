// Gegevens wissen (28 okt 2026). Een tester in Discord: "Alle gesprekken wissen" wist alleen gesprekken, "you could add erase
// all data as well just to reassure that everything gets deleted". De maker: "delete data" gwn. Eén knop in Instellingen →
// Privacy haalt alles van jou van deze iPhone: gesprekken en mappen, Over jou, papieren, taken, voorstellen, duimpjes, de
// WhatsApp-koppeling (ook bij wa.kamelo.eu) en je instellingen. Daarna begint Melo opnieuw, met het welkomstscherm.
// Het kleine model blijft: daar staat niets van jou in, en het is groot. Hetzelfde op de Mac (GegevensWissen.swift).
import Foundation
import Security
import UserNotifications

enum GegevensWissen {
  /// Gepost na het wissen: het open gesprek (Chat.swift) gaat dan ook leeg.
  static let gewist = Notification.Name("meloGegevensGewist")

  /// Na Face ID / Touch ID. `false` als je het ontgrendelen afbreekt; dan is er niets gewist.
  @MainActor static func alles() async -> Bool {
    guard await Geheugen.ontgrendel(L("Om alles te wissen wat Melo van je bewaart.", "To delete everything Melo keeps about you.", "Um alles zu löschen, was Melo über dich speichert.")) else { return false }
#if MELO_WHATSAPP
    // Altijd, ook als de koppeling nog op de bevestigcode wacht (data-audit 5 nov, D-09).
    await WhatsApp.gedeeld.wisAlles()
#endif
    // De koppelingen (Microsoft, Dropbox, GitHub): hun sleutels staan in de sleutelhanger, niet in UserDefaults (D-09).
    for p in [Sleutelhanger.Plek.microsoft, .dropbox, .github, .google, .icloud] { Sleutelhanger.wis(p) }
    Patronen.gedeeld.wis()   // je ritme (18 nov, Gedeeld/Patronen.swift)
    Automatiseren.gedeeld.wis()   // welke klussen je vaak vroeg (29 nov)
    NieuwsKijk.wis()   // je interesses en je nieuws (29 nov)
    Inlogkluis.gedeeld.wisAlles()   // de kluis van de browser (stap 12-ios)
    for site in Webklusjes.gedeeld.sessies.sites { await Webklusjes.gedeeld.sessies.vergeet(site) }   // profielen per site
    Betaalkaart.wis()   // je kaart (kaart-betalen-ios) en het label
    Bewaard.gedeeld.wisAlles()
    Geheugen.gedeeld.wisZonderVragen()
    Papieren.gedeeld.wisAlles()
    TakenLijst.gedeeld.wisAlles()
    Voorstellen.gedeeld.wisAlles()
    Proactief.wisAlles()   // plek, dagstart, regen en gevolgde vluchten (8 nov)
    MailVoorstellen.gedeeld.wisAlles()
    Meteen.vergeet()   // wat Melo meteen zette, om terug te draaien (id's)
    Oordelen.gedeeld.wisAlles()
    Lessen.gedeeld.wisAlles()
    Voorkeuren.gedeeld.wisAlles()        // schrijfregels uit correcties (29 nov)
    KlaarKaarten.gedeeld.wisAlles()      // klaarstaande antwoorden (29 nov)
    SamenhangOpslag.gedeeld.wisAlles()   // kenmerken en verbanden voor de geheugenkaart (29 nov)
    // Audit 18 nov: ook wat er sinds 28 okt bij kwam. Je bankafschriften, pakketten, abonnementen, rekeningen uit je mail,
    // het takenlog en waar Melo mee bezig is.
    GeldOpslag.gedeeld.wisAlles()
    Pakketten.gedeeld.wis()
    AbonnementOpslag.gedeeld.wisAlles()
    VondstenBewaar.gedeeld.wisAlles()
    TaakLog.wis()
    MuseKluis.wisAlles()   // Muse-functies (28 nov): geschiedenis, ideeën, feed, doelen
    Buitengeheugen.wis()   // wat eerder van buiten kwam (29 nov, Uitgang.swift)
    try? FileManager.default.removeItem(at: MeeBezigOpslag.standaard.url)
    // Het takenjournaal (Melo/taken.sqlite) staat open bij de tafel en bij reserveren: leegmaken, niet het bestand weghalen.
    try? TafelRoute.journaal?.wisAlles()
    try? SiteReservering.journaal?.wisAlles()
    if TafelRoute.journaal == nil, SiteReservering.journaal == nil, let j = try? Taakjournaal() { try? j.wisAlles() }
    let meldingen = UNUserNotificationCenter.current()
    meldingen.removeAllPendingNotificationRequests(); meldingen.removeAllDeliveredNotifications()
    // Opnames en bijlagen die even zijn gekopieerd om te lezen.
    let tmp = FileManager.default.temporaryDirectory
    for u in (try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: u) }
    // Instellingen terug naar af. Alleen "het model was hier al eens klaar" blijft, want het model blijft ook.
    let model = KleinModel.ooitGeladen
    if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
    KleinModel.ooitGeladen = model
    UserDefaults.standard.set(true, forKey: nagekekenNaam)
    // De recente emoji van het toetsenbord staan in zijn eigen UserDefaults (Toetsenbord/EmojiVlak.swift). Zonder app-groep
    // kan de app daar niet bij; ze gaan weg als je het toetsenbord of Melo verwijdert.
    NotificationCenter.default.post(name: gewist, object: nil)
    return true
  }

  /// De sleutelhanger blijft staan als je Melo verwijdert (D-09). Wie Melo opnieuw installeert, zag anders Dropbox en GitHub
  /// meteen als verbonden, met de sleutels van vroeger. De eerste start na installeren haalt daarom alles van Melo uit de
  /// sleutelhanger. Een update is geen nieuwe installatie: dan staat er al iets van Melo op de iPhone, en blijft alles staan.
  nonisolated static let nagekekenNaam = "sleutelhangerNagekeken"
  static func naInstalleren() {
    let d = UserDefaults.standard
    let diensten = ["eu.kamelo.melo.connector", "eu.kamelo.melo.whatsapp"]
    let stand = Herinstallatie.sleutelStand(diensten: diensten) { dienst in
      Sleutelkast.kopieer([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecMatchLimit as String: kSecMatchLimitOne] as CFDictionary, nil)
    }
    let steun = Herinstallatie.inhoud(van: URL.applicationSupportDirectory.path)
    let sporen = steun.map { !$0.isEmpty || d.object(forKey: "welkomGezien") != nil || d.string(forKey: "whatsappToestel") != nil }
    let b = Herinstallatie.besluit(nagekeken: d.bool(forKey: nagekekenNaam), sleutels: stand, sporen: sporen)
    if b.onthoud { d.set(true, forKey: nagekekenNaam) }
    guard b.wis else { return }
    print("[Wissen] nieuwe installatie: oude sleutels uit de sleutelhanger")
    Sleutelkast.wis([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.connector"] as CFDictionary)
#if MELO_WHATSAPP
    WhatsApp.wisSleutelsNaInstalleren()
#else
    Sleutelkast.wis([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.whatsapp"] as CFDictionary)
#endif
  }
}

// Denkplek in de app (28 nov 2026): de lijnen, de sleutels en wat het gesprek laat zien. De keuze zelf staat in Denkplek.swift
// (DenkplekKeuze); hier wordt hij aangesloten op de takenmotor (TaakmotorGemma.gekozenModel) en op Instellingen › Waar Melo denkt.
// Sleutels (je eigen Tinfoil-sleutel, de sleutel van je eigen server) staan in de Sleutelhanger via Sleutelkast: in een toets
// (MELO_ZONDER_VENSTER) alleen in het geheugen.
import Foundation
import Tinfoil
import Security
import SwiftUI

enum DenkplekSleutels {
  static let dienst = "eu.kamelo.melo.denkplek"
  static let tinfoil = "tinfoil", server = "server"
  /// Per profiel een eigen sleutel (Profielen.swift); het hoofdprofiel houdt de oude naam.
  static var voor: String {
#if os(macOS)
    Profielen.huidig.map { $0 == MeloProfiel.hoofdID ? "" : $0 + "." } ?? "_dicht."
#else
    ""   // de iPhone kent geen profielen
#endif
  }

  static func lees(_ naam: String) -> String? {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: voor + naam,
                            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne, kSecUseDataProtectionKeychain as String: true]
    var uit: CFTypeRef?
    guard Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data else { return nil }
    return String(data: d, encoding: .utf8).flatMap { $0.isEmpty ? nil : $0 }
  }

  static func zet(_ naam: String, _ waarde: String?) {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: voor + naam,
                            kSecUseDataProtectionKeychain as String: true]
    Sleutelkast.wis(q as CFDictionary)
    guard let w = waarde?.trimmingCharacters(in: .whitespacesAndNewlines), !w.isEmpty else { return }
    var n = q
    n[kSecValueData as String] = Data(w.utf8)
    n[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    Sleutelkast.voegToe(n as CFDictionary)
  }
}

/// Wat het gesprek over de kluis weet: de laatste controle (voor het label) en een zin die Melo nog moet zeggen.
@MainActor final class DenkplekStand: ObservableObject {
  static let gedeeld = DenkplekStand()
  @Published var bewijs: KluisBewijs?
  @Published var mislukt = false
  @Published var bewijsOpen = false
}

enum DenkplekLijnen {
  /// Een oudere uitkomst die later op de hoofdthread aankomt, overschrijft een nieuwere niet (review 2 dec).
  private static let volgorde = KluisVolgorde()
  private static let zie: @Sendable (KluisBewijs?) -> Void = { b in
    let nr = volgorde.nummer()
    Task { @MainActor in
      guard volgorde.mag(nr) else { return }
      if let b, b.geslaagd { DenkplekStand.gedeeld.bewijs = b; DenkplekStand.gedeeld.mislukt = false }
      else { DenkplekStand.gedeeld.mislukt = true }
    }
  }

  /// Melo Kluis via de relay, met het zoekbewijs van Pro (WhatsApp.swift bewaart het).
  /// Hoe Melo de kluis controleert (2 dec 2026). Tot nu: één vastgepinde meting (29 nov, pen test). Maar Tinfoil brengt de
  /// router elke paar dagen opnieuw uit (v0.0.179 op 18 nov, v0.0.180 op 1 dec 01:04 UTC), en elke keer weigerde elke
  /// uitgebrachte Melo de kluis tot er een nieuwe bouw door App Review was (TestFlight 61 sinds 1 dec: "kan de kluis niet
  /// bereiken"). Nu: de SDK controleert de hardware (AMD SEV-SNP) en dat de kluis precies een ondertekende, openbare release
  /// van tinfoilsh/confidential-model-router draait (Sigstore; de SDK legt die router zelf vast). Een nieuwe release van Tinfoil
  /// werkt dan meteen. kluisPin (v0.0.180, digest 65f1c21a…e4d8) blijft voor -kluisPinProef: een verkeerde pin moet falen.
  static let kluisPin = VerifiedFacts.Measurement(type: "https://tinfoil.sh/predicate/sev-snp-guest/v2",
                                                  registers: ["2a8af52703c0a03a77224f525f6bb2d265c67086a094571729b15bc188b85e48bd4f4c1311fff75efea15bcc5efaaa6c"])
  /// Zonder bewijs of met 401: eerst een vers bewijs uit je abonnement of de TestFlight-proef (KluisToegang.zorg, één tegelijk)
  /// en één keer opnieuw (review 2 dec).
  static let kluis = KluisLijnTinfoil(.relay(token: { Zoekbewijs.waarde }), vernieuwBewijs: { _ = await KluisToegang.zorg(dwing: true) }, gezien: zie)
  /// Je eigen Tinfoil-sleutel, rechtstreeks.
  static let eigen = KluisLijnTinfoil(.eigen(sleutel: { DenkplekSleutels.lees(DenkplekSleutels.tinfoil) }), gezien: zie)

  /// De verbinding warm houden (2 dec): bij de start en als de app naar voren komt, en daarna stil vers (KluisLijnTinfoil.houdWarm).
  static func houdWarm() {
    guard AltijdKluis.aan else { return }
    switch DenkplekKeuze.huidig {
    case .eigenTinfoil: eigen.houdWarm()
    case .eigenServer: break
    case .meloKluis, .toestel: kluis.houdWarm()
    }
  }

  /// Je eigen server, als die gekozen is.
  static func server(_ plek: Denkplek) -> EigenServer? {
    guard case .eigenServer(let adres, _) = plek else { return nil }
    return EigenServer(adres: adres, sleutel: DenkplekSleutels.lees(DenkplekSleutels.server))
  }

  /// Eén antwoord via de gekozen route (Melo Cloud, je eigen Tinfoil-sleutel of je eigen server), voor elke plek die tekst
  /// laat maken. `getypt`: wat de gebruiker typte (daarop kiest Melo het model); `eerder`: het gesprek met echte rollen.
  static func antwoord(systeem: String, vraag: String, getypt: String? = nil, eerder: [ChatBericht] = [], beelden: [Data] = [], temperatuur: Double = 0.6) async throws -> String {
    let plek = DenkplekKeuze.huidig
    return try await AltijdKluis.antwoord(route: plek, systeem: systeem, vraag: vraag, getypt: getypt, eerder: eerder, beelden: beelden,
                                          kluis: kluis, eigen: eigen, server: server(plek), temperatuur: temperatuur)
  }

  /// Heeft deze Mac Melo Pro? (het zoekbewijs van wa.kamelo.eu)
  static var pro: Bool { Zoekbewijs.waarde != nil }

  /// Melo Cloud bij het starten (2 dec, KluisToegang.swift): StoreKit en de relay als bron, de haak voor de kluislijn, luisteren
  /// naar aankopen en meteen een bewijs halen (abonnement, anders de TestFlight-proef). De kluislijn vraagt zelf een vers bewijs
  /// bij geen bewijs of een 401 (DenkplekLijnen.kluis, vernieuwBewijs). Op de iPhone in App.init, op de Mac in
  /// MeloDelegate, na Zoekbewijs.profiel en verhuis. Eén keer.
  @MainActor static func startToegang() {
    guard luisteraar == nil else { return }
    KluisToegang.bronnen = KluisToegang.echt
    // Waarom er geen bewijs is (proef vol of voorbij) voor een eerlijke zin bij een 401 (KluisWeigering.van).
    KluisWeigering.proefReden = { Zoekbewijs.proefReden }
    luisteraar = KluisToegang.luister()
    Task { _ = await KluisToegang.zorg() }
  }
  @MainActor private static var luisteraar: Task<Void, Never>?

  /// Het model achter de takenmotor voor de gekozen denkplek. `toestel` = het model dat nu op deze Mac klaarstaat.
  /// Zonder Pro en zonder eigen keuze: gewoon het toestel (Melo zegt één keer waarom, via de weigering geenPro).
  static func model(toestel: @escaping TaakModel) -> TaakModel {
    let plek = DenkplekKeuze.huidig
    return DenkplekModel.maak(plek, kluis: kluis, eigen: eigen, server: server(plek), toestel: toestel,
                              meld: { DenkplekMelder.gedeeld.meld($0, eenKeer: $0 == KluisWeigering.geenPro.zin) })
  }
}

extension KluisToegangStand {
  /// Wat de kluislijn ervan maakt: nil als er een bewijs is, anders de reden die de gebruiker ziet (2 dec).
  var weigering: KluisWeigering? {
    switch self {
    case .ok: nil
    case .proefVol: .proefVol
    case .proefVoorbij: .proefVoorbij
    case .onbereikbaar: .onbereikbaar
    case .geenAbonnement, .geweigerd: .geenPro
    }
  }
}

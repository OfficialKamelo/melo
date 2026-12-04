// De echte plek voor de lijsten van de Muse-functies op de iPhone (28 nov 2026): Application Support/Lijsten/<naam>.json met
// bestandsbescherming (.complete: versleuteld zolang de iPhone op slot is) en niet in de back-up (Opslag.swift). Op slot:
// niets schrijven. Gegevens wissen haalt ze weg (GegevensWissen.swift). Op de Mac: KluisLijst met de sleutel van Over jou.
import Foundation
import Security

extension Bewaarplek where T: Sendable {   // assumeIsolated geeft de lijst terug over de grens: alleen Sendable
  @MainActor static func opslag(_ naam: String) -> Bewaarplek<T> {
    let url = Opslag.lijsten.appending(path: naam + ".json")
    return Bewaarplek(lees: {
      MainActor.assumeIsolated {
        let (l, stand) = Opslag.lees(T.self, uit: url)
        return stand == .opSlot ? nil : l
      }
    }, schrijf: { l in MainActor.assumeIsolated { Opslag.schrijf(l, naar: url) } })
  }
}

enum MuseKluis {
  static let namen = ["muse-geschiedenis", "muse-ideeen", "muse-stand", "muse-doelen"]
  @MainActor static func start() {
    GoedkeuringLog.gedeeld.plek = .opslag("muse-geschiedenis")
    IdeeVoorkeuren.gedeeld.plek = .opslag("muse-ideeen")
    MuseStand.gedeeld.plek = .opslag("muse-stand")
    DoelenLijst.gedeeld.plek = .opslag("muse-doelen")
    DoelenLijst.gedeeld.naWijziging = { DoelMeldingen.plan($0) }
    Task { @MainActor in try? await Task.sleep(for: .seconds(5)); await KrantMaker.maakAlsHetTijdIs() }   // de ochtendkrant, als hij aan staat
  }
  /// Gegevens wissen: de bestanden weg, en leeg in het geheugen.
  @MainActor static func wisAlles() {
    for n in namen + ["rekeningen"] { Opslag.wis(Opslag.lijsten.appending(path: n + ".json")) }
    DoelMeldingen.plan([])
    start()
  }
}

// MARK: - Buitengeheugen (29 nov 2026, Uitgang.swift)

extension Buitengeheugen.Opslag {
  /// Application Support/Lijsten/buitengeheugen.json: alleen HMAC's, soort en tijd, versleuteld zolang de iPhone op slot is,
  /// niet in de back-up. Het zout staat in de Sleutelhanger van deze iPhone (geen iCloud). Gegevens wissen: Buitengeheugen.wis().
  @MainActor static var iphone: Buitengeheugen.Opslag {
    let url = Opslag.lijsten.appending(path: "buitengeheugen.json")
    return Buitengeheugen.Opslag(lees: { try? Data(contentsOf: url) },
                                 schrijf: { if !Droog.aan { try? $0.write(to: url, options: [.atomic, .completeFileProtection]) } },   // proef: niets op schijf
                                 zout: { BuitenZout.haal() })
  }
}

/// Het zout van het Buitengeheugen: 32 willekeurige bytes, één keer gemaakt, alleen op dit toestel.
enum BuitenZout {
  static let dienst = "eu.kamelo.melo.buitengeheugen"
  static func haal() -> Data? {
    let basis: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: "zout",
                                kSecAttrSynchronizable as String: false]
    var q = basis; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
    var uit: CFTypeRef?
    if Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data, d.count == 32 { return d }
    var nieuw = Data(count: 32)
    guard nieuw.withUnsafeMutableBytes({ SecRandomCopyBytes(kSecRandomDefault, 32, $0.baseAddress!) }) == errSecSuccess else { return nil }
    var add = basis; add[kSecValueData as String] = nieuw; add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return Sleutelkast.voegToe(add as CFDictionary) == errSecSuccess ? nieuw : nil
  }
}

// MARK: - Rekeningcheck (28 nov 2026, nep-rekening)

extension Rekeningcheck.Opslag {
  /// Application Support/Lijsten/rekeningen.json, versleuteld zolang de iPhone op slot is, niet in de back-up. Gegevens wissen
  /// haalt hem weg (MuseKluis.wisAlles).
  @MainActor static var iphone: Rekeningcheck.Opslag {   // Opslag.lijsten hoort bij de main actor (Swift 6); de closures houden alleen de url vast
    let url = Opslag.lijsten.appending(path: "rekeningen.json")
    return Rekeningcheck.Opslag(lees: { try? Data(contentsOf: url) },
                                schrijf: { if !Droog.aan { try? $0.write(to: url, options: [.atomic, .completeFileProtection]) } })   // proef: je rekeningen blijven
  }
}

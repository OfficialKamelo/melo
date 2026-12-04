// Eén plek voor de Sleutelhanger (17 nov 2026). Een toets (toets-connectors e.a.) las en schreef via Connectors.swift de echte
// dienst "eu.kamelo.melo.connector": om 12:33 vroeg macOS de maker om zijn echte sleutels. Nu gaat elke SecItem-aanroep van Melo
// hierlangs. In een toets (gebouwd met -D MELO_TOETS, TOETS of WISTOETS, een swiftc-programma zonder bundel-id, of met
// MELO_ZONDER_VENSTER) raakt niets de echte Sleutelhanger: alles staat dan in het geheugen van de toets, en `diensten` houdt
// bij welke diensten er gebruikt zijn (voor de wachter in harnas/basis/toets-betrouwbaar.sh).
// Zelfde bestand in melo-ios (Gedeeld/Sleutelkast.swift) en melo-mac. Alleen de Notification Service Extension van WhatsApp
// (melo-ios WhatsAppNSE) heeft zijn eigen aanroep: die bouwt geen toets.
import Foundation
import Security

enum Sleutelkast {
  /// Een toets: nooit de echte Sleutelhanger.
  static let inToets: Bool = {
#if MELO_TOETS || TOETS || WISTOETS
    return true
#else
    return Bundle.main.bundleIdentifier == nil || ProcessInfo.processInfo.environment["MELO_ZONDER_VENSTER"] != nil
#endif
  }()

  private static let slot = NSLock()
  nonisolated(unsafe) private static var geheugen: [String: [String: Data]] = [:]   // dienst → account → waarde
  nonisolated(unsafe) private static var _diensten: [String] = []
  nonisolated(unsafe) private static var _echt = 0
  /// Welke diensten een toets gebruikte (in het geheugen), in volgorde.
  static var diensten: [String] { slot.withLock { _diensten } }
  /// Hoe vaak de echte Sleutelhanger is aangeroepen. In een toets altijd 0.
  static var echt: Int { slot.withLock { _echt } }

  static func kopieer(_ q: CFDictionary, _ uit: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    guard inToets else { slot.withLock { _echt += 1 }; return SecItemCopyMatching(q, uit) }
    let v = vraag(q)
    let treffers = slot.withLock { () -> [(String, Data)] in
      _diensten.append(v.dienst)
      return (geheugen[v.dienst] ?? [:]).filter { v.account == nil || $0.key == v.account }.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
    guard let eerste = treffers.first else { return errSecItemNotFound }
    let alle = (v.d[kSecMatchLimit as String] as? String) == (kSecMatchLimitAll as String)
    let data = v.d[kSecReturnData as String] as? Bool == true, attr = v.d[kSecReturnAttributes as String] as? Bool == true
    func een(_ t: (String, Data)) -> Any {
      if attr { var a: [String: Any] = [kSecAttrService as String: v.dienst, kSecAttrAccount as String: t.0]; if data { a[kSecValueData as String] = t.1 }; return a }
      return t.1
    }
    if let uit, data || attr { uit.pointee = (alle ? treffers.map(een) : een(eerste)) as CFTypeRef }
    return errSecSuccess
  }

  @discardableResult static func voegToe(_ q: CFDictionary, _ uit: UnsafeMutablePointer<CFTypeRef?>? = nil) -> OSStatus {
    guard inToets else { slot.withLock { _echt += 1 }; return SecItemAdd(q, uit) }
    let v = vraag(q)
    return slot.withLock {
      _diensten.append(v.dienst)
      let acc = v.account ?? ""
      if geheugen[v.dienst]?[acc] != nil { return errSecDuplicateItem }
      geheugen[v.dienst, default: [:]][acc] = v.d[kSecValueData as String] as? Data ?? Data()
      return errSecSuccess
    }
  }

  @discardableResult static func werkBij(_ q: CFDictionary, _ nieuw: CFDictionary) -> OSStatus {
    guard inToets else { slot.withLock { _echt += 1 }; return SecItemUpdate(q, nieuw) }
    let v = vraag(q), n = (nieuw as NSDictionary) as? [String: Any] ?? [:]
    return slot.withLock {
      _diensten.append(v.dienst)
      let accs = (geheugen[v.dienst] ?? [:]).keys.filter { v.account == nil || $0 == v.account }
      guard !accs.isEmpty else { return errSecItemNotFound }
      if let d = n[kSecValueData as String] as? Data { for a in accs { geheugen[v.dienst]?[a] = d } }
      return errSecSuccess
    }
  }

  @discardableResult static func wis(_ q: CFDictionary) -> OSStatus {
    guard inToets else { slot.withLock { _echt += 1 }; return SecItemDelete(q) }
    let v = vraag(q)
    return slot.withLock {
      _diensten.append(v.dienst)
      let accs = (geheugen[v.dienst] ?? [:]).keys.filter { v.account == nil || $0 == v.account }
      guard !accs.isEmpty else { return errSecItemNotFound }
      for a in accs { geheugen[v.dienst]?[a] = nil }
      return errSecSuccess
    }
  }

  /// Op de Mac: geen venster van de oude Sleutelhanger. In een toets gebeurt er niets met de Sleutelhanger, dus ook dit niet.
  static func zonderVraag(_ doe: () -> OSStatus) -> OSStatus {
#if os(macOS)
    guard !inToets else { return doe() }
    SecKeychainSetUserInteractionAllowed(false)
    defer { SecKeychainSetUserInteractionAllowed(true) }
#endif
    return doe()
  }

  private static func vraag(_ q: CFDictionary) -> (d: [String: Any], dienst: String, account: String?) {
    let d = (q as NSDictionary) as? [String: Any] ?? [:]
    return (d, d[kSecAttrService as String] as? String ?? "", d[kSecAttrAccount as String] as? String)
  }
}

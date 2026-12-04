// Melo Plus op de Mac (22 okt 2026): nog niet te koop. Taken zitten in Plus (22 okt), net als mailen en zoeken met Brave
// (Zoeken.swift); die wachten op de Mac tot Plus er is. Plus komt hier met StoreKit 2, met dezelfde producten als de iPhone
// (eu.kamelo.melo.plus.maand en .jaar, App/Plus.swift in melo-ios). Zelfde bundel-ID, dus een abonnement van de iPhone telt
// dan ook op de Mac. Tot dan staat Plus uit: Melo noemt een taak eerlijk een Plus-ding en doet verder niets.
// Proef (alleen DEBUG, App Store 2.5.19): `-plus` doet alsof Plus loopt.
import SwiftUI

@MainActor final class Plus: ObservableObject {
  static let gedeeld = Plus()
  @Published private(set) var actief = false

  private init() { ververs() }

  func ververs() {
#if DEBUG
    actief = CommandLine.arguments.contains("-plus")
#endif
  }
}

extension ProGrens {
  /// Telt als Pro voor de grenzen (ProGrens.swift, 17 nov). Op de Mac is Pro nog niet te koop: dan geen grens, net als de
  /// iPhone zonder MELO_PLUS. Zodra Plus hier StoreKit krijgt: `!Plus.teKoop || Plus.gedeeld.actief`.
  @MainActor static var nu: Bool { true }
}

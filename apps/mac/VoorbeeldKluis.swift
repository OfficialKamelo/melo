// Alleen voor de plaatjes (voorbeeld.sh, -D VOORBEELD): swiftc kan het pakket Tinfoil niet laden, dus hier een nepversie van
// KluisLijnTinfoil met dezelfde vorm. Zit niet in Melo.app (staat niet in project.yml).
#if VOORBEELD
import Foundation

final class KluisLijnTinfoil: KluisLijn, @unchecked Sendable {
  enum Soort: Sendable { case relay(token: @Sendable () -> String?), eigen(sleutel: @Sendable () -> String?) }
  let soort: Soort
  private let gezien: @Sendable (KluisBewijs?) -> Void
  init(_ soort: Soort, gezien: @escaping @Sendable (KluisBewijs?) -> Void = { _ in }) { self.soort = soort; self.gezien = gezien }
  func vergeet() async {}
  func controleer() async throws -> KluisBewijs { let b = KluisBewijs.voorbeeld; gezien(b); return b }
  func vraag(_ berichten: [ChatBericht], model: String, maxTokens: Int) async throws -> String { "" }
}

extension KluisBewijs {
  /// Zoals de echte controle van 28 nov (router-0.tinfoil.sh), voor de plaatjes.
  static var voorbeeld: KluisBewijs {
    KluisBewijs(gecontroleerd: Date().addingTimeInterval(-120), geslaagd: true,
                vingerafdruk: "eb59905fbbb06279c2e41d07a9b3f58e6d21c09a4f7713be52d08c", gelijkAanPin: true,
                kluis: "router-0.tinfoil.sh", code: "tinfoilsh/confidential-model-router v0.0.179")
  }
}
#endif

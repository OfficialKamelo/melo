// De echte plek voor de lijsten van de Muse-functies (28 nov 2026): versleuteld in Kluis.map met de sleutel van Over jou
// (KluisLijst, AES-GCM, alleen voor jou te openen). MeloApp.init roept start() aan na Profielen.start(), zodat elk profiel
// zijn eigen map heeft. Vergeet alles wist de bestanden (Kluis.wis: alles met .kamelo) en de lijsten in het geheugen.
import Foundation

extension Bewaarplek {
  static func kluis(_ naam: String) -> Bewaarplek<T> {
    let doos = MuseDoos(KluisLijst<T>(naam: naam))
    return Bewaarplek(lees: {
      if let l = doos.waarde.lees() { return l }
      return doos.waarde.opSlot ? nil : []
    }, schrijf: { doos.waarde.schrijf($0) })
  }
}

enum MuseKluis {
  @MainActor static func start() {
    GoedkeuringLog.gedeeld.plek = .kluis("geschiedenis.kamelo")
    IdeeVoorkeuren.gedeeld.plek = .kluis("ideeen.kamelo")
    MuseStand.gedeeld.plek = .kluis("muse.kamelo")
    DoelenLijst.gedeeld.plek = .kluis("doelen.kamelo")
    DoelenLijst.gedeeld.naWijziging = { DoelMeldingen.plan($0) }
    NotificationCenter.default.addObserver(forName: .meloVergeten, object: nil, queue: .main) { _ in
      MainActor.assumeIsolated { vergeet() }
    }
  }
  /// Vergeet alles: de bestanden zijn al weg; ook niets meer in het geheugen.
  @MainActor static func vergeet() {
    GoedkeuringLog.gedeeld.plek = .kluis("geschiedenis.kamelo")
    IdeeVoorkeuren.gedeeld.plek = .kluis("ideeen.kamelo")
    MuseStand.gedeeld.plek = .kluis("muse.kamelo")
    DoelenLijst.gedeeld.plek = .kluis("doelen.kamelo")
    DoelMeldingen.plan([])   // Vergeet alles: ook geen check-ins meer
  }
}

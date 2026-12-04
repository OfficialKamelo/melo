// Koppelingen › een koppeling › Rechten (28 nov 2026, Muse-functies stap 10): wat Melo hier mag. Lezen is de schakelaar
// "Melo gebruikt …" (apps van Apple) of gekoppeld zijn (diensten); Maken en Versturen of wijzigen zijn eigen schakelaars en de
// poort dwingt ze af (Poort.swift, Rechten), ook als je op een kaart tikt.
import SwiftUI

extension MacConnector {
  /// De dienst zoals de poort hem kent (Handeling.dienst). Nil: hier verandert Melo niets (alleen lezen of zoeken).
  var rechtDienst: String? {
    switch self {
    case .mail: "mail"
    case .outlook: "outlook"
    case .agenda, .outlookAgenda: "agenda"
    case .herinneringen: "herinneringen"
    case .onedrive: "onedrive"
    case .dropbox: "dropbox"
    case .github: "github"
    case .todo: "todo"
    case .whatsapp: "whatsapp"
    case .notities: "notities"
    default: nil
    }
  }
}

struct RechtenSectie: View {
  let c: MacConnector
  let lezen: Bool
  @State private var stand: [Recht: Bool] = [:]
  var body: some View {
    if let d = c.rechtDienst {
      Section {
        InstRij(titel: L("Lezen", "Read", "Lesen"), uitleg: lezen ? L("Aan zolang Melo deze koppeling gebruikt.", "On while Melo uses this connection.", "An, solange Melo diese Verbindung nutzt.")
                                                         : L("Uit: Melo gebruikt deze koppeling niet.", "Off: Melo doesn't use this connection.", "Aus: Melo nutzt diese Verbindung nicht.")) {
          InstStand(tekst: lezen ? L("Aan", "On", "An") : L("Uit", "Off", "Aus"))
        }
        ForEach(Recht.allCases, id: \.self) { r in
          Toggle(isOn: Binding(get: { stand[r] ?? Rechten.mag(r, d) }, set: { Rechten.zet(r, d, $0); stand[r] = $0 })) {
            Text(Rechten.naam(r))
            Text(Rechten.uitleg(r)).font(.system(size: 12)).foregroundStyle(.secondary)
          }
          .toggleStyle(RijSchakel())
        }
      } header: { Text(L("Rechten", "Permissions", "Rechte")) }
    }
  }
}

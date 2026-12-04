// Alleen voor toets-sneltoets.sh (2 dec 2026): DenkplekScherm.swift leunt op DenkplekApp.swift, dat Tinfoil importeert en met
// swiftc niet bouwt. App.swift toont InstDenkplek() (Instellingen › AI) en DenkplekChip() (boven de chat); hier lege views,
// want de sneltoets en het vraagvenster raken die niet. DenkplekSleutels leest hier nooit de sleutelhanger: altijd geen sleutel. Niet in de app (project.yml neemt toets-*.swift niet mee).
import SwiftUI

struct InstDenkplek: View { var body: some View { EmptyView() } }
struct DenkplekChip: View { var body: some View { EmptyView() } }

enum DenkplekSleutels {
  static let dienst = "eu.kamelo.melo.denkplek.toets"
  static let tinfoil = "tinfoil", server = "server"
  static func lees(_ naam: String) -> String? { nil }
  static func zet(_ naam: String, _ waarde: String?) {}
}

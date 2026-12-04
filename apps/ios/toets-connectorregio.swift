// Toets van ConnectorRegio (17 nov 2026, Gedeeld/ConnectorRegio.swift): per land de volgorde, onbekend land = standaard,
// de eerste zes boven Meer, en niets verdwijnt of komt erbij. Draai: sh toets-connectorregio.sh
import Foundation
import SwiftUI

/// Zoals toets-connectors.swift: Connectors.swift tekent met Color(hex:) uit MeloGezicht.swift.
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
  if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
}

@main struct ToetsConnectorRegio {
  @MainActor static func main() {
    check(Sleutelkast.inToets, "Sleutelkast in toetsstand: geen echte Sleutelhanger")
    // Land → tabel.
    for (c, r) in [("NL", ConnectorRegio.nl), ("nl", .nl), ("BE", .be), ("DE", .de), ("GB", .uk), ("UK", .uk), ("FR", .standaard), ("US", .standaard), ("", .standaard)] {
      check(ConnectorRegio.van(c) == r, "land \(c.isEmpty ? "(leeg)" : c) → \(r)", "\(ConnectorRegio.van(c))")
    }
    check(ConnectorRegio.van(nil) == .standaard, "geen land → standaard")

    // Het land dat je koos (sleutel van onboarding-taal) gaat voor het land van het apparaat.
    let d = UserDefaults.standard, oud = d.string(forKey: ConnectorRegio.landSleutel)
    d.set("DE", forKey: ConnectorRegio.landSleutel); check(ConnectorRegio.nu == .de, "gekozen land DE → tabel DE")
    d.set("BE", forKey: ConnectorRegio.landSleutel); check(ConnectorRegio.nu == .be, "gekozen land BE → tabel BE")
    d.set("JP", forKey: ConnectorRegio.landSleutel); check(ConnectorRegio.nu == .standaard, "gekozen land JP → standaard")
    if let oud { d.set(oud, forKey: ConnectorRegio.landSleutel) } else { d.removeObject(forKey: ConnectorRegio.landSleutel) }

    // Alleen sleutels die in een bouw bestaan (iPhone: ConnectorDienst + ToestelConnector, Mac: MacConnector).
    let iphoneToestel = ["agenda", "herinneringen", "contacten", "fotos", "bestanden", "pakketten", "kaarten", "muziek", "notities", "opdrachten", "weer", "woning", "zoeken", "gezondheid"]
    let mac = ["agenda", "herinneringen", "contacten", "fotos", "kaarten", "muziek", "notities", "opdrachten", "weer", "mail", "safari", "browsers", "zoeken", "whatsapp",
               "outlook", "outlookAgenda", "googleAgenda", "googleDrive", "onedrive", "todo", "dropbox", "github", "ns"]
    let bekend = Set(ConnectorDienst.allCases.map(\.regioSleutel) + iphoneToestel + mac)
    for r in ConnectorRegio.allCases {
      let v = r.volgorde
      check(Set(v).count == v.count, "\(r): geen dubbele")
      let vreemd = v.filter { !bekend.contains($0) }
      check(vreemd.isEmpty, "\(r): alleen gebouwde connectors", "\(vreemd)")
    }

    // iPhone, scherm Connectors (ConnectorDienst.rijen zonder de klaar-filter): de eerste zes per land.
    let rijen = ConnectorDienst.allCases.filter { $0 != .agenda }
    func boven(_ r: ConnectorRegio) -> [String] { r.verdeel(rijen, sleutel: \.regioSleutel).boven.map(\.rawValue) }
    check(boven(.nl) == ["outlook", "gmail", "icloud", "googleAgenda", "ns", "todo"], "NL: mail, agenda, NS bovenaan", "\(boven(.nl))")
    check(boven(.be) == ["outlook", "gmail", "icloud", "googleAgenda", "todo", "onedrive"], "BE: als NL zonder NS", "\(boven(.be))")
    check(boven(.de) == ["gmail", "outlook", "icloud", "googleAgenda", "onedrive", "googleDrive"], "DE: Gmail eerst", "\(boven(.de))")
    check(boven(.uk) == ["gmail", "outlook", "icloud", "googleAgenda", "todo", "googleDrive"], "UK: Gmail eerst", "\(boven(.uk))")
    check(boven(.standaard) == ["gmail", "outlook", "icloud", "googleAgenda", "todo", "googleDrive"], "standaard", "\(boven(.standaard))")
    check(ConnectorRegio.de.orden(rijen, sleutel: \.regioSleutel).last == .ns, "DE: NS achteraan")
    check(ConnectorRegio.nl.orden(ConnectorDienst.allCases, sleutel: \.regioSleutel).firstIndex(of: .agenda)! < ConnectorRegio.nl.orden(ConnectorDienst.allCases, sleutel: \.regioSleutel).firstIndex(of: .ns)!, "NL: Outlook-agenda vóór NS")

    // Mac: MacConnector-sleutels (Apple Mail en WhatsApp bestaan daar).
    let nlMac = ConnectorRegio.nl.verdeel(mac, sleutel: { $0 }).boven
    check(nlMac == ["outlook", "mail", "agenda", "outlookAgenda", "googleAgenda", "whatsapp"], "Mac NL: mail, agenda, WhatsApp", "\(nlMac)")

    // Niets weg, niets erbij; onbekende sleutels achteraan in hun eigen volgorde.
    for r in ConnectorRegio.allCases {
      for lijst in [rijen.map(\.regioSleutel), mac, iphoneToestel, ["zzz", "outlook", "aaa"], [], ["ns"]] {
        let (b, m) = r.verdeel(lijst, sleutel: { $0 })
        check((b + m).sorted() == lijst.sorted(), "\(r) \(lijst.count): niets verborgen", "\(b) \(m)")
        check(b.count == min(ConnectorRegio.boven, lijst.count), "\(r) \(lijst.count): \(min(6, lijst.count)) boven Meer")
      }
      check(r.orden(["zzz", "outlook", "aaa"], sleutel: { $0 }) == ["outlook", "zzz", "aaa"], "\(r): onbekend achteraan, volgorde blijft")
    }
    check(ConnectorRegio.meerNaam == "Meer", "kop Meer")

    print("\nconnectorregio: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

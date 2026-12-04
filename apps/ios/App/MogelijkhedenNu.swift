// De stand van dit toestel voor "Wat kan Melo?" (Mogelijkheden.swift). Los bestand: de toets bouwt Mogelijkheden zonder de app.
import Foundation

extension Mogelijkheden {
  @MainActor static func nu(zoekenAan: Bool) -> MeloStand {
    var s = MeloStand()
#if MELO_ZOEKEN
    s.zoeken = zoekenAan
#endif
    s.gemma = KleinModel.opgehaald
    s.ns = ConnectorDienst.ns.aan && NS.klaar
    s.connectors = ConnectorDienst.allCases.filter { $0 != .ns && $0.aan }.map(\.naam)
#if MELO_WHATSAPP
    s.whatsapp = WhatsApp.gedeeld.gekoppeld
#endif
    // Image Playground kan alleen met Apple Intelligence (Plaatjes.swift).
    s.plaatjes = AIStand.nu == .klaar
    s.woning = KoppelSchakel.aan("woning")
    // Het doorlopende spraakgesprek (App/Spraakgesprek.swift) is gebouwd; het werkt alleen met spraakherkenning op dit toestel.
    s.spraakgesprek = true
    s.bewaren = UserDefaults.standard.object(forKey: Bewaard.instelling) as? Bool ?? true
    // Meldingen uit mezelf (App/Proactief.swift): alleen wat je aanzette. Vlucht volgen staat standaard aan (Instellingen).
    let d = UserDefaults.standard
    if ProactiefInstelling.dagstartAan { s.proactief.append("dagstart") }
    if ProactiefInstelling.regenAan { s.proactief.append("regen") }
    if d.object(forKey: ProactiefInstelling.vlucht) as? Bool ?? true { s.proactief.append("vlucht") }
    return s
  }
}


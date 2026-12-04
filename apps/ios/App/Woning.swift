// Woning (3 nov 2026: "doe dit"): "doe de lampen in de woonkamer uit". Gedeeld/Koppelingen.swift herkent de vraag
// (Woning.verzoek); hier zoekt de app de lampen in HomeKit en zet een kaart neer: titel en één grijze regel, met Niet doen en
// Ja. Pas na Ja gaan de lampen om, want het verandert iets in huis. HomeKit vraagt pas toestemming bij de eerste vraag (de
// HMHomeManager wordt dan pas gemaakt), nooit vooraf. Alles gaat via Woning van Apple op de iPhone, niet via Kamelo.
import SwiftUI
import HomeKit

@MainActor final class Huis: NSObject, ObservableObject, HMHomeManagerDelegate {
  struct Voorstel: Equatable {
    var titel: String
    var regel: String
    var aan: Bool
    var ruimte: String
    var schakelaars: [HMCharacteristic]
  }
  enum Uitkomst { case voorstel(Voorstel), zin(String) }

  @Published var voorstel: Voorstel?
  private var beheer: HMHomeManager?
  private var geladen: CheckedContinuation<Void, Never>?
  private var wacht: CheckedContinuation<Bool, Never>?

  nonisolated func homeManagerDidUpdateHomes(_ manager: HMHomeManager) {
    Task { @MainActor in geladen?.resume(); geladen = nil }
  }

  /// De huizen in Woning. De eerste keer maakt dit de HMHomeManager: dan vraagt iOS om toestemming.
  private func huizen() async -> [HMHome]? {
    if beheer == nil {
      let m = HMHomeManager(); m.delegate = self; beheer = m
      // Wacht op de huizen; toestemming kan even duren, maar na 20 seconden niet langer.
      let klok = Task { @MainActor in try? await Task.sleep(for: .seconds(20)); self.geladen?.resume(); self.geladen = nil }
      await withCheckedContinuation { geladen = $0 }
      klok.cancel()
    }
    guard let m = beheer, m.authorizationStatus.contains(.authorized) else { return nil }
    return m.homes
  }

  /// Synoniemen van een ruimte: "living room" vindt ook "Woonkamer" (Woning.ruimteVertaling).
  static func past(_ naam: String, _ gevraagd: String) -> Bool {
    let n = naam.lowercased(), g = gevraagd.lowercased()
    let vertaald = Woning.ruimteVertaling[g] ?? g
    return n == g || n == vertaald || n.contains(g) || n.contains(vertaald) || (g.count >= 4 && g.contains(n))
  }

  func zoek(_ v: Woning.Verzoek) async -> Uitkomst {
    // Een proefbouw zonder het recht com.apple.developer.homekit (het profiel heeft het nog niet): niet aan HomeKit komen.
    #if ZONDER_WONING
    return .zin(L("Lampen kan ik nog niet. Dat komt later.", "I can’t do lights yet. That comes later.", "Lampen kann ich noch nicht. Das kommt später."))
    #endif
    guard let huizen = await huizen() else {
      return .zin(L("Melo mag niet bij Woning. Zet het aan bij Instellingen › Privacy › Woning.", "Melo isn’t allowed into Home. Turn it on in Settings › Privacy › Home.", "Melo darf nicht in Home. Schalte es in Einstellungen › Datenschutz › Home ein."))
    }
    guard let huis = huizen.first(where: \.isPrimary) ?? huizen.first else {
      return .zin(L("Je hebt nog geen huis in Woning.", "You don’t have a home set up in Home yet.", "Du hast in Home noch kein Zuhause eingerichtet."))
    }
    // Lampen: een dienst lamp met een aan/uit-schakelaar.
    let lampen = huis.accessories.compactMap { a -> (HMAccessory, HMCharacteristic)? in
      guard let d = a.services.first(where: { $0.serviceType == HMServiceTypeLightbulb }),
            let c = d.characteristics.first(where: { $0.characteristicType == HMCharacteristicTypePowerState }) else { return nil }
      return (a, c)
    }
    var gekozen = lampen, waar = huis.name
    if let r = v.ruimte {
      let inRuimte = lampen.filter { $0.0.room.map { Huis.past($0.name, r) } ?? false }
      let opNaam = lampen.filter { Huis.past($0.0.name, r) }
      gekozen = inRuimte.isEmpty ? opNaam : inRuimte
      waar = inRuimte.first?.0.room?.name ?? opNaam.first?.0.name ?? r
    }
    guard !gekozen.isEmpty else {
      if let r = v.ruimte { return .zin(L("Ik vind geen lampen bij „\(r)” in Woning.", "I can’t find lights for “\(r)” in Home.", "Ich finde in Home keine Lampen für „\(r)“.")) }
      return .zin(L("Ik vind geen lampen in Woning.", "I can’t find any lights in Home.", "Ich finde in Home keine Lampen."))
    }
    let n = gekozen.count
    let titel = v.aan ? L("Lampen \(waar) aan", "Turn on lights: \(waar)", "Lampen \(waar) an") : L("Lampen \(waar) uit", "Turn off lights: \(waar)", "Lampen \(waar) aus")
    let regel = (n == 1 ? gekozen[0].0.name : L("\(n) lampen", "\(n) lights", "\(n) Lampen")) + " · " + huis.name
    return .voorstel(Voorstel(titel: titel, regel: regel, aan: v.aan, ruimte: waar, schakelaars: gekozen.map(\.1)))
  }

  /// Zet de kaart neer en wacht op Ja (true) of Niet doen (false).
  func vraag(_ v: Voorstel) async -> Bool {
    wacht?.resume(returning: false)
    withAnimation(Beweging.groei) { voorstel = v }
    let ja = await withCheckedContinuation { wacht = $0 }
    withAnimation(Beweging.groei) { voorstel = nil }
    return ja
  }
  func antwoord(_ ja: Bool) { wacht?.resume(returning: ja); wacht = nil }

  func doe(_ v: Voorstel) async -> String {
    if Droog.aan { return "(proef) lampen niet geschakeld" }
    var mislukt = 0
    for c in v.schakelaars { do { try await c.writeValue(v.aan) } catch { mislukt += 1 } }
    let n = v.schakelaars.count
    if mislukt == n { return L("De lampen reageerden niet. Kijk in Woning of ze bereikbaar zijn.", "The lights didn’t respond. Check in Home whether they’re reachable.", "Die Lampen haben nicht reagiert. Schau in Home, ob sie erreichbar sind.") }
    if mislukt > 0 { return L("\(n - mislukt) van de \(n) lampen \(v.ruimte) zijn \(v.aan ? "aan" : "uit"); \(mislukt) reageerde niet.", "\(n - mislukt) of \(n) lights in \(v.ruimte) are \(v.aan ? "on" : "off"); \(mislukt) didn’t respond.", "\(n - mislukt) von \(n) Lampen \(v.ruimte) sind \(v.aan ? "an" : "aus"); \(mislukt) hat nicht reagiert.") }
    return v.aan ? L("Lampen \(v.ruimte) zijn aan.", "Lights in \(v.ruimte) are on.", "Lampen \(v.ruimte) sind an.") : L("Lampen \(v.ruimte) zijn uit.", "Lights in \(v.ruimte) are off.", "Lampen \(v.ruimte) sind aus.")
  }
}

/// De kaart boven het invoerveld, kaal zoals de plankaart: titel, één grijze regel, Niet doen en Ja.
struct WoningKaart: View {
  @ObservedObject var huis: Huis
  var body: some View {
    if let v = huis.voorstel {
      VStack(alignment: .leading, spacing: 14) {
        VStack(alignment: .leading, spacing: 3) {
          Text(v.titel).font(.system(size: meeschalend(17), weight: .semibold))
          Text(v.regel).font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
        }
        HStack(spacing: 6) {
          Spacer(minLength: 0)
          Button { huis.antwoord(false) } label: {
            Text(L("Niet doen", "Don’t", "Lieber nicht")).foregroundStyle(.secondary)
              .padding(.horizontal, 12).frame(minHeight: 40).contentShape(Rectangle())
          }
          .accessibilityIdentifier("woningNee")
          Button { huis.antwoord(true) } label: {
            Text(L("Ja", "Yes", "Ja")).fontWeight(.semibold).foregroundStyle(Color(.systemBackground))
              .padding(.horizontal, 22).frame(height: 40)
              .background(Capsule().fill(Color.primary))
          }
          .accessibilityIdentifier("woningJa")
        }
        .buttonStyle(.plain).font(.system(size: meeschalend(15)))
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.systemBackground))
        .shadow(color: .black.opacity(0.07), radius: 12, y: 2))
      .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
      .padding(.horizontal, 12).padding(.top, 6)
      .transition(Beweging.kaart)
    }
  }
}

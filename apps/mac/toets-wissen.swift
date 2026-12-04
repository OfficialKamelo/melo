// Hoort bij toets-wissen.sh.
import Foundation
import Security

@main struct ToetsWissen {
  static func main() throws {
    var fout = 0
    func check(_ ok: Bool, _ wat: String) { print(ok ? "ok  " : "FOUT", wat); if !ok { fout += 1 } }
    let fm = FileManager.default
    let proef = fm.temporaryDirectory.appendingPathComponent("melo-toets-wissen-\(UUID().uuidString.prefix(6))")
    defer { try? fm.removeItem(at: proef) }

    // De map van Melo: alles weg behalve Modellen.
    let map = proef.appendingPathComponent("Melo")
    try fm.createDirectory(at: map.appendingPathComponent("Modellen/gemma-4-e4b"), withIntermediateDirectories: true)
    let model = map.appendingPathComponent("Modellen/gemma-4-e4b/.klaar-x")
    try Data().write(to: model)
    for n in ["over-jou.kamelo", "gesprekken.kamelo", "mappen.kamelo", "taken.kamelo", "sleutel.se", "iets-nieuws.kamelo"] {
      try Data("x".utf8).write(to: map.appendingPathComponent(n))
    }
    try fm.createDirectory(at: map.appendingPathComponent("Andere map"), withIntermediateDirectories: true)
    GegevensWissen.leegMap(map)
    let over = (try? fm.contentsOfDirectory(atPath: map.path)) ?? []
    check(over == ["Modellen"], "map van Melo: alleen Modellen blijft (\(over))")
    check(fm.fileExists(atPath: model.path), "het model zelf staat er nog")
    GegevensWissen.leegMap(proef.appendingPathComponent("bestaat-niet"))
    check(true, "een map die er niet is: geen fout")

    // De tijdelijke map: alleen wat van Melo is.
    let tmp = proef.appendingPathComponent("T")
    for n in ["Melo-opname", "Melo-foto", "melo-1234.ogg", "melo-voorbeeld-x", "iets-van-safari", "MeloNiet"] {
      try fm.createDirectory(at: tmp.appendingPathComponent(n), withIntermediateDirectories: true)
    }
    GegevensWissen.leegTijdelijk(tmp)
    let rest = Set((try? fm.contentsOfDirectory(atPath: tmp.path)) ?? [])
    check(rest == ["iets-van-safari", "MeloNiet"], "tijdelijke map: alleen Melo's eigen dingen weg (\(rest.sorted()))")

    // Instellingen: terug naar af, behalve Sparkle, de AI-keuze en waar je in Instellingen bent.
    let domein = "eu.kamelo.melo.toets-wissen-\(UUID().uuidString.prefix(6))"
    let d = UserDefaults(suiteName: domein)!
    defer { d.removePersistentDomain(forName: domein) }
    let waarden: [String: Any] = ["tekstgrootte": 18.0, "zijbalk": false, "meloOordelen": ["a": true], "waRekeningen": Data([1]),
                                  "whatsappToestel": "t", "zoekbewijs": "z", "browsersAan": true, "belGezien": 5.0,
                                  "SUEnableAutomaticChecks": true, "SULastCheckTime": Date(), "meloAI": "gemma", "instOnderdeel": "privacy"]
    for (k, v) in waarden { d.set(v, forKey: k) }
    GegevensWissen.zetInstellingenTerug(d, domein: domein)
    let blijft = Set(d.persistentDomain(forName: domein)?.keys.map { $0 } ?? [])
    check(blijft == ["SUEnableAutomaticChecks", "SULastCheckTime", "meloAI", "instOnderdeel"], "instellingen: alleen Sparkle, meloAI en instOnderdeel blijven (\(blijft.sorted()))")
    check(d.string(forKey: "meloAI") == "gemma", "de AI-keuze blijft gemma")
    check(d.object(forKey: "tekstgrootte") == nil && d.object(forKey: "whatsappToestel") == nil, "tekstgrootte en WhatsApp-toestel weg")

    // Sleutelhanger (data-audit 5 nov, D-09): alle accounts van een dienst weg. Een eigen proefdienst, nooit die van Melo.
    let dienst = "eu.kamelo.melo.toets-wissen-\(UUID().uuidString.prefix(8))"
    for a in ["een", "twee", "drie"] {
      Sleutelkast.voegToe([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: a,
                  kSecValueData as String: Data("x".utf8)] as CFDictionary, nil)
    }
    GegevensWissen.wisSleutelhanger(dienst: dienst)
    let kcStatus = Sleutelkast.kopieer([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst] as CFDictionary, nil)
    check(kcStatus == errSecItemNotFound, "sleutelhanger: alle drie de accounts van de dienst weg (status \(kcStatus))")
    check(GegevensWissen.diensten.contains("eu.kamelo.melo.mcp") && GegevensWissen.diensten.contains("eu.kamelo.melo.connector"), "Delete data wist de tokens van MCP en de connectors")

    print(fout == 0 ? "\nAlles goed." : "\n\(fout) fout(en).")
    exit(fout == 0 ? 0 : 1)
  }
}

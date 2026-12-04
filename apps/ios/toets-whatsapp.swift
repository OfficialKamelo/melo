// Toetst dat de app en whatsapp-server/kluis.js elkaar begrijpen: een handtekening uit CryptoKit die de server accepteert,
// en een envelop die de server (WebCrypto) maakte en die de app echt ontsleutelt. Draai: sh toets-whatsapp.sh
import Foundation
import CryptoKit

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra)") } }

@main struct ToetsWhatsApp {
  static func main() throws {
    let map = URL(fileURLWithPath: CommandLine.arguments[2])
    switch CommandLine.arguments[1] {
    case "maak":
      // Zoals WhatsApp.koppelLink: twee sleutels, de publieke helften als x963 in base64; een getekende body voor /post.
      let t = P256.Signing.PrivateKey(), k = P256.KeyAgreement.PrivateKey()
      try t.rawRepresentation.write(to: map.appending(path: "teken.bin"))
      try k.rawRepresentation.write(to: map.appending(path: "kluis.bin"))
      let body = Data(#"{"toestel":"0123456789abcdef0123456789abcdef","tijd":1761200000000}"#.utf8)
      let uit: [String: String] = ["sleutel": t.publicKey.x963Representation.base64EncodedString(),
                                   "kluis": k.publicKey.x963Representation.base64EncodedString(),
                                   "body": body.base64EncodedString(), "handtekening": try WhatsAppKluis.teken(body, met: t)]
      try JSONSerialization.data(withJSONObject: uit).write(to: map.appending(path: "toestel.json"))
      print("sleutels en handtekening klaar")
    case "lees":
      let k = try P256.KeyAgreement.PrivateKey(rawRepresentation: Data(contentsOf: map.appending(path: "kluis.bin")))
      let env = try JSONDecoder().decode(WhatsAppEnvelop.self, from: Data(contentsOf: map.appending(path: "envelop.json")))
      let stuk = try? WhatsAppKluis.ontsleutel(env, met: k)
      zie("envelop van de server ontsleuteld", stuk?.vraag == "Mag mijn huur omhoog? € 1.250 → 10% 🙂" && stuk?.antwoord == "Nee, hooguit *5%*.\n- sociale huur", "\(String(describing: stuk))")
      zie("tijdstip klopt", stuk?.wanneer == 1761200000000)
      // Een andere sleutel kan hem niet openen, en een veranderde envelop ook niet.
      zie("andere sleutel: dicht", (try? WhatsAppKluis.ontsleutel(env, met: P256.KeyAgreement.PrivateKey())) == nil)
      var c = Data(base64Encoded: env.c)!; c[0] ^= 1
      zie("veranderd: dicht", (try? WhatsAppKluis.ontsleutel(WhatsAppEnvelop(id: nil, e: env.e, n: env.n, c: c.base64EncodedString()), met: k)) == nil)
      print("\n\(goed) goed, \(fout) fout")
      exit(fout == 0 ? 0 : 1)
    default: exit(2)
    }
  }
}

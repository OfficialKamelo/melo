// De versleuteling en handtekeningen voor Melo op WhatsApp (gelijk aan App/WhatsAppKluis.swift op de iPhone), los van SwiftUI.
// De tegenhanger op de server is whatsapp-server/kluis.js (WebCrypto). Zelfde stappen aan beide kanten:
// - Postbus: de server versleutelt elk gesprek voor dit toestel. ECDH (P-256) tussen zijn tijdelijke sleutel `e` en onze
//   kluissleutel → HKDF-SHA256 (zout = `e`, 65 bytes; info "melo-whatsapp-v1") → AES-256-GCM met nonce `n`;
//   `c` = versleutelde tekst + tag (16 bytes).
// - Handtekening: elk verzoek van de app is getekend met de tekensleutel (ECDSA P-256 over de ruwe body, r‖s, 64 bytes).
#if MELO_WHATSAPP
import Foundation
import CryptoKit

/// Een envelop uit de postbus (whatsapp-server/worker.js, route /post).
struct WhatsAppEnvelop: Codable, Equatable { let id: String?, e: String, n: String, c: String }

/// Wat er in een envelop zit: één vraag in WhatsApp en het antwoord van Melo.
struct WhatsAppStuk: Codable, Equatable { let wanneer: Double, vraag: String, antwoord: String }

enum WhatsAppKluis {
  static let info = Data("melo-whatsapp-v1".utf8)
  enum Fout: Error { case envelop }

  static func ontsleutel(_ env: WhatsAppEnvelop, met geheim: P256.KeyAgreement.PrivateKey) throws -> WhatsAppStuk {
    guard let e = Data(base64Encoded: env.e), let n = Data(base64Encoded: env.n), let c = Data(base64Encoded: env.c), c.count > 16
    else { throw Fout.envelop }
    let tijdelijk = try P256.KeyAgreement.PublicKey(x963Representation: e)
    let gedeeld = try geheim.sharedSecretFromKeyAgreement(with: tijdelijk)
    let sleutel = gedeeld.hkdfDerivedSymmetricKey(using: SHA256.self, salt: e, sharedInfo: info, outputByteCount: 32)
    let doos = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: n), ciphertext: c.dropLast(16), tag: c.suffix(16))
    return try JSONDecoder().decode(WhatsAppStuk.self, from: AES.GCM.open(doos, using: sleutel))
  }

  /// De handtekening voor de kop X-Handtekening.
  static func teken(_ body: Data, met sleutel: P256.Signing.PrivateKey) throws -> String {
    try sleutel.signature(for: body).rawRepresentation.base64EncodedString()
  }
}
#endif

#if MELO_WHATSAPP
/// Wat de Mac via het kanaal krijgt (whatsapp-server/kanaal.js): de instructies van de server en het gesprek.
struct WhatsAppVraag: Codable, Equatable {
  /// bron (17 nov, startpoort): "doorgestuurd" of "bestand" als de server het zo kreeg; eigen: jouw eigen woorden erbij (het
  /// onderschrift). Zonder bron: je typte het zelf (of een spraakbericht van jou).
  struct Bericht: Codable, Equatable {
    let rol: String, tekst: String
    var bron: String? = nil
    var eigen: String? = nil
    init(rol: String, tekst: String, bron: String? = nil, eigen: String? = nil) { self.rol = rol; self.tekst = tekst; self.bron = bron; self.eigen = eigen }
    /// Als Invoer voor de startpoort.
    var invoer: Invoer {
      switch bron {
      case "doorgestuurd": return Invoer([.init(bron: .getypt, tekst: eigen ?? ""), .init(bron: .doorgestuurd, tekst: tekst)])
      case "bestand": return Invoer([.init(bron: .getypt, tekst: eigen ?? ""), .init(bron: .bestand, tekst: tekst)])
      default: return .getypt(tekst)
      }
    }
  }
  let instructies: String
  let berichten: [Bericht]
  /// "antwoord" (gewoon antwoorden), "agenda" (een afspraak invullen) of "lees" (een bestand lezen). De server beslist dat.
  var taak: String? = nil
  /// Bij "lees": het bestand dat klaarstaat op de server (route /bijlage), en de taal van het nummer (voor spraak).
  struct Bijlage: Codable, Equatable { let id: String, soort: String, mime: String, naam: String }
  var bijlage: Bijlage? = nil
  var taal: String? = nil
}

extension WhatsAppKluis {
  /// Ontsleutelt een vraag uit het kanaal (dezelfde envelop als de postbus, ander inhoud).
  static func vraag(_ env: WhatsAppEnvelop, met geheim: P256.KeyAgreement.PrivateKey) throws -> WhatsAppVraag {
    guard let e = Data(base64Encoded: env.e), let n = Data(base64Encoded: env.n), let c = Data(base64Encoded: env.c), c.count > 16
    else { throw Fout.envelop }
    let gedeeld = try geheim.sharedSecretFromKeyAgreement(with: P256.KeyAgreement.PublicKey(x963Representation: e))
    let sleutel = gedeeld.hkdfDerivedSymmetricKey(using: SHA256.self, salt: e, sharedInfo: info, outputByteCount: 32)
    let doos = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: n), ciphertext: c.dropLast(16), tag: c.suffix(16))
    return try JSONDecoder().decode(WhatsAppVraag.self, from: AES.GCM.open(doos, using: sleutel))
  }

  /// Een klaargezet bestand (spraak, foto, pdf) ontsleutelen: dezelfde envelop, maar ruwe bytes.
  static func bytes(_ env: WhatsAppEnvelop, met geheim: P256.KeyAgreement.PrivateKey) throws -> Data {
    guard let e = Data(base64Encoded: env.e), let n = Data(base64Encoded: env.n), let c = Data(base64Encoded: env.c), c.count > 16
    else { throw Fout.envelop }
    let gedeeld = try geheim.sharedSecretFromKeyAgreement(with: P256.KeyAgreement.PublicKey(x963Representation: e))
    let sleutel = gedeeld.hkdfDerivedSymmetricKey(using: SHA256.self, salt: e, sharedInfo: info, outputByteCount: 32)
    return try AES.GCM.open(AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: n), ciphertext: c.dropLast(16), tag: c.suffix(16)), using: sleutel)
  }

  /// De prompt voor het model: eerdere berichten als achtergrond, het laatste als vraag.
  static func prompt(_ v: WhatsAppVraag) -> String {
    guard let laatste = v.berichten.last else { return "" }
    let eerder = v.berichten.dropLast().suffix(10).map { ($0.rol == "gebruiker" ? "Gebruiker: " : "Melo: ") + String($0.tekst.prefix(600)) }
    return (eerder.isEmpty ? "" : "Eerder in dit WhatsApp-gesprek:\n" + eerder.joined(separator: "\n") + "\n\nNieuw bericht van de gebruiker:\n") + laatste.tekst
  }
}
#endif

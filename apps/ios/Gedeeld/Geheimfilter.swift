// Geheime bestanden (28 nov 2026, pen test; de maker vroeg: "password.txt files: hoe gaat Melo daarmee om?"). Code, geen model.
// - isGeheim(pad:tekst:): een bestand dat naar zijn naam of inhoud wachtwoorden, sleutels of herstelcodes bevat. Mijn mappen
//   indexeert zo'n bestand niet (alleen het pad, met een vlag), lees_bestand leest het niet, en een bijlage gaat niet naar
//   Bewaard.
// - poets(_:): in alle andere tekst die naar het model gaat (bestand, mail, bijlage) staan de geheime waarden als "•••".
// Strak op de vorm, zodat een gewone brief of factuur er niet onder valt ("Uw wachtwoord: kies een nieuw wachtwoord" heeft geen
// waarde met een cijfer of teken, en een IBAN blijft staan: die heeft Rekeningcheck nodig).
// Alleen Foundation. Toets: sh toets-geheimfilter.sh.
import Foundation

enum Geheimfilter {
  // MARK: naam

  /// Woorden in een bestandsnaam die op wachtwoorden of sleutels wijzen (heel woord, of het begin van een woord bij
  /// "wachtwoord"/"password").
  static let naamWoorden: Set<String> = ["password", "passwords", "passwd", "wachtwoord", "wachtwoorden", "logins", "login", "credentials",
                                         "credential", "secrets", "secret", "recovery", "herstel", "herstelcodes", "herstelsleutel", "seed",
                                         "seedphrase", "mnemonic", "backupcodes", "recoverycodes", "kennwort", "passwörter", "passwort", "2fa"]
  static let extensies: Set<String> = ["env", "pem", "p8", "p12", "pfx", "key", "kdbx", "kdb", "ovpn", "keychain", "keychain-db", "jks", "keystore", "gpg", "asc"]
  static let namen: Set<String> = ["id_rsa", "id_ed25519", "id_ecdsa", "id_dsa", "kamelo.env", ".env", ".netrc", ".npmrc", ".pgpass", "credentials.json"]

  static func naam(_ pad: String) -> Bool {
    let bestand = (pad as NSString).lastPathComponent.lowercased()
    if namen.contains(bestand) || bestand.hasPrefix(".env.") || bestand.hasPrefix("authkey_") { return true }
    let ext = (bestand as NSString).pathExtension
    if extensies.contains(ext) { return true }
    let stam = (bestand as NSString).deletingPathExtension
    // "backup-codes", "recovery codes", "herstel-codes": twee woorden samen
    let plat = stam.replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: "", options: .regularExpression)
    if ["backupcodes", "recoverycodes", "herstelcodes", "seedphrase", "secretkey", "privatekey", "apikey", "apikeys"].contains(where: plat.contains) { return true }
    let woorden = stam.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    return woorden.contains { w in naamWoorden.contains(w) || w.hasPrefix("wachtwoord") || w.hasPrefix("password") }
  }

  // MARK: inhoud

  /// Een privésleutel als blok.
  static let sleutelBlok = try! NSRegularExpression(pattern: #"-----BEGIN (?:[A-Z]+ )*PRIVATE KEY(?: BLOCK)?-----[\s\S]*?(?:-----END (?:[A-Z]+ )*PRIVATE KEY(?: BLOCK)?-----|$)"#)
  /// Sleutels die je aan de vorm herkent.
  static let apiSleutel = try! NSRegularExpression(pattern: #"\b(?:sk-[A-Za-z0-9_\-]{16,}|sk_(?:live|test)_[A-Za-z0-9]{16,}|rk_live_[A-Za-z0-9]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|xox[abpr]-[A-Za-z0-9\-]{10,}|AIza[0-9A-Za-z_\-]{30,}|glpat-[A-Za-z0-9_\-]{20,})\b"#)
  /// "wachtwoord: Zomer2026!", "password = hunter2!", "pin: 4821": het woord, en een waarde met een cijfer of teken.
  static let regelMetWaarde = try! NSRegularExpression(pattern: #"(?im)\b(wachtwoord|password|passwd|pass|pwd|ww|passwort|kennwort|pincode|pin|passcode|toegangscode|inlogcode|herstelcode|recovery code|backup code|api[ _-]?key|secret|token|private key)\b\s*[:=]\s*(?=\S*[\d!@#$%^&*_+=?~])(\S{4,})"#)
  /// "site, gebruiker, wachtwoord" op één regel (een export van een wachtwoordbeheerder).
  static let inlogRegel = try! NSRegularExpression(pattern: #"(?m)^\s*(?:https?://)?[\w.-]+\.[a-z]{2,}\S*\s*[,;|\t]\s*[^\s,;|\t]+\s*[,;|\t]\s*[^\s,;|\t]{4,}\s*$"#, options: [.caseInsensitive])
  static let inlogKop = try! NSRegularExpression(pattern: #"(?im)^\s*"?(?:name|title|url|site|website)"?\s*[,;\t].*\b(?:username|user|login|gebruikersnaam)\b.*\b(?:password|wachtwoord)\b"#)
  /// Een herstelzin: 12, 18 of 24 losse kleine woorden op een rij, of genummerd 1. … 12.
  static let woordRij = try! NSRegularExpression(pattern: #"(?m)^\s*(?:[a-z]{3,8}[ \t]+){11}[a-z]{3,8}(?:[ \t]+[a-z]{3,8}){0,12}\s*$"#)
  static let herstelWoord = try! NSRegularExpression(pattern: #"(?i)\b(seed|recovery|herstel|mnemonic|phrase|zin|wallet|bip39|ledger|metamask|wiederherstellung)\b"#)

  static func telt(_ r: NSRegularExpression, _ t: String) -> Int { r.numberOfMatches(in: t, range: NSRange(t.startIndex..., in: t)) }

  /// Is dit de inhoud van een wachtwoord- of sleutelbestand?
  static func inhoud(_ t: String) -> Bool {
    if telt(sleutelBlok, t) > 0 || telt(apiSleutel, t) > 0 { return true }
    if telt(regelMetWaarde, t) >= 2 { return true }
    if telt(inlogKop, t) > 0 || telt(inlogRegel, t) >= 3 { return true }
    if herstelzin(t) { return true }
    return false
  }

  static func herstelzin(_ t: String) -> Bool {
    let woorden = telt(woordRij, t) > 0
    let genummerd = genummerdeWoorden(t) >= 12
    return (woorden || genummerd) && telt(herstelWoord, t) > 0 || genummerd && woordenAantal(t) <= 60
  }
  private static func genummerdeWoorden(_ t: String) -> Int {
    let r = try! NSRegularExpression(pattern: #"(?m)(?:^|\s)(\d{1,2})[.)]\s*([a-z]{3,8})\b"#)
    return Set(r.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { Range($0.range(at: 1), in: t).flatMap { Int(t[$0]) } }.filter { (1...24).contains($0) }).count
  }
  private static func woordenAantal(_ t: String) -> Int { t.split(whereSeparator: { $0.isWhitespace }).count }

  /// Een bestand dat Melo nooit leest of indexeert.
  static func isGeheim(pad: String, tekst: String? = nil) -> Bool { naam(pad) || tekst.map(inhoud) == true }

  // MARK: poetsen

  /// Geheime waarden als "•••": sleutelblokken, sleutels aan de vorm, de waarde na "wachtwoord:" en dergelijke, een herstelzin.
  static func poets(_ t: String) -> String {
    var s = vervang(t, sleutelBlok) { _ in "[privésleutel •••]" }
    s = vervang(s, apiSleutel) { _ in "•••" }
    s = vervangGroep(s, regelMetWaarde, groep: 2)
    if herstelzin(s) { s = vervang(s, woordRij) { _ in "•••" } }
    return s
  }

  private static func vervang(_ t: String, _ r: NSRegularExpression, _ f: (String) -> String) -> String {
    var uit = "", laatst = t.startIndex
    for m in r.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let b = Range(m.range, in: t) else { continue }
      uit += t[laatst..<b.lowerBound] + f(String(t[b])); laatst = b.upperBound
    }
    return uit + t[laatst...]
  }
  private static func vervangGroep(_ t: String, _ r: NSRegularExpression, groep: Int) -> String {
    var uit = "", laatst = t.startIndex
    for m in r.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let b = Range(m.range(at: groep), in: t) else { continue }
      uit += t[laatst..<b.lowerBound] + "•••"; laatst = b.upperBound
    }
    return uit + t[laatst...]
  }

  // MARK: de zinnen (code, geen model)

  static var nietGelezen: String {
    L("Dit bestand lees ik niet: het lijkt op wachtwoorden of sleutels. Wil je je logins veilig bewaren? Zet ze in de Kluis van Melo (in de zijbalk).",
      "I don't read this file: it looks like passwords or keys. Want to keep your logins safe? Put them in Melo's Vault (in the sidebar).",
      "Diese Datei lese ich nicht: Sie sieht nach Passwörtern oder Schlüsseln aus. Willst du deine Logins sicher aufbewahren? Leg sie in Melos Tresor (in der Seitenleiste).")
  }
}

// Iemand uit Contacten als kaart onder het antwoord, zoals op de iPhone (melo-ios App/ContactKaart.swift, 5 nov; op de Mac
// 14 nov: "alles op telefoon moet ook op macbook"). "Wat is het nummer van Kate Bell?": naam, nummer, Bel (FaceTime),
// WhatsApp en Kopieer. "Waar woont Anne?": Route in Kaarten en Kopieer adres. "Wanneer is mama jarig?": Bel en WhatsApp om te
// feliciteren. Alleen bij precies één treffer, en alleen feiten uit Contacten, nooit iets uit de tekst van het model.
// Op de Mac schrijft het model nog steeds de zin (met Contacten als achtergrond, Koppelingen.contacten); de kaart komt eronder.
import SwiftUI
import AppKit
import Contacts

struct ContactKaartGegevens: Codable, Equatable, Sendable {
  enum Doel: String, Codable, Sendable, Equatable { case nummer, adres, jarig }
  var naam: String; var telefoon: [String]; var mail: [String]
  var adres = ""
  var doel = Doel.nummer
  var regel: String? = nil

  var routeURL: URL? {
    guard doel == .adres else { return nil }
    let schoon = adres.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !schoon.isEmpty else { return nil }
    var c = URLComponents(string: "maps://")!
    c.queryItems = [URLQueryItem(name: "daddr", value: schoon)]
    return c.url
  }
}

extension Koppelingen {
  /// Een nummer voor wa.me: alleen cijfers, met landcode (06… en 0… worden 31…, 00… en + vallen weg).
  static func whatsAppNummer(_ n: String) -> String? {
    var c = n.filter { $0.isNumber || $0 == "+" }
    if c.hasPrefix("+") { c.removeFirst() } else if c.hasPrefix("00") { c.removeFirst(2) } else if c.hasPrefix("0") { c = "31" + c.dropFirst() }
    return c.count >= 8 ? c : nil
  }

  /// De contactkaart bij een opzoekvraag over precies één persoon. Leest Contacten alleen als Melo dat al mocht (vraagt niet).
  static func contactKaart(_ vraag: String, nu: Date = Date()) async -> ContactKaartGegevens? {
    let k = vraag.lowercased()
    guard KoppelSchakel.aan("contacten"), treft(contactVraag, k), !treft(wieJarig, k),
          CNContactStore.authorizationStatus(for: .contacts) == .authorized else { return nil }
    let nummer = treft(nummerWoord, k) || treft(mailWoord, k), adres = treft(adresWoord, k), jarig = treft(jarigWoord, k)
    guard nummer || adres || jarig, let mensen = await leesContacten() else { return nil }
    let hit = wie(vraag, in: mensen)
    guard hit.count == 1, let p = hit.first else { return nil }
    var c = ContactKaartGegevens(naam: p.naam, telefoon: p.telefoon, mail: p.mail, adres: p.adres)
    if nummer { return p.telefoon.isEmpty && p.mail.isEmpty ? nil : c }
    if adres {
      guard !p.adres.isEmpty else { return nil }
      c.doel = .adres; c.regel = p.adres
      return c
    }
    guard !p.telefoon.isEmpty, let d = p.verjaardag, let e = eerstvolgende(d, nu: nu) else { return nil }
    c.doel = .jarig
    c.regel = L("Jarig op \(dagTekst(e.datum))", "Birthday on \(dagTekst(e.datum))", "Geburtstag am \(dagTekst(e.datum))")
    return c
  }
}

struct ContactKaart: View {
  let p: ContactKaartGegevens
  @State private var gekopieerd = false
  @Environment(\.openURL) private var open

  private var nummer: String? { p.telefoon.first }
  private var letters: String {
    let delen = p.naam.split(separator: " ").filter { $0.first?.isLetter == true }
    return String((delen.first?.prefix(1) ?? "") + (delen.count > 1 ? delen.last!.prefix(1) : "")).uppercased()
  }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      HStack(spacing: Ruimte.groep) {
        Text(letters).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
          .frame(width: 40, height: 40).background(Circle().fill(Color.gray.opacity(0.7)))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(p.naam).font(.system(size: 14, weight: .semibold)).lineLimit(1)
          Text(p.regel ?? nummer ?? p.mail.first ?? "").font(.system(size: 12.5)).foregroundStyle(.secondary)
            .lineLimit(1).textSelection(.enabled)
        }
        Spacer(minLength: 0)
      }
      HStack(spacing: Ruimte.bij) {
        if let r = p.routeURL {
          Button { open(r) } label: { hoofd(L("Route", "Directions", "Route"), "arrow.triangle.turn.up.right.diamond.fill") }
          Button { kopieer(p.adres) } label: { knop(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer", "Copy", "Kopieren"), gekopieerd ? "checkmark" : "doc.on.doc") }
            .help(L("Kopieer adres", "Copy address", "Adresse kopieren"))
        } else if let n = nummer, let u = URL(string: "tel:" + n.filter { $0.isNumber || $0 == "+" }) {
          Button { open(u) } label: { hoofd(L("Bel", "Call", "Anrufen"), "phone.fill") }
          if let w = Koppelingen.whatsAppNummer(n), let u = URL(string: "https://wa.me/" + w) {
            Button { open(u) } label: { knop("WhatsApp", "message.fill") }
          }
        } else if let m = p.mail.first, let u = URL(string: "mailto:" + m) {
          Button { open(u) } label: { hoofd(L("Mail", "Email", "E-Mail"), "envelope.fill") }
        }
        if p.routeURL == nil && p.doel != .jarig, let w = nummer ?? p.mail.first {
          Button { kopieer(w) } label: {
            knop(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer", "Copy", "Kopieren"), gekopieerd ? "checkmark" : "doc.on.doc")
          }
        }
        Spacer(minLength: 0)
      }
      .buttonStyle(.plain)
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: 380, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(nsColor: .textBackgroundColor)))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .accessibilityIdentifier("contactKaart")
  }

  private func kopieer(_ s: String) {
    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string)
    withAnimation(Beweging.snel) { gekopieerd = true }
    Task { try? await Task.sleep(for: .seconds(1.5)); withAnimation(Beweging.snel) { gekopieerd = false } }
  }

  private func hoofd(_ tekst: String, _ icoon: String) -> some View {
    Label(tekst, systemImage: icoon).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
      .foregroundStyle(Color(nsColor: .textBackgroundColor)).padding(.horizontal, 12).frame(height: 30)
      .background(Capsule().fill(Color.primary))
  }

  private func knop(_ tekst: String, _ icoon: String) -> some View {
    Label(tekst, systemImage: icoon).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
      .padding(.horizontal, 11).frame(height: 30).background(Capsule().fill(Color.primary.opacity(0.07)))
  }
}

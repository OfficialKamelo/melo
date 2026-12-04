import SwiftUI

/// Iemand uit Contacten als kaart onder het antwoord: naam, nummer, en meteen bellen, appen (WhatsApp) of kopiëren.
/// 5 nov bij "Wat is het nummer van Kate Bell?": "het contact moet dan gwn naar boven komen... en dan kan je bellen,
/// appen of nummer kopieren". Zelfde vorm als de plekkaart (Plekken.swift): wit vlak, haarlijn, zwarte hoofdknop.
/// Bij "waar woont X": Route naar het adres en Kopieer adres (met een nummer ook Bel). Bij "wanneer is X jarig": Bel en
/// WhatsApp om te feliciteren (Koppelingen.contactKaart).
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
        Text(letters).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(.white)
          .frame(width: 44, height: 44).background(Circle().fill(Color(.systemGray2)))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(p.naam).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(.label)).lineLimit(1)
          Text(p.regel ?? nummer ?? p.mail.first ?? "").font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel))
            .lineLimit(1).textSelection(.enabled)
        }
        Spacer(minLength: 0)
      }
      HStack(spacing: Ruimte.bij) {
        if let r = p.routeURL {
          Button { open(r) } label: { KaartKnop.hoofd(L("Route", "Directions", "Route"), "arrow.triangle.turn.up.right.diamond.fill") }
            .accessibilityIdentifier("contactRoute")
          KopieerKnop(tekst: L("Kopieer", "Copy", "Kopieren"), waarde: p.adres, id: "contactKopieer")
            .accessibilityLabel(L("Kopieer adres", "Copy address", "Adresse kopieren"))
          // Met een nummer ook bellen en appen, als ronde knoppen zoals op de plekkaart: vier woorden passen niet naast elkaar.
          if let n = nummer, let u = URL(string: "tel:" + n.filter { $0.isNumber || $0 == "+" }) {
            Button { open(u) } label: { rond("phone.fill") }
              .accessibilityLabel(L("Bel", "Call", "Anrufen")).accessibilityIdentifier("contactBel")
            if let w = Koppelingen.whatsAppNummer(n), let u = URL(string: "https://wa.me/" + w) {
              Button { open(u) } label: { rond("message.fill") }
                .accessibilityLabel(L("Stuur een WhatsApp", "Send a WhatsApp", "WhatsApp senden")).accessibilityIdentifier("contactApp")
            }
          }
        } else if let n = nummer, let u = URL(string: "tel:" + n.filter { $0.isNumber || $0 == "+" }) {
          Button { open(u) } label: {
            Label(L("Bel", "Call", "Anrufen"), systemImage: "phone.fill").font(.system(size: meeschalend(14), weight: .semibold))
              .foregroundStyle(Color(uiColor: .systemBackground)).padding(.horizontal, 14).frame(height: 34)
              .background(Capsule().fill(Color(uiColor: .label)))
          }
          .accessibilityIdentifier("contactBel")
          if let w = Koppelingen.whatsAppNummer(n), let u = URL(string: "https://wa.me/" + w) {
            Button { open(u) } label: { knop("WhatsApp", "message.fill") }
              .accessibilityLabel(L("Stuur een WhatsApp", "Send a WhatsApp", "WhatsApp senden"))
              .accessibilityIdentifier("contactApp")
          }
        } else if let m = p.mail.first, let u = URL(string: "mailto:" + m) {
          Button { open(u) } label: { knop(L("Mail", "Email", "E-Mail"), "envelope.fill") }
        }
        // Bij een verjaardag: bellen of appen om te feliciteren, niet het nummer kopiëren.
        if p.routeURL == nil && p.doel != .jarig {
        Button {
          UIPasteboard.general.string = nummer ?? p.mail.first
          withAnimation(Beweging.snel) { gekopieerd = true }
          Task { try? await Task.sleep(for: .seconds(1.5)); withAnimation(Beweging.snel) { gekopieerd = false } }
        } label: {
          knop(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer", "Copy", "Kopieren"), gekopieerd ? "checkmark" : "doc.on.doc")
        }
        .accessibilityIdentifier("contactKopieer")
        }
        Spacer(minLength: 0)
      }
      .buttonStyle(.plain)
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: 360, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .accessibilityIdentifier("contactKaart")
  }

  private func rond(_ icoon: String) -> some View {
    Image(systemName: icoon).font(.system(size: meeschalend(14))).foregroundStyle(Color(.label))
      .frame(width: 34, height: 34).background(Circle().fill(Color(.tertiarySystemFill)))
  }

  private func knop(_ tekst: String, _ icoon: String) -> some View {
    Label(tekst, systemImage: icoon).font(.system(size: meeschalend(14), weight: .medium)).foregroundStyle(Color(.label))
      .padding(.horizontal, 12).frame(height: 34).background(Capsule().fill(Color(.tertiarySystemFill)))
  }
}

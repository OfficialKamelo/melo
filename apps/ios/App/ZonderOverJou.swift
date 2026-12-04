// Gesprek zonder Over jou (22 okt 2026, top 5 onderdeel 3): per gesprek uit te zetten. Melo leest Over jou dan niet en
// leert er niets bij. Zoals "zonder personalisatie" bij Gemini en incognito bij Claude, maar per gesprek en zonder menu.
// Chat houdt de stand bij (nieuw gesprek = weer met Over jou); hier alleen de knop en het tekentje.
import SwiftUI

/// Onder "Waar zit je mee?" in een leeg gesprek: één kleine knop.
struct ZonderOverJouKnop: View {
  @Binding var aan: Bool
  var body: some View {
    VStack(spacing: 6) {
      Button { withAnimation(Beweging.groei) { aan.toggle() } } label: {
        Label(aan ? L("Zonder Over jou", "Without About you", "Ohne Über dich") : L("Met Over jou", "With About you", "Mit Über dich"),
              systemImage: aan ? "person.crop.circle.badge.xmark" : "person.crop.circle")
          .font(.system(size: meeschalend(15), weight: .medium))
          .foregroundStyle(aan ? Color(.systemBackground) : Color.secondary)
          .padding(.horizontal, 14).frame(height: 36)
          .background(Capsule().fill(aan ? Color.primary : Color(.tertiarySystemFill)))
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("zonderOverJou")
      .accessibilityHint(L("Melo leest en leert niets uit Over jou in dit gesprek.", "Melo won’t read or learn anything for About you in this chat.", "Melo liest und lernt in diesem Gespräch nichts für Über dich."))
      // De uitleg als onderregel, alleen als het aan staat.
      if aan {
        Text(L("Melo leest en leert niets in dit gesprek.", "Melo won’t read or learn anything in this chat.", "Melo liest und lernt nichts in diesem Gespräch."))
          .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
          .transition(.opacity)
      }
    }
    .padding(.top, 6)
  }
}

/// In de kop van een lopend gesprek zonder Over jou: het tekentje, met één keuze om Over jou weer te gebruiken.
struct ZonderOverJouTeken: View {
  @Binding var aan: Bool
  var body: some View {
    if aan {
      Menu {
        Button { aan = false } label: { Label(L("Weer met Over jou", "Use About you again", "Wieder mit Über dich"), systemImage: "person.crop.circle") }
      } label: {
        Image(systemName: "person.crop.circle.badge.xmark").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.secondary)
      }
      .accessibilityLabel(L("Zonder Over jou", "Without About you", "Ohne Über dich"))
      .accessibilityIdentifier("zonderOverJouTeken")
    }
  }
}

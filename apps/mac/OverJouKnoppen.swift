// Over jou nakijken in beeld (22 okt 2026, top 5): de bronregel bij een feit en de knop voor een gesprek zonder Over jou.
// De regels zelf staan in OverJouBron.swift.
import SwiftUI

/// Bij één feit in de lijst: waar het vandaan komt, wanneer, en een oogje als het gevoelig is (uitleg in de tooltip).
struct BronRegel: View {
  let feit: Feit
  var body: some View {
    HStack(spacing: 4) {
      if feit.gevoelig {
        Image(systemName: "eye.slash").font(.system(size: 9))
          .help(L("Gevoelig: gaat alleen mee als je vraag hierover gaat", "Sensitive: only used when your question is about this"))
          .accessibilityLabel(L("Gevoelig", "Sensitive"))
      }
      Text("\(feit.bron.naam) · \(feit.datum, format: .dateTime.day().month(.abbreviated))")
    }
    .font(.system(size: 11)).foregroundStyle(.tertiary).fixedSize()
  }
}

/// In de balk boven een gesprek: dit gesprek zonder Over jou. Melo leest dan niets uit Over jou en leert er niets bij.
struct ZonderOverJouKnop: View {
  @ObservedObject var chat: Chat
  var body: some View {
    Button { chat.zonderOverJou.toggle() } label: {
      // Met tekst (24 okt): "Over jou aan" of "Zonder Over jou", zoals de knop "Op deze Mac" ernaast.
      HStack(spacing: 5) {
        Image(systemName: chat.zonderOverJou ? "person.crop.circle.badge.xmark" : "person.crop.circle")
        Text(chat.zonderOverJou ? L("Zonder Over jou", "Without About you") : L("Over jou aan", "About you on"))
      }
      .font(.system(size: 12, weight: .medium)).frame(height: 24).padding(.horizontal, 8)
      .background(Color.primary.opacity(0.05), in: Capsule()).contentShape(Capsule())
    }
    .buttonStyle(.borderless).foregroundStyle(chat.zonderOverJou ? Color.meloBlauw : .secondary)
    .help(chat.zonderOverJou
      ? L("Dit gesprek gebruikt Over jou niet en leert niets. Klik om Over jou weer te gebruiken.", "This chat doesn’t use About you and learns nothing. Click to use About you again.")
      : L("Gesprek zonder Over jou: Melo leest en leert hier niets over je", "Chat without About you: Melo reads and learns nothing about you here"))
    .accessibilityLabel(L("Gesprek zonder Over jou", "Chat without About you"))
  }
}

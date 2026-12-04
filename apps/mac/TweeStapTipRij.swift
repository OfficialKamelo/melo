// De tip tweestapsverificatie in het blad van een koppeling (28 nov 2026, stap 15).
import SwiftUI

struct TweeStapTipRij: View {
  let dienst: String
  @State private var tip: TweeStapTip.Tip?
  @Environment(\.openURL) private var openURL
  var body: some View {
    Group {
      if let t = tip {
        InstRij(titel: t.titel, uitleg: t.tekst) {
          Button(L("Open", "Open")) { openURL(t.link) }
          Button(L("Begrepen", "Got it")) { TweeStapTip.begrepen(dienst); tip = nil }
        }
      }
    }
    .onAppear { tip = TweeStapTip.tip(dienst) }
  }
}

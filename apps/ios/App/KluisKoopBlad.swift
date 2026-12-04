// Kies je plan buiten de onboarding (2 dec 2026): wie de onboarding al doorliep of het koopblad wegtikte, kan hier alsnog een
// abonnement nemen of zijn aankopen herstellen (App Review 3.1.1). De weergave van Apple (SubscriptionStoreView) met de
// producten van KluisToegang; na een aankoop of herstel meteen het bewijs bij de relay (KluisToegang.zorg).
import StoreKit
import SwiftUI

struct KluisKoopBlad: View {
  @Environment(\.dismiss) private var dismiss
  @State private var melding: String?

  var body: some View {
    NavigationStack {
      SubscriptionStoreView(productIDs: KluisToegang.producten)
        .storeButton(.hidden, for: .restorePurchases)   // eigen knop hieronder: die haalt daarna ook het bewijs
        .onInAppPurchaseCompletion { _, uitkomst in
          if case .success(.success(let r)) = uitkomst, case .verified(let t) = r { await t.finish() }
          let s = await KluisToegang.zorg(dwing: true)
          if s == .ok { dismiss() } else { melding = KluisToegang.klaarTekst(s, plan: "Pro", testFlight: false).regel }
        }
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button(L("Sluit", "Close", "Schließen")) { dismiss() } }
          ToolbarItem(placement: .primaryAction) {
            Button(L("Herstel aankopen", "Restore purchases", "Käufe wiederherstellen")) {
              Task { let s = await KluisToegang.herstel(); if s == .ok { dismiss() } else { melding = KluisToegang.klaarTekst(s, plan: "Pro", testFlight: false).regel } }
            }
          }
        }
        .navigationTitle(L("Kies je plan", "Choose your plan", "Wähle deinen Plan"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(melding ?? "", isPresented: Binding(get: { melding != nil }, set: { if !$0 { melding = nil } })) {
          Button(L("Oké", "OK", "OK")) { melding = nil }
        }
    }
  }
}

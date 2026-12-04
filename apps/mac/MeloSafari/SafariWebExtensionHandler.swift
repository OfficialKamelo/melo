// De Safari-extensie in Melo.app (22 okt 2026): dezelfde Melo-extensie als in Chrome, Edge en Firefox (tools/pack.mjs --safari),
// en "Vraag Melo" komt hier binnen via browser.runtime.sendNativeMessage. Zelfde berichten als melo-brug (Brug.swift).
import SafariServices

final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
  func beginRequest(with context: NSExtensionContext) {
    let item = context.inputItems.first as? NSExtensionItem
    let bericht = item?.userInfo?[SFExtensionMessageKey] as? [String: Any] ?? [:]
    let antwoord = NSExtensionItem()
    antwoord.userInfo = [SFExtensionMessageKey: Brug.behandel(bericht, vanuit: Bundle.main.bundleURL)]
    context.completeRequest(returningItems: [antwoord])
  }
}

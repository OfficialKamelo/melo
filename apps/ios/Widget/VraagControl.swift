// Bediening "Vraag Melo" (22 okt 2026, top 5 onderdeel 1): in het bedieningspaneel, op het toegangsscherm en onder de
// actieknop. Sinds 3 dec ("zorg ervoor dat 'praat met melo' eruit gaat en alleen 'vraag melo' er is en dat ie via de UI
// island van apple reageert zoals claude") start hij VraagMeloIntent: iOS vraagt in zijn eigen venster wat je wilt vragen,
// het Dynamic Island toont wat Melo doet, en het antwoord staat als kaart in het venster. De app opent niet.
// "Praat met Melo" (PraatControl) is weg; praten kan in Melo zelf (de golf in het invoerveld). De bediening toont niets uit je
// gesprekken of Over jou.
import WidgetKit
import SwiftUI
import AppIntents

struct VraagControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "eu.kamelo.melo.vraag") {
      ControlWidgetButton(action: VraagMeloIntent()) {
        Label(L("Vraag Melo", "Ask Melo", "Frag Melo"), systemImage: "bubble.left.fill")
      }
    }
    .displayName(LocalizedStringResource(String.LocalizationValue(L("Vraag Melo", "Ask Melo", "Frag Melo"))))
    .description(LocalizedStringResource(String.LocalizationValue(L("Vraag Melo iets zonder de app te openen. Je ziet in het Dynamic Island wat Melo doet.", "Ask Melo something without opening the app. The Dynamic Island shows what Melo is doing.", "Frag Melo etwas, ohne die App zu öffnen. Die Dynamic Island zeigt, was Melo gerade tut."))))
  }
}

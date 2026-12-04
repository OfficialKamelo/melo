// Tekst die meeschaalt met de tekstgrootte van iOS (Instellingen → Beeldscherm en helderheid → Tekstgrootte, en
// Toegankelijkheid → Grotere tekst). 29 okt 2026: alle 186 lettergroottes in de app stonden vast, zodat wie grotere letters
// gebruikt in Melo kleine letters bleef zien. Tot 1,6 keer: verder groeien vaste knoppen en balken niet mee.
// Niet in het toetsenbord en de widget: daar ligt de opmaak vast.
import UIKit

/// Een lettergrootte in punten, geschaald zoals de tekstgrootte van iOS (body als maat), hooguit 1,6 keer. `tot`: een lagere
/// grens voor volle kaarten (vlucht, trein, widgets op het beginscherm), waar 1,6 keer de regels uit de kaart duwt (15 nov).
func meeschalend(_ punten: CGFloat, tot: CGFloat = 1.6) -> CGFloat {
  min(UIFontMetrics(forTextStyle: .body).scaledValue(for: punten), punten * tot)
}

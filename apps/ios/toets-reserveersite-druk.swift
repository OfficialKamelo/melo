// Drukt het invulscript af voor toets-reserveersite.mjs (Chrome): 20 november 2026, 19:00, 2 personen, Amsterdam.
import Foundation
@main struct Druk {
  static func main() {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    print(Reserveerinvul.script(datum: k.date(from: DateComponents(year: 2026, month: 11, day: 20)), tijd: "19:00", personen: 2, tijdzone: k.timeZone))
  }
}

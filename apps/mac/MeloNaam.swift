// De naam Melo goed geschreven na spraakherkenning (9 nov 2026): Fn-dicteren (Dicteren.swift) en de microfoon in de app
// (Spraak.swift). In beide versies van de app; los te toetsen in toets-dicteren.sh.
import Foundation

/// De naam goed: spraakherkenning schrijft Melo als "Mello" (9 nov: "je zegt melo als 'mello' houd daar rekening mee").
/// Hele woorden Mello, Mellow, Melow, Mélo en "Mel o" worden Melo, ook met 's of een komma erna. "Mellow yellow" wordt dan
/// "Melo yellow": dat is goed genoeg.
enum MeloNaam {
  private static let fout = try! NSRegularExpression(pattern: #"(?<![\p{L}\p{N}])(mellow|mello|melow|m[eé]lo|mel o)(?![\p{L}\p{N}])"#,
                                                     options: [.caseInsensitive])
  static func goed(_ t: String) -> String {
    fout.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "Melo")
  }
}

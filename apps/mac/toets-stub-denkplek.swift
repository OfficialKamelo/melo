// Alleen voor de swiftc-toetsen (toets-lijst.txt, 2 dec 2026): DenkplekApp.swift importeert Tinfoil, dat er met swiftc niet is.
// Melo.swift vraagt de chat aan DenkplekLijnen.antwoord; hier gaat die vraag naar de haak AltijdKluis.lijn, die een toets zelf zet.
// Zonder haak: een fout, zoals in de app zonder lijn. Niet in de app (project.yml neemt toets-*.swift niet mee).
import Foundation

enum DenkplekLijnen {
  static func antwoord(systeem: String, vraag: String, getypt: String? = nil, eerder: [ChatBericht] = [], beelden: [Data] = [], temperatuur: Double = 0.6) async throws -> String {
    try await AltijdKluis.antwoord(systeem: systeem, vraag: vraag)
  }
  /// MeloIngang.bereid (2 dec) roept deze aan; in een toets is er geen kluis om warm te houden of te openen.
  static func houdWarm() {}
  @MainActor static func startToegang() {}
  /// TaakmotorGemma.swift: zonder kluis het model op het toestel.
  static func model(toestel: @escaping TaakModel) -> TaakModel { toestel }
}

// Het model voor één stap van de takenmotor of de kluis (30 nov uit Taakmotor.swift gehaald, zodat Denkplek.swift los te toetsen is).
typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

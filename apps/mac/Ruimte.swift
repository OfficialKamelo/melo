import CoreGraphics

/// Vaste ruimtes in Melo (15 nov, "bouw de spacing"): alleen 4, 8, 16, 32 en 48.
/// Ruimte laat zien wat bij elkaar hoort: hoe dichter bij elkaar, hoe meer het één ding is.
enum Ruimte {
    /// 4: icoon bij zijn tekst, titel bij zijn ondertitel.
    static let tegen: CGFloat = 4
    /// 8: kopje of label boven zijn veld of kaart.
    static let bij: CGFloat = 8
    /// 16: items in één groep, binnenmarge van een kaart, de schermrand.
    static let groep: CGFloat = 16
    /// 48: tussen groepen (op de iPhone 32; de Mac heeft meer plek).
    static let sectie: CGFloat = 48
    /// 48: een hoofdknop of wisknop die los moet staan.
    static let los: CGFloat = 48
}

/// De ene schaal voor elke gap, marge en binnenruimte (29 nov: "pixels van gaps … 8, 16, 24, 32, 48, 64"; canvas Melo
/// strakker): 4, 8, 16, 24, 32, 48, 64 en daarboven stappen van 16. Ruimte hierboven noemt dezelfde maten naar hun gebruik.
enum Spacing {
    static let xs4: CGFloat = 4
    static let s8: CGFloat = 8
    static let m16: CGFloat = 16
    static let l24: CGFloat = 24
    static let xl32: CGFloat = 32
    static let xxl48: CGFloat = 48
    static let xxxl64: CGFloat = 64
}

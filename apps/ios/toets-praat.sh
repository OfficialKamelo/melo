#!/bin/sh
# Toetst keuze 3 van de maker (8 nov): "Praat met Melo" (PraatMeloIntent, achterkant, actieknop; in de simulator de proefvlag
# -praat) start het doorlopende spraakgesprek, niet één keer de microfoon. In de simulator "iPhone 17 Pro" met de Debug-bouw
# uit build/harnas; de microfoon is nagemaakt (-gesprekProef), de rest is echt. Met -praat start -gesprekProef het gesprek
# niet zelf (Chat.koppelGesprek): komt er een gesprek, dan kwam het van -praat.
set -e
cd "$(dirname "$0")"
U=${UDID:-2C80D557-8DCE-4BA9-9CB4-7F1794C460CA}
xcrun simctl install "$U" build/harnas/Build/Products/Debug-iphonesimulator/MeloProef.app
DATA=$(xcrun simctl get_app_container "$U" eu.kamelo.melo data)
LOG="$DATA/Library/Caches/proef-uitvoer.txt"
goed=0; fout=0
kijk() { if eval "$1"; then goed=$((goed+1)); echo "ok    $2"; else fout=$((fout+1)); echo "FOUT  $2"; fi; }
start() {
  rm -f "$LOG"; xcrun simctl terminate "$U" eu.kamelo.melo 2>/dev/null || true; sleep 1
  xcrun simctl launch "$U" eu.kamelo.melo -welkomGezien YES -chat -geenBeoordeling -AppleLanguages "(nl)" -AppleLocale nl_NL "$@" >/dev/null
  sleep 2; xcrun simctl launch "$U" eu.kamelo.melo -welkomGezien YES -chat -geenBeoordeling -AppleLanguages "(nl)" -AppleLocale nl_NL "$@" >/dev/null
}
# 1. Met -praat: het gesprek start, Melo antwoordt hardop en luistert daarna weer.
start -praat -gesprekProef "Hoeveel is 12 keer 14"
for i in $(seq 1 60); do grep -q "spreekt → luistert" "$LOG" 2>/dev/null && break; sleep 1; done
kijk 'grep -q "stand uit → start" "$LOG"' "-praat start het gesprek"
kijk 'grep -q "stuur beurt 1: Hoeveel is 12 keer 14" "$LOG"' "de gesproken vraag gaat als beurt 1"
kijk 'grep -q "antwoord beurt 1:.*168" "$LOG"' "antwoord 168"
kijk 'grep -q "denkt → spreekt" "$LOG"' "Melo spreekt het antwoord uit"
kijk 'grep -q "spreekt → luistert" "$LOG"' "daarna luistert Melo weer (doorlopend gesprek)"
# 2. Zonder -praat en zonder -gesprekProef: geen gesprek vanzelf (een onbekende vlag houdt de start gelijk).
start -gesprekProefUit
sleep 6
kijk '! grep -q "stand uit → start" "$LOG" 2>/dev/null' "zonder Praat met Melo start er geen gesprek"
# 3. Vraag Melo blijft één vraag: de intent zet geen praat (Intenties.swift) en het venster blijft het typvenster.
kijk '! grep -q "praat = true" App/Intenties.swift' "Vraag Melo (Intenties.swift) zet geen gesprek aan"
kijk 'grep -q "VraagOpener.gedeeld.praat = true" Widget/NieuweVraag.swift Widget/GesprekActiviteit.swift' "PraatMeloIntent vraagt om praten"
kijk 'grep -A6 "private func praatAlsGevraagd" App/Chat.swift | grep -q "gesprek()"' "praten start gesprek(), niet Spraak.begin"
xcrun simctl terminate "$U" eu.kamelo.melo 2>/dev/null || true
echo; echo "$goed goed, $fout fout"
[ "$fout" = 0 ]

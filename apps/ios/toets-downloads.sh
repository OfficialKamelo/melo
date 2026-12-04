#!/bin/sh
# App Review 4.2.3(ii) (10 nov 2026): grote modellen pas na een tik op een knop waar de grootte bij staat.
#   Gemma 4 E2B (KleinModel, ~2,7 GB)  knop "Zet het op mijn iPhone (…)"  (was al zo)
#   Gemma 4 E4B (GrootModel, 5,2 GB)   Instellingen › Slimmer bij moeilijke vragen › Haal op
#   Parakeet/Voz (VozOor, 337 MB)      Instellingen › Nauwkeuriger spraak › Haal op
#   SDXL (EigenBeeld, 3 GB)            Instellingen › Foto-echte plaatjes › Haal op
# Leest de bronnen; bouwt niets.   sh toets-downloads.sh
cd "$(dirname "$0")"
goed=0; fout=0
check() { if [ "$1" = 0 ]; then goed=$((goed+1)); else fout=$((fout+1)); echo "MISLUKT: $2"; fi; }
nee() { [ "$1" != 0 ]; }

# E4B: standaard niet vanzelf; alleen haalOp() zonder `stil` zet het aan.
grep -q 'forKey: "grootModelZelf") as? Bool ?? false' App/GrootModel.swift; check $? "GrootModel.zelf staat niet standaard uit"
grep -q 'guard Self.past, Self.zelf, !Self.opgehaald' App/GrootModel.swift; check $? "misschienOphalen kijkt niet naar zelf"
grep -q 'if Self.zelf, wifi' App/GrootModel.swift; check $? "zetKlaar kijkt niet naar zelf"
grep -q 'if !stil { Self.zelf = true }' App/GrootModel.swift; check $? "Haal op zet zelf niet aan"

# Voz: niets ophalen zonder tik.
grep -q 'if !Voz.isDownloaded(), !Self.mag { return }' App/VozOor.swift; check $? "VozOor.bereid haalt op zonder tik"
grep -q 'UserDefaults.standard.bool(forKey: "vozOphalen")' App/VozOor.swift; check $? "VozOor.mag niet standaard uit"
grep -q 'VozOor.gedeeld.haalOp()' App/Instellingen.swift; check $? "geen knop Haal op voor spraak in Instellingen"

# SDXL: zetKlaar haalt niet zelf op; alleen de knop in Instellingen.
ZK=$(awk '/func zetKlaar\(illustratieTotDan/,/^  }$/' App/EigenBeeld.swift)
printf '%s\n' "$ZK" | grep -q 'haalOp()'; nee $?; check $? "EigenBeeld.zetKlaar roept haalOp() aan"
n=$(grep -rn 'EigenBeeld.gedeeld.haalOp()\|model.haalOp()' App Gedeeld | grep -c 'BeeldModelRij\|Instellingen.swift')
[ "$n" -ge 1 ]; check $? "geen knop Haal op voor het beeldmodel in Instellingen"
grep -rn '\.haalOp()' App Gedeeld | grep -v 'Button(\|Maak Melo slimmer\|App Review 4.2.3\|Instellingen.swift\|WhatsApp\|func haalOp\|-haalGrootOp\|-haalKleinOp\|VozOor.swift' | grep -q .; nee $?
check $? "een haalOp() buiten een knop: $(grep -rn '\.haalOp()' App Gedeeld | grep -v 'Button(\|Maak Melo slimmer\|App Review 4.2.3\|Instellingen.swift\|WhatsApp\|func haalOp\|-haalGrootOp\|-haalKleinOp\|VozOor.swift' | head -2)"

# De grootte staat bij elke knop.
grep -q 'Eén keer ophalen (\\(VozOor.grootte))' App/Instellingen.swift; check $? "grootte spraakmodel niet bij de knop"
grep -q 'Eén keer ophalen (3 GB' App/Instellingen.swift; check $? "grootte beeldmodel niet bij de knop"
grep -q 'Eén keer ophalen (\\(GrootModel.grootte))' App/Instellingen.swift; check $? "grootte E4B niet bij de knop"
grep -q 'Maak Melo slimmer (\\(KleinModel.grootte))' App/KleinModel.swift; check $? "grootte E2B niet bij de knop"
grep -q '"\\(KleinModel.grootte), via wifi"' App/EersteStart.swift; check $? "grootte niet in beeld voor het ophalen in de eerste start"

echo "$goed geslaagd, $fout mislukt"
[ "$fout" = 0 ]

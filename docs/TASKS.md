# TASKS — Rana Sandbox (Approccio L4-First)

**Regola d'oro:** Ogni fetta si chiude **solo dopo un test giocato a mano dentro Godot 4.8 (L4)**. Non passare al passo successivo finché quello attuale non è comodo e divertente da toccare.

---

## Setup Editor (Completato)

* [x] Assegnare i tasti in `Project Settings -> Input Map`.
* [x] Creare `scenes/test_arena.tscn` e `scenes/player.tscn` base.

---

## Slice 0 — Test Estetico Lampo (Opzionale, 1 pomeriggio)

* [ ] 1 piccolo prop Blockbench + palette texture 16x16 + materiale condiviso `.tres` con cel-shading/Contact Shadows in `test_arena.tscn`.

---

## Slice 1 — La Rana & La Presa (Settimana 1)

* [x] `PlayerController.gd`: movimento a terra fluido, controllo in aria generoso, salto caricato da rana.
* [x] `CameraRig.gd`: passaggio istantaneo 1ª ↔ 3ª persona + braccio in 1ª persona.
* [x] `Grabber.gd`: raycast con `intersect_ray_into`, presa fisica, rotazione 45° (+ libera con `Alt`), snap magnetico base.
* [x] `PartUnit.gd` + `AssemblyGraph.gd` + `ContraptionBody.gd`: incollaggio composto, stacco con split isole, chiodo/ancoraggio (`G`).
* [ ] **Check L4:** Apri `test_arena.tscn` e costruisci una rampa/ponte improvvisato su cui saltare con la Rana (e verifica il feel di presa/incollaggio!).

---

## Slice 2 — I Primi 2 Pilastri in 1 Stanza (Settimana 2–3)

* [ ] `PhysicsTickManager.gd` (tick 4–10 Hz).
* [ ] `ThermalComponent.gd`: Fuoco + oggetti scaldabili + Ventola (regola `20%` fuoco sotto ventola vs `70%` flusso incanalato).
* [ ] `ElectricNode.gd` + `ElectricGrid.gd`: Batteria, Interruttore, Ventola/Luce + stesura cavi rapidi A→B + legame temperatura/sovraccarico.
* [ ] 1 Mini-Quest Black Box: `QuestValidator.gd` (consegna oggetto da `Area A` ad `Area B`, modalità colpo singolo e flusso a finestra temporale).
* [ ] **Check L4:** Risolvi la consegna costruendo un accrocchio alimentato o termico, senza bug frustranti.

---

## Slice 3 — Espansione Modulare (Settimana 4+)

* [ ] **Corde elastiche** e rottura legami `AssemblyGraph` per calore/forza (Colla che si scioglie).
* [ ] **Griglia Sparsa Aria 3D** (isolamento stanze) + **Conduttività ai contatti** (scarpe isolanti).
* [ ] **Fluidi a Sfere (`FluidSim` + `FluidRenderer`)** + Contenitori + Tubi.
* [ ] **Agganci Esterni sul Telaio** + **Zaino Griglia 2D stile RE4** + `ItemData` `.tres`.
* [ ] **Sconfitta senza perdita oggetti** (Recupero al Faro + riparazione moduli) & Co-op Revive.
* [ ] **Mondo Ibrido:** Regioni Normali (Mantelli) vs Anomale (Strutture rinnovabili con Autodistruzione), Guardiani a sensore singolo, Il Caos, Bivio Twist, Co-op Drop-in, Endgame *Noita*.
# ARCHITECTURE — Rana Sandbox (Godot 4.8)

Riferimento di design: `docs/Design Document.md`.
Questo file definisce le convenzioni tecniche condivise tra sviluppatore, AI (ReptClip) e AI locale (Deepseek).

---

## 1. Regole Architetturali (Non negoziabili)

1. **Una sola verità fisica (Jolt 3D):** Nessun `WorldState` parallelo in `RefCounted` per posizioni o collisioni. Le entità fisiche sono scene Godot (`RigidBody3D`, `CharacterBody3D`, `Area3D`) con nodi Componenti figli.
2. **Tipizzazione statica ovunque:** Usare `class_name` reali e tipi espliciti (`untyped_declaration=2`). **Vietato** nascondere servizi dietro proprietà `Variant`.
3. **Logica separata da Visuals/UI:** I sistemi calcolano dati/stati fisici; `Renderer`, shader, particelle e UI leggono stati o ascoltano segnali tipizzati. Nessun `match` sui singoli ID/verbi nella UI (i testi/profili vengono dai dati o dai componenti).
4. **Data-Driven (`Resource`):** Statistiche, dimensioni griglia RE4, proprietà termiche/elettriche e scene di riferimento stanno in file `.tres` (`ItemData.gd`), non hardcodate in script.
5. **Tick separati dal rendering/fisica 60 Hz:** Calore, griglia aria 3D, grafo elettrico e propagazione fluidi girano su un tick leggero (`4–10 Hz`) coordinato da `PhysicsTickManager`.
6. **Zero burocrazia inutile:** Niente `CommandBus` su movimento/mira continui (eventi/comandi solo su azioni discrete chiave e futuro co-op). Nessun limite artificiale di righe per file: dividere per responsabilità reale. Test unitari solo per matematica e grafi puri + 1 smoke test.

---

## 2. Struttura Cartelle

    scenes/
      test_arena.tscn      # Arena di test L4 iniziale
      player.tscn          # Rana nella Cupola (CharacterBody3D)
      objects/             # Pezzi fisici assemblabili (blocchi, batterie, ventole...)
      ui/                  # HUD minimo, zaino RE4, prompt contestuali
    src/
      player/              # PlayerController, CameraRig, Grabber, ChassisMounts
      components/          # Attachable, ThermalComponent, ElectricNode, FluidContainer
      systems/             # PhysicsTickManager, AssemblyGraph, AirGrid3D, ElectricGrid, FluidSim, FluidRenderer, QuestValidator, ChaosDirector
      data/                # Classi Resource (ItemData.gd, BondDef.gd, ecc.)
    data/                  # Risorse .tres concrete
    assets/                # Modelli Blockbench (.glb), palette texture, shader, audio
    tests/                 # Unit test matematici/grafi puri + smoke test scena

---

## 3. Gerarchia Scene Base (Slice 1–2)

### `Player` (`CharacterBody3D`)
* `CollisionShape3D` (capsula)
* `VisualRig` (`Node3D` — corpo cupola, 2 piedini rigidi, pinza)
* `FirstPersonPivot` (`Node3D` → `Camera3D` + `RayCast3D` presa)
* `ThirdPersonArm` (`SpringArm3D` → `Camera3D`)
* `ChassisMounts` (`Node3D` — agganci esterni fisici + riferimento zaini)

### `WorldPart` (es. Tavola, Batteria, Ventola, Fuoco — `RigidBody3D`)
* `MeshInstance3D` + `CollisionShape3D` (sempre forme primitive: box/sfera/capsula)
* `Attachable` (opzionale: punti magnetici/snap `Marker3D` e massa/fragilità)
* Componenti sistemici figli opzionali: `ThermalComponent`, `ElectricNode`, `FluidContainer`

---

## 4. Pattern Chiave

* **Incolla & Chiodi (`AssemblyGraph` + `ContraptionBody`):** Quando due o più `WorldPart` vengono incollati, le loro `CollisionShape3D` e mesh vengono unite sotto un unico `RigidBody3D` composto (zero catene instabili di `PinJoint3D`). Un grafo leggero traccia i legami (`Colla`, `Chiodo`, `Corda`) con soglie di forza e temperatura per staccare i rami quando cedono.
* **Raycast in Godot 4.8:** Per raycast ripetuti (mira pinza, occlusione vento/calore, snap) preferire `intersect_ray_into` riutilizzando `PhysicsIntersectRayResult3D` per evitare allocazioni inutili.
* **Fluidi:** `FluidSim` / `FluidBlob` simula sfere fisiche su Jolt + fusione a riposo; `FluidRenderer` gestisce la resa grafica in modo sostituibile (sfere oggi → Metaball domani).

---

## 5. Regole di Coordinamento AI (ReptClip & Deepseek)

* Aggiornare questo file ogni volta che cambia una classe pubblica, un segnale o la struttura di una scena.
* **Prima di usare Deepseek sul PC:** Fare sempre un commit Git. Assegnare a Deepseek solo task recintati su file singoli, `.tres` ripetitivi o verifiche CLI (`godot --headless --quit`), mai modifiche architetturali trasversali non concordate.

---

## 6. Snapshot Slice 1 (Configurazione & Contratti Correnti)

* **Layer Fisici (`project.godot`):** `1=World`, `2=Player`, `3=Parts` (`4`), `4=HeldParts` (`8`).
  * `Player`: layer `2`, mask `5` (`World + Parts`).
  * `ContraptionBody`: sempre su layer `4` (`Parts`), mask `5` (`World + Parts`) a riposo e mask `7` (`World + Player + Parts`) quando tenuto in mano (collisione simmetrica con gli altri `Parts` e col giocatore in Jolt).
* **InputMap:** `move_forward/back/left/right` (`WASD`), `jump` (`Spazio`), `toggle_camera` (`V`), `grab` (`Click Sx / E`), `attach` (`Click Dx / F`), `rotate_piece` (`R`, `Shift+R` asse X), `anchor_piece` (`G`), `advanced_mode` (`Alt`), `toggle_auto_orient` (`T`, registrato a runtime da `Grabber`).
* **Scene presenti:** `scenes/player.tscn`, `scenes/test_arena.tscn`, `scenes/objects/part_{cube,plank,iron,ice,rubber,monolith}.tscn`.
* **Regole chiave implementate in Slice 1:**
  * `PlayerController`: salto caricato da rana, controllo in aria, spinta laterale sui `RigidBody3D` pesata sulla massa, attrito/rimbalzo letti dal `PhysicsMaterial` sotto i piedi, velocità e salto scalati sul peso sollevato (`10..60 kg`, micro-saltino minimo garantito).
  * `Grabber`: mira sempre da `FirstPersonPivot`, raycast/shape query `*_into` senza allocazioni, auto-orientamento anti-compenetrazione (`T`), presa immobile arancione per `>= 120 kg` (`max_lift_mass`) e per oggetti sotto i piedi (`block_standing_lift = true`), più memoria recente per `PartUnit` (`_recent_parts`, persistente attraverso `merge_from`/`detach_part`) che blocca il salto sulle superfici appena rilasciate.
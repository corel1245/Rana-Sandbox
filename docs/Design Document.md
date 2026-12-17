# GAME DESIGN & ARCHITECTURE BLUEPRINT
*(Progetto provvisorio: **Weird-Science Frog Sandbox** · Motore: **Godot 4.8** + Blockbench 3D)*

---

## 1. Identità, Loop & Progressione (Game Design)

### Concetto in una frase
Un **sandbox d’avventura sistemico 3D** (*"Tears of the Kingdom con un focus molto maggiore sulla fisica e sui sistemi del mondo"*), giocabile in **Singleplayer e Co-op drop-in**. Nei panni di una **Rana/Camaleonte scienziato pazzo dentro una cupola meccanica**, esplori un mondo **Weird Fantasy** a bassa tecnologia combinando materiali artigianali e moduli anomali attraverso **4 pilastri fisici**, affrontando le reazioni di una forza entropica chiamata **Il Caos**.

### Mondo, Ritmo & Obiettivo
* **Ambientazione (No Sci-Fi cliché, No Fantasy classico):**
  * **Regioni Normali:** Atmosfera rurale/fiabesca surreale, abitate dai **"Mantelli"** (NPC incappucciati semplici da modellare/animare, superstiziosi, che non capiscono la scienza). Offrono **elementi base/artigianali** e richieste/quest.
  * **Regioni Anomale:** Colori, luci e nebbie alterate via shader. Contengono le **Strutture Rare** da cui estrarre **Moduli Tecnologici impossibili** (non craftabili da zero).
* **Generazione Ibrida & Campagna Compatta (10–15h):** Luoghi e strutture curati a mano assemblati con distribuzione procedurale di biomi, risorse e anomalie. Si alternano **esplorazione tranquilla** (dove si impara osservando reazioni naturali nell'ecosistema) e **sfide di ingegneria/logistica** (*Andata ≠ Ritorno* per i carichi con vincoli di peso/calore/fragilità).
* **Strutture Rare Rinnovabili:** Puoi estrarre il loot e portarlo fuori; quando vuoi (o **in automatico** in siti instabili) attivi l'**Autodistruzione** per far collassare la struttura e farne emergere una nuova altrove (loot raro mai esauribile).
* **Progressione senza livelli XP (Drop-in Co-op ready):**
  * Il personaggio è sempre alla pari; la progressione vive nei **Progetti/Strutture del Mondo** e negli **Oggetti Fisici trasferibili** (un amico entra in qualsiasi momento e riceve subito attrezzatura).
  * I progetti di crafting si scoprono **assemblando direttamente** nel mondo, **analizzando/smontando** relitti, o salvando automaticamente le reazioni riuscite in un Diario condiviso. **Riciclo al 100%** quando smonti ciò che hai costruito.
* **Regista ("Il Caos"), Bivio del Twist & Endgame stile *Noita*:**
  * Un pizzico di vera magia/entropia (non usabile dal giocatore) spinge indietro quando accumuli troppo "Ordine" o abusi di una strategia: **blocca/contamina nodi locali** invece di distruggere ore di lavoro.
  * **Bivio Fisso dopo l'Early Game:** Una scelta fisica nel mondo divide la partita tra percorso "Contenimento" e percorso "Sperimentazione Proibita" (entrambi validi anche per i novizi; chi conosce il Twist sceglie consapevolmente dopo l’early game, e **Il Caos prende nota** adattando le sue reazioni).
  * **Endgame opzionale (*Noita*):** Varchi verso **nuovi Seed/Mondi Paralleli** portando con sé i propri gadget rotti per sperimentare o sfidare regole più estreme.
  * **Doppia Via per gli Oggetti Complessi (Esploratore vs Laboratorio):**
    * *Via dell'Esploratore:* Ottieni i Moduli complessi già pronti come ricompensa diretta da quest dei Mantelli e Strutture Rare (ottimo per chi preferisce viaggiare e giocare più leggero).
    * *Via del Laboratorio:* Costruisci stazioni di sintesi/ricerca alla base (con costi di energia, calore e spazio) per fabbricare moduli complessi dai materiali grezzi, sperimentare varianti e sbloccare in late-game **versioni portatili** di alcune stazioni. Le Strutture Rare restano comunque utili anche allo scienziato perché forniscono i **prototipi/schemi** da analizzare.
 
**Obiettivo Finale a Milestones (Modello *Mario Odyssey* → Cuore del Caos):**
  * Per arrivare al Finale serve raggiungere una soglia parziale di **Imprese/Milestones Uniche** di nature diverse (es. **12 su ~24–30 disponibili**, senza obbligo di 100%), divise in **4 categorie**: *Esplorazione Anomala* (1 per archetipo di struttura), *Mantelli/Logistica*, *Prove Fisiche/Laboratorio* e *Guardiani/Caos*.
  * In questo modo nessuno è obbligato a fare attività che non ama, si evita il farming ripetitivo dello stesso trucco facile e in co-op ci si può dividere su fronti diversi.
  * **Al 50% della soglia** scatta il **Bivio Fisso del Twist**; **al 100%** si apre l'accesso al **Cuore del Caos**, che porta al finale *Contenimento* oppure allo sblocco dell'**Endgame stile *Noita*** (varchi verso nuovi Seed/Mondi Paralleli).


---

## 2. Il Protagonista, i Sistemi & le Sfide

### Personaggio: Rana/Camaleonte nella Cupola (1ª ↔ 3ª Persona)
* **Movimento:** Telaio a **2 gambe/piedini rigidi corti** (niente sfera rotolante) + **salto caricato da rana** con ottimo controllo in aria per atterrare sulle strutture.
* **Strumenti:** **1 braccio-pinza meccanico** (eventuale seconda pinza o lingua elastica in futuro).
* **Visuale:** Toggle libero **1ª persona** (pulita, poi **vetro reattivo** ai bordi per brina/calore/crepe/schizzi) ↔ **3ª persona**.
* **Inventario a Doppio Strato:**
  1. **Agganci Esterni Visibili sul Telaio:** Per moduli, serbatoi *e gli zaini stessi* (peso fisico reale e interazione coi sistemi).
  2. **Zaino a Griglia 2D stile *RE4*:** Veloce anche in co-op senza pausa (eventuali regole di adiacenza stile *Backpack Battles*).
* **Sconfitta senza frustrazione (Opzione A + Co-op Revive):** Zero perdita di oggetti permanenti e zero camminate da 15 minuti. Rientri al Faro/Campo Base vicino con riserve scariche e moduli esterni da riparare velocemente; in co-op gli amici possono rianimarti sul posto.

### I 4 Pilastri Fisici + Regola "20% / 70% / 120%"
1. **Cinetica & Fissaggi:** Massa, spinte, attrito (`PhysicsMaterial`). **Colla** (unisce pezzi, debole a urti e si scioglie al calore), **Chiodi** (forti, ancorano a terra/legno), **Corde** (flessibili, uniscono e ancorano con più setup).
2. **Energia & Logica Semplice:** Cavi rapidi A→B, batterie, sensori, interruttori. **Conduttività ai contatti** (scarpe isolanti proteggono i piedi finché non chiudi un circuito con la pinza).
3. **Termodinamica & Pressione:** Temperatura sugli oggetti + **Griglia Sparsa Aria 3D** (celle ~1.5m con valore di isolamento -> chiudi e isoli una stanza per scaldarne l'aria interna!) + legge dei gas nei serbatoi.
4. **Fluidi & Reagenti (Acqua, Olio, Schiuma, Gas):** Contenitori a numeri ↔ **Sfere Fisiche Grossolane su Jolt** (`FluidBlob`) che scorrono, galleggiano per densità, conducono/isolano, fanno onda e si fondono a riposo (con **Renderer separato** pronto per future Metaball).
* **Spezie leggere (non pilastri giganti):** `Rumorosità` e `Luminosità` come attributi/trigger locali.
* **Scala di Complessità (es. Fuoco + Ventola):**
  * **~20% (Buon senso visivo):** Fuoco direttamente sotto la ventola → gira piano.
  * **~70% (Incanalato/Circuito):** Camino/tubo o circuito elettrico → resa piena e controllabile.
  * **~120% (Scienziato Pazzo):** Caldaia chiusa + vapore in pressione + raffreddamento → potenza estrema con rischio di esplosione.
* **Regola Oggetti:** Oggetti **Plug-and-Play** (comodi, pronti all'uso) hanno sempre tetto basso; **Enabler & Payoff** sistemici li surclassano.

### Costruzione UX, Quest & Minacce
* **Building Ibrido:** Incollaggio libero stile *Ultramano* (snap magnetico + 45°/90°) + **Modalità Avanzata** (angoli fini e punti magnetici custom) + ancoraggio a terra con Chiodi/Corde + Cavi/Tubi A→B. **Budget del Mondo condiviso** (+ auto-despawn detriti comuni a terra) giustificato dalla repulsione del Caos verso troppo Ordine.
* **Quest Dinamiche "Black Box" (usate con misura):** Non ispezionano cosa hai costruito, solo l'esito da A a B:
  * **Flusso/Throughput** (es. *5 consegne negli ultimi 150s*), **Affidabilità Rigida** (passeggeri/carichi fragili), **Colpo Singolo**.
* **Distruttibilità Selettiva (fase successiva):** Strati/pareti/pilastri prefabbricati che si frantumano lasciando **2–4 macigni fisici** riutilizzabili (niente motore voxel pesante alla *Dirt Town*).
* **Minacce:** Ostacoli ciclici → **Guardiani a Sensore Singolo** (Termico, Magnetico, Parassita del Caos — movimenti semplici/fluttuanti senza pathfinding complesso) → eventuali nemici ostili anti-spugna con debolezze fisiche e drop utili.

---

## 3. Lezioni dal Codice Precedente (*Matrix - Tensor*) — Cosa Tenere vs Cosa Cambiare

*Questa sezione sostituisce l'intero archivio XML precedente:*

* **COSA TENERE (Punti di forza di *Matrix - Tensor*):**
  1. **Data-Driven via `Resource` (`.tres`):** Oggetti, ricette e profili di interazione vivono in risorse editabili, mai in costanti o `if id == ...` dentro il codice.
  2. **Architettura a Componenti & Handler:** Piccoli moduli specializzati che comunicano tramite interfacce/messaggi comuni invece di script monolitici pieni di eccezioni.
  3. **Tipizzazione rigorosa (`project.godot`):** `untyped_declaration=2` (errore) + warning `unsafe_*` attivi per impedire all'AI di generare bug silenziosi.
  4. **Disaccoppiamento UI & Visuals:** Feedback visivi, audio e UI leggono stati o ascoltano segnali senza mai scrivere logica di gioco.

* **COSA NON RIPETERE (Perché *Matrix - Tensor* ha creato attrito e blocco):**
  1. **Niente Doppia Realtà (`RefCounted` headless vs Fisica 3D):** In *Matrix - Tensor* c'erano ~900 righe per specchiare a mano posizioni e collisioni tra `WorldState` e Godot, generando discrepanze e un calo a 5 FPS al sync. Nel nuovo gioco **Jolt Physics 3D (Godot) È l'unica verità fisica**: le entità sono `RigidBody3D`/`CharacterBody3D` con **nodi Componenti figli**.
  2. **Niente "Zuppa di `Variant`":** Evita di nascondere 24 servizi dietro proprietà `Variant` (come in `WorldContext`) per aggirare cicli statici. Usa **`class_name` tipizzati reali** così il compilatore cattura subito gli errori dell'AI.
  3. **Niente `CommandBus` su ogni micro-input continuo:** Usa comandi/RPC puliti solo per azioni discrete significative (attacca/stacca, crafta, sposta nello zaino, avvia quest), non per ogni passo di movimento o mira.
  4. **Zero `match` nella UI:** A differenza di `hud.gd`, i testi dei prompt e delle interazioni arrivano direttamente dai dati/componenti dell'oggetto puntato.
  5. **Stop all'Impalcatura Gigante prima del Gioco (Regola L4-First):** In *Matrix - Tensor* c'erano ~12.300 righe tra test, Golden JSON, doc di processo e ratchet Python (con file compressi artificialmente a 398–399 righe) e **0 meccaniche verificate giocando (L4)**. Nel nuovo gioco: **test unitari solo sulla matematica/grafi puri** + **1 smoke test** + **solo 3 file guida** (`DESIGN.md`, `ARCHITECTURE.md`, `TASKS.md`), e si gioca in prima persona **ogni settimana**.

---

## 4. Architettura Base per Godot 4.8 (Pronta per Cambiamenti Futuri)

* **Engine:** **Godot 4.8** (Jolt 5.6.0 predefinito, query `intersect_ray_into` senza allocazioni per raycast continui, rimozione nodi figli velocizzata per fluidi/detriti, Contact Shadows & Multi-bounce AO per i props Blockbench, Decal animate, `Trail3D`, `Theme` sound effects per la griglia RE4, serializzazione `.tscn` su più righe amica di Git/AI).
* **Regola d'oro anti-tragedia ("Dati/Simulazione ≠ Renderer"):**
  * *Assemblaggi:* Incolla/inchioda i pezzi fondendo le shape dentro **un unico `RigidBody3D` composto** + un leggero **Grafo di Legami** in memoria (che stacca un ramo se calore o forza superano la soglia del legame!). Niente catene instabili di `PinJoint3D`.
  * *Tick separati (4–10 Hz):* Termodinamica, Griglia Sparsa Aria 3D, Grafo Elettrico e Propagazione Fluidi girano su un tick leggero, separati dal movimento a 60 Hz.
  * *Visuals sostituibili:* Esempio fluidi — `FluidSim` / `FluidBlob` gestisce posizione, raggio, densità, temperatura; `FluidRenderer` disegna oggi sfere lucide e domani shader Metaball toccando **un solo file**.

### Ordine di Lavoro Consigliato (Anti-Sconforto — Prime Settimane)
1. **Test Estetico Lampo (1 pomeriggio):** 1 prop Blockbench + 1 rana/cupola base + shader stilizzato + Contact Shadows in Godot 4.8.
2. **Fetta Giocabile 1 — La Rana & la Presa (Settimana 1):** Movimento 2 gambe + salto caricato + 1ª/3ª persona + pinza che afferra, ruota (snap 45° + modalità fine) e incolla/inchioda 2 oggetti.
3. **Fetta Giocabile 2 — I primi 2 Pilastri in 1 Stanza (Settimana 2–3):** Fuoco/Calore + Ventola (`20% / 70%`) + Batteria/Cavo A→B + 1 Quest Black-Box (porta oggetto da A a B). *Giocaci subito!*
4. **Espansione a Strati (Settimana 4+):** Griglia Aria 3D → Sfere Fluide + Tubi → Zaino RE4 & Agganci → Regioni Normali vs Anomale + Strutture Rinnovabili → Caos & Bivio Twist → Co-op & Mondi Paralleli.
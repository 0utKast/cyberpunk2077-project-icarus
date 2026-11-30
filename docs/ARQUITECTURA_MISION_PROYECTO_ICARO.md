# Arquitectura de Campaña y Aprendizajes Heredados — Proyecto Ícaro (*Project Icarus*, Fase 2)

> **Propósito:** Documentar la arquitectura técnica de la campaña de 5 actos descrita en [NOVELA_NARRADA_PROYECTO_ICARO.md](NOVELA_NARRADA_PROYECTO_ICARO.md) aplicando desde el primer día todas las soluciones verificadas en los mods previos (`crimson_veil`, `dead_channel`, `chispa_nc`, `ghost_echo`) y asegurando compatibilidad estricta **100 % Juego Base 2.x (`0 ep1`)** y **Open Permissions**.

---

## 1. Auditoría de Aprendizajes Heredados de Mods Previos

| Problema histórico detectado | Memoria (`CP77-EP-*`) | Solución obligatoria desde el Día 1 en `project_icarus` |
| :--- | :--- | :--- |
| NPCs empotrados dentro de máquinas Drop Point, encima de toldos callejeros o vagando lejos del marcador `[F]`; calzadas con tráfico; zonas inaccesibles | `CP77-EP-078`, `CP77-EP-080` | **Prohibido** deducir puntos urbanos desde `03_night_city.mappins` / `poimappins`. Toda escena terrestre usará captura CET en vivo (**Opción A**) + auditoría 3D de `.streamingsector` binarios con `scripts/audit_streamingsector_spot.py` (**Opción B**: `0` obstáculos/techos en `2.3–3.0 m`, `0` bandas/seguridad en `35 m`, separación `>= 2.5 m` respecto a `worldAISpotNode` vanilla). Raycast urbano acotado `<= Z + 0.55 m / -2.20 m` (nunca `+2.50 m`). Todo NPC de diálogo irá anclado con `WorkspotAnchor` + guardia de deriva. |
| Repetición de ubicaciones entre mods del repositorio | `CP77-EP-077` | Separación mínima **`>= 250 m`** respecto a las 24 ubicaciones ocupadas en [REGISTRO_LOCALIZACIONES_MODS.md](../../../docs/REGISTRO_LOCALIZACIONES_MODS.md). Radar de distancia integrado en vivo en el panel CET de `ProjectIcarus`. |
| Jefe o enemigo estático en workspot (`Civilian_Passive` + `Immortal`) incapaz de pasar a combate limpio o dejando barra de jefe al 1 % | `CP77-EP-079` | Nunca convertir in-situ un NPC pasivo inmortal en enemigo dentro de un workspot `loopInfinitely=1`. Destruir el actor de escena (`SendFastExitSignal` + `ClearWorkspotCommand` + `StopNpcInWorkspot` + `DeleteDynamicEntity`) y spawnear un clon o escuadrón de combate limpio (`ReactionPresets` hostil, sin `Immortal`), limpiando entidades al evacuar la zona. |
| Armas icónicas TweakXL atascadas en Tier 1 al mejorar en Fabricación | `CP77-EP-084` | Blueprint icónico explícito + `Quality.IconicItem` + `!remove` de los 8 grupos no icónicos heredados + `!append-once Items.IconicQualityRandomization`. *(Aplicado de forma preventiva sobre `Items.IcarusAerialCarbine` en Hito 2.0).* |
| El quest mod fuerza re-seguimiento cuando el jugador desmarca misiones (`Untrack Quest Ultimate #6328` o diario vanilla) | `CP77-EP-085` | Jamás forzar `TrackQuestObjective` cuando `!IsDefined(jm.GetTrackedEntry())`. `IsIcarusQuestTrackedInJournal()` devolverá `false` si `tracked` es nulo, y `QuestMappinController` / `MinimapQuestMappinController` ocultarán sus pines al desmarcar. |
| Bloqueo de ~67,7 s al arrancar por validación síncrona de miles de IDs en 19 locales duplicados | `CP77-EP-075` | Generar `files/r6/audioware/ProjectIcarus/ProjectIcarus.yaml` únicamente con los **3 locales activos** (`es-es`, `es-mx`, `en-us`) en lugar de 19 idiomas duplicados (opcional `--all-locales` solo si hiciera falta), ahorrando ~65 s por arranque, junto a la guarda de `150 ms` tras `Session/Ready` y `affectedByTimeDilation = false`. |
| Paneles CET superpuestos en el overlay | `CP77-EP-074` | Norma de ventana única activa: `showPanel = true` en el mod en desarrollo (`ProjectIcarus`), botón nativo de cierre (`keepOpen == false`) y hotkey `icarus_toggle_panel`. |
| Desfase de subtítulos, cajas rotas de 1 opción y fallos de lip-sync o CTD en `.workspot` | `CP77-EP-019`, `CP77-EP-028`, `CP77-EP-064`–`066`, `CP77-EP-076` | Hubs de 1 opción con estilo `LinearWipe_0`; opciones azules (`isQuestYellow = false`) para preguntas/lore y amarillas (`isQuestYellow = true`) para avance. Voces con `scnDialogLineType.Invisible` y subtítulos `Regular` paginados (`<= 140` bytes UTF-8) con `CRUID` monotónico propio. JALI 30 FPS con `loadingHandles` 1:1 exactos en cada `.workspot.json` para `0` CTDs `0xC0000005`. |
| Colisiones con Prólogo / Acto I (`SceneTier != 1`), crashes silenciosos por `wref<T>` o destrucción de slots | `CP77-EP-010`, `CP77-EP-062`, `CP77-EP-082`, `CP77-EP-083` | Gating estricto `SceneTier == 1` antes de lanzar holollamadas o escenas; no descartar jamás retornos `wref<T>`; nunca usar `TransactionSystem.InitializeSlots` (preservar `AttachmentSlots.IcarusHead` vía TweakXL); `0` referencias `ep1` auditadas automáticamente. |
| Atmósfera visual por escena sin romper mods de clima/LUT | `CP77-EP-081` | Usar VFX/entidades nativas (ej. pulso cian/carmesí de 4 s en Escena 2.2 y el hilo espectral atmosférico sobre Night City en Escena 3.2) sin tocar `.env`/LUT globales ni exigir ReShade obligatorio. |

---

## 2. Arquitectura Modular de Código y Activos (Fase 2)

```text
mods/project_icarus/
├── docs/
│   ├── NOVELA_NARRADA_PROYECTO_ICARO.md         # Biblia narrativa (5 Actos, 11 escenas)
│   └── ARQUITECTURA_MISION_PROYECTO_ICARO.md    # Este documento maestro
├── files/
│   ├── bin/x64/plugins/cyber_engine_tweaks/mods/ProjectIcarus/
│   │   ├── init.lua                             # Panel vuelo + Captura CET + Atajos de campaña
│   │   └── captured_coords.txt                  # Registro vivo de coordenadas capturadas
│   ├── r6/audioware/ProjectIcarus/
│   │   └── ProjectIcarus.yaml                   # Solo locales activos (es-es, es-mx, en-us)
│   ├── r6/scripts/ProjectIcarus/
│   │   ├── ProjectIcarus.reds                   # Motor antigravedad, cámara 1P/3P, zoom, Tifón-5
│   │   ├── ProjectIcarusAnimFeature.reds        # AnimFeatures de vuelo + LipSync JALI 30 FPS
│   │   ├── Core/
│   │   │   ├── IcarusQuestSystem.reds           # Estado central, mappins, Untrack compatible, props
│   │   │   ├── IcarusDialogAndSubtitles.reds    # Subtítulos <=140 B CRUID + hubs azul/amarillo
│   │   │   └── IcarusAudioBridge.reds           # Audioware puente + 150 ms Session/Ready + JALI sync
│   │   └── Acts/
│   │       ├── Act01_GhostBeacon.reds           # 1.1 Dante, 1.2 Taller Salgado, 1.3 Archivo + drones
│   │       ├── Act02_FourSeconds.reds           # 2.1 Inés, 2.2 Subestación + 2.2B Limbo (Alt `alt_echo`), 2.3 Despegue
│   │       ├── Act03_SilentWatch.reds           # 3.1 Torre 2022 + Valquiria-9, 3.2 Vigilancia Vera
│   │       ├── Act04_CloudPlatform.reds         # 4.1 Plataforma + Tifón-5, 4.2 Cara a cara Vera
│   │       └── Act05_AboveTheLights.reds        # 5.1 Azotea panorámica final + 5.2 Epílogo
│   └── r6/tweaks/ProjectIcarus/
│       ├── ProjectIcarus.yaml                   # Implante, Valquiria-9 (CP77-EP-084 OK), Tifón-5
│       ├── ProjectIcarusActors.yaml             # Salgado, Inés, Dante, Vera, drones y carroñeros
│       └── ProjectIcarusItems.yaml              # Objetos de misión (disco óptico, caja negra, módulo)
├── tools/
│   ├── build_icarus_hito12_assets.py            # Animaciones vuelo y cabezas 1P/3P
│   ├── build_icarus_hito14_weapon.py            # Mallas y texturas Valquiria-9 / Águila-4
│   ├── export_novela_docs.py                    # Generador TXT/PDF de la biblia narrativa
│   ├── generate_icarus_npcs_and_workspots.py    # 4 NPCs con apariencia bloqueada + JALI + workspots
│   ├── generate_icarus_entities.py              # Chasis inerte, CRTs, cajas presurizadas, hilo VFX
│   ├── generate_icarus_journal_and_loc.py       # .journal GPS amarillo + es-es / en-us JSON
│   └── generate_icarus_audio.py                 # 7 voces originales ElevenLabs/Audioware (ES + EN: Salgado, Inés, Dante, Vera, V, Narrador, Alt Cunningham `alt_echo`)
└── wolvenkit_src/archive/project_icarus/
    ├── animations/                              # Vuelo + *_lipsync.anims
    ├── animgraphs/                              # *_sermo.animgraph (JALI 30 FPS)
    ├── characters/                              # salgado, ines, dante, vera (.ent + .app)
    ├── entities/                                # Props interactivos, balizas y VFX de campaña
    ├── journal/                                 # project_icarus.journal
    ├── localization/                            # es-es.json / en-us.json
    └── workspots/                               # *_loop.workspot (loadingHandles 1:1)
```

### Convivencia entre Progresión de Campaña y Panel CET de Estudio
- **Juego normal:** Las recompensas se desbloquean orgánicamente siguiendo la historia (`Acto II.3` → `Items.IcarusGravFieldImplant`; `Acto III.1` → `Items.IcarusAerialCarbine` + `Scope` + `Silencer`; `Acto IV.1` → `Items.IcarusAerialArmCannon`; `Acto V.1` → consolidación narrativa definitiva). En fase final de campaña se condicionará si el inventario de pruebas en Viktor queda siempre activo o ligado a haber completado la misión / compra tras desbloqueo.
- **Panel CET:** Conservará los botones rápidos (`Instalar Implante`, `Entregar Valquiria-9`, `Instalar Tifón-5`) y sumará atajos de salto/reinicio por Acto para pruebas y captura de las 8 viñetas en 4K de la novela gráfica.

---

## 3. Las 9 Localizaciones a Capturar (Actos I–V)

Todas deben mantener **`>= 250 m`** de distancia respecto a las 24 coordenadas del registro maestro (comprobado en vivo por el radar del panel CET).

| # | Slot en Panel CET | Acto / Escena | Tipo de acceso | Requisitos geométricos y de entorno |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `1.1_Plaza_Dante_Suelo` | Acto I · Escena 1.1 (*La Baliza Fantasma*) | **A pie** | Plaza o terraza peatonal despejada (idealmente Watson), cero calzada con coches, suelo libre de puestos/toldos en `3 m`, espacio para Dante y un punto de baliza antiguo. |
| 2 | `1.2_Taller_Salgado_Suelo` | Acto I · Escena 1.2 (*El Taller del Dr. Salgado*) | **A pie** | Sótano comercial, cochera cerrada o rincón industrial aislado sin NPCs vanilla ni bandas en `35 m`; cabida para Salgado + mesa con chasis inerte + llegada de Dante. |
| 3 | `1.3_Archivo_Contratistas_Suelo` | Acto I · Escena 1.3 (*El Archivo de Contratistas*) | **A pie** | Nave o patio corporativo abandonado de acceso libre (sin puertas cerradas ni verjas bloqueadas) con cobertura para tiroteo contra carroñeros y drones + terminal del disco óptico. |
| 4 | `2.1_Refugio_Ines_Suelo` | Acto II · Escena 2.1 (*El Refugio de Inés «Bruma»*) | **A pie** | Azotea intermedia con escalera pública o patio residencial elevado y tranquilo, con hueco limpio para un pequeño rincón de monitores CRT y consola de escucha. |
| 5 | `2.2_Subestacion_Frontera_Suelo` | Acto II · Escenas 2.2 & 2.2B (*Los Cuatro Segundos / Limbo de la Frontera*) | **A pie → Bolsillo Digital** | Subestación eléctrica aislada accesible a pie, libre de patrullas vanilla encima del nodo de enlace; al conectar, transición a **Escena 2.2B** (bolsillo digital dedicado en ciberespacio estilo `CP77-EP-088` + `CP77-EP-059` con silueta espectral de **Alt Cunningham `alt_echo`** y JALI 30 FPS) antes de devolver a V al punto de emboscada NetWatch. |
| 6 | `3.1_Torre_Telemetria_VUELO` | Acto III · Escena 3.1 (*Torre de Telemetría 2022*) | **SOLO VUELO** | Plataforma superior, antena o torre aislada de gran altura sin escaleras ni ascensores funcionales desde la calle; suelo plano sólido para aterrizar y caja presurizada con `Valquiria-9`. |
| 7 | `3.2_Vigilancia_Vera_VUELO` | Acto III · Escena 3.2 (*Vigilancia Silenciosa*) | **SOLO VUELO** | Dos cotas enfrentadas a media/larga distancia (`~60–140 m`): cornisa de observación para V con Eagle-4 y azotea corporativa con línea de visión despejada donde espera la Agente Vera Lindqvist y el hilo espectral. |
| 8 | `4.1_Plataforma_Nubes_VUELO` | Acto IV · Escenas 4.1–4.2 (*Plataforma en las Nubes*) | **SOLO VUELO** | Cubierta de helipuerto o plataforma elevada muy alta y despejada, sin acceso peatonal, con volumen aéreo amplio alrededor para combate contra drones usando `Tifón-5` y cara a cara final con Vera. |
| 9 | `5.1_Azotea_Final_VUELO` | Acto V · Escenas 5.1–5.2 (*La Azotea sobre las Luces*) | **SOLO VUELO** | Azotea panorámica elevada (sin escaleras/ascensor) con vistas abiertas al *skyline* iluminado de Night City para reunir a Salgado, Inés y Dante y permitir el salto final hacia el cielo nocturno. |

### Cómo capturarlas en juego
1. Abre Cyberpunk 2077 con **Hito 2.0** instalado y abre el overlay CET (`Proyecto Icaro (Hito 2.0)`).
2. Verifica que el **Radar `>= 250 m`** aparece en **verde**.
3. Selecciona la escena con `[<]` / `[>]` y pulsa **`Capturar: NPC`**, **`+ Prop/Mesa`**, **`+ Llegada/TP`**, **`+ Enemigo/Dron`** o **`+ Vineta`** (o usa el hotkey **`Capturar Posicion Aqui (Proyecto Icaro)`** flotando en vuelo sin abrir el overlay).
4. Cada punto se guarda en `bin/x64/plugins/cyber_engine_tweaks/mods/ProjectIcarus/captured_coords.txt` y en tu portapapeles para auditarlo en 3D y fijarlo en el código.

---

## 4. Hoja de Ruta de Implementación (Fase 2)

- **Hito 2.0 (Actual):** Auditoría de aprendizajes + fix preventivo `CP77-EP-084` en `Valquiria-9` + Panel CET con radar `>= 250 m` y captura de coordenadas en vuelo/tierra + preselección/auditoría de localizaciones.
- **Hito 2.1:** Cierre y registro de las 9 localizaciones (captura CET del usuario + verificación 3D `.streamingsector`) en `docs/REGISTRO_LOCALIZACIONES_MODS.md`.
- **Hito 2.2:** Actores y props (`Salgado`, `Inés`, `Dante`, `Vera` con apariencias únicas bloqueadas + JALI 30 FPS + workspots `loadingHandles` 1:1 + objetos físicos de cada escena).
- **Hito 2.3:** Motor de campaña (`IcarusQuestSystem`, `.journal`, subtítulos paginados, compatibilidad `Untrack Quest Ultimate`, `Act01`–`Act05` jugables con texto y combate de drones/carroñeros + VFX 4 s del Muro Negro).
- **Hito 2.4:** Producción de las 7 voces originales en ES + EN (metodología de diseño vocal + `Audioware` ligero 3 locales) y alineación temporal exacta con animaciones JALI.
- **Hito 2.5:** QA integral en partida limpia (`SceneTier == 1`), captura de las 8 viñetas 4K para la novela gráfica, cierre documental de memoria persistente y preparación para publicación en Nexus Mods.

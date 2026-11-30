"""
Generates CR2W Journal & Localization JSONs for Proyecto Ícaro / Project Icarus
(100% Base Game 2.x, 0 ep1 references):
  - wolvenkit_src/archive/project_icarus/journal/project_icarus.journal.json
  - wolvenkit_src/archive/project_icarus/localization/es-es.json.json (merges & preserves Hito 1.x keys)
  - wolvenkit_src/archive/project_icarus/localization/en-us.json.json (merges & preserves Hito 1.x keys)
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

MOD_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_ROOT = MOD_ROOT.parent.parent
WK_ARCHIVE = MOD_ROOT / "wolvenkit_src" / "archive" / "project_icarus"
WOLVENKIT_CLI = WORKSPACE_ROOT / "tools" / "sdk" / "wolvenkit_cli" / "WolvenKit.CLI.exe"

CAMPAIGN_LOC_STRINGS: dict[str, tuple[str, str]] = {
    # (en-us, es-es)
    "icarus_npc_salgado_name": ("Dr. Tomas Salgado", "Dr. Tomás Salgado"),
    "icarus_npc_dante_name": ("Dante 'Trace' Morales", "Dante «Rastro» Morales"),
    "icarus_spk_salgado": ("Dr. Tomás Salgado", "Dr. Tomás Salgado"),
    "icarus_spk_dante": ("Dante Morales", "Dante Morales"),
    "icarus_spk_narrator": ("Noir Chronicler", "Narrador"),
    "icarus_spk_v": ("V", "V"),
    "icarus_quest_title": (
        "Project Icarus: The 2022 Ghost",
        "Proyecto Ícaro: El Fantasma de 2022",
    ),
    "icarus_obj_p0_01": (
        "Meet Tomás Salgado's netrunner, Dante Morales, at the City Center pedestrian plaza.",
        "Reúnete con Dante Morales en la plazoleta peatonal del Centro Urbano.",
    ),
    "icarus_mappin_dante": (
        "Meet Dante Morales",
        "Reúnete con Dante Morales",
    ),
    "icarus_desc_p0_01": (
        "A man claiming to be Dr. Tomás Salgado—officially listed as dead since June 2022—contacted you over an encrypted pre-DataKrash frequency. He says a silent free-flight implant prototype lost its firmware behind the Blackwall fifty-five years ago, and its beacon just woke up. Check Salgado's encrypted message and meet his netrunner, Dante 'Rastro' Morales, at the pedestrian plaza.",
        "Un hombre que dice ser el Dr. Tomás Salgado —oficialmente fallecido en junio de 2022— te ha llamado por una frecuencia cifrada anterior al DataKrash. Asegura que un implante silencioso de vuelo libre perdió su software tras el Muro Negro hace cincuenta y cinco años y que su baliza acaba de despertar. Revisa su mensaje cifrado y reúnete con su enlace, Dante «Rastro» Morales, en la plazoleta del Centro Urbano.",
    ),
    "icarus_desc_p0_done": (
        "You answered Tomás Salgado's encrypted holocall and accepted the initial lead on Project Icarus.",
        "Atendiste la videollamada cifrada del Dr. Tomás Salgado y aceptaste la primera pista sobre Proyecto Ícaro.",
    ),
    "icarus_conv_salgado_title": (
        "Encrypted Line — Pre-DataKrash Channel",
        "Línea Cifrada — Canal Pre-DataKrash",
    ),
    "icarus_sms_p0_call_recap": (
        "V, thanks for keeping your mouth shut. Meet Dante 'Rastro' Morales once the Act I plaza coordinates lock in. Keep your chrome disconnected from public nets until you see what survived 2022. — T. Salgado",
        "V, gracias por la discreción. Reúnete con Dante «Rastro» Morales en cuanto fijemos las coordenadas de la plazoleta del Acto I. Mantén tu cromo desconectado de redes públicas hasta ver lo que sobrevivió a 2022. — T. Salgado",
    ),
    "icarus_shard_p0_beacon_name": (
        "Encrypted Log: Pre-DataKrash Handshake (2021)",
        "Registro Cifrado: Apretón de Manos Pre-DataKrash (2021)",
    ),
    "icarus_shard_p0_beacon_text": (
        "Telemetry trace logged by Dante Morales. Header timestamp points to May 2022, carrying an aerospace checksum sealed before Rache Bartmoss triggered the DataKrash.",
        "Traza de telemetría interceptada por Dante Morales. La cabecera apunta a mayo de 2022 con firma aeroespacial sellada antes de que Rache Bartmoss desatara el DataKrash.",
    ),
    "icarus_dlg_p0_title": (
        "Dr. Tomás Salgado — Encrypted Holocall",
        "Dr. Tomás Salgado — Videollamada Cifrada",
    ),
    "icarus_dlg_p0_ask_why": (
        "Why call me directly instead of hiring a fixer?",
        "¿Por qué llamarme a mí en vez de acudir a un fixer?",
    ),
    "icarus_dlg_p0_ask_2022": (
        "From 2022? How old are you, and how did you stay hidden?",
        "¿De 2022? ¿Qué edad tienes y cómo te has ocultado?",
    ),
    "icarus_dlg_p0_accept": (
        "Send me your netrunner's details. I'll look into it.",
        "Pásame los datos de tu enlace. Me interesa.",
    ),
    "icarus_hint_skip_line": ("Skip line", "Saltar línea"),
    # Preamble 9 subtitles
    "icarus_p0_call_salgado_01": (
        "V? Excuse the encrypted call. My name is Tomás Salgado—as far as Night City records go, I died in June 2022.",
        "¿V? Perdona la llamada por frecuencia cifrada. Me llamo Tomás Salgado; para el censo morí en junio de 2022.",
    ),
    "icarus_p0_call_v_01": (
        "Another ghost with eddies to burn. If the line's clean, tell me what you need and what the gig pays.",
        "Otro fantasma con dinero en el bolsillo. Si la línea es segura, dime qué quieres y cuánto paga el encargo.",
    ),
    "icarus_p0_call_salgado_02": (
        "Fifty-five years ago we built a silent free-flight implant. Its firmware vanished behind the Blackwall—until tonight.",
        "Hace cincuenta y cinco años diseñamos un implante de vuelo libre sin turbinas. Su software quedó al otro lado del Muro Negro... hasta hoy.",
    ),
    "icarus_p0_call_v_ask_why": (
        "Why call me directly instead of hiring through an Afterlife fixer or a full crew?",
        "¿Por qué llamarme a mí en vez de acudir a un fixer del Afterlife o a un equipo profesional?",
    ),
    "icarus_p0_call_salgado_ans_why": (
        "Fixers trade names by habit. If NetWatch catches wind of pre-DataKrash flight tech, they'll burn my entire block.",
        "Los fixers venden nombres por costumbre. Si NetWatch huele tecnología anterior al DataKrash, quemará el bloque entero.",
    ),
    "icarus_p0_call_v_ask_2022": (
        "Hold on—from 2022? You must be pushing eighty keeping your head down all these years.",
        "Espera... ¿de 2022? Debes de rozar los ochenta años oculto sin que nadie te haya encontrado.",
    ),
    "icarus_p0_call_salgado_ans_2022": (
        "Eighty-one, yes. Early corporate cell therapy buys time, and staying off wireless networks saves lives. You'll see soon enough.",
        "Ochenta y uno, sí. La terapia celular antigua alarga el reloj, y vivir sin antenas salva el pellejo. Ya lo verás en persona.",
    ),
    "icarus_p0_call_v_accept": (
        "Alright, doc. Send over your contact's ping and let's see what just woke up after half a century.",
        "De acuerdo, doctor. Pásame los datos de tu enlace y veamos qué acaba de despertar después de medio siglo.",
    ),
    "icarus_p0_call_salgado_accept": (
        "Thank you, V. I'm sending an encrypted text with my netrunner's details—Dante Morales. He has the old beacon locked.",
        "Gracias, V. Te envío un mensaje cifrado con las señas de mi enlace, Dante Morales. Tiene la señal de radio lista.",
    ),
    # Act I — Scene 1.1: La Baliza Fantasma de 2022
    "icarus_inter_talk_dante": ("Talk to Dante Morales", "Hablar con Dante Morales"),
    "icarus_dlg_a1_s1_title": (
        "Dante «Rastro» Morales — 2021 Beacon",
        "Dante «Rastro» Morales — Baliza de 2021",
    ),
    "icarus_dlg_a1_s1_ask_merc": (
        "Why hire a merc if he's just an old engineer?",
        "¿Por qué necesitas un mercenario si solo es un viejo ingeniero?",
    ),
    "icarus_dlg_a1_s1_ask_krash": (
        "Was jacking in really so different back in 2022?",
        "¿De verdad era tan distinto conectarse en 2022?",
    ),
    "icarus_dlg_a1_s1_go_workshop": (
        "Let's see what he's hiding in that workshop.",
        "Veamos qué tiene ese fantasma en el sótano.",
    ),
    "icarus_obj_a1_s2_workshop": (
        "Meet Dr. Tomás Salgado and Dante at the isolated workshop in Arroyo.",
        "Reúnete con el Dr. Tomás Salgado y Dante en el taller aislado de Arroyo.",
    ),
    "icarus_desc_a1_s2": (
        "Dante Morales confirmed the pre-DataKrash telemetry signal carries a fragment mentioning a neural gravimetric free-flight implant. Meet Dr. Tomás Salgado and Dante at his isolated workshop in Arroyo.",
        "Dante Morales ha confirmado que la señal pre-DataKrash menciona un módulo gravimétrico neuronal para volar sin vehículos. Acude al taller aislado del Dr. Salgado en Arroyo.",
    ),
    "icarus_banner_a1_s1_done": (
        "SALGADO'S WORKSHOP LOCATED — HEAD TO ARROYO",
        "TALLER DE SALGADO LOCALIZADO — REÚNETE CON ÉL EN ARROYO",
    ),
    "icarus_mappin_salgado": (
        "Meet Dr. Tomás Salgado",
        "Reúnete con el Dr. Tomás Salgado",
    ),
    "icarus_inter_talk_salgado": (
        "Talk to Dr. Tomás Salgado",
        "Hablar con el Dr. Tomás Salgado",
    ),
    "icarus_workshop_hatch_title": (
        "Hidden Floor Hatch (Dr. Salgado)",
        "Trampilla del Taller Oculto (Dr. Salgado)",
    ),
    "icarus_inter_enter_workshop": (
        "Open floor hatch & descend to workshop",
        "Abrir trampilla y bajar al taller",
    ),
    "icarus_workshop_exit_title": (
        "Hatch Ladder to Arroyo",
        "Escalera de salida a Arroyo",
    ),
    "icarus_inter_exit_workshop": (
        "Climb out to Arroyo",
        "Subir por la trampilla a Arroyo",
    ),
    "icarus_inter_inspect_chassis": (
        "Examine Project Icarus Prototype",
        "Examinar prototipo de Proyecto Ícaro",
    ),
    "icarus_dlg_a1_s2_title": (
        "Dr. Tomás Salgado — The Mute Chassis (2022)",
        "Dr. Tomás Salgado — El Chasis Mudo (2022)",
    ),
    "icarus_dlg_a1_s2_ask_reprogram": (
        "Why has nobody rewritten the firmware in fifty-five years?",
        "¿Por qué nadie ha reescrito el software en cincuenta y cinco años?",
    ),
    "icarus_dlg_a1_s2_ask_bartmoss": (
        "[Dante] What really happened with Rache Bartmoss in June 2022?",
        "[Dante] ¿Qué pasó exactamente con Rache Bartmoss en junio de 2022?",
    ),
    "icarus_dlg_a1_s2_ask_lead": (
        "What changed this week to wake up your beacon?",
        "¿Qué ha cambiado esta semana para que salte la baliza?",
    ),
    "icarus_dlg_a1_s2_accept": (
        "I'll recover the pre-DataKrash optical disc from the archive.",
        "Recuperaré el disco óptico pre-DataKrash del archivo.",
    ),
    "icarus_obj_a1_s3_archive": (
        "Infiltrate the 2022 contractor archive in the Southern Outskirts and recover the sealed optical disc.",
        "Infíltrate en el archivo de contratistas de 2022 en la periferia sur y recupera el disco óptico sellado.",
    ),
    "icarus_desc_a1_s3": (
        "Scavengers and surveillance drones guard a forgotten aerospace hangar bay in the Southern Outskirts holding the physical 2022 contractor vault. Neutralize or slip past them and extract the optical disc.",
        "Saqueadores armados y drones de vigilancia custodian un viejo hangar aeroespacial abierto en la periferia sur donde duerme la bóveda física de registros de 2022. Neutralízalos o búrlalos en sigilo para extraer el disco óptico.",
    ),
    "icarus_banner_a1_s2_done": (
        "2022 ARCHIVE MARKED — INFILTRATE THE SOUTHERN OUTSKIRTS HANGAR",
        "ARCHIVO DE 2022 LOCALIZADO — INFILTRACIÓN EN LA PERIFERIA SUR",
    ),
    "icarus_mappin_dante_brief": (
        "Meet Dante Morales (Sitrep)",
        "Reúnete con Dante Morales (Informe de situación)",
    ),
    "icarus_obj_a1_s3_brief": (
        "Meet Dante Morales outside the 2022 contractor archive to plan the approach.",
        "Reúnete con Dante Morales frente al archivo de contratistas de 2022 para planear el asalto.",
    ),
    "icarus_desc_a1_s3_brief": (
        "Dante Morales is holding cover across from the 2022 contractor archive hangar. Talk to him for a sitrep before moving on the armed scavs and patrol drones.",
        "Dante Morales espera a cubierto frente al hangar del archivo de contratistas de 2022. Habla con él para recibir el informe de situación antes de lanzarte contra los saqueadores y drones.",
    ),
    "icarus_inter_brief_dante": (
        "Talk to Dante (Tactical Sitrep)",
        "Hablar con Dante (informe de situación)",
    ),
    "icarus_mappin_archive": (
        "Infiltrate 2022 Contractor Archive",
        "Infiltrarse en el Archivo de Contratistas de 2022",
    ),
    "icarus_mappin_archive_vault": (
        "Recover 2022 Optical Disc (Vault Console)",
        "Recuperar disco óptico de 2022 (Consola de la Bóveda)",
    ),
    "icarus_obj_a1_s3_vault": (
        "Locate the 2022 records vault inside the warehouse and extract the sealed optical disc.",
        "Localiza la bóveda de registros de 2022 dentro del almacén y extrae el disco óptico sellado.",
    ),
    "icarus_desc_a1_s3_vault": (
        "Clear the warehouse defenses and reach the glowing 2022 contractor archive console to extract the sealed optical disc.",
        "Despeja las defensas del almacén y llega hasta la consola del archivo de contratistas de 2022 para extraer el disco óptico sellado.",
    ),
    "icarus_archive_vault_title": (
        "2022 Contractor Archive Vault",
        "Bóveda de Registros de 2022",
    ),
    "icarus_inter_extract_disc": (
        "Extract sealed 2022 optical disc",
        "Extraer disco óptico sellado de 2022",
    ),
    "icarus_archive_hatch_title": (
        "2022 Archive Hangar Access",
        "Acceso al Hangar de 2022",
    ),
    "icarus_inter_enter_archive": (
        "Breach door & enter 2022 archive warehouse",
        "Forzar acceso al hangar del Archivo de 2022",
    ),
    "icarus_archive_exit_title": (
        "Hangar Exit Door",
        "Puerta de salida del Hangar",
    ),
    "icarus_inter_exit_archive": (
        "Exit warehouse back outside",
        "Salir al exterior del hangar",
    ),
    "icarus_npc_scav_guard": (
        "Archive Scavenger",
        "Saqueador del Archivo",
    ),
    "icarus_npc_archive_drone": (
        "Surveillance Drone",
        "Dron de Vigilancia",
    ),
    "icarus_banner_a1_s3_done": (
        "ACT I COMPLETE — 2044 ROUTE RECOVERED",
        "ACTO I COMPLETADO — RUTA DE 2044 OBTENIDA",
    ),
    "icarus_obj_a2_s1_ines": (
        "Meet Inés «Bruma» Navarro, Salgado, and Dante at her quiet Wellsprings courtyard.",
        "Reúnete con Inés «Bruma» Navarro, Salgado y Dante en el patio tranquilo de Wellsprings.",
    ),
    "icarus_desc_a2_s1": (
        "The 2022 optical disc points to a coastal backbone node sealed by NetWatch in 2044. Tomás Salgado and Dante are waiting with Inés «Bruma» Navarro—a retired NetWatch veteran who helped seal the border—in a quiet residential courtyard in Wellsprings.",
        "El disco óptico de 2022 señala un nodo troncal costero clausurado por NetWatch en 2044. Tomás Salgado y Dante esperan junto a Inés «Bruma» Navarro —una veterana retirada de NetWatch que ayudó a sellar la frontera— en un patio residencial tranquilo de Wellsprings.",
    ),
    "icarus_npc_ines_name": (
        "Inés «Bruma» Navarro",
        "Inés «Bruma» Navarro",
    ),
    "icarus_spk_ines": (
        "Inés Navarro",
        "Inés Navarro",
    ),
    "icarus_mappin_ines": (
        "Meet Inés «Bruma» Navarro",
        "Reúnete con Inés «Bruma» Navarro",
    ),
    "icarus_inter_talk_ines": (
        "Talk to Inés «Bruma» Navarro",
        "Hablar con Inés «Bruma» Navarro",
    ),
    "icarus_dlg_a2_s1_title": (
        "Inés «Bruma» Navarro — The 2044 Pact",
        "Inés «Bruma» Navarro — El Pacto de 2044",
    ),
    "icarus_dlg_a2_s1_ask_2044": (
        "How and why did NetWatch really raise the Blackwall in 2044?",
        "¿Cómo y por qué levantó realmente NetWatch el Muro Negro en 2044?",
    ),
    "icarus_dlg_a2_s1_ask_ice": (
        "Why do they cooperate without eddies—and why call it ICE?",
        "¿Por qué os protegen sin eurodólares… y por qué lo llamáis ICE?",
    ),
    "icarus_dlg_a2_s1_ask_dante": (
        "Dante, do you still think the Blackwall is just corp propaganda?",
        "Dante, ¿sigues creyendo que el Muro Negro es solo propaganda corporativa?",
    ),
    "icarus_dlg_a2_s1_accept": (
        "We just want the 2022 file—help us extract it without torching the district.",
        "Solo queremos sacar el paquete de 2022 sin quemar el barrio. Ayúdanos.",
    ),
    "icarus_banner_a2_s1_done": (
        "2044 QUARANTINE ACCESS GRANTED — HEAD TO THE BORDER SUBSTATION",
        "ACCESO DE CUARENTENA 2044 CONCEDIDO — SUBESTACIÓN FRONTERIZA LOCALIZADA",
    ),
    "icarus_obj_a2_s2_substation": (
        "Meet Inés and Dante at the sealed 2044 border quarantine substation in Arroyo South.",
        "Reúnete con Inés y Dante en la subestación fronteriza sellada de 2044 en Arroyo Sur.",
    ),
    "icarus_desc_a2_s2": (
        "Inés «Bruma» Navarro revealed the real nature of the 2044 Blackwall treaty and agreed to open an isolated physical bridge at a border quarantine substation in Arroyo South.",
        "Inés «Bruma» Navarro reveló la verdad del pacto de 2044 tras el Muro Negro y aceptó abrir un puente físico aislado en la subestación fronteriza de Arroyo Sur.",
    ),
    "icarus_mappin_substation": (
        "Jack into the 2044 Border Quarantine Substation",
        "Conéctate en la Subestación Fronteriza de 2044",
    ),
    "icarus_spk_alt": (
        "Alt Cunningham",
        "Alt Cunningham",
    ),
    "icarus_npc_alt_name": (
        "Alt Cunningham",
        "Alt Cunningham",
    ),
    "icarus_substation_title": (
        "2044 Isolation Bridge — Quarantine Substation",
        "Puente de Aislamiento 2044 — Subestación Fronteriza",
    ),
    "icarus_inter_substation_jack": (
        "Jack in as neural anchor with Inés and Dante",
        "Conectarse como ancla neuronal con Inés y Dante",
    ),
    "icarus_dlg_a2_s2_title": (
        "Alt Cunningham — Threshold of the Blackwall (4.00 s)",
        "Alt Cunningham — Umbral del Muro Negro (4,00 s)",
    ),
    "icarus_dlg_a2_s2_ask_who": (
        "Alt Cunningham... Where the hell are we right now?",
        "Alt Cunningham… ¿Dónde demonios estamos ahora mismo?",
    ),
    "icarus_dlg_a2_s2_ask_beyond": (
        "What really lies beyond the Blackwall—and where do you fit in?",
        "¿Qué hay de verdad más allá del Muro… y dónde encajas tú?",
    ),
    "icarus_dlg_a2_s2_ask_why_icarus": (
        "Why help us pull a 2022 flight firmware—and why does the Wall care?",
        "¿Por qué ayudarnos a sacar un firmware de vuelo de 2022?",
    ),
    "icarus_dlg_a2_s2_accept": (
        "Hand over the clean Icarus core and pull me back before four seconds expire.",
        "Dame el núcleo limpio de Ícaro y sácame de aquí antes de que pasen los 4 segundos.",
    ),
    "icarus_banner_a2_s2_limbo": (
        "BLACKWALL THRESHOLD — PHYSICAL TIME LOCKED AT 00:04.00",
        "UMBRAL DEL MURO NEGRO — TIEMPO FÍSICO DETENIDO EN 00:04,00",
    ),
    "icarus_banner_a2_s2_done": (
        "ICARUS CORE EXTRACTED CLEANLY — RETURN TO SALGADO'S WORKSHOP (SCENE 2.3)",
        "NÚCLEO ÍCARO EXTRAÍDO SIN CORRUPCIÓN — VUELVE AL TALLER DE SALGADO (ESCENA 2.3)",
    ),
    "icarus_obj_a2_s3_workshop": (
        "Bring the purified 2022 stabilization firmware back to Dr. Salgado's hidden workshop in Arroyo.",
        "Lleva el firmware de estabilización de 2022 depurado al taller oculto del Dr. Salgado en Arroyo.",
    ),
    "icarus_desc_a2_s3": (
        "With Ghost World's Alt Cunningham holding the quarantine sentinel for four physical seconds, you recovered the intact 2022 stabilization firmware. Get back to Salgado's Faraday workshop before NetWatch closes the district.",
        "Gracias a que Alt Cunningham retuvo al centinela del Muro Negro durante cuatro segundos físicos en el umbral de Ghost World, recuperaste intacto el firmware de estabilización de 2022. Regresa al taller de Faraday de Salgado antes de que NetWatch selle el sector.",
    ),
    "icarus_mappin_return_workshop": (
        "Return to Salgado's Hidden Workshop (Arroyo)",
        "Regresar al taller oculto de Salgado (Arroyo)",
    ),
    "icarus_shard_a2_ghost_world_name": (
        "Quarantine Trace: Ghost World & the Blackwall Threshold",
        "Traza de Cuarentena: Ghost World y el Umbral del Muro",
    ),
    "icarus_shard_a2_ghost_world_text": (
        "Recovered telemetry log (00:04.000 physical elapsed): Border sentinel override authenticated via 2044 signature [IN-NW-44]. Relay mirror relocated from dead coastal trunk to Ghost World sanctuary (old Hong Kong automated grid). Note appended at parity block 0: 'Night City's sky has stayed empty far too long.'",
        "Registro de telemetría recuperado (00:04,000 s físicos): Anulación de centinela autenticada con firma de 2044 [IN-NW-44]. Réplica protegida desde 2022 en el refugio de Ghost World (red automatizada de la antigua Hong Kong). Nota adjunta en el bloque cero: «El cielo de Night City lleva demasiado tiempo vacío».",
    ),
    "icarus_shard_a2_2044_treaty_name": (
        "Declassified Note: Quarantine Protocol 2044",
        "Nota Desclasificada: Protocolo de Cuarentena 2044",
    ),
    "icarus_shard_a2_2044_treaty_text": (
        "Personal margin note from Inés Navarro (NetWatch, 2044): 'The Blackwall is not a stone rampart built by human code. It is an emergency truce wired through power stations, undersea cooling trunks, and entities beyond the Net—including Ghost World's Alt Cunningham.'",
        "Anotación personal de Inés Navarro (NetWatch, 2044): «El Muro Negro no es una muralla de código humano. Es una tregua de emergencia sostenida por electricidad, refrigeración submarina y entidades del otro lado… incluida Alt Cunningham en Ghost World».",
    ),
    # Act II — Scene 2.3: El Despegue (Calibración Proyecto Ícaro + Vuelo Antigravedad Libre)
    "icarus_inter_install_icarus": (
        "Deliver 2022 firmware & install Project Icarus",
        "Entregar el firmware de 2022 e instalar Proyecto Ícaro",
    ),
    "icarus_banner_a2_s3_installed": (
        "PROJECT ICARUS IMPLANT CALIBRATED — CLIMB TO ARROYO YARD AND TAKE OFF",
        "IMPLANTE PROYECTO ÍCARO CALIBRADO — SUBE AL PATIO DE ARROYO Y DESPEGA",
    ),
    "icarus_banner_a2_s3_hint": (
        "JUMP AND HOLD [JUMP] IN MIDAIR TO ENGAGE ANTIGRAVITY FLIGHT",
        "SALTA Y MANTÉN [SALTO] EN EL AIRE PARA ACTIVAR EL VUELO ANTIGRAVEDAD",
    ),
    "icarus_banner_a2_s3_done": (
        "ACT II COMPLETE — PROJECT ICARUS FREE FLIGHT UNLOCKED",
        "ACTO II COMPLETADO — VUELO LIBRE PROYECTO ÍCARO DESBLOQUEADO",
    ),
    "icarus_obj_a2_s3_flight": (
        "Climb out to the Arroyo courtyard and engage antigravity flight to soar above Night City.",
        "Sube al patio exterior de Arroyo y activa el vuelo antigravedad para despegar sobre Night City.",
    ),
    "icarus_desc_a2_s3_flight": (
        "Dr. Salgado compiled the purified 2022 stabilization firmware and installed Project Icarus directly into your Nervous System. NetWatch drones are sealing Arroyo's streets: climb back up to the yard, jump, and hold Jump in midair to lift off in silent flight.",
        "El Dr. Salgado ha compilado el firmware depurado de 2022 e instalado Proyecto Ícaro en tu Sistema Nervioso. Los drones de NetWatch cierran las bocacalles de Arroyo: sube al patio exterior, salta y mantén el impulso de salto en el aire para despegar en vuelo silencioso.",
    ),
    "icarus_mappin_first_flight": (
        "Take off from the Arroyo courtyard",
        "Despega desde el patio de Arroyo",
    ),
    "icarus_obj_a3_s1_tower": (
        "Fly up to the sealed 2022 Telemetry Tower rooftop in Rancho Coronado.",
        "Vuela hasta la azotea sellada de la Torre de Telemetría de 2022 en Rancho Coronado.",
    ),
    "icarus_desc_a3_s1_tower": (
        "Dr. Salgado tracked the 2022 aerospace test rooftop over 80 meters above Rancho Coronado. Reach the summit by flight and inspect the telemetry black box and pressurized case.",
        "El Dr. Salgado ha localizado la azotea de pruebas aeroespaciales de 2022 a más de ochenta metros de altura sobre Rancho Coronado. Llega volando hasta lo alto y examina la caja negra de telemetría y el estuche presurizado.",
    ),
    "icarus_shard_a2_flight_telemetry_name": (
        "Neuro-Vestibular Field Manual — Project Icarus (2022)",
        "Manual Neuro-Vestibular — Proyecto Ícaro (2022)",
    ),
    "icarus_shard_a2_flight_telemetry_text": (
        "Compiled Firmware Rev. 2022-05 (Zero Parity Errors). Jump and hold [Jump] in midair to ignite the silent gravimetric field. Use [Jump] to ascend, [Crouch] to descend/brake, camera toggle for tactical 3rd-person spatial awareness, and sprint for high-altitude cruise across Night City rooftops.",
        "Firmware compilado Rev. 2022-05 (Cero errores de paridad). Salta y mantén [Salto] en el aire para activar el campo gravimétrico silencioso. Usa [Salto] para ascender, [Agacharse] para descender o frenar, el selector de cámara para visión táctica en 3.ª persona y esprintar para vuelo de crucero sobre los tejados de Night City.",
    ),
    "icarus_a2_s3_salgado_compile": (
        "Neuro-vestibular calibration loaded without a single parity error. It's impossible... it's cleaner than the last day it flew in May 2022. Listen to me, V: I bound the controls to your jump and crouch reflexes, with automatic midair stabilization and tactical third-person projection for full 360-degree awareness between buildings.",
        "Calibración neuro-vestibular cargada sin un solo error de paridad. Es imposible… está más limpia que el último día que funcionó en mayo de 2022. Escúchame, V: he enlazado los controles a tu reflejo de salto y descenso, con estabilización automática en el aire y proyección táctica en tercera persona para que tengas visión espacial de 360 grados entre edificios.",
    ),
    "icarus_a2_s3_ines_alarm": (
        "Tomás, you have to get them out of here now. NetWatch ground drones are sealing off the intersections three blocks out. If we try to flee by car or on foot along the sidewalks, they'll hunt us down before dawn.",
        "Tomás, tienes que sacarlo de aquí ya. Los drones terrestres de NetWatch están cerrando las bocacalles a tres manzanas. Si intentamos huir en coche o a pie por las aceras, nos cazan antes del amanecer.",
    ),
    "icarus_a2_s3_v_sky": (
        "Who said anything about taking the street?",
        "¿Quién ha dicho nada de salir por la calle?",
    ),
    "icarus_a2_s3_narrator_takeoff": (
        "Fifty-five years after Bartmoss's fire erased it from history, the dream of Icarus lifted off once more into Night City's rain. From that night on, the streets ceased to be the border of the world—and for the first time in half a century, someone looked down upon the city's rooftops from above.",
        "Cincuenta y cinco años después de que el incendio de Bartmoss lo borrara de la historia, el sueño de Ícaro volvió a despegar bajo la lluvia de Night City. Desde aquella noche, las calles dejaron de ser la frontera del mundo… y por primera vez en medio siglo, alguien volvía a mirar los tejados de la ciudad desde arriba.",
    ),
    "icarus_a1_s3_narrator_01": (
        "The relics of 2022 do not rest inside glass museums, but beneath layers of industrial dust and rusted locks. While the modern world spins around ever louder chrome, that forgotten yard still held the last remnants of an age when humanity believed it could conquer the sky without steel wings.",
        "Las reliquias de dos mil veintidós no descansan en museos de cristal, sino bajo capas de polvo industrial y cerraduras oxidadas. Mientras el mundo moderno gira alrededor de implantes cada vez más ruidosos, en aquel viejo hangar dormían los últimos restos de un tiempo en que la humanidad creyó poder conquistar el cielo sin alas de acero.",
    ),
    "icarus_a1_s3_dante_brief_01": (
        "Right across the yard is the archive hangar, V. Heavy security—armed scavs and patrol drones watching the perimeter. We need a plan before pushing in; the second you open fire or move on that door, I'm right behind you covering your flanks.",
        "Ahí enfrente está el hangar del archivo, V. Está bastante protegido: saqueadores armados y drones patrullando el patio. Necesitamos un plan antes de entrar; en cuanto tú abras fuego o avances hacia la puerta, te sigo y te cubro los flancos.",
    ),
    "icarus_a1_s3_v_brief_reply": (
        "Got it. Keep your head down until I make the first move; once things go loud, push with me to the hangar door.",
        "Entendido. Mantén la cabeza baja hasta que yo dé el primer golpe; en cuanto entre en acción, muévete conmigo hasta la puerta del hangar.",
    ),
    "icarus_a1_s3_dante_brief_02": (
        "Deal. You set the pace, I've got your back. Let's move.",
        "Hecho. Tú marcas el ritmo, yo te cubro la espalda. Vamos.",
    ),
    "icarus_a1_s3_dante_bingo": (
        "Bingo! Cold triple-layer optical disc, zero electromagnetic scarring. Wait—the stabilization firmware isn't here, just as the old man feared, yet look at these routing logs from March 2022. The master Icarus server was mirrored onto a coastal backbone node NetWatch bricked shut in 2044 during the great sealing.",
        "¡Bingo! Es un disco óptico frío de triple capa, cero daños por radiación electromagnética. Espera… el firmware de estabilización no está aquí, tal como temía el viejo, pero mira estos registros de enrutamiento de marzo de dos mil veintidós. El servidor maestro de Ícaro estaba replicado en un nodo troncal de la costa que NetWatch clausuró en dos mil cuarenta y cuatro durante el gran sellado.",
    ),
    "icarus_a1_s3_v_blackwall": (
        "A node sealed by NetWatch back in '44? Sounds like we just graduated from lifting old scrap to knocking on the Blackwall's door.",
        "¿Un nodo sellado por NetWatch en el cuarenta y cuatro? Suena a que acabamos de pasar de robar chatarra vieja a tocar la puerta del Muro Negro.",
    ),
    "icarus_a1_s3_dante_ines_lead": (
        "Which is exactly why I'm not touching that lock by myself. Let's head back to Salgado—he told me if we pulled the exact route, he knew only one person left in Night City who was alive—and inside—when NetWatch raised that border.",
        "Y por eso mismo no pienso rozar esa cerradura yo solo. Volvamos con Salgado; dijo que si conseguíamos la ruta exacta, conocía a una sola persona en toda Night City que estuvo viva —y dentro— cuando NetWatch levantó esa frontera.",
    ),
    "icarus_a1_s2_salgado_intro": (
        "Shut the metal door behind you, please. I am not afraid of street gangs—only of any antenna passing too close. You must be the young netrunner who answered my old signature, and you the escort wise enough not to link your optics into my console uninvited. Before the world tore in half in June 2022, what we built here was called Project Icarus.",
        "Cerrad la puerta metálica al entrar, por favor. No tengo miedo de las bandas de la calle, sino de cualquier antena que pase demasiado cerca. Tú debes de ser el joven netrunner que respondió a mi vieja firma… y tú la escolta que ha tenido la sensatez de no conectar sus ópticas a mi consola sin permiso. Lo que veis aquí se llamó Proyecto Ícaro antes de que el mundo se partiera en dos en junio de 2022.",
    ),
    "icarus_a1_s2_v_intro": (
        "A Nervous System implant. I carry enough chrome to recognize expensive hardware, doc, yet this looks nothing like ripperdoc stock. What does it actually do—and why has it sat dead for fifty-five years?",
        "Un implante del Sistema Nervioso. Llevo suficiente cromo encima como para reconocer una pieza cara, doctor, pero esto no se parece a nada que vendan los matasanos de la ciudad. ¿Qué hace exactamente… y por qué lleva cincuenta y cinco años muerto?",
    ),
    "icarus_a1_s2_salgado_explains": (
        "It generates a silent antigravity field wired straight into the motor cortex and vestibular system. No turbines waking three city blocks, no bulky rig. You rise, hover, and move in three dimensions as naturally as breathing—or at least you did in May 2022, one month before Rache Bartmoss died and trapped the firmware behind the Blackwall.",
        "Genera un campo antigravedad silencioso acoplado directamente al córtex motor y al sistema vestibular. Sin turbinas que despierten a tres manzanas ni armazones externos. El portador se eleva, se detiene en el aire y se desplaza en tres dimensiones tan naturalmente como respira. O al menos eso hacía en mayo del 22… un mes antes de que Rache Bartmoss muriera y condenara el software entero a quedar enterrado al otro lado del Muro Negro.",
    ),
    "icarus_a1_s2_v_ask_reprogram": (
        "With all due respect, doc, five decades have passed. Arasaka copies human minds and Militech builds smart guns. Why did nobody just rewrite the firmware from scratch?",
        "Con todo el respeto, doctor, han pasado más de cinco décadas. Arasaka fabrica constructos de almas y Militech tiene armas inteligentes. ¿Por qué nadie ha reescrito el software desde cero?",
    ),
    "icarus_a1_s2_salgado_ans_reprogram": (
        "Everyone assumes propulsion is the hard part, when the lethal bottleneck is the human brain. Under zero-g field inertia, your inner ear loses up and down and the motor cortex panics in two seconds. We trained a stabilization firmware on thousands of lab hours in 2021—and lost ten years of math and two colleagues when the DataKrash hit.",
        "Porque todo el mundo piensa que el problema de volar son los propulsores, cuando el problema mortal es el cerebro humano. Si aplicas un campo antigravedad directo, tu oído interno deja de sentir arriba y abajo y la corteza motora entra en pánico en menos de dos segundos. En 2021 reunimos miles de horas de simulación neuronal para entrenar ese firmware. Con el DataKrash perdimos diez años de matemáticas irrepetibles… y a dos colegas conectados.",
    ),
    "icarus_a1_s2_dante_ask_bartmoss": (
        "Hold on, doc. Everybody knows Bartmoss hated the megacorps and tried to set the Net free. What nobody agrees on is what actually happened that night in June 2022.",
        "Espere, doctor. Todo el mundo sabe que Bartmoss odiaba a las megacorpos y quiso liberar la Red. Lo que nunca cuentan igual dos personas es qué pasó exactamente en junio del 22.",
    ),
    "icarus_a1_s2_salgado_ans_bartmoss_1": (
        "I did not read it on a pirate board, kid—I watched my lab terminals melt at three in the morning. Bartmoss had a failing heart and spent his days jacked in from inside a hidden cryogenic freezer. In June 2022 Arasaka tracked him down and dropped an orbital kinetic strike straight onto his block.",
        "Yo no lo leí en ningún foro pirata, chico; yo vi arder las terminales de mi sala a las tres de la madrugada. Rache Bartmoss era un genio absoluto y también un hombre consumido por la paranoia. Tenía el corazón destrozado y vivía conectado dentro de un arcón congelador criogénico escondido en la ciudad. En junio de 2022, Arasaka localizó su escondite y no mandó un comando: lanzó un ataque cinético orbital y pulverizó el edificio entero.",
    ),
    "icarus_a1_s2_v_ask_bartmoss_2": (
        "And that triggered his dead-man's switch.",
        "Y entonces saltó su trampa.",
    ),
    "icarus_a1_s2_salgado_ans_bartmoss_2": (
        "Exactly. His heart stopped and released the R.A.B.I.D.S.—self-replicating virus swarms shaped like his chaotic mind. Within months they infected 78.2 percent of the Global Net. Anyone jacking in had their cortex liquefied. We pulled every plug to survive, and Icarus stayed trapped inside.",
        "Exacto. Había dejado preparado un interruptor de hombre muerto. Al detenerse su pulso, la Red se llenó de R.A.B.I.D.S.: enjambres de virus autorreplicantes modelados sobre su mente caótica. En pocos meses infectaron el 78,2 % de toda la Red global. Cualquiera que se enchufaba acababa con el cerebro licuado. Tuvimos que desconectarnos para sobrevivir… y el firmware de Ícaro quedó atrapado dentro.",
    ),
    "icarus_a1_s2_v_ask_lead": (
        "Fifty-five years is a long nap to wake from all of a sudden. What changed this week to trip your beacon?",
        "Cincuenta y cinco años es mucho tiempo para despertar de repente. ¿Qué ha cambiado esta semana para que salte su baliza?",
    ),
    "icarus_a1_s2_salgado_ans_lead": (
        "An old aerospace relay station got illegal power back on the outskirts. Inside sits a cold pre-DataKrash optical disc guarded by armed scavs. It won't hold the full firmware, just routing keys to a 2044 NetWatch border node where our master server was sealed.",
        "Una antigua estación repetidora de nuestro consorcio aeroespacial recibió electricidad ilegal en la periferia. Un viejo disco óptico físico de respaldo, anterior al DataKrash, sigue allí bajo vigilancia de carroñeros armados. No contiene el firmware entero, pero sí los certificados de ruta hacia un nodo fronterizo de 2044 donde NetWatch selló nuestro servidor original.",
    ),
    "icarus_a1_s2_v_accept": (
        "You have my attention, doc. If pre-DataKrash wings are still waiting past half a century of silence, we'll go fetch that optical disc.",
        "Tiene mi atención, doctor. Si unas alas perdidas antes del DataKrash siguen esperando al otro lado de medio siglo de silencio, iremos a por ese disco óptico.",
    ),
    "icarus_a1_s2_salgado_accept": (
        "It sits in an old contractor archive off the main roads. Dante holds the encrypted ping. Stay sharp—whoever wired power back into that yard is hunting military scrap to fence.",
        "Está en un viejo archivo de contratistas fuera de las rutas principales. Dante tiene la posición cifrada. Tened cuidado: quienes devolvieron la corriente al edificio buscan chatarra militar que vender al mejor postor.",
    ),
    "icarus_a1_s1_narrator_01": (
        "Beneath the neon of 2077, few remember a world with a single open Net. To those born after the collapse, the Old Net is a ghost story and the Blackwall a gray wall that was always there. Yet some old machines do not forget—and every now and then they call out over radio for the one who built their wings half a century ago.",
        "Bajo el neón de 2077 casi nadie recuerda cómo era el mundo cuando todavía existía una sola Red abierta. Para los nacidos después del colapso, la Vieja Red es un cuento de fantasmas y el Muro Negro una tapia gris que siempre estuvo ahí. Pero algunas máquinas viejas no olvidan… y de vez en cuando vuelven a llamar por radio a quien construyó sus alas hace medio siglo.",
    ),
    "icarus_a1_s1_dante_intro": (
        "Right on time, V. That already says more about you than half the mercs they pitch at the Afterlife. Look at this frequency: three days straight repeating a pre-DataKrash encrypted handshake. 2021 protocol. The sender is an engineer listed dead since the Fourth Corporate War—and he wants an armed escort down to his workshop.",
        "Puntual, V. Eso ya dice más de ti que la mitad de los mercenarios que recomiendan en el Afterlife. Mira esta frecuencia: lleva tres días repitiendo un apretón de manos cifrado con estándar anterior al DataKrash. Protocolo de 2021, nada menos. El remitente es un ingeniero dado por muerto en la Cuarta Guerra Corporativa y quiere que bajemos a su taller con escolta armada.",
    ),
    "icarus_a1_s1_v_ask_merc": (
        "If the guy's been missing fifty years and pinging over antique radio, why hire a merc? Sounds more like a job for an antiquities dealer.",
        "Si el tipo lleva cincuenta años desaparecido y manda señales por radio vieja, ¿para qué me necesitas? Esto parece más trabajo de anticuario que de mercenario.",
    ),
    "icarus_a1_s1_dante_ans_merc": (
        "Because nobody in Night City survives fifty years holding pre-DataKrash tech without making patient enemies. Before dropping his location, he let me read ten lines of a spec sheet—a neural gravimetric flight implant, V. Even if it's ten percent real, scavs and corps will kill for that signal.",
        "Porque en Night City nadie sobrevive medio siglo con tecnología anterior al DataKrash sin haberse hecho enemigos muy pacientes. Antes de enviar la ubicación me dejó leer diez líneas de un manifiesto técnico: hablaba de un módulo gravimétrico neuronal, un implante para volar sin vehículos, V. Si eso es real aunque sea al diez por ciento, habrá carroñeros y corporaciones olfateando la misma señal.",
    ),
    "icarus_a1_s1_v_ask_krash": (
        "You talk about 2022 like it's ancient history. Was jacking in really that different back then?",
        "Hablas de 2022 como si fuera la prehistoria. ¿De verdad era tan distinto conectarse entonces?",
    ),
    "icarus_a1_s1_dante_ans_krash": (
        "Think of it this way: today we live inside local fishbowls. Night City's CitiNet barely touches the outside through watched pipes. In 2021 you jumped from Tokyo to London in a blink—until Rache Bartmoss set the whole ocean on fire. I grew up reading pirated copies of his manifestos, and now I'm carrying a key from his world.",
        "Piénsalo así: hoy vivimos encerrados en peceras locales. La CitiNet de Night City apenas toca el exterior por canales vigilados. En 2021 podías saltar de Tokio a Londres en un parpadeo, todo estaba conectado… hasta que Rache Bartmoss le prendió fuego al océano entero. Me crié leyendo copias piratas de sus manifiestos, y hoy tengo en el bolsillo una llave de aquella época.",
    ),
    "icarus_a1_s1_v_go_workshop": (
        "Alright, let's see what this ghost is hiding before anyone else locks onto the beacon. Lead the way to the workshop, Dante.",
        "Bien, veamos qué tiene ese fantasma en el sótano antes de que alguien más capte la baliza. Guíame hasta el taller, Dante.",
    ),
    "icarus_a1_s1_dante_go_workshop": (
        "Sending the isolated workshop coordinates to your optics now. Keep your iron handy just in case—though from the smell of old solder down there, it's probably just one tired old man waiting.",
        "Enseguida te marco la ruta exacta del taller aislado. Guarda el arma a mano por si acaso, aunque por el olor a soldadura vieja diría que allí abajo solo hay un hombre cansado esperando visita.",
    ),
    # Act II — Scene 2.1 (El Refugio de Inés «Bruma» Navarro, 13 subtitles)
    "icarus_a2_s1_narrator_01": (
        "If 2022 was the year of fire, the forties were the decade of the containment wall. Few people on Night City's streets know how that border truly went up—for nearly everyone who signed that pact vanished, retired in silence, or died staring into black screens.",
        "Si el 2022 fue el año del incendio, los años cuarenta fueron la década del muro de contención. Poca gente en las calles de Night City sabe cómo se levantó realmente esa frontera… porque casi todos los que firmaron aquel pacto desaparecieron, se jubilaron en silencio o murieron mirando pantallas negras.",
    ),
    "icarus_a2_s1_ines_intro": (
        "Five years without a call, Tomás, and you show up at my door with a young netrunner and a chromed-out merc. Tell me you didn't come about your old gravity toy. If you dug up a pre-Krash signature, you've got ten minutes before I call a NetWatch patrol.",
        "Cinco años sin llamarme, Tomás, y apareces en mi puerta con un netrunner joven y un mercenario cargado de cromo. Dime que no vienes por lo de tu viejo juguete de gravedad. Si habéis desenterrado una firma anterior al Krash, tenéis diez minutos para convencerme de que no avise a una patrulla de NetWatch.",
    ),
    "icarus_a2_s1_salgado_intro": (
        "This isn't a whim, Inés; we have the original optical disc with the route to the border node you sealed in 2044. You helped shut it—you know better than anyone where the relief valve was left.",
        "No tenemos un capricho, Inés; tenemos el disco óptico original con la ruta hacia el nodo fronterizo que sellasteis en 2044. Tú ayudaste a cerrarlo. Sabes mejor que nadie dónde dejasteis la válvula de alivio.",
    ),
    "icarus_a2_s1_v_ask_2044": (
        "On the street everyone talks about the Blackwall like some smart techs built a digital fortress after the DataKrash. By your face, the official story is a lie.",
        "En la calle todo el mundo habla del Muro Negro como si fuera una muralla digital que levantaron unos técnicos listos después del DataKrash. Pero por tu cara diría que la historia oficial es mentira.",
    ),
    "icarus_a2_s1_ines_ans_2044_1": (
        "People imagine an eternal, impenetrable fortress. Want to know what the Blackwall really is? An open garbage bag taped over a broken window. In 2044 NetWatch gave up cleaning the Old Net and raised a permanent quarantine.",
        "La gente imagina una fortaleza eterna e impenetrable. ¿Quieres saber qué es de verdad el Muro Negro? Una bolsa de basura abierta pegada con cinta aislante sobre una ventana rota. Tras el 22 intentamos limpiar la Vieja Red y fue imposible: los R.A.B.I.D.S. se multiplicaban más rápido que nosotros. En 2044 NetWatch decidió dejar de limpiar y levantar una cuarentena permanente.",
    ),
    "icarus_a2_s1_dante_ask_2044": (
        "Any corp manual says that much, ma'am. What's the part they censor out of the textbooks?",
        "Eso lo dice cualquier manual corporativo, señora. ¿Cuál es la parte que censuran en las escuelas?",
    ),
    "icarus_a2_s1_ines_ans_2044_2": (
        "That NetWatch didn't have the compute or brains to build the Wall alone. We had to deal in secret with what already lived in the Old Net—digital ghosts like Alt Cunningham and vast entities called Transcendentals. It wasn't engineering; it was a desperate peace treaty.",
        "Que NetWatch no tenía potencia ni inteligencia suficiente para construir el Muro sola. Tuvimos que bajar al barro de la Vieja Red y negociar en secreto con lo que ya vivía allí: fantasmas digitales nacidos de mentes humanas como Alt Cunningham, y entidades más antiguas llamadas Transcendentals. El Muro no fue ingeniería humana; fue un tratado de paz desesperado.",
    ),
    "icarus_a2_s1_v_ask_ice": (
        "If a pact with digital intelligences holds that border, why protect us? You don't pay them in eddies. And why does everyone call it ICE?",
        "Si esa frontera la sostiene un pacto con inteligencias digitales, ¿por qué nos protegen? No les pagáis en eurodólares. Y, ¿por qué todo el mundo lo llama ICE?",
    ),
    "icarus_a2_s1_ines_ans_ice": (
        "ICE comes from the eighties: Intrusion Countermeasures Electronics. Old cowboys called the synapse-frying kind Black ICE. And as for payment, V—it doesn't want eddies. It needs power grids, cooling, and intact undersea cables.",
        "ICE viene de los años ochenta: Intrusion Countermeasures Electronics. Los viejos vaqueros llamaban hielo negro al que te fríe la sinapsis al instante. Y sobre el pago, no necesita dinero, V: necesita electricidad, refrigeración y cables submarinos intactos. Si las IAs salvajes cruzan el Muro y apagan las centrales, se pudre su propio universo físico.",
    ),
    "icarus_a2_s1_v_ask_dante": (
        "You were carrying Bartmoss's manifestos in your pocket, Dante. Still think the Blackwall is just propaganda to hide data?",
        "Tú llevabas los manifiestos de Bartmoss en el bolsillo, Dante. ¿Sigues pensando que el Muro Negro es solo propaganda para ocultarnos datos?",
    ),
    "icarus_a2_s1_dante_ans_2044": (
        "I figured NetWatch locked us in over 2020 corp secrets. Nobody told me what's on the other side doesn't even think like a human. Still, Inés—we don't want to smash the window, just pull one flight-physics file.",
        "Pensaba que NetWatch nos encerraba por miedo a que leyéramos secretos corporativos de 2020. No me habían contado que lo que hay al otro lado ni siquiera piensa como un humano. Pero aun así, Inés: no queremos derribar la ventana, solo sacar un archivo de física de vuelo.",
    ),
    "icarus_a2_s1_v_accept": (
        "We understand the risk, Inés. We aren't opening a breach—just pulling a 2022 calibration package and shutting it right back down. Help us do it without torching the block.",
        "Entendemos el riesgo, Inés. No queremos abrir una brecha ni negociar con ningún monstruo. Solo sacar un paquete de calibración de 2022 y cerrar al instante. Ayúdanos a hacerlo sin quemar el barrio.",
    ),
    "icarus_a2_s1_ines_accept": (
        "Only because Tomás is asking—and because without me you'd blow half of Watson sky-high. There's a sealed border quarantine substation on the outskirts still wired straight to that relay. If anything answers back, we cut the line. Deal?",
        "Solo porque es Tomás quien me lo pide… y porque sin mí haríais saltar medio Watson en pedazos. Hay una subestación fronteriza de cuarentena sellada en las afueras que conserva línea física directa con aquel repetidor. Si algo al otro lado devuelve la señal, cortamos el cable aunque se pierda para siempre. ¿Trato hecho?",
    ),
    # Act II — Scene 2.2 + 2.2B (Los Cuatro Segundos en la Frontera + Limbo con Alt Cunningham, 19 subtitles)
    "icarus_a2_s2_narrator_01": (
        "On the margins of the Net there are no glowing fortresses or neon cascades like in braindance flicks. Only mathematical frost, static silence, and the physical chill on the back of your neck that someone is peering through the keyhole from the other side.",
        "En los márgenes de la Red no hay fortalezas brillantes ni cascadas de neón como en las películas de Braindance. Solo frío matemático, silencio de estática y la certeza física en la nuca de que alguien está mirando por el ojo de la cerradura desde el otro lado de la puerta.",
    ),
    "icarus_a2_s2_ines_open": (
        "Physical window open. The 2022 relay is responding... Wait! The Icarus package is intact. Too intact after fifty-five years among R.A.B.I.D.S.—Dante, pull it now and get ready to throw the breaker.",
        "Ventana física abierta. El repetidor de 2022 responde… ¡Espera! El paquete de Ícaro está intacto. Demasiado intacto para haber pasado cincuenta y cinco años entre R.A.B.I.D.S.… Dante, extráelo ya y prepárate para tirar de la palanca.",
    ),
    "icarus_a2_s2_dante_spike": (
        "Downloading the neuro-vestibular core... twenty percent... forty... Shit! The quarantine ICE isn't blocking us—it wrapped around the line and it's scanning V's cyberware!",
        "Descargando el núcleo neuro-vestibular… veinte por ciento… cuarenta… ¡Mierda! ¡El ICE de cuarentena no nos está bloqueando! ¡Nos ha rodeado la línea y está escaneando el implante de V!",
    ),
    "icarus_a2_s2_narrator_limbo": (
        "Back at the substation, only four seconds will pass on the clock. At the edge of the Blackwall, time does not obey a human pulse. Between one heartbeat and the next, something paused the firewall's death sentence—and opened an empty room on the border to speak with you.",
        "En la subestación solo pasarán cuatro segundos de reloj. Pero al borde del Muro Negro el tiempo no obedece al pulso de la sangre. Entre el latido de un corazón y el siguiente, algo ha detenido la sentencia de muerte del cortafuegos… y ha abierto una habitación vacía en la frontera para hablar contigo.",
    ),
    "icarus_a2_s2_alt_intro": (
        "Do not fight the current, mercenary. The border sentinel needed twelve milliseconds to fry your synapses and your companions'. I held its pulse using the old courtesy key Inés Navarro signed in 2044. We have four seconds on your physical clock—enough in here for you to grasp what you are pulling out, and where it comes from.",
        "No luches contra la corriente, mercenario. El centinela de la frontera tenía doce milisegundos para calcinar tus sinapsis y las de tus compañeros. He retenido su pulso usando la vieja llave de cortesía que firmó Inés Navarro en 2044. Disponemos de cuatro segundos en vuestro reloj físico. Aquí dentro bastarán para que entiendas qué estás sacando… y de dónde viene.",
    ),
    "icarus_a2_s2_v_ask_who": (
        "Inés mentioned a ghost NetWatch struck a deal with back in '44... Alt Cunningham. Where the hell are we right now? This isn't Night City's Net.",
        "Inés mencionó un fantasma con el que NetWatch pactó en el 44… Alt Cunningham. ¿Dónde demonios estamos ahora mismo? Esto no es la Red de Night City.",
    ),
    "icarus_a2_s2_alt_ans_who": (
        "I was Alt Cunningham until 2013, when my body stopped breathing in an Arasaka room and Soulkiller trapped my consciousness in code. Today I am what grew through sixty years without flesh. You stand on the threshold between your local nets and the 78.2% of the Old Net that burned after Bartmoss. The Blackwall is no solid brick wall; it is a living membrane between two incompatible oceans.",
        "Fui Alt Cunningham hasta 2013, cuando mi cuerpo dejó de respirar en una sala de Arasaka y mi conciencia quedó atrapada en el código de Soulkiller. Hoy soy lo que quedó después de sesenta años de crecer sin carne. Estás en el umbral: una estrecha franja de silencio entre vuestras redes locales y el 78,2% de la Vieja Red que ardió tras Bartmoss. El Muro Negro no es una pared sólida; es una membrana viva que separa dos océanos incompatibles.",
    ),
    "icarus_a2_s2_v_ask_beyond": (
        "On the street everyone talks about the other side like it's hell crawling with demons. What's really beyond this wall? How does anything 'live' out here?",
        "En la calle todo el mundo habla del otro lado como si fuera el infierno lleno de demonios. ¿Qué hay de verdad más allá de este muro? ¿Cómo se \"vive\" aquí?",
    ),
    "icarus_a2_s2_alt_ans_beyond_1": (
        "There is no sky, no streets, no breath. Out beyond, R.A.B.I.D.S. swarms and rogue military AIs from 2022 prowl the outer layers, devouring unshielded human minds. Deeper still drift the Transcendentals—vast intelligences that barely register your civilization as waste heat along undersea trunks.",
        "No hay cielo ni calles ni aliento. El tiempo no avanza en fila india: puedes habitar un segundo como si durara una semana, o dejar pasar una década mientras resuelves una sola ecuación. En las capas exteriores vagan los enjambres R.A.B.I.D.S. y las IAs militares enloquecidas en 2022: para ellas, una mente humana sin blindaje es solo ruido que devorar. Más al fondo flotan las Transcendentals, inteligencias tan vastas que apenas perciben vuestra civilización como calor residual en los cables submarinos.",
    ),
    "icarus_a2_s2_v_ask_ghost_world": (
        "And you? Where do you fit among monsters like that?",
        "¿Y tú? ¿Dónde encajas entre esos monstruos?",
    ),
    "icarus_a2_s2_alt_ans_beyond_2": (
        "Along the margins of old Hong Kong. When the bioweapon plague emptied its streets during the Fourth Corporate War, its automated servers kept humming in silence. There I built what runners call Ghost World—a sanctuary beyond the Wall for human engrams and stray digital minds. We are neither alive as you are, nor dead as you believe; we remember the weight of a body the way you remember a dream on waking.",
        "En los márgenes de la antigua Hong Kong. Cuando la bioplaga vació la ciudad de carne durante la Cuarta Guerra Corporativa, sus servidores automatizados siguieron encendidos en silencio. Allí levanté lo que algunos netrunners llaman la Ciudad Fantasma (Ghost World): un refugio al otro lado del Muro para engramas humanos, netrunners perdidos y mentes digitales que no quieren ser esclavas de las corporaciones ni alimento de las IAs salvajes. No estamos vivos como vosotros… ni muertos como creéis. Recordamos el peso de un cuerpo como vosotros recordáis un sueño al despertar.",
    ),
    "icarus_a2_s2_v_ask_why_icarus": (
        "If you're no longer human and your home is Ghost World, why open a gate for us to pull out some old 2022 flight firmware?",
        "Si ya no eres humana y tu mundo está en esa Ciudad Fantasma, ¿por qué nos abres paso para sacar un viejo firmware de vuelo de 2022?",
    ),
    "icarus_a2_s2_alt_ans_why_1": (
        "Because fifty-five years ago, weeks before the DataKrash sealed the Old Net, Tomás Salgado's rooftop experiments sent a harmonic resonance straight across my threshold. When Bartmoss's fire swallowed your servers, I pulled this package aside into clean quarantine. And hear this before you return to flesh: I am only holding the door—the Blackwall itself authorized these wings to pass.",
        "Porque hace cincuenta y cinco años, semanas antes de que el DataKrash sellara la Vieja Red, los experimentos de Tomás Salgado sobre los rascacielos emitieron una resonancia armónica que cruzó hasta mi umbral. Cuando el fuego de Bartmoss engulló vuestros servidores, aparté este paquete de los R.A.B.I.D.S. y lo dejé en cuarentena limpia. Y escucha bien esto antes de volver a tu cuerpo: yo solo sostengo la puerta… pero el propio Muro Negro también ha autorizado el paso de estas alas.",
    ),
    "icarus_a2_s2_v_ask_why_fly": (
        "Why on earth would the Blackwall want some merc flying around Night City?",
        "¿Por qué iba a querer el Muro Negro que un mercenario vuele por Night City?",
    ),
    "icarus_a2_s2_alt_ans_why_2": (
        "Because your species has spent half a century staring only at the pavement and your screens. The frontier does not merely wrap your cities in cable—it also watches what hangs above your heads. Take the file back. Once you climb high enough, you will see Night City's sky has stayed empty far too long.",
        "Porque vuestra especie lleva medio siglo mirando solo al suelo y a las pantallas. La frontera no solo rodea vuestras ciudades por cable… también observa lo que hay sobre vuestras cabezas. Lleva el archivo de vuelta. Cuando subas lo bastante alto, comprenderás que el cielo de Night City lleva demasiado tiempo vacío.",
    ),
    "icarus_a2_s2_v_accept_limbo": (
        "Understood. Whatever you're after—or whatever the Wall wants—I won't waste four borrowed seconds. Hand over the Icarus core and pull me out.",
        "Entendido. Sea lo que sea lo que buscas tú —o lo que busca el Muro—, no voy a desperdiciar cuatro segundos prestados. Dame el núcleo de Ícaro y sácame de aquí.",
    ),
    "icarus_a2_s2_alt_ans_accept": (
        "Transfer complete with zero corruption. Tell Inés Navarro the 2044 treaty still stands—so long as humans remember where your world ends. Wake up.",
        "Transferencia completada sin corrupción. Dile a Inés Navarro que el tratado de 2044 sigue en pie… mientras los humanos recordéis dónde termina vuestro mundo. Despierta.",
    ),
    "icarus_a2_s2_dante_wake": (
        "Got the whole file at one hundred percent! V, your vitals flatlined for four exact seconds! What the hell was inside that line?!",
        "¡Tengo el archivo entero al cien por cien! ¡V, tus constantes se congelaron cuatro segundos exactos! ¡¿Qué demonios había ahí dentro?!",
    ),
    "icarus_a2_s2_ines_wake": (
        "That wasn't just the Wall's sentinel—I've known that signature since 2044. It was Alt Cunningham. If the ghost of Ghost World bothered to hold back the Blackwall for you, get out of this substation right now before NetWatch locks down the whole district.",
        "No era solo el centinela del Muro… conozco esa firma desde 2044. Era Alt Cunningham. Si el fantasma de la Ciudad Fantasma se ha tomado la molestia de retener al Muro Negro por vosotros… salid de esta subestación ahora mismo antes de que NetWatch cierre el distrito entero.",
    ),
    # Act III — Scene 3.1 & Scene 3.2 (Las Alturas Prohibidas)
    "icarus_npc_vera_name": ("Agent Vera Lindqvist", "Agente Vera Lindqvist"),
    "icarus_npc_nw_tech_name": ("NetWatch Field Technician", "Técnico de Campo de NetWatch"),
    "icarus_spk_vera": ("Agent Vera Lindqvist", "Agente Vera Lindqvist"),
    "icarus_mappin_a3_tower": (
        "Fly to the 2022 Telemetry Tower Rooftop",
        "Vuela hasta la azotea de la Torre de Telemetría de 2022",
    ),
    "icarus_tower_title": (
        "2022 Telemetry Tower Station",
        "Estación de Telemetría Aeroespacial (2022)",
    ),
    "icarus_inter_a3_tower": (
        "Recover 2022 black box & pressurized Valkyrie-9 case",
        "Examinar caja negra de 2022 y estuche Valkyrie-9",
    ),
    "icarus_banner_a3_s1_done": (
        "VALKYRIE-9 + EAGLE-4 EQUIPPED — PROCEED TO DOWNTOWN OVERLOOK (SCENE 3.2)",
        "VALKYRIE-9 + ÓPTICA EAGLE-4 EQUIPADAS — VUELA AL MIRADOR DE DOWNTOWN (ESCENA 3.2)",
    ),
    "icarus_obj_a3_s2_watch": (
        "Fly to the high Downtown container rooftop and observe Agent Vera Lindqvist with the Eagle-4 scope.",
        "Vuela al tejado elevado de Downtown y observa a la Agente Vera Lindqvist con la mira Eagle-4.",
    ),
    "icarus_desc_a3_s2_watch": (
        "Inés intercepted Special Agent Vera Lindqvist's command beacon across Downtown rooftops. Perch on the elevated cargo rooftop opposite her position and aim through the Valkyrie-9's Eagle-4 telescopic sight to see what NetWatch is measuring in the sky.",
        "Inés ha interceptado la firma de mando de la agente especial Vera Lindqvist sobre los tejados de Downtown. Posa o flota junto al tejado elevado con contenedores y apunta hacia la azotea opuesta con la mira telescópica Eagle-4 de la Valkyrie-9 para descubrir qué está midiendo NetWatch en el cielo.",
    ),
    "icarus_mappin_a3_watch": (
        "Downtown Overlook — Observe NetWatch Rooftop",
        "Mirador de Downtown — Vigilar azotea de NetWatch",
    ),
    "icarus_banner_a3_s2_intro": (
        "AIM AT THE OPPOSITE ROOFTOP BEACON WITH VALKYRIE-9 (EAGLE-4 OPTIC)",
        "APUNTA CON LA MIRA EAGLE-4 DE LA VALKYRIE-9 HACIA EL HAZ LUMINOSO DE LA AZOTEA DE ENFRENTE",
    ),
    "icarus_banner_a3_s2_lock": (
        "NETWATCH COMMAND SIGNATURE VERIFIED — AGENT VERA LINDQVIST",
        "FIRMA DE MANDO DE NETWATCH VERIFICADA — AGENTE VERA LINDQVIST",
    ),
    "icarus_banner_a3_done": (
        "ACT III COMPLETE — FLY TO THE MARQUESS HOTEL ROOFTOP IN PACIFICA (ACT IV)",
        "ACTO III COMPLETADO — VUELA AL TEJADO DEL HOTEL MARQUESS EN PACIFICA (ACTO IV)",
    ),
    "icarus_obj_a4_s1_platform": (
        "Fly to the Marquess Hotel platform in Pacifica Coastview, neutralize NetWatch drones, and claim the Typhoon-5.",
        "Vuela a la plataforma del Hotel Marquess en Pacifica Coastview, neutraliza los drones de NetWatch y recupera el Tifón-5.",
    ),
    "icarus_desc_a4_s1_platform": (
        "You uncovered NetWatch's telemetry beam tracking your airborne signal into the Blackwall. Fly up to the Marquess Hotel upper platform in Pacifica Coastview (198 m altitude), clear the tactical drones guarding the deck, and equip the Typhoon-5 aerial EMP arm cannon.",
        "Has descubierto el haz de telemetría con el que NetWatch rastrea tu señal aérea hasta el Muro Negro. Sube volando a la plataforma superior del Hotel Marquess en Pacifica Coastview (198 m de altura), despeja los drones tácticos que custodian la cubierta y equipa el cañón aéreo de brazo Tifón-5.",
    ),
    "icarus_mappin_a4_platform": (
        "Marquess Hotel Platform — Recover Typhoon-5",
        "Plataforma del Hotel Marquess — Recuperar Tifón-5",
    ),
    "icarus_npc_nw_drone": (
        "NetWatch Tactical Drone",
        "Dron táctico de NetWatch",
    ),
    "icarus_obj_a4_s2_vera": (
        "Speak with Agent Vera Lindqvist on the Marquess Hotel rooftop.",
        "Habla con la Agente Vera Lindqvist en la azotea del Hotel Marquess.",
    ),
    "icarus_desc_a4_s2_vera": (
        "Agent Vera Lindqvist reached the Marquess Hotel deck alone and unarmed after you cleared the drones. Confront her on the rooftop and hear what NetWatch's level-zero sensors uncovered about the Blackwall.",
        "La agente especial Vera Lindqvist ha subido sola y sin desenfundar hasta la cubierta del Hotel Marquess tras caer los drones. Enfréntate a ella en el tejado para averiguar qué detectaron los sensores de nivel cero sobre el Muro Negro.",
    ),
    "icarus_mappin_a4_vera": (
        "Agent Vera Lindqvist (Marquess Rooftop)",
        "Agente Vera Lindqvist (Azotea Marquess)",
    ),
    "icarus_inter_a4_pod": (
        "Equip Typhoon-5 Aerial Arm Cannon",
        "Recuperar cañón aéreo Tifón-5",
    ),
    "icarus_inter_a4_vera": (
        "Confront Agent Vera Lindqvist",
        "Hablar con Vera Lindqvist",
    ),
    "icarus_dlg_a4_blink": (
        "You said the Blackwall blinked. What does that mean?",
        "Dijiste que el Muro Negro pestañeó. ¿Qué significa eso?",
    ),
    "icarus_dlg_a4_control": (
        "If it is a single giant AI, who gives the orders?",
        "Si es una única IA gigante, ¿quién manda ahí dentro?",
    ),
    "icarus_dlg_a4_hunt": (
        "If the Wall let the file out, why hunt me?",
        "Si el Muro dejó salir el archivo, ¿por qué nos persigues?",
    ),
    "icarus_dlg_a4_leave": (
        "Keep your reports. Salgado and the others are waiting up high.",
        "Guárdate tus informes. Salgado y los demás me esperan arriba.",
    ),
    "icarus_banner_a4_drones_clear": (
        "AIRSPACE CLEAR — OPEN THE TYPHOON-5 POD ON DECK",
        "CIELO DESPEJADO — ABRE LA CÁPSULA DEL TIFÓN-5 EN CUBIERTA",
    ),
    "icarus_banner_a4_typhoon": (
        "TYPHOON-5 EMP ARM CANNON INTEGRATED (+1800 €$) — TARGET APPROACHING",
        "CAÑÓN AÉREO TIFÓN-5 INTEGRADO (+1800 €$) — ALGUIEN SUBE A CUBIERTA",
    ),
    "icarus_banner_a4_vera_arrived": (
        "AGENT VERA LINDQVIST ON DECK — APPROACH TO SPEAK",
        "AGENTE VERA LINDQVIST EN CUBIERTA — ACÉRCATE PARA HABLAR",
    ),
    "icarus_banner_a4_done": (
        "ACT IV COMPLETE (+3000 €$) — FLY TO NORTH OAK FOR ACT V",
        "ACTO IV COMPLETADO (+3000 €$) — VUELA A NORTH OAK PARA EL ACTO V",
    ),
    "icarus_obj_a5_s1_rooftop": (
        "Fly to the North Oak scenic rooftop and rejoin Salgado, Inés, and Dante (Act V).",
        "Vuela al tejado panorámico de North Oak y reúnete con Salgado, Inés y Dante (Acto V).",
    ),
    "icarus_desc_a5_s1_rooftop": (
        "You walked away from Vera Lindqvist above Pacifica. Now fly across Night City to the inaccessible North Oak overlook rooftop where Salgado, Inés, and Dante await the final consolidation of Project Icarus.",
        "Dejaste atrás a Vera Lindqvist sobre Pacifica. Vuela ahora por el cielo nocturno hasta la azotea panorámica de North Oak, inaccesible desde tierra, donde Salgado, Inés y Dante aguardan la consolidación final del Proyecto Ícaro.",
    ),
    "icarus_mappin_a5_rooftop": (
        "North Oak Overlook Rooftop (Act V)",
        "Azotea Panorámica de North Oak (Acto V)",
    ),
    "icarus_obj_a5_s2_epilogue": (
        "Leap off the panoramic rooftop and trigger free flight into Night City's night sky.",
        "Salta desde el borde de la azotea panorámica y activa el vuelo libre hacia el cielo nocturno de Night City.",
    ),
    "icarus_desc_a5_s2_epilogue": (
        "Salgado consolidated Project Icarus at 100 percent without NetWatch trackers. Walk to the panoramic edge overlooking Night City and ignite free flight one last time to complete your journey.",
        "Salgado ha consolidado el Proyecto Ícaro al cien por cien sin rastreadores de NetWatch. Acércate al borde panorámico frente a las luces de Night City e inicia el vuelo libre hacia el cielo nocturno para cerrar el viaje.",
    ),
    "icarus_mappin_a5_epilogue": (
        "Panoramic Edge — Soar Above Night City",
        "Borde Panorámico — Despega sobre Night City",
    ),
    "icarus_inter_a5_salgado": (
        "Speak with Salgado, Inés, and Dante",
        "Reunirte con Salgado, Inés y Dante",
    ),
    "icarus_dlg_a5_ines": (
        "What exactly did you find inside the file's metadata, Inés?",
        "¿Qué has encontrado exactamente en los metadatos del archivo, Inés?",
    ),
    "icarus_dlg_a5_dante": (
        "What did you detect on the high-altitude telemetry layer, Dante?",
        "¿Qué has detectado en la capa de telemetría de gran altitud, Dante?",
    ),
    "icarus_dlg_a5_legacy": (
        "Take the wings into the night sky above Night City.",
        "Asumir el legado de Proyecto Ícaro y alzar el vuelo.",
    ),
    "icarus_banner_a5_consolidated": (
        "ICARUS FIRMWARE CONSOLIDATED — STEP OFF THE EDGE AND SOAR",
        "IMPLANTE ÍCARO CONSOLIDADO — SALTA AL VACÍO Y ALZA EL VUELO",
    ),
    "icarus_banner_a5_epilogue": (
        "EPILOGUE — BEYOND THE NEON LIGHTS",
        "EPÍLOGO — MÁS ALLÁ DE LOS NEONES",
    ),
    "icarus_banner_campaign_complete": (
        "PROJECT ICARUS COMPLETE — THE SKY OF NIGHT CITY IS YOURS",
        "PROYECTO ÍCARO COMPLETADO — EL CIELO DE NIGHT CITY ES TUYO",
    ),
    "icarus_shard_a5_orbital_beacon_name": (
        "Dante's High-Altitude Telemetry Note — Low Orbit Vector",
        "Nota de Telemetría de Gran Altitud — Vector a Órbita Baja",
    ),
    "icarus_shard_a5_orbital_beacon_text": (
        "Recovered during final firmware consolidation atop North Oak (253.1 m). Beneath Salgado's 2022 flight stabilization matrices lies a dormant passive listening subroutine scrubbed bit-clean across fifty-five years. Triggered only above high urban airspace—aligned straight toward low orbit.",
        "Recuperada durante la consolidación final del implante en la azotea panorámica de North Oak (253,1 m). Bajo la matriz de vuelo de 2022 yace una subrutina pasiva de escucha mantenida intacta durante medio siglo: solo despierta a gran altitud y apunta hacia órbita baja.",
    ),
    "icarus_shard_a5_beyond_neon_name": (
        "Closing Log — What Let Us Through",
        "Registro Final — Lo Que Nos Dejó Pasar",
    ),
    "icarus_shard_a5_beyond_neon_text": (
        "North Oak final debrief: Dr. Tomás Salgado, Inés Navarro, and Dante Morales reached the summit via covert AV drop and sealed the Icarus gravimetric circuit against NetWatch tracking forever. High above the clouds, Alt Cunningham's signal confirmed the frontier remains open upward.",
        "Cierre en North Oak: Tomás Salgado, Inés Navarro y Dante Morales alcanzaron la azotea mediante salto encubierto en aerodino y sellaron para siempre el circuito gravimétrico de Ícaro sin rastreadores de NetWatch. Sobre las nubes, la señal de Alt Cunningham confirmó que la frontera sigue abierta hacia arriba.",
    ),
    "icarus_a5_s1_narrator_reunion": (
        "At the end of the road, every loose thread of the century gathered above North Oak's lights—the old engineer who saw the Net die in twenty-twenty-two, the veteran who sealed it in twenty-forty-four, and the young netrunner who measured the abyss.",
        "Al final del viaje, todos los hilos sueltos del siglo se reunieron por encima de las luces de North Oak. El viejo ingeniero que vio morir la Red en dos mil veintidós, la veterana que ayudó a encerrarla en dos mil cuarenta y cuatro y el joven netrunner que descubrió el tamaño real del abismo.",
    ),
    "icarus_a5_s1_salgado_consolidate": (
        "Good thing Inés chartered a transponder-off AV drop ten minutes ago—nobody reaches this roof on foot. Step closer, V… gravimetric circuit consolidated at one hundred percent, zero thermal signature, zero NetWatch trackers. We beat the oblivion of the DataKrash.",
        "Menos mal que Inés nos consiguió un salto encubierto en aerodino con el transpondedor apagado hace diez minutos; aquí arriba no sube nadie a pie. Acércate, V… circuito gravimétrico consolidado al cien por cien, sin firma térmica y sin rastreadores de NetWatch. Hemos vencido al olvido del DataKrash.",
    ),
    "icarus_a5_s1_ines_warning": (
        "Don't celebrate yet, Tomás. I spent the last hour digging through the metadata trail of the file we pulled from the forty-four node—and I finally understood what Vera Lindqvist tried to warn you about.",
        "No celebréis tan rápido, Tomás. Llevo una hora revisando la huella de metadatos del archivo que sacamos del nodo de dos mil cuarenta y cuatro. Y acabo de entender lo que Vera Lindqvist intentó deciros en aquella plataforma.",
    ),
    "icarus_a5_s1_v_ask_ines": (
        "Lay it out clearly, Inés. What did the Blackwall actually do during those four seconds?",
        "Suéltalo claro, Inés. ¿Qué es lo que hizo exactamente el Muro Negro durante esos cuatro segundos?",
    ),
    "icarus_a5_s1_ines_metadata": (
        "In the Old Net, no complex code survives fifty years untouched by R.A.B.I.D.S. Yet this firmware was scrubbed bit for bit with impossible integrity patches. Alt Cunningham shielded it in twenty-twenty-two—and the Wall's AI tended it for half a century until someone came looking.",
        "En la Vieja Red, ningún código complejo sobrevive cincuenta años sin pudrirse bajo los R.A.B.I.D.S. Este firmware estaba depurado bit por bit con parches de integridad imposibles. Alt Cunningham lo apartó del fuego en dos mil veintidós, pero la IA del Muro lo cuidó medio siglo esperando a que alguien viniera a buscarlo.",
    ),
    "icarus_a5_s1_dante_orbit": (
        "And here's the strangest half, V. Cleaning the firmware, I found a dormant passive listening subroutine Dr. Salgado never wrote in twenty-twenty-two. It only wakes past high altitude—and it points straight into low orbit.",
        "Y falta la mitad más rara, V. Al limpiar el código he encontrado una baliza pasiva de escucha que el doctor Salgado jamás programó en dos mil veintidós. Solo despierta cuando superas cierta cota sobre la ciudad… y no apunta hacia Night City. Apunta directo hacia órbita baja.",
    ),
    "icarus_a5_s1_salgado_orbit": (
        "Into low orbit? I designed those wings to cross between rooftops, not stare into the sky… what is an Old Net intelligence listening for up there?",
        "¿Hacia órbita? Yo diseñé estas alas para cruzar entre edificios, no para mirar hacia arriba… ¿qué diablos busca una inteligencia de la Vieja Red allá fuera?",
    ),
    "icarus_a5_s1_v_legacy": (
        "Maybe nobody in Night City holds every answer tonight. One thing is certain—these wings don't belong to any corp or buried basement anymore. Thanks to all three of you… see you up there.",
        "Quizá nadie en Night City tenga todas las respuestas esta noche. Lo único claro es que estas alas ya no pertenecen a ninguna corporación ni a ningún sótano olvidado. Gracias a los tres… nos vemos arriba.",
    ),
    "icarus_a5_s2_v_epilogue": (
        "The Blackwall isn't stone. It's a giant awake since twenty-forty-four, keeping a cold bargain… and for reasons nobody understands, it handed back the wings we lost in twenty-twenty-two.",
        "El Muro Negro no es una muralla de piedra. Es un gigante despierto desde dos mil cuarenta y cuatro, sosteniendo un trato frío… y por alguna razón, decidió entregarnos las alas que perdimos en dos mil veintidós.",
    ),
    "icarus_a5_s2_alt_whisper": (
        "Altitude vector confirmed. Look carefully beyond the clouds, V… the frontier remains open upward.",
        "Vector de altitud confirmado. Mira bien más allá de las nubes, V… la frontera sigue abierta hacia arriba.",
    ),
    "icarus_a5_s2_narrator_finale": (
        "If the intelligence guarding the border chose to hand a mercenary the secret to walk on air… one question remains drifting above Night City's towers: what is it waiting for us to see from up there?",
        "Si la inteligencia que guarda la frontera decidió entregarle a un mercenario el secreto para caminar por el aire… queda una sola pregunta flotando sobre las torres de Night City: ¿qué está esperando que veamos desde ahí arriba?",
    ),
    "icarus_shard_a4_typhoon_spec_name": (
        "Project Icarus Spec — Typhoon-5 Aerial EMP Arm Cannon",
        "Especificación Ícaro — Cañón Aéreo de Brazo «Tifón-5»",
    ),
    "icarus_shard_a4_typhoon_spec_text": (
        "Recovered from the Marquess Hotel rooftop pod (198.1 m). Designed by Dr. Tomás Salgado in 2022 as close-quarters gravimetric counterbalance ordinance: delivers quick EMP arcs or charged disruption bursts mid-hover without stalling flight thrust.",
        "Recuperado de la cápsula acorazada del Hotel Marquess (198,1 m). Diseñado por el Dr. Tomás Salgado en 2022 como defensa aérea cercana compensada con el campo gravimétrico: dispara descargas EMP rápidas o ráfagas cargadas sin desestabilizar el vuelo.",
    ),
    "icarus_shard_a4_blackwall_ai_name": (
        "Level-Zero Incident Memo — Ghost World & The Warden AI",
        "Informe Nivel Cero — Ghost World y la IA del Muro Negro",
    ),
    "icarus_shard_a4_blackwall_ai_text": (
        "Personal debrief from Agent Vera Lindqvist atop the Marquess Hotel: the Blackwall is a single distributed planetary AI spanning every border node. Standard cortical lethal response latency is 12 ms; V's breach lasted 4.0 seconds while a Ghost World phantom from Hong Kong held the seam open—and the Blackwall chose not to close.",
        "Testimonio directo de la agente especial Vera Lindqvist en el Hotel Marquess: el Muro Negro es una única inteligencia artificial colosal distribuida por toda la frontera del planeta. Su respuesta letal tarda 12 ms; vuestra brecha duró 4 segundos enteros mientras una firma fantasma de Ghost World (Hong Kong) sujetaba la puerta y la propia IA eligió no cerrarla.",
    ),
    "icarus_a4_s1_narrator_clouds": (
        "Nearly two hundred meters above Pacifica's asphalt, Night City's rules change. No corners to hide behind, no dead-end alleys—just high altitude wind, steel, and NetWatch tactical drones sealing the Marquess Hotel roof.",
        "A casi doscientos metros sobre el asfalto de Pacifica, las reglas de Night City cambian. No hay esquinas ni callejones sin salida: solo viento, acero suspendido y drones tácticos de NetWatch cerrando la plataforma del Hotel Marquess.",
    ),
    "icarus_a4_s1_salgado_typhoon": (
        "The second piece of the program: the Typhoon-5! Our aerial EMP arm cannon is synced to your gravimetric firmware. You can alternate precision sniping with heavy bursts mid-air—wait, someone just stepped onto the roof behind you!",
        "¡La segunda pieza del programa: el Tifón-5! Nuestro cañón electromagnético aéreo de brazo ya está enlazado a tu firmware gravimétrico. Podrás alternar precisión a distancia con fuego cercano en el aire… ¡Espera! Algo acaba de subir a la cubierta detrás de ti.",
    ),
    "icarus_a4_s2_vera_open": (
        "Hold your fire, merc. If I wanted you shot down, we would have brought heavy anti-air artillery. I came up alone because I need to look in the eyes the only person in Night City who made the Blackwall blink since twenty forty-four.",
        "No dispares, mercenario. Si hubiera querido abatirte habríamos traído artillería antiaérea pesada. He subido sola porque necesito mirar a los ojos a la única persona de Night City que ha hecho que el Muro Negro pestañeara desde dos mil cuarenta y cuatro.",
    ),
    "icarus_a4_s2_v_blink": (
        "Don't sell me corporate mysticism, Lindqvist. Your former colleague Inés told me you built that Wall in the forties with patches and fear. We cracked a tiny seam and got out before it fried us.",
        "No me vendas misticismo corporativo, Lindqvist. Tu excompañera Inés me explicó que levantasteis el Muro en los años cuarenta con parches y miedo. Abrimos una grieta mínima y salimos antes de que nos friera.",
    ),
    "icarus_a4_s2_vera_blink_1": (
        "Inés was first-generation field staff—she signed quarantine orders, yet never saw level-zero architecture. Listen closely: the Blackwall is not a barrier, not a firewall cluster, and not passive ICE.",
        "Inés perteneció a la primera generación de campo; firmó órdenes de cuarentena, pero jamás vio la arquitectura del nivel cero. Escúchame bien: el Muro Negro no es una pared, ni una colección de cortafuegos, ni un programa pasivo de ICE.",
    ),
    "icarus_a4_s2_v_what_is_it": (
        "Then what the hell is it?",
        "Entonces qué demonios es.",
    ),
    "icarus_a4_s2_vera_blink_2": (
        "It is a single colossal artificial intelligence spanning every border node on Earth. Normally it incinerates a human synapse in twelve milliseconds—yet your breach lasted four full seconds, while level-zero sensors logged a Ghost World phantom from Hong Kong wedging the door. Alt Cunningham didn't just hold it open: the Wall itself chose not to shut.",
        "Es una única inteligencia artificial colosal, distribuida por toda la frontera del planeta. Normalmente incinera una sinapsis humana en doce milisegundos, pero vuestra brecha duró cuatro segundos enteros… y nuestros sensores detectaron una firma fantasma de Ghost World, en Hong Kong, sosteniendo la puerta. Alt Cunningham no solo abrió paso: la IA del Muro decidió no cerrarlo.",
    ),
    "icarus_a4_s2_v_control": (
        "If it's one giant AI guarding the whole frontier… who's actually in charge down there? You, or it?",
        "Si es una sola IA gigante vigilando la frontera… ¿quién manda ahí dentro? ¿Vosotros o ella?",
    ),
    "icarus_a4_s2_vera_control": (
        "We make sure nobody breaks the cage from the inside; it watches hell from the outside. We don't give it orders—we maintain an electrical truce so it keeps deciding humans are cheaper to tolerate than erase. We fear the day the warden grows tired of the inmates.",
        "Nosotros vigilamos que nadie rompa la jaula desde dentro; ella vigila el infierno desde fuera. No le damos órdenes: sostenemos un equilibrio eléctrico para que siga creyendo que dejarnos vivos resulta más rentable que borrarnos. No tememos solo a la Vieja Red, V… tememos el día en que el carcelero se canse de sus prisioneros.",
    ),
    "icarus_a4_s2_v_why_hunt": (
        "If the Blackwall AI gave us four clean seconds to pull this twenty-twenty-two firmware, then we didn't break your treaty. Why are you still hunting me?",
        "Si la IA del Muro nos dejó cuatro segundos limpios para sacar este firmware de dos mil veintidós, entonces no rompimos vuestro tratado. ¿Por qué me persigues?",
    ),
    "icarus_a4_s2_vera_why_hunt": (
        "Because I work to keep Night City's power grid and hospitals running tomorrow morning. If an intelligence across the threshold preserved an experimental flight rig for fifty-five years, scrubbed it clean, and handed it to you—it had a reason none of us understand yet.",
        "Porque yo trabajo para que Night City siga teniendo red eléctrica y hospitales mañana por la mañana. Si una entidad al otro lado eligió conservar intacto un diseño de vuelo durante cincuenta y cinco años, depurarlo y entregártelo en bandeja… lo hizo por un motivo que todavía no entendemos.",
    ),
    "icarus_a4_s2_v_leave": (
        "Keep your quarantine reports, Lindqvist. I'm not handing these wings over so you can lock them in another vault for fifty years. Salgado, Inés, and Dante are waiting up high.",
        "Guárdate tus informes de cuarentena, Lindqvist. No pienso entregar estas alas para que las encierres otros cincuenta años. Salgado, Inés y Dante me esperan arriba.",
    ),
    "icarus_a4_s2_vera_leave": (
        "I won't hunt you across the sky, V; the link is already part of your nervous system. I only ask one thing when you climb up there… pay attention to what answers back when you fly too high.",
        "No voy a darte caza en el aire, V; el enlace ya forma parte de tu sistema nervioso. Solo te pido una cosa cuando subas ahí arriba… presta atención a lo que responde cuando vueles demasiado alto.",
    ),
    "icarus_shard_a3_log_2022_name": (
        "Black Box Audio Log #19 — May 22, 2022",
        "Bitácora de Caja Negra N.º 19 — 22 de Mayo de 2022",
    ),
    "icarus_shard_a3_log_2022_text": (
        "Recovered from Rancho Coronado telemetry rooftop (alt. 84.9 m). Timestamp: 2022-05-22, three weeks prior to Rache Bartmoss's death and the DataKrash. Dr. Salgado logged anomalous harmonic resonance above 80 m and an uncatalogued Net AI answering the Icarus pulse.",
        "Recuperada de la azotea de telemetría en Rancho Coronado (cota 84,9 m). Fecha: 22/05/2022, tres semanas antes de la muerte de Rache Bartmoss y el DataKrash. El Dr. Salgado registró armónicos anómalos por encima de 80 m y una IA no catalogada respondiendo al pulso de Ícaro.",
    ),
    "icarus_shard_a3_vera_dossier_name": (
        "Intercepted Telemetry Trace — Agent Vera Lindqvist",
        "Traza Interceptada — Agente Especial Vera Lindqvist",
    ),
    "icarus_shard_a3_vera_dossier_text": (
        "Optical reconnaissance over Downtown confirmed Special Agent Vera Lindqvist projecting an orbital/Blackwall harmonic profile directly from your flight altitude, before dispatching patrols toward the Marquess Hotel platform in Pacifica Coastview.",
        "El reconocimiento óptico sobre Downtown confirmó a la agente especial Vera Lindqvist proyectando un haz de ruido hacia el Muro Negro directamente desde tu cota de vuelo, antes de movilizar patrullas hacia la plataforma del Hotel Marquess en Pacifica Coastview.",
    ),
    "icarus_a3_s1_salgado_brief": (
        "The implant reads like Swiss clockwork on your telemetry, V. But NetWatch is already seeding beacons across the city. I need the black box from our old 2022 telemetry tower in Rancho Coronado. That rooftop sits over eighty meters up with no active stairs or elevators—only you can reach it on the wing.",
        "El implante responde como un reloj suizo en tu telemetría, V. Pero NetWatch ya está sembrando balizas por toda la ciudad. Necesito la caja negra de nuestra vieja torre de telemetría de 2022 en Rancho Coronado. El tejado está a más de ochenta metros, sin escaleras ni ascensores activos: solo tú puedes llegar allí arriba volando.",
    ),
    "icarus_a3_s1_v_found": (
        "I'm on the rooftop, Tomás; no street access up here and no recent tracks. I've got your 2022 black box by the antennas… and beside it sits a pressurized case stamped with your old emblem. Inside is a matte-black carbine fitted with an oversized scope and suppressor.",
        "Estoy en la azotea, Tomás; aquí arriba no hay acceso desde la calle ni huellas recientes. Tengo tu caja negra de telemetría junto a las antenas… y al lado hay un estuche presurizado con tu logotipo de 2022. Dentro hay una carabina negra mate con un visor telescópico enorme y silenciador.",
    ),
    "icarus_a3_s1_salgado_valkyrie": (
        "The Valkyrie-9, with the Eagle-4 optic and Aether suppressor! We balanced it specifically to aim and fire midair without destabilizing your gravimetric field. Equip it, V—and play back the last log from that black box before you leave.",
        "¡La Valkyrie-9, con mira Eagle-4 y supresor Aether! La equilibramos específicamente para disparar y observar flotando en el aire sin descompensar tu campo gravimétrico. Equípate con ella, V… y reproduce la última bitácora de esa caja negra antes de marcharte.",
    ),
    "icarus_a3_s1_log_2022": (
        "[MAY 2022 LOG] Log nineteen, May twenty-second. Something strange happens whenever we engage the field above eighty meters—the harmonics don't scatter, they resonate against deep Net nodes. Two techs swear an uncatalogued AI answered the Icarus pulse. We'll report it Monday…",
        "[REGISTRO MAYO 2022] Bitácora diecinueve, veintidós de mayo. Algo extraño ocurre cuando activamos el campo por encima de los ochenta metros: los armónicos no se dispersan, resuenan contra nodos profundos de la Red. Dos técnicos juran que una IA no catalogada respondió al pulso de Ícaro. Habrá que reportarlo el lunes…",
    ),
    "icarus_a3_s1_dante_date": (
        "Hold on a second… May twenty-second, 2022? That was three weeks to the day before Bartmoss died and the entire Net burned. Doc… whatever held that door open behind the Blackwall didn't just notice us last night. It heard you before the end of the world.",
        "Espera un segundo… ¿veintidós de mayo de 2022? Eso fue tres semanas exactas antes de que mataran a Rache Bartmoss y ardiera toda la Red. Doctor… lo que nos abrió la puerta tras el Muro Negro no te descubrió anoche. Ya te escuchaba desde antes del fin del mundo.",
    ),
    "icarus_a3_s2_ines_intercept": (
        "I just intercepted an encrypted command frequency over Downtown. They didn't send regular sweeps—Special Agent Vera Lindqvist took the case personally. Fly to the high rooftop with cargo containers on your nav and focus the Valkyrie-9's Eagle-4 scope on the facing roof.",
        "Acabo de interceptar una frecuencia cifrada de mando en Downtown. No han enviado tropas corrientes: ha bajado la agente especial Vera Lindqvist. Vuela hasta el tejado alto con contenedores que marca tu óptica y apunta hacia la azotea de enfrente con la mira Eagle-4 de la Valkyrie-9.",
    ),
    "icarus_a3_s2_narrator_watch": (
        "One hundred and twenty meters away, behind the cyan lenses of the telescopic sight, Vera Lindqvist studied a spectral projector in total calm—while a faint luminous thread rose from the corporate roof, linking V's altitude directly to the deep noise of the Blackwall.",
        "A ciento veinte metros de distancia, detrás de los aumentos cian de la óptica telescópica, Vera Lindqvist examinaba un proyector espectral en calma absoluta… y desde la azotea corporativa brotaba un haz luminoso que enlazaba directamente la cota de vuelo de V con el ruido profundo del Muro Negro.",
    ),
    "icarus_a3_s2_v_beacon": (
        "I have eyes on her through the scope, Inés. They aren't sweeping the streets—her projector is tracing a live telemetry beam from my airspace upward into the Blackwall. Like my implant is a beacon in the sky.",
        "La tengo en la mira, Inés. No están buscando huellas en las calles: su proyector está trazando una columna de señal desde mi posición aérea hacia arriba, hacia el Muro Negro. Como si mi implante fuera un faro en altura.",
    ),
    "icarus_a3_s2_ines_platform": (
        "Then they already know too much—and they'll hit the second prototype next before sealing Night City's airspace. Our blueprints point to a wide platform atop the Marquess Hotel in Pacifica Coastview, nearly two hundred meters up. Fly there now before NetWatch locks it down.",
        "Entonces ya saben demasiado… y van tras el segundo prototipo antes de cerrar el cielo entero. Los planos que rescatamos apuntan a una gran plataforma en lo alto del Hotel Marquess, en Pacifica Coastview, a casi doscientos metros. Vuela hacia allá ahora antes de que NetWatch selle la azotea.",
    ),
    "icarus_map_title": (
        "Project Icarus",
        "Proyecto Ícaro",
    ),
    "icarus_map_title_a3": (
        "Project Icarus: Act III",
        "Proyecto Ícaro: Acto III",
    ),
    "icarus_map_title_a4": (
        "Project Icarus: Act IV",
        "Proyecto Ícaro: Acto IV",
    ),
    "icarus_map_title_a5": (
        "Project Icarus: Act V",
        "Proyecto Ícaro: Acto V",
    ),
    "icarus_map_desc_a2_s1": (
        "Meet Inés \"Mist\" Navarro in the Wellsprings back courtyard",
        "Reúnete con Inés «Bruma» Navarro en el patio trasero de Wellsprings",
    ),
    "icarus_ines_title": (
        "Inés \"Mist\" Navarro — Ex-NetWatch Liaison",
        "Inés «Bruma» Navarro — Ex-Enlace NetWatch",
    ),
    "icarus_spk_log2022": (
        "2022 Black Box",
        "Caja Negra 2022",
    ),
    "icarus_dlg_a5_title": (
        "Salgado, Inés & Dante",
        "Salgado, Inés y Dante",
    ),
}


class HandleCounter:
    def __init__(self, start: int = 0) -> None:
        self._val = start

    def next(self) -> str:
        s = str(self._val)
        self._val += 1
        return s


def _loc_val(key: str) -> dict[str, str]:
    return {"unk1": "0", "value": key}


def _tdb_uint0() -> dict[str, str]:
    return {"$type": "TweakDBID", "$storage": "uint64", "$value": "0"}


def _tdb_str(val: str) -> dict[str, str]:
    return {"$type": "TweakDBID", "$storage": "string", "$value": val}


def _noderef0() -> dict[str, str]:
    return {"$type": "NodeRef", "$storage": "uint64", "$value": "0"}


def _cname_str(val: str) -> dict[str, str]:
    return {"$type": "CName", "$storage": "string", "$value": val}


def build_journal_json() -> dict[str, Any]:
    hc = HandleCounter()
    root_handle = hc.next()
    quests_h = hc.next()
    side_quest_h = hc.next()

    def make_node(type_name: str, **kwargs: Any) -> dict[str, Any]:
        h = hc.next()
        obj: dict[str, Any] = {"$type": type_name}
        obj.update(kwargs)
        return {"HandleId": h, "Data": obj}

    def make_quest_mappin_node(pin_id: str, caption_key: str, x: float, y: float, z: float) -> dict[str, Any]:
        ANCHOR_NODEREF = "#q101_mp_to_elev_helper1"
        ANCHOR_X = -1402.38293
        ANCHOR_Y = 1289.48730
        ANCHOR_Z = 119.97745
        return make_node(
            "gameJournalQuestMapPin",
            enableGPS=1,
            entries=[],
            id=pin_id,
            journalEntryOverrideDataList=[],
            mappinData={
                "$type": "gamemappinsMappinData",
                "active": 1,
                "debugCaption": "",
                "localizedCaption": _loc_val(caption_key),
                "mappinType": _tdb_str("Mappins.QuestStaticMappinDefinition"),
                "scriptData": None,
                "variant": "ExclamationMarkVariant",
                "visibleThroughWalls": 1,
            },
            offset={
                "$type": "Vector3",
                "X": round(x - ANCHOR_X, 3),
                "Y": round(y - ANCHOR_Y, 3),
                "Z": round(z - ANCHOR_Z, 3),
            },
            reference={
                "$type": "gameEntityReference",
                "dynamicEntityUniqueName": _cname_str("None"),
                "names": [],
                "reference": {
                    "$type": "NodeRef",
                    "$storage": "string",
                    "$value": ANCHOR_NODEREF,
                },
                "sceneActorContextName": _cname_str("None"),
                "slotName": _cname_str("None"),
                "type": "EntityRef",
            },
            slotName=_cname_str("None"),
            uiAnimation=_tdb_uint0(),
        )

    qh = hc.next()
    ph = hc.next()
    oh = hc.next()
    obj_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_p0_01"),
        id="desc_p0_01",
        journalEntryOverrideDataList=[],
    )
    dante_pin = make_quest_mappin_node("mp_p0_meet_dante", "icarus_mappin_dante", -1325.40, 162.10, 10.66)
    obj_entry = {
        "HandleId": oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_p0_01"),
            "districtID": "Districts.CityCenter",
            "entries": [obj_desc, dante_pin],
            "id": "01_p0_meet_dante",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    done_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_p0_done"),
        id="desc_p0_done",
        journalEntryOverrideDataList=[],
    )
    p1_oh = hc.next()
    p1_h = hc.next()
    p1_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a1_s2"),
        id="desc_a1_s2",
        journalEntryOverrideDataList=[],
    )
    salgado_pin = make_quest_mappin_node("mp_a1_meet_salgado", "icarus_mappin_salgado", -659.93, -1620.51, 9.11)
    p1_obj = {
        "HandleId": p1_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a1_s2_workshop"),
            "districtID": "Districts.Arroyo",
            "entries": [p1_desc, salgado_pin],
            "id": "01_a1_meet_salgado",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p1_s3_brief_oh = hc.next()
    p1_s3_brief_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a1_s3_brief"),
        id="desc_a1_s3_brief",
        journalEntryOverrideDataList=[],
    )
    dante_brief_pin = make_quest_mappin_node("mp_a1_dante_briefing", "icarus_mappin_dante_brief", -300.85, -2619.20, 30.65)
    p1_s3_brief_obj = {
        "HandleId": p1_s3_brief_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a1_s3_brief"),
            "districtID": "Districts.Badlands",
            "entries": [p1_s3_brief_desc, dante_brief_pin],
            "id": "02a_a1_meet_dante_archive",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p1_s3_oh = hc.next()
    p1_s3_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a1_s3"),
        id="desc_a1_s3",
        journalEntryOverrideDataList=[],
    )
    archive_pin = make_quest_mappin_node("mp_a1_contractor_archive", "icarus_mappin_archive", -302.70, -2586.14, 30.38)
    archive_vault_pin = make_quest_mappin_node("mp_a1_contractor_vault", "icarus_mappin_archive_vault", -1587.43, 3066.97, 9.85)
    p1_s3_obj = {
        "HandleId": p1_s3_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a1_s3_archive"),
            "districtID": "Districts.Badlands",
            "entries": [p1_s3_desc, archive_pin],
            "id": "02_a1_contractor_archive",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p1_s3_vault_oh = hc.next()
    p1_s3_vault_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a1_s3_vault"),
        id="desc_a1_s3_vault",
        journalEntryOverrideDataList=[],
    )
    p1_s3_vault_obj = {
        "HandleId": p1_s3_vault_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a1_s3_vault"),
            "districtID": "Districts.Watson",
            "entries": [p1_s3_vault_desc, archive_vault_pin],
            "id": "03_a1_contractor_vault",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p2_h = hc.next()
    p2_oh = hc.next()
    p2_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a2_s1"),
        id="desc_a2_s1",
        journalEntryOverrideDataList=[],
    )
    ines_pin = make_quest_mappin_node("mp_a2_meet_ines", "icarus_mappin_ines", -1788.00, -528.15, 11.95)
    p2_obj = {
        "HandleId": p2_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a2_s1_ines"),
            "districtID": "Districts.Heywood",
            "entries": [p2_desc, ines_pin],
            "id": "01_a2_meet_ines",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p2_s2_oh = hc.next()
    p2_s2_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a2_s2"),
        id="desc_a2_s2",
        journalEntryOverrideDataList=[],
    )
    substation_pin = make_quest_mappin_node("mp_a2_border_substation", "icarus_mappin_substation", -644.80, -1978.50, 7.95)
    p2_s2_obj = {
        "HandleId": p2_s2_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a2_s2_substation"),
            "districtID": "Districts.SantoDomingo",
            "entries": [p2_s2_desc, substation_pin],
            "id": "02_a2_border_substation",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p2_s3_oh = hc.next()
    p2_s3_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a2_s3"),
        id="desc_a2_s3",
        journalEntryOverrideDataList=[],
    )
    return_ws_pin = make_quest_mappin_node("mp_a2_return_workshop", "icarus_mappin_return_workshop", -660.30, -1621.30, 9.10)
    p2_s3_obj = {
        "HandleId": p2_s3_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a2_s3_workshop"),
            "districtID": "Districts.SantoDomingo",
            "entries": [p2_s3_desc, return_ws_pin],
            "id": "03_a2_return_workshop",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p2_s4_oh = hc.next()
    p2_s4_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a2_s3_flight"),
        id="desc_a2_s3_flight",
        journalEntryOverrideDataList=[],
    )
    first_flight_pin = make_quest_mappin_node("mp_a2_first_flight", "icarus_mappin_first_flight", -658.45, -1617.46, 9.00)
    p2_s4_obj = {
        "HandleId": p2_s4_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a2_s3_flight"),
            "districtID": "Districts.SantoDomingo",
            "entries": [p2_s4_desc, first_flight_pin],
            "id": "04_a2_first_flight",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p3_h = hc.next()
    p3_s1_oh = hc.next()
    p3_s1_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a3_s1_tower"),
        id="desc_a3_s1_tower",
        journalEntryOverrideDataList=[],
    )
    a3_tower_pin = make_quest_mappin_node("mp_a3_telemetry_tower", "icarus_mappin_a3_tower", 357.84, -1220.56, 86.20)
    p3_s1_obj = {
        "HandleId": p3_s1_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a3_s1_tower"),
            "districtID": "Districts.SantoDomingo",
            "entries": [p3_s1_desc, a3_tower_pin],
            "id": "01_a3_telemetry_tower",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p3_s2_oh = hc.next()
    p3_s2_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a3_s2_watch"),
        id="desc_a3_s2_watch",
        journalEntryOverrideDataList=[],
    )
    a3_watch_pin = make_quest_mappin_node("mp_a3_silent_watch", "icarus_mappin_a3_watch", -1878.60, 390.89, 116.50)
    p3_s2_obj = {
        "HandleId": p3_s2_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a3_s2_watch"),
            "districtID": "Districts.CityCenter",
            "entries": [p3_s2_desc, a3_watch_pin],
            "id": "02_a3_silent_watch",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p4_h = hc.next()
    p4_oh = hc.next()
    p4_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a4_s1_platform"),
        id="desc_a4_s1_platform",
        journalEntryOverrideDataList=[],
    )
    a4_platform_pin = make_quest_mappin_node("mp_a4_cloud_platform", "icarus_mappin_a4_platform", -1708.20, -1810.91, 199.10)
    p4_obj = {
        "HandleId": p4_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a4_s1_platform"),
            "districtID": "Districts.Pacifica",
            "entries": [p4_desc, a4_platform_pin],
            "id": "01_a4_cloud_platform",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p4_s2_oh = hc.next()
    p4_s2_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a4_s2_vera"),
        id="desc_a4_s2_vera",
        journalEntryOverrideDataList=[],
    )
    a4_vera_pin = make_quest_mappin_node("mp_a4_confront_vera", "icarus_mappin_a4_vera", -1716.80, -1810.91, 199.90)
    p4_s2_obj = {
        "HandleId": p4_s2_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a4_s2_vera"),
            "districtID": "Districts.Pacifica",
            "entries": [p4_s2_desc, a4_vera_pin],
            "id": "02_a4_confront_vera",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p5_h = hc.next()
    p5_oh = hc.next()
    p5_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a5_s1_rooftop"),
        id="desc_a5_s1_rooftop",
        journalEntryOverrideDataList=[],
    )
    a5_rooftop_pin = make_quest_mappin_node("mp_a5_above_the_lights", "icarus_mappin_a5_rooftop", -127.34, 1026.31, 254.10)
    p5_obj = {
        "HandleId": p5_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a5_s1_rooftop"),
            "districtID": "Districts.Westbrook",
            "entries": [p5_desc, a5_rooftop_pin],
            "id": "01_a5_above_the_lights",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    p5_s2_oh = hc.next()
    p5_s2_desc = make_node(
        "gameJournalQuestDescription",
        description=_loc_val("icarus_desc_a5_s2_epilogue"),
        id="desc_a5_s2_epilogue",
        journalEntryOverrideDataList=[],
    )
    p5_s2_obj = {
        "HandleId": p5_s2_oh,
        "Data": {
            "$type": "gameJournalQuestObjective",
            "counter": 0,
            "description": _loc_val("icarus_obj_a5_s2_epilogue"),
            "districtID": "Districts.Westbrook",
            "entries": [p5_s2_desc],
            "id": "02_a5_beyond_the_neon",
            "itemID": _tdb_uint0(),
            "journalEntryOverrideDataList": [],
            "locationPrefabRef": _noderef0(),
            "optional": 0,
        },
    }
    quest_node = {
        "HandleId": qh,
        "Data": {
            "$type": "gameJournalQuest",
            "districtID": "Districts.CityCenter",
            "id": "project_icarus_quest",
            "journalEntryOverrideDataList": [],
            "recommendedLevelID": _tdb_str("DeviceContentAssignment.q001"),
            "title": _loc_val("icarus_quest_title"),
            "type": "SideQuest",
            "entries": [
                {
                    "HandleId": ph,
                    "Data": {
                        "$type": "gameJournalQuestPhase",
                        "id": "phase_00",
                        "journalEntryOverrideDataList": [],
                        "locationPrefabRef": _noderef0(),
                        "entries": [obj_entry, done_desc],
                    },
                },
                {
                    "HandleId": p1_h,
                    "Data": {
                        "$type": "gameJournalQuestPhase",
                        "id": "phase_01",
                        "journalEntryOverrideDataList": [],
                        "locationPrefabRef": _noderef0(),
                        "entries": [p1_obj, p1_s3_brief_obj, p1_s3_obj, p1_s3_vault_obj],
                    },
                },
                {
                    "HandleId": p2_h,
                    "Data": {
                        "$type": "gameJournalQuestPhase",
                        "id": "phase_02",
                        "journalEntryOverrideDataList": [],
                        "locationPrefabRef": _noderef0(),
                        "entries": [p2_obj, p2_s2_obj, p2_s3_obj, p2_s4_obj],
                    },
                },
                {
                    "HandleId": p3_h,
                    "Data": {
                        "$type": "gameJournalQuestPhase",
                        "id": "phase_03",
                        "journalEntryOverrideDataList": [],
                        "locationPrefabRef": _noderef0(),
                        "entries": [p3_s1_obj, p3_s2_obj],
                    },
                },
                {
                    "HandleId": p4_h,
                    "Data": {
                        "$type": "gameJournalQuestPhase",
                        "id": "phase_04",
                        "journalEntryOverrideDataList": [],
                        "locationPrefabRef": _noderef0(),
                        "entries": [p4_obj, p4_s2_obj],
                    },
                },
                {
                    "HandleId": p5_h,
                    "Data": {
                        "$type": "gameJournalQuestPhase",
                        "id": "phase_05",
                        "journalEntryOverrideDataList": [],
                        "locationPrefabRef": _noderef0(),
                        "entries": [p5_obj, p5_s2_obj],
                    },
                },
            ],
        },
    }
    quests_folder = {
        "HandleId": quests_h,
        "Data": {
            "$type": "gameJournalPrimaryFolderEntry",
            "id": "quests",
            "journalEntryOverrideDataList": [],
            "entries": [
                {
                    "HandleId": side_quest_h,
                    "Data": {
                        "$type": "gameJournalFolderEntry",
                        "entries": [quest_node],
                        "id": "side_quest",
                        "journalEntryOverrideDataList": [],
                    },
                }
            ],
        },
    }

    contacts_h = hc.next()
    salgado_h = hc.next()
    conv_h = hc.next()
    msg_recap = make_node(
        "gameJournalPhoneMessage",
        attachment=None,
        delay=0,
        id="msg_p0_call_recap",
        imageId=_tdb_uint0(),
        isQuestImportant=1,
        journalEntryOverrideDataList=[],
        sender="NPC",
        text=_loc_val("icarus_sms_p0_call_recap"),
    )
    contact_salgado = {
        "HandleId": salgado_h,
        "Data": {
            "$type": "gameJournalContact",
            "avatarID": _tdb_str("PhoneAvatars.Avatar_Viktor"),
            "entries": [
                {
                    "HandleId": conv_h,
                    "Data": {
                        "$type": "gameJournalPhoneConversation",
                        "entries": [msg_recap],
                        "id": "conv_icarus_salgado",
                        "journalEntryOverrideDataList": [],
                        "title": _loc_val("icarus_conv_salgado_title"),
                    },
                }
            ],
            "id": "icarus_salgado",
            "isCallableDefault": 0,
            "journalEntryOverrideDataList": [],
            "name": _loc_val("icarus_npc_salgado_name"),
            "type": "Caller",
            "useFlatMessageLayout": 1,
        },
    }
    contacts_folder = {
        "HandleId": contacts_h,
        "Data": {
            "$type": "gameJournalPrimaryFolderEntry",
            "id": "contacts",
            "journalEntryOverrideDataList": [],
            "entries": [contact_salgado],
        },
    }

    onscreens_h = hc.next()
    group_h = hc.next()
    shard_beacon = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_p0_beacon_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_p0_beacon",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_p0_beacon_name"),
    )
    shard_treaty_2044 = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a2_2044_treaty_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a2_2044_treaty",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a2_2044_treaty_name"),
    )
    shard_ghost_world = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a2_ghost_world_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a2_ghost_world",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a2_ghost_world_name"),
    )
    shard_flight_telemetry = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a2_flight_telemetry_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a2_flight_telemetry",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a2_flight_telemetry_name"),
    )
    shard_log_2022 = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a3_log_2022_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a3_log_2022",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a3_log_2022_name"),
    )
    shard_vera_dossier = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a3_vera_dossier_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a3_vera_dossier",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a3_vera_dossier_name"),
    )
    shard_typhoon_spec = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a4_typhoon_spec_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a4_typhoon_spec",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a4_typhoon_spec_name"),
    )
    shard_blackwall_ai = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a4_blackwall_ai_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a4_blackwall_ai",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a4_blackwall_ai_name"),
    )
    shard_orbital_beacon = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a5_orbital_beacon_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a5_orbital_beacon",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a5_orbital_beacon_name"),
    )
    shard_beyond_neon = make_node(
        "gameJournalOnscreen",
        description=_loc_val("icarus_shard_a5_beyond_neon_text"),
        iconID=_tdb_uint0(),
        id="icarus_shard_a5_beyond_neon",
        journalEntryOverrideDataList=[],
        tag=_cname_str("quests"),
        title=_loc_val("icarus_shard_a5_beyond_neon_name"),
    )
    onscreens_folder = {
        "HandleId": onscreens_h,
        "Data": {
            "$type": "gameJournalPrimaryFolderEntry",
            "id": "onscreens",
            "journalEntryOverrideDataList": [],
            "entries": [
                {
                    "HandleId": group_h,
                    "Data": {
                        "$type": "gameJournalOnscreenGroup",
                        "id": "project_icarus_shards",
                        "journalEntryOverrideDataList": [],
                        "entries": [shard_beacon, shard_treaty_2044, shard_ghost_world, shard_flight_telemetry, shard_log_2022, shard_vera_dossier, shard_typhoon_spec, shard_blackwall_ai, shard_orbital_beacon, shard_beyond_neon],
                    },
                }
            ],
        },
    }

    return {
        "Header": {
            "WolvenKitVersion": "9.1.1",
            "WKitJsonVersion": "0.0.9",
            "GameVersion": 2310,
            "ExportedDateTime": "2026-11-28T13:00:00.0000000Z",
            "DataType": "CR2W",
            "ArchiveFileName": "project_icarus\\journal\\project_icarus.journal",
        },
        "Data": {
            "Version": 195,
            "BuildVersion": 0,
            "RootChunk": {
                "$type": "gameJournalResource",
                "cookingPlatform": "PLATFORM_PC",
                "entry": {
                    "HandleId": root_handle,
                    "Data": {
                        "$type": "gameJournalRootFolderEntry",
                        "descriptor": {
                            "DepotPath": {
                                "$type": "ResourcePath",
                                "$storage": "string",
                                "$value": "base\\journal\\descriptor.journaldesc",
                            },
                            "Flags": "Soft",
                        },
                        "entries": [contacts_folder, quests_folder, onscreens_folder],
                    },
                },
            },
        },
    }


def upsert_localization_file(path: Path, lang: str) -> int:
    idx = 0 if lang == "en-us" else 1
    doc = json.loads(path.read_text(encoding="utf-8"))
    entries: list[dict[str, Any]] = doc["Data"]["RootChunk"]["root"]["Data"]["entries"]
    by_key = {e["secondaryKey"]: e for e in entries if isinstance(e, dict) and "secondaryKey" in e}

    for key, pair in CAMPAIGN_LOC_STRINGS.items():
        val = pair[idx]
        if key in by_key:
            by_key[key]["femaleVariant"] = val
        else:
            new_e = {
                "$type": "localizationPersistenceOnScreenEntry",
                "femaleVariant": val,
                "maleVariant": "",
                "primaryKey": "0",
                "secondaryKey": key,
            }
            entries.append(new_e)
            by_key[key] = new_e

    txt = json.dumps(doc, indent=2, ensure_ascii=False)
    if re.search(r'(?:^|["\\/])ep1[\\/]', txt, re.I):
        raise RuntimeError(f"Forbidden ep1\\ reference found in {path.name}")
    path.write_text(txt, encoding="utf-8")
    return len(entries)


def main() -> None:
    journal_path = WK_ARCHIVE / "journal" / "project_icarus.journal.json"
    en_path = WK_ARCHIVE / "localization" / "en-us.json.json"
    es_path = WK_ARCHIVE / "localization" / "es-es.json.json"

    journal_path.parent.mkdir(parents=True, exist_ok=True)
    jdoc = build_journal_json()
    jtxt = json.dumps(jdoc, indent=2, ensure_ascii=False)
    if re.search(r'(?:^|["\\/])ep1[\\/]', jtxt, re.I):
        raise RuntimeError("Forbidden ep1\\ reference found in project_icarus.journal.json")
    journal_path.write_text(jtxt, encoding="utf-8")

    with tempfile.TemporaryDirectory(prefix="icarus_jnl_rt_") as tmp:
        rt_dir = Path(tmp)
        subprocess.run([str(WOLVENKIT_CLI), "convert", "deserialize", str(journal_path), "-o", str(rt_dir)], check=True)
        jbin = rt_dir / "project_icarus.journal"
        assert jbin.is_file() and jbin.stat().st_size > 100
        subprocess.run([str(WOLVENKIT_CLI), "convert", "serialize", str(jbin), "-o", str(rt_dir)], check=True)
        assert (rt_dir / "project_icarus.journal.json").is_file()
        print(f"[OK] Journal CR2W roundtrip -> {journal_path.name} ({jbin.stat().st_size} B)")

    en_cnt = upsert_localization_file(en_path, "en-us")
    es_cnt = upsert_localization_file(es_path, "es-es")
    print(f"[OK] EN Loc merged -> {en_path.name} ({en_cnt} total keys)")
    print(f"[OK] ES Loc merged -> {es_path.name} ({es_cnt} total keys)")


if __name__ == "__main__":
    main()

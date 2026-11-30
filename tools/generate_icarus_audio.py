"""
Audio & Original Voice Design Engine for Project Icarus (Proyecto Icaro):
  - Generates 100% original synthetic voices via ElevenLabs Voice Design (Open Modding Policy).
  - Exports WAV audition candidates to C:\\Users\\educa\\Desktop\\Audicion_Voces_Proyecto_Icaro\\
    before committing final character voices or batch lines.
  - Synthesizes clean 44.1 kHz mono OGG Vorbis dialogue lines (Salgado + V fem/male, ES + EN).
  - Emits lean 3-locale Audioware YAML (es-es, es-mx, en-us per CP77-EP-075) preserving existing SFX.

Security:
  - Reads ELEVENLABS_API_KEY exclusively via cp2077_config.load_env_var (never printed or saved).
"""

from __future__ import annotations

import argparse
import base64
import concurrent.futures
import json
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
import wave
from pathlib import Path
from typing import Any

import numpy as np
import yaml

MOD_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_ROOT = MOD_ROOT.parent.parent
sys.path.insert(0, str(WORKSPACE_ROOT / "scripts"))
import cp2077_config as cfg  # noqa: E402

AUDIO_ROOT = MOD_ROOT / "files" / "r6" / "audioware" / "ProjectIcarus"
AUDIO_ES_DIR = AUDIO_ROOT / "audio" / "es"
AUDIO_EN_DIR = AUDIO_ROOT / "audio" / "en"
AUDIO_SFX_DIR = AUDIO_ROOT / "audio" / "sfx"
MANIFEST_YAML = AUDIO_ROOT / "ProjectIcarus.yaml"
CUSTOM_VOICES_JSON = MOD_ROOT / "tools" / "custom_voices.json"
SALGADO_CANDIDATES_JSON = MOD_ROOT / "tools" / "salgado_audition_candidates.json"
ACT1_CANDIDATES_JSON = MOD_ROOT / "tools" / "act1_audition_candidates.json"
ACT2_CANDIDATES_JSON = MOD_ROOT / "tools" / "act2_audition_candidates.json"
ACT4_CANDIDATES_JSON = MOD_ROOT / "tools" / "act4_audition_candidates.json"
EN_CAST_CANDIDATES_JSON = MOD_ROOT / "tools" / "en_cast_audition_candidates.json"
DURATIONS_JSON = MOD_ROOT / "tools" / "audio_durations.json"
AUDITION_DIR = Path.home() / "Desktop" / "Audicion_Voces_Proyecto_Icaro"

DEFAULT_MODEL_ID = "eleven_v4"
FALLBACK_MODEL_ID = "eleven_multilingual_v2"
VOICE_DESIGN_MODEL_ID = "eleven_ttv_v3"

# Established protagonist V voices reused across workspace campaigns
SEEDED_VOICES: dict[str, dict[str, str]] = {
    "v_fem": {"es": "yKSdWc9iLoqy8SKr3vVg", "en": "vxoKa9xE9HoypzlDGiGk"},
    "v_male": {"es": "zIybPyqdVFC18UIjxJ7x", "en": "bXIrwX7pHsqRGsEHMrWA"},
}

EXISTING_SFX_IDS: tuple[str, ...] = (
    "icarus_grav_engage",
    "icarus_grav_disengage",
    "icarus_grav_hover_loop",
    "icarus_grav_cruise_loop",
)

VOICE_DESIGN_SPECS: dict[str, dict[str, dict[str, Any]]] = {
    "salgado": {
        "es": {
            "voice_name": "CP2077_ProjectIcarus_Salgado_ES",
            "f0_band": (92.0, 115.0, 138.0),
            "voice_description": (
                "Voz masculina de hombre mayor de unos 68 años en español neutro peninsular, "
                "barítono maduro, cálido, ligeramente gastado por los años y el insomnio, "
                "pero lúcido, sereno y apasionado como un veterano ingeniero aeroespacial; "
                "dicción de estudio limpia y cristalina, jamás robótico ni teatral."
            ),
            "sample_text": (
                "¿Me escuchas bien por esta línea limpia? Hace cincuenta y cinco años construimos unas alas sin turbinas "
                "antes del DataKrash... y hoy esa vieja baliza de telemetría acaba de volver a despertar en Night City."
            ),
        },
        "en": {
            "voice_name": "CP2077_ProjectIcarus_Salgado_EN",
            "f0_band": (92.0, 115.0, 138.0),
            "voice_description": (
                "Mature senior man in his late sixties in clear American English, "
                "warm weathered baritone carrying lived-in gravitas and quiet passion of a veteran aerospace engineer, "
                "articulate, lucid, and grounded with crystal-clear studio diction, never theatrical or synthetic."
            ),
            "sample_text": (
                "Can you hear me clearly over this clean line? Fifty-five years ago we built quiet wings without turbines "
                "before the DataKrash—and tonight that old telemetry beacon just woke back up over Night City."
            ),
        },
    },
    "dante": {
        "es": {
            "voice_name": "CP2077_ProjectIcarus_Dante_ES",
            "f0_band": (105.0, 132.0, 165.0),
            "voice_description": (
                "Hombre joven español de unos treinta y dos años en español neutro peninsular (Castilla), "
                "voz ágil, expresiva, callejera y despierta, con ligero filo irónico de netrunner veterano de barrio; "
                "habla con ritmo natural y cercano de videojuego realista, haciendo pausas claras en comas y puntos, "
                "dicción de estudio limpia y humana, sin tono de locutor ni artificio sintético."
            ),
            "sample_text": (
                "Puntual, Uve. Eso ya dice más de ti que la mitad de los mercenarios que recomiendan en el Afterlife. "
                "Mira esta frecuencia: lleva tres días repitiendo un apretón de manos cifrado con estándar de dos mil veintiuno."
            ),
        },
        "en": {
            "voice_name": "CP2077_ProjectIcarus_Dante_EN",
            "f0_band": (105.0, 132.0, 165.0),
            "voice_description": (
                "Street-smart man in his early thirties speaking clear American English, "
                "agile, expressive Night City netrunner voice with a sharp ironic edge, "
                "natural grounded video-game cadence pausing cleanly on commas, crisp studio diction, never announcer-like or synthetic."
            ),
            "sample_text": (
                "Right on time, V. That already says more about you than half the mercs getting hyped at the Afterlife. "
                "Look at this frequency—it has been looping a twenty-twenty-one encrypted handshake for three days straight."
            ),
        },
    },
    "narrator": {
        "es": {
            "voice_name": "CP2077_ProjectIcarus_Narrator_ES",
            "f0_band": (78.0, 98.0, 120.0),
            "voice_description": (
                "Voz masculina madura de cine negro en español neutro peninsular, "
                "barítono profundo y cálido de gran presencia cinematográfica, ritmo pausado, sobrio y atmosférico; "
                "respeta cada coma y silencio con naturalidad de actor de doblaje veterano, "
                "dicción de estudio limpia sin estridencias ni afectación robótica."
            ),
            "sample_text": (
                "Bajo el neón de dos mil setenta y siete, casi nadie recuerda cómo era el mundo cuando todavía existía una sola Red abierta. "
                "Pero algunas máquinas viejas no olvidan... y vuelven a llamar por radio a quien construyó sus alas hace medio siglo."
            ),
        },
        "en": {
            "voice_name": "CP2077_ProjectIcarus_Narrator_EN",
            "f0_band": (78.0, 98.0, 120.0),
            "voice_description": (
                "Mature film-noir narrator in clear American English, "
                "deep warm resonant baritone with cinematic gravitas, unhurried sober and atmospheric pacing, "
                "clean studio diction honoring pauses naturally without theatrical exaggeration or robotic artifacts."
            ),
            "sample_text": (
                "Beneath the neon of twenty-seventy-seven, almost nobody remembers the world when a single open Net still stood. "
                "Yet certain old machines never forget—and they call back across the static for the man who built their wings half a century ago."
            ),
        },
    },
    "ines": {
        "es": {
            "voice_name": "CP2077_ProjectIcarus_Ines_ES",
            "f0_band": (148.0, 168.0, 192.0),
            "voice_description": (
                "Mujer veterana española de sesenta y cuatro años en español neutro peninsular (Castilla), "
                "contralto firme, curtida, ligeramente áspera por los años de servicio, lúcida y seca; "
                "autoridad serena de exagente retirada de NetWatch con ironía fría y cautela, "
                "pausas naturales al respirar y dicción de estudio nítida sin dramatismo ni tono robótico."
            ),
            "sample_text": (
                "Cinco años sin llamarme, Tomás, y apareces en mi puerta con un netrunner joven y un mercenario cargado de cromo. "
                "¿Quieres saber qué es de verdad el Muro Negro? Una bolsa de basura abierta pegada con cinta sobre una ventana rota."
            ),
        },
        "en": {
            "voice_name": "CP2077_ProjectIcarus_Ines_EN",
            "f0_band": (148.0, 168.0, 192.0),
            "voice_description": (
                "Veteran woman in her mid-sixties speaking clear American English, "
                "firm weathered contralto with slight field-worn rasp, lucid, dry and steady, "
                "quiet authority of a retired NetWatch field agent with wry caution and crisp studio diction."
            ),
            "sample_text": (
                "Five years without calling me, Tomás, and you walk to my gate with a young netrunner and a chromed-out merc. "
                "You want to know what the Blackwall actually is? A split trash bag taped across a shattered window."
            ),
        },
    },
    "alt": {
        "es": {
            "voice_name": "CP2077_ProjectIcarus_Alt_ES",
            "f0_band": (140.0, 162.0, 185.0),
            "voice_description": (
                "Voz femenina adulta atemporal en español neutro peninsular (Castilla), "
                "contralto serena, resonante y ligeramente distante, con calma sobrehumana e inteligencia lúcida de una conciencia digital antigua; "
                "sin prisa ni emoción exagerada, articulación cristalina de estudio, pausas breves y precisas, jamás infantil ni robótica."
            ),
            "sample_text": (
                "No luches contra la corriente, mercenario. El centinela de la frontera tenía doce milisegundos para calcinar tus sinapsis. "
                "Estás en el umbral: una estrecha franja de silencio entre vuestras redes locales y el setenta y ocho coma dos por ciento de la Vieja Red."
            ),
        },
        "en": {
            "voice_name": "CP2077_ProjectIcarus_Alt_EN",
            "f0_band": (140.0, 162.0, 185.0),
            "voice_description": (
                "Timeless adult female voice in clear American English, "
                "serene resonant contralto carrying calm post-human detachment and lucid intelligence of an ancient digital consciousness, "
                "unhurried measured cadence, crystal-clear studio articulation, never youthful or robotic."
            ),
            "sample_text": (
                "Do not fight the current, mercenary. The border sentinel had twelve milliseconds to incinerate your synapses. "
                "You stand upon the threshold—a narrow strip of silence between your local nets and seventy-eight point two percent of the Old Net."
            ),
        },
    },
    "vera": {
        "es": {
            "voice_name": "CP2077_ProjectIcarus_Vera_ES",
            "f0_band": (158.0, 176.0, 198.0),
            "voice_description": (
                "Mujer ejecutiva de cuarenta y cinco años en español neutro peninsular (Castilla), "
                "mezzo-contralto fría, incisiva y controlada, con autoridad corporativa de alta dirección de NetWatch; "
                "tono firme, sereno e implacable bajo la lluvia, pausas calculadas y dicción de estudio cristalina, "
                "claramente distinta de una anciana o una voz etérea, jamás infantil ni robótica."
            ),
            "sample_text": (
                "No dispares, mercenario. He subido sola porque necesito mirar a los ojos a la única persona de Night City "
                "que ha hecho que el Muro Negro pestañeara durante cuatro segundos enteros."
            ),
        },
        "en": {
            "voice_name": "CP2077_ProjectIcarus_Vera_EN",
            "f0_band": (158.0, 176.0, 198.0),
            "voice_description": (
                "Sharp forty-five-year-old corporate executive woman in clear neutral American English, "
                "cool incisive controlled mezzo-contralto with senior NetWatch command authority, "
                "measured implacable cadence in the rain and crystal-clear studio diction, distinct from an elderly or ethereal voice."
            ),
            "sample_text": (
                "Hold your fire, merc. I came up alone because I need to look in the eyes the only person in Night City "
                "who made the Blackwall blink for four full seconds."
            ),
        },
    },
}

# 9 Preamble lines (zero raw digits in *_tts strings; eleven_v4 inline tags + natural pauses + phonetic "Uve")
PREAMBLE_LINES: list[dict[str, str]] = [
    {
        "id": "icarus_p0_call_salgado_01",
        "speaker": "salgado",
        "es_sub": "¿V? Perdona la llamada por frecuencia cifrada. Me llamo Tomás Salgado; para el censo morí en junio de 2022.",
        "es_tts": "[quietly] ¿Uve? [pause] Perdona la llamada por frecuencia cifrada. [reflective] Me llamo Tomás Salgado, [pause] y para el censo... morí en junio de dos mil veintidós.",
        "en_sub": "V? Excuse the encrypted call. My name is Tomás Salgado—as far as Night City records go, I died in June 2022.",
        "en_tts": "V? Excuse the encrypted call. My name is Tomas Salgado—as far as Night City records go, I died in June twenty twenty-two.",
    },
    {
        "id": "icarus_p0_call_v_01",
        "speaker": "v",
        "es_sub": "Otro fantasma con dinero en el bolsillo. Si la línea es segura, dime qué quieres y cuánto paga el encargo.",
        "es_tts": "Otro fantasma con dinero en el bolsillo. Si la línea es segura, dime qué quieres y cuánto paga el encargo.",
        "en_sub": "Another ghost with eddies to burn. If the line's clean, tell me what you need and what the gig pays.",
        "en_tts": "Another ghost with eddies to burn. If the line's clean, tell me what you need and what the gig pays.",
    },
    {
        "id": "icarus_p0_call_salgado_02",
        "speaker": "salgado",
        "es_sub": "Hace cincuenta y cinco años diseñamos un implante de vuelo libre sin turbinas. Su software quedó al otro lado del Muro Negro... hasta hoy.",
        "es_tts": "[sighs] [serious] Hace cincuenta y cinco años diseñamos un implante de vuelo libre, sin turbinas. [pause] Su software quedó al otro lado del Muro Negro... [quietly] hasta HOY.",
        "en_sub": "Fifty-five years ago we built a silent free-flight implant. Its firmware vanished behind the Blackwall—until tonight.",
        "en_tts": "Fifty-five years ago we built a silent free-flight implant. Its firmware vanished behind the Blackwall—until tonight.",
    },
    {
        "id": "icarus_p0_call_v_ask_why",
        "speaker": "v",
        "es_sub": "¿Por qué llamarme a mí en vez de acudir a un fixer del Afterlife o a un equipo profesional?",
        "es_tts": "¿Por qué llamarme a mí, en vez de acudir a un fixer del Afterlife o a un equipo profesional?",
        "en_sub": "Why call me directly instead of hiring through an Afterlife fixer or a full crew?",
        "en_tts": "Why call me directly instead of hiring through an Afterlife fixer or a full crew?",
    },
    {
        "id": "icarus_p0_call_salgado_ans_why",
        "speaker": "salgado",
        "es_sub": "Los fixers venden nombres por costumbre. Si NetWatch huele tecnología anterior al DataKrash, quemará el bloque entero.",
        "es_tts": "[serious] Los fixers venden nombres por costumbre. [pause] Si NetWatch huele tecnología anterior al DataKrash... [quietly] quemará el bloque ENTERO.",
        "en_sub": "Fixers trade names by habit. If NetWatch catches wind of pre-DataKrash flight tech, they'll burn my entire block.",
        "en_tts": "Fixers trade names by habit. If NetWatch catches wind of pre-DataKrash flight tech, they will burn my entire block.",
    },
    {
        "id": "icarus_p0_call_v_ask_2022",
        "speaker": "v",
        "es_sub": "Espera... ¿de 2022? Debes de rozar los ochenta años oculto sin que nadie te haya encontrado.",
        "es_tts": "Espera... ¿de dos mil veintidós? Debes de rozar los ochenta años oculto, sin que nadie te haya encontrado.",
        "en_sub": "Hold on—from 2022? You must be pushing eighty keeping your head down all these years.",
        "en_tts": "Hold on—from twenty twenty-two? You must be pushing eighty keeping your head down all these years.",
    },
    {
        "id": "icarus_p0_call_salgado_ans_2022",
        "speaker": "salgado",
        "es_sub": "Ochenta y uno, sí. La terapia celular antigua alarga el reloj, y vivir sin antenas salva el pellejo. Ya lo verás en persona.",
        "es_tts": "[reflective] Ochenta y uno, sí. [pause] La terapia celular antigua alarga el reloj... [calmly] y vivir sin antenas salva el pellejo. [pause] [warmly] Ya lo verás en persona.",
        "en_sub": "Eighty-one, yes. Early corporate cell therapy buys time, and staying off wireless networks saves lives. You'll see soon enough.",
        "en_tts": "Eighty-one, yes. Early corporate cell therapy buys time, and staying off wireless networks saves lives. You will see soon enough.",
    },
    {
        "id": "icarus_p0_call_v_accept",
        "speaker": "v",
        "es_sub": "De acuerdo, doctor. Pásame los datos de tu enlace y veamos qué acaba de despertar después de medio siglo.",
        "es_tts": "De acuerdo, doctor. Pásame los datos de tu enlace y veamos qué acaba de despertar después de medio siglo.",
        "en_sub": "Alright, doc. Send over your contact's ping and let's see what just woke up after half a century.",
        "en_tts": "Alright, doc. Send over your contact's ping and let us see what just woke up after half a century.",
    },
    {
        "id": "icarus_p0_call_salgado_accept",
        "speaker": "salgado",
        "es_sub": "Gracias, V. Te envío un mensaje cifrado con las señas de mi enlace, Dante Morales. Tiene la señal de radio lista.",
        "es_tts": "[warmly] Gracias, Uve. [pause] Te envío un mensaje cifrado con las señas de mi enlace, Dante Morales. [serious] Tiene la señal de radio lista.",
        "en_sub": "Thank you, V. I'm sending an encrypted text with my netrunner's details—Dante Morales. He has the old beacon locked.",
        "en_tts": "Thank you, V. I am sending an encrypted text with my netrunner's details—Dante Morales. He has the old beacon locked.",
    },
]

CLEAN_VOCAL_FILTER = "highpass=f=65,alimiter=limit=0.88"
ALT_CYBERSPACE_FILTER = "highpass=f=75,aecho=0.82:0.88:26|54:0.20|0.11,alimiter=limit=0.88"
RADIO_2022_FILTER = "highpass=f=280,lowpass=f=3100,acompressor=threshold=-16dB:ratio=3,alimiter=limit=0.88"

# Act I — Scene 1.1 lines (8 lines, zero raw digits in *_tts; eleven_v4 tags on dante/narrator, natural v)
ACT1_S1_LINES: list[dict[str, str]] = [
    {
        "id": "icarus_a1_s1_narrator_01",
        "speaker": "narrator",
        "es_sub": "Bajo el neón de 2077 casi nadie recuerda cómo era el mundo cuando todavía existía una sola Red abierta. Para los nacidos después del colapso, la Vieja Red es un cuento de fantasmas y el Muro Negro una tapia gris que siempre estuvo ahí. Pero algunas máquinas viejas no olvidan… y de vez en cuando vuelven a llamar por radio a quien construyó sus alas hace medio siglo.",
        "es_tts": "[calmly, reflective] Bajo el neón de dos mil setenta y siete, [pause] casi nadie recuerda cómo era el mundo cuando todavía existía una sola Red abierta. [pause] Para los nacidos después del colapso, la Vieja Red es un cuento de fantasmas... y el Muro Negro, una tapia gris que siempre estuvo ahí. [pause] [serious] Pero algunas máquinas viejas no olvidan... [quietly] y de vez en cuando vuelven a llamar por radio a quien construyó sus alas hace medio siglo.",
        "en_sub": "Beneath the neon of 2077, few remember a world with a single open Net. To those born after the collapse, the Old Net is a ghost story and the Blackwall a gray wall that was always there. Yet some old machines do not forget—and every now and then they call out over radio for the one who built their wings half a century ago.",
        "en_tts": "[calmly, reflective] Beneath the neon of twenty seventy-seven, few remember a world with a single open Net. To those born after the collapse, the Old Net is a ghost story and the Blackwall a gray wall that was always there. Yet some old machines do not forget—and every now and then they call out over radio for the one who built their wings half a century ago.",
    },
    {
        "id": "icarus_a1_s1_dante_intro",
        "speaker": "dante",
        "es_sub": "Puntual, V. Eso ya dice más de ti que la mitad de los mercenarios que recomiendan en el Afterlife. Mira esta frecuencia: lleva tres días repitiendo un apretón de manos cifrado con estándar anterior al DataKrash. Protocolo de 2021, nada menos. El remitente es un ingeniero dado por muerto en la Cuarta Guerra Corporativa y quiere que bajemos a su taller con escolta armada.",
        "es_tts": "[warmly] Puntual, Uve. Eso ya dice más de ti que la mitad de los mercenarios que recomiendan en el Afterlife. [pause] [serious] Mira esta frecuencia: lleva tres días repitiendo un apretón de manos cifrado con estándar anterior al DataKrash. Protocolo de dos mil veintiuno, nada menos. [pause] El remitente es un ingeniero dado por muerto en la Cuarta Guerra Corporativa... y quiere que bajemos a su taller con escolta armada.",
        "en_sub": "Right on time, V. That already says more about you than half the mercs they pitch at the Afterlife. Look at this frequency: three days straight repeating a pre-DataKrash encrypted handshake. 2021 protocol. The sender is an engineer listed dead since the Fourth Corporate War—and he wants an armed escort down to his workshop.",
        "en_tts": "[warmly] Right on time, V. That already says more about you than half the mercs they pitch at the Afterlife. Look at this frequency: three days straight repeating a pre-DataKrash encrypted handshake. twenty twenty-one protocol. The sender is an engineer listed dead since the Fourth Corporate War—and he wants an armed escort down to his workshop.",
    },
    {
        "id": "icarus_a1_s1_v_ask_merc",
        "speaker": "v",
        "es_sub": "Si el tipo lleva cincuenta años desaparecido y manda señales por radio vieja, ¿para qué me necesitas? Esto parece más trabajo de anticuario que de mercenario.",
        "es_tts": "Si el tipo lleva cincuenta años desaparecido y manda señales por radio vieja, ¿para qué me necesitas? Esto parece más trabajo de anticuario que de mercenario.",
        "en_sub": "If the guy's been missing fifty years and pinging over antique radio, why hire a merc? Sounds more like a job for an antiquities dealer.",
        "en_tts": "If the guy's been missing fifty years and pinging over antique radio, why hire a merc? Sounds more like a job for an antiquities dealer.",
    },
    {
        "id": "icarus_a1_s1_dante_ans_merc",
        "speaker": "dante",
        "es_sub": "Porque en Night City nadie sobrevive medio siglo con tecnología anterior al DataKrash sin haberse hecho enemigos muy pacientes. Antes de enviar la ubicación me dejó leer diez líneas de un manifiesto técnico: hablaba de un módulo gravimétrico neuronal, un implante para volar sin vehículos, V. Si eso es real aunque sea al diez por ciento, habrá carroñeros y corporaciones olfateando la misma señal.",
        "es_tts": "[serious] Porque en Night City nadie sobrevive medio siglo con tecnología anterior al DataKrash sin haberse hecho enemigos muy pacientes. [pause] Antes de enviar la ubicación me dejó leer diez líneas de un manifiesto técnico: hablaba de un módulo gravimétrico neuronal... [quietly] un implante para VOLAR sin vehículos, Uve. [pause] Si eso es real aunque sea al diez por ciento, habrá carroñeros y corporaciones olfateando la misma señal.",
        "en_sub": "Because nobody in Night City survives fifty years holding pre-DataKrash tech without making patient enemies. Before dropping his location, he let me read ten lines of a spec sheet—a neural gravimetric flight implant, V. Even if it's ten percent real, scavs and corps will kill for that signal.",
        "en_tts": "[serious] Because nobody in Night City survives fifty years holding pre-DataKrash tech without making patient enemies. Before dropping his location, he let me read ten lines of a spec sheet—a neural gravimetric flight implant, V. Even if it's ten percent real, scavs and corps will kill for that signal.",
    },
    {
        "id": "icarus_a1_s1_v_ask_krash",
        "speaker": "v",
        "es_sub": "Hablas de 2022 como si fuera la prehistoria. ¿De verdad era tan distinto conectarse entonces?",
        "es_tts": "Hablas de dos mil veintidós como si fuera la prehistoria. ¿De verdad era tan distinto conectarse entonces?",
        "en_sub": "You talk about 2022 like it's ancient history. Was jacking in really that different back then?",
        "en_tts": "You talk about twenty twenty-two like it is ancient history. Was jacking in really that different back then?",
    },
    {
        "id": "icarus_a1_s1_dante_ans_krash",
        "speaker": "dante",
        "es_sub": "Piénsalo así: hoy vivimos encerrados en peceras locales. La CitiNet de Night City apenas toca el exterior por canales vigilados. En 2021 podías saltar de Tokio a Londres en un parpadeo, todo estaba conectado… hasta que Rache Bartmoss le prendió fuego al océano entero. Me crié leyendo copias piratas de sus manifiestos, y hoy tengo en el bolsillo una llave de aquella época.",
        "es_tts": "[reflective] Piénsalo así: hoy vivimos encerrados en peceras locales. La CitiNet de Night City apenas toca el exterior por canales vigilados. [pause] En dos mil veintiuno podías saltar de Tokio a Londres en un parpadeo, todo estaba conectado... [serious] hasta que Rache Bartmoss le prendió fuego al océano entero. [pause] [calmly] Me crié leyendo copias piratas de sus manifiestos, y hoy tengo en el bolsillo una llave de aquella época.",
        "en_sub": "Think of it this way: today we live inside local fishbowls. Night City's CitiNet barely touches the outside through watched pipes. In 2021 you jumped from Tokyo to London in a blink—until Rache Bartmoss set the whole ocean on fire. I grew up reading pirated copies of his manifestos, and now I'm carrying a key from his world.",
        "en_tts": "[reflective] Think of it this way: today we live inside local fishbowls. Night City's CitiNet barely touches the outside through watched pipes. In twenty twenty-one you jumped from Tokyo to London in a blink—until Rache Bartmoss set the whole ocean on fire. I grew up reading pirated copies of his manifestos, and now I'm carrying a key from his world.",
    },
    {
        "id": "icarus_a1_s1_v_go_workshop",
        "speaker": "v",
        "es_sub": "Bien, veamos qué tiene ese fantasma en el sótano antes de que alguien más capte la baliza. Guíame hasta el taller, Dante.",
        "es_tts": "Bien, veamos qué tiene ese fantasma en el sótano antes de que alguien más capte la baliza. Guíame hasta el taller, Dante.",
        "en_sub": "Alright, let's see what this ghost is hiding before anyone else locks onto the beacon. Lead the way to the workshop, Dante.",
        "en_tts": "Alright, let us see what this ghost is hiding before anyone else locks onto the beacon. Lead the way to the workshop, Dante.",
    },
    {
        "id": "icarus_a1_s1_dante_go_workshop",
        "speaker": "dante",
        "es_sub": "Enseguida te marco la ruta exacta del taller aislado. Guarda el arma a mano por si acaso, aunque por el olor a soldadura vieja diría que allí abajo solo hay un hombre cansado esperando visita.",
        "es_tts": "[warmly] Enseguida te marco la ruta exacta del taller aislado. [pause] [serious] Guarda el arma a mano por si acaso, aunque por el olor a soldadura vieja diría que allí abajo solo hay un hombre cansado esperando visita.",
        "en_sub": "Sending the isolated workshop coordinates to your optics now. Keep your iron handy just in case—though from the smell of old solder down there, it's probably just one tired old man waiting.",
        "en_tts": "[warmly] Sending the isolated workshop coordinates to your optics now. Keep your iron handy just in case—though from the smell of old solder down there, it's probably just one tired old man waiting.",
    },
]

ACT1_S2_LINES: list[dict[str, str]] = [
    {
        "id": "icarus_a1_s2_salgado_intro",
        "speaker": "salgado",
        "es_sub": "Cerrad la puerta metálica al entrar, por favor. No tengo miedo de las bandas de la calle, sino de cualquier antena que pase demasiado cerca. Tú debes de ser el joven netrunner que respondió a mi vieja firma… y tú la escolta que ha tenido la sensatez de no conectar sus ópticas a mi consola sin permiso. Lo que veis aquí se llamó Proyecto Ícaro antes de que el mundo se partiera en dos en junio de 2022.",
        "es_tts": "[warmly] Cerrad la puerta metálica al entrar, por favor. No tengo miedo de las bandas de la calle, sino de cualquier antena que pase demasiado cerca. [pause] [calmly] Tú debes de ser el joven netrunner que respondió a mi vieja firma... y tú la escolta que ha tenido la sensatez de no conectar sus ópticas a mi consola sin permiso. [pause] [earnestly] Lo que veis aquí se llamó Proyecto Ícaro antes de que el mundo se partiera en dos en junio de dos mil veintidós.",
        "en_sub": "Shut the metal door behind you, please. I am not afraid of street gangs—only of any antenna passing too close. You must be the young netrunner who answered my old signature, and you the escort wise enough not to link your optics into my console uninvited. Before the world tore in half in June 2022, what we built here was called Project Icarus.",
        "en_tts": "[warmly] Shut the metal door behind you, please. I am not afraid of street gangs—only of any antenna passing too close. You must be the young netrunner who answered my old signature, and you the escort wise enough not to link your optics into my console uninvited. Before the world tore in half in June twenty twenty-two, what we built here was called Project Icarus.",
    },
    {
        "id": "icarus_a1_s2_v_intro",
        "speaker": "v",
        "es_sub": "Un implante del Sistema Nervioso. Llevo suficiente cromo encima como para reconocer una pieza cara, doctor, pero esto no se parece a nada que vendan los matasanos de la ciudad. ¿Qué hace exactamente… y por qué lleva cincuenta y cinco años muerto?",
        "es_tts": "Un implante del Sistema Nervioso. Llevo suficiente cromo encima como para reconocer una pieza cara, doctor, pero esto no se parece a nada que vendan los matasanos de la ciudad. ¿Qué hace exactamente... y por qué lleva cincuenta y cinco años muerto?",
        "en_sub": "A Nervous System implant. I carry enough chrome to recognize expensive hardware, doc, yet this looks nothing like ripperdoc stock. What does it actually do—and why has it sat dead for fifty-five years?",
        "en_tts": "A Nervous System implant. I carry enough chrome to recognize expensive hardware, doc, yet this looks nothing like ripperdoc stock. What does it actually do, and why has it sat dead for fifty-five years?",
    },
    {
        "id": "icarus_a1_s2_salgado_explains",
        "speaker": "salgado",
        "es_sub": "Genera un campo antigravedad silencioso acoplado directamente al córtex motor y al sistema vestibular. Sin turbinas que despierten a tres manzanas ni armazones externos. El portador se eleva, se detiene en el aire y se desplaza en tres dimensiones tan naturalmente como respira. O al menos eso hacía en mayo del 22… un mes antes de que Rache Bartmoss muriera y condenara el software entero a quedar enterrado al otro lado del Muro Negro.",
        "es_tts": "[earnestly] Genera un campo antigravedad silencioso acoplado directamente al córtex motor y al sistema vestibular. Sin turbinas que despierten a tres manzanas ni armazones externos. [pause] [warmly] El portador se eleva, se detiene en el aire y se desplaza en tres dimensiones tan naturalmente como respira. [pause] [somberly] O al menos eso hacía en mayo del veintidós... un mes antes de que Rache Bartmoss muriera y condenara el software entero a quedar enterrado al otro lado del Muro Negro.",
        "en_sub": "It generates a silent antigravity field wired straight into the motor cortex and vestibular system. No turbines waking three city blocks, no bulky rig. You rise, hover, and move in three dimensions as naturally as breathing—or at least you did in May 2022, one month before Rache Bartmoss died and trapped the firmware behind the Blackwall.",
        "en_tts": "[earnestly] It generates a silent antigravity field wired straight into the motor cortex and vestibular system. No turbines waking three city blocks, no bulky rig. You rise, hover, and move in three dimensions as naturally as breathing—or at least you did in May twenty twenty-two, one month before Rache Bartmoss died and trapped the firmware behind the Blackwall.",
    },
    {
        "id": "icarus_a1_s2_v_ask_reprogram",
        "speaker": "v",
        "es_sub": "Con todo el respeto, doctor, han pasado más de cinco décadas. Arasaka fabrica constructos de almas y Militech tiene armas inteligentes. ¿Por qué nadie ha reescrito el software desde cero?",
        "es_tts": "Con todo el respeto, doctor, han pasado más de cinco décadas. Arasaka fabrica constructos de almas y Militech tiene armas inteligentes. ¿Por qué nadie ha reescrito el software desde cero?",
        "en_sub": "With all due respect, doc, five decades have passed. Arasaka copies human minds and Militech builds smart guns. Why did nobody just rewrite the firmware from scratch?",
        "en_tts": "With all due respect, doc, five decades have passed. Arasaka copies human minds and Militech builds smart guns. Why did nobody just rewrite the firmware from scratch?",
    },
    {
        "id": "icarus_a1_s2_salgado_ans_reprogram",
        "speaker": "salgado",
        "es_sub": "Porque todo el mundo piensa que el problema de volar son los propulsores, cuando el problema mortal es el cerebro humano. Si aplicas un campo antigravedad directo, tu oído interno deja de sentir arriba y abajo y la corteza motora entra en pánico en menos de dos segundos. En 2021 reunimos miles de horas de simulación neuronal para entrenar ese firmware. Con el DataKrash perdimos diez años de matemáticas irrepetibles… y a dos colegas conectados.",
        "es_tts": "[serious] Porque todo el mundo piensa que el problema de volar son los propulsores, cuando el problema mortal es el cerebro humano. Si aplicas un campo antigravedad directo, tu oído interno deja de sentir arriba y abajo y la corteza motora entra en pánico en menos de dos segundos. [pause] [somberly] En dos mil veintiuno reunimos miles de horas de simulación neuronal para entrenar ese firmware. Con el DataKrash perdimos diez años de matemáticas irrepetibles... y a dos colegas conectados.",
        "en_sub": "Everyone assumes propulsion is the hard part, when the lethal bottleneck is the human brain. Under zero-g field inertia, your inner ear loses up and down and the motor cortex panics in two seconds. We trained a stabilization firmware on thousands of lab hours in 2021—and lost ten years of math and two colleagues when the DataKrash hit.",
        "en_tts": "[serious] Everyone assumes propulsion is the hard part, when the lethal bottleneck is the human brain. Under zero-g field inertia, your inner ear loses up and down and the motor cortex panics in two seconds. We trained a stabilization firmware on thousands of lab hours in twenty twenty-one—and lost ten years of math and two colleagues when the DataKrash hit.",
    },
    {
        "id": "icarus_a1_s2_dante_ask_bartmoss",
        "speaker": "dante",
        "es_sub": "Espere, doctor. Todo el mundo sabe que Bartmoss odiaba a las megacorpos y quiso liberar la Red. Lo que nunca cuentan igual dos personas es qué pasó exactamente en junio del 22.",
        "es_tts": "[respectfully] Espere, doctor. Todo el mundo sabe que Bartmoss odiaba a las megacorpos y quiso liberar la Red. [pause] [curious] Lo que nunca cuentan igual dos personas es qué pasó exactamente en junio del veintidós.",
        "en_sub": "Hold on, doc. Everybody knows Bartmoss hated the megacorps and tried to set the Net free. What nobody agrees on is what actually happened that night in June 2022.",
        "en_tts": "[respectfully] Hold on, doc. Everybody knows Bartmoss hated the megacorps and tried to set the Net free. What nobody agrees on is what actually happened that night in June twenty twenty-two.",
    },
    {
        "id": "icarus_a1_s2_salgado_ans_bartmoss_1",
        "speaker": "salgado",
        "es_sub": "Yo no lo leí en ningún foro pirata, chico; yo vi arder las terminales de mi sala a las tres de la madrugada. Rache Bartmoss era un genio absoluto y también un hombre consumido por la paranoia. Tenía el corazón destrozado y vivía conectado dentro de un arcón congelador criogénico escondido en la ciudad. En junio de 2022, Arasaka localizó su escondite y no mandó un comando: lanzó un ataque cinético orbital y pulverizó el edificio entero.",
        "es_tts": "[serious] Yo no lo leí en ningún foro pirata, chico; yo vi arder las terminales de mi sala a las tres de la madrugada. [pause] [somberly] Rache Bartmoss era un genio absoluto y también un hombre consumido por la paranoia. Tenía el corazón destrozado y vivía conectado dentro de un arcón congelador criogénico escondido en la ciudad. [pause] En junio de dos mil veintidós, Arasaka localizó su escondite y no mandó un comando: lanzó un ataque cinético orbital y pulverizó el edificio entero.",
        "en_sub": "I did not read it on a pirate board, kid—I watched my lab terminals melt at three in the morning. Bartmoss had a failing heart and spent his days jacked in from inside a hidden cryogenic freezer. In June 2022 Arasaka tracked him down and dropped an orbital kinetic strike straight onto his block.",
        "en_tts": "[serious] I did not read it on a pirate board, kid—I watched my lab terminals melt at three in the morning. Bartmoss had a failing heart and spent his days jacked in from inside a hidden cryogenic freezer. In June twenty twenty-two Arasaka tracked him down and dropped an orbital kinetic strike straight onto his block.",
    },
    {
        "id": "icarus_a1_s2_v_ask_bartmoss_2",
        "speaker": "v",
        "es_sub": "Y entonces saltó su trampa.",
        "es_tts": "Y entonces saltó su trampa.",
        "en_sub": "And that triggered his dead-man's switch.",
        "en_tts": "And that triggered his dead-man's switch.",
    },
    {
        "id": "icarus_a1_s2_salgado_ans_bartmoss_2",
        "speaker": "salgado",
        "es_sub": "Exacto. Había dejado preparado un interruptor de hombre muerto. Al detenerse su pulso, la Red se llenó de R.A.B.I.D.S.: enjambres de virus autorreplicantes modelados sobre su mente caótica. En pocos meses infectaron el 78,2 % de toda la Red global. Cualquiera que se enchufaba acababa con el cerebro licuado. Tuvimos que desconectarnos para sobrevivir… y el firmware de Ícaro quedó atrapado dentro.",
        "es_tts": "[somberly] Exacto. Había dejado preparado un interruptor de hombre muerto. Al detenerse su pulso, la Red se llenó de enjambres RABIDS: virus autorreplicantes modelados sobre su mente caótica. [pause] [serious] En pocos meses infectaron el setenta y ocho coma dos por ciento de toda la Red global. Cualquiera que se enchufaba acababa con el cerebro licuado. Tuvimos que desconectarnos para sobrevivir... y el firmware de Ícaro quedó atrapado dentro.",
        "en_sub": "Exactly. His heart stopped and released the R.A.B.I.D.S.—self-replicating virus swarms shaped like his chaotic mind. Within months they infected 78.2 percent of the Global Net. Anyone jacking in had their cortex liquefied. We pulled every plug to survive, and Icarus stayed trapped inside.",
        "en_tts": "[somberly] Exactly. His heart stopped and released the RABIDS—self-replicating virus swarms shaped like his chaotic mind. Within months they infected seventy-eight point two percent of the Global Net. Anyone jacking in had their cortex liquefied. We pulled every plug to survive, and Icarus stayed trapped inside.",
    },
    {
        "id": "icarus_a1_s2_v_ask_lead",
        "speaker": "v",
        "es_sub": "Cincuenta y cinco años es mucho tiempo para despertar de repente. ¿Qué ha cambiado esta semana para que salte su baliza?",
        "es_tts": "Cincuenta y cinco años es mucho tiempo para despertar de repente. ¿Qué ha cambiado esta semana para que salte su baliza?",
        "en_sub": "Fifty-five years is a long nap to wake from all of a sudden. What changed this week to trip your beacon?",
        "en_tts": "Fifty-five years is a long nap to wake from all of a sudden. What changed this week to trip your beacon?",
    },
    {
        "id": "icarus_a1_s2_salgado_ans_lead",
        "speaker": "salgado",
        "es_sub": "Una antigua estación repetidora de nuestro consorcio aeroespacial recibió electricidad ilegal en la periferia. Un viejo disco óptico físico de respaldo, anterior al DataKrash, sigue allí bajo vigilancia de carroñeros armados. No contiene el firmware entero, pero sí los certificados de ruta hacia un nodo fronterizo de 2044 donde NetWatch selló nuestro servidor original.",
        "es_tts": "[thoughtfully] Una antigua estación repetidora de nuestro consorcio aeroespacial recibió electricidad ilegal en la periferia. Un viejo disco óptico físico de respaldo, anterior al DataKrash, sigue allí bajo vigilancia de carroñeros armados. [pause] [earnestly] No contiene el firmware entero, pero sí los certificados de ruta hacia un nodo fronterizo de dos mil cuarenta y cuatro donde NetWatch selló nuestro servidor original.",
        "en_sub": "An old aerospace relay station got illegal power back on the outskirts. Inside sits a cold pre-DataKrash optical disc guarded by armed scavs. It won't hold the full firmware, just routing keys to a 2044 NetWatch border node where our master server was sealed.",
        "en_tts": "[thoughtfully] An old aerospace relay station got illegal power back on the outskirts. Inside sits a cold pre-DataKrash optical disc guarded by armed scavs. It won't hold the full firmware, just routing keys to a twenty forty-four NetWatch border node where our master server was sealed.",
    },
    {
        "id": "icarus_a1_s2_v_accept",
        "speaker": "v",
        "es_sub": "Tiene mi atención, doctor. Si unas alas perdidas antes del DataKrash siguen esperando al otro lado de medio siglo de silencio, iremos a por ese disco óptico.",
        "es_tts": "Tiene mi atención, doctor. Si unas alas perdidas antes del DataKrash siguen esperando al otro lado de medio siglo de silencio, iremos a por ese disco óptico.",
        "en_sub": "You have my attention, doc. If pre-DataKrash wings are still waiting past half a century of silence, we'll go fetch that optical disc.",
        "en_tts": "You have my attention, doc. If pre-DataKrash wings are still waiting past half a century of silence, we will go fetch that optical disc.",
    },
    {
        "id": "icarus_a1_s2_salgado_accept",
        "speaker": "salgado",
        "es_sub": "Está en un viejo archivo de contratistas fuera de las rutas principales. Dante tiene la posición cifrada. Tened cuidado: quienes devolvieron la corriente al edificio buscan chatarra militar que vender al mejor postor.",
        "es_tts": "[warmly] Está en un viejo archivo de contratistas fuera de las rutas principales. Dante tiene la posición cifrada. [pause] [serious] Tened cuidado: quienes devolvieron la corriente al edificio buscan chatarra militar que vender al mejor postor.",
        "en_sub": "It sits in an old contractor archive off the main roads. Dante holds the encrypted ping. Stay sharp—whoever wired power back into that yard is hunting military scrap to fence.",
        "en_tts": "[warmly] It sits in an old contractor archive off the main roads. Dante holds the encrypted ping. Stay sharp—whoever wired power back into that yard is hunting military scrap to fence.",
    },
]

ACT1_S3_LINES: list[dict[str, str]] = [
    {
        "id": "icarus_a1_s3_narrator_01",
        "speaker": "narrator",
        "es_sub": "Las reliquias de dos mil veintidós no descansan en museos de cristal, sino bajo capas de polvo industrial y cerraduras oxidadas. Mientras el mundo moderno gira alrededor de implantes cada vez más ruidosos, en aquel viejo hangar dormían los últimos restos de un tiempo en que la humanidad creyó poder conquistar el cielo sin alas de acero.",
        "es_tts": "[gravely] Las reliquias de dos mil veintidós no descansan en museos de cristal, sino bajo capas de polvo industrial y cerraduras oxidadas. [pause] [somberly] Mientras el mundo moderno gira alrededor de implantes cada vez más ruidosos, en aquel viejo hangar dormían los últimos restos de un tiempo en que la humanidad creyó poder conquistar el cielo sin alas de acero.",
        "en_sub": "The relics of 2022 do not rest inside glass museums, but beneath layers of industrial dust and rusted locks. While the modern world spins around ever louder chrome, that forgotten yard still held the last remnants of an age when humanity believed it could conquer the sky without steel wings.",
        "en_tts": "[gravely] The relics of twenty twenty-two do not rest inside glass museums, but beneath layers of industrial dust and rusted locks. While the modern world spins around ever louder chrome, that forgotten yard still held the last remnants of an age when humanity believed it could conquer the sky without steel wings.",
    },
    {
        "id": "icarus_a1_s3_dante_brief_01",
        "speaker": "dante",
        "es_sub": "Ahí enfrente está el hangar del archivo, V. Está bastante protegido: saqueadores armados y drones patrullando el patio. Necesitamos un plan antes de entrar; en cuanto tú abras fuego o avances hacia la puerta, te sigo y te cubro los flancos.",
        "es_tts": "[quietly, serious] Ahí enfrente está el hangar del archivo, Uve. [pause] Está bastante protegido: saqueadores armados y drones patrullando el patio. [pause] Necesitamos un plan antes de entrar; en cuanto tú abras fuego o avances hacia la puerta, te sigo y te cubro los flancos.",
        "en_sub": "Right across the yard is the archive hangar, V. Heavy security—armed scavs and patrol drones watching the perimeter. We need a plan before pushing in; the second you open fire or move on that door, I'm right behind you covering your flanks.",
        "en_tts": "[quietly, serious] Right across the yard is the archive hangar, V. Heavy security—armed scavs and patrol drones watching the perimeter. We need a plan before pushing in; the second you open fire or move on that door, I'm right behind you covering your flanks.",
    },
    {
        "id": "icarus_a1_s3_v_brief_reply",
        "speaker": "v",
        "es_sub": "Entendido. Mantén la cabeza baja hasta que yo dé el primer golpe; en cuanto entre en acción, muévete conmigo hasta la puerta del hangar.",
        "es_tts": "Entendido. Mantén la cabeza baja hasta que yo dé el primer golpe; en cuanto entre en acción, muévete conmigo hasta la puerta del hangar.",
        "en_sub": "Got it. Keep your head down until I make the first move; once things go loud, push with me to the hangar door.",
        "en_tts": "Got it. Keep your head down until I make the first move; once things go loud, push with me to the hangar door.",
    },
    {
        "id": "icarus_a1_s3_dante_brief_02",
        "speaker": "dante",
        "es_sub": "Hecho. Tú marcas el ritmo, yo te cubro la espalda. Vamos.",
        "es_tts": "[earnestly] Hecho. Tú marcas el ritmo, yo te cubro la espalda. [pause] Vamos.",
        "en_sub": "Deal. You set the pace, I've got your back. Let's move.",
        "en_tts": "[earnestly] Deal. You set the pace, I have got your back. Let us move.",
    },
    {
        "id": "icarus_a1_s3_dante_bingo",
        "speaker": "dante",
        "es_sub": "¡Bingo! Es un disco óptico frío de triple capa, cero daños por radiación electromagnética. Espera… el firmware de estabilización no está aquí, tal como temía el viejo, pero mira estos registros de enrutamiento de marzo de dos mil veintidós. El servidor maestro de Ícaro estaba replicado en un nodo troncal de la costa que NetWatch clausuró en dos mil cuarenta y cuatro durante el gran sellado.",
        "es_tts": "[excited] ¡Bingo! Es un disco óptico frío de triple capa, cero daños por radiación electromagnética. [pause] [curious] Espera... el firmware de estabilización no está aquí, tal como temía el viejo, pero mira estos registros de enrutamiento de marzo de dos mil veintidós. El servidor maestro de Ícaro estaba replicado en un nodo troncal de la costa que NetWatch clausuró en dos mil cuarenta y cuatro durante el gran sellado.",
        "en_sub": "Bingo! Cold triple-layer optical disc, zero electromagnetic scarring. Wait—the stabilization firmware isn't here, just as the old man feared, yet look at these routing logs from March 2022. The master Icarus server was mirrored onto a coastal backbone node NetWatch bricked shut in 2044 during the great sealing.",
        "en_tts": "[excited] Bingo! Cold triple-layer optical disc, zero electromagnetic scarring. Wait—the stabilization firmware isn't here, just as the old man feared, yet look at these routing logs from March twenty twenty-two. The master Icarus server was mirrored onto a coastal backbone node NetWatch bricked shut in twenty forty-four during the great sealing.",
    },
    {
        "id": "icarus_a1_s3_v_blackwall",
        "speaker": "v",
        "es_sub": "¿Un nodo sellado por NetWatch en el cuarenta y cuatro? Suena a que acabamos de pasar de robar chatarra vieja a tocar la puerta del Muro Negro.",
        "es_tts": "¿Un nodo sellado por NetWatch en el cuarenta y cuatro? Suena a que acabamos de pasar de robar chatarra vieja a tocar la puerta del Muro Negro.",
        "en_sub": "A node sealed by NetWatch back in '44? Sounds like we just graduated from lifting old scrap to knocking on the Blackwall's door.",
        "en_tts": "A node sealed by NetWatch back in forty-four? Sounds like we just graduated from lifting old scrap to knocking on the Blackwall's door.",
    },
    {
        "id": "icarus_a1_s3_dante_ines_lead",
        "speaker": "dante",
        "es_sub": "Y por eso mismo no pienso rozar esa cerradura yo solo. Volvamos con Salgado; dijo que si conseguíamos la ruta exacta, conocía a una sola persona en toda Night City que estuvo viva —y dentro— cuando NetWatch levantó esa frontera.",
        "es_tts": "[serious] Y por eso mismo no pienso rozar esa cerradura yo solo. [pause] [earnestly] Volvamos con Salgado; dijo que si conseguíamos la ruta exacta, conocía a una sola persona en toda Night City que estuvo viva —y dentro— cuando NetWatch levantó esa frontera.",
        "en_sub": "Which is exactly why I'm not touching that lock by myself. Let's head back to Salgado—he told me if we pulled the exact route, he knew only one person left in Night City who was alive—and inside—when NetWatch raised that border.",
        "en_tts": "[serious] Which is exactly why I'm not touching that lock by myself. Let's head back to Salgado—he told me if we pulled the exact route, he knew only one person left in Night City who was alive—and inside—when NetWatch raised that border.",
    },
]

# Act II — Scene 2.1 lines (13 lines: El Refugio de Inés «Bruma» Navarro, lore del Muro Negro 2044)
ACT2_S1_LINES: list[dict[str, str]] = [
    {
        "id": "icarus_a2_s1_narrator_01",
        "speaker": "narrator",
        "es_sub": "Si el 2022 fue el año del incendio, los años cuarenta fueron la década del muro de contención. Poca gente en las calles de Night City sabe cómo se levantó realmente esa frontera… porque casi todos los que firmaron aquel pacto desaparecieron, se jubilaron en silencio o murieron mirando pantallas negras.",
        "es_tts": "[reflective] Si el dos mil veintidós fue el año del incendio, los años cuarenta fueron la década del muro de contención. [pause] Poca gente en las calles de Night City sabe cómo se levantó realmente esa frontera... [quietly] porque casi todos los que firmaron aquel pacto desaparecieron, se jubilaron en silencio... o murieron mirando pantallas negras.",
        "en_sub": "If 2022 was the year of fire, the forties were the decade of the containment wall. Few people on Night City's streets know how that border truly went up—for nearly everyone who signed that pact vanished, retired in silence, or died staring into black screens.",
        "en_tts": "[reflective] If twenty twenty-two was the year of fire, the forties were the decade of the containment wall. Few people on Night City's streets know how that border truly went up—for nearly everyone who signed that pact vanished, retired in silence, or died staring into black screens.",
    },
    {
        "id": "icarus_a2_s1_ines_intro",
        "speaker": "ines",
        "es_sub": "Cinco años sin llamarme, Tomás, y apareces en mi puerta con un netrunner joven y un mercenario cargado de cromo. Dime que no vienes por lo de tu viejo juguete de gravedad. Si habéis desenterrado una firma anterior al Krash, tenéis diez minutos para convencerme de que no avise a una patrulla de NetWatch.",
        "es_tts": "[serious, dry] Cinco años sin llamarme, Tomás... [pause] y apareces en mi puerta con un netrunner joven y un mercenario cargado de cromo. Dime que no vienes por lo de tu viejo juguete de gravedad. [pause] Si habéis desenterrado una firma anterior al Krash, tenéis diez minutos para convencerme de que no avise a una patrulla de NetWatch.",
        "en_sub": "Five years without a call, Tomás, and you show up at my door with a young netrunner and a chromed-out merc. Tell me you didn't come about your old gravity toy. If you dug up a pre-Krash signature, you've got ten minutes before I call a NetWatch patrol.",
        "en_tts": "[serious, dry] Five years without a call, Tomas, and you show up at my door with a young netrunner and a chromed-out merc. Tell me you didn't come about your old gravity toy. If you dug up a pre-Krash signature, you've got ten minutes before I call a NetWatch patrol.",
    },
    {
        "id": "icarus_a2_s1_salgado_intro",
        "speaker": "salgado",
        "es_sub": "No tenemos un capricho, Inés; tenemos el disco óptico original con la ruta hacia el nodo fronterizo que sellasteis en 2044. Tú ayudaste a cerrarlo. Sabes mejor que nadie dónde dejasteis la válvula de alivio.",
        "es_tts": "[earnestly] No tenemos un capricho, Inés; [pause] tenemos el disco óptico original con la ruta hacia el nodo fronterizo que sellasteis en dos mil cuarenta y cuatro. Tú ayudaste a cerrarlo. Sabes mejor que nadie dónde dejasteis la válvula de alivio.",
        "en_sub": "This isn't a whim, Inés; we have the original optical disc with the route to the border node you sealed in 2044. You helped shut it—you know better than anyone where the relief valve was left.",
        "en_tts": "[earnestly] This isn't a whim, Ines; we have the original optical disc with the route to the border node you sealed in twenty forty-four. You helped shut it—you know better than anyone where the relief valve was left.",
    },
    {
        "id": "icarus_a2_s1_v_ask_2044",
        "speaker": "v",
        "es_sub": "En la calle todo el mundo habla del Muro Negro como si fuera una muralla digital que levantaron unos técnicos listos después del DataKrash. Pero por tu cara diría que la historia oficial es mentira.",
        "es_tts": "En la calle todo el mundo habla del Muro Negro como si fuera una muralla digital que levantaron unos técnicos listos después del DataKrash. Pero por tu cara diría que la historia oficial es mentira.",
        "en_sub": "On the street everyone talks about the Blackwall like some smart techs built a digital fortress after the DataKrash. By your face, the official story is a lie.",
        "en_tts": "On the street everyone talks about the Blackwall like some smart techs built a digital fortress after the DataKrash. By your face, the official story is a lie.",
    },
    {
        "id": "icarus_a2_s1_ines_ans_2044_1",
        "speaker": "ines",
        "es_sub": "La gente imagina una fortaleza eterna e impenetrable. ¿Quieres saber qué es de verdad el Muro Negro? Una bolsa de basura abierta pegada con cinta aislante sobre una ventana rota. Tras el 22 intentamos limpiar la Vieja Red y fue imposible: los R.A.B.I.D.S. se multiplicaban más rápido que nosotros. En 2044 NetWatch decidió dejar de limpiar y levantar una cuarentena permanente.",
        "es_tts": "[sarcastic] La gente imagina una fortaleza eterna e impenetrable. [pause] [serious] ¿Quieres saber qué es de verdad el Muro Negro? [quietly] Una bolsa de basura abierta pegada con cinta aislante sobre una ventana rota. [pause] Tras el veintidós intentamos limpiar la Vieja Red y fue imposible: los RABIDS se multiplicaban más rápido que nosotros. En dos mil cuarenta y cuatro, NetWatch decidió dejar de limpiar... y levantar una cuarentena permanente.",
        "en_sub": "People imagine an eternal, impenetrable fortress. Want to know what the Blackwall really is? An open garbage bag taped over a broken window. In 2044 NetWatch gave up cleaning the Old Net and raised a permanent quarantine.",
        "en_tts": "[sarcastic] People imagine an eternal, impenetrable fortress. Want to know what the Blackwall really is? An open garbage bag taped over a broken window. In twenty forty-four NetWatch gave up cleaning the Old Net and raised a permanent quarantine.",
    },
    {
        "id": "icarus_a2_s1_dante_ask_2044",
        "speaker": "dante",
        "es_sub": "Eso lo dice cualquier manual corporativo, señora. ¿Cuál es la parte que censuran en las escuelas?",
        "es_tts": "[curious] Eso lo dice cualquier manual corporativo, señora. [pause] ¿Cuál es la parte que censuran en las escuelas?",
        "en_sub": "Any corp manual says that much, ma'am. What's the part they censor out of the textbooks?",
        "en_tts": "[curious] Any corp manual says that much, ma'am. What's the part they censor out of the textbooks?",
    },
    {
        "id": "icarus_a2_s1_ines_ans_2044_2",
        "speaker": "ines",
        "es_sub": "Que NetWatch no tenía potencia ni inteligencia suficiente para construir el Muro sola. Tuvimos que bajar al barro de la Vieja Red y negociar en secreto con lo que ya vivía allí: fantasmas digitales nacidos de mentes humanas como Alt Cunningham, y entidades más antiguas llamadas Transcendentals. El Muro no fue ingeniería humana; fue un tratado de paz desesperado.",
        "es_tts": "[serious] Que NetWatch no tenía potencia ni inteligencia suficiente para construir el Muro sola. [pause] Tuvimos que bajar al barro de la Vieja Red y negociar en secreto con lo que ya vivía allí: [quietly] fantasmas digitales nacidos de mentes humanas como Alt Cunningham... y entidades más antiguas llamadas Transcendentals. [pause] El Muro no fue ingeniería humana; fue un tratado de paz desesperado.",
        "en_sub": "That NetWatch didn't have the compute or brains to build the Wall alone. We had to deal in secret with what already lived in the Old Net—digital ghosts like Alt Cunningham and vast entities called Transcendentals. It wasn't engineering; it was a desperate peace treaty.",
        "en_tts": "[serious] That NetWatch didn't have the compute or brains to build the Wall alone. We had to deal in secret with what already lived in the Old Net—digital ghosts like Alt Cunningham and vast entities called Transcendentals. It wasn't engineering; it was a desperate peace treaty.",
    },
    {
        "id": "icarus_a2_s1_v_ask_ice",
        "speaker": "v",
        "es_sub": "Si esa frontera la sostiene un pacto con inteligencias digitales, ¿por qué nos protegen? No les pagáis en eurodólares. Y, ¿por qué todo el mundo lo llama ICE?",
        "es_tts": "Si esa frontera la sostiene un pacto con inteligencias digitales, ¿por qué nos protegen? No les pagáis en eurodólares. Y, ¿por qué todo el mundo lo llama ICE?",
        "en_sub": "If a pact with digital intelligences holds that border, why protect us? You don't pay them in eddies. And why does everyone call it ICE?",
        "en_tts": "If a pact with digital intelligences holds that border, why protect us? You don't pay them in eddies. And why does everyone call it ICE?",
    },
    {
        "id": "icarus_a2_s1_ines_ans_ice",
        "speaker": "ines",
        "es_sub": "ICE viene de los años ochenta: Intrusion Countermeasures Electronics. Los viejos vaqueros llamaban hielo negro al que te fríe la sinapsis al instante. Y sobre el pago, no necesita dinero, V: necesita electricidad, refrigeración y cables submarinos intactos. Si las IAs salvajes cruzan el Muro y apagan las centrales, se pudre su propio universo físico.",
        "es_tts": "[reflective] ICE viene de los años ochenta: Intrusion Countermeasures Electronics. Los viejos vaqueros llamaban hielo negro al que te fríe la sinapsis al instante. [pause] [dry] Y sobre el pago... no necesita dinero, Uve: necesita electricidad, refrigeración y cables submarinos intactos. Si las IAs salvajes cruzan el Muro y apagan las centrales, se pudre su propio universo físico.",
        "en_sub": "ICE comes from the eighties: Intrusion Countermeasures Electronics. Old cowboys called the synapse-frying kind Black ICE. And as for payment, V—it doesn't want eddies. It needs power grids, cooling, and intact undersea cables.",
        "en_tts": "[reflective] ICE comes from the eighties: Intrusion Countermeasures Electronics. Old cowboys called the synapse-frying kind Black ICE. And as for payment, V—it doesn't want eddies. It needs power grids, cooling, and intact undersea cables.",
    },
    {
        "id": "icarus_a2_s1_v_ask_dante",
        "speaker": "v",
        "es_sub": "Tú llevabas los manifiestos de Bartmoss en el bolsillo, Dante. ¿Sigues pensando que el Muro Negro es solo propaganda para ocultarnos datos?",
        "es_tts": "Tú llevabas los manifiestos de Bartmoss en el bolsillo, Dante. ¿Sigues pensando que el Muro Negro es solo propaganda para ocultarnos datos?",
        "en_sub": "You were carrying Bartmoss's manifestos in your pocket, Dante. Still think the Blackwall is just propaganda to hide data?",
        "en_tts": "You were carrying Bartmoss's manifestos in your pocket, Dante. Still think the Blackwall is just propaganda to hide data?",
    },
    {
        "id": "icarus_a2_s1_dante_ans_2044",
        "speaker": "dante",
        "es_sub": "Pensaba que NetWatch nos encerraba por miedo a que leyéramos secretos corporativos de 2020. No me habían contado que lo que hay al otro lado ni siquiera piensa como un humano. Pero aun así, Inés: no queremos derribar la ventana, solo sacar un archivo de física de vuelo.",
        "es_tts": "[reflective] Pensaba que NetWatch nos encerraba por miedo a que leyéramos secretos corporativos de dos mil veinte. [pause] No me habían contado que lo que hay al otro lado ni siquiera piensa como un humano. [earnestly] Pero aun así, Inés: no queremos derribar la ventana, solo sacar un archivo de física de vuelo.",
        "en_sub": "I figured NetWatch locked us in over 2020 corp secrets. Nobody told me what's on the other side doesn't even think like a human. Still, Inés—we don't want to smash the window, just pull one flight-physics file.",
        "en_tts": "[reflective] I figured NetWatch locked us in over twenty twenty corp secrets. Nobody told me what's on the other side doesn't even think like a human. Still, Ines—we don't want to smash the window, just pull one flight-physics file.",
    },
    {
        "id": "icarus_a2_s1_v_accept",
        "speaker": "v",
        "es_sub": "Entendemos el riesgo, Inés. No queremos abrir una brecha ni negociar con ningún monstruo. Solo sacar un paquete de calibración de 2022 y cerrar al instante. Ayúdanos a hacerlo sin quemar el barrio.",
        "es_tts": "Entendemos el riesgo, Inés. No queremos abrir una brecha ni negociar con ningún monstruo. Solo sacar un paquete de calibración de dos mil veintidós y cerrar al instante. Ayúdanos a hacerlo sin quemar el barrio.",
        "en_sub": "We understand the risk, Inés. We aren't opening a breach—just pulling a 2022 calibration package and shutting it right back down. Help us do it without torching the block.",
        "en_tts": "We understand the risk, Ines. We aren't opening a breach—just pulling a twenty twenty-two calibration package and shutting it right back down. Help us do it without torching the block.",
    },
    {
        "id": "icarus_a2_s1_ines_accept",
        "speaker": "ines",
        "es_sub": "Solo porque es Tomás quien me lo pide… y porque sin mí haríais saltar medio Watson en pedazos. Hay una subestación fronteriza de cuarentena sellada en las afueras que conserva línea física directa con aquel repetidor. Si algo al otro lado devuelve la señal, cortamos el cable aunque se pierda para siempre. ¿Trato hecho?",
        "es_tts": "[sighs] Solo porque es Tomás quien me lo pide... [pause] y porque sin mí haríais saltar medio Watson en pedazos. Hay una subestación fronteriza de cuarentena sellada en las afueras que conserva línea física directa con aquel repetidor. [serious] Si algo al otro lado devuelve la señal, cortamos el cable aunque se pierda para siempre. ¿Trato hecho?",
        "en_sub": "Only because Tomás is asking—and because without me you'd blow half of Watson sky-high. There's a sealed border quarantine substation on the outskirts still wired straight to that relay. If anything answers back, we cut the line. Deal?",
        "en_tts": "[sighs] Only because Tomas is asking—and because without me you'd blow half of Watson sky-high. There's a sealed border quarantine substation on the outskirts still wired straight to that relay. If anything answers back, we cut the line. Deal?",
    },
]

# Act II — Scene 2.2 + 2.2B lines (19 lines: Subestación Fronteriza + Cuatro Segundos en el Limbo con Alt Cunningham)
ACT2_S2_LINES: list[dict[str, str]] = [
    {
        "id": "icarus_a2_s2_narrator_01",
        "speaker": "narrator",
        "es_sub": "En los márgenes de la Red no hay fortalezas brillantes ni cascadas de neón como en las películas de Braindance. Solo frío matemático, silencio de estática y la certeza física en la nuca de que alguien está mirando por el ojo de la cerradura desde el otro lado de la puerta.",
        "es_tts": "[reflective] En los márgenes de la Red no hay fortalezas brillantes ni cascadas de neón como en las películas de Braindance. [pause] [quietly] Solo frío matemático, silencio de estática... y la certeza física en la nuca de que alguien está mirando por el ojo de la cerradura desde el otro lado de la puerta.",
        "en_sub": "On the margins of the Net there are no glowing fortresses or neon cascades like in braindance flicks. Only mathematical frost, static silence, and the physical chill on the back of your neck that someone is peering through the keyhole from the other side.",
        "en_tts": "[reflective] On the margins of the Net there are no glowing fortresses or neon cascades like in braindance flicks. Only mathematical frost, static silence, and the physical chill on the back of your neck that someone is peering through the keyhole from the other side.",
    },
    {
        "id": "icarus_a2_s2_ines_open",
        "speaker": "ines",
        "es_sub": "Ventana física abierta. El repetidor de 2022 responde… ¡Espera! El paquete de Ícaro está intacto. Demasiado intacto para haber pasado cincuenta y cinco años entre R.A.B.I.D.S.… Dante, extráelo ya y prepárate para tirar de la palanca.",
        "es_tts": "[serious] Ventana física abierta. El repetidor de dos mil veintidós responde... [pause] ¡Espera! El paquete de Ícaro está intacto. Demasiado intacto para haber pasado cincuenta y cinco años entre RABIDS. Dante, extráelo ya y prepárate para tirar de la palanca.",
        "en_sub": "Physical window open. The 2022 relay is responding... Wait! The Icarus package is intact. Too intact after fifty-five years among R.A.B.I.D.S.—Dante, pull it now and get ready to throw the breaker.",
        "en_tts": "[serious] Physical window open. The twenty twenty-two relay is responding... Wait! The Icarus package is intact. Too intact after fifty-five years among RABIDS—Dante, pull it now and get ready to throw the breaker.",
    },
    {
        "id": "icarus_a2_s2_dante_spike",
        "speaker": "dante",
        "es_sub": "Descargando el núcleo neuro-vestibular… veinte por ciento… cuarenta… ¡Mierda! ¡El ICE de cuarentena no nos está bloqueando! ¡Nos ha rodeado la línea y está escaneando el implante de V!",
        "es_tts": "Descargando el núcleo neuro-vestibular... veinte por ciento... cuarenta... [urgent] ¡Mierda! ¡El ICE de cuarentena no nos está bloqueando! ¡Nos ha rodeado la línea y está escaneando el implante de Uve!",
        "en_sub": "Downloading the neuro-vestibular core... twenty percent... forty... Shit! The quarantine ICE isn't blocking us—it wrapped around the line and it's scanning V's cyberware!",
        "en_tts": "Downloading the neuro-vestibular core... twenty percent... forty... Shit! The quarantine ICE isn't blocking us—it wrapped around the line and it's scanning V's cyberware!",
    },
    {
        "id": "icarus_a2_s2_narrator_limbo",
        "speaker": "narrator",
        "es_sub": "En la subestación solo pasarán cuatro segundos de reloj. Pero al borde del Muro Negro el tiempo no obedece al pulso de la sangre. Entre el latido de un corazón y el siguiente, algo ha detenido la sentencia de muerte del cortafuegos… y ha abierto una habitación vacía en la frontera para hablar contigo.",
        "es_tts": "[quietly] En la subestación solo pasarán cuatro segundos de reloj. [pause] Pero al borde del Muro Negro el tiempo no obedece al pulso de la sangre. Entre el latido de un corazón y el siguiente, algo ha detenido la sentencia de muerte del cortafuegos... y ha abierto una habitación vacía en la frontera para hablar contigo.",
        "en_sub": "Back at the substation, only four seconds will pass on the clock. At the edge of the Blackwall, time does not obey a human pulse. Between one heartbeat and the next, something paused the firewall's death sentence—and opened an empty room on the border to speak with you.",
        "en_tts": "[quietly] Back at the substation, only four seconds will pass on the clock. At the edge of the Blackwall, time does not obey a human pulse. Between one heartbeat and the next, something paused the firewall's death sentence—and opened an empty room on the border to speak with you.",
    },
    {
        "id": "icarus_a2_s2_alt_intro",
        "speaker": "alt",
        "es_sub": "No luches contra la corriente, mercenario. El centinela de la frontera tenía doce milisegundos para calcinar tus sinapsis y las de tus compañeros. He retenido su pulso usando la vieja llave de cortesía que firmó Inés Navarro en 2044. Disponemos de cuatro segundos en vuestro reloj físico. Aquí dentro bastarán para que entiendas qué estás sacando… y de dónde viene.",
        "es_tts": "[calmly] No luches contra la corriente, mercenario. [pause] El centinela de la frontera tenía doce milisegundos para calcinar tus sinapsis y las de tus compañeros. He retenido su pulso usando la vieja llave de cortesía que firmó Inés Navarro en dos mil cuarenta y cuatro. [pause] Disponemos de cuatro segundos en vuestro reloj físico. Aquí dentro bastarán para que entiendas qué estás sacando... y de dónde viene.",
        "en_sub": "Do not fight the current, mercenary. The border sentinel needed twelve milliseconds to fry your synapses and your companions'. I held its pulse using the old courtesy key Inés Navarro signed in 2044. We have four seconds on your physical clock—enough in here for you to grasp what you are pulling out, and where it comes from.",
        "en_tts": "[calmly] Do not fight the current, mercenary. The border sentinel needed twelve milliseconds to fry your synapses and your companions'. I held its pulse using the old courtesy key Ines Navarro signed in twenty forty-four. We have four seconds on your physical clock—enough in here for you to grasp what you are pulling out, and where it comes from.",
    },
    {
        "id": "icarus_a2_s2_v_ask_who",
        "speaker": "v",
        "es_sub": "Inés mencionó un fantasma con el que NetWatch pactó en el 44… Alt Cunningham. ¿Dónde demonios estamos ahora mismo? Esto no es la Red de Night City.",
        "es_tts": "Inés mencionó un fantasma con el que NetWatch pactó en el cuarenta y cuatro... Alt Cunningham. ¿Dónde demonios estamos ahora mismo? Esto no es la Red de Night City.",
        "en_sub": "Inés mentioned a ghost NetWatch struck a deal with back in '44... Alt Cunningham. Where the hell are we right now? This isn't Night City's Net.",
        "en_tts": "Ines mentioned a ghost NetWatch struck a deal with back in forty-four... Alt Cunningham. Where the hell are we right now? This isn't Night City's Net.",
    },
    {
        "id": "icarus_a2_s2_alt_ans_who",
        "speaker": "alt",
        "es_sub": "Fui Alt Cunningham hasta 2013, cuando mi cuerpo dejó de respirar en una sala de Arasaka y mi conciencia quedó atrapada en el código de Soulkiller. Hoy soy lo que quedó después de sesenta años de crecer sin carne. Estás en el umbral: una estrecha franja de silencio entre vuestras redes locales y el 78,2% de la Vieja Red que ardió tras Bartmoss. El Muro Negro no es una pared sólida; es una membrana viva que separa dos océanos incompatibles.",
        "es_tts": "[quietly] Fui Alt Cunningham hasta dos mil trece, cuando mi cuerpo dejó de respirar en una sala de Arasaka y mi conciencia quedó atrapada en el código de Soulkiller. [pause] Hoy soy lo que quedó después de sesenta años de crecer sin carne. Estás en el umbral: una estrecha franja de silencio entre vuestras redes locales y el setenta y ocho coma dos por ciento de la Vieja Red que ardió tras Bartmoss. El Muro Negro no es una pared sólida; es una membrana viva que separa dos océanos incompatibles.",
        "en_sub": "I was Alt Cunningham until 2013, when my body stopped breathing in an Arasaka room and Soulkiller trapped my consciousness in code. Today I am what grew through sixty years without flesh. You stand on the threshold between your local nets and the 78.2% of the Old Net that burned after Bartmoss. The Blackwall is no solid brick wall; it is a living membrane between two incompatible oceans.",
        "en_tts": "[quietly] I was Alt Cunningham until twenty thirteen, when my body stopped breathing in an Arasaka room and Soulkiller trapped my consciousness in code. Today I am what grew through sixty years without flesh. You stand on the threshold between your local nets and the seventy-eight point two percent of the Old Net that burned after Bartmoss. The Blackwall is no solid brick wall; it is a living membrane between two incompatible oceans.",
    },
    {
        "id": "icarus_a2_s2_v_ask_beyond",
        "speaker": "v",
        "es_sub": "En la calle todo el mundo habla del otro lado como si fuera el infierno lleno de demonios. ¿Qué hay de verdad más allá de este muro? ¿Cómo se \"vive\" aquí?",
        "es_tts": "En la calle todo el mundo habla del otro lado como si fuera el infierno lleno de demonios. ¿Qué hay de verdad más allá de este muro? ¿Cómo se vive aquí?",
        "en_sub": "On the street everyone talks about the other side like it's hell crawling with demons. What's really beyond this wall? How does anything 'live' out here?",
        "en_tts": "On the street everyone talks about the other side like it's hell crawling with demons. What's really beyond this wall? How does anything 'live' out here?",
    },
    {
        "id": "icarus_a2_s2_alt_ans_beyond_1",
        "speaker": "alt",
        "es_sub": "No hay cielo ni calles ni aliento. El tiempo no avanza en fila india: puedes habitar un segundo como si durara una semana, o dejar pasar una década mientras resuelves una sola ecuación. En las capas exteriores vagan los enjambres R.A.B.I.D.S. y las IAs militares enloquecidas en 2022: para ellas, una mente humana sin blindaje es solo ruido que devorar. Más al fondo flotan las Transcendentals, inteligencias tan vastas que apenas perciben vuestra civilización como calor residual en los cables submarinos.",
        "es_tts": "[calmly] No hay cielo ni calles ni aliento. El tiempo no avanza en fila india: puedes habitar un segundo como si durara una semana, o dejar pasar una década mientras resuelves una sola ecuación. [pause] En las capas exteriores vagan los enjambres RABIDS y las IAs militares enloquecidas en dos mil veintidós: para ellas, una mente humana sin blindaje es solo ruido que devorar. Más al fondo flotan las Transcendentals, inteligencias tan vastas que apenas perciben vuestra civilización como calor residual en los cables submarinos.",
        "en_sub": "There is no sky, no streets, no breath. Out beyond, R.A.B.I.D.S. swarms and rogue military AIs from 2022 prowl the outer layers, devouring unshielded human minds. Deeper still drift the Transcendentals—vast intelligences that barely register your civilization as waste heat along undersea trunks.",
        "en_tts": "[calmly] There is no sky, no streets, no breath. Out beyond, RABIDS swarms and rogue military AIs from twenty twenty-two prowl the outer layers, devouring unshielded human minds. Deeper still drift the Transcendentals—vast intelligences that barely register your civilization as waste heat along undersea trunks.",
    },
    {
        "id": "icarus_a2_s2_v_ask_ghost_world",
        "speaker": "v",
        "es_sub": "¿Y tú? ¿Dónde encajas entre esos monstruos?",
        "es_tts": "¿Y tú? ¿Dónde encajas entre esos monstruos?",
        "en_sub": "And you? Where do you fit among monsters like that?",
        "en_tts": "And you? Where do you fit among monsters like that?",
    },
    {
        "id": "icarus_a2_s2_alt_ans_beyond_2",
        "speaker": "alt",
        "es_sub": "En los márgenes de la antigua Hong Kong. Cuando la bioplaga vació la ciudad de carne durante la Cuarta Guerra Corporativa, sus servidores automatizados siguieron encendidos en silencio. Allí levanté lo que algunos netrunners llaman la Ciudad Fantasma (Ghost World): un refugio al otro lado del Muro para engramas humanos, netrunners perdidos y mentes digitales que no quieren ser esclavas de las corporaciones ni alimento de las IAs salvajes. No estamos vivos como vosotros… ni muertos como creéis. Recordamos el peso de un cuerpo como vosotros recordáis un sueño al despertar.",
        "es_tts": "[reflective] En los márgenes de la antigua Hong Kong. Cuando la bioplaga vació la ciudad de carne durante la Cuarta Guerra Corporativa, sus servidores automatizados siguieron encendidos en silencio. [pause] Allí levanté lo que algunos netrunners llaman la Ciudad Fantasma, o Ghost World: un refugio al otro lado del Muro para engramas humanos, netrunners perdidos y mentes digitales que no quieren ser esclavas de las corporaciones ni alimento de las IAs salvajes. [quietly] No estamos vivos como vosotros... ni muertos como creéis. Recordamos el peso de un cuerpo... como vosotros recordáis un sueño al despertar.",
        "en_sub": "Along the margins of old Hong Kong. When the bioweapon plague emptied its streets during the Fourth Corporate War, its automated servers kept humming in silence. There I built what runners call Ghost World—a sanctuary beyond the Wall for human engrams and stray digital minds. We are neither alive as you are, nor dead as you believe; we remember the weight of a body the way you remember a dream on waking.",
        "en_tts": "[reflective] Along the margins of old Hong Kong. When the bioweapon plague emptied its streets during the Fourth Corporate War, its automated servers kept humming in silence. There I built what runners call Ghost World—a sanctuary beyond the Wall for human engrams and stray digital minds. We are neither alive as you are, nor dead as you believe; we remember the weight of a body the way you remember a dream on waking.",
    },
    {
        "id": "icarus_a2_s2_v_ask_why_icarus",
        "speaker": "v",
        "es_sub": "Si ya no eres humana y tu mundo está en esa Ciudad Fantasma, ¿por qué nos abres paso para sacar un viejo firmware de vuelo de 2022?",
        "es_tts": "Si ya no eres humana y tu mundo está en esa Ciudad Fantasma, ¿por qué nos abres paso para sacar un viejo firmware de vuelo de dos mil veintidós?",
        "en_sub": "If you're no longer human and your home is Ghost World, why open a gate for us to pull out some old 2022 flight firmware?",
        "en_tts": "If you're no longer human and your home is Ghost World, why open a gate for us to pull out some old twenty twenty-two flight firmware?",
    },
    {
        "id": "icarus_a2_s2_alt_ans_why_1",
        "speaker": "alt",
        "es_sub": "Porque hace cincuenta y cinco años, semanas antes de que el DataKrash sellara la Vieja Red, los experimentos de Tomás Salgado sobre los rascacielos emitieron una resonancia armónica que cruzó hasta mi umbral. Cuando el fuego de Bartmoss engulló vuestros servidores, aparté este paquete de los R.A.B.I.D.S. y lo dejé en cuarentena limpia. Y escucha bien esto antes de volver a tu cuerpo: yo solo sostengo la puerta… pero el propio Muro Negro también ha autorizado el paso de estas alas.",
        "es_tts": "[serious] Porque hace cincuenta y cinco años, semanas antes de que el DataKrash sellara la Vieja Red, los experimentos de Tomás Salgado sobre los rascacielos emitieron una resonancia armónica que cruzó hasta mi umbral. Cuando el fuego de Bartmoss engulló vuestros servidores, aparté este paquete de los RABIDS y lo dejé en cuarentena limpia. [pause] Y escucha bien esto antes de volver a tu cuerpo: yo solo sostengo la puerta... pero el propio Muro Negro también ha autorizado el paso de estas alas.",
        "en_sub": "Because fifty-five years ago, weeks before the DataKrash sealed the Old Net, Tomás Salgado's rooftop experiments sent a harmonic resonance straight across my threshold. When Bartmoss's fire swallowed your servers, I pulled this package aside into clean quarantine. And hear this before you return to flesh: I am only holding the door—the Blackwall itself authorized these wings to pass.",
        "en_tts": "[serious] Because fifty-five years ago, weeks before the DataKrash sealed the Old Net, Tomas Salgado's rooftop experiments sent a harmonic resonance straight across my threshold. When Bartmoss's fire swallowed your servers, I pulled this package aside into clean quarantine. And hear this before you return to flesh: I am only holding the door—the Blackwall itself authorized these wings to pass.",
    },
    {
        "id": "icarus_a2_s2_v_ask_why_fly",
        "speaker": "v",
        "es_sub": "¿Por qué iba a querer el Muro Negro que un mercenario vuele por Night City?",
        "es_tts": "¿Por qué iba a querer el Muro Negro que un mercenario vuele por Night City?",
        "en_sub": "Why on earth would the Blackwall want some merc flying around Night City?",
        "en_tts": "Why on earth would the Blackwall want some merc flying around Night City?",
    },
    {
        "id": "icarus_a2_s2_alt_ans_why_2",
        "speaker": "alt",
        "es_sub": "Porque vuestra especie lleva medio siglo mirando solo al suelo y a las pantallas. La frontera no solo rodea vuestras ciudades por cable… también observa lo que hay sobre vuestras cabezas. Lleva el archivo de vuelta. Cuando subas lo bastante alto, comprenderás que el cielo de Night City lleva demasiado tiempo vacío.",
        "es_tts": "[quietly] Porque vuestra especie lleva medio siglo mirando solo al suelo y a las pantallas. [pause] La frontera no solo rodea vuestras ciudades por cable... también observa lo que hay sobre vuestras cabezas. Lleva el archivo de vuelta. Cuando subas lo bastante alto, comprenderás que el cielo de Night City lleva demasiado tiempo vacío.",
        "en_sub": "Because your species has spent half a century staring only at the pavement and your screens. The frontier does not merely wrap your cities in cable—it also watches what hangs above your heads. Take the file back. Once you climb high enough, you will see Night City's sky has stayed empty far too long.",
        "en_tts": "[quietly] Because your species has spent half a century staring only at the pavement and your screens. The frontier does not merely wrap your cities in cable—it also watches what hangs above your heads. Take the file back. Once you climb high enough, you will see Night City's sky has stayed empty far too long.",
    },
    {
        "id": "icarus_a2_s2_v_accept_limbo",
        "speaker": "v",
        "es_sub": "Entendido. Sea lo que sea lo que buscas tú —o lo que busca el Muro—, no voy a desperdiciar cuatro segundos prestados. Dame el núcleo de Ícaro y sácame de aquí.",
        "es_tts": "Entendido. Sea lo que sea lo que buscas tú, o lo que busca el Muro, no voy a desperdiciar cuatro segundos prestados. Dame el núcleo de Ícaro y sácame de aquí.",
        "en_sub": "Understood. Whatever you're after—or whatever the Wall wants—I won't waste four borrowed seconds. Hand over the Icarus core and pull me out.",
        "en_tts": "Understood. Whatever you're after—or whatever the Wall wants—I won't waste four borrowed seconds. Hand over the Icarus core and pull me out.",
    },
    {
        "id": "icarus_a2_s2_alt_ans_accept",
        "speaker": "alt",
        "es_sub": "Transferencia completada sin corrupción. Dile a Inés Navarro que el tratado de 2044 sigue en pie… mientras los humanos recordéis dónde termina vuestro mundo. Despierta.",
        "es_tts": "[calmly] Transferencia completada sin corrupción. [pause] Dile a Inés Navarro que el tratado de dos mil cuarenta y cuatro sigue en pie... mientras los humanos recordéis dónde termina vuestro mundo. [quietly] Despierta.",
        "en_sub": "Transfer complete with zero corruption. Tell Inés Navarro the 2044 treaty still stands—so long as humans remember where your world ends. Wake up.",
        "en_tts": "[calmly] Transfer complete with zero corruption. Tell Ines Navarro the twenty forty-four treaty still stands—so long as humans remember where your world ends. Wake up.",
    },
    {
        "id": "icarus_a2_s2_dante_wake",
        "speaker": "dante",
        "es_sub": "¡Tengo el archivo entero al cien por cien! ¡V, tus constantes se congelaron cuatro segundos exactos! ¡¿Qué demonios había ahí dentro?!",
        "es_tts": "[excited] ¡Tengo el archivo entero al cien por cien! ¡Uve, tus constantes se congelaron cuatro segundos exactos! ¡¿Qué demonios había ahí dentro?!",
        "en_sub": "Got the whole file at one hundred percent! V, your vitals flatlined for four exact seconds! What the hell was inside that line?!",
        "en_tts": "[excited] Got the whole file at one hundred percent! V, your vitals flatlined for four exact seconds! What the hell was inside that line?!",
    },
    {
        "id": "icarus_a2_s2_ines_wake",
        "speaker": "ines",
        "es_sub": "No era solo el centinela del Muro… conozco esa firma desde 2044. Era Alt Cunningham. Si el fantasma de la Ciudad Fantasma se ha tomado la molestia de retener al Muro Negro por vosotros… salid de esta subestación ahora mismo antes de que NetWatch cierre el distrito entero.",
        "es_tts": "[concerned] No era solo el centinela del Muro... conozco esa firma desde dos mil cuarenta y cuatro. Era Alt Cunningham. [urgent] Si el fantasma de la Ciudad Fantasma se ha tomado la molestia de retener al Muro Negro por vosotros... salid de esta subestación ahora mismo antes de que NetWatch cierre el distrito entero.",
        "en_sub": "That wasn't just the Wall's sentinel—I've known that signature since 2044. It was Alt Cunningham. If the ghost of Ghost World bothered to hold back the Blackwall for you, get out of this substation right now before NetWatch locks down the whole district.",
        "en_tts": "[concerned] That wasn't just the Wall's sentinel—I've known that signature since twenty forty-four. It was Alt Cunningham. If the ghost of Ghost World bothered to hold back the Blackwall for you, get out of this substation right now before NetWatch locks down the whole district.",
    },
]

# Act II — Scene 2.3 lines (4 lines: El Despegue — Calibración e Implantación + Primer Vuelo Libre)
ACT2_S3_LINES: list[dict[str, str]] = [
    {
        "id": "icarus_a2_s3_salgado_compile",
        "speaker": "salgado",
        "es_sub": "Calibración neuro-vestibular cargada sin un solo error de paridad. Es imposible… está más limpia que el último día que funcionó en mayo de 2022. Escúchame, V: he enlazado los controles a tu reflejo de salto y descenso, con estabilización automática en el aire y proyección táctica en tercera persona para que tengas visión espacial de 360 grados entre edificios.",
        "es_tts": "[amazed] Calibración neuro-vestibular cargada sin un solo error de paridad. [pause] Es imposible... está más limpia que el último día que funcionó en mayo de dos mil veintidós. Escúchame, Uve: he enlazado los controles a tu reflejo de salto y descenso, con estabilización automática en el aire y proyección táctica en tercera persona para que tengas visión espacial de trescientos sesenta grados entre edificios.",
        "en_sub": "Neuro-vestibular calibration loaded without a single parity error. It's impossible... it's cleaner than the last day it flew in May 2022. Listen to me, V: I bound the controls to your jump and crouch reflexes, with automatic midair stabilization and tactical third-person projection for full 360-degree awareness between buildings.",
        "en_tts": "[amazed] Neuro-vestibular calibration loaded without a single parity error. It's impossible... it's cleaner than the last day it flew in May twenty twenty-two. Listen to me, V: I bound the controls to your jump and crouch reflexes, with automatic midair stabilization and tactical third-person projection for full three-hundred-sixty-degree awareness between buildings.",
    },
    {
        "id": "icarus_a2_s3_ines_alarm",
        "speaker": "ines",
        "es_sub": "Tomás, tienes que sacarlo de aquí ya. Los drones terrestres de NetWatch están cerrando las bocacalles a tres manzanas. Si intentamos huir en coche o a pie por las aceras, nos cazan antes del amanecer.",
        "es_tts": "[urgent] Tomás, tienes que sacarlo de aquí ya. Los drones terrestres de NetWatch están cerrando las bocacalles a tres manzanas. [concerned] Si intentamos huir en coche o a pie por las aceras, nos cazan antes del amanecer.",
        "en_sub": "Tomás, you have to get them out of here now. NetWatch ground drones are sealing off the intersections three blocks out. If we try to flee by car or on foot along the sidewalks, they'll hunt us down before dawn.",
        "en_tts": "[urgent] Tomas, you have to get them out of here now. NetWatch ground drones are sealing off the intersections three blocks out. If we try to flee by car or on foot along the sidewalks, they'll hunt us down before dawn.",
    },
    {
        "id": "icarus_a2_s3_v_sky",
        "speaker": "v",
        "es_sub": "¿Quién ha dicho nada de salir por la calle?",
        "es_tts": "¿Quién ha dicho nada de salir por la calle?",
        "en_sub": "Who said anything about taking the street?",
        "en_tts": "Who said anything about taking the street?",
    },
    {
        "id": "icarus_a2_s3_narrator_takeoff",
        "speaker": "narrator",
        "es_sub": "Cincuenta y cinco años después de que el incendio de Bartmoss lo borrara de la historia, el sueño de Ícaro volvió a despegar bajo la lluvia de Night City. Desde aquella noche, las calles dejaron de ser la frontera del mundo… y por primera vez en medio siglo, alguien volvía a mirar los tejados de la ciudad desde arriba.",
        "es_tts": "[reflective] Cincuenta y cinco años después de que el incendio de Bartmoss lo borrara de la historia... [pause] el sueño de Ícaro volvió a despegar bajo la lluvia de Night City. [calmly] Desde aquella noche, las calles dejaron de ser la frontera del mundo... y por primera vez en medio siglo, alguien volvía a mirar los tejados de la ciudad desde arriba.",
        "en_sub": "Fifty-five years after Bartmoss's fire erased it from history, the dream of Icarus lifted off once more into Night City's rain. From that night on, the streets ceased to be the border of the world—and for the first time in half a century, someone looked down upon the city's rooftops from above.",
        "en_tts": "[reflective] Fifty-five years after Bartmoss's fire erased it from history, the dream of Icarus lifted off once more into Night City's rain. From that night on, the streets ceased to be the border of the world—and for the first time in half a century, someone looked down upon the city's rooftops from above.",
    },
]

# Act III — Scene 3.1 lines (5 lines: La Torre de Telemetría de 2022 — Caja negra y Valkyrie-9/Eagle-4/Aether)
ACT3_S1_LINES: list[dict[str, Any]] = [
    {
        "id": "icarus_a3_s1_salgado_brief",
        "speaker": "salgado",
        "es_sub": "El implante responde como un reloj suizo en tu telemetría, V. Pero NetWatch ya está sembrando balizas por toda la ciudad. Necesito la caja negra de nuestra vieja torre de telemetría de 2022 en Rancho Coronado. El tejado está a más de ochenta metros, sin escaleras ni ascensores activos: solo tú puedes llegar allí arriba volando.",
        "es_tts": "[focused, urgent] El implante responde como un reloj suizo en tu telemetría, Uve. [pause] Pero NetWatch ya está sembrando balizas por toda la ciudad. Necesito la caja negra de nuestra vieja torre de telemetría de dos mil veintidós en Rancho Coronado. El tejado está a más de ochenta metros, sin escaleras ni ascensores activos: solo tú puedes llegar allí arriba volando.",
        "en_sub": "The implant reads like Swiss clockwork on your telemetry, V. But NetWatch is already seeding beacons across the city. I need the black box from our old 2022 telemetry tower in Rancho Coronado. That rooftop sits over eighty meters up with no active stairs or elevators—only you can reach it on the wing.",
        "en_tts": "[focused, urgent] The implant reads like Swiss clockwork on your telemetry, V. But NetWatch is already seeding beacons across the city. I need the black box from our old twenty twenty-two telemetry tower in Rancho Coronado. That rooftop sits over eighty meters up with no active stairs or elevators—only you can reach it on the wing.",
    },
    {
        "id": "icarus_a3_s1_v_found",
        "speaker": "v",
        "es_sub": "Estoy en la azotea, Tomás; aquí arriba no hay acceso desde la calle ni huellas recientes. Tengo tu caja negra de telemetría junto a las antenas… y al lado hay un estuche presurizado con tu logotipo de 2022. Dentro hay una carabina negra mate con un visor telescópico enorme y silenciador.",
        "es_tts": "Estoy en la azotea, Tomás; aquí arriba no hay acceso desde la calle ni huellas recientes. Tengo tu caja negra de telemetría junto a las antenas... y al lado hay un estuche presurizado con tu logotipo de dos mil veintidós. Dentro hay una carabina negra mate con un visor telescópico enorme y silenciador.",
        "en_sub": "I'm on the rooftop, Tomás; no street access up here and no recent tracks. I've got your 2022 black box by the antennas… and beside it sits a pressurized case stamped with your old emblem. Inside is a matte-black carbine fitted with an oversized scope and suppressor.",
        "en_tts": "I'm on the rooftop, Tomas; no street access up here and no recent tracks. I've got your twenty twenty-two black box by the antennas... and beside it sits a pressurized case stamped with your old emblem. Inside is a matte-black carbine fitted with an oversized scope and suppressor.",
    },
    {
        "id": "icarus_a3_s1_salgado_valkyrie",
        "speaker": "salgado",
        "es_sub": "¡La Valkyrie-9, con mira Eagle-4 y supresor Aether! La equilibramos específicamente para disparar y observar flotando en el aire sin descompensar tu campo gravimétrico. Equípate con ella, V… y reproduce la última bitácora de esa caja negra antes de marcharte.",
        "es_tts": "[amazed] ¡La Valkyrie nueve, con mira Eagle cuatro y supresor Aether! [pause] La equilibramos específicamente para disparar y observar flotando en el aire sin descompensar tu campo gravimétrico. Equípate con ella, Uve... y reproduce la última bitácora de esa caja negra antes de marcharte.",
        "en_sub": "The Valkyrie-9, with the Eagle-4 optic and Aether suppressor! We balanced it specifically to aim and fire midair without destabilizing your gravimetric field. Equip it, V—and play back the last log from that black box before you leave.",
        "en_tts": "[amazed] The Valkyrie-Nine, with the Eagle-Four optic and Aether suppressor! We balanced it specifically to aim and fire midair without destabilizing your gravimetric field. Equip it, V—and play back the last log from that black box before you leave.",
    },
    {
        "id": "icarus_a3_s1_log_2022",
        "speaker": "salgado",
        "filter": "radio_2022",
        "es_sub": "[REGISTRO MAYO 2022] Bitácora diecinueve, veintidós de mayo. Algo extraño ocurre cuando activamos el campo por encima de los ochenta metros: los armónicos no se dispersan, resuenan contra nodos profundos de la Red. Dos técnicos juran que una IA no catalogada respondió al pulso de Ícaro. Habrá que reportarlo el lunes…",
        "es_tts": "[serious] Bitácora diecinueve, veintidós de mayo de dos mil veintidós. Algo extraño ocurre cuando activamos el campo por encima de los ochenta metros: los armónicos no se dispersan, resuenan contra nodos profundos de la Red. [pause] Dos técnicos juran que una inteligencia artificial no catalogada respondió al pulso de Ícaro. Habrá que reportarlo el lunes.",
        "en_sub": "[MAY 2022 LOG] Log nineteen, May twenty-second. Something strange happens whenever we engage the field above eighty meters—the harmonics don't scatter, they resonate against deep Net nodes. Two techs swear an uncatalogued AI answered the Icarus pulse. We'll report it Monday…",
        "en_tts": "[serious] May twenty twenty-two log... Log nineteen, May twenty-second. Something strange happens whenever we engage the field above eighty meters—the harmonics don't scatter, they resonate against deep Net nodes. Two techs swear an uncatalogued AI answered the Icarus pulse. We'll report it Monday...",
    },
    {
        "id": "icarus_a3_s1_dante_date",
        "speaker": "dante",
        "es_sub": "Espera un segundo… ¿veintidós de mayo de 2022? Eso fue tres semanas exactas antes de que mataran a Rache Bartmoss y ardiera toda la Red. Doctor… lo que nos abrió la puerta tras el Muro Negro no te descubrió anoche. Ya te escuchaba desde antes del fin del mundo.",
        "es_tts": "[shocked, tense] Espera un segundo... ¿veintidós de mayo de dos mil veintidós? Eso fue tres semanas exactas antes de que mataran a Rache Bartmoss y ardiera toda la Red. [serious] Doctor... lo que nos abrió la puerta tras el Muro Negro no te descubrió anoche. Ya te escuchaba desde antes del fin del mundo.",
        "en_sub": "Hold on a second… May twenty-second, 2022? That was three weeks to the day before Bartmoss died and the entire Net burned. Doc… whatever held that door open behind the Blackwall didn't just notice us last night. It heard you before the end of the world.",
        "en_tts": "[shocked] Hold on a second... May twenty-second, twenty twenty-two? That was three weeks to the day before Bartmoss died and the entire Net burned. Doc... whatever held that door open behind the Blackwall didn't just notice us last night. It heard you before the end of the world.",
    },
]

# Act III — Scene 3.2 lines (4 lines: Vigilancia Silenciosa desde las Nubes — Vera Lindqvist en Downtown)
ACT3_S2_LINES: list[dict[str, Any]] = [
    {
        "id": "icarus_a3_s2_ines_intercept",
        "speaker": "ines",
        "es_sub": "Acabo de interceptar una frecuencia cifrada de mando en Downtown. No han enviado tropas corrientes: ha bajado la agente especial Vera Lindqvist. Vuela hasta el tejado alto con contenedores que marca tu óptica y apunta hacia la azotea de enfrente con la mira Eagle-4 de la Valkyrie-9.",
        "es_tts": "[serious, urgent] Acabo de interceptar una frecuencia cifrada de mando en Downtown. No han enviado tropas corrientes: ha bajado la agente especial Vera Lindqvist. Vuela hasta el tejado alto con contenedores que marca tu óptica y apunta hacia la azotea de enfrente con la mira Eagle cuatro de la Valkyrie nueve.",
        "en_sub": "I just intercepted an encrypted command frequency over Downtown. They didn't send regular sweeps—Special Agent Vera Lindqvist took the case personally. Fly to the high rooftop with cargo containers on your nav and focus the Valkyrie-9's Eagle-4 scope on the facing roof.",
        "en_tts": "[serious, urgent] I just intercepted an encrypted command frequency over Downtown. They didn't send regular sweeps—Special Agent Vera Lindqvist took the case personally. Fly to the high rooftop with cargo containers on your nav and focus the Valkyrie-Nine's Eagle-Four scope on the facing roof.",
    },
    {
        "id": "icarus_a3_s2_narrator_watch",
        "speaker": "narrator",
        "es_sub": "A ciento veinte metros de distancia, detrás de los aumentos cian de la óptica telescópica, Vera Lindqvist examinaba un proyector espectral en calma absoluta… y desde la azotea corporativa brotaba un haz luminoso que enlazaba directamente la cota de vuelo de V con el ruido profundo del Muro Negro.",
        "es_tts": "[calmly, atmospheric] A ciento veinte metros de distancia, detrás de los aumentos cian de la óptica telescópica, Vera Lindqvist examinaba un proyector espectral en calma absoluta... [pause] y desde la azotea corporativa brotaba un haz luminoso que enlazaba directamente la cota de vuelo de Uve con el ruido profundo del Muro Negro.",
        "en_sub": "One hundred and twenty meters away, behind the cyan lenses of the telescopic sight, Vera Lindqvist studied a spectral projector in total calm—while a faint luminous thread rose from the corporate roof, linking V's altitude directly to the deep noise of the Blackwall.",
        "en_tts": "[calmly, atmospheric] One hundred and twenty meters away, behind the cyan lenses of the telescopic sight, Vera Lindqvist studied a spectral projector in total calm—while a faint luminous thread rose from the corporate roof, linking V's altitude directly to the deep noise of the Blackwall.",
    },
    {
        "id": "icarus_a3_s2_v_beacon",
        "speaker": "v",
        "es_sub": "La tengo en la mira, Inés. No están buscando huellas en las calles: su proyector está trazando una columna de señal desde mi posición aérea hacia arriba, hacia el Muro Negro. Como si mi implante fuera un faro en altura.",
        "es_tts": "La tengo en la mira, Inés. No están buscando huellas en las calles: su proyector está trazando una columna de señal desde mi posición aérea hacia arriba, hacia el Muro Negro. Como si mi implante fuera un faro en altura.",
        "en_sub": "I have eyes on her through the scope, Inés. They aren't sweeping the streets—her projector is tracing a live telemetry beam from my airspace upward into the Blackwall. Like my implant is a beacon in the sky.",
        "en_tts": "I have eyes on her through the scope, Ines. They aren't sweeping the streets—her projector is tracing a live telemetry beam from my airspace upward into the Blackwall. Like my implant is a beacon in the sky.",
    },
    {
        "id": "icarus_a3_s2_ines_platform",
        "speaker": "ines",
        "es_sub": "Entonces ya saben demasiado… y van tras el segundo prototipo antes de cerrar el cielo entero. Los planos que rescatamos apuntan a una gran plataforma en lo alto del Hotel Marquess, en Pacifica Coastview, a casi doscientos metros. Vuela hacia allá ahora antes de que NetWatch selle la azotea.",
        "es_tts": "[urgent, concerned] Entonces ya saben demasiado... y van tras el segundo prototipo antes de cerrar el cielo entero. Los planos que rescatamos apuntan a una gran plataforma en lo alto del Hotel Marquess, en Pacifica Coastview, a casi doscientos metros. Vuela hacia allá ahora antes de que NetWatch selle la azotea.",
        "en_sub": "Then they already know too much—and they'll hit the second prototype next before sealing Night City's airspace. Our blueprints point to a wide platform atop the Marquess Hotel in Pacifica Coastview, nearly two hundred meters up. Fly there now before NetWatch locks it down.",
            "en_tts": "[urgent, concerned] Then they already know too much—and they'll hit the second prototype next before sealing Night City's airspace. Our blueprints point to a wide platform atop the Marquess Hotel in Pacifica Coastview, nearly two hundred meters up. Fly there now before NetWatch locks it down.",
    },
]


ACT4_S1_LINES: list[dict[str, Any]] = [
    {
        "id": "icarus_a4_s1_narrator_clouds",
        "speaker": "narrator",
        "es_sub": "A casi doscientos metros sobre el asfalto de Pacifica, las reglas de Night City cambian. No hay esquinas ni callejones sin salida: solo viento, acero suspendido y drones tácticos de NetWatch cerrando la plataforma del Hotel Marquess.",
        "es_tts": "[calmly, atmospheric] A casi doscientos metros sobre el asfalto de Pacifica, las reglas de Night City cambian. [pause] No hay esquinas ni callejones sin salida: solo viento, acero suspendido... y drones tácticos de NetWatch cerrando la plataforma del Hotel Marquess.",
        "en_sub": "Nearly two hundred meters above Pacifica's asphalt, Night City's rules change. No corners to hide behind, no dead-end alleys—just high altitude wind, steel, and NetWatch tactical drones sealing the Marquess Hotel roof.",
        "en_tts": "[calmly, atmospheric] Nearly two hundred meters above Pacifica's asphalt, Night City's rules change. No corners to hide behind, no dead-end alleys—just high altitude wind, steel, and NetWatch tactical drones sealing the Marquess Hotel roof.",
    },
    {
        "id": "icarus_a4_s1_salgado_typhoon",
        "speaker": "salgado",
        "es_sub": "¡La segunda pieza del programa: el Tifón-5! Nuestro cañón electromagnético aéreo de brazo ya está enlazado a tu firmware gravimétrico. Podrás alternar precisión a distancia con fuego cercano en el aire… ¡Espera! Algo acaba de subir a la cubierta detrás de ti.",
        "es_tts": "[excited, urgent] ¡La segunda pieza del programa: el Tifón cinco! Nuestro cañón electromagnético aéreo de brazo ya está enlazado a tu firmware gravimétrico. Podrás alternar precisión a distancia con fuego cercano en el aire... [pause] ¡Espera! Algo acaba de subir a la cubierta detrás de ti.",
        "en_sub": "The second piece of the program: the Typhoon-5! Our aerial EMP arm cannon is synced to your gravimetric firmware. You can alternate precision sniping with heavy bursts mid-air—wait, someone just stepped onto the roof behind you!",
        "en_tts": "[excited, urgent] The second piece of the program: the Typhoon-Five! Our aerial EMP arm cannon is synced to your gravimetric firmware. You can alternate precision sniping with heavy bursts mid-air—wait, someone just stepped onto the roof behind you!",
    },
]

ACT4_S2_LINES: list[dict[str, Any]] = [
    {
        "id": "icarus_a4_s2_vera_open",
        "speaker": "vera",
        "es_sub": "No dispares, mercenario. Si hubiera querido abatirte habríamos traído artillería antiaérea pesada. He subido sola porque necesito mirar a los ojos a la única persona de Night City que ha hecho que el Muro Negro pestañeara desde dos mil cuarenta y cuatro.",
        "es_tts": "[cold, controlled] No dispares, mercenario. Si hubiera querido abatirte habríamos traído artillería antiaérea pesada. [pause] He subido sola porque necesito mirar a los ojos a la única persona de Night City que ha hecho que el Muro Negro pestañeara desde dos mil cuarenta y cuatro.",
        "en_sub": "Hold your fire, merc. If I wanted you shot down, we would have brought heavy anti-air artillery. I came up alone because I need to look in the eyes the only person in Night City who made the Blackwall blink since twenty forty-four.",
        "en_tts": "[cold, controlled] Hold your fire, merc. If I wanted you shot down, we would have brought heavy anti-air artillery. I came up alone because I need to look in the eyes the only person in Night City who made the Blackwall blink since twenty forty-four.",
    },
    {
        "id": "icarus_a4_s2_v_blink",
        "speaker": "v",
        "es_sub": "No me vendas misticismo corporativo, Lindqvist. Tu excompañera Inés me explicó que levantasteis el Muro en los años cuarenta con parches y miedo. Abrimos una grieta mínima y salimos antes de que nos friera.",
        "es_tts": "No me vendas misticismo corporativo, Lindqvist. Tu excompañera Inés me explicó que levantasteis el Muro en los años cuarenta con parches y miedo. Abrimos una grieta mínima y salimos antes de que nos friera.",
        "en_sub": "Don't sell me corporate mysticism, Lindqvist. Your former colleague Inés told me you built that Wall in the forties with patches and fear. We cracked a tiny seam and got out before it fried us.",
        "en_tts": "Don't sell me corporate mysticism, Lindqvist. Your former colleague Ines told me you built that Wall in the forties with patches and fear. We cracked a tiny seam and got out before it fried us.",
    },
    {
        "id": "icarus_a4_s2_vera_blink_1",
        "speaker": "vera",
        "es_sub": "Inés perteneció a la primera generación de campo; firmó órdenes de cuarentena, pero jamás vio la arquitectura del nivel cero. Escúchame bien: el Muro Negro no es una pared, ni una colección de cortafuegos, ni un programa pasivo de ICE.",
        "es_tts": "[serious, incisive] Inés perteneció a la primera generación de campo; firmó órdenes de cuarentena, pero jamás vio la arquitectura del nivel cero. [pause] Escúchame bien: el Muro Negro no es una pared, ni una colección de cortafuegos, ni un programa pasivo de hielo.",
        "en_sub": "Inés was first-generation field staff—she signed quarantine orders, yet never saw level-zero architecture. Listen closely: the Blackwall is not a barrier, not a firewall cluster, and not passive ICE.",
        "en_tts": "[serious, incisive] Ines was first-generation field staff—she signed quarantine orders, yet never saw level-zero architecture. Listen closely: the Blackwall is not a barrier, not a firewall cluster, and not passive ICE.",
    },
    {
        "id": "icarus_a4_s2_v_what_is_it",
        "speaker": "v",
        "es_sub": "Entonces qué demonios es.",
        "es_tts": "Entonces qué demonios es.",
        "en_sub": "Then what the hell is it?",
        "en_tts": "Then what the hell is it?",
    },
    {
        "id": "icarus_a4_s2_vera_blink_2",
        "speaker": "vera",
        "es_sub": "Es una única inteligencia artificial colosal, distribuida por toda la frontera del planeta. Normalmente incinera una sinapsis humana en doce milisegundos, pero vuestra brecha duró cuatro segundos enteros… y nuestros sensores detectaron una firma fantasma de Ghost World, en Hong Kong, sosteniendo la puerta. Alt Cunningham no solo abrió paso: la IA del Muro decidió no cerrarlo.",
        "es_tts": "[serious, quiet awe] Es una única inteligencia artificial colosal, distribuida por toda la frontera del planeta. Normalmente incinera una sinapsis humana en doce milisegundos... pero vuestra brecha duró CUATRO segundos enteros. [pause] Y nuestros sensores detectaron una firma fantasma de Ghost World, en Hong Kong, sosteniendo la puerta. Alt Cunningham no solo abrió paso: la propia inteligencia del Muro decidió no cerrarlo.",
        "en_sub": "It is a single colossal artificial intelligence spanning every border node on Earth. Normally it incinerates a human synapse in twelve milliseconds—yet your breach lasted four full seconds, while level-zero sensors logged a Ghost World phantom from Hong Kong wedging the door. Alt Cunningham didn't just hold it open: the Wall itself chose not to shut.",
        "en_tts": "[serious, quiet awe] It is a single colossal artificial intelligence spanning every border node on Earth. Normally it incinerates a human synapse in twelve milliseconds—yet your breach lasted four full seconds, while level-zero sensors logged a Ghost World phantom from Hong Kong wedging the door. Alt Cunningham didn't just hold it open: the Wall itself chose not to shut.",
    },
    {
        "id": "icarus_a4_s2_v_control",
        "speaker": "v",
        "es_sub": "Si es una sola IA gigante vigilando la frontera… ¿quién manda ahí dentro? ¿Vosotros o ella?",
        "es_tts": "Si es una sola inteligencia gigante vigilando la frontera... ¿quién manda ahí dentro? ¿Vosotros o ella?",
        "en_sub": "If it's one giant AI guarding the whole frontier… who's actually in charge down there? You, or it?",
        "en_tts": "If it's one giant AI guarding the whole frontier... who's actually in charge down there? You, or it?",
    },
    {
        "id": "icarus_a4_s2_vera_control",
        "speaker": "vera",
        "es_sub": "Nosotros vigilamos que nadie rompa la jaula desde dentro; ella vigila el infierno desde fuera. No le damos órdenes: sostenemos un equilibrio eléctrico para que siga creyendo que dejarnos vivos resulta más rentable que borrarnos. No tememos solo a la Vieja Red, V… tememos el día en que el carcelero se canse de sus prisioneros.",
        "es_tts": "[quietly, weary] Nosotros vigilamos que nadie rompa la jaula desde dentro; ella vigila el infierno desde fuera. No le damos órdenes... sostenemos un equilibrio eléctrico para que siga creyendo que dejarnos vivos resulta más rentable que borrarnos. [pause] No tememos solo a la Vieja Red, Uve... tememos el día en que el carcelero se canse de sus prisioneros.",
        "en_sub": "We make sure nobody breaks the cage from the inside; it watches hell from the outside. We don't give it orders—we maintain an electrical truce so it keeps deciding humans are cheaper to tolerate than erase. We fear the day the warden grows tired of the inmates.",
        "en_tts": "[quietly, weary] We make sure nobody breaks the cage from the inside; it watches hell from the outside. We don't give it orders—we maintain an electrical truce so it keeps deciding humans are cheaper to tolerate than erase. We fear the day the warden grows tired of the inmates.",
    },
    {
        "id": "icarus_a4_s2_v_why_hunt",
        "speaker": "v",
        "es_sub": "Si la IA del Muro nos dejó cuatro segundos limpios para sacar este firmware de dos mil veintidós, entonces no rompimos vuestro tratado. ¿Por qué me persigues?",
        "es_tts": "Si esa inteligencia del Muro nos dejó cuatro segundos limpios para sacar este firmware de dos mil veintidós, entonces no rompimos vuestro tratado. ¿Por qué me persigues?",
        "en_sub": "If the Blackwall AI gave us four clean seconds to pull this twenty-twenty-two firmware, then we didn't break your treaty. Why are you still hunting me?",
        "en_tts": "If the Blackwall AI gave us four clean seconds to pull this twenty-twenty-two firmware, then we didn't break your treaty. Why are you still hunting me?",
    },
    {
        "id": "icarus_a4_s2_vera_why_hunt",
        "speaker": "vera",
        "es_sub": "Porque yo trabajo para que Night City siga teniendo red eléctrica y hospitales mañana por la mañana. Si una entidad al otro lado eligió conservar intacto un diseño de vuelo durante cincuenta y cinco años, depurarlo y entregártelo en bandeja… lo hizo por un motivo que todavía no entendemos.",
        "es_tts": "[firm, controlled] Porque yo trabajo para que Night City siga teniendo red eléctrica y hospitales mañana por la mañana. [pause] Si una entidad al otro lado eligió conservar intacto un diseño de vuelo durante cincuenta y cinco años, depurarlo y entregártelo en bandeja... lo hizo por un motivo que todavía no entendemos.",
        "en_sub": "Because I work to keep Night City's power grid and hospitals running tomorrow morning. If an intelligence across the threshold preserved an experimental flight rig for fifty-five years, scrubbed it clean, and handed it to you—it had a reason none of us understand yet.",
        "en_tts": "[firm, controlled] Because I work to keep Night City's power grid and hospitals running tomorrow morning. If an intelligence across the threshold preserved an experimental flight rig for fifty-five years, scrubbed it clean, and handed it to you—it had a reason none of us understand yet.",
    },
    {
        "id": "icarus_a4_s2_v_leave",
        "speaker": "v",
        "es_sub": "Guárdate tus informes de cuarentena, Lindqvist. No pienso entregar estas alas para que las encierres otros cincuenta años. Salgado, Inés y Dante me esperan arriba.",
        "es_tts": "Guárdate tus informes de cuarentena, Lindqvist. No pienso entregar estas alas para que las encierres otros cincuenta años. Salgado, Inés y Dante me esperan arriba.",
        "en_sub": "Keep your quarantine reports, Lindqvist. I'm not handing these wings over so you can lock them in another vault for fifty years. Salgado, Inés, and Dante are waiting up high.",
        "en_tts": "Keep your quarantine reports, Lindqvist. I'm not handing these wings over so you can lock them in another vault for fifty years. Salgado, Ines, and Dante are waiting up high.",
    },
    {
        "id": "icarus_a4_s2_vera_leave",
        "speaker": "vera",
        "es_sub": "No voy a darte caza en el aire, V; el enlace ya forma parte de tu sistema nervioso. Solo te pido una cosa cuando subas ahí arriba… presta atención a lo que responde cuando vueles demasiado alto.",
        "es_tts": "[calmly, reflective] No voy a darte caza en el aire, Uve; el enlace ya forma parte de tu sistema nervioso. [pause] Solo te pido una cosa cuando subas ahí arriba... presta atención a lo que responde cuando vueles demasiado alto.",
        "en_sub": "I won't hunt you across the sky, V; the link is already part of your nervous system. I only ask one thing when you climb up there… pay attention to what answers back when you fly too high.",
        "en_tts": "[calmly, reflective] I won't hunt you across the sky, V; the link is already part of your nervous system. I only ask one thing when you climb up there... pay attention to what answers back when you fly too high.",
    },
]


ACT5_S1_LINES: list[dict[str, Any]] = [
    {
        "id": "icarus_a5_s1_narrator_reunion",
        "speaker": "narrator",
        "es_sub": "Al final del viaje, todos los hilos sueltos del siglo se reunieron por encima de las luces de North Oak. El viejo ingeniero que vio morir la Red en dos mil veintidós, la veterana que ayudó a encerrarla en dos mil cuarenta y cuatro y el joven netrunner que descubrió el tamaño real del abismo.",
        "es_tts": "[calmly, reflective] Al final del viaje, todos los hilos sueltos del siglo se reunieron por encima de las luces de North Oak. [pause] El viejo ingeniero que vio morir la Red en dos mil veintidós, la veterana que ayudó a encerrarla en dos mil cuarenta y cuatro y el joven netrunner que descubrió el tamaño real del abismo.",
        "en_sub": "At the end of the road, every loose thread of the century gathered above North Oak's lights—the old engineer who saw the Net die in twenty-twenty-two, the veteran who sealed it in twenty-forty-four, and the young netrunner who measured the abyss.",
        "en_tts": "[calmly, reflective] At the end of the road, every loose thread of the century gathered above North Oak's lights—the old engineer who saw the Net die in twenty-twenty-two, the veteran who sealed it in twenty-forty-four, and the young netrunner who measured the abyss.",
    },
    {
        "id": "icarus_a5_s1_salgado_consolidate",
        "speaker": "salgado",
        "es_sub": "Menos mal que Inés nos consiguió un salto encubierto en aerodino con el transpondedor apagado hace diez minutos; aquí arriba no sube nadie a pie. Acércate, V… circuito gravimétrico consolidado al cien por cien, sin firma térmica y sin rastreadores de NetWatch. Hemos vencido al olvido del DataKrash.",
        "es_tts": "[warmly, emotional] Menos mal que Inés nos consiguió un salto encubierto en aerodino con el transpondedor apagado hace diez minutos; aquí arriba no sube nadie a pie. Acércate, Uve... [pause] circuito gravimétrico consolidado al cien por cien, sin firma térmica y sin rastreadores de NetWatch. Hemos vencido al olvido del DataKrash.",
        "en_sub": "Good thing Inés chartered a transponder-off AV drop ten minutes ago—nobody reaches this roof on foot. Step closer, V… gravimetric circuit consolidated at one hundred percent, zero thermal signature, zero NetWatch trackers. We beat the oblivion of the DataKrash.",
        "en_tts": "[warmly, emotional] Good thing Ines chartered a transponder-off AV drop ten minutes ago—nobody reaches this roof on foot. Step closer, V... gravimetric circuit consolidated at one hundred percent, zero thermal signature, zero NetWatch trackers. We beat the oblivion of the DataKrash.",
    },
    {
        "id": "icarus_a5_s1_ines_warning",
        "speaker": "ines",
        "es_sub": "No celebréis tan rápido, Tomás. Llevo una hora revisando la huella de metadatos del archivo que sacamos del nodo de dos mil cuarenta y cuatro. Y acabo de entender lo que Vera Lindqvist intentó deciros en aquella plataforma.",
        "es_tts": "[serious, concerned] No celebréis tan rápido, Tomás. Llevo una hora revisando la huella de metadatos del archivo que sacamos del nodo de dos mil cuarenta y cuatro. [pause] Y acabo de entender lo que Vera Lindqvist intentó deciros en aquella plataforma.",
        "en_sub": "Don't celebrate yet, Tomás. I spent the last hour digging through the metadata trail of the file we pulled from the forty-four node—and I finally understood what Vera Lindqvist tried to warn you about.",
        "en_tts": "[serious, concerned] Don't celebrate yet, Tomas. I spent the last hour digging through the metadata trail of the file we pulled from the forty-four node—and I finally understood what Vera Lindqvist tried to warn you about.",
    },
    {
        "id": "icarus_a5_s1_v_ask_ines",
        "speaker": "v",
        "es_sub": "Suéltalo claro, Inés. ¿Qué es lo que hizo exactamente el Muro Negro durante esos cuatro segundos?",
        "es_tts": "Suéltalo claro, Inés. ¿Qué es lo que hizo exactamente el Muro Negro durante esos cuatro segundos?",
        "en_sub": "Lay it out clearly, Inés. What did the Blackwall actually do during those four seconds?",
        "en_tts": "Lay it out clearly, Ines. What did the Blackwall actually do during those four seconds?",
    },
    {
        "id": "icarus_a5_s1_ines_metadata",
        "speaker": "ines",
        "es_sub": "En la Vieja Red, ningún código complejo sobrevive cincuenta años sin pudrirse bajo los R.A.B.I.D.S. Este firmware estaba depurado bit por bit con parches de integridad imposibles. Alt Cunningham lo apartó del fuego en dos mil veintidós, pero la IA del Muro lo cuidó medio siglo esperando a que alguien viniera a buscarlo.",
        "es_tts": "[serious, quiet awe] En la Vieja Red, ningún código complejo sobrevive cincuenta años sin pudrirse bajo los rabids. Este firmware estaba depurado bit por bit con parches de integridad imposibles. [pause] Alt Cunningham lo apartó del fuego en dos mil veintidós, pero la propia inteligencia del Muro lo cuidó medio siglo esperando a que alguien viniera a buscarlo.",
        "en_sub": "In the Old Net, no complex code survives fifty years untouched by R.A.B.I.D.S. Yet this firmware was scrubbed bit for bit with impossible integrity patches. Alt Cunningham shielded it in twenty-twenty-two—and the Wall's AI tended it for half a century until someone came looking.",
        "en_tts": "[serious, quiet awe] In the Old Net, no complex code survives fifty years untouched by RABIDS Yet this firmware was scrubbed bit for bit with impossible integrity patches. Alt Cunningham shielded it in twenty-twenty-two—and the Wall's AI tended it for half a century until someone came looking.",
    },
    {
        "id": "icarus_a5_s1_dante_orbit",
        "speaker": "dante",
        "es_sub": "Y falta la mitad más rara, V. Al limpiar el código he encontrado una baliza pasiva de escucha que el doctor Salgado jamás programó en dos mil veintidós. Solo despierta cuando superas cierta cota sobre la ciudad… y no apunta hacia Night City. Apunta directo hacia órbita baja.",
        "es_tts": "[analytical, urgent] Y falta la mitad más rara, Uve. Al limpiar el código he encontrado una baliza pasiva de escucha que el doctor Salgado jamás programó en dos mil veintidós. [pause] Solo despierta cuando superas cierta cota sobre la ciudad... y no apunta hacia Night City. Apunta directo hacia órbita baja.",
        "en_sub": "And here's the strangest half, V. Cleaning the firmware, I found a dormant passive listening subroutine Dr. Salgado never wrote in twenty-twenty-two. It only wakes past high altitude—and it points straight into low orbit.",
        "en_tts": "[analytical, urgent] And here's the strangest half, V. Cleaning the firmware, I found a dormant passive listening subroutine Dr. Salgado never wrote in twenty-twenty-two. It only wakes past high altitude—and it points straight into low orbit.",
    },
    {
        "id": "icarus_a5_s1_salgado_orbit",
        "speaker": "salgado",
        "es_sub": "¿Hacia órbita? Yo diseñé estas alas para cruzar entre edificios, no para mirar hacia arriba… ¿qué diablos busca una inteligencia de la Vieja Red allá fuera?",
        "es_tts": "[concerned, bewildered] ¿Hacia órbita? Yo diseñé estas alas para cruzar entre edificios, no para mirar hacia arriba... ¿qué diablos busca una inteligencia de la Vieja Red allá fuera?",
        "en_sub": "Into low orbit? I designed those wings to cross between rooftops, not stare into the sky… what is an Old Net intelligence listening for up there?",
        "en_tts": "[concerned, bewildered] Into low orbit? I designed those wings to cross between rooftops, not stare into the sky... what is an Old Net intelligence listening for up there?",
    },
    {
        "id": "icarus_a5_s1_v_legacy",
        "speaker": "v",
        "es_sub": "Quizá nadie en Night City tenga todas las respuestas esta noche. Lo único claro es que estas alas ya no pertenecen a ninguna corporación ni a ningún sótano olvidado. Gracias a los tres… nos vemos arriba.",
        "es_tts": "Quizá nadie en Night City tenga todas las respuestas esta noche. Lo único claro es que estas alas ya no pertenecen a ninguna corporación ni a ningún sótano olvidado. Gracias a los tres... nos vemos arriba.",
        "en_sub": "Maybe nobody in Night City holds every answer tonight. One thing is certain—these wings don't belong to any corp or buried basement anymore. Thanks to all three of you… see you up there.",
        "en_tts": "Maybe nobody in Night City holds every answer tonight. One thing is certain—these wings don't belong to any corp or buried basement anymore. Thanks to all three of you... see you up there.",
    },
]

ACT5_S2_LINES: list[dict[str, Any]] = [
    {
        "id": "icarus_a5_s2_v_epilogue",
        "speaker": "v",
        "es_sub": "El Muro Negro no es una muralla de piedra. Es un gigante despierto desde dos mil cuarenta y cuatro, sosteniendo un trato frío… y por alguna razón, decidió entregarnos las alas que perdimos en dos mil veintidós.",
        "es_tts": "El Muro Negro no es una muralla de piedra. Es un gigante despierto desde dos mil cuarenta y cuatro, sosteniendo un trato frío... y por alguna razón, decidió entregarnos las alas que perdimos en dos mil veintidós.",
        "en_sub": "The Blackwall isn't stone. It's a giant awake since twenty-forty-four, keeping a cold bargain… and for reasons nobody understands, it handed back the wings we lost in twenty-twenty-two.",
        "en_tts": "The Blackwall isn't stone. It's a giant awake since twenty-forty-four, keeping a cold bargain... and for reasons nobody understands, it handed back the wings we lost in twenty-twenty-two.",
    },
    {
        "id": "icarus_a5_s2_alt_whisper",
        "speaker": "alt",
        "es_sub": "Vector de altitud confirmado. Mira bien más allá de las nubes, V… la frontera sigue abierta hacia arriba.",
        "es_tts": "[quietly, resonant] Vector de altitud confirmado. Mira bien más allá de las nubes, Uve... [pause] la frontera sigue abierta hacia arriba.",
        "en_sub": "Altitude vector confirmed. Look carefully beyond the clouds, V… the frontier remains open upward.",
        "en_tts": "[quietly, resonant] Altitude vector confirmed. Look carefully beyond the clouds, V... the frontier remains open upward.",
    },
    {
        "id": "icarus_a5_s2_narrator_finale",
        "speaker": "narrator",
        "es_sub": "Si la inteligencia que guarda la frontera decidió entregarle a un mercenario el secreto para caminar por el aire… queda una sola pregunta flotando sobre las torres de Night City: ¿qué está esperando que veamos desde ahí arriba?",
        "es_tts": "[calmly, atmospheric] Si la inteligencia que guarda la frontera decidió entregarle a un mercenario el secreto para caminar por el aire... [pause] queda una sola pregunta flotando sobre las torres de Night City: ¿qué está esperando que veamos desde ahí arriba?",
        "en_sub": "If the intelligence guarding the border chose to hand a mercenary the secret to walk on air… one question remains drifting above Night City's towers: what is it waiting for us to see from up there?",
        "en_tts": "[calmly, atmospheric] If the intelligence guarding the border chose to hand a mercenary the secret to walk on air... one question remains drifting above Night City's towers: what is it waiting for us to see from up there?",
    },
]


def _find_ffmpeg() -> str:
    ff = shutil.which("ffmpeg")
    if ff:
        return ff
    fallback = Path(r"C:\Users\educa\AppData\Local\Microsoft\WinGet\Links\ffmpeg.EXE")
    if fallback.is_file():
        return str(fallback)
    raise FileNotFoundError("ffmpeg.exe not found on PATH or WinGet Links.")


def _api_post_json(
    api_key: str,
    url: str,
    payload: dict[str, Any],
    accept: str = "application/json",
    timeout: int = 90,
) -> bytes:
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "xi-api-key": api_key,
            "Content-Type": "application/json",
            "Accept": accept,
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return resp.read()
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="replace")[:400]
        raise RuntimeError(f"ElevenLabs HTTP {exc.code} on {url.split('?')[0]}: {body}") from exc


def _list_account_voices_by_name(api_key: str) -> dict[str, str]:
    req = urllib.request.Request(
        "https://api.elevenlabs.io/v1/voices",
        headers={"xi-api-key": api_key, "Accept": "application/json"},
        method="GET",
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        return {
            str(v["name"]): str(v["voice_id"])
            for v in data.get("voices", [])
            if v.get("name") and v.get("voice_id")
        }
    except Exception:
        return {}


def _delete_voice_by_id(api_key: str, voice_id: str) -> bool:
    if not voice_id:
        return False
    req = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/voices/{voice_id}",
        headers={"xi-api-key": api_key, "Accept": "application/json"},
        method="DELETE",
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return 200 <= resp.status < 300
    except Exception:
        return False


def _estimate_f0_hz(ffmpeg_bin: str, audio_path: Path) -> float:
    with tempfile.TemporaryDirectory(prefix="icarus_f0_") as tmp:
        wav_path = Path(tmp) / "probe16k.wav"
        subprocess.run(
            [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(audio_path), "-ar", "16000", "-ac", "1", str(wav_path)],
            check=True,
        )
        with wave.open(str(wav_path), "rb") as wf:
            pcm = np.frombuffer(wf.readframes(wf.getnframes()), dtype=np.int16).astype(np.float64) / 32768.0
    sr = 16000
    win, hop = 640, 160
    min_lag, max_lag = int(sr / 320), int(sr / 75)
    f0s: list[float] = []
    for start in range(0, len(pcm) - win - max_lag, hop):
        seg = pcm[start : start + win] - np.mean(pcm[start : start + win])
        if float(np.sqrt(np.mean(seg * seg))) < 0.025:
            continue
        ea = float(np.sum(seg * seg))
        if ea <= 1e-8:
            continue
        nccf = np.zeros(max_lag + 1)
        for lag in range(min_lag, max_lag + 1):
            b = pcm[start + lag : start + win + lag] - np.mean(pcm[start + lag : start + win + lag])
            denom = float(np.sqrt(ea * np.sum(b * b)))
            if denom > 1e-8:
                nccf[lag] = float(np.sum(seg * b)) / denom
        gmax = float(np.max(nccf[min_lag:]))
        if gmax < 0.55:
            continue
        thresh = 0.94 * gmax
        for lag in range(min_lag + 1, max_lag):
            if nccf[lag] >= thresh and nccf[lag] >= nccf[lag - 1] and nccf[lag] >= nccf[lag + 1]:
                f0s.append(sr / float(lag))
                break
    return round(float(np.median(f0s)), 1) if f0s else 0.0


def audition_salgado_voices(api_key: str, ffmpeg_bin: str) -> None:
    AUDITION_DIR.mkdir(parents=True, exist_ok=True)
    for old_wav in AUDITION_DIR.glob("Salgado_*.wav"):
        old_wav.unlink()

    saved_candidates: dict[str, list[dict[str, Any]]] = {}
    for lang in ("es", "en"):
        spec = VOICE_DESIGN_SPECS["salgado"][lang]
        design_payload = {
            "model_id": VOICE_DESIGN_MODEL_ID,
            "voice_description": spec["voice_description"],
            "text": spec["sample_text"],
            "loudness": 0.45,
            "guidance_scale": 4.2,
        }
        design_raw = _api_post_json(
            api_key,
            "https://api.elevenlabs.io/v1/text-to-voice/design",
            design_payload,
            accept="application/json",
            timeout=90,
        )
        design_resp = json.loads(design_raw.decode("utf-8"))
        previews = [p for p in design_resp.get("previews", []) if p.get("generated_voice_id")]
        if not previews:
            raise RuntimeError(f"Voice design returned no previews for salgado:{lang}")

        lang_entries: list[dict[str, Any]] = []
        with tempfile.TemporaryDirectory(prefix="icarus_aud_") as tmp:
            for idx, prev in enumerate(previews[:3], start=1):
                gen_id = str(prev["generated_voice_id"])
                b64 = prev.get("audio_base_64") or ""
                f0 = 0.0
                wav_name = ""
                if b64:
                    raw_mp3 = Path(tmp) / f"salgado_{lang}_{idx}.mp3"
                    raw_mp3.write_bytes(base64.b64decode(b64))
                    f0 = _estimate_f0_hz(ffmpeg_bin, raw_mp3)
                    wav_name = f"Salgado_{lang.upper()}_Candidata_{idx:02d}_{int(round(f0))}Hz.wav"
                    wav_path = AUDITION_DIR / wav_name
                    subprocess.run(
                        [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(raw_mp3), "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", str(wav_path)],
                        check=True,
                    )
                lang_entries.append({
                    "index": idx,
                    "generated_voice_id": gen_id,
                    "f0_hz": f0,
                    "wav_file": str(AUDITION_DIR / wav_name) if wav_name else "",
                })
                print(f"[AUDITION] salgado:{lang} Candidata {idx:02d} | F0={f0:.1f} Hz | {wav_name}")
        saved_candidates[lang] = lang_entries

    SALGADO_CANDIDATES_JSON.write_text(json.dumps(saved_candidates, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[DONE] Audition WAVs ready in: {AUDITION_DIR}")


def audition_act1_voices(api_key: str, ffmpeg_bin: str) -> None:
    dante_dir = AUDITION_DIR / "Dante_ES"
    narr_dir = AUDITION_DIR / "Narrador_ES"
    for d in (dante_dir, narr_dir):
        d.mkdir(parents=True, exist_ok=True)
        for old_wav in d.glob("*.wav"):
            old_wav.unlink()

    saved: dict[str, Any] = {}
    roles = [
        ("dante", "Dante_ES", dante_dir),
        ("narrator", "Narrador_ES", narr_dir),
    ]
    for role, prefix, out_dir in roles:
        spec = VOICE_DESIGN_SPECS[role]["es"]
        design_payload = {
            "model_id": VOICE_DESIGN_MODEL_ID,
            "voice_description": spec["voice_description"],
            "text": spec["sample_text"],
            "loudness": 0.45,
            "guidance_scale": 4.2,
        }
        design_raw = _api_post_json(
            api_key,
            "https://api.elevenlabs.io/v1/text-to-voice/design",
            design_payload,
            accept="application/json",
            timeout=90,
        )
        design_resp = json.loads(design_raw.decode("utf-8"))
        previews = [p for p in design_resp.get("previews", []) if p.get("generated_voice_id")]
        if not previews:
            raise RuntimeError(f"Voice design returned no previews for {role}:es")

        entries: list[dict[str, Any]] = []
        with tempfile.TemporaryDirectory(prefix=f"icarus_{role}_") as tmp:
            for idx, prev in enumerate(previews[:3], start=1):
                gen_id = str(prev["generated_voice_id"])
                b64 = prev.get("audio_base_64") or ""
                f0 = 0.0
                wav_name = ""
                if b64:
                    raw_mp3 = Path(tmp) / f"{role}_es_{idx}.mp3"
                    raw_mp3.write_bytes(base64.b64decode(b64))
                    f0 = _estimate_f0_hz(ffmpeg_bin, raw_mp3)
                    wav_name = f"{prefix}_Candidata_{idx:02d}_{int(round(f0))}Hz.wav"
                    wav_path = out_dir / wav_name
                    subprocess.run(
                        [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(raw_mp3), "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", str(wav_path)],
                        check=True,
                    )
                entries.append({
                    "index": idx,
                    "generated_voice_id": gen_id,
                    "f0_hz": f0,
                    "wav_file": str(out_dir / wav_name) if wav_name else "",
                })
                print(f"[AUDITION] {role}:es Candidata {idx:02d} | F0={f0:.1f} Hz | {wav_name}")
        saved[role] = {"es": entries}

    ACT1_CANDIDATES_JSON.write_text(json.dumps(saved, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[DONE] Act I Audition WAVs ready in: {AUDITION_DIR}")


def audition_ines_voice(api_key: str, ffmpeg_bin: str) -> None:
    ines_dir = AUDITION_DIR / "Ines_ES"
    ines_dir.mkdir(parents=True, exist_ok=True)
    for old_wav in ines_dir.glob("*.wav"):
        old_wav.unlink()

    spec = VOICE_DESIGN_SPECS["ines"]["es"]
    design_payload = {
        "model_id": VOICE_DESIGN_MODEL_ID,
        "voice_description": spec["voice_description"],
        "text": spec["sample_text"],
        "loudness": 0.45,
        "guidance_scale": 4.2,
    }
    design_raw = _api_post_json(
        api_key,
        "https://api.elevenlabs.io/v1/text-to-voice/design",
        design_payload,
        accept="application/json",
        timeout=90,
    )
    design_resp = json.loads(design_raw.decode("utf-8"))
    previews = [p for p in design_resp.get("previews", []) if p.get("generated_voice_id")]
    if not previews:
        raise RuntimeError("Voice design returned no previews for ines:es")

    entries: list[dict[str, Any]] = []
    with tempfile.TemporaryDirectory(prefix="icarus_ines_") as tmp:
        for idx, prev in enumerate(previews[:3], start=1):
            gen_id = str(prev["generated_voice_id"])
            b64 = prev.get("audio_base_64") or ""
            f0 = 0.0
            wav_name = ""
            if b64:
                raw_mp3 = Path(tmp) / f"ines_es_{idx}.mp3"
                raw_mp3.write_bytes(base64.b64decode(b64))
                f0 = _estimate_f0_hz(ffmpeg_bin, raw_mp3)
                wav_name = f"Ines_ES_Candidata_{idx:02d}_{int(round(f0))}Hz.wav"
                wav_path = ines_dir / wav_name
                subprocess.run(
                    [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(raw_mp3), "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", str(wav_path)],
                    check=True,
                )
            entries.append({
                "index": idx,
                "generated_voice_id": gen_id,
                "f0_hz": f0,
                "wav_file": str(ines_dir / wav_name) if wav_name else "",
            })
            print(f"[AUDITION] ines:es Candidata {idx:02d} | F0={f0:.1f} Hz | {wav_name}")
    ACT2_CANDIDATES_JSON.write_text(json.dumps({"ines": {"es": entries}}, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[DONE] Ines Audition WAVs ready in: {ines_dir}")


def audition_alt_voice(api_key: str, ffmpeg_bin: str) -> None:
    alt_dir = AUDITION_DIR / "Alt_ES"
    alt_dir.mkdir(parents=True, exist_ok=True)
    for old_wav in alt_dir.glob("*.wav"):
        old_wav.unlink()

    spec = VOICE_DESIGN_SPECS["alt"]["es"]
    design_payload = {
        "model_id": VOICE_DESIGN_MODEL_ID,
        "voice_description": spec["voice_description"],
        "text": spec["sample_text"],
        "loudness": 0.45,
        "guidance_scale": 4.2,
    }
    design_raw = _api_post_json(
        api_key,
        "https://api.elevenlabs.io/v1/text-to-voice/design",
        design_payload,
        accept="application/json",
        timeout=90,
    )
    design_resp = json.loads(design_raw.decode("utf-8"))
    previews = [p for p in design_resp.get("previews", []) if p.get("generated_voice_id")]
    if not previews:
        raise RuntimeError("Voice design returned no previews for alt:es")

    entries: list[dict[str, Any]] = []
    with tempfile.TemporaryDirectory(prefix="icarus_alt_") as tmp:
        for idx, prev in enumerate(previews[:3], start=1):
            gen_id = str(prev["generated_voice_id"])
            b64 = prev.get("audio_base_64") or ""
            f0 = 0.0
            wav_name = ""
            if b64:
                raw_mp3 = Path(tmp) / f"alt_es_{idx}.mp3"
                raw_mp3.write_bytes(base64.b64decode(b64))
                f0 = _estimate_f0_hz(ffmpeg_bin, raw_mp3)
                wav_name = f"Alt_ES_Candidata_{idx:02d}_{int(round(f0))}Hz.wav"
                wav_path = alt_dir / wav_name
                subprocess.run(
                    [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(raw_mp3), "-af", ALT_CYBERSPACE_FILTER, "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", str(wav_path)],
                    check=True,
                )
            entries.append({
                "index": idx,
                "generated_voice_id": gen_id,
                "f0_hz": f0,
                "wav_file": str(alt_dir / wav_name) if wav_name else "",
            })
            print(f"[AUDITION] alt:es Candidata {idx:02d} | F0={f0:.1f} Hz | {wav_name}")
    existing: dict[str, Any] = {}
    if ACT2_CANDIDATES_JSON.is_file():
        existing = json.loads(ACT2_CANDIDATES_JSON.read_text(encoding="utf-8"))
    existing["alt"] = {"es": entries}
    ACT2_CANDIDATES_JSON.write_text(json.dumps(existing, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[DONE] Alt Audition WAVs ready in: {alt_dir}")


def commit_alt_selection(api_key: str, alt_idx: int) -> dict[str, dict[str, str]]:
    if not ACT2_CANDIDATES_JSON.is_file():
        raise FileNotFoundError(f"Run --audition-alt first ({ACT2_CANDIDATES_JSON} missing)")
    cands = json.loads(ACT2_CANDIDATES_JSON.read_text(encoding="utf-8"))
    voices_map: dict[str, dict[str, str]] = {}
    if CUSTOM_VOICES_JSON.is_file():
        voices_map = json.loads(CUSTOM_VOICES_JSON.read_text(encoding="utf-8"))
    for role, lang_ids in SEEDED_VOICES.items():
        rm = voices_map.setdefault(role, {})
        for lang, vid in lang_ids.items():
            rm.setdefault(lang, vid)
    existing_by_name = _list_account_voices_by_name(api_key)
    alt_list = cands.get("alt", {}).get("es", [])
    if alt_idx == 99 and alt_list:
        chosen = min(alt_list, key=lambda c: abs(float(c.get("f0_hz") or 220.0) - 162.0))
        alt_idx = int(chosen["index"])
        print(f"[AUTO-PICK] alt:es -> Candidata {alt_idx:02d} (F0={chosen.get('f0_hz')} Hz)")
    _commit_role_candidate(api_key, voices_map, existing_by_name, alt_list, "alt", "es", alt_idx)
    CUSTOM_VOICES_JSON.write_text(json.dumps(voices_map, indent=2, ensure_ascii=False), encoding="utf-8")
    return voices_map


def commit_ines_selection(api_key: str, ines_idx: int) -> dict[str, dict[str, str]]:
    if not ACT2_CANDIDATES_JSON.is_file():
        raise FileNotFoundError(f"Run --audition-ines first ({ACT2_CANDIDATES_JSON} missing)")
    cands = json.loads(ACT2_CANDIDATES_JSON.read_text(encoding="utf-8"))
    voices_map: dict[str, dict[str, str]] = {}
    if CUSTOM_VOICES_JSON.is_file():
        voices_map = json.loads(CUSTOM_VOICES_JSON.read_text(encoding="utf-8"))
    for role, lang_ids in SEEDED_VOICES.items():
        rm = voices_map.setdefault(role, {})
        for lang, vid in lang_ids.items():
            rm.setdefault(lang, vid)
    existing_by_name = _list_account_voices_by_name(api_key)
    ines_list = cands.get("ines", {}).get("es", [])
    if ines_idx == 99 and ines_list:
        # Auto-pick candidate closest to mature contralto target 168 Hz
        chosen = min(ines_list, key=lambda c: abs(float(c.get("f0_hz") or 220.0) - 168.0))
        ines_idx = int(chosen["index"])
        print(f"[AUTO-PICK] ines:es -> Candidata {ines_idx:02d} (F0={chosen.get('f0_hz')} Hz)")
    _commit_role_candidate(api_key, voices_map, existing_by_name, ines_list, "ines", "es", ines_idx)
    CUSTOM_VOICES_JSON.write_text(json.dumps(voices_map, indent=2, ensure_ascii=False), encoding="utf-8")
    return voices_map


def audition_vera_voice(api_key: str, ffmpeg_bin: str) -> None:
    vera_dir = AUDITION_DIR / "Vera_ES"
    vera_dir.mkdir(parents=True, exist_ok=True)
    for old_wav in vera_dir.glob("*.wav"):
        old_wav.unlink()

    spec = VOICE_DESIGN_SPECS["vera"]["es"]
    design_payload = {
        "model_id": VOICE_DESIGN_MODEL_ID,
        "voice_description": spec["voice_description"],
        "text": spec["sample_text"],
        "loudness": 0.48,
        "guidance_scale": 4.4,
    }
    design_raw = _api_post_json(
        api_key,
        "https://api.elevenlabs.io/v1/text-to-voice/design",
        design_payload,
        accept="application/json",
        timeout=90,
    )
    design_resp = json.loads(design_raw.decode("utf-8"))
    previews = [p for p in design_resp.get("previews", []) if p.get("generated_voice_id")]
    if not previews:
        raise RuntimeError("Voice design returned no previews for vera:es")

    entries: list[dict[str, Any]] = []
    with tempfile.TemporaryDirectory(prefix="icarus_vera_") as tmp:
        for idx, prev in enumerate(previews[:3], start=1):
            gen_id = str(prev["generated_voice_id"])
            b64 = prev.get("audio_base_64") or ""
            f0 = 0.0
            wav_name = ""
            if b64:
                raw_mp3 = Path(tmp) / f"vera_es_{idx}.mp3"
                raw_mp3.write_bytes(base64.b64decode(b64))
                f0 = _estimate_f0_hz(ffmpeg_bin, raw_mp3)
                wav_name = f"Vera_ES_Candidata_{idx:02d}_{int(round(f0))}Hz.wav"
                wav_path = vera_dir / wav_name
                subprocess.run(
                    [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(raw_mp3), "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", str(wav_path)],
                    check=True,
                )
            entries.append({
                "index": idx,
                "generated_voice_id": gen_id,
                "f0_hz": f0,
                "wav_file": str(vera_dir / wav_name) if wav_name else "",
            })
            print(f"[AUDITION] vera:es Candidata {idx:02d} | F0={f0:.1f} Hz | {wav_name}")
    ACT4_CANDIDATES_JSON.write_text(json.dumps({"vera": {"es": entries}}, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[DONE] Vera Audition WAVs ready in: {vera_dir}")


def commit_vera_selection(api_key: str, vera_idx: int) -> dict[str, dict[str, str]]:
    if not ACT4_CANDIDATES_JSON.is_file():
        raise FileNotFoundError(f"Run --audition-vera first ({ACT4_CANDIDATES_JSON} missing)")
    cands = json.loads(ACT4_CANDIDATES_JSON.read_text(encoding="utf-8"))
    voices_map: dict[str, dict[str, str]] = {}
    if CUSTOM_VOICES_JSON.is_file():
        voices_map = json.loads(CUSTOM_VOICES_JSON.read_text(encoding="utf-8"))
    for role, lang_ids in SEEDED_VOICES.items():
        rm = voices_map.setdefault(role, {})
        for lang, vid in lang_ids.items():
            rm.setdefault(lang, vid)
    existing_by_name = _list_account_voices_by_name(api_key)
    vera_list = cands.get("vera", {}).get("es", [])
    if vera_idx == 99 and vera_list:
        chosen = min(vera_list, key=lambda c: abs(float(c.get("f0_hz") or 220.0) - 176.0))
        vera_idx = int(chosen["index"])
        print(f"[AUTO-PICK] vera:es -> Candidata {vera_idx:02d} (F0={chosen.get('f0_hz')} Hz)")
    _commit_role_candidate(api_key, voices_map, existing_by_name, vera_list, "vera", "es", vera_idx)
    CUSTOM_VOICES_JSON.write_text(json.dumps(voices_map, indent=2, ensure_ascii=False), encoding="utf-8")
    return voices_map


def design_and_commit_en_cast(api_key: str, ffmpeg_bin: str) -> dict[str, dict[str, str]]:
    voices_map: dict[str, dict[str, str]] = {}
    if CUSTOM_VOICES_JSON.is_file():
        voices_map = json.loads(CUSTOM_VOICES_JSON.read_text(encoding="utf-8"))
    for role, lang_ids in SEEDED_VOICES.items():
        rm = voices_map.setdefault(role, {})
        for lang, vid in lang_ids.items():
            rm.setdefault(lang, vid)

    existing_by_name = _list_account_voices_by_name(api_key)
    saved_cands: dict[str, Any] = {}
    if EN_CAST_CANDIDATES_JSON.is_file():
        saved_cands = json.loads(EN_CAST_CANDIDATES_JSON.read_text(encoding="utf-8"))

    for role in ("dante", "narrator", "ines", "alt", "vera"):
        spec = VOICE_DESIGN_SPECS[role]["en"]
        vname = spec["voice_name"]
        role_map = voices_map.setdefault(role, {})
        if role_map.get("en") and role_map["en"] in existing_by_name.values():
            print(f"[VOICE REUSE] {role}:en ({vname}) -> {role_map['en']}")
            continue
        if vname in existing_by_name:
            role_map["en"] = existing_by_name[vname]
            print(f"[VOICE REUSE] {role}:en ({vname}) -> {role_map['en']}")
            continue

        out_dir = AUDITION_DIR / f"{role.capitalize()}_EN"
        out_dir.mkdir(parents=True, exist_ok=True)
        for old_wav in out_dir.glob("*.wav"):
            old_wav.unlink()

        design_payload = {
            "model_id": VOICE_DESIGN_MODEL_ID,
            "voice_description": spec["voice_description"],
            "text": spec["sample_text"],
            "loudness": 0.48,
            "guidance_scale": 4.4,
        }
        design_raw = _api_post_json(
            api_key,
            "https://api.elevenlabs.io/v1/text-to-voice/design",
            design_payload,
            accept="application/json",
            timeout=90,
        )
        design_resp = json.loads(design_raw.decode("utf-8"))
        previews = [p for p in design_resp.get("previews", []) if p.get("generated_voice_id")]
        if not previews:
            raise RuntimeError(f"Voice design returned no previews for {role}:en")

        entries: list[dict[str, Any]] = []
        with tempfile.TemporaryDirectory(prefix=f"icarus_{role}_en_") as tmp:
            for idx, prev in enumerate(previews[:3], start=1):
                gen_id = str(prev["generated_voice_id"])
                b64 = prev.get("audio_base_64") or ""
                f0 = 0.0
                wav_name = ""
                if b64:
                    raw_mp3 = Path(tmp) / f"{role}_en_{idx}.mp3"
                    raw_mp3.write_bytes(base64.b64decode(b64))
                    f0 = _estimate_f0_hz(ffmpeg_bin, raw_mp3)
                    wav_name = f"{role.capitalize()}_EN_Candidate_{idx:02d}_{int(round(f0))}Hz.wav"
                    wav_path = out_dir / wav_name
                    cmd = [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(raw_mp3)]
                    if role == "alt":
                        cmd.extend(["-af", ALT_CYBERSPACE_FILTER])
                    cmd.extend(["-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", str(wav_path)])
                    subprocess.run(cmd, check=True)
                entries.append({
                    "index": idx,
                    "generated_voice_id": gen_id,
                    "f0_hz": f0,
                    "wav_file": str(out_dir / wav_name) if wav_name else "",
                })
                print(f"[AUDITION] {role}:en Candidate {idx:02d} | F0={f0:.1f} Hz | {wav_name}")

        saved_cands[role] = entries
        EN_CAST_CANDIDATES_JSON.write_text(json.dumps(saved_cands, indent=2, ensure_ascii=False), encoding="utf-8")

        target_f0 = float(spec["f0_band"][1])
        chosen = min(entries, key=lambda c: abs(float(c.get("f0_hz") or target_f0) - target_f0))
        pick_idx = int(chosen["index"])
        print(f"[AUTO-PICK] {role}:en -> Candidate {pick_idx:02d} (F0={chosen.get('f0_hz')} Hz, target={target_f0:.1f} Hz)")
        _commit_role_candidate(api_key, voices_map, existing_by_name, entries, role, "en", pick_idx)
        existing_by_name[vname] = role_map["en"]
        CUSTOM_VOICES_JSON.write_text(json.dumps(voices_map, indent=2, ensure_ascii=False), encoding="utf-8")

    CUSTOM_VOICES_JSON.write_text(json.dumps(voices_map, indent=2, ensure_ascii=False), encoding="utf-8")
    return voices_map


def _commit_role_candidate(
    api_key: str,
    voices_map: dict[str, dict[str, str]],
    existing_by_name: dict[str, str],
    candidates_list: list[dict[str, Any]],
    role: str,
    lang: str,
    idx: int,
) -> None:
    if idx <= 0:
        return
    spec = VOICE_DESIGN_SPECS[role][lang]
    vname = spec["voice_name"]
    role_map = voices_map.setdefault(role, {})
    if role_map.get(lang) and role_map[lang] in existing_by_name.values():
        print(f"[VOICE REUSE] {role}:{lang} ({vname}) -> {role_map[lang]}")
        return
    if vname in existing_by_name:
        role_map[lang] = existing_by_name[vname]
        print(f"[VOICE REUSE] {role}:{lang} ({vname}) -> {role_map[lang]}")
        return

    matches = [c for c in candidates_list if int(c["index"]) == idx]
    if not matches:
        raise KeyError(f"Candidate index {idx} not found for {role}:{lang}")
    gen_id = str(matches[0]["generated_voice_id"])
    create_payload = {
        "voice_name": vname,
        "voice_description": spec["voice_description"],
        "generated_voice_id": gen_id,
        "labels": {"project": "CP2077_ProjectIcarus", "role": role, "language": lang},
    }
    create_raw = _api_post_json(
        api_key,
        "https://api.elevenlabs.io/v1/text-to-voice",
        create_payload,
        accept="application/json",
        timeout=60,
    )
    created = json.loads(create_raw.decode("utf-8"))
    vid = str(created.get("voice_id") or "")
    if not vid:
        raise RuntimeError(f"Voice creation returned no voice_id for {role}:{lang}")
    role_map[lang] = vid
    print(f"[VOICE COMMITTED] {role}:{lang} ({vname}) -> {vid}")


def commit_act1_selection(api_key: str, dante_idx: int, narrator_idx: int) -> dict[str, dict[str, str]]:
    if not ACT1_CANDIDATES_JSON.is_file():
        raise FileNotFoundError(f"Run --audition-act1 first ({ACT1_CANDIDATES_JSON} missing)")
    cands = json.loads(ACT1_CANDIDATES_JSON.read_text(encoding="utf-8"))
    voices_map: dict[str, dict[str, str]] = {}
    if CUSTOM_VOICES_JSON.is_file():
        voices_map = json.loads(CUSTOM_VOICES_JSON.read_text(encoding="utf-8"))
    for role, lang_ids in SEEDED_VOICES.items():
        rm = voices_map.setdefault(role, {})
        for lang, vid in lang_ids.items():
            rm.setdefault(lang, vid)
    existing_by_name = _list_account_voices_by_name(api_key)
    _commit_role_candidate(api_key, voices_map, existing_by_name, cands.get("dante", {}).get("es", []), "dante", "es", dante_idx)
    _commit_role_candidate(api_key, voices_map, existing_by_name, cands.get("narrator", {}).get("es", []), "narrator", "es", narrator_idx)
    CUSTOM_VOICES_JSON.write_text(json.dumps(voices_map, indent=2, ensure_ascii=False), encoding="utf-8")
    return voices_map


def commit_salgado_selection(api_key: str, es_idx: int, en_idx: int) -> dict[str, dict[str, str]]:
    if not SALGADO_CANDIDATES_JSON.is_file():
        raise FileNotFoundError(f"Run --audition-salgado first ({SALGADO_CANDIDATES_JSON} missing)")
    cands = json.loads(SALGADO_CANDIDATES_JSON.read_text(encoding="utf-8"))

    voices_map: dict[str, dict[str, str]] = {}
    if CUSTOM_VOICES_JSON.is_file():
        voices_map = json.loads(CUSTOM_VOICES_JSON.read_text(encoding="utf-8"))
    for role, lang_ids in SEEDED_VOICES.items():
        rm = voices_map.setdefault(role, {})
        for lang, vid in lang_ids.items():
            rm.setdefault(lang, vid)

    salgado_map = voices_map.setdefault("salgado", {})
    existing_by_name = _list_account_voices_by_name(api_key)

    for lang, idx in (("es", es_idx), ("en", en_idx)):
        spec = VOICE_DESIGN_SPECS["salgado"][lang]
        vname = spec["voice_name"]
        # Reuse already-committed account voice if matching name exists and salgado_map already has it
        if salgado_map.get(lang) and salgado_map[lang] in existing_by_name.values():
            print(f"[VOICE REUSE] salgado:{lang} ({vname}) -> {salgado_map[lang]}")
            continue
        if vname in existing_by_name:
            salgado_map[lang] = existing_by_name[vname]
            print(f"[VOICE REUSE] salgado:{lang} ({vname}) -> {salgado_map[lang]}")
            continue

        matches = [c for c in cands.get(lang, []) if int(c["index"]) == idx]
        if not matches:
            raise KeyError(f"Candidate index {idx} not found for salgado:{lang}")
        gen_id = str(matches[0]["generated_voice_id"])
        previous_vid = salgado_map.get(lang, "")
        create_payload = {
            "voice_name": vname,
            "voice_description": spec["voice_description"],
            "generated_voice_id": gen_id,
            "labels": {"project": "CP2077_ProjectIcarus", "role": "salgado", "language": lang},
        }
        try:
            create_raw = _api_post_json(
                api_key,
                "https://api.elevenlabs.io/v1/text-to-voice",
                create_payload,
                accept="application/json",
                timeout=60,
            )
        except RuntimeError as exc:
            if previous_vid and "limit" in str(exc).lower() and _delete_voice_by_id(api_key, previous_vid):
                create_raw = _api_post_json(
                    api_key,
                    "https://api.elevenlabs.io/v1/text-to-voice",
                    create_payload,
                    accept="application/json",
                    timeout=60,
                )
            else:
                raise
        created = json.loads(create_raw.decode("utf-8"))
        vid = str(created.get("voice_id") or "")
        if not vid:
            raise RuntimeError(f"Voice creation returned no voice_id for salgado:{lang}")
        salgado_map[lang] = vid
        print(f"[VOICE COMMITTED] salgado:{lang} ({vname}) -> {vid}")

    CUSTOM_VOICES_JSON.write_text(json.dumps(voices_map, indent=2, ensure_ascii=False), encoding="utf-8")
    return voices_map


def _elevenlabs_tts(
    api_key: str,
    voice_id: str,
    lang: str,
    text: str,
    out_mp3: Path,
    stability: float = 0.5,
) -> None:
    url = f"https://api.elevenlabs.io/v1/text-to-speech/{voice_id}?output_format=mp3_44100_128"
    primary_payload = {
        "text": text,
        "model_id": DEFAULT_MODEL_ID,
        "language_code": lang,
        "voice_settings": {"stability": stability},
    }
    try:
        audio_bytes = _api_post_json(api_key, url, primary_payload, accept="audio/mpeg", timeout=90)
        out_mp3.write_bytes(audio_bytes)
        return
    except Exception as exc:
        print(f"[WARN] {DEFAULT_MODEL_ID} fallback -> {FALLBACK_MODEL_ID} ({exc})")
    fallback_payload = {
        "text": text,
        "model_id": FALLBACK_MODEL_ID,
        "language_code": lang,
        "voice_settings": {
            "stability": 0.36,
            "similarity_boost": 0.80,
            "style": 0.45,
            "use_speaker_boost": True,
        },
    }
    audio_bytes = _api_post_json(api_key, url, fallback_payload, accept="audio/mpeg", timeout=90)
    out_mp3.write_bytes(audio_bytes)


def _trim_pcm_bounds(samples: np.ndarray, sample_rate: int = 44100) -> tuple[int, int]:
    total = int(samples.shape[0])
    if total == 0:
        return 0, 0
    win = max(1, int(0.025 * sample_rate))
    active: list[int] = []
    for idx, start in enumerate(range(0, total, win)):
        chunk = samples[start : start + win]
        if chunk.size == 0:
            continue
        rms = float(np.sqrt(np.mean(chunk * chunk)))
        peak = float(np.max(np.abs(chunk)))
        if rms > 0.006 or peak > 0.020:
            active.append(idx)
    if not active:
        return 0, total
    start_idx = max(0, active[0] * win - int(0.030 * sample_rate))
    end_idx = min(total, min(total, (active[-1] + 1) * win) + int(0.220 * sample_rate))
    return (0, total) if end_idx <= start_idx else (start_idx, end_idx)


def _encode_trimmed_pcm_to_ogg(ffmpeg_bin: str, segment: np.ndarray, dst_ogg: Path, sample_rate: int = 44100) -> None:
    seg = np.array(segment, dtype=np.float32, copy=True)
    fade_in_n = min(int(0.012 * sample_rate), seg.shape[0] // 4)
    fade_out_n = min(int(0.030 * sample_rate), seg.shape[0] // 4)
    if fade_in_n > 1:
        seg[:fade_in_n] *= np.linspace(0.0, 1.0, fade_in_n, dtype=np.float32)
    if fade_out_n > 1:
        seg[-fade_out_n:] *= 0.5 * (1.0 + np.cos(np.linspace(0.0, np.pi, fade_out_n, dtype=np.float32)))
    seg = np.concatenate([seg, np.zeros(int(0.120 * sample_rate), dtype=np.float32)])
    pcm_s16 = np.clip(seg * 32768.0, -32768.0, 32767.0).astype(np.int16)
    dst_ogg.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="icarus_trim_") as tmp:
        tmp_wav = Path(tmp) / "trimmed.wav"
        tmp_ogg = Path(tmp) / "out.ogg"
        with wave.open(str(tmp_wav), "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(sample_rate)
            wf.writeframes(pcm_s16.tobytes())
        subprocess.run(
            [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(tmp_wav), "-ar", str(sample_rate), "-ac", "1", "-c:a", "libvorbis", "-q:a", "6", str(tmp_ogg)],
            check=True,
        )
        tmp_ogg.replace(dst_ogg)


def _convert_to_ogg(ffmpeg_bin: str, src_mp3: Path, dst_ogg: Path, audio_filter: str = CLEAN_VOCAL_FILTER) -> None:
    with tempfile.TemporaryDirectory(prefix="icarus_flt_") as tmp:
        tmp_wav = Path(tmp) / "filtered.wav"
        subprocess.run(
            [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(src_mp3), "-af", audio_filter, "-ar", "44100", "-ac", "1", str(tmp_wav)],
            check=True,
        )
        with wave.open(str(tmp_wav), "rb") as wf:
            pcm = np.frombuffer(wf.readframes(wf.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    s_i, e_i = _trim_pcm_bounds(pcm, 44100)
    _encode_trimmed_pcm_to_ogg(ffmpeg_bin, pcm[s_i:e_i], dst_ogg, 44100)


def _measure_ogg_duration(ffmpeg_bin: str, ogg_path: Path) -> float:
    with tempfile.TemporaryDirectory(prefix="icarus_dur_") as tmp:
        wav_path = Path(tmp) / "probe.wav"
        subprocess.run(
            [ffmpeg_bin, "-y", "-loglevel", "error", "-i", str(ogg_path), "-ar", "44100", "-ac", "1", str(wav_path)],
            check=True,
        )
        with wave.open(str(wav_path), "rb") as wf:
            return round(wf.getnframes() / float(wf.getframerate()), 2)


def _generate_one_tts(
    api_key: str,
    ffmpeg_bin: str,
    voice_id: str,
    lang: str,
    text: str,
    dst_ogg: Path,
    force: bool = False,
    stability: float = 0.5,
    audio_filter: str = CLEAN_VOCAL_FILTER,
) -> tuple[str, float]:
    if not force and dst_ogg.is_file() and dst_ogg.stat().st_size > 1024:
        return dst_ogg.name, _measure_ogg_duration(ffmpeg_bin, dst_ogg)
    with tempfile.TemporaryDirectory(prefix="icarus_tts_") as tmp:
        tmp_mp3 = Path(tmp) / "raw.mp3"
        _elevenlabs_tts(api_key, voice_id, lang, text, tmp_mp3, stability=stability)
        _convert_to_ogg(ffmpeg_bin, tmp_mp3, dst_ogg, audio_filter=audio_filter)
    return dst_ogg.name, _measure_ogg_duration(ffmpeg_bin, dst_ogg)


def write_audioware_yaml() -> None:
    sfx_section = {sid: {"file": f"./audio/sfx/{sid}.ogg"} for sid in EXISTING_SFX_IDS}
    voices_section: dict[str, Any] = {}
    for line in (
        PREAMBLE_LINES
        + ACT1_S1_LINES
        + ACT1_S2_LINES
        + ACT1_S3_LINES
        + ACT2_S1_LINES
        + ACT2_S2_LINES
        + ACT2_S3_LINES
        + ACT3_S1_LINES
        + ACT3_S2_LINES
        + ACT4_S1_LINES
        + ACT4_S2_LINES
        + ACT5_S1_LINES
        + ACT5_S2_LINES
    ):
        lid = line["id"]
        entry: dict[str, Any] = {}
        if line["speaker"] == "v":
            en_fem = f"./audio/en/{lid}_fem.ogg" if (AUDIO_EN_DIR / f"{lid}_fem.ogg").is_file() else f"./audio/es/{lid}_fem.ogg"
            en_male = f"./audio/en/{lid}_male.ogg" if (AUDIO_EN_DIR / f"{lid}_male.ogg").is_file() else f"./audio/es/{lid}_male.ogg"
            for loc in ("es-es", "es-mx", "en-us"):
                if loc in ("es-es", "es-mx"):
                    entry[loc] = {
                        "fem": {"file": f"./audio/es/{lid}_fem.ogg", "subtitle": line["es_sub"]},
                        "male": {"file": f"./audio/es/{lid}_male.ogg", "subtitle": line["es_sub"]},
                    }
                else:
                    entry[loc] = {
                        "fem": {"file": en_fem, "subtitle": line["en_sub"]},
                        "male": {"file": en_male, "subtitle": line["en_sub"]},
                    }
        else:
            en_file = f"./audio/en/{lid}.ogg" if (AUDIO_EN_DIR / f"{lid}.ogg").is_file() else f"./audio/es/{lid}.ogg"
            for loc in ("es-es", "es-mx", "en-us"):
                if loc in ("es-es", "es-mx"):
                    entry[loc] = {"file": f"./audio/es/{lid}.ogg", "subtitle": line["es_sub"]}
                else:
                    entry[loc] = {"file": en_file, "subtitle": line["en_sub"]}
        voices_section[lid] = entry

    manifest = {"version": "1.0.0", "sfx": sfx_section, "voices": voices_section}
    MANIFEST_YAML.parent.mkdir(parents=True, exist_ok=True)
    header = "# Proyecto Ícaro (Project Icarus) — Audioware SFX + Voices (3 Locales Activos: es-es, es-mx, en-us)\n"
    MANIFEST_YAML.write_text(
        header + yaml.safe_dump(manifest, allow_unicode=True, sort_keys=False, width=1000),
        encoding="utf-8",
    )


def generate_lines_audio(
    lines: list[dict[str, str]],
    api_key: str,
    ffmpeg_bin: str,
    voices_map: dict[str, dict[str, str]],
    target_langs: tuple[str, ...] = ("es",),
    force: bool = False,
) -> None:
    for line in lines:
        for key in ("es_tts", "en_tts"):
            if re.search(r"\d", line[key]):
                raise ValueError(f"Raw digit found in {line['id']} ({key}): {line[key]}")

    AUDIO_ES_DIR.mkdir(parents=True, exist_ok=True)
    if "en" in target_langs:
        AUDIO_EN_DIR.mkdir(parents=True, exist_ok=True)

    tasks: list[tuple[str, Any]] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        for line in lines:
            lid = line["id"]
            spk = line["speaker"]
            if spk == "v":
                for gender in ("fem", "male"):
                    v_key = f"v_{gender}"
                    for lang, out_dir in (("en", AUDIO_EN_DIR), ("es", AUDIO_ES_DIR)):
                        if lang not in target_langs:
                            continue
                        dst = out_dir / f"{lid}_{gender}.ogg"
                        fut = pool.submit(_generate_one_tts, api_key, ffmpeg_bin, voices_map[v_key][lang], lang, line[f"{lang}_tts"], dst, force, 0.5)
                        tasks.append((f"{lid}:{lang}:{gender}", fut))
            else:
                for lang, out_dir in (("en", AUDIO_EN_DIR), ("es", AUDIO_ES_DIR)):
                    if lang not in target_langs:
                        continue
                    dst = out_dir / f"{lid}.ogg"
                    if line.get("filter") == "radio_2022":
                        flt = RADIO_2022_FILTER
                    elif spk == "alt":
                        flt = ALT_CYBERSPACE_FILTER
                    else:
                        flt = CLEAN_VOCAL_FILTER
                    fut = pool.submit(_generate_one_tts, api_key, ffmpeg_bin, voices_map[spk][lang], lang, line[f"{lang}_tts"], dst, force, 0.0, flt)
                    tasks.append((f"{lid}:{lang}", fut))

        durations: dict[str, Any] = {"voices": {}}
        if DURATIONS_JSON.is_file():
            durations = json.loads(DURATIONS_JSON.read_text(encoding="utf-8"))
            durations.setdefault("voices", {})
        for tag, fut in tasks:
            _, sec = fut.result()
            parts = tag.split(":")
            lid, lang = parts[0], parts[1]
            entry = durations["voices"].setdefault(lid, {})
            if len(parts) == 3:
                entry[f"{lang}_{parts[2]}"] = sec
            else:
                entry[lang] = sec
            print(f"[OK] {tag} -> {sec:.2f}s")

    for lid, d in durations["voices"].items():
        vals = [float(v) for k, v in d.items() if k != "max"]
        if vals:
            d["max"] = max(vals)

    DURATIONS_JSON.write_text(json.dumps(durations, indent=2, ensure_ascii=False), encoding="utf-8")
    write_audioware_yaml()
    print(f"[DONE] Audio durations -> {DURATIONS_JSON}")
    print(f"[DONE] Audioware YAML  -> {MANIFEST_YAML} ({MANIFEST_YAML.stat().st_size} B)")


def main() -> None:
    parser = argparse.ArgumentParser(description="Project Icarus Voice Design & Audioware tool")
    parser.add_argument("--audition-salgado", action="store_true", help="Generate audition WAVs for Dr. Salgado on Desktop")
    parser.add_argument("--audition-act1", action="store_true", help="Generate ES audition WAVs for Dante and Narrador Noir on Desktop")
    parser.add_argument("--audition-ines", action="store_true", help="Generate ES audition WAVs for Ines Navarro on Desktop")
    parser.add_argument("--audition-alt", action="store_true", help="Generate ES audition WAVs for Alt Cunningham on Desktop")
    parser.add_argument("--audition-vera", action="store_true", help="Generate ES audition WAVs for Vera Lindqvist on Desktop")
    parser.add_argument("--select-salgado-es", type=int, default=0, help="Commit ES candidate index (1..3)")
    parser.add_argument("--select-salgado-en", type=int, default=0, help="Commit EN candidate index (1..3)")
    parser.add_argument("--select-dante-es", type=int, default=0, help="Commit Dante ES candidate index (1..3)")
    parser.add_argument("--select-narrator-es", type=int, default=0, help="Commit Narrator ES candidate index (1..3)")
    parser.add_argument("--select-ines-es", type=int, default=0, help="Commit Ines ES candidate index (1..3 or 99=auto-best)")
    parser.add_argument("--select-alt-es", type=int, default=0, help="Commit Alt ES candidate index (1..3 or 99=auto-best)")
    parser.add_argument("--commit-vera", type=int, default=0, help="Commit Vera ES candidate index (1..3 or 99=auto-best)")
    parser.add_argument("--generate-preamble", action="store_true", help="Synthesize Preamble .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act1-s1", action="store_true", help="Synthesize Act I Scene 1.1 .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act1-s2", action="store_true", help="Synthesize Act I Scene 1.2 .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act1-s3", action="store_true", help="Synthesize Act I Scene 1.3 .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act2-s1", action="store_true", help="Synthesize Act II Scene 2.1 .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act2-s2", action="store_true", help="Synthesize Act II Scene 2.2/2.2B .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act2-s3", action="store_true", help="Synthesize Act II Scene 2.3 .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act3", action="store_true", help="Synthesize Act III Scenes 3.1 & 3.2 .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act4", action="store_true", help="Synthesize Act IV Scenes 4.1 & 4.2 .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--generate-act5", action="store_true", help="Synthesize Act V & Epilogue .ogg files and rebuild ProjectIcarus.yaml")
    parser.add_argument("--design-commit-en-cast", action="store_true", help="Design & commit missing EN voices (Dante, Narrator, Ines, Alt, Vera)")
    parser.add_argument("--generate-all", action="store_true", help="Synthesize all dialogue .ogg files (Preamble..Act V) for target --lang and rebuild YAML")
    parser.add_argument("--lang", choices=["es", "en", "all"], default="es", help="Language scope (default: es first during development)")
    parser.add_argument("--force", action="store_true", help="Force regenerate existing .ogg files")
    args = parser.parse_args()

    target_langs: tuple[str, ...] = ("en", "es") if args.lang == "all" else (args.lang,)

    api_key = cfg.load_env_var("ELEVENLABS_API_KEY")
    if not api_key:
        raise RuntimeError("ELEVENLABS_API_KEY not found via cp2077_config.load_env_var")
    ff = _find_ffmpeg()

    if args.audition_salgado:
        audition_salgado_voices(api_key, ff)
        return
    if args.audition_act1:
        audition_act1_voices(api_key, ff)
        return
    if args.audition_ines:
        audition_ines_voice(api_key, ff)
        return
    if args.audition_alt:
        audition_alt_voice(api_key, ff)
        return
    if args.audition_vera:
        audition_vera_voice(api_key, ff)
        if args.commit_vera <= 0 and not args.generate_act4:
            return

    voices_map: dict[str, dict[str, str]] = {}
    if CUSTOM_VOICES_JSON.is_file():
        voices_map = json.loads(CUSTOM_VOICES_JSON.read_text(encoding="utf-8"))
    for role, lang_ids in SEEDED_VOICES.items():
        rm = voices_map.setdefault(role, {})
        for lang, vid in lang_ids.items():
            rm.setdefault(lang, vid)

    if args.select_salgado_es > 0 or args.select_salgado_en > 0:
        voices_map = commit_salgado_selection(api_key, args.select_salgado_es, args.select_salgado_en)
    if args.select_dante_es > 0 or args.select_narrator_es > 0:
        voices_map = commit_act1_selection(api_key, args.select_dante_es, args.select_narrator_es)
    if args.select_ines_es > 0:
        voices_map = commit_ines_selection(api_key, args.select_ines_es)
    if args.select_alt_es > 0:
        voices_map = commit_alt_selection(api_key, args.select_alt_es)
    if args.commit_vera > 0:
        voices_map = commit_vera_selection(api_key, args.commit_vera)
    if args.design_commit_en_cast:
        voices_map = design_and_commit_en_cast(api_key, ff)

    if args.generate_all:
        for req_role in ("salgado", "dante", "narrator", "ines", "alt", "vera"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        all_lines = (
            PREAMBLE_LINES
            + ACT1_S1_LINES
            + ACT1_S2_LINES
            + ACT1_S3_LINES
            + ACT2_S1_LINES
            + ACT2_S2_LINES
            + ACT2_S3_LINES
            + ACT3_S1_LINES
            + ACT3_S2_LINES
            + ACT4_S1_LINES
            + ACT4_S2_LINES
            + ACT5_S1_LINES
            + ACT5_S2_LINES
        )
        generate_lines_audio(all_lines, api_key, ff, voices_map, target_langs=target_langs, force=args.force)
        return

    if args.generate_preamble:
        if "salgado" not in voices_map or not all(voices_map["salgado"].get(l) for l in target_langs):
            raise RuntimeError("Select Salgado voice first with --select-salgado-es / --select-salgado-en")
        generate_lines_audio(PREAMBLE_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act1_s1:
        for req_role in ("dante", "narrator"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT1_S1_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act1_s2:
        for req_role in ("salgado", "dante"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT1_S2_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act1_s3:
        for req_role in ("dante", "narrator"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT1_S3_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act2_s1:
        for req_role in ("ines", "salgado", "dante", "narrator"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT2_S1_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act2_s2:
        for req_role in ("alt", "ines", "dante", "narrator"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT2_S2_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act2_s3:
        for req_role in ("salgado", "ines", "narrator"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT2_S3_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act3:
        for req_role in ("salgado", "dante", "ines", "narrator"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT3_S1_LINES + ACT3_S2_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act4:
        for req_role in ("vera", "salgado", "narrator"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT4_S1_LINES + ACT4_S2_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)

    if args.generate_act5:
        for req_role in ("salgado", "ines", "dante", "alt", "narrator"):
            if req_role not in voices_map or not all(voices_map[req_role].get(l) for l in target_langs):
                raise RuntimeError(f"Select {req_role} voice first")
        generate_lines_audio(ACT5_S1_LINES + ACT5_S2_LINES, api_key, ff, voices_map, target_langs=target_langs, force=args.force)


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        sys.exit(1)

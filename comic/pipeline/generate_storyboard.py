"""Builds the complete 38-page bilingual ES/EN storyboard JSON for Project Icarus.

Creates comic_storyboard.json covering Preamble through Act V + Epilogue + Back Cover
across 14 non-repeating layouts, clean HUD-free crops, Level B art prompts, and
punchy localized comic balloons.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

COMIC_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(COMIC_DIR))
from comic_engine import validate_storyboard  # noqa: E402


def p(
    frame_id: str,
    ts: float,
    crop: list[float],
    prompt_b: str,
    preset: str = "night_ink",
    balloons: list[dict] | None = None,
    anchor: list[float] | None = None,
    strength_b: float | None = None,
    control_b: float | None = None,
    neg_b: str = "",
) -> dict:
    d: dict = {
        "frame_id": frame_id,
        "ts": ts,
        "crop": crop,
        "prompt_b": prompt_b,
        "preset": preset,
        "balloons": balloons or [],
    }
    if anchor is not None:
        d["anchor"] = anchor
    if strength_b is not None:
        d["strength_b"] = strength_b
    if control_b is not None:
        d["control_b"] = control_b
    if neg_b:
        d["neg_b"] = neg_b
    return d


def sp(
    speaker: str,
    pos: list[float],
    es: str,
    en: str,
    btype: str = "speech",
    tail: list[float] | None = None,
    max_w: float = 0.56,
    font_px: int = 11,
    rot: float = 0,
) -> dict:
    d: dict = {
        "type": btype,
        "speaker": speaker,
        "pos": pos,
        "max_w": max_w,
        "font_px": font_px,
        "text": {"es": es, "en": en},
    }
    if tail is not None:
        d["tail"] = tail
    if rot:
        d["rot"] = rot
    return d


def cap(pos: list[float], es: str, en: str, max_w: float = 0.64, font_px: int = 11) -> dict:
    return {
        "type": "caption",
        "pos": pos,
        "max_w": max_w,
        "font_px": font_px,
        "text": {"es": es, "en": en},
    }


def sfx(pos: list[float], es: str, en: str, font_px: int = 24, rot: float = -7) -> dict:
    return {
        "type": "sfx",
        "pos": pos,
        "max_w": 0.45,
        "font_px": font_px,
        "rot": rot,
        "text": {"es": es, "en": en},
    }


def build_pages() -> list[dict]:
    pages: list[dict] = []

    # P01: FRONT COVER (cover_full_bleed)
    pages.append({
        "id": "p01_cover",
        "layout": "cover_full_bleed",
        "hide_page_num": True,
        "chrome": {
            "kind": "front_cover",
            "issue": {"es": "NÚMERO #01 • NOVELA GRÁFICA", "en": "ISSUE #01 • GRAPHIC NOVEL"},
            "series": {"es": "ARCHIVOS DE NIGHT CITY • 2077", "en": "NIGHT CITY ARCHIVES • 2077"},
            "title": {"es": "PROYECTO ÍCARO", "en": "PROJECT ICARUS"},
            "subtitle": {"es": "EL FANTASMA DE 2022", "en": "THE 2022 GHOST"},
            "tagline": {
                "es": "Hace 55 años, alguien borró el cielo. Esta noche, la baliza volvió a despertar.",
                "en": "55 years ago, someone erased the sky. Tonight, the old beacon woke up.",
            },
        },
        "panels": [
            p(
                "cov_sky_flight", 2923.0, [0.16, 0.06, 0.82, 0.86],
                "cyberpunk lone figure soaring midair between glowing neon skyscrapers at dusk, dramatic ink clouds",
                preset="cover_heroic", anchor=[0.5, 0.45],
            )
        ],
    })

    # P02: CAST DOSSIER (dossier_cast)
    pages.append({
        "id": "p02_dossier",
        "layout": "dossier_cast",
        "page_num": 2,
        "running_head": {"es": "EXPEDIENTE CONFIDENCIAL // 2022–2077", "en": "CLASSIFIED DOSSIER // 2022–2077"},
        "chrome": {
            "kind": "dossier_header",
            "heading": {"es": "DRAMATIS PERSONAE", "en": "DRAMATIS PERSONAE"},
            "subheading": {
                "es": "Su archivo murió con el DataKrash. Su hardware acaba de encenderse.",
                "en": "Their file died in the DataKrash. Their hardware just powered on.",
            },
            "card_labels": [
                {"name": "DR. TOMÁS SALGADO", "role": {"es": "Arquitecto aeroespacial • «Fallecido» en 2022", "en": "Aerospace architect • 'Deceased' 2022"}},
                {"name": "DANTE «RASTRO» MORALES", "role": {"es": "Netrunner • Cazador de frecuencias pre-Krash", "en": "Netrunner • Pre-Krash frequency hunter"}},
                {"name": "INÉS «BRUMA» NAVARRO", "role": {"es": "Ex-agente NetWatch • Pacto de 2044", "en": "Ex-NetWatch liaison • 2044 Blackwall treaty"}},
                {"name": "VERA LINDQVIST", "role": {"es": "Agente Especial NetWatch • Nivel Cero", "en": "NetWatch Special Agent • Level-Zero Ops"}},
            ],
        },
        "panels": [
            p("salgado_portrait", 525.0, [0.32, 0.16, 0.66, 0.80],
              "elderly cyberpunk engineer standing behind illuminated mechanical workbench in underground bunker, intense gaze",
              preset="dialogue_clean", anchor=[0.5, 0.32]),
            p("dante_portrait", 250.0, [0.32, 0.16, 0.68, 0.80],
              "young cyberpunk man wearing dark sunglasses standing in rainy neon pedestrian plaza at night",
              preset="dialogue_clean", anchor=[0.5, 0.30]),
            p("ines_portrait", 1245.0, [0.47, 0.18, 0.72, 0.80],
              "veteran cyberpunk woman netwatch ex-agent standing in rainy neon alley courtyard, serious expression",
              preset="dialogue_clean", anchor=[0.55, 0.30]),
            p("vera_portrait", 2675.0, [0.35, 0.16, 0.65, 0.80],
              "blonde female cyberpunk netwatch special agent in tactical coat standing on skyscraper rooftop overlooking clouds",
              preset="dialogue_clean", anchor=[0.5, 0.30]),
            p("dossier_teaser", 2048.0, [0.16, 0.14, 0.82, 0.82],
              "wide cyberpunk Night City midnight skyline from extreme altitude, tiny glowing streets below",
              preset="flight_vista", anchor=[0.5, 0.5],
              balloons=[cap([0.04, 0.16],
                            "PRÓLOGO — JUNIO DE 2022: cuando el virus R.A.B.I.D.S. quemó el 78,2 % de la Red global, nadie miró arriba.",
                            "PROLOGUE — JUNE 2022: when the R.A.B.I.D.S. swarm burned 78.2% of the Global Net, nobody looked up.",
                            max_w=0.88, font_px=11)]),
        ],
    })

    # P03: PREAMBLE — ENCRYPTED HOLOCALL (chapter_opener_3)
    pages.append({
        "id": "p03_preamble",
        "layout": "chapter_opener_3",
        "page_num": 3,
        "running_head": {"es": "PRÓLOGO — LÍNEA CIFRADA", "en": "PROLOGUE — ENCRYPTED LINE"},
        "chrome": {
            "kind": "act_opener",
            "act": {"es": "PRÓLOGO", "en": "PROLOGUE"},
            "title": {"es": "LA LLAMADA DEL MÁS ALLÁ", "en": "CALL FROM A DEAD CENTURY"},
            "location": {"es": "FRECUENCIA PRE-DATAKRASH // NIGHT CITY", "en": "PRE-DATAKRASH BAND // NIGHT CITY"},
        },
        "panels": [
            p("badlands_night_01", 15.0, [0.15, 0.12, 0.82, 0.82],
              "lonely dark asphalt highway outside Night City at night under neon billboards, moody cyberpunk atmosphere",
              preset="night_ink",
              balloons=[cap([0.04, 0.72],
                            "Un hombre dado por muerto hace 55 años acaba de marcar mi holo por una frecuencia anterior al DataKrash.",
                            "A man dead on paper for 55 years just pinged my holo on a pre-DataKrash band.", max_w=0.80)]),
            p("holo_road_02", 40.0, [0.018, 0.185, 0.115, 0.340],
              "cyberpunk holographic video call portrait of elderly bearded man engineer with cyan digital border lines",
              preset="night_ink",
              balloons=[
                  sp("SALGADO", [0.06, 0.06],
                     "Me llamo Tomás Salgado. Para el censo morí en junio de 2022.",
                     "Name's Tomás Salgado. As far as city records go, I died in June 2022.",
                     btype="holo", tail=[0.42, 0.56], max_w=0.86),
                  sp("V", [0.10, 0.73],
                     "¿Ochenta y un años oculto? ¿Qué despierta tras medio siglo?",
                     "Eighty-one years off the grid? What wakes up after half a century?",
                     tail=[0.50, 0.94], max_w=0.82),
              ]),
            p("holo_road_03", 70.0, [0.18, 0.12, 0.82, 0.82],
              "cyberpunk dark city outskirts highway under giant glowing neon arches at midnight",
              preset="night_ink",
              balloons=[
                  sp("SALGADO", [0.06, 0.08],
                     "Un implante de vuelo libre sin turbinas. Su firmware quedó tras el Muro Negro... hasta hoy.",
                     "A silent free-flight implant. Its firmware stayed trapped behind the Blackwall... until tonight.",
                     btype="holo", max_w=0.86),
                  sp("SALGADO", [0.10, 0.68],
                     "Reúnete con mi enlace, Dante Morales, en la plazoleta del Centro.",
                     "Meet my netrunner, Dante Morales, at the City Center plaza.",
                     btype="holo", max_w=0.82),
              ]),
        ],
    })

    # P04: ACT I SCENE 1.1 — CITY CENTER PLAZA & DANTE (dialogue_5_top_wide)
    pages.append({
        "id": "p04_dante_plaza",
        "layout": "dialogue_5_top_wide",
        "page_num": 4,
        "running_head": {"es": "ACTO I // LA BALIZA FANTASMA", "en": "ACT I // THE 2022 BEACON"},
        "panels": [
            p("plaza_establish", 205.0, [0.16, 0.08, 0.77, 0.82],
              "rainy neon cyberpunk pedestrian plaza with glowing signs and glass stairs at midnight",
              preset="night_ink",
              balloons=[cap([0.03, 0.06],
                            "ACTO I — ESCENA 1.1: En las peceras vigiladas de la CitiNet de 2077, casi nadie recuerda la Vieja Red abierta.",
                            "ACT I — SCENE 1.1: Inside Night City's watched CitiNet fishbowls, almost nobody remembers the Open Net.",
                            max_w=0.82)]),
            p("plaza_dragon", 295.0, [0.18, 0.08, 0.80, 0.83],
              "cyberpunk lone figure standing on wet city plaza beneath giant glowing cyan hologram sky",
              preset="night_ink",
              balloons=[sp("DANTE", [0.05, 0.08],
                           "Tres días repitiendo un apretón de manos de 2021. El remitente es un ingeniero fantasma.",
                           "Three days looping a 2021 handshake. Sender's a ghost from the Fourth Corp War.",
                           tail=[0.46, 0.60], max_w=0.86)]),
            p("plaza_dante_1", 240.0, [0.30, 0.16, 0.68, 0.82],
              "young cyberpunk man leaning on stone counter in rainy plaza under neon glow",
              preset="dialogue_clean", anchor=[0.5, 0.35],
              balloons=[sp("V", [0.06, 0.08],
                           "¿Para qué necesitas un mercenario si solo es un viejo ingeniero?",
                           "Why hire a merc if he's just some antique engineer?",
                           tail=[0.5, 0.88], max_w=0.84)]),
            p("plaza_dante_2", 250.0, [0.32, 0.16, 0.68, 0.82],
              "young cyberpunk man wearing dark sunglasses in moody blue city plaza glow",
              preset="dialogue_clean", anchor=[0.5, 0.32],
              balloons=[sp("DANTE", [0.06, 0.06],
                           "Hablaba de un módulo gravimétrico neuronal para volar sin vehículos. Si es real al 10 %, matarán por esa señal.",
                           "A neural gravimetric flight implant. Even if it's 10% real, corps will kill for that ping.",
                           tail=[0.5, 0.42], max_w=0.88)]),
            p("plaza_dante_3", 315.0, [0.22, 0.10, 0.78, 0.83],
              "cyberpunk pedestrian bridge glowing cyan holographic creatures overhead at night",
              preset="night_ink",
              balloons=[
                  sp("V", [0.05, 0.08],
                     "Veamos qué esconde en el sótano. Guíame, Dante.",
                     "Let's see what he's hiding down there. Lead the way.", tail=[0.25, 0.85], max_w=0.68),
                  sp("DANTE", [0.26, 0.64],
                     "Rumbo a Arroyo. Mantén el hierro a mano.",
                     "Sending Arroyo workshop ping. Keep your iron handy.", tail=[0.52, 0.56], max_w=0.68),
              ]),
        ],
    })

    # P05: MOTORCYCLE RIDE TO ARROYO (action_diagonal_4)
    pages.append({
        "id": "p05_ride_arroyo",
        "layout": "action_diagonal_4",
        "page_num": 5,
        "running_head": {"es": "ACTO I // RUMBO A ARROYO", "en": "ACT I // ROAD TO ARROYO"},
        "panels": [
            p("ride_01", 442.0, [0.16, 0.14, 0.77, 0.83],
              "cyberpunk motorcycle speeding down wet neon highway under industrial pipes at night, motion blur",
              preset="action_high",
              balloons=[cap([0.04, 0.10],
                            "ARROYO — DISTRITO INDUSTRIAL DE SANTO DOMINGO.",
                            "ARROYO — SANTO DOMINGO INDUSTRIAL SECTOR.", max_w=0.58),
                        sfx([0.64, 0.14], "BRRRMM!", "VROOOOM!", font_px=24, rot=-8)]),
            p("ride_02", 454.0, [0.24, 0.16, 0.74, 0.83],
              "white cyberpunk sport bike leaning sharp turn on dark wet urban street, taillight trails",
              preset="action_high",
              balloons=[sp("V", [0.08, 0.10],
                           "En 2021 saltabas de Tokio a Londres en un parpadeo...",
                           "In 2021 you jumped Tokyo to London in a blink...", max_w=0.78)]),
            p("ride_03", 466.0, [0.26, 0.16, 0.72, 0.83],
              "cyberpunk motorcyclist slicing down glowing rain-slicked avenue toward factory towers",
              preset="action_high",
              balloons=[sp("V", [0.08, 0.64],
                           "...hasta que Rache Bartmoss incendió el océano entero.",
                           "...until Rache Bartmoss set the whole ocean on fire.", max_w=0.78)]),
            p("ride_04", 472.0, [0.18, 0.14, 0.77, 0.83],
              "white cyberpunk bike drifting past yellow industrial hazard stripes toward dark warehouse yard",
              preset="action_high",
              balloons=[sfx([0.06, 0.14], "SKRRRRRT!", "SKRRRRT!", font_px=25, rot=-5),
                        cap([0.36, 0.72],
                            "Una trampilla oculta bajo chatarra oxidada. Ninguna antena traspasa el blindaje Faraday.",
                            "A hatch buried under rusted scrap. Zero wireless antennas pierce the Faraday cage.", max_w=0.60)]),
        ],
    })

    # P06: ACT I SCENE 1.2 — SALGADO'S BUNKER (chapter_opener_3)
    pages.append({
        "id": "p06_salgado_bunker",
        "layout": "chapter_opener_3",
        "page_num": 6,
        "running_head": {"es": "ACTO I // EL CHASIS MUDO", "en": "ACT I // THE MUTE CHASSIS"},
        "chrome": {
            "kind": "act_opener",
            "act": {"es": "ESCENA 1.2", "en": "SCENE 1.2"},
            "title": {"es": "EL TALLER DE FARADAY", "en": "THE FARADAY WORKSHOP"},
            "location": {"es": "BÚNKER SUBTERRÁNEO // ARROYO", "en": "UNDERGROUND BUNKER // ARROYO"},
        },
        "panels": [
            p("ws_enter", 515.0, [0.16, 0.12, 0.80, 0.83],
              "warm amber-lit underground cyberpunk workshop, elderly engineer standing behind glowing cyan prototype chest",
              preset="dialogue_clean", anchor=[0.5, 0.40],
              balloons=[sp("SALGADO", [0.06, 0.73],
                           "Cerrad la puerta metálica. No temo a las bandas, sino a cualquier antena cercana.",
                           "Shut the metal door. I don't fear street gangs—only any antenna passing too close.",
                           tail=[0.48, 0.44], max_w=0.84)]),
            p("ws_chassis", 540.0, [0.22, 0.14, 0.78, 0.83],
              "elderly engineer and young man in suit flanking glowing blue cybernetic chassis box inside dim amber workshop",
              preset="dialogue_clean",
              balloons=[sp("V", [0.05, 0.06],
                           "Un implante del Sistema Nervioso. No parece stock de matasanos.",
                           "Nervous System chrome. Looks nothing like ripperdoc stock.",
                           tail=[0.20, 0.88], max_w=0.84)]),
            p("ws_explains", 565.0, [0.26, 0.16, 0.74, 0.83],
              "elderly scientist in dark vest beside netrunner in dim yellow bunker pointing toward high-tech case",
              preset="dialogue_clean",
              balloons=[sp("SALGADO", [0.06, 0.08],
                           "Campo antigravedad silencioso directo al córtex motor. Así volábamos en mayo de 2022.",
                           "Silent antigravity wired straight to the motor cortex. That's how we flew in May 2022.",
                           tail=[0.42, 0.40], max_w=0.88)]),
        ],
    })

    # P07: BARTMOSS FLASHBACK EXPLANATION (dialogue_5_mid_wide)
    pages.append({
        "id": "p07_bartmoss_lore",
        "layout": "dialogue_5_mid_wide",
        "page_num": 7,
        "running_head": {"es": "ACTO I // JUNIO DE 2022", "en": "ACT I // JUNE 2022"},
        "panels": [
            p("ws_reprog", 570.0, [0.28, 0.16, 0.62, 0.78],
              "elderly cyberpunk engineer thoughtful expression inside warm bunker lighting",
              preset="dialogue_clean",
              balloons=[sp("V", [0.06, 0.06],
                           "¿Por qué nadie reescribió el firmware en cinco décadas?",
                           "Why has nobody rewritten the firmware in fifty years?", max_w=0.86)]),
            p("ws_cortex", 605.0, [0.30, 0.16, 0.68, 0.78],
              "elderly scientist intense expression beside technological case inside dimly lit workshop",
              preset="dialogue_clean",
              balloons=[sp("SALGADO", [0.06, 0.06],
                           "En gravedad cero el oído interno entra en pánico en dos segundos. Perdimos diez años de matemáticas y dos colegas.",
                           "Under zero-g your inner ear panics in two seconds. We lost ten years of math and two friends.",
                           tail=[0.46, 0.36], max_w=0.88)]),
            p("ws_orbital_wide", 655.0, [0.22, 0.14, 0.78, 0.83],
              "elderly cyberpunk engineer raising right arm dramatically while explaining catastrophe in dimly lit lab",
              preset="dialogue_clean",
              balloons=[
                  sp("DANTE", [0.04, 0.08],
                     "¿Qué pasó de verdad con Bartmoss en junio del 22?",
                     "What really happened with Bartmoss in June '22?", tail=[0.66, 0.42], max_w=0.45),
                  sp("SALGADO", [0.42, 0.08],
                     "Yo vi arder las terminales a las tres de la madrugada. Arasaka lanzó un ataque cinético orbital sobre su arcón criogénico.",
                     "I watched our terminals melt at 3 AM. Arasaka dropped an orbital kinetic strike onto his freezer.",
                     tail=[0.36, 0.42], max_w=0.54),
              ]),
            p("ws_rabids", 685.0, [0.28, 0.16, 0.70, 0.83],
              "cyberpunk scientist gesturing while young companion listens beside glowing blueprint crate",
              preset="dialogue_clean",
              balloons=[sp("SALGADO", [0.05, 0.08],
                           "Su pulso activó los R.A.B.I.D.S.: infectaron el 78,2 % de la Red. Ícaro quedó atrapado dentro.",
                           "His flatline loosed the R.A.B.I.D.S.—78.2% of the Net burned. Icarus stayed trapped inside.",
                           tail=[0.38, 0.42], max_w=0.88)]),
            p("ws_lead", 695.0, [0.36, 0.16, 0.76, 0.83],
              "young man standing thoughtfully in amber bunker next to metallic prototype chest",
              preset="dialogue_clean",
              balloons=[sp("SALGADO", [0.06, 0.08],
                           "Un hangar olvidado recibió corriente en la periferia. Traed el disco óptico de 2022.",
                           "An outskirts relay yard got power back. Fetch that physical 2022 optical disc.",
                           max_w=0.88)]),
        ],
    })

    # P08: ACT I SCENE 1.3 — OUTSKIRTS ARCHIVE BRIEFING (asymmetric_4_hero_left)
    pages.append({
        "id": "p08_archive_sitrep",
        "layout": "asymmetric_4_hero_left",
        "page_num": 8,
        "running_head": {"es": "ACTO I // PERIFERIA SUR", "en": "ACT I // SOUTHERN OUTSKIRTS"},
        "panels": [
            p("arch_scope_wait", 923.0, [0.22, 0.10, 0.72, 0.84],
              "cyberpunk sniper rifle barrel aimed across dusty dark industrial yard toward young man lookout at dusk",
              preset="night_ink",
              balloons=[
                  cap([0.04, 0.05],
                      "ESCENA 1.3 — PERIFERIA SUR. Un antiguo hangar aeroespacial de contratistas.",
                      "SCENE 1.3 — SOUTHERN OUTSKIRTS. An abandoned 2022 aerospace contractor bay.", max_w=0.90),
                  sp("V", [0.06, 0.76],
                     "Polvo industrial, cerraduras oxidadas... y carroñeros armados.",
                     "Industrial dust, rusted locks... and armed scavengers.", tail=[0.40, 0.65], max_w=0.86),
              ]),
            p("arch_dante_1", 935.0, [0.32, 0.16, 0.68, 0.80],
              "young cyberpunk man wearing dark jacket and glasses standing outside dark rusted fence at twilight",
              preset="dialogue_clean",
              balloons=[sp("DANTE", [0.06, 0.06],
                           "Patrullas de carroñeros y drones vigilando el patio.",
                           "Scavs and patrol drones locking down the yard.", tail=[0.5, 0.35], max_w=0.86)]),
            p("arch_dante_2", 951.0, [0.30, 0.16, 0.68, 0.80],
              "netrunner pointing quietly toward shadowy industrial warehouse",
              preset="dialogue_clean",
              balloons=[sp("V", [0.06, 0.62],
                           "Mantén la cabeza baja hasta mi primer disparo.",
                           "Stay low until I take the first shot.", max_w=0.86)]),
            p("arch_scan", 959.0, [0.16, 0.10, 0.82, 0.83],
              "tactical night green cybernetic optic scan over scavenger yard with glowing red security targets",
              preset="action_high",
              balloons=[
                  sp("DANTE", [0.04, 0.08],
                     "Tú marcas el ritmo. En cuanto entres, cubro tus flancos.",
                     "You set the pace. Moment you breach, I've got your back.", max_w=0.58),
                  sfx([0.68, 0.14], "BEEP—SCAN!", "PING—LOCK!", font_px=21, rot=-4),
              ]),
        ],
    })

    # P09: SCAVENGER YARD & KENDACHI WAREHOUSE ASSAULT (action_diagonal_4)
    pages.append({
        "id": "p09_archive_assault",
        "layout": "action_diagonal_4",
        "page_num": 9,
        "running_head": {"es": "ACTO I // ASALTO AL HANGAR", "en": "ACT I // HANGAR BREACH"},
        "panels": [
            p("arch_yard_01", 963.0, [0.16, 0.12, 0.77, 0.83],
              "first-person cyberpunk firefight in dark floodlit warehouse courtyard under red warning lights",
              preset="action_high",
              balloons=[sfx([0.62, 0.15], "¡RATATAT!", "BLAM-BLAM!", font_px=25, rot=-8)]),
            p("arch_kendachi", 999.0, [0.18, 0.12, 0.80, 0.82],
              "dimly lit industrial interior labeled KENDACHI with shadowed gunman slipping past cargo crates",
              preset="action_high",
              balloons=[cap([0.06, 0.12], "NAVE INTERIOR KENDACHI", "KENDACHI BAY INTERIOR", max_w=0.72)]),
            p("arch_drone_hit", 1007.0, [0.18, 0.12, 0.82, 0.82],
              "purple sparks erupting across shadowy industrial hangar floor during cyberpunk gunfight",
              preset="action_high",
              balloons=[sfx([0.45, 0.15], "¡KRAKK!", "ZZZAP!", font_px=24, rot=6)]),
            p("arch_boom", 1011.0, [0.18, 0.12, 0.77, 0.82],
              "bright orange fireball explosion lighting up dark cybernetic hangar ceiling",
              preset="action_high",
              balloons=[
                  sfx([0.55, 0.14], "¡BOOOM!!", "KABOOM!!", font_px=28, rot=-6),
                  sp("DANTE", [0.06, 0.72],
                     "¡Drones abatidos! ¡La puerta de la bóveda es nuestra!",
                     "Drones down! Vault door is wide open!", max_w=0.58),
              ]),
        ],
    })

    # P10: ARCHIVE VAULT & 2022 OPTICAL DISC (grid_4_classic)
    pages.append({
        "id": "p10_archive_vault",
        "layout": "grid_4_classic",
        "page_num": 10,
        "running_head": {"es": "ACTO I // BÓVEDA DE 2022", "en": "ACT I // THE 2022 VAULT"},
        "panels": [
            p("vault_open", 1019.0, [0.16, 0.10, 0.82, 0.83],
              "open cybernetic data vault glowing intense electric cyan inside shadowy hangar",
              preset="night_ink",
              balloons=[
                  sfx([0.52, 0.08], "CLACK-ZZZT!", "CLACK-WHIRR!", font_px=19, rot=-4),
                  cap([0.05, 0.78], "La bóveda acorazada seguía intacta bajo el polvo.", "Armored 2022 vault untouched beneath the dust.", max_w=0.86),
              ]),
            p("vault_dante_1", 1027.0, [0.28, 0.14, 0.72, 0.82],
              "young cyberpunk man standing beside glowing cyan mainframe terminal inspecting recovered optical disc",
              preset="dialogue_clean",
              balloons=[sp("DANTE", [0.06, 0.06],
                           "¡Bingo! Disco óptico frío de triple capa. Cero daño electromagnético.",
                           "Bingo! Cold triple-layer optical disc. Zero EMP scarring.",
                           tail=[0.46, 0.36], max_w=0.88)]),
            p("vault_dante_2", 1047.0, [0.28, 0.14, 0.72, 0.82],
              "netrunner checking telemetry logs bathed in eerie cyan terminal glow",
              preset="dialogue_clean",
              balloons=[sp("DANTE", [0.06, 0.06],
                           "El firmware no está aquí, pero su ruta apunta a un nodo costero sellado en 2044.",
                           "Firmware isn't here, just a routing log to a coastal node NetWatch bricked in 2044.",
                           tail=[0.46, 0.36], max_w=0.88)]),
            p("vault_dante_3", 1059.0, [0.28, 0.14, 0.72, 0.82],
              "young netrunner clasping hands smiling faintly beside blue server rack",
              preset="dialogue_clean",
              balloons=[
                  sp("V", [0.05, 0.06],
                     "¿Eso suena a llamar a la puerta del Muro Negro?",
                     "Sounds like knocking on the Blackwall's door.", max_w=0.88),
                  sp("DANTE", [0.06, 0.72],
                     "Salgado conoce a una persona que estaba dentro cuando lo levantaron.",
                     "Salgado knows one person who helped lock it from the inside.", tail=[0.45, 0.56], max_w=0.88),
              ]),
        ],
    })

    # P11: ACT II DAWN & RIDE TO WELLSPRINGS (cinema_widescreen_3)
    pages.append({
        "id": "p11_dawn_wellsprings",
        "layout": "cinema_widescreen_3",
        "page_num": 11,
        "running_head": {"es": "ACTO II // EL PACTO DE 2044", "en": "ACT II // THE 2044 PACT"},
        "panels": [
            p("dawn_visor_1", 1126.0, [0.16, 0.14, 0.82, 0.82],
              "bright overcast morning sun breaking behind towering Night City corporate megabuildings",
              preset="flight_vista",
              balloons=[cap([0.04, 0.12],
                            "AMANECER EN NIGHT CITY — 48 HORAS DESPUÉS DE LA LLAMADA.",
                            "DAWN OVER NIGHT CITY — 48 HOURS AFTER THE CALL.", max_w=0.66)]),
            p("dawn_palm", 1132.0, [0.16, 0.10, 0.82, 0.82],
              "dark palm tree silhouettes against dramatic cyberpunk skyscrapers laced with red neon trim",
              preset="night_ink",
              balloons=[cap([0.04, 0.70],
                            "Si 2022 fue el año del incendio, los cuarenta fueron la década del muro de contención.",
                            "If 2022 was the year of fire, the forties were the decade of the containment wall.", max_w=0.84)]),
            p("ride_wellsprings", 1174.0, [0.16, 0.14, 0.82, 0.82],
              "wet red-and-grey Night City asphalt street shimmering at dawn in quiet residential district",
              preset="night_ink",
              balloons=[cap([0.04, 0.12],
                            "WELLSPRINGS — UN PATIO OCULTO LEJOS DE LOS RASTREADORES DE NETWATCH.",
                            "WELLSPRINGS — A QUIET COURTYARD OFF NETWATCH GRID SWEEPS.", max_w=0.72)]),
        ],
    })

    # P12: ACT II SCENE 2.1 — INÉS COURTYARD (chapter_opener_3)
    pages.append({
        "id": "p12_ines_intro",
        "layout": "chapter_opener_3",
        "page_num": 12,
        "running_head": {"es": "ACTO II // INÉS «BRUMA» NAVARRO", "en": "ACT II // INÉS NAVARRO"},
        "chrome": {
            "kind": "act_opener",
            "act": {"es": "ACTO II • ESCENA 2.1", "en": "ACT II • SCENE 2.1"},
            "title": {"es": "EL PACTO DE 2044", "en": "THE 2044 PACT"},
            "location": {"es": "PATIO INTERIOR // WELLSPRINGS", "en": "BACK COURTYARD // WELLSPRINGS"},
        },
        "panels": [
            p("ines_alley", 1215.0, [0.16, 0.10, 0.82, 0.83],
              "rainy neon-lit cyberpunk courtyard corridor reflecting glowing shopfront glass panels",
              preset="night_ink"),
            p("ines_standoff", 1235.0, [0.22, 0.14, 0.78, 0.82],
              "three figures standing tense circle in wet neon-lit cyberpunk courtyard at dusk",
              preset="dialogue_clean",
              balloons=[sp("INES", [0.05, 0.06],
                           "Cinco años sin llamarme, Tomás, y apareces con un cromo andante.",
                           "Five years silent, Tomás, and you show up with a chromed merc.",
                           tail=[0.66, 0.42], max_w=0.88)]),
            p("ines_salgado", 1245.0, [0.22, 0.14, 0.78, 0.82],
              "veteran female agent facing old engineer and netrunner in dim rain-soaked courtyard",
              preset="dialogue_clean",
              balloons=[sp("SALGADO", [0.05, 0.06],
                           "Tenemos el disco óptico hacia el nodo de 2044. Tú sabes dónde dejasteis la válvula.",
                           "We hold the disc to the '44 border node. You know where you left the relief valve.",
                           tail=[0.46, 0.42], max_w=0.88)]),
        ],
    })

    # P13: TRUTH OF THE BLACKWALL PACT (dialogue_5_bot_wide)
    pages.append({
        "id": "p13_blackwall_truth",
        "layout": "dialogue_5_bot_wide",
        "page_num": 13,
        "running_head": {"es": "ACTO II // LA BOLSA SOBRE LA VENTANA", "en": "ACT II // THE GARBAGE BAG"},
        "panels": [
            p("ines_p1", 1270.0, [0.38, 0.16, 0.76, 0.82],
              "veteran cyberpunk woman netwatch ex-officer crossing arms, cynical grimace",
              preset="dialogue_clean",
              balloons=[sp("V", [0.05, 0.06],
                           "¿No levantasteis una muralla digital eterna?",
                           "Didn't NetWatch build an eternal digital fortress?", max_w=0.86)]),
            p("ines_p2", 1295.0, [0.46, 0.16, 0.72, 0.82],
              "closeup female ex-netwatch agent explaining dark truth in rain courtyard",
              preset="dialogue_clean",
              balloons=[sp("INES", [0.06, 0.06],
                           "Es una bolsa de basura pegada con cinta aislante sobre una ventana rota.",
                           "It's an open garbage bag taped over a broken window.",
                           tail=[0.48, 0.40], max_w=0.88)]),
            p("ines_p3", 1310.0, [0.26, 0.16, 0.64, 0.82],
              "young netrunner and old engineer listening grimly in rainy courtyard",
              preset="dialogue_clean",
              balloons=[sp("INES", [0.05, 0.06],
                           "Pactamos con fantasmas como Alt Cunningham y las Transcendentals. Necesitan electricidad y cables intactos.",
                           "We dealt with ghosts like Alt Cunningham and Transcendentals. They need power grids and cables.",
                           max_w=0.90)]),
            p("ines_p4", 1340.0, [0.24, 0.16, 0.62, 0.82],
              "young netrunner speaking earnestly in wet alley",
              preset="dialogue_clean",
              balloons=[sp("DANTE", [0.05, 0.08],
                           "No vamos a romper la ventana. Solo sacamos el archivo de vuelo.",
                           "We aren't smashing the window—just pulling one flight file.",
                           tail=[0.35, 0.44], max_w=0.86)]),
            p("ines_p5", 1355.0, [0.18, 0.12, 0.80, 0.83],
              "wide cyberpunk courtyard dialogue between three conspirators beside parked car at night",
              preset="dialogue_clean",
              balloons=[sp("INES", [0.06, 0.08],
                           "Hay una subestación sellada de 2044 en Arroyo Sur. Si algo responde al otro lado... corto el cable aunque os fría. ¿Trato?",
                           "There's a sealed 2044 quarantine substation in Arroyo South. If anything answers back, I pull the plug. Deal?",
                           tail=[0.60, 0.46], max_w=0.72)]),
        ],
    })

    # P14: ACT II SCENE 2.2 — THE QUARANTINE SUBSTATION BREACH (asymmetric_4_hero_right)
    pages.append({
        "id": "p14_substation_breach",
        "layout": "asymmetric_4_hero_right",
        "page_num": 14,
        "running_head": {"es": "ACTO II // SUBESTACIÓN DE ARROYO SUR", "en": "ACT II // ARROYO SUBSTATION"},
        "panels": [
            p("sub_open", 1540.0, [0.16, 0.12, 0.80, 0.83],
              "abandoned cyberpunk power substation glowing white console screen with Ines and Dante inside dark brick bay",
              preset="night_ink",
              balloons=[
                  cap([0.04, 0.08], "ESCENA 2.2 — PUENTE FÍSICO DE 2044.", "SCENE 2.2 — 2044 PHYSICAL ISOLATION BRIDGE.", max_w=0.58),
                  sp("INES", [0.46, 0.10],
                     "Ventana abierta. ¡Ícaro está intacto... demasiado intacto tras 55 años!",
                     "Window's open. Icarus core is intact—too intact after 55 years!", max_w=0.48),
              ]),
            p("sub_spike_1", 1550.0, [0.34, 0.14, 0.78, 0.83],
              "glowing bright terminal light illuminating netrunner hunched over emergency console",
              preset="blackwall_red",
              balloons=[sp("DANTE", [0.06, 0.08],
                           "Descargando... ¡Mierda! ¡El ICE no nos bloquea: está escaneando el implante de V!",
                           "Pulling... Shit! ICE isn't blocking—it's scanning V's chrome!", max_w=0.88)]),
            p("sub_spike_2", 1555.0, [0.22, 0.14, 0.78, 0.82],
              "digital red static glitch tearing dark substation cables as neural flatline hits",
              preset="blackwall_red",
              balloons=[sfx([0.12, 0.14], "¡ZZZZT—FLATLINE!", "ZZZT—FLATLINE!", font_px=20, rot=-5)]),
            p("sub_alt_emerge", 1565.0, [0.26, 0.10, 0.74, 0.84],
              "crimson digital silhouette of female AI emerging out of pitch black digital frost and neon particles",
              preset="blackwall_red",
              balloons=[cap([0.06, 0.74],
                            "En el reloj físico solo pasarán cuatro segundos. Entre dos latidos, algo detuvo la sentencia de muerte.",
                            "Four physical seconds on the clock. Between two heartbeats, something froze the firewall's kill switch.",
                            max_w=0.88)]),
        ],
    })

    # P15: SPLASH — ALT CUNNINGHAM AT THE THRESHOLD (splash_full)
    pages.append({
        "id": "p15_splash_blackwall",
        "layout": "splash_full",
        "page_num": 15,
        "running_head": {"es": "UMBRAL DEL MURO NEGRO // 00:04,00", "en": "BLACKWALL THRESHOLD // 00:04.00"},
        "panels": [
            p("alt_splash", 1605.0, [0.20, 0.06, 0.80, 0.86],
              "epic comic splash page glowing blood-red holographic ghost woman Alt Cunningham gesturing amidst black digital abyss",
              preset="blackwall_red", anchor=[0.5, 0.35],
              balloons=[
                  cap([0.05, 0.05],
                      "UMBRAL DEL MURO NEGRO — TIEMPO FÍSICO DETENIDO EN 00:04,00.",
                      "BLACKWALL THRESHOLD — PHYSICAL CLOCK FROZEN AT 00:04.00.", max_w=0.64, font_px=13),
                  sp("ALT", [0.40, 0.24],
                     "No luches contra la corriente, mercenario. El centinela tenía doce milisegundos para calcinar tus sinapsis.",
                     "Do not fight the current, mercenary. The sentinel needed twelve milliseconds to fry your synapses.",
                     btype="blackwall", tail=[0.48, 0.44], max_w=0.52, font_px=13),
                  sp("ALT", [0.06, 0.78],
                     "Retuve su pulso usando la llave que firmó Inés Navarro en 2044.",
                     "I held its pulse on the courtesy key Inés Navarro signed in 2044.",
                     btype="blackwall", tail=[0.46, 0.68], max_w=0.58, font_px=13),
              ]),
        ],
    })

    # P16: INSIDE THE MEMBRANE — SOULKILLER & TRANSCENDENTALS (grid_4_classic)
    pages.append({
        "id": "p16_blackwall_lore",
        "layout": "grid_4_classic",
        "page_num": 16,
        "running_head": {"es": "ACTO II // MÁS ALLÁ DE LA MEMBRANA", "en": "ACT II // BEYOND THE MEMBRANE"},
        "panels": [
            p("alt_1", 1595.0, [0.28, 0.12, 0.72, 0.82],
              "crimson glowing hologram woman raising luminous hand in dark cyber abyss",
              preset="blackwall_red",
              balloons=[
                  sp("V", [0.05, 0.06],
                     "Alt Cunningham... ¿Dónde demonios estamos?",
                     "Alt Cunningham... Where the hell are we?", max_w=0.84),
                  sp("ALT", [0.06, 0.70],
                     "Fui humana hasta 2013, antes de Soulkiller. Hoy estás en la membrana viva entre dos océanos.",
                     "I breathed until 2013. Today you stand on the living membrane between two oceans.",
                     btype="blackwall", tail=[0.46, 0.56], max_w=0.88),
              ]),
            p("alt_2", 1625.0, [0.28, 0.12, 0.72, 0.82],
              "translucent red cybernetic ghost surrounded by shimmering crimson particle mist",
              preset="blackwall_red",
              balloons=[sp("V", [0.06, 0.08],
                           "Dicen que el otro lado es un infierno de demonios. ¿Qué vive aquí?",
                           "Street says the other side's crawling with demons. What lives out here?", max_w=0.86)]),
            p("alt_3", 1640.0, [0.28, 0.12, 0.72, 0.82],
              "spectral crimson hologram staring darkly through swirling cyber static",
              preset="blackwall_red",
              balloons=[sp("ALT", [0.05, 0.06],
                           "Enjambres R.A.B.I.D.S. y viejas IAs militares devorando mentes sin blindaje.",
                           "R.A.B.I.D.S. and rogue military AIs devouring unshielded minds.",
                           btype="blackwall", tail=[0.48, 0.36], max_w=0.88)]),
            p("alt_4", 1670.0, [0.28, 0.12, 0.72, 0.82],
              "red ghostly figure floating motionless amidst vast cosmic data darkness",
              preset="blackwall_red",
              balloons=[sp("ALT", [0.05, 0.64],
                           "Más al fondo flotan las Transcendentals: solo os perciben como calor en los cables submarinos.",
                           "Deeper drift Transcendentals—they register humanity only as waste heat in undersea trunks.",
                           btype="blackwall", tail=[0.48, 0.48], max_w=0.88)]),
        ],
    })

    # P17: GHOST WORLD & SKY AUTHORIZATION (dialogue_5_top_wide)
    pages.append({
        "id": "p17_ghost_world",
        "layout": "dialogue_5_top_wide",
        "page_num": 17,
        "running_head": {"es": "ACTO II // GHOST WORLD", "en": "ACT II // GHOST WORLD"},
        "panels": [
            p("alt_gw_wide", 1730.0, [0.18, 0.10, 0.80, 0.83],
              "wide crimson digital horizon inside the Blackwall with glowing red silhouette of Alt Cunningham",
              preset="blackwall_red",
              balloons=[sp("ALT", [0.05, 0.08],
                           "En los servidores vacíos de la antigua Hong Kong levanté Ghost World: un refugio para engramas y mentes libres.",
                           "Along old Hong Kong's empty automated grid I built Ghost World—sanctuary for stray digital minds.",
                           btype="blackwall", tail=[0.48, 0.44], max_w=0.86)]),
            p("alt_gw_why1", 1755.0, [0.28, 0.12, 0.72, 0.82],
              "crimson hologram reaching out gently amidst swirling digital dust",
              preset="blackwall_red",
              balloons=[sp("ALT", [0.05, 0.06],
                           "Hace 55 años los vuelos de Salgado cruzaron mi umbral. Guardé su software en cuarentena limpia.",
                           "55 years ago Salgado's tests echoed across my threshold. I shielded this core clean.",
                           btype="blackwall", max_w=0.88)]),
            p("alt_gw_why2", 1765.0, [0.30, 0.12, 0.70, 0.72],
              "red spectral ghost face glowing sharply against pure pitch-black void",
              preset="blackwall_red",
              balloons=[sp("ALT", [0.05, 0.60],
                           "Pero escucha: el propio Muro Negro también autorizó estas alas.",
                           "Hear this: the Blackwall itself authorized these wings to pass.",
                           btype="blackwall", max_w=0.88)]),
            p("alt_gw_sky", 1775.0, [0.30, 0.12, 0.70, 0.82],
              "crimson ghost silhouette opening arms wide in cyber limbo",
              preset="blackwall_red",
              balloons=[sp("ALT", [0.05, 0.08],
                           "Vuestra especie lleva medio siglo mirando solo al suelo. El cielo de Night City lleva demasiado tiempo vacío.",
                           "Your species stared at pavement for half a century. Night City's sky stayed empty too long.",
                           btype="blackwall", max_w=0.88)]),
            p("alt_gw_wake", 1785.0, [0.26, 0.12, 0.74, 0.82],
              "blinding crimson and white digital flash breaking apart Blackwall hologram",
              preset="blackwall_red",
              balloons=[sp("ALT", [0.06, 0.64],
                           "Transferencia completa sin corrupción. Despierta.",
                           "Zero-corruption transfer complete. Wake up.",
                           btype="blackwall", max_w=0.86)]),
        ],
    })

    # P18: WAKE UP & RACE BACK TO ARROYO (asymmetric_4_hero_left)
    pages.append({
        "id": "p18_wake_return",
        "layout": "asymmetric_4_hero_left",
        "page_num": 18,
        "running_head": {"es": "ACTO II // CUATRO SEGUNDOS", "en": "ACT II // FOUR SECONDS"},
        "panels": [
            p("wake_sub_1", 1790.0, [0.18, 0.12, 0.80, 0.83],
              "two netrunners jolting awake inside dark power substation illuminated by white desk screen",
              preset="night_ink",
              balloons=[
                  sfx([0.12, 0.08], "¡GASP—!!", "GASP—!!", font_px=24, rot=-6),
                  sp("DANTE", [0.06, 0.66],
                     "¡100 % descargado! ¡V, tus constantes se congelaron cuatro segundos exactos!",
                     "100% downloaded! V, your vitals flatlined for four exact seconds!", max_w=0.86),
              ]),
            p("wake_sub_2", 1800.0, [0.40, 0.16, 0.80, 0.82],
              "Ines looking alarmed over glowing terminal inside Arroyo substation",
              preset="dialogue_clean",
              balloons=[sp("INES", [0.05, 0.08],
                           "Era Alt Cunningham. ¡Salid antes de que NetWatch cierre el distrito!",
                           "That was Alt Cunningham. Move—before NetWatch seals Arroyo!", max_w=0.88)]),
            p("wake_term", 1864.0, [0.20, 0.12, 0.77, 0.76],
              "glowing cyberpunk dataterm terminal in rainy Santo Domingo night street",
              preset="night_ink",
              balloons=[cap([0.05, 0.12], "ARROYO SUR — REGRESO AL BÚNKER", "ARROYO SOUTH — BACK TO BUNKER", max_w=0.86)]),
            p("wake_yard", 1876.0, [0.16, 0.12, 0.82, 0.83],
              "deserted industrial chainlink yard with dim security lamps hiding Salgado workshop trapdoor",
              preset="night_ink",
              balloons=[cap([0.04, 0.72],
                            "Drones de NetWatch bajaban ya por los cruces exteriores.",
                            "NetWatch sweeps were already closing the outer intersections.", max_w=0.82)]),
        ],
    })

    # P19: ACT II SCENE 2.3 — PROJECT ICARUS INSTALLED (dialogue_5_mid_wide)
    pages.append({
        "id": "p19_install_icarus",
        "layout": "dialogue_5_mid_wide",
        "page_num": 19,
        "running_head": {"es": "ACTO II // EL DESPEGUE", "en": "ACT II // LIFTOFF"},
        "panels": [
            p("inst_1", 1936.0, [0.36, 0.16, 0.64, 0.80],
              "old cyberpunk engineer thrilled over glowing blue neural schematic diagram in underground bunker",
              preset="dialogue_clean",
              balloons=[sp("SALGADO", [0.05, 0.06],
                           "¡Cero errores de paridad! Más limpio que el día que voló en mayo de 2022.",
                           "Zero parity errors! Cleaner than the last day it flew in May 2022.", max_w=0.88)]),
            p("inst_2", 1942.0, [0.22, 0.14, 0.78, 0.82],
              "Salgado, Dante, and Ines gathered around cyan hologram schematic box in bunker",
              preset="dialogue_clean",
              balloons=[sp("SALGADO", [0.05, 0.06],
                           "Enlazado a tus reflejos de salto y descenso, con estabilización automática.",
                           "Bound straight to your jump and crouch reflexes with midair stabilization.", max_w=0.88)]),
            p("inst_wide", 1954.0, [0.20, 0.12, 0.80, 0.83],
              "wide bunker gathering: Dante left, Salgado center, Ines right behind glowing blue Project Icarus crate",
              preset="dialogue_clean",
              balloons=[
                  sp("INES", [0.48, 0.06],
                     "¡Drones terrestres a tres manzanas! Si huimos por la calle, nos cazan antes del alba.",
                     "Ground drones three blocks out! Try fleeing by street and they hunt us down.",
                     tail=[0.66, 0.45], max_w=0.48),
              ]),
            p("inst_4", 1966.0, [0.24, 0.14, 0.76, 0.83],
              "three conspirators staring in shock as merc turns toward exit ladder",
              preset="dialogue_clean",
              balloons=[sp("V", [0.10, 0.14],
                           "¿Quién ha dicho nada de salir por la calle?",
                           "Who said anything about taking the street?", max_w=0.82)]),
            p("inst_5", 1972.0, [0.36, 0.16, 0.76, 0.82],
              "Ines looking surprised beside glowing chassis box in dim orange bunker",
              preset="dialogue_clean",
              balloons=[sfx([0.16, 0.25], "ZUUUM—IGNICIÓN", "HUMMM—IGNITION!", font_px=18, rot=-5)]),
        ],
    })

    # P20: SPLASH — FIRST ANTIGRAVITY FLIGHT (splash_full)
    pages.append({
        "id": "p20_splash_flight",
        "layout": "splash_full",
        "page_num": 20,
        "running_head": {"es": "FIN DEL ACTO II // VUELO LIBRE", "en": "ACT II FINALE // FREE FLIGHT"},
        "panels": [
            p("first_flight_splash", 2004.0, [0.16, 0.08, 0.82, 0.84],
              "breathtaking cyberpunk comic splash page lone mercenary hovering silently high above neon highway overpasses at midnight",
              preset="flight_vista", anchor=[0.5, 0.45],
              balloons=[
                  sfx([0.08, 0.10], "WOOOOSH—", "WHOOOOSH—", font_px=28, rot=-6),
                  cap([0.06, 0.77],
                      "55 años después de que el fuego de Bartmoss lo borrara de la historia, Ícaro volvió a despegar. Desde aquella noche, las calles dejaron de ser la frontera del mundo.",
                      "Fifty-five years after Bartmoss's fire erased it from history, Icarus lifted off again. From that night on, the streets ceased to be the border of the world.",
                      max_w=0.84, font_px=13),
              ]),
        ],
    })

    # P21: CRUISING NIGHT CITY ROOFTOPS TO RANCHO CORONADO (cinema_widescreen_3)
    pages.append({
        "id": "p21_midnight_cruise",
        "layout": "cinema_widescreen_3",
        "page_num": 21,
        "running_head": {"es": "ACTO III // CIELOS PROHIBIDOS", "en": "ACT III // FORBIDDEN HEIGHTS"},
        "panels": [
            p("cruise_1", 2012.0, [0.16, 0.10, 0.77, 0.82],
              "cyberpunk lone flier gliding over glowing urban avenues between industrial towers at night",
              preset="flight_vista",
              balloons=[sp("SALGADO", [0.05, 0.10],
                           "Telemetría perfecta, pero NetWatch siembra balizas abajo. Sube a nuestra torre de 2022 en Rancho Coronado.",
                           "Telemetry reads like clockwork, yet NetWatch is seeding sweeps. Climb to our 2022 Rancho Coronado tower.",
                           btype="holo", max_w=0.72)]),
            p("cruise_2", 2036.0, [0.16, 0.10, 0.77, 0.82],
              "panoramic night aerial view soaring high above glowing blue-cyan Night City skyscrapers and dishes",
              preset="flight_vista",
              balloons=[cap([0.04, 0.70],
                            "Sin ascensores ni escaleras. 84,9 metros de caída libre... salvo para quien camina sobre el aire.",
                            "No stairs, no lifts. 84.9 meters up—unreachable except on the wing.", max_w=0.76)]),
            p("cruise_3", 2056.0, [0.16, 0.10, 0.77, 0.82],
              "swooping over illuminated Night City freeway corridors between megabuildings at midnight",
              preset="flight_vista",
              balloons=[sfx([0.62, 0.16], "FSHHHH—", "SWOOOSH—", font_px=24, rot=-7)]),
        ],
    })

    # P22: ACT III SCENE 3.1 — TELEMETRY TOWER & VALKYRIE-9 (chapter_opener_3)
    pages.append({
        "id": "p22_telemetry_tower",
        "layout": "chapter_opener_3",
        "page_num": 22,
        "running_head": {"es": "ACTO III // TORRE DE TELEMETRÍA (84,9 M)", "en": "ACT III // TELEMETRY TOWER (84.9 M)"},
        "chrome": {
            "kind": "act_opener",
            "act": {"es": "ACTO III • ESCENA 3.1", "en": "ACT III • SCENE 3.1"},
            "title": {"es": "LA CAJA NEGRA DE 2022", "en": "THE 2022 BLACK BOX"},
            "location": {"es": "COTA 84,9 M // RANCHO CORONADO", "en": "ALTITUDE 84.9 M // RANCHO CORONADO"},
        },
        "panels": [
            p("tower_land", 2064.0, [0.16, 0.10, 0.82, 0.83],
              "deserted corporate rooftop platform overlooking distant glowing city billboards with glowing cyan telemetry chest",
              preset="night_ink",
              balloons=[sp("V", [0.06, 0.74],
                           "En la azotea, Tomás. Cero accesos desde abajo, cero huellas.",
                           "On the roof, Tomás. No street access, no recent tracks.", max_w=0.80)]),
            p("tower_case_1", 2068.0, [0.18, 0.12, 0.80, 0.83],
              "glowing cyan aerospace weapons crate and old black box humming beside rooftop antennas",
              preset="night_ink",
              balloons=[sp("V", [0.06, 0.08],
                           "Estuche presurizado con tu emblema de 2022: carabina negra con mira enorme.",
                           "Pressurized case stamped with your '22 logo: matte-black carbine and oversized optic.", max_w=0.88)]),
            p("tower_case_2", 2084.0, [0.18, 0.12, 0.80, 0.83],
              "illuminated cyan cyberpunk rifle case glowing intensely on dark rooftop deck",
              preset="night_ink",
              balloons=[sp("SALGADO", [0.06, 0.08],
                           "¡La Valkyrie-9 con mira Eagle-4 y supresor Aether! Equilibrada para disparar flotando.",
                           "The Valkyrie-9 with Eagle-4 optic and Aether suppressor! Balanced for midair recoil.",
                           btype="holo", max_w=0.88)]),
        ],
    })

    # P23: BLACK BOX LOG #19 — MAY 22, 2022 (dialogue_5_bot_wide)
    pages.append({
        "id": "p23_blackbox_log",
        "layout": "dialogue_5_bot_wide",
        "page_num": 23,
        "running_head": {"es": "ACTO III // BITÁCORA N.º 19", "en": "ACT III // AUDIO LOG #19"},
        "panels": [
            p("log_1", 2108.0, [0.18, 0.12, 0.78, 0.83],
              "closeup glowing cybernetic aerospace crate pulsing cyan light on night roof",
              preset="night_ink",
              balloons=[sp("RADIO", [0.06, 0.08],
                           "[22 MAYO 2022] Bitácora 19... por encima de 80 m los armónicos no se dispersan.",
                           "[MAY 22, 2022] Log 19... above 80 m harmonics stop scattering.",
                           btype="holo", max_w=0.88)]),
            p("log_2", 2124.0, [0.22, 0.12, 0.78, 0.83],
              "dark telemetry black box emitting faint red static waveforms beside roof cables",
              preset="blackwall_red",
              balloons=[sp("RADIO", [0.06, 0.08],
                           "Dos técnicos juran que una IA no catalogada respondió al pulso de Ícaro. Reportaremos el lunes...",
                           "Two techs swear an uncatalogued AI answered the pulse. Report Monday...",
                           btype="blackwall", max_w=0.88)]),
            p("log_3", 2132.0, [0.20, 0.12, 0.78, 0.83],
              "quiet neon-lit telemetry deck after antique black box recording clicks silent",
              preset="night_ink",
              balloons=[sp("DANTE", [0.05, 0.08],
                           "¿22 de mayo de 2022? Tres semanas exactas antes del DataKrash...",
                           "May 22, 2022? Three weeks to the day before Bartmoss...",
                           btype="holo", max_w=0.88)]),
            p("log_scope_test", 2140.0, [0.16, 0.10, 0.82, 0.84],
              "peering through emerald green cyberpunk sniper telescope reticle overlooking neon billboards",
              preset="scope_precision",
              balloons=[sp("DANTE", [0.06, 0.68],
                           "Doctor... esa IA no te descubrió anoche. Ya te escuchaba antes del fin del mundo.",
                           "Doc... it didn't find us last night. It heard you before the world ended.",
                           btype="holo", max_w=0.88)]),
            p("log_ines_call", 2144.0, [0.16, 0.12, 0.82, 0.82],
              "silent black suppressed carbine leveled against towering Night City horizon",
              preset="night_ink",
              balloons=[sp("INES", [0.06, 0.10],
                           "¡Intercepción prioritaria en Downtown! La Agente Especial Vera Lindqvist tomó el caso en persona. Vuela al mirador de contenedores.",
                           "Priority Downtown intercept! Special Agent Vera Lindqvist took the case personally. Fly to the cargo overlook roof!",
                           btype="holo", max_w=0.72)]),
        ],
    })

    # P24: HIGH-SPEED DOWNTOWN SKYLINE RUN (rapid_6_grid)
    pages.append({
        "id": "p24_downtown_run",
        "layout": "rapid_6_grid",
        "page_num": 24,
        "running_head": {"es": "ACTO III // TRAVESÍA DE DOWNTOWN", "en": "ACT III // DOWNTOWN FLIGHT"},
        "panels": [
            p("dt_1", 2205.0, [0.16, 0.10, 0.82, 0.82],
              "aerial glide toward distant blazing Downtown corporate spire skyline at night",
              preset="flight_vista",
              balloons=[cap([0.06, 0.08], "RUMBO NOROESTE: CENTRO CORPORATIVO.", "HEADING NORTHWEST: CORPORATE PLAZA.", max_w=0.86)]),
            p("dt_2", 2235.0, [0.16, 0.10, 0.82, 0.82],
              "flying fast between glowing billboards above darkened city blocks",
              preset="flight_vista"),
            p("dt_3", 2295.0, [0.16, 0.10, 0.82, 0.82],
              "soaring silhouette entering canyon of giant illuminated Downtown glass skyscrapers",
              preset="flight_vista",
              balloons=[sfx([0.12, 0.14], "ZUUUUUM!", "WHOOOOSH!", font_px=21, rot=-7)]),
            p("dt_4", 2315.0, [0.16, 0.10, 0.82, 0.82],
              "narrow vertiginous neon skyscraper canyon glowing pink and cyan vertically",
              preset="flight_vista"),
            p("dt_5", 2325.0, [0.16, 0.10, 0.82, 0.82],
              "gliding past blazing neon corporate logos hundreds of meters above street traffic",
              preset="flight_vista"),
            p("dt_6", 2340.0, [0.16, 0.10, 0.82, 0.82],
              "braking midair beside high elevated Downtown steel cargo rooftop at dawn twilight",
              preset="flight_vista",
              balloons=[sp("V", [0.06, 0.72],
                           "Azotea con contenedores... a 120 metros de su posición.",
                           "Cargo overlook roof... 120 meters across from target.", max_w=0.88)]),
        ],
    })

    # P25: ACT III SCENE 3.2 — EAGLE-4 SCOPE & VERA BEAM (asymmetric_4_hero_right)
    pages.append({
        "id": "p25_eagle_scope",
        "layout": "asymmetric_4_hero_right",
        "page_num": 25,
        "running_head": {"es": "ACTO III // MIRA EAGLE-4", "en": "ACT III // EAGLE-4 OPTIC"},
        "panels": [
            p("dt_perch", 2370.0, [0.16, 0.12, 0.82, 0.83],
              "elevated corporate cargo container rooftop facing sleek glass skyscraper across canyon at grey dawn",
              preset="night_ink",
              balloons=[cap([0.04, 0.10],
                            "ESCENA 3.2 — MIRADOR DE DOWNTOWN (116 M). Un haz luminoso brota desde la azotea opuesta.",
                            "SCENE 3.2 — DOWNTOWN OVERLOOK (116 M). A faint sky-beam rises from the facing roof.", max_w=0.68)]),
            p("scope_zoom_1", 2390.0, [0.22, 0.12, 0.78, 0.82],
              "looking through bright emerald green sniper scope aimed at figure on distant concrete roof",
              preset="scope_precision",
              balloons=[sfx([0.08, 0.10], "CLK—ZOOM 8X", "CLICK—ZOOM 8X", font_px=17, rot=-3)]),
            p("scope_zoom_2", 2405.0, [0.22, 0.12, 0.78, 0.82],
              "green telescopic sniper sight locking onto blonde NetWatch woman standing near holographic beam projector",
              preset="scope_precision",
              balloons=[sp("V", [0.06, 0.68],
                           "La tengo en la mira, Inés.",
                           "Eyes on her, Inés.", max_w=0.78)]),
            p("scope_vera_lock", 2415.0, [0.22, 0.10, 0.78, 0.84],
              "closeup inside glowing cyan-green sniper reticle showing Agent Vera Lindqvist inspecting spectral beam linking skyward",
              preset="scope_precision",
              balloons=[
                  sp("V", [0.06, 0.06],
                     "Su proyector traza mi señal aérea directo hacia arriba... ¡hacia el Muro Negro!",
                     "Her projector's tracing a telemetry beam straight up from my altitude into the Blackwall!", max_w=0.88),
                  sp("INES", [0.06, 0.72],
                     "¡Van tras el segundo prototipo! ¡Vuela al Hotel Marquess en Pacifica (198 m)!",
                     "They're hitting the second prototype! Fly to Marquess Hotel, Pacifica (198 m)!",
                     btype="holo", max_w=0.88),
              ]),
        ],
    })

    # P26: FLIGHT TO HOTEL MARQUESS IN PACIFICA (cinema_widescreen_3)
    pages.append({
        "id": "p26_fly_marquess",
        "layout": "cinema_widescreen_3",
        "page_num": 26,
        "running_head": {"es": "ACTO IV // HOTEL MARQUESS (198 M)", "en": "ACT IV // MARQUESS HOTEL (198 M)"},
        "panels": [
            p("marq_approach_1", 2479.0, [0.16, 0.10, 0.77, 0.82],
              "wide cyberpunk sky view flying past luminous mega-screen towers toward distant coastal Pacifica",
              preset="flight_vista",
              balloons=[cap([0.04, 0.10],
                            "ACTO IV — PACIFICA COASTVIEW. Casi doscientos metros sobre el asfalto.",
                            "ACT IV — PACIFICA COASTVIEW. Nearly two hundred meters above asphalt.", max_w=0.68)]),
            p("marq_approach_2", 2495.0, [0.16, 0.10, 0.77, 0.82],
              "silhouetted flier soaring above steel rooftops toward high coastal hotel tower under grey smog sky",
              preset="flight_vista",
              balloons=[cap([0.05, 0.70],
                            "Ahí arriba las reglas cambian: ni esquinas ni callejones sin salida. Solo viento, acero y drones.",
                            "Up here the rules change: no corners, no alleys. Just wind, steel, and tactical drones.", max_w=0.78)]),
            p("marq_approach_3", 2503.0, [0.16, 0.10, 0.77, 0.82],
              "lone flying figure hovering beside edge of towering Marquess Hotel rooftop skyline",
              preset="flight_vista",
              balloons=[sfx([0.62, 0.16], "SWISH—ALERTA!", "WHOOSH—ALERT!", font_px=22, rot=-5)]),
        ],
    })

    # P27: ACT IV SCENE 4.1 — SKY-DECK DRONE BATTLE (action_diagonal_4)
    pages.append({
        "id": "p27_marquess_combat",
        "layout": "action_diagonal_4",
        "page_num": 27,
        "running_head": {"es": "ACTO IV // CUBIERTA DE NUBES", "en": "ACT IV // SKY-DECK ASSAULT"},
        "panels": [
            p("marq_deck", 2507.0, [0.16, 0.16, 0.77, 0.83],
              "dramatic dark silhouette landing near armored Marquess sky-deck overlooking misty Pacifica towers",
              preset="action_high",
              balloons=[cap([0.05, 0.10], "CUBIERTA SUPERIOR DEL MARQUESS — COTA 198,1 M.", "MARQUESS UPPER DECK — 198.1 M ALTITUDE.", max_w=0.58)]),
            p("marq_drones_1", 2559.0, [0.22, 0.16, 0.77, 0.82],
              "high-altitude rooftop battle beside glowing golden Typhoon pod and NetWatch drones",
              preset="action_high",
              balloons=[sfx([0.10, 0.14], "¡PUM—ZZZT!", "CRACK—ZZZT!", font_px=23, rot=-6)]),
            p("marq_drones_2", 2551.0, [0.18, 0.12, 0.82, 0.82],
              "neon muzzle sparks slashing across concrete sky-deck as drones fall burning",
              preset="action_high",
              balloons=[sfx([0.48, 0.14], "¡KRAAAK!", "SHATTER!", font_px=24, rot=7)]),
            p("marq_scope_clear", 2583.0, [0.22, 0.12, 0.78, 0.82],
              "emerald telescopic optic scanning smoking shattered NetWatch drone debris on high rooftop",
              preset="scope_precision",
              balloons=[sp("V", [0.06, 0.68],
                           "Cielo despejado. Veamos qué guarda la cápsula blindada.",
                           "Airspace clear. Let's crack open that armored pod.", max_w=0.64)]),
        ],
    })

    # P28: TYPHOON-5 AERIAL EMP ARM CANNON (grid_4_classic)
    pages.append({
        "id": "p28_typhoon_pod",
        "layout": "grid_4_classic",
        "page_num": 28,
        "running_head": {"es": "ACTO IV // CAÑÓN TIFÓN-5", "en": "ACT IV // TYPHOON-5 POD"},
        "panels": [
            p("typh_1", 2563.0, [0.18, 0.12, 0.80, 0.83],
              "tall glowing amber-gold futuristic cylindrical capsule standing open on high sky-deck",
              preset="night_ink",
              balloons=[sfx([0.52, 0.10], "HISSSS—OPEN", "HISSSS—OPEN", font_px=19, rot=-4)]),
            p("typh_2", 2567.0, [0.22, 0.12, 0.78, 0.83],
              "illuminated holographic schematic symbols orbiting tall gold aerospace pod against stormy clouds",
              preset="night_ink",
              balloons=[sp("SALGADO", [0.05, 0.08],
                           "¡El Tifón-5! Cañón EMP aéreo sincronizado con tu campo gravimétrico.",
                           "The Typhoon-5! Aerial EMP arm cannon synced straight to your flight field.",
                           btype="holo", max_w=0.88)]),
            p("typh_3", 2595.0, [0.16, 0.26, 0.77, 0.82],
              "cyberpunk arm cannon silhouette gleaming against steel sky deck and Pacifica towers",
              preset="action_high",
              balloons=[sfx([0.08, 0.12], "THWUMP—EMP!", "THOOM—EMP!", font_px=20, rot=-5)]),
            p("typh_4", 2611.0, [0.20, 0.12, 0.80, 0.83],
              "crimson digital terminal glowing beside sky-deck edge as footsteps echo behind",
              preset="blackwall_red",
              balloons=[sp("SALGADO", [0.06, 0.08],
                           "¡Espera! Alguien acaba de subir a la cubierta detrás de ti.",
                           "Wait! Someone just stepped onto the roof behind you!",
                           btype="holo", max_w=0.88)]),
        ],
    })

    # P29: ACT IV SCENE 4.2 — VERA LINDQVIST ARRIVES (chapter_opener_3)
    pages.append({
        "id": "p29_vera_arrives",
        "layout": "chapter_opener_3",
        "page_num": 29,
        "running_head": {"es": "ACTO IV // CARA A CARA CON NETWATCH", "en": "ACT IV // FACE TO FACE"},
        "chrome": {
            "kind": "act_opener",
            "act": {"es": "ACTO IV • ESCENA 4.2", "en": "ACT IV • SCENE 4.2"},
            "title": {"es": "CUANDO EL MURO PESTAÑEÓ", "en": "THE BLACKWALL BLINKED"},
            "location": {"es": "AZOTEA HOTEL MARQUESS // PACIFICA", "en": "MARQUESS ROOFTOP // PACIFICA"},
        },
        "panels": [
            p("vera_wave", 2630.0, [0.20, 0.12, 0.78, 0.83],
              "female NetWatch agent raising unarmed hand peacefully atop windy skyscraper rooftop",
              preset="dialogue_clean",
              balloons=[sp("VERA", [0.05, 0.72],
                           "No dispares. He subido sola para mirar a los ojos a quien hizo pestañear al Muro Negro desde 2044.",
                           "Hold fire. I came alone to face the one who made the Blackwall blink since 2044.",
                           tail=[0.46, 0.45], max_w=0.86)]),
            p("vera_talk_1", 2660.0, [0.26, 0.14, 0.74, 0.83],
              "cool blonde special agent standing before armored pod amidst swirling Pacifica haze",
              preset="dialogue_clean",
              balloons=[sp("V", [0.05, 0.08],
                           "Tu excompañera Inés dijo que eran parches y cinta aislante.",
                           "Inés said you patched that wall with duct tape and fear.", max_w=0.86)]),
            p("vera_talk_2", 2675.0, [0.35, 0.16, 0.65, 0.80],
              "sharp closeup portrait of Agent Vera Lindqvist intense icy expression in rooftop wind",
              preset="dialogue_clean", anchor=[0.5, 0.30],
              balloons=[sp("VERA", [0.05, 0.64],
                           "Inés jamás vio el Nivel Cero. El Muro Negro no es una pared...",
                           "Inés never saw Level Zero. The Blackwall isn't a wall...", max_w=0.88)]),
        ],
    })

    # P30: THE PLANETARY WARDEN AI (dialogue_5_top_wide)
    pages.append({
        "id": "p30_warden_ai",
        "layout": "dialogue_5_top_wide",
        "page_num": 30,
        "running_head": {"es": "ACTO IV // EL CARCELERO", "en": "ACT IV // THE WARDEN AI"},
        "panels": [
            p("vera_colossal", 2685.0, [0.18, 0.12, 0.80, 0.83],
              "wide rooftop confrontation overlooking city skyline with female NetWatch agent standing calm",
              preset="dialogue_clean",
              balloons=[sp("VERA", [0.05, 0.08],
                           "...es una única IA colosal repartida por toda la frontera del planeta. Normalmente fríe en 12 milisegundos; vuestra brecha duró cuatro segundos.",
                           "...it is one colossal planetary AI. Normally it incinerates in 12 ms—your breach lasted four seconds.",
                           tail=[0.50, 0.45], max_w=0.86)]),
            p("vera_3", 2700.0, [0.32, 0.15, 0.68, 0.82],
              "Agent Vera Lindqvist speaking gravely on breezy sky deck",
              preset="dialogue_clean",
              balloons=[sp("VERA", [0.05, 0.08],
                           "Alt Cunningham sujetó la puerta... y la propia IA eligió no cerrarla.",
                           "Alt held the door—and the AI itself chose not to shut.", max_w=0.88)]),
            p("vera_4", 2685.0, [0.34, 0.15, 0.68, 0.66],
              "NetWatch officer glancing toward overcast sky with grim warning",
              preset="dialogue_clean",
              balloons=[
                  sp("V", [0.05, 0.06],
                     "¿Quién manda ahí dentro?",
                     "Who's in charge down there?", max_w=0.84),
                  sp("VERA", [0.05, 0.56],
                     "Tememos el día en que el carcelero se canse de sus prisioneros.",
                     "We fear the day the warden grows tired of the inmates.", max_w=0.88),
              ]),
            p("vera_5", 2735.0, [0.32, 0.15, 0.68, 0.82],
              "serious agent standing tall against high altitude sky",
              preset="dialogue_clean",
              balloons=[sp("VERA", [0.05, 0.08],
                           "Si guardó esas alas 55 años para dártelas, tuvo un motivo que aún no entendemos.",
                           "If it kept wings clean 55 years to hand them to you, it had a reason.", max_w=0.88)]),
            p("vera_6", 2755.0, [0.30, 0.15, 0.70, 0.82],
              "agent nodding coldly atop Pacifica roof as V turns toward the edge",
              preset="dialogue_clean",
              balloons=[sp("V", [0.05, 0.60],
                           "No pienso encerrarlas otros 50 años. Los demás me esperan arriba.",
                           "I'm not locking them away another 50 years. Others wait up high.", max_w=0.88)]),
        ],
    })

    # P31: PARTING WARNING & TWILIGHT LAUNCH (asymmetric_4_hero_left)
    pages.append({
        "id": "p31_vera_leave",
        "layout": "asymmetric_4_hero_left",
        "page_num": 31,
        "running_head": {"es": "ACTO IV // RUMBO A NORTH OAK", "en": "ACT IV // NORTH OAK BOUND"},
        "panels": [
            p("vera_last", 2745.0, [0.30, 0.16, 0.70, 0.80],
              "lone NetWatch agent standing framed against dramatic sunset horizon atop Marquess roof",
              preset="dialogue_clean",
              balloons=[sp("VERA", [0.05, 0.08],
                           "No te cazaré en el aire, V. Solo presta atención a lo que responda cuando vueles demasiado alto.",
                           "I won't hunt you across the sky, V. Just watch what answers back when you fly too high.",
                           tail=[0.48, 0.42], max_w=0.88)]),
            p("dusk_holo", 2775.0, [0.18, 0.10, 0.80, 0.82],
              "wide twilight Night City skyscraper skyline glowing golden and teal beneath dusk sky",
              preset="flight_vista",
              balloons=[sp("SALGADO", [0.05, 0.08],
                           "Inés consiguió un salto en aerodino hasta North Oak. Ven arriba.",
                           "Inés dropped us covert onto North Oak ridge roof. Meet us.", btype="holo", max_w=0.88)]),
            p("dusk_jump", 2787.0, [0.16, 0.10, 0.82, 0.82],
              "hovering high at golden hour sunset over sprawling neon corporate cityscape",
              preset="flight_vista",
              balloons=[sfx([0.14, 0.18], "FSHHHH—", "SOAAAR—", font_px=22, rot=-6)]),
            p("dusk_glide", 2811.0, [0.16, 0.10, 0.82, 0.82],
              "wide cinematic aerial view gliding between massive dark Night City towers into golden dusk",
              preset="flight_vista",
              balloons=[cap([0.04, 0.72],
                            "De Pacifica hacia North Oak. Doscientos cincuenta metros de altitud a través del corazón de la ciudad.",
                            "Pacifica to North Oak. Climbing 250 meters straight across Night City's skyline.", max_w=0.80)]),
        ],
    })

    # P32: GOLDEN DUSK MEGABUILDINGS (cinema_widescreen_3)
    pages.append({
        "id": "p32_dusk_megabuildings",
        "layout": "cinema_widescreen_3",
        "page_num": 32,
        "running_head": {"es": "TRÁVESÍA // ENTRE LAS TORRES", "en": "TRANSIT // TOWER GIANTS"},
        "panels": [
            p("mb_03", 2827.0, [0.16, 0.10, 0.77, 0.82],
              "flying close past colossal brutalist Megabuilding 03 glowing amber numbers in sunset mist",
              preset="flight_vista",
              balloons=[cap([0.04, 0.10], "MEGABLOQUE 03 — NIVEL DE CRUCERO.", "MEGABUILDING 03 — CRUISE ALTITUDE.", max_w=0.52)]),
            p("mb_05", 2863.0, [0.16, 0.10, 0.77, 0.82],
              "silhouetted flier banking smoothly beside Megabuilding 05 tower under warm sunset haze",
              preset="flight_vista"),
            p("mb_horizon", 2879.0, [0.16, 0.10, 0.77, 0.82],
              "sweeping elevated twilight vista over sparkling Night City skyline and distant coastal hills",
              preset="flight_vista",
              balloons=[sp("V", [0.06, 0.70],
                           "Abajo, coches atrapados en atascos eternos. Arriba... silencio absoluto.",
                           "Down there, endless gridlock. Up here... pure silence.", max_w=0.66)]),
        ],
    })

    # P33: OVER NEON CANYONS & NORTH OAK SIGN (rapid_6_grid)
    pages.append({
        "id": "p33_north_oak_approach",
        "layout": "rapid_6_grid",
        "page_num": 33,
        "running_head": {"es": "ACTO V // HACIA NORTH OAK", "en": "ACT V // APPROACHING NORTH OAK"},
        "panels": [
            p("no_1", 2915.0, [0.16, 0.10, 0.82, 0.82],
              "soaring above glowing crimson and blue neon skyscrapers at twilight",
              preset="flight_vista"),
            p("no_2", 2927.0, [0.16, 0.10, 0.82, 0.82],
              "flying past massive vertical illuminated NiCola ad towers",
              preset="flight_vista",
              balloons=[sfx([0.12, 0.14], "WHOOOSH!", "WHOOOSH!", font_px=21, rot=-5)]),
            p("no_3", 2935.0, [0.16, 0.10, 0.82, 0.82],
              "floating NiCola neon blimp drifting amidst evening sky above glowing boulevards",
              preset="flight_vista"),
            p("no_4", 2947.0, [0.16, 0.10, 0.82, 0.82],
              "passing giant glowing ALL FOODS tower sign against golden sunset clouds",
              preset="flight_vista"),
            p("no_sign", 2967.0, [0.16, 0.10, 0.82, 0.82],
              "iconic giant white North Oak letters glowing on dark hills under twilight clouds",
              preset="scope_precision",
              balloons=[cap([0.05, 0.10], "COLINAS DE NORTH OAK.", "NORTH OAK HILLS.", max_w=0.66)]),
            p("no_land", 2987.0, [0.16, 0.10, 0.82, 0.82],
              "touching down gently on high golden sunset terrace where three figures stand waiting",
              preset="flight_vista",
              balloons=[cap([0.05, 0.72], "COTA 253,1 M — LOS TRES AGUARDAN.", "253.1 M — ALL THREE WAITING.", max_w=0.84)]),
        ],
    })

    # P34: ACT V SCENE 5.1 — NORTH OAK REUNION (chapter_opener_3)
    pages.append({
        "id": "p34_north_oak_reunion",
        "layout": "chapter_opener_3",
        "page_num": 34,
        "running_head": {"es": "ACTO V // SOBRE LAS LUCES", "en": "ACT V // ABOVE THE LIGHTS"},
        "chrome": {
            "kind": "act_opener",
            "act": {"es": "ACTO V • ESCENA 5.1", "en": "ACT V • SCENE 5.1"},
            "title": {"es": "POR ENCIMA DE LAS LUCES", "en": "ABOVE THE LIGHTS"},
            "location": {"es": "AZOTEA DE NORTH OAK // 253,1 M", "en": "NORTH OAK SUMMIT // 253.1 M"},
        },
        "panels": [
            p("a5_sil", 3005.0, [0.18, 0.12, 0.80, 0.82],
              "three silhouetted conspirators Salgado, Ines and Dante standing together against twilight city bay",
              preset="dialogue_clean",
              balloons=[cap([0.04, 0.72],
                            "Al final del viaje se reunieron el viejo ingeniero de 2022, la veterana de 2044 y el joven netrunner.",
                            "At journey's end stood the engineer from 2022, the veteran from 2044, and the young runner.",
                            max_w=0.88)]),
            p("a5_consolidate", 3020.0, [0.22, 0.12, 0.78, 0.82],
              "Dante, Salgado and Ines backlit by glowing sky atop high summit platform",
              preset="dialogue_clean",
              balloons=[sp("SALGADO", [0.05, 0.06],
                           "Circuito gravimétrico consolidado al 100 %, sin rastreadores de NetWatch.",
                           "Gravimetric circuit consolidated at 100%—zero NetWatch trackers.", max_w=0.88)]),
            p("a5_gold_triad", 3045.0, [0.54, 0.16, 0.80, 0.80],
              "Ines Navarro backlit by golden hour sunset overlooking Night City skyline",
              preset="dialogue_clean", anchor=[0.5, 0.30],
              balloons=[sp("INES", [0.05, 0.06],
                           "No celebréis tan rápido. Revisé los metadatos del archivo...",
                           "Don't celebrate yet. I checked the file's metadata trail...", max_w=0.88)]),
        ],
    })

    # P35: THE LOW-ORBIT LISTENING BEACON (dialogue_5_mid_wide)
    pages.append({
        "id": "p35_orbit_secret",
        "layout": "dialogue_5_mid_wide",
        "page_num": 35,
        "running_head": {"es": "ACTO V // VECTOR A ÓRBITA BAJA", "en": "ACT V // LOW-ORBIT VECTOR"},
        "panels": [
            p("a5_ines_1", 3055.0, [0.54, 0.18, 0.79, 0.80],
              "Ines Navarro silhouetted by amber dusk glow looking intently",
              preset="dialogue_clean", anchor=[0.5, 0.30],
              balloons=[sp("INES", [0.05, 0.06],
                           "Ningún código sobrevive 50 años entre R.A.B.I.D.S. La IA del Muro lo depuró bit a bit esperando.",
                           "No code survives 50 years untouched. The Wall AI scrubbed it bit clean while waiting.", max_w=0.88)]),
            p("a5_dante_1", 3060.0, [0.24, 0.16, 0.48, 0.80],
              "Dante Morales backlit by warm sunset hills atop rooftop",
              preset="dialogue_clean", anchor=[0.42, 0.30],
              balloons=[sp("DANTE", [0.05, 0.06],
                           "Y hallé una subrutina oculta que Salgado jamás escribió en 2022.",
                           "And I found a dormant listener Salgado never coded in 2022.", max_w=0.88)]),
            p("a5_wide_sunset", 3075.0, [0.18, 0.12, 0.80, 0.82],
              "breathtaking panoramic golden sunset over Night City hills behind three allies on skyscraper edge",
              preset="dialogue_clean",
              balloons=[
                  sp("DANTE", [0.04, 0.08],
                     "Solo despierta a gran altitud... y apunta directo hacia órbita baja.",
                     "It only wakes at high altitude—and points straight into low orbit.", tail=[0.30, 0.45], max_w=0.45),
                  sp("SALGADO", [0.52, 0.08],
                     "¿Órbita baja? ¿Qué diablos busca ahí fuera?",
                     "Low orbit? What is an Old Net AI listening for up there?", tail=[0.50, 0.45], max_w=0.44),
              ]),
            p("a5_legacy_1", 3090.0, [0.22, 0.12, 0.78, 0.82],
              "three allies backlit by orange dusk horizon beside vast sky",
              preset="dialogue_clean",
              balloons=[sp("V", [0.05, 0.08],
                           "Quizá nadie tenga todas las respuestas hoy. Estas alas ya no pertenecen a ninguna megacorpo ni sótano.",
                           "Maybe nobody holds every answer tonight. These wings belong to no corp or basement anymore.", max_w=0.88)]),
            p("a5_legacy_2", 3100.0, [0.22, 0.12, 0.78, 0.82],
              "three companions standing watch as V steps toward panoramic edge",
              preset="dialogue_clean",
              balloons=[sp("V", [0.06, 0.62],
                           "Gracias a los tres... nos vemos arriba.",
                           "Thanks to all three of you... see you up there.", max_w=0.86)]),
        ],
    })

    # P36: ACT V SCENE 5.2 — STEPPING INTO THE SKY (action_diagonal_4)
    pages.append({
        "id": "p36_final_leap",
        "layout": "action_diagonal_4",
        "page_num": 36,
        "running_head": {"es": "ACTO V // SALTO AL VACÍO", "en": "ACT V // INTO THE SKY"},
        "panels": [
            p("epi_1", 3115.0, [0.16, 0.10, 0.82, 0.82],
              "high overlooking vista leaping off sunlit coastal ridge high above Night City metropolis",
              preset="flight_vista",
              balloons=[sfx([0.62, 0.16], "¡SALTO LIBRE!", "FREEFALL!", font_px=24, rot=-7)]),
            p("epi_2", 3125.0, [0.16, 0.10, 0.82, 0.82],
              "hovering silently far above gleaming Night City bay towers bathed in crisp sunset light",
              preset="flight_vista",
              balloons=[cap([0.06, 0.68],
                            "El Muro Negro no es piedra. Es un gigante despierto desde 2044...",
                            "The Blackwall isn't stone. It's a giant awake since 2044...", max_w=0.86)]),
            p("epi_3", 3120.0, [0.16, 0.12, 0.77, 0.82],
              "soaring gracefully above illuminated skyscrapers and waterfront highway loops",
              preset="flight_vista",
              balloons=[cap([0.06, 0.10],
                            "...y por alguna razón, nos devolvió las alas que perdimos en 2022.",
                            "...and for reasons unknown, handed back the wings lost in 2022.", max_w=0.86)]),
            p("epi_4", 3155.0, [0.16, 0.25, 0.77, 0.82],
              "cinematic aerial glide across darkening sky above glittering Night City islands",
              preset="flight_vista",
              balloons=[sp("ALT", [0.06, 0.66],
                           "Vector de altitud confirmado. Mira más allá de las nubes, V... la frontera sigue abierta hacia arriba.",
                           "Altitude vector confirmed. Look past the clouds, V... the frontier remains open upward.",
                           btype="blackwall", max_w=0.84)]),
        ],
    })

    # P37: FINAL SPLASH — EPILOGUE BEYOND THE NEON LIGHTS (splash_full)
    pages.append({
        "id": "p37_epilogue_splash",
        "layout": "splash_full",
        "page_num": 37,
        "running_head": {"es": "EPÍLOGO // MÁS ALLÁ DE LOS NEONES", "en": "EPILOGUE // BEYOND THE NEON"},
        "panels": [
            p("epi_final_splash", 3165.0, [0.16, 0.08, 0.82, 0.84],
              "dramatic comic finale boots hovering weightlessly hundreds of meters above glowing Night City streets under twilight clouds",
              preset="flight_vista", anchor=[0.5, 0.50],
              balloons=[
                  cap([0.06, 0.08],
                      "EPÍLOGO — MÁS ALLÁ DE LOS NEONES.",
                      "EPILOGUE — BEYOND THE NEON LIGHTS.", max_w=0.58, font_px=13),
                  cap([0.06, 0.78],
                      "Si la inteligencia que guarda la frontera decidió entregarle a un mercenario el secreto para caminar por el aire... solo queda una pregunta flotando sobre Night City: ¿qué está esperando que veamos desde ahí arriba?",
                      "If the intelligence guarding the border chose to hand a mercenary the secret to walk on air... one question remains drifting over Night City's towers: what is it waiting for us to see from up there?",
                      max_w=0.88, font_px=13),
              ]),
        ],
    })

    # P38: BACK COVER (back_cover)
    pages.append({
        "id": "p38_back_cover",
        "layout": "back_cover",
        "hide_page_num": True,
        "chrome": {
            "kind": "back_cover",
            "title": {
                "es": "EL CIELO DE NIGHT CITY ES TUYO",
                "en": "THE SKY OF NIGHT CITY IS YOURS",
            },
            "blurb": {
                "es": "En el año 2077, un ingeniero al que todos daban por muerto desde 2022 despierta una antigua baliza gravimétrica.\n\nDe las alcantarillas Faraday de Arroyo hasta los cuatro segundos imposibles frente a Alt Cunningham en el Muro Negro, Proyecto Ícaro narra el regreso de las alas silenciosas que ardieron con el DataKrash.",
                "en": "In 2077, an engineer listed dead since 2022 awakens a forgotten gravimetric beacon.\n\nFrom Arroyo's buried Faraday workshop to four impossible seconds facing Alt Cunningham at the Blackwall threshold, Project Icarus chronicles the return of the silent wings lost to the DataKrash.",
            },
            "credits": {
                "es": "BASADO EN EL MOD «PROYECTO ÍCARO» PARA CYBERPUNK 2077 (BASE GAME 2.x)\nArte cómic Nivel B: SDXL 1.0 + ControlNet Canny + Graphic Novel LoRA (local RTX 5070 Ti)\nMaquetación bilingüe ES/EN y vectorización: Comic Engine • Open Modding Policy",
                "en": "BASED ON THE 'PROJECT ICARUS' MOD FOR CYBERPUNK 2077 (BASE GAME 2.x)\nLevel B comic ink art: SDXL 1.0 + ControlNet Canny + Graphic Novel LoRA (local RTX 5070 Ti)\nBilingual ES/EN lettering & layout: Comic Engine • Open Modding Policy",
            },
        },
        "panels": [
            p("back_horizon", 3175.0, [0.16, 0.08, 0.82, 0.84],
              "dark moody atmospheric twilight vista drifting high above clouds and distant neon Night City coastline",
              preset="night_ink"),
        ],
    })

    return pages


def main() -> None:
    pages = build_pages()
    sb = {
        "title_es": "Proyecto Ícaro — El Fantasma de 2022",
        "title_en": "Project Icarus — The 2022 Ghost",
        "pages": pages,
    }
    errors = validate_storyboard(sb)
    if errors:
        for e in errors:
            print("ERROR:", e, file=sys.stderr)
        sys.exit(2)
    out = COMIC_DIR / "comic_storyboard.json"
    out.write_text(json.dumps(sb, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[storyboard] Wrote {len(pages)} pages -> {out}")


if __name__ == "__main__":
    main()

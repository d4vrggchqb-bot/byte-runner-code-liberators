"""Generate original Byte Runner music and SFX using Python's standard library only."""
from array import array
import argparse
from math import exp, pi, sin
from pathlib import Path
import random
import struct
import wave

ROOT = Path(__file__).resolve().parents[2]
RATE = 22050
TABLE_SIZE = 4096
SINE = [sin(2 * pi * i / TABLE_SIZE) for i in range(TABLE_SIZE)]
SAW = [2 * i / TABLE_SIZE - 1 for i in range(TABLE_SIZE)]
SQUARE = [1.0 if i < TABLE_SIZE // 2 else -1.0 for i in range(TABLE_SIZE)]
TRI = [1 - 4 * abs(i / TABLE_SIZE - 0.5) for i in range(TABLE_SIZE)]
TABLES = {"sine": SINE, "saw": SAW, "square": SQUARE, "triangle": TRI}


def write_wav(path: Path, samples: array, target_peak: float = 0.92) -> None:
    peak = max((abs(value) for value in samples), default=1.0)
    gain = target_peak / max(peak, 1e-8)
    pcm = array("h", (max(-32767, min(32767, round(v * gain * 32767))) for v in samples))
    if struct.pack("=H", 1) != struct.pack("<H", 1):
        pcm.byteswap()
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(pcm.tobytes())


def note(buf: array, start: float, duration: float, freq: float, amp: float,
         shape: str = "sine", attack: float = 0.012, release: float = 0.08,
         detune: float = 0.0, seed: int = 0) -> None:
    first = max(0, int(start * RATE))
    count = min(len(buf) - first, int(duration * RATE))
    if count <= 0:
        return
    table = TABLES[shape]
    step = freq * TABLE_SIZE / RATE
    phase = (seed % TABLE_SIZE) * 1.0
    phase2 = phase + 139.0
    for j in range(count):
        t = j / RATE
        env = min(1.0, t / max(attack, 0.001))
        if t > duration - release:
            env *= max(0.0, (duration - t) / max(release, 0.001))
        a = table[int(phase) & (TABLE_SIZE - 1)]
        if detune:
            b = table[int(phase2) & (TABLE_SIZE - 1)]
            a = (a + b * 0.62) * 0.62
        buf[first + j] += a * amp * env
        phase += step
        phase2 += step * (1.0 + detune)


def noise_burst(buf: array, start: float, duration: float, amp: float, seed: int,
                decay: float = 5.0, tone: float = 0.0) -> None:
    rng = random.Random(seed)
    first = max(0, int(start * RATE))
    count = min(len(buf) - first, int(duration * RATE))
    phase = 0.0
    step = tone * TABLE_SIZE / RATE
    for j in range(count):
        t = j / RATE
        v = rng.uniform(-1.0, 1.0)
        if tone:
            phase += step
            v = (v * 0.55 + SINE[int(phase) & (TABLE_SIZE - 1)] * 0.45)
        buf[first + j] += v * amp * exp(-decay * t)


def kick(buf: array, start: float, amp: float = 0.38) -> None:
    first, count = int(start * RATE), int(0.22 * RATE)
    phase = 0.0
    for j in range(min(count, len(buf) - first)):
        t = j / RATE
        freq = 44 + 100 * exp(-t * 24)
        phase += freq * TABLE_SIZE / RATE
        buf[first + j] += SINE[int(phase) & (TABLE_SIZE - 1)] * amp * exp(-t * 17)


def snare(buf: array, start: float, seed: int, amp: float = 0.18) -> None:
    noise_burst(buf, start, 0.19, amp, seed, 18.0, 170.0)
    note(buf, start, 0.12, 185.0, amp * 0.30, "triangle", 0.002, 0.09)


def hat(buf: array, start: float, seed: int, amp: float = 0.075) -> None:
    noise_burst(buf, start, 0.055, amp, seed, 62.0, 3600.0)


def make_music(filename: str, bpm: int, bars: int, key: int, progression: list[int],
               lead_pattern: list[int], mood: str) -> float:
    beat = 60.0 / bpm
    duration = bars * 4 * beat
    total = int(round(duration * RATE))
    mix = array("f", [0.0]) * total
    minor = [0, 2, 3, 5, 7, 8, 10]
    major = [0, 2, 4, 5, 7, 9, 11]
    scale = minor if mood != "bright" else major
    for bar in range(bars):
        bar_start = bar * 4 * beat
        chord = progression[bar % len(progression)]
        root = key + chord
        # Wide, soft chord bed; cadence changes every four bars.
        chord_notes = [root, root + (3 if mood != "bright" else 4), root + 7, root + 12]
        for idx, midi in enumerate(chord_notes):
            freq = 440.0 * (2.0 ** ((midi - 69) / 12.0))
            note(mix, bar_start, 3.8 * beat, freq, 0.030 if idx < 3 else 0.022,
                 "triangle", 0.22, 0.48, 0.002)
        # Sub bass with syncopated octave pickups.
        for beat_i in range(4):
            t = bar_start + beat_i * beat
            bass_midi = root - 24 + (12 if mood == "industrial" and beat_i == 3 else 0)
            bass_freq = 440.0 * (2.0 ** ((bass_midi - 69) / 12.0))
            note(mix, t, beat * (0.78 if beat_i % 2 == 0 else 0.62), bass_freq,
                 0.14, "saw" if mood != "dark" else "square", 0.008, 0.12, 0.001)
        # Eighth-note arpeggio changes octave and rhythmic accents by sector.
        for step_i in range(8):
            t = bar_start + step_i * beat * 0.5
            arp_idx = (step_i + (bar // 4)) % 4
            arp_midi = chord_notes[arp_idx] + 12
            if mood == "industrial" and step_i in (3, 7):
                arp_midi += 12
            freq = 440.0 * (2.0 ** ((arp_midi - 69) / 12.0))
            note(mix, t, beat * 0.34, freq, 0.045, "square", 0.003, 0.055)
        # Motif varies at phrase boundaries, leaving breath between phrases.
        if bar % 8 != 7:
            motif = lead_pattern[(bar % 4) * 4: (bar % 4) * 4 + 4]
            if len(motif) < 4:
                motif = lead_pattern[:4]
            for n, degree in enumerate(motif):
                if degree < 0:
                    continue
                step_i = n * 2 + ((bar // 8) % 2)
                midi = key + 12 + scale[(degree + (bar // 16)) % len(scale)]
                if mood == "dark" and n == 3 and bar % 4 == 3:
                    midi += 12
                freq = 440.0 * (2.0 ** ((midi - 69) / 12.0))
                note(mix, bar_start + step_i * beat * 0.5, beat * 0.65,
                     freq, 0.085, "saw" if mood == "bright" else "square",
                     0.015, 0.13, 0.003)
        # Driving four-on-the-floor pulse with backbeat, varied hats and fills.
        for beat_i in range(4):
            kick(mix, bar_start + beat_i * beat, 0.31 if mood == "bright" else 0.36)
            if beat_i in (1, 3):
                snare(mix, bar_start + beat_i * beat, 101 + bar * 7 + beat_i,
                      0.15 if mood == "bright" else 0.19)
            if mood == "industrial" or beat_i in (1, 3) or bar % 2 == 0:
                hat(mix, bar_start + beat_i * beat, 333 + bar * 9 + beat_i, 0.09)
            for eighth in range(1, 4):
                if (mood == "industrial" and eighth in (1, 3)) or (mood == "dark" and eighth == 3):
                    hat(mix, bar_start + (beat_i + eighth * 0.25) * beat,
                        900 + bar * 13 + beat_i * 4 + eighth, 0.055)
        if bar % 8 == 7:
            noise_burst(mix, bar_start + 3.45 * beat, 0.50 * beat, 0.085,
                        6000 + bar, 2.7, 800.0 if mood == "industrial" else 500.0)
    # Gently settle to the opening sample so the PCM loop has a continuous edge.
    seam = int(0.035 * RATE)
    for i in range(seam):
        f = i / max(seam - 1, 1)
        mix[total - seam + i] = mix[total - seam + i] * (1.0 - f) + mix[0] * f
    write_wav(ROOT / "Assets" / "Audio" / "Music" / filename, mix)
    return duration


SFX = {
    "player_attack": (0.20, 660, "saw", 0.17, 0.13),
    "overclock_activate": (0.58, 440, "square", 0.16, 0.08),
    "shield_activate": (0.60, 290, "triangle", 0.16, 0.08),
    "player_damage": (0.32, 180, "saw", 0.20, 0.08),
    "player_death": (1.10, 210, "saw", 0.20, 0.25),
    "player_jump": (0.18, 390, "square", 0.10, 0.06),
    "player_land": (0.14, 90, "triangle", 0.18, 0.04),
    "coin_collect": (0.25, 990, "sine", 0.12, 0.06),
    "powerup_collect": (0.34, 520, "triangle", 0.13, 0.07),
    "power_health": (0.48, 530, "sine", 0.13, 0.08),
    "power_weapon": (0.42, 360, "saw", 0.13, 0.07),
    "power_overclock": (0.50, 730, "square", 0.12, 0.07),
    "power_shield": (0.50, 280, "triangle", 0.12, 0.07),
    "enemy_hit": (0.16, 240, "square", 0.14, 0.04),
    "enemy_death": (0.34, 180, "saw", 0.14, 0.08),
    "bug_attack": (0.23, 330, "saw", 0.12, 0.05),
    "logic_attack": (0.29, 780, "square", 0.10, 0.04),
    "loop_attack": (0.31, 420, "triangle", 0.12, 0.07),
    "spike_contact": (0.19, 130, "saw", 0.14, 0.04),
    "poison_damage": (0.26, 240, "sine", 0.13, 0.05),
    "blade_move": (0.36, 570, "triangle", 0.09, 0.10),
    "blade_impact": (0.22, 115, "saw", 0.17, 0.05),
    "dart_fire": (0.16, 560, "square", 0.10, 0.04),
    "dart_impact": (0.20, 190, "saw", 0.14, 0.05),
    "boulder_impact": (0.56, 74, "triangle", 0.24, 0.16),
    "crumble_collapse": (0.40, 130, "saw", 0.15, 0.11),
    "quiz_open": (0.48, 440, "sine", 0.10, 0.10),
    "quiz_select": (0.10, 620, "square", 0.08, 0.025),
    "quiz_correct": (0.58, 520, "sine", 0.12, 0.12),
    "quiz_incorrect": (0.40, 260, "triangle", 0.12, 0.09),
    "quiz_continue": (0.23, 700, "sine", 0.10, 0.05),
    "boss_intro": (1.25, 92, "saw", 0.19, 0.23),
    "boss_attack": (0.36, 300, "saw", 0.16, 0.07),
    "boss_damage": (0.20, 145, "square", 0.15, 0.04),
    "boss_phase": (0.85, 170, "saw", 0.18, 0.17),
    "boss_defeat": (1.45, 392, "triangle", 0.16, 0.25),
    "ui_hover": (0.075, 1100, "sine", 0.06, 0.025),
    "ui_select": (0.16, 740, "square", 0.09, 0.04),
    "ui_play": (0.48, 523, "saw", 0.10, 0.09),
    "game_pause": (0.24, 440, "triangle", 0.10, 0.05),
    "game_resume": (0.25, 590, "triangle", 0.10, 0.05),
    "game_over": (0.88, 220, "saw", 0.14, 0.22),
    "victory": (1.05, 523, "triangle", 0.12, 0.22),
}


def sfx_category(name: str) -> str:
    if name.startswith(("player_", "overclock_", "shield_")):
        return "Player"
    if name.startswith(("coin_", "powerup_", "power_")):
        return "Collectibles"
    if name.startswith(("enemy_", "bug_", "logic_", "loop_")):
        return "Enemies"
    if name.startswith(("spike_", "poison_", "blade_", "dart_", "boulder_", "crumble_")):
        return "Hazards"
    if name.startswith("quiz_"):
        return "Quiz"
    if name.startswith("boss_"):
        return "Boss"
    return "UI"


def make_sfx(name: str, spec: tuple[float, int, str, float, float]) -> None:
    duration, base, shape, amp, release = spec
    total = int(duration * RATE)
    mix = array("f", [0.0]) * total
    # A two or three-note gesture, with timbre-specific transient and subtle noise.
    intervals = [0, 4, 7] if name in ("coin_collect", "quiz_correct", "victory", "power_health") else [0, 3, 7]
    if name in ("player_damage", "enemy_hit", "boss_damage", "spike_contact", "dart_impact"):
        intervals = [0, -5]
    if name in ("game_over", "player_death", "boss_intro", "boss_phase"):
        intervals = [0, -3, -7]
    for i, semitones in enumerate(intervals):
        start = i * duration * 0.16
        note(mix, start, duration - start, base * (2 ** (semitones / 12)), amp / (1 + i * 0.35),
             shape, 0.006 if i == 0 else 0.02, release, 0.001 if shape == "saw" else 0.0, i * 61)
    if any(part in name for part in ("damage", "impact", "attack", "death", "collapse", "intro", "phase")):
        noise_burst(mix, 0, min(duration, 0.18), amp * 0.18, sum(map(ord, name)), 13.0, base * 2.2)
    write_wav(ROOT / "Assets" / "Audio" / "SFX" / sfx_category(name) / (name + ".wav"), mix, 0.52)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--sfx-only", action="store_true")
    only_sfx = parser.parse_args().sfx_only
    durations = []
    if not only_sfx:
        durations.append(("Sector_0/Digital_Awakening.wav", make_music(
            "Sector_0/Digital_Awakening.wav", 128, 48, 57, [0, 5, 3, 4],
            [0, 2, 4, 2, 5, 4, 2, -1, 0, 2, 4, 6, 5, 4, 2, -1], "bright")))
        durations.append(("Sector_1/System_Overload.wav", make_music(
            "Sector_1/System_Overload.wav", 148, 56, 52, [0, 3, 5, 2],
            [0, 3, 5, 3, 6, 5, 3, 1, 0, 3, 5, 7, 6, 5, 3, 1], "industrial")))
        durations.append(("Sector_2/The_Final_Firewall.wav", make_music(
            "Sector_2/The_Final_Firewall.wav", 112, 56, 49, [0, 5, 1, 6],
            [0, 2, 5, 4, 6, 5, 2, -1, 0, 2, 5, 7, 6, 4, 2, -1], "dark")))
    for name, spec in SFX.items():
        make_sfx(name, spec)
    for track, duration in durations:
        print(f"MUSIC {track}: {duration:.2f}s mono 22050Hz PCM16")
    print(f"SFX: {len(SFX)} original mono 22050Hz PCM16 effects")


if __name__ == "__main__":
    main()

"""THREE LEMONS: makes the composed sounds (fanfare, distant machines, room hum) offline.

Free tools only: MIDI written with `mido`, rendered by FluidSynth with the GeneralUser GS soundfont
(free, see README.md); the room hum is numpy. Run from anywhere:

    uv run --with mido --with numpy --with soundfile python -I make_sounds.py <fluidsynth.exe> <GeneralUser.sf2>

Writes fanfare.ogg, bigfanfare.ogg, distant_1..4.ogg, room.ogg next to this file.
"""
import os, subprocess, sys, tempfile
import numpy as np, soundfile as sf, mido

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 44100
FS, SF2 = sys.argv[1], sys.argv[2]


def midi(tracks, bpm=140):
    """tracks: list of (channel, program, [(beat, length_beats, note, velocity), ...])."""
    mf = mido.MidiFile(ticks_per_beat=480)
    meta = mido.MidiTrack()
    meta.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(bpm)))
    mf.tracks.append(meta)
    for ch, prog, notes in tracks:
        tr = mido.MidiTrack()
        if prog is not None:
            tr.append(mido.Message("program_change", channel=ch, program=prog, time=0))
        ev = []
        for beat, length, note, vel in notes:
            ev.append((int(beat * 480), 1, mido.Message("note_on", channel=ch, note=note, velocity=vel)))
            ev.append((int((beat + length) * 480), 0, mido.Message("note_off", channel=ch, note=note, velocity=0)))
        ev.sort(key=lambda e: (e[0], e[1]))
        now = 0
        for t, _, msg in ev:
            msg.time = t - now
            now = t
            tr.append(msg)
        mf.tracks.append(tr)
    return mf


def render(mf, gain=0.6):
    with tempfile.TemporaryDirectory() as d:
        mid, wav = os.path.join(d, "a.mid"), os.path.join(d, "a.wav")
        mf.save(mid)
        subprocess.run([FS, "-ni", "-q", "-g", str(gain), "-r", str(SR), "-F", wav, SF2, mid], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        x, sr = sf.read(wav, always_2d=True)
    return x


def trim(x, floor=0.002):
    idx = np.where(np.abs(x).max(axis=1) > floor)[0]
    x = x[: idx[-1] + int(0.05 * SR)] if len(idx) else x
    fade = min(len(x), int(0.08 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return x


def norm(x, peak):
    return x * (peak / max(np.abs(x).max(), 1e-9))


def save(name, x):
    sf.write(os.path.join(HERE, name), x.astype(np.float32), SR, format="OGG", subtype="VORBIS")
    print(f"{name}: {len(x) / SR:.2f}s")


def lowpass(x, hz):
    a = 1 - np.exp(-2 * np.pi * hz / SR)
    y = np.zeros_like(x)
    acc = np.zeros(x.shape[1])
    for i in range(len(x)):
        acc += a * (x[i] - acc)
        y[i] = acc
    return y


# --- the win fanfare: "ta-ta-ta-TAAA" on brass, timpani, a cymbal crash on the big note ---
C4, E4, G4, C5, E5, G5, C6 = 60, 64, 67, 72, 76, 79, 84
def fanfare(big):
    lead = [(0, 0.33, G4, 110), (0.33, 0.33, C5, 112), (0.66, 0.34, E5, 116), (1.0, 0.5, G5, 124),
            (1.5, 0.25, E5, 112), (1.75, 2.5 if big else 1.6, G5, 127)]
    chord = [(1.75, 2.5 if big else 1.6, n, 105) for n in (C4, E4, G4, C5)]
    if big:  # one more step up: the key change nobody asked for
        lead += [(4.3, 0.25, G5, 116), (4.55, 0.25, 81, 118), (4.8, 0.25, 83, 122), (5.05, 2.6, C6, 127)]
        chord += [(5.05, 2.6, n, 112) for n in (C5, E5, G5)]
    timp = [(0, 0.2, 36, 90), (1.0, 0.2, 43, 100), (1.75, 0.15, 36, 125)] + ([(5.05, 0.15, 36, 127)] if big else [])
    for k in range(8):  # a timpani roll into the big note
        timp.append((1.25 + k * 0.06, 0.06, 36, 60 + k * 6))
    drums = [(1.75, 1, 49, 120), (1.75, 1, 36, 110)] + ([(5.05, 1, 57, 127), (5.05, 1, 36, 120)] if big else [])
    glock = [(1.75 + k * 0.125, 0.12, n, 80) for k, n in enumerate([C6, 88, 91, 96, 91, 88])]
    tracks = [(0, 56, lead), (1, 61, chord), (2, 47, timp), (9, None, drums), (3, 9, glock)]
    return trim(render(midi(tracks, 150), 0.7))


save("fanfare.ogg", norm(fanfare(False), 0.9))
save("bigfanfare.ogg", norm(fanfare(True), 0.95))

# --- other machines somewhere in the room: short jingles, muffled and far away ---
rng = np.random.default_rng(7)
for i, prog in enumerate([11, 9, 8, 12]):  # vibraphone, glockenspiel, celesta, marimba
    scale = [72, 74, 76, 79, 81, 84, 86, 88]
    notes = []
    for k in range(int(rng.integers(6, 11))):
        notes.append((k * 0.25, 0.3, int(rng.choice(scale)), int(rng.integers(70, 100))))
    x = render(midi([(0, prog, notes)], 160), 0.6)
    x = lowpass(trim(x), 1800.0)
    save(f"distant_{i + 1}.ogg", norm(x, 0.5))

# --- the room: mains hum and air, a seamless loop (shaped in the frequency domain, so it wraps) ---
secs = 8.0
n = int(secs * SR)
t = np.arange(n) / SR
hum = (0.30 * np.sin(2 * np.pi * 50 * t) + 0.45 * np.sin(2 * np.pi * 100 * t)
       + 0.18 * np.sin(2 * np.pi * 150 * t) + 0.06 * np.sin(2 * np.pi * 200 * t))
hum *= 1 + 0.08 * np.sin(2 * np.pi * t / secs * 3)  # it breathes a little
air = []
for ch in range(2):
    spec = rng.normal(size=n // 2 + 1) + 1j * rng.normal(size=n // 2 + 1)
    f = np.fft.rfftfreq(n, 1 / SR)
    shape = 1 / np.maximum(f, 20) ** 0.9 * np.exp(-f / 2500)  # dark, room-like
    shape[f < 30] = 0
    a = np.fft.irfft(spec * shape, n)
    air.append(a / np.abs(a).max())
room = np.stack([0.5 * hum + 0.55 * air[0], 0.5 * hum + 0.55 * air[1]], axis=1)
save("room.ogg", norm(room, 0.6))

"""Generates the app's original background music as looping OGG files.

One tune for the menus and one for each game, each with its own feel.
Every note is synthesised here from simple waves and noise, so the music
is ours and there are no licensing questions. Run it again after changing
a tune:

    py -3 tool/generate_music.py

Needs numpy, scipy and soundfile (`py -3 -m pip install soundfile`), which
are only used here, never by the app.

Each tune loops without a gap: notes and echoes that ring past the end
are wrapped round to the start, and the reverb is circular.
"""

import os

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

RATE = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "music")

MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]


def freq(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def times(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def fade(signal, attack=0.004, release=0.03):
    """Soft edges, so no note clicks."""
    n = len(signal)
    a = min(n, int(RATE * attack))
    r = min(n, int(RATE * release))
    out = signal.copy()
    if a:
        out[:a] *= np.linspace(0, 1, a)
    if r:
        out[-r:] *= np.linspace(1, 0, r)
    return out


def lowpass(signal, cutoff):
    return sosfilt(butter(2, cutoff, "low", fs=RATE, output="sos"), signal)


def highpass(signal, cutoff):
    return sosfilt(butter(2, cutoff, "high", fs=RATE, output="sos"), signal)


def bandpass(signal, low, high):
    return sosfilt(butter(2, [low, high], "band", fs=RATE, output="sos"),
                   signal)


# Instruments. Each takes a MIDI note and a length in seconds.

def marimba(note, length):
    t = times(min(1.2, length + 0.6))
    f = freq(note)
    body = np.sin(2 * np.pi * f * t) * np.exp(-t * 5)
    knock = 0.3 * np.sin(2 * np.pi * 4 * f * t) * np.exp(-t * 30)
    return fade(body + knock, 0.002, 0.05)


def music_box(note, length):
    t = times(min(1.8, length + 1.0))
    f = freq(note)
    tone = (np.sin(2 * np.pi * f * t)
            + 0.35 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 4)
            + 0.12 * np.sin(2 * np.pi * 3.01 * f * t) * np.exp(-t * 8))
    return fade(tone * np.exp(-t * 2.6), 0.002, 0.1)


def pluck(note, length, bright=6):
    t = times(min(1.0, length + 0.25))
    f = freq(note)
    tone = sum(np.sin(2 * np.pi * k * f * t) / k * np.exp(-t * (3 + 2.5 * k))
               for k in range(1, bright + 1))
    return fade(tone * np.minimum(1, (len(t) / RATE - t) / 0.08 + 0.2), 0.003,
                0.06)


def brass(note, length):
    """A soft game-show horn: saw-like, with the edge rounded off."""
    t = times(length * 0.9)
    f = freq(note) * (1 + 0.003 * np.sin(2 * np.pi * 5 * t))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    tone = sum(np.sin(k * phase) / k for k in range(1, 8))
    return fade(lowpass(tone, 2600), 0.02, 0.06)


def pizzicato(note, length):
    t = times(min(0.5, length + 0.15))
    f = freq(note)
    tone = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * 2 * f * t)
            * np.exp(-t * 18) + 0.2 * np.sin(2 * np.pi * 3 * f * t)
            * np.exp(-t * 25))
    return fade(tone * np.exp(-t * 11), 0.002, 0.04)


def pad(note, length):
    t = times(length)
    f = freq(note)
    tone = (np.sin(2 * np.pi * f * t) + np.sin(2 * np.pi * f * 1.004 * t)
            + 0.3 * np.sin(2 * np.pi * 2 * f * t))
    return fade(lowpass(tone, 1800), 0.25, 0.35)


def bass(note, length):
    t = times(length * 0.92)
    f = freq(note)
    tone = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * 2 * f * t)
            + 0.1 * np.sin(2 * np.pi * 3 * f * t))
    return fade(tone * np.exp(-t * 1.5), 0.006, 0.04)


# Drums.

NOISE = np.random.default_rng(7)


def noise(seconds):
    return NOISE.uniform(-1, 1, int(RATE * seconds))


def kick():
    t = times(0.35)
    pitch = 45 + 75 * np.exp(-t * 28)
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t * 9)


def snare():
    t = times(0.22)
    rattle = bandpass(noise(0.22), 1200, 6000) * np.exp(-t * 22)
    body = 0.5 * np.sin(2 * np.pi * 185 * t) * np.exp(-t * 30)
    return rattle + body


def clap():
    t = times(0.25)
    burst = bandpass(noise(0.25), 900, 3200)
    shape = (np.exp(-t * 30) + 0.8 * np.exp(-np.maximum(t - 0.012, 0) * 120)
             * (t > 0.012) + 0.6 * np.exp(-np.maximum(t - 0.024, 0) * 120)
             * (t > 0.024))
    return burst * shape


def hat():
    t = times(0.05)
    return highpass(noise(0.05), 7000) * np.exp(-t * 90)


def shaker():
    t = times(0.08)
    return highpass(noise(0.08), 5000) * np.minimum(1, t / 0.01) * np.exp(
        -t * 45)


def tom(note=50):
    t = times(0.4)
    f = freq(note) * (1 + 0.5 * np.exp(-t * 20))
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 8)


DRUMS = {"kick": kick, "snare": snare, "clap": clap, "hat": hat,
         "shaker": shaker}


class Tune:
    """One looping tune, built up note by note."""

    def __init__(self, bpm, bars, swing=0.0):
        self.step = 60 / bpm / 4  # a sixteenth note
        self.swing = swing
        self.length = int(round(RATE * self.step * 16 * bars))
        self.parts = {}

    def at(self, bar, step):
        """Where a step starts, in samples, with swing on the offbeats."""
        shift = self.swing if step % 2 else 0
        return int(round(RATE * self.step * (bar * 16 + step + shift)))

    def put(self, part, sound, start, gain):
        buffer = self.parts.setdefault(part, np.zeros(self.length))
        # Wrap anything that rings past the end round to the start.
        index = (start + np.arange(len(sound))) % self.length
        np.add.at(buffer, index, sound * gain)


def chord_notes(root, scale, degree, harmonic=False):
    """The three notes of the chord on a scale degree, as MIDI notes."""
    notes = []
    for k in (0, 2, 4):
        d = degree + k
        semis = scale[d % 7] + 12 * (d // 7)
        notes.append(root + semis)
    # In a minor key, V borrows a major third, which sounds more tense.
    if harmonic and degree % 7 == 4:
        notes[1] += 1
    return notes


def scale_range(root, scale, low, high):
    return [n for n in range(low, high + 1) if (n - root) % 12 in scale]


def make_melody(rng, root, scale, chords, bank, low, high):
    """A 16-bar tune: phrase A, A with a new ending, B, then A again.

    The chords repeat every four bars, so a phrase fits wherever it goes.
    Notes on the strong beats land on the bar's chord.
    """
    notes = scale_range(root, scale, low, high)

    def phrase(seed_bars, start_index):
        out = []
        index = start_index
        for bar in range(4):
            rhythm = bank[seed_bars[bar] % len(bank)]
            chord = {n % 12 for n in chords[bar]}
            for step, size in rhythm:
                move = rng.choice([-2, -1, -1, 1, 1, 2, 3, -3, 0])
                index = int(np.clip(index + move, 0, len(notes) - 1))
                if step % 8 == 0:
                    # Snap to the nearest chord note.
                    nearest = min(
                        (i for i, n in enumerate(notes) if n % 12 in chord),
                        key=lambda i: abs(i - index))
                    index = nearest
                out.append((bar, step, size, notes[index]))
        # End the phrase on the key's root, long.
        last_bar, last_step, _, _ = out[-1]
        roots = [i for i, n in enumerate(notes) if (n - root) % 12 == 0]
        landing = min(roots, key=lambda i: abs(i - index))
        out[-1] = (last_bar, last_step, 16 - last_step, notes[landing])
        return out

    middle = len(notes) // 2
    a = phrase([0, 1, 0, 2], middle)
    a2 = [n for n in a if n[0] < 3] + [
        n for n in phrase([0, 1, 0, 3], middle) if n[0] == 3]
    b = phrase([1, 2, 1, 3], middle + 2)
    melody = []
    for offset, part in ((0, a), (4, a2), (8, b), (12, a)):
        melody += [(bar + offset, step, size, note)
                   for bar, step, size, note in part]
    return melody


def build(spec):
    rng = np.random.default_rng(spec["seed"])
    tune = Tune(spec["bpm"], 16, spec.get("swing", 0))
    root, scale = spec["root"], spec["scale"]
    harmonic = scale is MINOR
    chords = [chord_notes(root, scale, d, harmonic)
              for d in spec["progression"]]
    step_seconds = tune.step

    # Lead melody.
    lead = spec["lead"]
    for bar, step, size, note in make_melody(
            rng, root, scale, chords, spec["rhythms"], *spec["lead_range"]):
        tune.put("lead", lead(note, size * step_seconds),
                 tune.at(bar, step), 1.0)

    for bar in range(16):
        chord = chords[bar % 4]
        # Bass.
        for step, size, which in spec["bass"]:
            note = {"r": chord[0], "f": chord[2], "o": chord[0] + 12,
                    "t": chord[1]}[which] - 24
            tune.put("bass", bass(note, size * step_seconds),
                     tune.at(bar, step), 1.0)
        # Pad.
        if spec.get("pad"):
            for note in chord:
                tune.put("pad", pad(note, 16 * step_seconds),
                         tune.at(bar, 0), 0.33)
        # Arpeggio, a quiet second voice.
        if spec.get("arp"):
            instrument, pattern = spec["arp"]
            tones = chord + [chord[0] + 12]
            for i, step in enumerate(pattern):
                note = tones[i % len(tones)] + 12
                tune.put("arp", instrument(note, 2 * step_seconds),
                         tune.at(bar, step), 1.0)
        # Drums.
        for name, steps in spec["drums"].items():
            for step in steps:
                tune.put("drums", DRUMS[name]() * spec["drum_gain"][name],
                         tune.at(bar, step), 1.0)
        # Tom fills at the end of each four bars.
        if spec.get("fill") and bar % 4 == 3:
            for i, step in enumerate((12, 13, 14, 15)):
                tune.put("drums", tom(52 - 3 * i) * 0.5, tune.at(bar, step),
                         1.0)

    return mixdown(tune, spec["mix"])


def echo(signal, delay_seconds, feedback, repeats=3):
    out = signal.copy()
    shift = int(RATE * delay_seconds)
    level = 1.0
    for k in range(1, repeats + 1):
        level *= feedback
        out += level * np.roll(signal, shift * k)
    return out


def reverb(signal, seconds=1.4, wet=0.18):
    """Circular, so the loop stays seamless."""
    n = len(signal)
    t = np.arange(int(RATE * seconds)) / RATE
    impulse = NOISE.normal(0, 1, len(t)) * np.exp(-t * 4.5)
    impulse = lowpass(impulse, 5000)
    impulse /= np.sqrt(np.sum(impulse ** 2))
    padded = np.zeros(n)
    padded[:len(impulse)] = impulse
    wet_signal = np.real(np.fft.ifft(np.fft.fft(signal) * np.fft.fft(padded)))
    return signal + wet * wet_signal


def mixdown(tune, gains):
    total = np.zeros(tune.length)
    for part, buffer in tune.parts.items():
        if part == "lead":
            buffer = echo(buffer, tune.step * 3, 0.28)
        total += buffer * gains.get(part, 1.0)
    total = reverb(total)
    # Remove rumble, circularly.
    spectrum = np.fft.rfft(total)
    hz = np.fft.rfftfreq(len(total), 1 / RATE)
    spectrum *= 1 / np.sqrt(1 + (35 / np.maximum(hz, 1e-3)) ** 4)
    total = np.fft.irfft(spectrum, len(total))
    total /= np.max(np.abs(total))
    return np.tanh(total * 1.1) * 0.85


DRUM_GAIN = {"kick": 0.9, "snare": 0.35, "clap": 0.4, "hat": 0.18,
             "shaker": 0.22}

STRAIGHT = [
    [(0, 2), (2, 2), (4, 4), (10, 2), (12, 4)],
    [(0, 3), (3, 1), (4, 2), (6, 2), (8, 4), (12, 2), (14, 2)],
    [(0, 4), (4, 4), (8, 2), (10, 2), (12, 4)],
    [(0, 2), (2, 2), (4, 2), (6, 2), (8, 8)],
]

TUNES = {
    # The hub and menus: sunny and bouncy.
    "menu": dict(
        seed=11, bpm=112, root=60, scale=MAJOR, progression=[0, 4, 5, 3],
        lead=marimba, lead_range=(67, 84), rhythms=STRAIGHT,
        bass=[(0, 4, "r"), (6, 2, "o"), (8, 4, "f"), (14, 2, "r")],
        pad=True, arp=None, swing=0.12,
        drums={"kick": [0, 8], "clap": [4, 12], "shaker": [2, 6, 10, 14]},
        drum_gain=DRUM_GAIN,
        mix={"lead": 0.42, "bass": 0.4, "pad": 0.14, "drums": 0.5}),
    # Word Battle: quick and busy, like a racing brain.
    "word_battle": dict(
        seed=23, bpm=128, root=55, scale=MAJOR, progression=[0, 5, 3, 4],
        lead=pluck, lead_range=(67, 83), rhythms=STRAIGHT,
        bass=[(s, 2, "r" if s % 4 == 0 else "o") for s in range(0, 16, 2)],
        pad=False, arp=(marimba, [0, 2, 4, 6, 8, 10, 12, 14]),
        drums={"kick": [0, 4, 8, 12], "snare": [4, 12],
               "hat": list(range(2, 16, 4)) + [7, 15]},
        drum_gain=DRUM_GAIN,
        mix={"lead": 0.4, "bass": 0.34, "arp": 0.12, "drums": 0.5}),
    # Guess the Drawing: dreamy and playful, a music box doodling.
    "guess_the_drawing": dict(
        seed=5, bpm=96, root=65, scale=MAJOR, progression=[0, 3, 5, 4],
        lead=music_box, lead_range=(72, 88), rhythms=STRAIGHT,
        bass=[(0, 8, "r"), (8, 8, "f")],
        pad=True, arp=(marimba, [0, 3, 6, 8, 11, 14]), swing=0.18,
        drums={"kick": [0, 10], "shaker": list(range(0, 16, 2))},
        drum_gain=DRUM_GAIN,
        mix={"lead": 0.42, "bass": 0.32, "pad": 0.16, "arp": 0.08,
             "drums": 0.38}),
    # The Impostor: sneaky tiptoeing in a minor key.
    "the_impostor": dict(
        seed=31, bpm=92, root=57, scale=MINOR, progression=[0, 5, 3, 4],
        lead=pizzicato, lead_range=(64, 81),
        rhythms=[
            [(0, 1), (3, 1), (6, 2), (10, 1), (12, 2)],
            [(0, 2), (4, 1), (6, 1), (8, 2), (11, 1), (14, 2)],
            [(2, 1), (4, 1), (8, 3), (12, 1), (14, 1)],
            [(0, 1), (2, 1), (4, 1), (6, 1), (8, 6)],
        ],
        bass=[(s, 2, ["r", "t", "f", "o"][(s // 2) % 4])
              for s in range(0, 16, 2)],
        pad=True, arp=(music_box, [6, 14]),
        drums={"kick": [0, 7], "snare": [8], "hat": [2, 6, 10, 14]},
        drum_gain={**DRUM_GAIN, "snare": 0.2},
        mix={"lead": 0.5, "bass": 0.42, "pad": 0.1, "arp": 0.1,
             "drums": 0.38}),
    # Most Likely To...: a funky game show.
    "most_likely_to": dict(
        seed=47, bpm=116, root=62, scale=MAJOR, progression=[0, 5, 1, 4],
        lead=brass, lead_range=(62, 79), rhythms=STRAIGHT,
        bass=[(0, 3, "r"), (3, 1, "r"), (6, 2, "o"), (8, 3, "f"),
              (11, 1, "f"), (14, 2, "t")],
        pad=False, arp=(pluck, [2, 6, 10, 14]), swing=0.2,
        drums={"kick": [0, 6, 8], "clap": [4, 12],
               "hat": list(range(0, 16, 2))},
        drum_gain=DRUM_GAIN,
        mix={"lead": 0.3, "bass": 0.42, "arp": 0.14, "drums": 0.5}),
    # Truth or Dare: drums and suspense, with a cheeky tune.
    "truth_or_dare": dict(
        seed=59, bpm=120, root=64, scale=MINOR, progression=[0, 6, 5, 6],
        lead=marimba, lead_range=(64, 81), rhythms=STRAIGHT,
        bass=[(0, 3, "r"), (3, 3, "r"), (6, 2, "o"), (8, 3, "r"),
              (11, 3, "f"), (14, 2, "o")],
        pad=True, arp=None, fill=True,
        drums={"kick": [0, 3, 8, 11], "snare": [4, 12],
               "hat": list(range(0, 16, 2))},
        drum_gain=DRUM_GAIN,
        mix={"lead": 0.42, "bass": 0.42, "pad": 0.12, "drums": 0.52}),
    # Pass the Bomb: hurried, with ticking hats like a clock.
    "pass_the_bomb": dict(
        seed=71, bpm=138, root=60, scale=MINOR, progression=[0, 3, 4, 0],
        lead=pizzicato, lead_range=(67, 84),
        rhythms=[
            [(0, 1), (2, 1), (4, 1), (6, 1), (8, 2), (12, 2)],
            [(0, 2), (3, 1), (6, 1), (8, 1), (10, 1), (12, 4)],
            [(0, 1), (1, 1), (2, 2), (8, 1), (9, 1), (10, 2), (14, 2)],
            [(0, 2), (4, 2), (8, 2), (10, 2), (12, 4)],
        ],
        bass=[(s, 2, "r" if s % 8 == 0 else "o") for s in range(0, 16, 2)],
        pad=False, arp=(marimba, [0, 3, 6, 9, 12]), fill=True,
        drums={"kick": [0, 8, 10], "snare": [4, 12],
               "hat": list(range(16))},
        drum_gain={**DRUM_GAIN, "hat": 0.12},
        mix={"lead": 0.5, "bass": 0.38, "arp": 0.1, "drums": 0.5}),
    # Dumb Charades: a bouncy, tiptoeing mime show, with drum fills like a
    # festival beat.
    "dumb_charades": dict(
        seed=83, bpm=108, root=62, scale=MAJOR, progression=[0, 3, 0, 4],
        lead=pluck, lead_range=(66, 83),
        rhythms=[
            [(0, 2), (3, 1), (4, 2), (8, 2), (11, 1), (12, 4)],
            [(0, 1), (2, 1), (4, 2), (6, 2), (8, 4), (14, 2)],
            [(0, 3), (3, 1), (6, 2), (8, 1), (10, 1), (12, 4)],
            [(0, 2), (2, 2), (4, 4), (8, 8)],
        ],
        bass=[(0, 2, "r"), (4, 2, "f"), (8, 2, "r"), (12, 2, "f")],
        pad=False, arp=(marimba, [2, 6, 10, 14]), swing=0.16, fill=True,
        drums={"kick": [0, 8], "clap": [4, 12],
               "shaker": list(range(0, 16, 2))},
        drum_gain=DRUM_GAIN,
        mix={"lead": 0.42, "bass": 0.4, "arp": 0.12, "drums": 0.5}),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, spec in TUNES.items():
        audio = build(spec)
        path = os.path.join(OUT, f"{name}.ogg")
        # In small pieces: libsndfile's Vorbis writer overflows its stack
        # on one big write.
        with sf.SoundFile(path, "w", RATE, 1, format="OGG",
                          subtype="VORBIS") as file:
            for start in range(0, len(audio), 4096):
                file.write(audio[start:start + 4096].astype(np.float32))
        print(f"{name}: {len(audio) / RATE:.1f}s, "
              f"{os.path.getsize(path) // 1024} KB")


if __name__ == "__main__":
    main()

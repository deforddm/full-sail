#!/usr/bin/env python3
"""Renders the game's music, ambience and sound effects into audio/*.mp3.
Everything is made from maths (numpy), so there are no outside sound files.
Run it by hand when the sounds change:  python3 tools/make_audio.py
(needs numpy and ffmpeg). The mp3 files are committed; tools/build.sh only packs them."""
import os, subprocess, sys
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(7)


def hz(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def tline(seconds):
    return np.arange(int(seconds * SR)) / SR


def shape_noise(n, lo, hi):
    """White noise kept only between lo and hi Hz."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / SR)
    spec *= (f >= lo) & (f <= hi)
    x = np.fft.irfft(spec, n)
    return x / (np.max(np.abs(x)) + 1e-9)


def lowpass(x, cut):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    spec *= 1.0 / (1.0 + (f / cut) ** 4)
    return np.fft.irfft(spec, len(x))


def pluck(note, dur, bright=1.0):
    """A plucked string (ukulele, harp): harmonics that die away, high ones first."""
    t = tline(dur)
    f = hz(note)
    x = np.zeros_like(t)
    for h in range(1, 9):
        if f * h > SR * 0.45:
            break
        x += np.sin(2 * np.pi * f * h * t + h) * (bright ** (h - 1)) / h * np.exp(-t * (2.2 + 1.6 * h))
    x *= np.minimum(1.0, t * 400.0)
    return x


def bell(note, dur):
    t = tline(dur)
    f = hz(note)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t * 3.0)
    x += 0.45 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 5.0)
    x += 0.25 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 8.0)
    return x * np.minimum(1.0, t * 800.0)


def flute(note, dur, vib=1.0):
    t = tline(dur + 0.12)
    f = hz(note)
    wob = 1.0 + 0.006 * vib * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1.0, t * 3.0)
    ph = 2 * np.pi * np.cumsum(f * wob) / SR
    x = np.sin(ph) + 0.28 * np.sin(2 * ph) + 0.1 * np.sin(3 * ph)
    x += 0.05 * shape_noise(len(t), 1500, 6000)
    env = np.minimum(1.0, t / 0.05) * np.minimum(1.0, (dur + 0.12 - t) / 0.12)
    return x * env * 0.7


def brass(note, dur):
    t = tline(dur + 0.08)
    f = hz(note)
    x = np.zeros_like(t)
    for h in range(1, 10):
        if f * h > SR * 0.45:
            break
        x += np.sin(2 * np.pi * f * h * t) / h ** 0.9 * np.minimum(1.0, t * (30.0 / h + 8.0))
    env = np.minimum(1.0, t / 0.03) * np.minimum(1.0, (dur + 0.08 - t) / 0.08)
    return x * env * 0.4


def pad(note, dur):
    t = tline(dur + 0.4)
    f = hz(note)
    x = np.zeros_like(t)
    for d in (-0.004, 0.0, 0.004):
        x += np.sin(2 * np.pi * f * (1 + d) * t) + 0.3 * np.sin(2 * np.pi * 2 * f * (1 + d) * t)
    env = np.minimum(1.0, t / 0.35) * np.minimum(1.0, (dur + 0.4 - t) / 0.4)
    return x * env * 0.2


def bass(note, dur):
    t = tline(dur)
    f = hz(note)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 2 * f * t) + 0.12 * np.sin(2 * np.pi * 3 * f * t)
    return x * np.minimum(1.0, t * 200.0) * np.exp(-t * 2.5) * np.minimum(1.0, (dur - t) * 40.0)


def kick():
    t = tline(0.28)
    f = 45.0 + 90.0 * np.exp(-t * 28.0)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 14.0)


def shaker(amount=1.0):
    t = tline(0.09)
    return shape_noise(len(t), 4000, 12000) * np.exp(-t * 55.0) * 0.5 * amount


def snare():
    t = tline(0.2)
    return (shape_noise(len(t), 900, 9000) * np.exp(-t * 26.0) + 0.5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30.0)) * 0.7


def block(f=900.0):
    t = tline(0.08)
    return np.sin(2 * np.pi * f * t) * np.exp(-t * 60.0)


class Track:
    def __init__(self, seconds):
        self.x = np.zeros(int(seconds * SR) + SR * 3)

    def add(self, at, sound, vol=1.0):
        i = int(at * SR)
        if i < 0 or i >= len(self.x):
            return
        n = min(len(sound), len(self.x) - i)
        self.x[i:i + n] += sound[:n] * vol


def reverb(x, wet=0.22, seconds=1.4):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t * 4.5)
    ir[:int(0.012 * SR)] = 0.0
    ir = lowpass(ir, 5000.0)
    size = 1
    while size < len(x) + n:
        size *= 2
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:len(x)]
    y /= (np.max(np.abs(y)) + 1e-9)
    return x + y * wet * np.max(np.abs(x))


def finish(x, seconds, fade_in=0.0, fade_out=1.5, level=0.85):
    x = x[:int(seconds * SR)].copy()
    if fade_in > 0:
        k = int(fade_in * SR)
        x[:k] *= np.linspace(0.0, 1.0, k)
    k = int(fade_out * SR)
    x[-k:] *= np.linspace(1.0, 0.0, k)
    x = np.tanh(x / (np.max(np.abs(x)) + 1e-9) * 1.4) / np.tanh(1.4)
    return x * level


def save(name, x, bitrate="64k"):
    os.makedirs(OUT, exist_ok=True)
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2").tobytes()
    path = os.path.join(OUT, name + ".mp3")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-codec:a", "libmp3lame", "-b:a", bitrate, path], input=pcm, check=True)
    print("%-10s %6.1f s  peak %.2f  rms %.3f  %6d bytes" % (name, len(x) / SR, np.max(np.abs(x)), np.sqrt(np.mean(x ** 2)), os.path.getsize(path)))


# ----------------------------------------------------------------------------- music

MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]


def deg(root, scale, d):
    """Scale step d (0 = root, 7 = an octave up, negatives go down) as a note number."""
    return root + scale[d % 7] + 12 * (d // 7)


def song(bpm, bars, beats, chords, melody, root, scale, style):
    """chords: one scale step per bar. melody: per bar a list of (start beat, length in beats, scale step)."""
    beat = 60.0 / bpm
    bar = beat * beats
    tr = Track(bar * bars + 2.0)
    for b in range(bars):
        at = b * bar
        ch = chords[b % len(chords)]
        triad = [deg(root, scale, ch), deg(root, scale, ch + 2), deg(root, scale, ch + 4)]
        low = deg(root - 24, scale, ch)
        last = b == bars - 1
        if style == "island":
            # bouncy bass, off-beat ukulele strums, shaker, woodblock
            for k in range(beats):
                tr.add(at + k * beat, bass(low if k % 2 == 0 else low + 7, beat * 0.9), 0.55)
                if not last:
                    for j, n in enumerate(triad):
                        tr.add(at + (k + 0.5) * beat + j * 0.012, pluck(n, 0.5, 0.8), 0.2)
                    tr.add(at + k * beat, shaker(0.6), 0.25)
                    tr.add(at + (k + 0.5) * beat, shaker(1.0), 0.3)
            if not last:
                tr.add(at, kick(), 0.5)
                tr.add(at + 2 * beat, kick(), 0.4)
                tr.add(at + 1 * beat, block(1050), 0.12)
                tr.add(at + 3 * beat, block(840), 0.12)
        elif style == "sea":
            # rolling harp arpeggios over long bass notes, like swells
            tr.add(at, bass(low, bar * 0.95), 0.5)
            tr.add(at, pad(triad[0] - 12, bar), 0.45)
            tr.add(at, pad(triad[2] - 12, bar), 0.35)
            order = [0, 1, 2, 1, 2, 1] if beats == 6 else [0, 1, 2, 1]
            for k in range(beats):
                n = triad[order[k % len(order)]] + (12 if k >= beats // 2 else 0)
                tr.add(at + k * beat, pluck(n, 1.4, 0.7), 0.3)
            tr.add(at, shaker(0.5), 0.12)
        elif style == "night":
            tr.add(at, pad(triad[0] - 12, bar), 0.6)
            tr.add(at, pad(triad[1] - 12, bar), 0.45)
            tr.add(at, pad(triad[2] - 12, bar), 0.45)
            tr.add(at, bass(low, bar * 0.9), 0.35)
            for k in range(beats):
                if k % 2 == 1:
                    tr.add(at + k * beat, pluck(triad[k % 3] + 12, 1.6, 0.5), 0.14)
        elif style == "toy":
            # a music box waltz: soft oom-pah-pah on plucked strings and a ticking clockwork
            tr.add(at, bass(low + 12, beat * 0.8), 0.35)
            for k in range(1, beats):
                for j, n in enumerate(triad):
                    tr.add(at + k * beat + j * 0.01, pluck(n, 0.45, 0.6), 0.13)
            for k in range(beats):
                tr.add(at + k * beat, block(1500 if k == 0 else 1250), 0.06)
        elif style == "spooky":
            # a tiptoe waltz: one low note, then two soft plucks, a ticking woodblock and a far-off shiver
            tr.add(at, bass(low + 12, beat * 0.7), 0.42)
            for k in range(1, beats):
                for j, n in enumerate(triad):
                    tr.add(at + k * beat + j * 0.008, pluck(n, 0.22, 0.5), 0.12)
            tr.add(at + 2 * beat, block(700), 0.07)
            if b % 4 == 3 and not last:
                tr.add(at, pad(triad[0] - 12, bar), 0.28)
                tr.add(at + 2.5 * beat, shaker(1.2), 0.1)
        elif style == "dino":
            # stomping drums, a walking bass and a hollow marimba, like big feet on old ground
            for k in range(beats):
                tr.add(at + k * beat, bass(low if k % 2 == 0 else low + 7, beat * 0.8), 0.5)
                tr.add(at + k * beat, shaker(0.5), 0.14)
                tr.add(at + (k + 0.5) * beat, shaker(0.9), 0.18)
            tr.add(at, kick(), 0.65)
            tr.add(at + 1.5 * beat, kick(), 0.4)
            tr.add(at + 2 * beat, kick(), 0.55)
            tr.add(at + 3 * beat, block(420), 0.2)
            tr.add(at + 3.5 * beat, block(330), 0.22)
            if not last:
                for k in range(beats * 2):
                    n = triad[[0, 2, 1, 2][k % 4]]
                    tr.add(at + k * beat * 0.5, pluck(n, 0.3, 0.35), 0.13)
        elif style == "boss":
            # galloping bass, drums, stabs
            for k in range(beats * 2):
                step = at + k * beat * 0.5
                tr.add(step, bass(low + (12 if k % 4 == 3 else 0), beat * 0.45), 0.6)
                tr.add(step, shaker(1.0 if k % 2 else 0.5), 0.22)
            for k in range(beats):
                tr.add(at + k * beat, kick(), 0.6)
                if k % 2 == 1:
                    tr.add(at + k * beat, snare(), 0.4)
            for j, n in enumerate(triad):
                tr.add(at, brass(n - 12, beat * 0.4), 0.25)
                tr.add(at + beat * 1.5, brass(n - 12, beat * 0.4), 0.2)
        for (start, length, d) in melody[b % len(melody)]:
            n = deg(root, scale, d)
            when = at + start * beat
            if style == "island":
                tr.add(when, flute(n + 12, length * beat * 0.92), 0.5)
                tr.add(when, pluck(n + 12, length * beat + 0.3, 0.9), 0.22)
            elif style == "sea":
                tr.add(when, flute(n + 12, length * beat * 0.97, 1.3), 0.5)
            elif style == "night":
                tr.add(when, bell(n + 12, length * beat + 1.2), 0.33)
            elif style == "dino":
                tr.add(when, pluck(n + 12, length * beat + 0.25, 0.45), 0.42)
                tr.add(when, block(440.0 * 2.0 ** ((n + 12 - 69) / 12.0)), 0.16)
                tr.add(when, flute(n, length * beat * 0.9), 0.22)
            elif style == "spooky":
                tr.add(when, bell(n + 12, length * beat + 0.7), 0.3)
                tr.add(when, flute(n + 12, length * beat * 0.95, 1.6), 0.2)
            elif style == "toy":
                tr.add(when, bell(n + 24, length * beat + 0.9), 0.3)
                tr.add(when, pluck(n + 12, length * beat + 0.2, 1.0), 0.12)
            else:
                tr.add(when, brass(n, length * beat * 0.85), 0.5)
                tr.add(when, pluck(n + 12, length * beat, 1.0), 0.2)
    return tr.x, bar * bars


def music():
    # Island day: a bright, bouncy tune in C. (start beat, beats long, scale step)
    a1 = [(0, 1, 4), (1, 0.5, 5), (1.5, 0.5, 4), (2, 1, 2), (3, 1, 0)]
    a2 = [(0, 1, 1), (1, 0.5, 2), (1.5, 0.5, 1), (2, 1, -1), (3, 1, -3)]
    a3 = [(0, 1, 2), (1, 0.5, 4), (1.5, 0.5, 5), (2, 1, 7), (3, 0.5, 5), (3.5, 0.5, 4)]
    a4 = [(0, 1, 3), (1, 1, 2), (2, 2, 1)]
    a5 = [(0, 1, 4), (1, 0.5, 5), (1.5, 0.5, 4), (2, 1, 2), (3, 1, 4)]
    a6 = [(0, 1, 5), (1, 0.5, 7), (1.5, 0.5, 5), (2, 1, 4), (3, 1, 2)]
    a7 = [(0, 0.5, 3), (0.5, 0.5, 4), (1, 1, 5), (2, 0.5, 4), (2.5, 0.5, 2), (3, 1, 1)]
    a8 = [(0, 3, 0)]
    b1 = [(0, 1.5, 7), (1.5, 0.5, 6), (2, 1, 5), (3, 1, 4)]
    b2 = [(0, 1.5, 5), (1.5, 0.5, 4), (2, 2, 2)]
    b3 = [(0, 1, 3), (1, 1, 5), (2, 1, 7), (3, 1, 8)]
    b4 = [(0, 1, 7), (1, 1, 6), (2, 2, 4)]
    b5 = [(0, 1.5, 7), (1.5, 0.5, 6), (2, 1, 5), (3, 1, 7)]
    b6 = [(0, 1.5, 9), (1.5, 0.5, 8), (2, 2, 7)]
    b7 = [(0, 0.5, 5), (0.5, 0.5, 6), (1, 1, 7), (2, 0.5, 4), (2.5, 0.5, 2), (3, 1, 1)]
    mel = [a1, a2, a3, a4, a5, a6, a7, a8, b1, b2, b3, b4, b5, b6, b7, a8, a1, a2, a3, a4, a5, a6, a7, a8]
    ch = [0, 4, 0, 4, 0, 3, 4, 0, 3, 0, 3, 4, 3, 0, 4, 0, 0, 4, 0, 4, 0, 3, 4, 0]
    x, n = song(112, 24, 4, ch, mel, 60, MAJOR, "island")
    save("music_island", finish(reverb(x, 0.16), n + 1.2), "72k")

    # Open sea: wide and rolling, in D, six beats to the bar
    s1 = [(0, 3, 4), (3, 2, 2), (5, 1, 4)]
    s2 = [(0, 3, 5), (3, 3, 4)]
    s3 = [(0, 2, 2), (2, 1, 4), (3, 3, 7)]
    s4 = [(0, 4, 6), (4, 2, 4)]
    s5 = [(0, 3, 4), (3, 2, 5), (5, 1, 7)]
    s6 = [(0, 3, 8), (3, 3, 7)]
    s7 = [(0, 2, 5), (2, 1, 4), (3, 2, 2), (5, 1, 1)]
    s8 = [(0, 5, 0)]
    x, n = song(132, 16, 6, [0, 5, 3, 4, 0, 5, 3, 0, 5, 3, 0, 4, 5, 3, 4, 0], [s1, s2, s3, s4, s5, s6, s7, s8, s2, s3, s1, s4, s5, s6, s7, s8], 62, MAJOR, "sea")
    save("music_sea", finish(reverb(x, 0.3), n + 1.5), "72k")

    # Night: slow bells over soft chords, in A minor
    n1 = [(0, 2, 4), (2, 2, 2)]
    n2 = [(0, 1, 3), (1, 1, 2), (2, 2, 0)]
    n3 = [(0, 2, 2), (2, 1, 4), (3, 1, 5)]
    n4 = [(0, 3, 4)]
    n5 = [(0, 2, 7), (2, 2, 5)]
    n6 = [(0, 1, 4), (1, 1, 5), (2, 2, 2)]
    n7 = [(0, 2, 3), (2, 1, 2), (3, 1, 1)]
    n8 = [(0, 3, 0)]
    x, n = song(66, 12, 4, [0, 5, 3, 4, 0, 5, 3, 0, 5, 3, 4, 0], [n1, n2, n3, n4, n5, n6, n7, n8, n1, n2, n7, n8], 57, MINOR, "night")
    save("music_night", finish(reverb(x, 0.4, 2.0), n + 2.0, 1.0, 2.5, 0.75), "64k")

    # Boss fight: fast and urgent, in E minor
    f1 = [(0, 0.5, 0), (0.5, 0.5, 0), (1, 0.5, 2), (1.5, 0.5, 0), (2, 1, 4), (3, 1, 3)]
    f2 = [(0, 0.5, 2), (0.5, 0.5, 2), (1, 0.5, 4), (1.5, 0.5, 2), (2, 1, 5), (3, 1, 4)]
    f3 = [(0, 1, 7), (1, 0.5, 6), (1.5, 0.5, 5), (2, 1, 4), (3, 0.5, 2), (3.5, 0.5, 3)]
    f4 = [(0, 1.5, 4), (1.5, 0.5, 3), (2, 2, 1)]
    f5 = [(0, 0.5, 7), (0.5, 0.5, 7), (1, 0.5, 9), (1.5, 0.5, 7), (2, 1, 8), (3, 1, 7)]
    f6 = [(0, 1, 5), (1, 1, 4), (2, 1, 3), (3, 1, 2)]
    f7 = [(0, 0.5, 4), (0.5, 0.5, 5), (1, 1, 6), (2, 0.5, 7), (2.5, 0.5, 6), (3, 1, 4)]
    f8 = [(0, 3, 0)]
    x, n = song(150, 16, 4, [0, 0, 5, 4, 0, 3, 4, 0, 5, 6, 0, 4, 3, 5, 4, 0], [f1, f2, f3, f4, f5, f6, f7, f8, f1, f2, f3, f4, f5, f6, f7, f8], 52, MINOR, "boss")
    save("music_boss", finish(reverb(x, 0.14), n + 0.8, 0.0, 0.8), "72k")


# ----------------------------------------------------------------------------- ambience

def ambience():
    # Waves on a beach: hiss that swells and falls back, three waves, quiet at both ends
    secs = 18.0
    t = tline(secs)
    x = np.zeros_like(t)
    for (start, length, size) in [(0.6, 6.0, 1.0), (6.2, 5.6, 0.8), (11.6, 5.8, 0.95)]:
        k = np.clip((t - start) / length, 0.0, 1.0)
        swell = np.sin(np.pi * k ** 0.6) ** 2
        x += shape_noise(len(t), 200, 2400) * swell * size * 0.6
        x += shape_noise(len(t), 2400, 9000) * swell ** 3 * size * 0.35
    x += shape_noise(len(t), 60, 300) * 0.12 * (0.6 + 0.4 * np.sin(2 * np.pi * t / 9.0))
    save("amb_waves", finish(x, secs, 0.5, 0.6, 0.6), "64k")

    # Night crickets: thin chirps in little bursts, and a distant frog now and then
    secs = 12.0
    t = tline(secs)
    x = np.zeros_like(t)
    for voice, (f, rate, gap) in enumerate([(4300.0, 28.0, 0.9), (4900.0, 33.0, 1.3), (3800.0, 24.0, 1.7)]):
        gate = (np.sin(2 * np.pi * rate * t) > 0.2) * ((t + voice * 0.37) % gap < gap * 0.45)
        x += np.sin(2 * np.pi * f * t) * lowpass(gate.astype(float), 900.0) * (0.3 - voice * 0.07)
    for at in (2.4, 7.9):
        tt = tline(0.22)
        croak = np.sin(2 * np.pi * 170 * tt) * (np.sin(2 * np.pi * 34 * tt) > 0) * np.exp(-tt * 9.0)
        i = int(at * SR)
        x[i:i + len(croak)] += croak * 0.25
    save("amb_night", finish(reverb(x, 0.25), secs, 0.6, 0.8, 0.45), "64k")

    # Open sea wind and hull creak
    secs = 16.0
    t = tline(secs)
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * t / 8.0 + 1.0) * np.sin(2 * np.pi * t / 5.3)
    x = shape_noise(len(t), 150, 1200) * gust * 0.5 + shape_noise(len(t), 1200, 5000) * gust ** 2 * 0.2
    for at in (3.1, 9.4, 13.0):
        tt = tline(0.5)
        creak = np.sin(2 * np.pi * (240 + 60 * np.sin(2 * np.pi * 3 * tt)) * tt) * (np.sin(2 * np.pi * 41 * tt) > 0.3) * np.sin(np.pi * tt / 0.5)
        i = int(at * SR)
        x[i:i + len(creak)] += creak * 0.12
    save("amb_sea", finish(x, secs, 0.8, 0.8, 0.55), "64k")


# ----------------------------------------------------------------------------- effects

def seq(parts, gap=0.0):
    out = []
    for p in parts:
        out.append(p)
        if gap > 0:
            out.append(np.zeros(int(gap * SR)))
    return np.concatenate(out)


def one(x, level=0.85, wet=0.0):
    x = np.concatenate([x, np.zeros(int(0.05 * SR + (0.5 * SR if wet > 0 else 0)))])
    if wet > 0:
        x = reverb(x, wet, 0.6)
    k = int(0.02 * SR)
    x[-k:] *= np.linspace(1.0, 0.0, k)
    return x / (np.max(np.abs(x)) + 1e-9) * level


def effects():
    tr = Track(0.6)
    tr.add(0.0, bell(88, 0.3), 0.7)
    tr.add(0.07, bell(93, 0.45), 0.8)
    save("shell", one(tr.x[:int(0.55 * SR)]))

    tr = Track(0.7)
    tr.add(0.0, bell(83, 0.2) + 0.3 * pluck(83, 0.2, 1.0), 0.8)
    tr.add(0.08, bell(88, 0.55) + 0.3 * pluck(88, 0.55, 1.0), 0.9)
    save("coin", one(tr.x[:int(0.65 * SR)]))

    def woof(f0, f1, secs):
        t = tline(secs)
        f = np.linspace(f0, f1, len(t))
        ph = 2 * np.pi * np.cumsum(f) / SR
        voice = sum(np.sin(ph * h) / h for h in range(1, 7))
        voice = lowpass(voice * (1.0 + 0.6 * np.sin(2 * np.pi * 70 * t)), 1900.0)
        rasp = shape_noise(len(t), 500, 2500) * 0.5
        return (voice + rasp) * np.sin(np.pi * np.minimum(1.0, t / secs)) ** 0.5 * np.exp(-t * 6.0)
    save("bark", one(seq([woof(330, 210, 0.13), np.zeros(int(0.07 * SR)), woof(360, 220, 0.16)])))

    t = tline(0.42)
    f = np.where(t < 0.18, 1500 + 4500 * t, 2310 - 1800 * (t - 0.18))
    wh = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.minimum(1.0, t * 60) * np.minimum(1.0, (0.42 - t) * 30)
    save("whistle", one(wh + 0.06 * shape_noise(len(t), 2000, 8000) * np.minimum(1.0, (0.42 - t) * 30), 0.45))

    t = tline(0.3)
    thud = np.sin(2 * np.pi * np.cumsum(60 + 140 * np.exp(-t * 30)) / SR) * np.exp(-t * 16)
    save("hit", one(thud + shape_noise(len(t), 300, 3000) * np.exp(-t * 40) * 0.6))

    def scrape():
        tt = tline(0.11)
        return shape_noise(len(tt), 700, 5000) * np.sin(np.pi * tt / 0.11) ** 2
    save("dig", one(seq([scrape(), scrape() * 0.85, scrape()], 0.06), 0.75))

    tr = Track(0.9)
    tr.add(0.0, shape_noise(int(0.06 * SR), 500, 4000) * np.exp(-tline(0.06) * 50), 0.7)
    for i, n in enumerate([76, 81, 85, 88, 93]):
        tr.add(0.05 + i * 0.055, bell(n, 0.4), 0.6)
    save("defeat", one(tr.x[:int(0.8 * SR)], 0.85, 0.2))

    tr = Track(1.8)
    for i, n in enumerate([60, 64, 67]):
        tr.add(i * 0.12, brass(n + 12, 0.11), 0.8)
    for n in (72, 76, 79, 84):
        tr.add(0.36, brass(n, 0.7), 0.5)
    tr.add(0.36, bell(96, 0.9), 0.4)
    save("fanfare", one(tr.x[:int(1.25 * SR)], 0.85, 0.25))

    tr = Track(1.6)
    for i, n in enumerate([62, 66, 69, 74, 78, 81, 86]):
        tr.add(i * 0.07, pluck(n, 1.0, 0.8), 0.6)
    save("sail", one(tr.x[:int(1.3 * SR)], 0.8, 0.3))

    t = tline(2.4)
    rumble = shape_noise(len(t), 25, 140) * (np.exp(-t * 1.3) + 0.5 * np.exp(-((t - 0.9) ** 2) * 6.0))
    crack = shape_noise(len(t), 800, 7000) * np.exp(-t * 16.0) * 0.8
    save("thunder", one(rumble + crack, 0.9))

    tr = Track(1.6)
    def hoot(f, secs):
        tt = tline(secs)
        return np.sin(2 * np.pi * f * tt) * np.sin(np.pi * tt / secs) ** 1.5
    tr.add(0.0, hoot(392, 0.3), 0.7)
    tr.add(0.42, hoot(330, 0.55), 0.7)
    tr.add(0.0, pad(57, 1.0), 0.6)
    save("night", one(tr.x[:int(1.4 * SR)], 0.7, 0.35))

    # New sounds
    t = tline(0.07)
    step = np.sin(2 * np.pi * np.cumsum(90 + 80 * np.exp(-t * 60)) / SR) * np.exp(-t * 50) + shape_noise(len(t), 400, 2500) * np.exp(-t * 70) * 0.5
    save("step", one(step, 0.55))

    save("click", one(block(1250) + 0.5 * block(1900), 0.5))

    t = tline(0.9)
    f = 95 + 45 * np.sin(2 * np.pi * 2.2 * t) * np.exp(-t * 2)
    ph = 2 * np.pi * np.cumsum(f) / SR
    growl = sum(np.sin(ph * h) / h for h in range(1, 12)) * (1.0 + 0.8 * np.sin(2 * np.pi * 31 * t))
    growl = lowpass(growl, 1400.0) + shape_noise(len(t), 300, 2200) * 0.5
    save("roar", one(growl * np.sin(np.pi * t / 0.9) ** 0.7, 0.9, 0.2))

    t = tline(0.7)
    spl = shape_noise(len(t), 500, 8000) * np.exp(-t * 7.0) * np.minimum(1.0, t * 40) + shape_noise(len(t), 100, 500) * np.exp(-t * 12.0)
    save("splash", one(spl, 0.75))

    tr = Track(1.2)
    for i, n in enumerate([84, 88, 91, 96, 100]):
        tr.add(i * 0.045, bell(n, 0.5), 0.5)
    save("sparkle", one(tr.x[:int(0.8 * SR)], 0.7, 0.3))

    tr = Track(1.6)
    for i, n in enumerate([67, 72, 76, 79, 84]):
        tr.add(i * 0.09, pluck(n, 0.8, 0.9) + bell(n + 12, 0.8) * 0.5, 0.6)
    save("levelup", one(tr.x[:int(1.2 * SR)], 0.8, 0.3))

    t = tline(0.35)
    save("thump", one(np.sin(2 * np.pi * np.cumsum(50 + 60 * np.exp(-t * 20)) / SR) * np.exp(-t * 11) + shape_noise(len(t), 200, 1500) * np.exp(-t * 30) * 0.4, 0.85))


def toys():
    # Boing for the bouncy mushrooms: a springy note that sweeps up and wobbles
    d = 0.55
    t = np.arange(int(d * SR)) / SR
    f = 150 + 420 * (1 - np.exp(-t * 9.0)) + 35 * np.sin(2 * np.pi * 11 * t) * np.exp(-t * 3.0)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph)) * np.exp(-t * 4.5) * np.clip(t * 200, 0, 1)
    save("boing", one(x, 0.8, 0.08))
    # Tick for the last seconds of a Coin Dash: a short woody click with a pitch
    d = 0.09
    t = np.arange(int(d * SR)) / SR
    x = (np.sin(2 * np.pi * 1250 * t) + 0.5 * np.sin(2 * np.pi * 2500 * t)) * np.exp(-t * 60.0)
    save("tick", one(x, 0.7, 0.0))
    # Squeak for a startled little animal: two quick chirps sliding up
    parts = []
    for f0 in [900.0, 1150.0]:
        d = 0.09
        t = np.arange(int(d * SR)) / SR
        f = f0 * (1.0 + 0.5 * t / d)
        parts.append(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / d) ** 2)
        parts.append(np.zeros(int(0.03 * SR)))
    save("squeak", one(np.concatenate(parts), 0.6, 0.05))


def lava():
    # Lava field: a deep rumble that swells, slow thick bubbles, a hiss now and then
    secs = 16.0
    t = tline(secs)
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * t / 8.0) * np.sin(2 * np.pi * t / 5.3 + 1.1)
    x = shape_noise(len(t), 30, 140) * swell * 1.1
    x += shape_noise(len(t), 140, 500) * 0.18 * swell
    rs = np.random.RandomState(11)
    at = 0.3
    while at < secs - 0.6:
        d = rs.uniform(0.09, 0.2)
        tt = np.arange(int(d * SR)) / SR
        f0 = rs.uniform(90, 190)
        blob = np.sin(2 * np.pi * (f0 * tt + 0.5 * f0 * 1.6 * tt * tt / d)) * np.sin(np.pi * tt / d) ** 2
        i = int(at * SR)
        x[i:i + len(blob)] += blob[:max(0, len(x) - i)] * rs.uniform(0.25, 0.55)
        at += rs.uniform(0.25, 1.1)
    for at in [3.1, 9.4, 13.2]:
        d = 1.3
        n = int(d * SR)
        tt = np.arange(n) / SR
        hiss = shape_noise(n, 2500, 7000) * np.exp(-tt * 3.0) * np.clip(tt * 30, 0, 1) * 0.16
        i = int(at * SR)
        x[i:i + n] += hiss[:max(0, len(x) - i)]
    save("amb_lava", finish(x, secs, 0.8, 0.8, 0.5), "64k")


def extra():
    """Sounds added after the first batch. Kept apart so the older files are not re-rendered."""
    # The Far Sea: slow, strange and grand, in D minor, six beats to the bar
    m1 = [(0, 3, 0), (3, 2, 2), (5, 1, 4)]
    m2 = [(0, 4, 5), (4, 2, 4)]
    m3 = [(0, 2, 7), (2, 1, 5), (3, 3, 4)]
    m4 = [(0, 5, 2)]
    m5 = [(0, 3, 4), (3, 2, 5), (5, 1, 7)]
    m6 = [(0, 3, 9), (3, 3, 7)]
    m7 = [(0, 2, 5), (2, 1, 4), (3, 2, 2), (5, 1, 1)]
    m8 = [(0, 5, 0)]
    x, n = song(100, 16, 6, [0, 5, 3, 4, 0, 6, 3, 0, 5, 3, 6, 4, 0, 5, 4, 0], [m1, m2, m3, m4, m5, m6, m7, m8, m5, m6, m3, m4, m1, m2, m7, m8], 50, MINOR, "sea")
    save("music_far", finish(reverb(x, 0.38, 1.8), n + 1.8, 0.5, 2.0, 0.8), "64k")

    # Forest birds: little chirps and trills over a faint rustle of leaves
    secs = 14.0
    t = tline(secs)
    rs = np.random.RandomState(7)
    x = shape_noise(len(t), 1500, 6000) * 0.05 * (0.6 + 0.4 * np.sin(2 * np.pi * t / 6.0))
    at = 0.4
    while at < secs - 1.2:
        base = rs.uniform(2300, 4200)
        notes = rs.randint(2, 6)
        vol = rs.uniform(0.12, 0.3)
        for k in range(notes):
            d = rs.uniform(0.06, 0.13)
            tt = tline(d)
            f = base * (1.0 + rs.uniform(-0.12, 0.25) * tt / d) + rs.uniform(-200, 200)
            chirp = np.sin(2 * np.pi * np.cumsum(np.full(len(tt), 1.0) * f) / SR) * np.sin(np.pi * tt / d) ** 2
            i = int((at + k * (d + 0.03)) * SR)
            x[i:i + len(chirp)] += chirp[:max(0, len(x) - i)] * vol
        at += rs.uniform(0.7, 1.9)
    save("amb_birds", finish(reverb(x, 0.2), secs, 0.6, 0.8, 0.4), "64k")

    # High cold wind: long gusts with a thin whistle riding on top
    secs = 16.0
    t = tline(secs)
    gust = 0.5 + 0.5 * np.sin(2 * np.pi * t / 7.0) * np.sin(2 * np.pi * t / 4.1 + 0.7)
    x = shape_noise(len(t), 200, 900) * (0.35 + 0.5 * gust) * 0.6
    x += shape_noise(len(t), 900, 3200) * gust ** 2 * 0.3
    whistle = np.sin(2 * np.pi * np.cumsum(820 + 240 * gust + 30 * np.sin(2 * np.pi * 0.9 * t)) / SR)
    x += whistle * np.clip(gust - 0.45, 0.0, 1.0) ** 2 * 0.22
    save("amb_wind", finish(x, secs, 0.8, 0.8, 0.5), "64k")

    # Ghost Ship: three airy notes sinking, with a long tail
    tr = Track(2.4)
    for i, n in enumerate([76, 72, 69]):
        tr.add(i * 0.42, flute(n, 0.75, 2.5), 0.6)
        tr.add(i * 0.42, pad(n - 12, 0.9), 0.2)
    save("ghost", one(tr.x[:int(1.9 * SR)], 0.7, 0.45))

    # Old Blue: a slow whale song, one long rising and falling call
    t = tline(1.8)
    f = 150 + 130 * np.sin(np.pi * t / 1.8) ** 2 + 8 * np.sin(2 * np.pi * 5 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    call = (np.sin(ph) + 0.3 * np.sin(2 * ph)) * np.sin(np.pi * t / 1.8) ** 0.8
    save("whale", one(call, 0.8, 0.4))

    # Gulls: two short falling cries
    def cry(dur, top):
        tt = tline(dur)
        ff = top - 900 * (tt / dur) ** 1.5 + 60 * np.sin(2 * np.pi * 28 * tt)
        pp = 2 * np.pi * np.cumsum(ff) / SR
        return (np.sin(pp) + 0.4 * np.sin(2 * pp)) * np.sin(np.pi * tt / dur) ** 0.6
    save("gull", one(seq([cry(0.22, 2600), np.zeros(int(0.08 * SR)), cry(0.3, 2400)]), 0.5, 0.15))

    # Ship's bell and the keeper's thank-you: two clear strokes
    tr = Track(1.6)
    tr.add(0.0, bell(81, 0.9), 0.8)
    tr.add(0.28, bell(81, 1.1), 0.8)
    save("bell", one(tr.x[:int(1.4 * SR)], 0.8, 0.2))


def critters():
    """Sounds for the animals and the boss tricks."""
    # Croak for a frog: two low rasping notes
    parts = []
    for f0, d in [(170.0, 0.16), (150.0, 0.22)]:
        t = np.arange(int(d * SR)) / SR
        buzz = np.sign(np.sin(2 * np.pi * 38 * t)) * 0.5 + 0.5
        tone = np.sin(2 * np.pi * f0 * t) + 0.5 * np.sin(2 * np.pi * f0 * 2.02 * t) + 0.3 * np.sin(2 * np.pi * f0 * 3.1 * t)
        parts.append(tone * buzz * np.sin(np.pi * t / d) ** 1.5)
        parts.append(np.zeros(int(0.05 * SR)))
    save("croak", one(lowpass(np.concatenate(parts), 1800), 0.7, 0.05))
    # Chime for a new animal friend or a shooting star: three little bells going up
    tr = Track(1.2)
    for k, note in enumerate([84, 88, 91]):
        tr.add(0.09 * k, bell(note, 0.7), 0.6)
    save("chime", one(tr.x[:int(1.1 * SR)], 0.7, 0.2))
    # Whoosh for the Lava Drake's deep breath: air rushing in, rising in pitch
    d = 1.3
    n = int(d * SR)
    t = np.arange(n) / SR
    air = shape_noise(n, 300, 2600) * (0.25 + 0.75 * t / d) ** 2
    hiss = shape_noise(n, 2600, 7000) * (t / d) ** 3 * 0.6
    x = (air + hiss) * np.sin(np.pi * np.clip(t / d, 0, 1) ** 0.7)
    save("whoosh", one(x, 0.75, 0.12))
    # Clunk and unwinding spring for the Tin Titan running down
    d = 0.9
    t = np.arange(int(d * SR)) / SR
    f = 620 * np.exp(-t * 2.4) + 70
    spring = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.exp(-t * 2.2) * 0.35
    ticks = np.zeros_like(t)
    for k in range(9):
        at = int((0.05 + 0.085 * k * (1.0 + 0.09 * k)) * SR)
        if at + 400 < len(ticks):
            tt = np.arange(400) / SR
            ticks[at:at + 400] += np.sin(2 * np.pi * (1500 - 90 * k) * tt) * np.exp(-tt * 180.0)
    clunk = np.sin(2 * np.pi * 95 * t) * np.exp(-t * 16.0)
    save("clunk", one(lowpass(spring, 2400) + ticks * 0.6 + clunk, 0.75, 0.08))


def party():
    """A cheer for a fame mark or a hazard chest, and a happy yip for Biscuit's tricks."""
    # Cheer: a small crowd going "yaaay", a swell of voice-like noise with a few claps on top
    d = 1.6
    n = int(d * SR)
    t = np.arange(n) / SR
    swell = np.sin(np.pi * np.clip(t / d, 0, 1) ** 0.6) ** 1.2
    voices = np.zeros(n)
    rng = np.random.default_rng(7)
    for k in range(9):
        f0 = rng.uniform(220.0, 420.0)
        glide = 1.0 + 0.25 * np.clip(t / 0.35, 0, 1) - 0.08 * t / d
        wob = 1.0 + 0.012 * np.sin(2 * np.pi * rng.uniform(4.5, 6.5) * t + rng.uniform(0, 6.28))
        ph = 2 * np.pi * np.cumsum(f0 * glide * wob) / SR
        voices += (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph) + 0.15 * np.sin(4 * ph)) / 9.0
    breath = shape_noise(n, 700, 3200) * 0.35
    claps = np.zeros(n)
    for k in range(14):
        at = int(rng.uniform(0.15, 1.3) * SR)
        tt = np.arange(900) / SR
        claps[at:at + 900] += shape_noise(900, 1200, 5000) * np.exp(-tt * 70.0) * rng.uniform(0.3, 0.7)
    save("cheer", one(lowpass((voices * 0.8 + breath) * swell, 4200) + claps * 0.5, 0.7, 0.18))
    # Yip: two quick, bright, rising barks
    parts = []
    for f0, f1, dd in [(520.0, 900.0, 0.11), (600.0, 1050.0, 0.13)]:
        tt = np.arange(int(dd * SR)) / SR
        f = f0 + (f1 - f0) * (tt / dd) ** 0.6
        ph = 2 * np.pi * np.cumsum(f) / SR
        tone = np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph)
        parts.append(tone * np.sin(np.pi * tt / dd) ** 0.8)
        parts.append(np.zeros(int(0.06 * SR)))
    save("yip", one(lowpass(np.concatenate(parts), 5000), 0.65, 0.06))


def ground():
    """Footsteps for special ground: a snow crunch and a soft wet squelch."""
    # Crunch: a short burst of gritty noise, two quick crackles as the snow packs down
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    grit = shape_noise(n, 1400, 6000) * (np.exp(-t * 34.0) + 0.6 * np.exp(-np.abs(t - 0.05) * 60.0))
    thud = np.sin(2 * np.pi * 110 * t) * np.exp(-t * 45.0) * 0.5
    save("crunch", one(grit + thud, 0.6, 0.04))
    # Squelch: a low wet plop with a little rising slurp
    n = int(0.2 * SR)
    t = np.arange(n) / SR
    f = 160.0 + 260.0 * (t / 0.2) ** 2
    plop = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / 0.2) ** 1.5
    wet = shape_noise(n, 500, 2200) * np.exp(-t * 22.0) * 0.5
    save("squelch", one(lowpass(plop * 0.8 + wet, 2400), 0.6, 0.04))


def blows():
    """A soft, round bonk for each blow the crew lands on a creature."""
    n = int(0.13 * SR)
    t = np.arange(n) / SR
    f = 240.0 * np.exp(-t * 9.0) + 120.0
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 30.0)
    tap = shape_noise(n, 900, 3200) * np.exp(-t * 120.0) * 0.35
    save("bonk", one(lowpass(body + tap, 3000), 0.6, 0.03))


def nightlife():
    """An owl's hoot for the islands at night: hoo, hoo-hoo, soft and hollow."""
    parts = []
    for d, gap in [(0.34, 0.2), (0.16, 0.07), (0.42, 0.0)]:
        t = np.arange(int(d * SR)) / SR
        f = 395.0 - 30.0 * (t / d)
        ph = 2 * np.pi * np.cumsum(f) / SR
        tone = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)
        air = shape_noise(len(t), 300, 900) * 0.08
        parts.append((tone + air) * np.sin(np.pi * t / d) ** 0.7)
        parts.append(np.zeros(int(gap * SR)))
    save("hoot", one(lowpass(np.concatenate(parts), 1500), 0.55, 0.3))


def toybox():
    """Toybox Island and Lollipop Lagoon: a music box waltz in F, three beats to the bar."""
    t1 = [(0, 1, 4), (1, 1, 2), (2, 1, 0)]
    t2 = [(0, 1, 1), (1, 0.5, 2), (1.5, 0.5, 3), (2, 1, 4)]
    t3 = [(0, 1, 5), (1, 1, 4), (2, 1, 2)]
    t4 = [(0, 2, 1), (2, 1, -1)]
    t5 = [(0, 1, 4), (1, 1, 2), (2, 1, 0)]
    t6 = [(0, 1, 5), (1, 0.5, 7), (1.5, 0.5, 5), (2, 1, 4)]
    t7 = [(0, 1, 3), (1, 1, 1), (2, 0.5, 2), (2.5, 0.5, 1)]
    t8 = [(0, 3, 0)]
    u1 = [(0, 1, 7), (1, 1, 9), (2, 1, 7)]
    u2 = [(0, 1, 5), (1, 0.5, 4), (1.5, 0.5, 5), (2, 1, 7)]
    u3 = [(0, 1, 8), (1, 1, 7), (2, 1, 5)]
    u4 = [(0, 2, 4), (2, 0.5, 2), (2.5, 0.5, 3)]
    chords = [0, 4, 3, 4, 0, 3, 4, 0, 0, 3, 4, 0, 0, 4, 3, 4, 0, 3, 4, 0, 3, 0, 4, 0]
    tune = [t1, t2, t3, t4, t5, t6, t7, t8, u1, u2, u3, u4, t1, t2, t3, t4, t5, t6, t7, t8, u1, u2, t7, t8]
    x, n = song(138, 24, 3, chords, tune, 53, MAJOR, "toy")
    save("music_toy", finish(reverb(x, 0.3, 1.5), n + 1.5, 0.3, 1.5, 0.8), "64k")


def dunes():
    """Fossil Dunes: a stomping tune in D minor, four beats to the bar."""
    d1 = [(0, 1, 0), (1, 0.5, 2), (1.5, 0.5, 3), (2, 1, 4), (3, 1, 2)]
    d2 = [(0, 1, 3), (1, 1, 2), (2, 2, 0)]
    d3 = [(0, 1, 4), (1, 0.5, 5), (1.5, 0.5, 4), (2, 1, 2), (3, 1, 4)]
    d4 = [(0, 1.5, 7), (1.5, 0.5, 6), (2, 2, 4)]
    d5 = [(0, 0.5, 4), (0.5, 0.5, 4), (1, 1, 7), (2, 0.5, 6), (2.5, 0.5, 4), (3, 1, 3)]
    d6 = [(0, 1, 2), (1, 1, 3), (2, 1, 4), (3, 1, 6)]
    d7 = [(0, 1, 7), (1, 0.5, 6), (1.5, 0.5, 4), (2, 1, 3), (3, 1, 1)]
    d8 = [(0, 3, 0)]
    e1 = [(0, 2, 7), (2, 1, 9), (3, 1, 7)]
    e2 = [(0, 1, 6), (1, 1, 4), (2, 2, 6)]
    e3 = [(0, 1, 5), (1, 0.5, 4), (1.5, 0.5, 5), (2, 1, 7), (3, 1, 4)]
    e4 = [(0, 2, 4), (2, 0.5, 2), (2.5, 0.5, 3), (3, 1, 4)]
    chords = [0, 0, 5, 6, 0, 3, 4, 0, 5, 6, 3, 4, 0, 0, 5, 6, 0, 3, 4, 0]
    tune = [d1, d2, d3, d4, d5, d6, d7, d8, e1, e2, e3, e4, d1, d2, d3, d4, d5, d6, d7, d8]
    x, n = song(104, 20, 4, chords, tune, 50, MINOR, "dino")
    save("music_dino", finish(reverb(x, 0.25, 1.2), n + 1.5, 0.3, 1.5, 0.8), "64k")


def hollow():
    """Pumpkin Hollow: a friendly-spooky tiptoe waltz in A minor, three beats to the bar."""
    h1 = [(0, 1, 0), (1, 1, 2), (2, 1, 4)]
    h2 = [(0, 2, 5), (2, 1, 4)]
    h3 = [(0, 1, 3), (1, 0.5, 2), (1.5, 0.5, 1), (2, 1, 2)]
    h4 = [(0, 3, 0)]
    h5 = [(0, 1, 4), (1, 1, 6), (2, 1, 7)]
    h6 = [(0, 1, 8), (1, 1, 7), (2, 1, 5)]
    h7 = [(0, 1, 6), (1, 0.5, 4), (1.5, 0.5, 3), (2, 1, 1)]
    h8 = [(0, 2, 0), (2, 1, -1)]
    k1 = [(0, 0.5, 7), (0.5, 0.5, 7), (1, 1, 9), (2, 1, 7)]
    k2 = [(0, 1, 6), (1, 1, 4), (2, 1, 6)]
    k3 = [(0, 1, 5), (1, 0.5, 4), (1.5, 0.5, 5), (2, 1, 3)]
    k4 = [(0, 2, 4), (2, 0.5, 2), (2.5, 0.5, 3)]
    chords = [0, 3, 4, 0, 0, 5, 3, 4, 0, 5, 3, 4, 0, 3, 4, 0, 0, 5, 3, 4, 0, 3, 4, 0]
    tune = [h1, h2, h3, h4, h5, h6, h7, h8, k1, k2, k3, k4, h1, h2, h3, h4, h5, h6, h7, h8, k1, k2, h7, h4]
    x, n = song(132, 24, 3, chords, tune, 57, MINOR, "spooky")
    save("music_spooky", finish(reverb(x, 0.35, 1.8), n + 1.5, 0.3, 1.5, 0.8), "64k")


def flier():
    """A pterosaur's call over Fossil Dunes: a raspy cry that rises and falls, then a short echo of it."""
    def screech(dur, top):
        tt = tline(dur)
        u = tt / dur
        ff = 800 + (top - 800) * np.sin(np.pi * u) ** 0.7 - 250 * u
        pp = 2 * np.pi * np.cumsum(ff) / SR
        rasp = 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 52 * tt))
        tone = np.sin(pp) + 0.5 * np.sin(2 * pp) + 0.3 * np.sin(3 * pp)
        hiss = shape_noise(len(tt), 1500, 5000) * 0.25
        return (tone * rasp + hiss) * np.sin(np.pi * u) ** 0.5
    save("screech", one(seq([screech(0.45, 1700), np.zeros(int(0.12 * SR)), screech(0.28, 1500) * 0.6]), 0.5, 0.25))


def cat():
    """A black cat's meow on Pumpkin Hollow: a small voice that slides up, opens out and falls away."""
    dur = 0.55
    tt = tline(dur)
    u = tt / dur
    ff = 520 + 330 * np.sin(np.pi * np.minimum(1.0, u * 1.25)) ** 0.8 - 140 * u
    pp = 2 * np.pi * np.cumsum(ff) / SR
    open_up = np.sin(np.pi * u) ** 0.6  # the mouth opens in the middle: more of the bright partials there
    tone = np.sin(pp) + (0.25 + 0.5 * open_up) * np.sin(2 * pp) + 0.45 * open_up * np.sin(3 * pp) + 0.2 * open_up * np.sin(5 * pp)
    env = np.minimum(1.0, u * 9.0) * (1.0 - u) ** 0.6
    save("meow", one(tone * env, 0.55, 0.12))
    # the Pumpkin King's cackle when his sprouts roll out: five falling "heh" barks, low and hollow, friendly-spooky
    parts = []
    for k in range(5):
        d = 0.15
        t = tline(d)
        f0 = 250.0 - 22.0 * k
        ff = f0 * (1.12 - 0.3 * t / d)
        ph = 2 * np.pi * np.cumsum(ff) / SR
        voice = np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + shape_noise(len(t), 600, 2400) * 0.2
        parts.append(voice * np.sin(np.pi * t / d) ** 0.5 * (1.0 - 0.1 * k))
        parts.append(np.zeros(int(0.07 * SR)))
    save("cackle", one(lowpass(np.concatenate(parts), 2600), 0.6, 0.3))
    # a contented purr: a low rattle that swells and fades twice, like breathing in and out
    dur = 1.5
    tt = tline(dur)
    rattle = np.clip(np.sin(2 * np.pi * 26 * tt), 0.0, 1.0) ** 3
    body = np.sin(2 * np.pi * 105 * tt) + 0.5 * np.sin(2 * np.pi * 210 * tt) + shape_noise(len(tt), 150, 900) * 0.5
    breath = 0.35 + 0.65 * np.abs(np.sin(2 * np.pi * tt / 1.5))
    fade = np.minimum(1.0, tt * 8.0) * np.minimum(1.0, (dur - tt) * 5.0)
    save("purr", one(lowpass(body * rattle, 1400) * breath * fade, 0.6, 0.05))


if __name__ == "__main__":
    what = sys.argv[1:] or ["music", "ambience", "effects"]
    if "music" in what:
        music()
    if "ambience" in what:
        ambience()
    if "effects" in what:
        effects()
    if "toys" in what:
        toys()
    if "critters" in what:
        critters()
    if "party" in what:
        party()
    if "ground" in what:
        ground()
    if "night" in what:
        nightlife()
    if "blows" in what:
        blows()
    if "toybox" in what:
        toybox()
    if "dunes" in what:
        dunes()
    if "flier" in what:
        flier()
    if "hollow" in what:
        hollow()
    if "cat" in what:
        cat()
    if "lava" in what:
        lava()
    if "extra" in what or len(sys.argv) == 1:
        extra()

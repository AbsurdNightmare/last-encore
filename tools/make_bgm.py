from pathlib import Path
import wave
import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parents[1] / "assets" / "music"
OUT.mkdir(parents=True, exist_ok=True)


def hz(n):
    return 440.0 * 2.0 ** ((n - 69) / 12.0)


def add(buf, start_s, sig):
    length = len(buf)
    start = int(round(start_s * SR)) % length
    first = min(len(sig), length - start)
    buf[start:start + first] += sig[:first]
    rest = sig[first:]
    if len(rest):
        buf[:len(rest)] += rest


def tgrid(seconds):
    return np.arange(max(1, int(round(seconds * SR))), dtype=np.float64) / SR


def bell(note, length=2.8, amp=0.16, decay=0.8):
    f = hz(note)
    t = tgrid(length)
    env = (1.0 - np.exp(-t * 280.0)) * np.exp(-t / decay)
    return amp * env * (
        np.sin(2 * np.pi * f * t)
        + 0.30 * np.sin(2 * np.pi * f * 2.005 * t) * np.exp(-t * 1.3)
        + 0.13 * np.sin(2 * np.pi * f * 3.997 * t) * np.exp(-t * 2.4)
        + 0.05 * np.sin(2 * np.pi * f * 6.02 * t) * np.exp(-t * 3.4)
    )


def soft_pluck(note, length=1.4, amp=0.15, decay=0.38, bright=0.35):
    f = hz(note)
    t = tgrid(length)
    env = (1.0 - np.exp(-t * 520.0)) * np.exp(-t / decay)
    return amp * env * (
        np.sin(2 * np.pi * f * t)
        + bright * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t * 4.0)
        + 0.10 * np.sin(2 * np.pi * f * 3.0 * t) * np.exp(-t * 8.0)
    )


def pad_chord(notes, length, amp=0.032, attack=0.24, release=0.7):
    t = tgrid(length)
    out = np.zeros_like(t)
    for n in notes:
        f = hz(n)
        # A warm, gently wavering string/organ bed.
        detune = 1.0 + 0.0018 * np.sin(2 * np.pi * 0.23 * t + n * 0.41)
        phase = 2 * np.pi * f * np.cumsum(detune) / SR
        out += np.sin(phase) + 0.26 * np.sin(2 * phase + 0.3) + 0.08 * np.sin(3 * phase)
    env = np.minimum(1.0, t / attack) * np.minimum(1.0, (length - t) / release)
    return amp * env * out / max(1, len(notes)) ** 0.55


def reed(note, length=0.7, amp=0.15, decay=0.25, bright=0.32):
    f = hz(note)
    t = tgrid(length)
    env = (1.0 - np.exp(-t * 350.0)) * np.exp(-t / decay)
    return amp * env * (
        np.sin(2 * np.pi * f * t)
        + 0.46 * bright * np.sin(2 * np.pi * 2 * f * t)
        + 0.24 * bright * np.sin(2 * np.pi * 3 * f * t + 0.2)
        + 0.12 * bright * np.sin(2 * np.pi * 4 * f * t)
    )


def kick(amp=0.36, f0=88.0, f1=43.0, dur=0.28):
    t = tgrid(dur)
    f = f1 + (f0 - f1) * np.exp(-t * 22.0)
    phase = 2 * np.pi * np.cumsum(f) / SR
    env = (1.0 - np.exp(-t * 500.0)) * np.exp(-t * 14.0)
    return amp * env * np.sin(phase)


def noise(rng, length):
    return rng.standard_normal(int(round(length * SR)))


def brush(rng, amp=0.085, dur=0.18, decay=0.06, high=True):
    n = noise(rng, dur)
    if high:
        n = np.diff(n, prepend=0.0)
    else:
        n = np.cumsum(n) / np.sqrt(SR)
    t = tgrid(dur)
    env = (1.0 - np.exp(-t * 300.0)) * np.exp(-t / decay)
    return amp * env * n


def wood_tick(amp=0.075, freq=880.0, dur=0.11):
    t = tgrid(dur)
    env = np.exp(-t * 48.0)
    return amp * env * (np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(2 * np.pi * freq * 1.73 * t))


def harp_tone(note, length=0.9, amp=0.08, decay=0.24):
    f = hz(note)
    t = tgrid(length)
    env = (1.0 - np.exp(-t * 700.0)) * np.exp(-t / decay)
    return amp * env * (
        np.sin(2 * np.pi * f * t)
        + 0.22 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 6.0)
        + 0.06 * np.sin(2 * np.pi * 3 * f * t) * np.exp(-t * 12.0)
    )


def echo(buf, delay_s, gain, taps=3):
    source = buf.copy()
    for k in range(1, taps + 1):
        buf += np.roll(source, int(round(delay_s * SR * k))) * gain ** k


def save(name, buf, target_rms=0.115, peak_limit=0.9):
    # Gentle soft ceiling, then set an even loudness across the three loops.
    buf -= np.mean(buf)
    rms = float(np.sqrt(np.mean(buf ** 2)))
    buf *= target_rms / max(rms, 1e-9)
    buf = np.tanh(buf / peak_limit) * peak_limit
    # Exact periodic audio: tiny endpoint correction (if any) is small.
    pcm = np.clip(np.round(buf * 32767.0), -32768, 32767).astype("<i2")
    path = OUT / name
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    rms2 = float(np.sqrt(np.mean((pcm.astype(np.float64) / 32768.0) ** 2)))
    print(name, "sec", round(len(buf) / SR, 3), "peak", round(float(np.max(np.abs(buf))), 3),
          "rms", round(rms2, 3), "bytes", path.stat().st_size)


def menu_nocturne():
    bpm = 84.0
    beat = 60.0 / bpm
    bars = 16
    loop_s = bars * 3 * beat
    buf = np.zeros(int(round(loop_s * SR)), dtype=np.float64)
    chords = {
        "Dm": dict(pad=[50, 57, 62, 65], arp=[62, 65, 69, 74, 77, 74], bass=38),
        "Bb": dict(pad=[46, 53, 58, 62, 65], arp=[58, 62, 65, 70, 74, 70], bass=34),
        "F": dict(pad=[41, 48, 53, 57, 60, 65], arp=[60, 65, 69, 72, 77, 72], bass=41),
        "Gm": dict(pad=[43, 50, 55, 58, 62], arp=[55, 58, 62, 67, 70, 67], bass=43),
        "A7": dict(pad=[45, 52, 57, 61, 64, 67], arp=[57, 61, 64, 67, 73, 67], bass=45),
    }
    progression = ["Dm", "Bb", "Gm", "A7", "Dm", "F", "Gm", "A7",
                   "Dm", "Bb", "Gm", "A7", "Bb", "F", "Gm", "A7"]
    melody = [
        [(0, 1.5, 69), (1.5, .5, 77), (2, .5, 76), (2.5, .5, 74)],
        [(0, 1, 74), (1, 1, 79), (2, 1, 77)],
        [(0, .5, 79), (.5, .5, 77), (1, 1, 74), (2, .5, 70), (2.5, .5, 74)],
        [(0, 1.5, 76), (1.5, .5, 73), (2, 1, 69)],
        [(0, .5, 74), (.5, .5, 77), (1, 1, 81), (2, .5, 79), (2.5, .5, 77)],
        [(0, 1, 72), (1, .5, 77), (1.5, .5, 81), (2, 1, 79)],
        [(0, 1, 82), (1, .5, 79), (1.5, .5, 74), (2, .5, 72), (2.5, .5, 70)],
        [(0, .5, 69), (.5, .5, 73), (1, 1, 76), (2, .5, 79), (2.5, .5, 76)],
        [(0, 1.5, 77), (1.5, .5, 74), (2, 1, 69)],
        [(0, .5, 70), (.5, .5, 74), (1, 1, 77), (2, .5, 79), (2.5, .5, 76)],
        [(0, 1, 79), (1, 1, 74), (2, 1, 70)],
        [(0, .5, 69), (.5, .5, 73), (1, .5, 76), (1.5, .5, 77), (2, .5, 76), (2.5, .5, 73)],
        [(0, 1, 74), (1, 1, 79), (2, .5, 77), (2.5, .5, 74)],
        [(0, .5, 72), (.5, .5, 77), (1, 1, 81), (2, .5, 79), (2.5, .5, 77)],
        [(0, .5, 70), (.5, .5, 74), (1, 1, 79), (2, .5, 82), (2.5, .5, 81)],
        [(0, .5, 79), (.5, .5, 76), (1, .5, 73), (1.5, .5, 76), (2, 1, 69)],
    ]
    for i, name in enumerate(progression):
        c = chords[name]
        t0 = i * 3 * beat
        add(buf, t0, pad_chord(c["pad"], 3 * beat + 0.6, amp=0.043, attack=.16, release=.48))
        add(buf, t0, soft_pluck(c["bass"], length=2.6, amp=.19, decay=.85, bright=.18))
        add(buf, t0 + 2 * beat, soft_pluck(c["bass"] + 12, length=1.7, amp=.06, decay=.45, bright=.15))
        for j, n in enumerate(c["arp"]):
            add(buf, t0 + j * .5 * beat, harp_tone(n, length=1.8, amp=.052, decay=.48))
        for pos, dur, note in melody[i]:
            add(buf, t0 + pos * beat, bell(note, length=min(3.4, dur * beat + 2.2), amp=.135, decay=.7))
        # A faint brush on the second and third beats makes the 3/4 pulse breathe.
        add(buf, t0 + beat, brush(np.random.default_rng(800 + i), amp=.012, dur=.16, decay=.055, high=False))
        add(buf, t0 + 2 * beat, brush(np.random.default_rng(900 + i), amp=.018, dur=.13, decay=.045))
    echo(buf, .183, .18, 3)
    save("menu_nocturne.wav", buf)


def run_caper():
    bpm = 124.0
    beat = 60.0 / bpm
    bars = 16
    loop_s = bars * 4 * beat
    buf = np.zeros(int(round(loop_s * SR)), dtype=np.float64)
    roots = {"Dm": 38, "F": 41, "Gm": 43, "A7": 45, "Bb": 46, "C": 48}
    tones = {"Dm": [62, 65, 69, 74], "F": [60, 65, 69, 72], "Gm": [62, 67, 70, 74],
             "A7": [61, 64, 67, 73], "Bb": [62, 65, 70, 74], "C": [60, 64, 67, 72]}
    progression = ["Dm", "Dm", "Bb", "A7", "Dm", "F", "Gm", "A7",
                   "Dm", "Bb", "Gm", "A7", "Bb", "C", "Dm", "A7"]
    melody = [
        [(0, .5, 69), (.5, .5, 74), (1, 1, 77), (2, .5, 81), (2.5, .5, 77), (3, 1, 74)],
        [(0, .5, 74), (.5, .5, 77), (1, .5, 81), (1.5, .5, 79), (2, 1, 77), (3, .5, 74), (3.5, .5, 72)],
        [(0, 1, 74), (1, .5, 77), (1.5, .5, 82), (2, .5, 81), (2.5, .5, 77), (3, 1, 74)],
        [(0, .5, 76), (.5, .5, 73), (1, .5, 69), (1.5, .5, 73), (2, 1, 76), (3, .5, 79), (3.5, .5, 76)],
        [(0, .5, 69), (.5, .5, 74), (1, .5, 77), (1.5, .5, 79), (2, 1, 81), (3, .5, 77), (3.5, .5, 74)],
        [(0, .5, 72), (.5, .5, 77), (1, 1, 81), (2, .5, 84), (2.5, .5, 81), (3, 1, 77)],
        [(0, .5, 79), (.5, .5, 77), (1, .5, 74), (1.5, .5, 70), (2, 1, 74), (3, .5, 79), (3.5, .5, 82)],
        [(0, .5, 76), (.5, .5, 73), (1, .5, 76), (1.5, .5, 79), (2, .5, 76), (2.5, .5, 73), (3, 1, 69)],
        [(0, .5, 74), (.5, .5, 77), (1, .5, 81), (1.5, .5, 79), (2, 1, 77), (3, .5, 74), (3.5, .5, 72)],
        [(0, 1, 74), (1, .5, 77), (1.5, .5, 82), (2, .5, 81), (2.5, .5, 77), (3, 1, 74)],
        [(0, .5, 79), (.5, .5, 82), (1, .5, 86), (1.5, .5, 82), (2, .5, 79), (2.5, .5, 77), (3, .5, 74), (3.5, .5, 70)],
        [(0, .5, 69), (.5, .5, 73), (1, .5, 76), (1.5, .5, 79), (2, .5, 76), (2.5, .5, 73), (3, .5, 76), (3.5, .5, 69)],
        [(0, .5, 77), (.5, .5, 74), (1, 1, 70), (2, .5, 74), (2.5, .5, 77), (3, 1, 82)],
        [(0, .5, 76), (.5, .5, 79), (1, 1, 84), (2, .5, 79), (2.5, .5, 76), (3, 1, 72)],
        [(0, .5, 74), (.5, .5, 77), (1, .5, 81), (1.5, .5, 86), (2, 1, 81), (3, .5, 77), (3.5, .5, 74)],
        [(0, .5, 76), (.5, .5, 73), (1, .5, 69), (1.5, .5, 73), (2, .5, 76), (2.5, .5, 79), (3, 1, 81)],
    ]
    rng = np.random.default_rng(4416)
    for i, name in enumerate(progression):
        t0 = i * 4 * beat
        root = roots[name]
        arp = tones[name]
        # Springy walking bass: root/fifth with staccato answers.
        pattern = [(0, root, .20), (.5, root + 7, .11), (1, root + 12, .13), (1.5, root + 7, .09),
                   (2, root, .19), (2.5, root + 7, .10), (3, root + 10, .12), (3.5, root + 7, .095)]
        for pos, note, amp in pattern:
            add(buf, t0 + pos * beat, soft_pluck(note, length=1.25, amp=amp, decay=.30, bright=.44))
        # Sneaky staccato ostinato from a low reed.
        for j in range(8):
            note = arp[[0, 1, 2, 1, 3, 2, 1, 2][j]]
            add(buf, t0 + j * .5 * beat, reed(note - 12, length=.45, amp=.035, decay=.085, bright=.38))
        # The melody is a bright, concise music-hall tune.
        for pos, dur, note in melody[i]:
            add(buf, t0 + pos * beat, reed(note, length=min(.55, dur * beat + .12), amp=.072, decay=.16 + dur * .09, bright=.34))
        # Drums: soft kicks, brush snare and offbeat ticks.
        for p in (0.0, 2.0):
            add(buf, t0 + p * beat, kick(amp=.31))
        for p in (1.0, 3.0):
            add(buf, t0 + p * beat, brush(rng, amp=.105, dur=.2, decay=.065))
        for j in range(8):
            add(buf, t0 + j * .5 * beat, brush(rng, amp=.025 if j % 2 else .036, dur=.07, decay=.024))
        for p in (1.5, 3.5):
            add(buf, t0 + p * beat, wood_tick(amp=.047, freq=990, dur=.1))
        if i in (0, 8):
            add(buf, t0, bell(81, length=2.8, amp=.075, decay=.65))
    echo(buf, .09, .12, 2)
    save("run_caper.wav", buf)


def boss_last_encore():
    bpm = 138.0
    beat = 60.0 / bpm
    bars = 16
    loop_s = bars * 4 * beat
    buf = np.zeros(int(round(loop_s * SR)), dtype=np.float64)
    roots = {"Dm": 38, "Bb": 34, "Gm": 43, "A7": 45, "Dm2": 38, "Eb": 39}
    prog = ["Dm", "Dm", "Bb", "A7", "Dm", "Dm", "Gm", "A7",
            "Dm", "Eb", "Bb", "A7", "Gm", "Dm", "Bb", "A7"]
    chords = {
        "Dm": [50, 57, 62, 65, 69], "Bb": [46, 53, 58, 62, 65], "Gm": [43, 50, 55, 58, 62],
        "A7": [45, 52, 57, 61, 64, 67], "Eb": [39, 46, 51, 55, 58, 63],
    }
    runs = {
        "Dm": [62, 65, 69, 74, 77, 74, 69, 74], "Bb": [58, 62, 65, 70, 74, 70, 65, 70],
        "Gm": [55, 58, 62, 67, 70, 67, 62, 67], "A7": [57, 61, 64, 69, 73, 69, 64, 69],
        "Eb": [63, 67, 70, 75, 79, 75, 70, 67],
    }
    lead = [
        [(0, 1, 74), (1, .5, 77), (1.5, .5, 81), (2, 1, 86), (3, .5, 81), (3.5, .5, 77)],
        [(0, .5, 74), (.5, .5, 77), (1, 1, 81), (2, .5, 82), (2.5, .5, 81), (3, 1, 77)],
        [(0, 1, 79), (1, .5, 82), (1.5, .5, 86), (2, 1, 89), (3, .5, 86), (3.5, .5, 82)],
        [(0, .5, 88), (.5, .5, 85), (1, .5, 81), (1.5, .5, 76), (2, 1, 73), (3, .5, 76), (3.5, .5, 81)],
        [(0, 1, 86), (1, .5, 81), (1.5, .5, 77), (2, 1, 74), (3, .5, 77), (3.5, .5, 81)],
        [(0, .5, 86), (.5, .5, 84), (1, .5, 82), (1.5, .5, 81), (2, 1, 77), (3, .5, 74), (3.5, .5, 77)],
        [(0, 1, 79), (1, .5, 82), (1.5, .5, 86), (2, 1, 82), (3, .5, 79), (3.5, .5, 77)],
        [(0, .5, 76), (.5, .5, 73), (1, .5, 69), (1.5, .5, 73), (2, .5, 76), (2.5, .5, 79), (3, 1, 81)],
        [(0, 1, 86), (1, .5, 89), (1.5, .5, 86), (2, .5, 81), (2.5, .5, 86), (3, 1, 81)],
        [(0, 1, 82), (1, .5, 87), (1.5, .5, 91), (2, 1, 87), (3, .5, 82), (3.5, .5, 79)],
        [(0, .5, 77), (.5, .5, 82), (1, .5, 86), (1.5, .5, 82), (2, 1, 77), (3, .5, 74), (3.5, .5, 77)],
        [(0, .5, 76), (.5, .5, 73), (1, .5, 69), (1.5, .5, 73), (2, 1, 76), (3, .5, 79), (3.5, .5, 81)],
        [(0, 1, 79), (1, .5, 82), (1.5, .5, 86), (2, 1, 82), (3, .5, 79), (3.5, .5, 82)],
        [(0, 1, 86), (1, .5, 81), (1.5, .5, 77), (2, .5, 74), (2.5, .5, 77), (3, 1, 81)],
        [(0, .5, 82), (.5, .5, 79), (1, .5, 74), (1.5, .5, 77), (2, 1, 82), (3, .5, 86), (3.5, .5, 89)],
        [(0, .5, 88), (.5, .5, 85), (1, .5, 81), (1.5, .5, 76), (2, .5, 73), (2.5, .5, 76), (3, .5, 81), (3.5, .5, 85)],
    ]
    rng = np.random.default_rng(1380)
    for i, name in enumerate(prog):
        t0 = i * 4 * beat
        root = chords[name][0]
        # Dark, quiet major/minor bed, plus a dotted organ pulse.
        add(buf, t0, pad_chord(chords[name], 4 * beat + .24, amp=.061, attack=.06, release=.22))
        add(buf, t0, soft_pluck(roots[name], length=2.4, amp=.20, decay=.72, bright=.24))
        add(buf, t0 + 2 * beat, soft_pluck(roots[name], length=2.0, amp=.17, decay=.58, bright=.24))
        add(buf, t0 + 3.5 * beat, soft_pluck(roots[name] + 7, length=1.2, amp=.085, decay=.24, bright=.26))
        # Sixteenth-note toccata figure in a narrow organ register.
        seq = runs[name]
        for j in range(16):
            n = seq[j % len(seq)] + (12 if (j % 8) in (3, 6) else 0)
            add(buf, t0 + j * .25 * beat, reed(n, length=.36, amp=.028 + .005 * (j % 4 == 0), decay=.10, bright=.50))
        # A proud brass-like lead with a small cathedral echo.
        for pos, dur, note in lead[i]:
            t = tgrid(min(.95, dur * beat + .28))
            env = (1 - np.exp(-t * 90)) * np.minimum(1.0, (t[-1] - t) / .1)
            f = hz(note)
            sig = .075 * env * (np.sin(2 * np.pi * f * t) + .34 * np.sin(2 * np.pi * 2 * f * t) + .16 * np.sin(2 * np.pi * 3 * f * t) + .06 * np.sin(2 * np.pi * 4 * f * t))
            add(buf, t0 + pos * beat, sig)
        # Heavy, soft timpani-like drums and theatrical tambourine.
        for p, amp in ((0, .44), (1.75, .18), (2, .34), (3.5, .18)):
            add(buf, t0 + p * beat, kick(amp=amp, f0=74, f1=39, dur=.38))
        for p in (1, 3):
            add(buf, t0 + p * beat, brush(rng, amp=.095, dur=.22, decay=.075, high=False))
        for j in range(8):
            add(buf, t0 + j * .5 * beat, brush(rng, amp=.023 if j % 2 else .031, dur=.07, decay=.024))
        if i in (0, 8):
            add(buf, t0, bell(74, length=3.2, amp=.12, decay=.8))
    echo(buf, .19, .15, 3)
    save("boss_last_encore.wav", buf)


if __name__ == "__main__":
    menu_nocturne()
    run_caper()
    boss_last_encore()

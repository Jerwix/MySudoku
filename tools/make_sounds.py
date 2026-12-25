# Writes the three short sounds to android/app/src/main/res/raw. Run from the project folder.
import math, struct, wave
RATE = 22050
def write(name, notes, volume):
    total = max(start + length for _, start, length in notes)
    out = [0.0] * int(total * RATE)
    for freq, start, length in notes:
        for i in range(int(length * RATE)):
            t = i / RATE
            env = min(1, t / 0.002) * math.exp(-5 * t / length)
            k = int(start * RATE) + i
            if k < len(out):
                out[k] += env * (math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(4 * math.pi * freq * t))
    top = max(map(abs, out))
    with wave.open(f"android/app/src/main/res/raw/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(x / top * volume * 32767)) for x in out))
write("tap", [(1400, 0, 0.03)], 0.18)
write("place", [(620, 0, 0.07)], 0.4)
write("solved", [(523, 0, 0.3), (659, 0.11, 0.3), (784, 0.22, 0.45)], 0.45)

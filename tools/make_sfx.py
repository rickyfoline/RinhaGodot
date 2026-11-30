"""Gera os efeitos sonoros temporários do MVP (audio/sfx/*.wav), sintetizados.
Rodar: python3 tools/make_sfx.py  (precisa de numpy). Troque pelos definitivos na Fase de Áudio."""
import numpy as np, wave, os
SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "audio", "sfx")
rng = np.random.default_rng(7)

def t(d): return np.linspace(0, d, int(SR * d), endpoint=False)
def env(n, a=0.005, r=None):
    e = np.ones(n); ai = max(1, int(a * SR)); e[:ai] = np.linspace(0, 1, ai)
    tail = np.linspace(1, 0, n - ai) ** (r or 2.0); e[ai:] = tail; return e
def tone(f0, f1, d, wave_="sine"):
    tt = t(d); f = np.linspace(f0, f1, len(tt)); ph = 2 * np.pi * np.cumsum(f) / SR
    if wave_ == "square": return np.sign(np.sin(ph)) * 0.6
    if wave_ == "tri": return 2 / np.pi * np.arcsin(np.sin(ph))
    return np.sin(ph)
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def lowpass(x, k=8): return np.convolve(x, np.ones(k) / k, mode="same")
def seq(*parts):
    return np.concatenate(parts)
def save(name, x, vol=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * vol
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())

# Bicada: estalo curto de ruído + tom grave caindo.
d = 0.12; save("hit", lowpass(noise(d), 4) * env(len(t(d)), r=4) * 0.7 + tone(320, 120, d) * env(len(t(d)), r=3), 0.7)
# Crítico: estalo mais forte + brilho subindo.
d = 0.22; save("crit", lowpass(noise(d), 3) * env(len(t(d)), r=3) + tone(500, 1400, d, "square") * env(len(t(d)), r=2) * 0.6, 0.85)
# Errou: sopro.
d = 0.15; save("miss", lowpass(noise(d), 30) * env(len(t(d)), a=0.03, r=1.5), 0.4)
# Habilidade: arpejo rápido.
save("ability", seq(*[tone(f, f, 0.06, "tri") * env(len(t(0.06)), r=1.5) for f in (440, 660, 880)]), 0.6)
# Vitória: fanfarra C-E-G-C.
notes = [(523, .12), (659, .12), (784, .12), (1047, .38)]
save("victory", seq(*[(tone(f, f, d, "square") * 0.5 + tone(f * 2, f * 2, d) * 0.2) * env(len(t(d)), a=0.01, r=1.2) for f, d in notes]), 0.6)
# Derrota: descendo, triste.
notes = [(392, .2), (349, .2), (311, .2), (262, .5)]
save("defeat", seq(*[tone(f, f * 0.98, d, "tri") * env(len(t(d)), a=0.01, r=1.0) for f, d in notes]), 0.6)
# Clique de botão.
d = 0.04; save("click", tone(1200, 900, d, "tri") * env(len(t(d)), a=0.001, r=3), 0.45)
# Compra/venda: moedinha (dois tons).
save("buy", seq(tone(988, 988, 0.07, "square") * env(len(t(0.07)), r=1), tone(1319, 1319, 0.25, "square") * env(len(t(0.25)), r=2)), 0.45)
# Erro: buzz grave duplo.
save("error", seq(tone(150, 140, 0.12, "square") * env(len(t(0.12)), r=0.5), np.zeros(int(SR * .04)), tone(150, 130, 0.16, "square") * env(len(t(0.16)), r=1)), 0.45)
# Pegar galo: cocoricó curtinho (dois "có").
cluck = lambda f: tone(f, f * 0.7, 0.09, "square") * env(len(t(0.09)), r=1.5)
save("pickup", seq(cluck(700), np.zeros(int(SR * .03)), cluck(820)), 0.4)
print("ok", sorted(os.listdir(OUT)))

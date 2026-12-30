"""Records the co-driver: python3 tools/audio/voice.py <path to sv_SE-nst-medium.onnx>

Needs piper-tts and ffmpeg. The voice and its licence are listed in CREDITS.md.
"""
import pathlib
import subprocess
import sys
import tempfile
import wave

from piper_tts import PiperVoice, SynthesisConfig

OUT = pathlib.Path(__file__).parents[2] / "assets/audio/voice"
# "Höger etta" is easier to make out than "höger ett".
GRADES = {"1": "etta", "2": "tvåa", "3": "trea", "4": "fyra", "5": "femma", "6": "sexa", "harnal": "hårnål"}
COUNTDOWN = {"5": "Fem", "4": "Fyra", "3": "Tre", "2": "Två", "1": "Ett"}
DISTANCES = {
    50: "femtio", 100: "hundra", 150: "hundrafemtio", 200: "tvåhundra",
    250: "tvåhundrafemtio", 300: "trehundra", 350: "trehundrafemtio", 400: "fyrahundra",
}
# Sounds like an intercom in a helmet, and stays clear above the engine.
INTERCOM = (
    "silenceremove=start_periods=1:start_threshold=-45dB,areverse,"
    "silenceremove=start_periods=1:start_threshold=-45dB,areverse,"
    "highpass=f=260,lowpass=f=5200,acompressor=threshold=-22dB:ratio=5:attack=4:release=60,"
    "loudnorm=I=-15:TP=-1.5:LRA=5,aresample=22050"
)


def lines():
    for side, word in (("hoger", "Höger"), ("vanster", "Vänster")):
        for grade, number in GRADES.items():
            yield f"{side}_{grade}", f"{word} {number}!"
            yield f"{side}_{grade}_lang", f"{word} {number}, lång!"
    for metres, words in DISTANCES.items():
        yield f"avstand_{metres}", f"{words.capitalize()}."
    yield "kron", "Över krön!"
    yield "mal", "Mål!"
    yield "basta_tid", "Ny bästa tid! Bra kört!"
    for number, word in COUNTDOWN.items():
        yield f"start_{number}", f"{word}."
    yield "start_kor", "Kör!"


def main():
    voice = PiperVoice.load(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for name, text in lines():
        with tempfile.NamedTemporaryFile(suffix=".wav") as raw:
            with wave.open(raw.name, "wb") as file:
                voice.synthesize_wav(text, file, syn_config=SynthesisConfig(length_scale=0.97, noise_scale=0.33, noise_w_scale=0.5))
            subprocess.run(
                ["ffmpeg", "-loglevel", "error", "-y", "-i", raw.name, "-af", INTERCOM,
                 "-ac", "1", "-c:a", "pcm_s16le", "-map_metadata", "-1", OUT / f"{name}.wav"], check=True)


main()

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""用 sherpa-onnx + MeloTTS 中文模型合成几段样音，供试听评估音质。
听: afplay /tmp/tts_samples/*.wav """
import os, wave
import numpy as np
import sherpa_onnx

HERE = os.path.dirname(os.path.abspath(__file__))
M = os.path.join(HERE, "vits-melo-tts-zh_en")
OUT = "/tmp/tts_samples"
os.makedirs(OUT, exist_ok=True)


def write_wav(path, samples, sr, peak=0.97):
    s = np.asarray(samples, dtype=np.float32)
    m = float(np.max(np.abs(s))) or 1.0
    s = np.clip(s / m * peak, -1, 1)   # 峰值归一化，音量拉满，老人听得清
    pcm = (s * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())


def main():
    cfg = sherpa_onnx.OfflineTtsConfig(
        model=sherpa_onnx.OfflineTtsModelConfig(
            vits=sherpa_onnx.OfflineTtsVitsModelConfig(
                model=os.path.join(M, "model.onnx"),
                lexicon=os.path.join(M, "lexicon.txt"),
                tokens=os.path.join(M, "tokens.txt"),
                dict_dir=os.path.join(M, "dict"),
            ),
            num_threads=2,
        ),
        max_num_sentences=1,
    )
    tts = sherpa_onnx.OfflineTts(cfg)
    print("sample_rate:", tts.sample_rate)

    samples = {
        "1_yinhang": ("银行", 1.0),
        "2_yinhang_slow": ("银行", 0.8),
        "3_nihao": ("你好", 0.9),
        "4_zhongyao": ("重要", 0.9),
        "5_word_xing": ("银行的行", 0.9),
        "6_sentence": ("这个字念，银行的，行", 0.85),
        "7_char_ma": ("妈", 0.85),
    }
    for name, (text, speed) in samples.items():
        audio = tts.generate(text, sid=0, speed=speed)
        p = os.path.join(OUT, f"{name}.wav")
        write_wav(p, audio.samples, audio.sample_rate)
        print(f"  {name}: 「{text}」 speed={speed} -> {p}")
    print(f"\n试听: afplay {OUT}/1_yinhang.wav   (或逐个 afplay {OUT}/*.wav)")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""装机前校验 Core ML 模型: ①训练样本(查字表映射/预处理) ②印刷体(查泛化)。"""
import os, json, random
import numpy as np
import coremltools as ct
from PIL import Image, ImageFont, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "data")
SIZE, PAD = 64, 6

model = ct.models.MLModel(os.path.join(HERE, "..", "..", "Tts", "Resources", "HCCR.mlpackage"))
charlist = open(os.path.join(DATA, "charlist.txt"), encoding="utf-8").read().split("\n")


def predict_top5(arr01):
    x = arr01.reshape(1, 1, SIZE, SIZE).astype(np.float32)
    out = model.predict({"image": x})
    probs = out["classLabel_probs"]
    return [c for c, _ in sorted(probs.items(), key=lambda kv: -kv[1])[:5]]


def norm_from_gray(a):
    mask = a < 200
    if mask.any():
        ys, xs = np.where(mask); a = a[ys.min():ys.max()+1, xs.min():xs.max()+1]
    h, w = a.shape; t = SIZE - 2*PAD
    nw, nh = (t, max(1, round(h*t/w))) if w >= h else (max(1, round(w*t/h)), t)
    pil = Image.fromarray(a).resize((nw, nh), Image.BILINEAR)
    canvas = Image.new("L", (SIZE, SIZE), 255); canvas.paste(pil, ((SIZE-nw)//2, (SIZE-nh)//2))
    return 1.0 - np.asarray(canvas, np.float32)/255.0


# ① 训练样本 (与训练完全相同的预处理): 应接近 100%
n = json.load(open(os.path.join(DATA, "meta.json")))["n_train"]
imgs = np.memmap(os.path.join(DATA, "train_images.raw"), dtype=np.uint8, mode="r", shape=(n, SIZE, SIZE))
labels = np.load(os.path.join(DATA, "train_labels.npy"))
random.seed(1); idxs = [random.randrange(n) for _ in range(40)]
ok = 0
for i in idxs:
    top5 = predict_top5(1.0 - imgs[i].astype(np.float32)/255.0)
    ok += (charlist[labels[i]] == top5[0])
print(f"① 训练样本 top1: {ok}/40")

# ② 印刷体 (未见风格): 看是否合理识别
font = ImageFont.truetype("/System/Library/Fonts/PingFang.ttc", 150)
test = list("好行你山妈电水火大人天日月你我他中国学")
hit1 = hit5 = 0
for ch in test:
    img = Image.new("L", (200, 200), 255)
    ImageDraw.Draw(img).text((100, 100), ch, fill=0, font=font, anchor="mm")
    top5 = predict_top5(norm_from_gray(np.asarray(img)))
    hit1 += (ch == top5[0]); hit5 += (ch in top5)
    mark = "✓" if ch == top5[0] else ("~" if ch in top5 else "✗")
    print(f"  {ch} -> {''.join(top5)} {mark}")
print(f"② 印刷体 top1 {hit1}/{len(test)}  top5 {hit5}/{len(test)}")

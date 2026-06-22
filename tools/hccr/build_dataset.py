#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 CASIA HWDB1.1 的 GNT 压缩包解码、归一化成 64x64 灰度，存为 memmap，供训练用。

产物 (tools/hccr/data/):
  train_images.raw  (N,64,64 uint8, 单遍写入)
  train_labels.npy  (N,) int16  -> charlist 下标
  test_images.raw / test_labels.npy
  charlist.txt      每行一个字, 行号=类别下标 (按 Unicode 排序)
  meta.json
"""
import io, os, json, struct, zipfile
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
CASIA = os.path.join(HERE, "..", "casia")
OUT = os.path.join(HERE, "data")
os.makedirs(OUT, exist_ok=True)

SIZE = 64
PAD = 4
TARGET = SIZE - 2 * PAD  # 56


def iter_gnt_zip(zip_path):
    with zipfile.ZipFile(zip_path) as z:
        for name in z.namelist():
            if not name.lower().endswith(".gnt"):
                continue
            buf = io.BytesIO(z.read(name))
            while True:
                head = buf.read(4)
                if len(head) < 4:
                    break
                _length = struct.unpack("<I", head)[0]
                tag = buf.read(2)
                width = struct.unpack("<H", buf.read(2))[0]
                height = struct.unpack("<H", buf.read(2))[0]
                bitmap = buf.read(width * height)
                if len(bitmap) < width * height:
                    break
                try:
                    label = tag.decode("gbk").rstrip("\x00")
                except Exception:
                    label = tag.decode("gb2312", errors="ignore")
                img = np.frombuffer(bitmap, dtype=np.uint8).reshape(height, width)
                yield label, img


def normalize(img):
    """uint8 灰度(墨深~0 底白~255) -> 居中留白的 64x64 uint8。"""
    mask = img < 200
    if mask.any():
        ys, xs = np.where(mask)
        img = img[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = img.shape
    if w >= h:
        nw, nh = TARGET, max(1, round(h * TARGET / w))
    else:
        nh, nw = TARGET, max(1, round(w * TARGET / h))
    pil = Image.fromarray(img, mode="L").resize((nw, nh), Image.BILINEAR)
    canvas = Image.new("L", (SIZE, SIZE), 255)
    canvas.paste(pil, ((SIZE - nw) // 2, (SIZE - nh) // 2))
    return np.asarray(canvas, dtype=np.uint8)


def decode_split(zips, img_path):
    """单遍：写 images.raw，返回 labels(list[str])。"""
    labels = []
    n = 0
    with open(img_path, "wb") as f:
        for zp in zips:
            print(f"  解码 {os.path.basename(zp)} ...", flush=True)
            for label, img in iter_gnt_zip(zp):
                f.write(normalize(img).tobytes())
                labels.append(label)
                n += 1
                if n % 100000 == 0:
                    print(f"    {n} 样本", flush=True)
    return labels


def main():
    # 汇总所有存在的训练 zip（P1、P2，以及若已下则 test 也并入更多数据）。
    # 验证集由 train.py 在训练时从中随机切一小块，无需单独测试集。
    candidates = ["HWDB1.1trn_gnt_P1.zip", "HWDB1.1trn_gnt_P2.zip", "HWDB1.1tst_gnt.zip"]
    zips = []
    for z in candidates:
        p = os.path.join(CASIA, z)
        if not os.path.exists(p):
            continue
        try:
            with zipfile.ZipFile(p):
                pass  # 完整有效的 zip 才用（未下完的会抛 BadZipFile）
            zips.append(p)
        except Exception:
            print(f"  跳过未下完/损坏的 zip: {z}")
    assert zips, "没有可用的完整 zip"
    print("使用 zip:", [os.path.basename(z) for z in zips])

    labels = decode_split(zips, os.path.join(OUT, "train_images.raw"))
    print(f"样本总数 {len(labels)}")

    charlist = sorted(set(labels))
    idx = {c: i for i, c in enumerate(charlist)}
    print(f"类别数 {len(charlist)}")
    with open(os.path.join(OUT, "charlist.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(charlist))
    np.save(os.path.join(OUT, "train_labels.npy"),
            np.array([idx[c] for c in labels], dtype=np.int16))

    json.dump({"size": SIZE, "pad": PAD, "n_classes": len(charlist), "n_train": len(labels)},
              open(os.path.join(OUT, "meta.json"), "w"))
    print("完成。")


if __name__ == "__main__":
    main()

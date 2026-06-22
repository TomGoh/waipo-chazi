#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把训练好的 PyTorch 模型转成 Core ML 分类器 (输入 1x1x64x64 归一化浮点, 输出按汉字标签的概率)。
产物: Tts/Resources/HCCR.mlpackage  (+ charlist 备份)
"""
import os, json
import torch
import torch.nn as nn
import coremltools as ct

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "data")
RES = os.path.join(HERE, "..", "..", "Tts", "Resources")

from train import HCCRNet, SIZE  # 复用模型定义


def main():
    charlist = open(os.path.join(DATA, "charlist.txt"), encoding="utf-8").read().split("\n")
    ckpt = torch.load(os.path.join(DATA, "model_best.pt"), map_location="cpu")
    assert ckpt["n_classes"] == len(charlist), (ckpt["n_classes"], len(charlist))

    model = HCCRNet(ckpt["n_classes"])
    model.load_state_dict(ckpt["state_dict"])
    model.eval()
    export = nn.Sequential(model, nn.Softmax(dim=1)).eval()

    example = torch.rand(1, 1, SIZE, SIZE)
    traced = torch.jit.trace(export, example)

    mlmodel = ct.convert(
        traced,
        inputs=[ct.TensorType(name="image", shape=(1, 1, SIZE, SIZE))],
        classifier_config=ct.ClassifierConfig(class_labels=charlist),
        minimum_deployment_target=ct.target.iOS16,
        compute_precision=ct.precision.FLOAT16,
        convert_to="mlprogram",
    )
    mlmodel.short_description = "Handwritten Chinese character recognizer (CASIA HWDB1.1, 3755 classes)"
    mlmodel.input_description["image"] = "1x1x64x64 grayscale, ink=1 bg=0 (x = 1 - gray/255)"

    os.makedirs(RES, exist_ok=True)
    out = os.path.join(RES, "HCCR.mlpackage")
    mlmodel.save(out)
    # 备份字表
    with open(os.path.join(RES, "hccr_charlist.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(charlist))
    print(f"已保存 {out} ({len(charlist)} 类)")


if __name__ == "__main__":
    main()

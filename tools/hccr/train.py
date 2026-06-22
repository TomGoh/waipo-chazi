#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""在 CASIA HWDB1.1 上训练紧凑 CNN 识别手写汉字 (3755 类)。MPS 加速。
数据来自 build_dataset.py 产出的单一池，训练时随机切 3% 作验证。"""
import os, json, argparse, time
import numpy as np
import torch
import torch.nn as nn

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "data")
SIZE = 64


class HCCRNet(nn.Module):
    def __init__(self, n_classes):
        super().__init__()
        def block(i, o):
            return nn.Sequential(nn.Conv2d(i, o, 3, padding=1), nn.BatchNorm2d(o), nn.ReLU(inplace=True))
        self.features = nn.Sequential(
            block(1, 64), block(64, 64), nn.MaxPool2d(2),       # 32
            block(64, 128), block(128, 128), nn.MaxPool2d(2),   # 16
            block(128, 256), block(256, 256), nn.MaxPool2d(2),  # 8
            nn.MaxPool2d(2),                                     # 4
        )
        self.classifier = nn.Sequential(
            nn.Flatten(),
            nn.Linear(256 * 4 * 4, 1024), nn.BatchNorm1d(1024), nn.ReLU(inplace=True), nn.Dropout(0.4),
            nn.Linear(1024, n_classes),
        )

    def forward(self, x):
        return self.classifier(self.features(x))


def batches(imgs, labels, indices, bs, device, shuffle):
    order = np.random.permutation(indices) if shuffle else indices
    for i in range(0, len(order), bs):
        idx = np.sort(order[i:i + bs])  # memmap 顺序读更快
        x = torch.from_numpy(np.ascontiguousarray(imgs[idx])).to(device).float().unsqueeze(1)
        x = 1.0 - x / 255.0  # 墨=1 底=0
        y = torch.from_numpy(labels[idx].astype(np.int64)).to(device)
        yield x, y


@torch.no_grad()
def evaluate(model, imgs, labels, indices, bs, device):
    model.eval()
    top1 = top5 = total = 0
    for x, y in batches(imgs, labels, indices, bs, device, shuffle=False):
        _, pred5 = model(x).topk(5, dim=1)
        top1 += (pred5[:, 0] == y).sum().item()
        top5 += (pred5 == y.unsqueeze(1)).any(dim=1).sum().item()
        total += len(y)
    return top1 / total, top5 / total


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--epochs", type=int, default=12)
    ap.add_argument("--bs", type=int, default=256)
    ap.add_argument("--lr", type=float, default=1e-3)
    ap.add_argument("--val", type=int, default=20000)
    args = ap.parse_args()

    meta = json.load(open(os.path.join(DATA, "meta.json")))
    n, n_classes = meta["n_train"], meta["n_classes"]
    device = "mps" if torch.backends.mps.is_available() else "cpu"
    print(f"device={device} classes={n_classes} samples={n}", flush=True)

    imgs = np.memmap(os.path.join(DATA, "train_images.raw"), dtype=np.uint8, mode="r", shape=(n, SIZE, SIZE))
    labels = np.load(os.path.join(DATA, "train_labels.npy"))

    rng = np.random.RandomState(42)
    perm = rng.permutation(n)
    val_idx = perm[:args.val]
    train_idx = perm[args.val:]
    print(f"train={len(train_idx)} val={len(val_idx)}", flush=True)

    model = HCCRNet(n_classes).to(device)
    opt = torch.optim.AdamW(model.parameters(), lr=args.lr, weight_decay=1e-4)
    sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=args.epochs)
    crit = nn.CrossEntropyLoss(label_smoothing=0.1)

    best = 0.0
    for ep in range(args.epochs):
        model.train()
        t0 = time.time(); run = seen = 0
        for bi, (x, y) in enumerate(batches(imgs, labels, train_idx, args.bs, device, shuffle=True)):
            opt.zero_grad()
            loss = crit(model(x), y)
            loss.backward()
            opt.step()
            run += loss.item() * len(y); seen += len(y)
            if bi % 300 == 0:
                print(f"  ep{ep} b{bi} loss={run/max(seen,1):.3f}", flush=True)
        sched.step()
        t1, t5 = evaluate(model, imgs, labels, val_idx, args.bs, device)
        print(f"== epoch {ep}: loss={run/seen:.3f} val_top1={t1:.4f} val_top5={t5:.4f} ({time.time()-t0:.0f}s) ==", flush=True)
        torch.save({"state_dict": model.state_dict(), "n_classes": n_classes, "size": SIZE},
                   os.path.join(DATA, "model_last.pt"))
        if t1 > best:
            best = t1
            torch.save({"state_dict": model.state_dict(), "n_classes": n_classes, "size": SIZE},
                       os.path.join(DATA, "model_best.pt"))
            print(f"  ** best {best:.4f} 已保存 **", flush=True)
    print(f"训练完成 best_top1={best:.4f}", flush=True)


if __name__ == "__main__":
    main()

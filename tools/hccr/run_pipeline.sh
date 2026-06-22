#!/bin/bash
set -e
cd /Users/jose/Dev/tts
PY=tools/.mlvenv/bin/python
echo "[$(date +%H:%M)] 等待 P1 下完..."
while ! $PY -c "import zipfile; zipfile.ZipFile('tools/casia/HWDB1.1trn_gnt_P1.zip')" 2>/dev/null; do sleep 30; done
echo "[$(date +%H:%M)] P1 就绪，构建数据集..."
$PY tools/hccr/build_dataset.py
echo "[$(date +%H:%M)] 开始训练..."
$PY tools/hccr/train.py --epochs 12
echo "[$(date +%H:%M)] 转换 Core ML..."
$PY tools/hccr/convert_coreml.py
echo "[$(date +%H:%M)] PIPELINE_DONE"

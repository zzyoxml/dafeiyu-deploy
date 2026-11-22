#!/bin/bash
# STT 端到端冒烟：生成一句语音 -> SenseVoice 转写（打印原始返回结构）
set -eu

docker exec astrbot sh -c "/AstrBot/data/sing/venv/bin/python -m edge_tts \
  --text '你好今天是测试一二三' --write-media /tmp/stt_smoke.wav" 2>/dev/null || true

if ! docker exec astrbot ls /tmp/stt_smoke.wav >/dev/null 2>&1; then
  echo "[warn] 语音生成失败，跳过转写"
  exit 0
fi

echo "=== SenseVoice 转写 ==="
docker exec astrbot sh -c "PYTHONPATH=/AstrBot/data/stt-pkgs python3 -c \"
from funasr_onnx import SenseVoiceSmall
m = SenseVoiceSmall('/AstrBot/data/stt-models/models/iic--SenseVoiceSmall-onnx/snapshots/master', quantize=True, batch_size=16)
res = m('/tmp/stt_smoke.wav', language='auto', use_itn=True)
print('RAW :', repr(res)[:200])
txt = res
if isinstance(res, list) and res and isinstance(res[0], dict):
    txt = res[0].get('text') or res[0].get('preds') or str(res[0])
elif isinstance(res, list):
    txt = ' '.join(str(x) for x in res)
print('TEXT:', str(txt)[:80])
\""
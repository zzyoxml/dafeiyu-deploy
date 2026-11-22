#!/bin/bash
# 装 funasr_onnx 到「挂载卷持久目录」，让容器重建后不丢
#
# 为什么不直接 pip install 进主环境：
#   主环境在镜像里，--force-recreate 会把它整个清掉（这台机器已因此丢过两次）。
#   模型在 /AstrBot/data/stt-models（挂载卷），包也放同卷下的 stt-pkgs，
#   再由 compose 的 environment.PYTHONPATH 让主进程能找到。
#
# 用法：bash install_stt_persist.sh   （幂等，已装则跳过下载）
set -eu

PKG_DIR="/AstrBot/data/stt-pkgs"
MIRROR="https://pypi.tuna.tsinghua.edu.cn/simple"

if docker exec astrbot sh -c "PYTHONPATH=$PKG_DIR python3 -c 'import funasr_onnx' >/dev/null 2>&1"; then
  echo "[skip] stt-pkgs 里已有 funasr_onnx"
else
  echo "[install] pip install --target $PKG_DIR funasr-onnx（清华源）"
  docker exec astrbot sh -c "pip install --target $PKG_DIR --index-url $MIRROR -q funasr-onnx 2>&1 | tail -5"
fi

echo "=== 校验 ==="
docker exec astrbot sh -c "ls $PKG_DIR | head -12"
docker exec astrbot sh -c "PYTHONPATH=$PKG_DIR python3 -c '
import funasr_onnx
from funasr_onnx import SenseVoiceSmall
print(\"funasr_onnx OK:\", getattr(funasr_onnx, \"__version__\", \"?\"))
'"
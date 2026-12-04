#!/bin/bash
# 恢复后首次自愈：启动 WSL 转发器并验证链路
set -u
echo "=== 1. 手动执行自愈 ==="
/opt/dafeiyu/start_llm_forward.sh
echo "heal exit=$?"
echo "=== 2. 转发器监听 ==="
ss -ltn 2>/dev/null | grep 18902 || echo "未监听"
echo "=== 3. WSL 内链路探测 ==="
T="$(cat /opt/dafeiyu/.gwtoken 2>/dev/null)"
code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 8 -H "Authorization: Bearer $T" http://127.0.0.1:18902/v1/models 2>/dev/null)
echo "probe => ${code:-TIMEOUT}"
echo "=== 4. 网关日志尾部 ==="
tail -3 /opt/dafeiyu/logs/wsl-llm-forward.log 2>/dev/null
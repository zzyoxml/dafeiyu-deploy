#!/bin/bash
# LLM 网关转发器 · WSL 侧启动 / 自愈脚本（幂等）
#
# 用法：
#   start_llm_forward.sh          # cron 每分钟调用：已健康则直接退出，否则重启
#
# 它做的事：
#   1. 检测当前 Windows vEthernet 地址（WSL 网络重置后会变，每次重测）
#   2. 端到端探测本机 18902 -> Windows:18901(转发器) -> 127.0.0.1:8326(网关)
#      是否可达（带网关 token）；8326 只绑回环，WSL 不能直连，必须经 18901 中转
#   3. 不可达则杀掉旧转发器、用新地址重启；可达则原样退出
#
# 注意：本机实测 node 监听的服务对「容器来源」连接有数据被掐的问题，
#       故 WSL 侧转发器用 Python（llm-forward.py）实现。
set -u

FWD_PY="/opt/dafeiyu/llm-forward.py"
TOKEN_FILE="/opt/dafeiyu/.gwtoken"
LOG="/opt/dafeiyu/logs/wsl-llm-forward.log"
PORT=18902

mkdir -p "$(dirname "$LOG")" 2>/dev/null

GW="$(ip route 2>/dev/null | awk '/default/{print $3; exit}')"
if [ -z "$GW" ]; then
  echo "[$(date '+%F %T')] 无默认路由，本脚本中止" >> "$LOG"
  exit 1
fi

TOKEN="$(cat "$TOKEN_FILE" 2>/dev/null)"
code="000"
if [ -f "$FWD_PY" ]; then
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 6 \
    -H "Authorization: Bearer ${TOKEN}" http://127.0.0.1:$PORT/v1/models 2>/dev/null || true)"
fi

# 200/401 都说明链路通（401=网关在但鉴权口径不同，视为健康）
if [ "$code" = "200" ] || [ "$code" = "401" ]; then
  exit 0
fi

echo "[$(date '+%F %T')] 链路异常（code=$code，gw=$GW），重启 WSL 转发器" >> "$LOG"

pkill -f 'llm-forward' 2>/dev/null
sleep 1

DSH_GW_HOST="$GW" DSH_GW_PORT=18901 DSH_FWD_PORT="$PORT" \
  setsid nohup python3 "$FWD_PY" >> "$LOG" 2>&1 < /dev/null &

sleep 2
code2="$(curl -s -o /dev/null -w '%{http_code}' --max-time 8 \
  -H "Authorization: Bearer ${TOKEN}" http://127.0.0.1:$PORT/v1/models 2>/dev/null || true)"
if [ "$code2" = "200" ] || [ "$code2" = "401" ]; then
  echo "[$(date '+%F %T')] 重启成功（gw=$GW，probe=$code2）" >> "$LOG"
  exit 0
fi
echo "[$(date '+%F %T')] 重启后仍不可达（gw=$GW，probe=$code2）——多半是防火墙未放行 18901" >> "$LOG"
exit 1
#!/bin/bash
# 深度诊断 WSL->Windows 18901 链路
set -u
T="$(cat /opt/dafeiyu/.gwtoken 2>/dev/null)"

echo "=== 1. WSL 网络接口 ==="
ip -4 addr show | grep -E 'inet |^[0-9]' | head -12

echo "=== 2. 路由表 ==="
ip route

echo "=== 3. 18902 监听状态 ==="
ss -ltnp 2>/dev/null | grep 18902 || echo "18902 未监听！"

echo "=== 4. llm-forward 进程 ==="
ps aux | grep -i 'llm-forward' | grep -v grep || echo "无 llm-forward 进程"

echo "=== 5. ping 网关 ==="
GW=$(ip route | awk '/default/{print $3; exit}')
echo "GW=$GW"
ping -c 2 -W 2 "$GW" 2>&1 | tail -2

echo "=== 6. curl -v 网关:18901 ==="
curl -v --max-time 8 -H "Authorization: Bearer $T" "http://$GW:18901/v1/models" 2>&1 | grep -E 'Trying|Connected|Failed|refused|timed out|HTTP/|error' | head -8

echo "=== 7. 容器内路由 ==="
docker exec astrbot sh -c "cat /proc/net/route | head -3" 2>&1

echo "=== 8. 容器 -> 172.19.0.1:18902 (verbose) ==="
docker exec astrbot sh -c "curl -v --max-time 6 http://172.19.0.1:18902/v1/models 2>&1 | grep -E 'Trying|Connected|Failed|refused|timed out' | head -4" 2>&1

echo "=== 9. 自愈日志尾 ==="
tail -5 /opt/dafeiyu/logs/fwd-cron.log 2>/dev/null

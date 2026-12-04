#!/bin/bash
# 重装后全链路验收：防火墙 → 自愈 → WSL 转发器 → 容器内 6 模型
set -u
T="$(cat /opt/dafeiyu/.gwtoken 2>/dev/null)"

echo "=== 1. 触发自愈 ==="
/opt/dafeiyu/start_llm_forward.sh
echo "heal exit=$?"

echo "=== 2. WSL 内探测 Windows 转发器（vEth:18901） ==="
GW="$(ip route | awk '/default/{print $3; exit}')"
echo "vEth=$GW"
code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 8 -H "Authorization: Bearer $T" "http://$GW:18901/v1/models" 2>/dev/null)
echo "WSL->18901 => ${code:-TIMEOUT}"

echo "=== 3. 容器内探测 WSL 转发器（172.19.0.1:18902） ==="
code2=$(docker exec astrbot sh -c "curl -s -o /dev/null -w '%{http_code}' --max-time 8 -H 'Authorization: Bearer $T' http://172.19.0.1:18902/v1/models" 2>/dev/null)
echo "容器->18902 => ${code2:-FAIL}"

echo "=== 4. 容器内 6 模型真实对话 ==="
for m in trae/qwen3.8-flash deepseek-v4.1-flash glm-5.3-flash kimi-k2.5 trae/qwen3.8-max trae/glm-5.3; do
  resp=$(docker exec astrbot sh -c "curl -s --max-time 60 -X POST http://172.19.0.1:18902/v1/chat/completions -H 'Content-Type: application/json' -H 'Authorization: Bearer $T' -d '{\"model\":\"$m\",\"messages\":[{\"role\":\"user\",\"content\":\"用一句话自我介绍\"}],\"max_tokens\":200,\"stream\":false}'" 2>/dev/null)
  if [ -z "$resp" ]; then
    echo "[$m] FAIL(空响应)"
  else
    content=$(echo "$resp" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['choices'][0]['message']['content'][:60])" 2>/dev/null)
    if [ -n "$content" ]; then
      echo "[$m] OK: $content"
    else
      err=$(echo "$resp" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('error',{}).get('message','?')[:60])" 2>/dev/null)
      echo "[$m] ERR: ${err:-解析失败}"
    fi
  fi
done
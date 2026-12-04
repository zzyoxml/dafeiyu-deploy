#!/bin/bash
# 补测 3 个模型（正确 provider 前缀 trae/）
set -u
T="$(cat /opt/dafeiyu/.gwtoken 2>/dev/null)"
for m in trae/deepseek-v4.1-flash trae/glm-5.3-flash trae/kimi-k2.5; do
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
#!/bin/bash
# 端到端验证：容器 -> WSL:18902 -> Windows:18901 -> 网关 8327（新 token）
# token 不写死：从 WSL 侧的 .gwtoken 读取（2026-12-30 审查后脱敏）
T="$(cat /opt/dafeiyu/.gwtoken)"

# 把 token 写进临时文件，docker exec 里读取，避免多层引号嵌套
printf '%s' "$T" > /tmp/.gw_t
docker cp /tmp/.gw_t astrbot:/tmp/.gw_t 2>/dev/null

echo '=== 1. 容器 -> 18902 /v1/models ==='
docker exec astrbot sh -c 'curl -s -o /dev/null -w "%{http_code}" --max-time 8 -H "Authorization: Bearer $(cat /tmp/.gw_t)" http://172.19.0.1:18902/v1/models'
echo

echo '=== 2. 容器 -> 18902 chat (trae:qwen3.8-flash) ==='
docker exec astrbot sh -c 'curl -s --max-time 60 -X POST http://172.19.0.1:18902/v1/chat/completions -H "Content-Type: application/json" -H "Authorization: Bearer $(cat /tmp/.gw_t)" -d "{\"model\":\"trae:qwen3.8-flash\",\"messages\":[{\"role\":\"user\",\"content\":\"用一句话自我介绍\"}],\"max_tokens\":120,\"stream\":false}"' | head -c 800
echo

echo '=== 3. 容器 -> 18902 chat (buddy:glm-5.3) ==='
docker exec astrbot sh -c 'curl -s --max-time 60 -X POST http://172.19.0.1:18902/v1/chat/completions -H "Content-Type: application/json" -H "Authorization: Bearer $(cat /tmp/.gw_t)" -d "{\"model\":\"buddy:glm-5.3\",\"messages\":[{\"role\":\"user\",\"content\":\"回复：ok\"}],\"max_tokens\":60,\"stream\":false}"' | head -c 500
echo

echo '=== 4. AstrBot 容器状态 ==='
docker ps --filter name=astrbot --format '{{.Status}}'

echo '=== 5. AstrBot 日志尾（provider/错误相关） ==='
docker logs astrbot --tail 120 2>&1 | grep -iE 'error|401|provider|unauthor|exception|traceback' | tail -20

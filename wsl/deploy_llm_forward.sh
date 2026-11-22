#!/bin/bash
# 一键部署：把 LLM 网关转发器搬到 WSL 内（2026-11-21）
#
#   · WSL 版转发器监听 0.0.0.0:18902（容器经 docker 网桥 172.19.0.1 访问）
#   · 转发目标 = 当前 Windows vEth:8326（DSH NEXT 网关），每次启动重测地址
#   · cron 每分钟自愈：网络变了或进程死了都会自动重启
#   · AstrBot 的 api_base 指向 http://172.19.0.1:18902/v1
set -eu

WIN_SRC="/mnt/d/xml/dafeiyu/wsl"
DST="/opt/dafeiyu"

echo "=== 1. 拷贝文件 ==="
cp "$WIN_SRC/llm-forward.mjs" "$DST/llm-forward.mjs"
cp "$WIN_SRC/start_llm_forward.sh" "$DST/start_llm_forward.sh"
chmod +x "$DST/start_llm_forward.sh"
echo "  $DST/llm-forward.mjs"
echo "  $DST/start_llm_forward.sh"

echo "=== 2. 写网关 token（供健康探测用，600） ==="
python3 - <<'PYEOF'
import json
d = json.load(open("/opt/dafeiyu/data/astrbot/cmd_config.json", encoding="utf-8-sig"))
k = ""
for s in d.get("provider_sources", []):
    if s.get("id") == "openai":
        k = (s.get("key") or [""])[0]
open("/opt/dafeiyu/.gwtoken", "w").write(k)
print("  token 已写入，长度", len(k))
PYEOF
chmod 600 "$DST/.gwtoken"

echo "=== 3. cron 自愈 ==="
CRON_MARK="# dsh-wsl-llm-forward"
if ! crontab -l 2>/dev/null | grep -qF "$CRON_MARK"; then
  (crontab -l 2>/dev/null || true; \
   echo "$CRON_MARK"; \
   echo "@reboot sleep 20 && /opt/dafeiyu/start_llm_forward.sh >> /opt/dafeiyu/logs/fwd-cron.log 2>&1"; \
   echo "* * * * * /opt/dafeiyu/start_llm_forward.sh >> /opt/dafeiyu/logs/fwd-cron.log 2>&1") | crontab -
  echo "  已装 @reboot + 每分钟巡检"
else
  echo "  cron 条目已存在，跳过"
fi
if pgrep -x cron >/dev/null 2>&1 || pgrep -x crond >/dev/null 2>&1; then
  echo "  cron 守护进程在跑"
else
  echo "  [warn] cron 未运行，改用独立看门狗循环兜底"
  cat > "$DST/start_llm_forward_loop.sh" <<'LOOP'
#!/bin/bash
while true; do /opt/dafeiyu/start_llm_forward.sh; sleep 60; done
LOOP
  chmod +x "$DST/start_llm_forward_loop.sh"
  setsid nohup "$DST/start_llm_forward_loop.sh" >> "$DST/logs/fwd-loop.log" 2>&1 < /dev/null &
  echo "  看门狗已启动（pid $!）"
fi

echo "=== 4. 更新 AstrBot api_base -> http://172.19.0.1:18902/v1 ==="
python3 - <<'PYEOF'
import json, shutil, time
P = "/opt/dafeiyu/data/astrbot/cmd_config.json"
BAK = P + ".bak-wslfwd-" + time.strftime("%Y%m%d-%H%M%S")
d = json.loads(open(P, encoding="utf-8-sig").read())
old = None
for s in d.get("provider_sources", []):
    if s.get("id") == "openai":
        old = s.get("api_base")
        s["api_base"] = "http://172.19.0.1:18902/v1"
shutil.copy2(P, BAK)
with open(P, "w", encoding="utf-8-sig") as f:
    json.dump(d, f, ensure_ascii=False, indent=2)
print("  ", old, "-> http://172.19.0.1:18902/v1")
print("   备份:", BAK)
PYEOF

echo "=== 5. 先拉起一次转发器 ==="
/opt/dafeiyu/start_llm_forward.sh && echo "  首次拉起 OK" || echo "  首次拉起失败（正常现象：防火墙还没放行 8326，属预期）"

echo "=== DONE ==="
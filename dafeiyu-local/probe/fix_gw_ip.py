"""把 AstrBot 的 LLM api_base 更新为当前可用的 Windows vEthernet 地址

2026-11-21：WSL 网络重置后 Windows vEthernet 从 172.17.144.1 变成 172.20.96.1，
而 cmd_config.json 里写死旧地址 → 容器请求全部超时、机器人不说话。

本脚本：
  · 从 Windows 侧读取当前 vEthernet (WSL) 网卡地址（由调用方传入）
  · 更新 provider_sources[openai].api_base
  · 保留备份，校验 JSON 与引用完整性
"""
import json
import shutil
import sys
import time

P = "/opt/dafeiyu/data/astrbot/cmd_config.json"
BAK = P + ".bak-gwip-" + time.strftime("%Y%m%d-%H%M%S")

new_ip = sys.argv[1] if len(sys.argv) > 1 else "172.20.96.1"
port = sys.argv[2] if len(sys.argv) > 2 else "18901"

old_base = None
d = json.loads(open(P, encoding="utf-8-sig").read())

for src in d.get("provider_sources", []):
    if src.get("id") == "openai":
        old_base = src.get("api_base")
        new_base = "http://{}:{}/v1".format(new_ip, port)
        src["api_base"] = new_base
        print("[base] {} -> {}".format(old_base, new_base))

shutil.copy2(P, BAK)
with open(P, "w", encoding="utf-8-sig") as f:
    json.dump(d, f, ensure_ascii=False, indent=2)

chk = json.loads(open(P, encoding="utf-8-sig").read())
cur = [s.get("api_base") for s in chk["provider_sources"] if s.get("id") == "openai"][0]
print("[write] 备份:", BAK)
print("[check] api_base =", cur)
print("[check] main    =", chk["agent_runner"]["config"]["model"]["provider_id"])
"""移除上游已下线的模型 buddy/hy4free（2026-11-22）。

网关实测：buddy/hy4free 返回「当前模型不可用，请切换模型 service info not found」，
该 ID 已不在 CodeBuddy 上游目录里。从 provider / fallback / caption 中一并移除。
"""
import json
import shutil
import time

P = "/opt/dafeiyu/data/astrbot/cmd_config.json"
BAK = P + ".bak-rmhy4-" + time.strftime("%Y%m%d-%H%M%S")
DEAD = "openai/buddy/hy4free"

d = json.loads(open(P, encoding="utf-8-sig").read())
d["provider"] = [p for p in d.get("provider", []) if p.get("id") != DEAD]

ar = d.setdefault("agent_runner", {}).setdefault("config", {}).setdefault("model", {})
ar["fallback_provider_ids"] = [f for f in (ar.get("fallback_provider_ids") or []) if f != DEAD]
if ar.get("provider_id") == DEAD:
    ids = {p["id"] for p in d["provider"]}
    ar["provider_id"] = next((x for x in ["openai/trae/qwen3.8-flash", "openai/trae/deepseek-v4.1-flash",
                                          "openai/trae/glm-5.3-flash", "openai/buddy/hy4-preview"] if x in ids), sorted(ids)[0])

ps = d.setdefault("provider_settings", {})
if ps.get("default_image_caption_provider_id") == DEAD:
    ps["default_image_caption_provider_id"] = "openai/trae/deepseek-v4.1-flash"

shutil.copy2(P, BAK)
with open(P, "w", encoding="utf-8-sig") as f:
    json.dump(d, f, ensure_ascii=False, indent=2)

chk = json.loads(open(P, encoding="utf-8-sig").read())
cids = {p["id"] for p in chk["provider"]}
cm = chk["agent_runner"]["config"]["model"]
print("[check] 残留 hy4free:", DEAD in cids or DEAD in (cm.get("fallback_provider_ids") or []))
print("[check] main:", cm["provider_id"], "OK" if cm["provider_id"] in cids else "MISSING")
print("[check] providers:", sorted(x for x in cids if x.startswith("openai")))
print("[backup]", BAK)
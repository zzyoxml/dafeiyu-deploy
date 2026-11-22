"""修复 AstrBot 模型列表与主模型引用（2026-11-22）

背景：面板里被增删过模型后，agent_runner 主模型指向的 provider 已不存在，
机器人整体不出声。本脚本只做「让引用落地」：
  · 把常用模型补齐进 provider 列表
  · 主模型 / fallback / 图片描述全部对齐到存在的 ID
用法（WSL root）：python3 fix_ofm_providers.py
"""
import json
import shutil
import time

P = "/opt/dafeiyu/data/astrbot/cmd_config.json"
BAK = P + ".bak-ofmfix-" + time.strftime("%Y%m%d-%H%M%S")

d = json.loads(open(P, encoding="utf-8-sig").read())
provs = d.get("provider", [])
ids = {p.get("id") for p in provs}

WANT = [
    ("openai/trae/qwen3.8-flash", "trae/qwen3.8-flash", ["text", "tool_use"]),
    ("openai/trae/deepseek-v4.1-flash", "trae/deepseek-v4.1-flash", ["text", "image", "tool_use"]),
    ("openai/trae/glm-5.3-flash", "trae/glm-5.3-flash", ["text", "image", "tool_use"]),
    ("openai/trae/kimi-k2.5", "trae/kimi-k2.5", ["text", "image", "tool_use"]),
    ("openai/buddy/hy4free", "buddy/hy4free", ["text", "tool_use"]),
    ("openai/buddy/hy4-preview", "buddy/hy4-preview", ["text", "tool_use"]),
    ("openai/buddy/hy3-x", "buddy/hy3-x", ["text", "tool_use"]),
]
added = []
for pid, model, modal in WANT:
    if pid not in ids:
        provs.append({
            "id": pid, "enable": True, "provider_source_id": "openai",
            "model": model, "modalities": modal,
            "custom_extra_body": {}, "max_context_tokens": 0,
        })
        added.append(pid)
d["provider"] = provs
ids = {p.get("id") for p in provs}
print("[add]", added or "无")
print("[ids]", sorted(x for x in ids if x.startswith("openai")))

PREFERRED_MAIN = [
    "openai/trae/qwen3.8-flash",
    "openai/trae/deepseek-v4.1-flash",
    "openai/trae/glm-5.3-flash",
    "openai/buddy/hy4free",
]
ar = d.setdefault("agent_runner", {}).setdefault("config", {}).setdefault("model", {})
old_main = ar.get("provider_id")
main = next((m for m in PREFERRED_MAIN if m in ids), None) or sorted(ids)[0]
ar["provider_id"] = main
print("[main]", old_main, "->", main)

fb = [f for f in (ar.get("fallback_provider_ids") or []) if f in ids and f != main]
for cand in PREFERRED_MAIN + ["openai/trae/kimi-k2.5", "openai/buddy/hy4-preview"]:
    if cand in ids and cand != main and cand not in fb:
        fb.append(cand)
ar["fallback_provider_ids"] = fb
print("[fallback]", fb)

ps = d.setdefault("provider_settings", {})
VISION = ["openai/trae/deepseek-v4.1-flash", "openai/trae/glm-5.3-flash", "openai/trae/kimi-k2.5"]
cur_cap = ps.get("default_image_caption_provider_id")
if cur_cap not in ids:
    ps["default_image_caption_provider_id"] = next((v for v in VISION if v in ids), main)
    print("[caption]", cur_cap, "->", ps["default_image_caption_provider_id"])
else:
    print("[caption] 保持", cur_cap)

shutil.copy2(P, BAK)
with open(P, "w", encoding="utf-8-sig") as f:
    json.dump(d, f, ensure_ascii=False, indent=2)
print("[write] 备份:", BAK)

chk = json.loads(open(P, encoding="utf-8-sig").read())
cids = {p["id"] for p in chk["provider"]}
cm = chk["agent_runner"]["config"]["model"]
print("[check] main:", cm["provider_id"], "OK" if cm["provider_id"] in cids else "MISSING")
print("[check] fallback OK:", all(f in cids for f in cm.get("fallback_provider_ids") or []))
import json
import shutil
import time
import urllib.request

# token 不写死：从 WSL 侧的 .gwtoken 读取（2026-12-30 审查后脱敏）
NEW_TOKEN = open("/opt/dafeiyu/.gwtoken").read().strip()
P = "/opt/dafeiyu/data/astrbot/cmd_config.json"


def gateway_models():
    """经 WSL 转发器 18902 拉网关模型列表（顺带端到端验证链路）"""
    req = urllib.request.Request(
        "http://127.0.0.1:18902/v1/models",
        headers={"Authorization": "Bearer " + NEW_TOKEN},
    )
    with urllib.request.urlopen(req, timeout=15) as r:
        return {m["id"] for m in json.load(r)["data"]}


try:
    valid = gateway_models()
    print(f"网关模型数: {len(valid)}")
except Exception as e:
    print("!! 网关模型列表获取失败:", e)
    valid = None

# 旧名 -> 新名的特殊映射（无法机械转换的）
OVERRIDES = {
    "ofm/our-free-model/kilo-auto/free": "buddy:auto",
    "buddy/hy4flash-free": "buddy:hy4.1-flash",
    "tokenrhythm/xing4.1-preview": "buddy:glm-5.3",
}


def remap(m):
    if m in OVERRIDES:
        return OVERRIDES[m]
    if m.startswith("ofm/trae/"):
        return "trae:" + m[len("ofm/trae/"):]
    if m.startswith("ofm/"):
        return "buddy:" + m[len("ofm/"):]
    if m.startswith("buddy/") or m.startswith("trae/"):
        return m.replace("/", ":", 1)
    return m


bak = P + ".bak-8327-" + time.strftime("%m%d%H%M%S")
shutil.copy(P, bak)
print("备份:", bak)

d = json.load(open(P, encoding="utf-8-sig"))
changed = []

for s in d.get("provider_sources", []):
    if s.get("id") == "openai":
        if s.get("key") != [NEW_TOKEN]:
            s["key"] = [NEW_TOKEN]
            changed.append("provider_sources[openai].key -> 新 token")
        if s.get("api_base") != "http://172.19.0.1:18902/v1":
            s["api_base"] = "http://172.19.0.1:18902/v1"
            changed.append("api_base -> http://172.19.0.1:18902/v1")

for p in d.get("provider", []):
    m = p.get("model")
    if not m:
        continue
    nm = remap(m)
    if nm == m:
        continue
    if valid is not None and nm not in valid:
        print(f"!! 警告: 映射结果 {nm} 不在网关列表, 保留原值 {m}")
        continue
    p["model"] = nm
    changed.append(f"{p.get('id')}: model {m} -> {nm}")

with open(P, "w", encoding="utf-8") as f:
    json.dump(d, f, ensure_ascii=False, indent=2)

print("\n".join(changed) if changed else "(无变更)")

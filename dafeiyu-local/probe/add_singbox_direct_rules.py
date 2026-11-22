"""给 SakuraCat(sing-box) 添加国内 AI 上游直连规则

背景：系统代理开着时，OFM 插件访问 CodeBuddy/Trae 等国内上游会被分流到海外节点，
上游拒绝 → fetch failed。把相关域名加进"直连"自定义规则即可。

做法：读写 shared_preferences.json 的 flutter.custom_routing_rules，
按 value 去重后追加 direct 规则；写前备份。
SakuraCat 运行中时需重启客户端（或重新应用配置）才生效。
"""
import json
import os
import shutil
import time

PREF = os.path.join(
    os.environ["APPDATA"], "SakuraCat", "SakuraCat", "shared_preferences.json"
)

# 需要直连的域名（国内 AI 上游 + DSH 网关相关）
DOMAINS = [
    "copilot.tencent.com",
    "www.codebuddy.cn",
    "codebuddy.cn",
    "api.codebuddy.cn",
    "tencent.com",
    "qq.com",
    "myqcloud.com",
    "trae.ai",
    "trae.com.cn",
    "api.trae.ai",
    "bigmodel.cn",
    "open.bigmodel.cn",
    "aliyuncs.com",
    "volces.com",
    "deepseek.com",
    "api.deepseek.com",
    "moonshot.cn",
    "minimaxi.com",
    "hunyuan.tencent.com",
]

bak = PREF + ".bak-directrule-" + time.strftime("%Y%m%d-%H%M%S")
shutil.copy2(PREF, bak)
print("[backup]", bak)

raw = open(PREF, encoding="utf-8").read()
data = json.loads(raw)

rules_raw = data.get("flutter.custom_routing_rules", "[]")
rules = json.loads(rules_raw)
print("[before] 规则数:", len(rules))

existing = {r.get("value") for r in rules if isinstance(r, dict)}
added = []
for d in DOMAINS:
    if d in existing:
        continue
    rules.append({
        "type": "domain_suffix" if d.count(".") <= 1 and not d.startswith(("api.", "www.", "open.")) else "domain",
        "value": d,
        "comment": "国内 AI 上游直连",
        "outbound": "direct",
        "enabled": True,
    })
    added.append(d)

data["flutter.custom_routing_rules"] = json.dumps(rules, ensure_ascii=False, separators=(",", ":"))
with open(PREF, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, separators=(",", ":"))

print("[added]", len(added), added)
print("[after] 规则数:", len(rules))

chk = json.loads(open(PREF, encoding="utf-8").read())
cr = json.loads(chk["flutter.custom_routing_rules"])
print("[check] direct 规则:", sum(1 for r in cr if r.get("outbound") == "direct"))
for r in cr:
    if r.get("outbound") == "direct" and "AI" in (r.get("comment") or ""):
        print("   ", r["type"], r["value"], "->", r["outbound"])

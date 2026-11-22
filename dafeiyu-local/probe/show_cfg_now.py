import json
d = json.load(open("/opt/dafeiyu/data/astrbot/cmd_config.json", encoding="utf-8-sig"))
for s in d["provider_sources"]:
    print("api_base:", s.get("api_base"), "| proxy:", repr(s.get("proxy")))
ids = {p["id"] for p in d.get("provider", [])}
m = d["agent_runner"]["config"]["model"]
print("main:", m["provider_id"], "OK" if m["provider_id"] in ids else "MISSING")
print("fallback OK:", all(f in ids for f in m.get("fallback_provider_ids") or []))
print("providers:", sorted(ids))
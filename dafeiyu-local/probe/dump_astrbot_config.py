import json

with open('/opt/dafeiyu/data/astrbot/cmd_config.json') as f:
    cfg = json.load(f)

ps = cfg.get('provider_sources', [])

if isinstance(ps, list):
    for v in ps:
        if not isinstance(v, dict):
            print(f'(non-dict) {v!r}')
            continue
        print(f"--- id={v.get('id')} type={v.get('type')} ---")
        print(f"  enable: {v.get('enable')}")
        print(f"  key: {str(v.get('key', ''))[:24]}...")
        print(f"  base_url: {v.get('base_url', '')}")
        for p in v.get('provider', []):
            print(f"  provider: id={p.get('id')}, model={p.get('model')}, enable={p.get('enable')}")
elif isinstance(ps, dict):
    for k, v in ps.items():
        print(f'--- {k} ---')
        print(f'  {json.dumps(v, ensure_ascii=False)[:300]}')

print()
print(f"selected_provider: {cfg.get('selected_provider', '?')}")

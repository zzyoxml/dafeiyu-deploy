import json

with open('/opt/dafeiyu/data/astrbot/cmd_config.json') as f:
    cfg = json.load(f)

for p in cfg.get('provider', []):
    print("id={} | model={} | src={} | enable={} | modalities={}".format(
        p.get('id'), p.get('model'), p.get('provider_source_id'),
        p.get('enable'), p.get('modalities')))

print()
print("t2i:", json.dumps(cfg.get('t2i'), ensure_ascii=False)[:400])
print("t2i_endpoint:", json.dumps(cfg.get('t2i_endpoint'), ensure_ascii=False)[:400])
print("t2i_active_template:", cfg.get('t2i_active_template'))
print("default_image_caption_provider_id:", cfg.get('provider_settings', {}).get('default_image_caption_provider_id'))

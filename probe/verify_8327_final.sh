#!/bin/bash
# 8327 切换收尾复核：端口引用一致性 + 语法 + 端到端链路
echo '=== 1. 关键文件 8327 确认 ==='
grep -n '8327' /mnt/d/xml/dafeiyu/llm-forward.mjs /opt/dafeiyu/llm-forward.py /opt/dafeiyu/start_llm_forward.sh /mnt/d/xml/dafeiyu/autostart.bat 2>/dev/null | head -20
echo
echo '=== 2. 部署副本与仓库一致性 ==='
diff /mnt/d/xml/dafeiyu/wsl/llm-forward.py /opt/dafeiyu/llm-forward.py >/dev/null && echo 'llm-forward.py 一致' || echo 'llm-forward.py 有差异'
diff /mnt/d/xml/dafeiyu/wsl/start_llm_forward.sh /opt/dafeiyu/start_llm_forward.sh >/dev/null && echo 'start_llm_forward.sh 一致' || echo 'start_llm_forward.sh 有差异'
echo
echo '=== 3. 语法检查 ==='
bash -n /opt/dafeiyu/start_llm_forward.sh && echo 'start_llm_forward.sh 语法 OK'
python3 -m py_compile /opt/dafeiyu/llm-forward.py && echo 'llm-forward.py 语法 OK'
echo
echo '=== 4. 端到端复测（容器 -> 18902 /v1/models） ==='
docker exec astrbot sh -c 'curl -s -o /dev/null -w "%{http_code}" --max-time 8 -H "Authorization: Bearer $(cat /tmp/.gw_t)" http://172.19.0.1:18902/v1/models'
echo
echo '=== 5. 当前转发进程 ==='
pgrep -af 'llm-forward' | head -5

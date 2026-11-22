#!/usr/bin/env python3
"""LLM 网关 TCP 转发器 · WSL 侧版（Python 实现）

为什么用 Python 而不是 node：
  2026-11-22 排查发现，本机(node)监听的 0.0.0.0:18902 对「容器来源」的
  连接存在诡异问题——TCP 握手成功、数据发出后立刻被对端干净关闭（FIN、零字节）；
  而同机 Python 监听的服务对容器客户端却完整收发。node/Python 实现互换验证过，
  故本转发器改用 Python。Windows 侧的 llm-forward.mjs（node）因走回环不受影响。

链路：容器(172.19.0.x) -> 本进程 0.0.0.0:18902 -> Windows vEth:18901
      -> Windows node 转发器 -> 127.0.0.1:8326 网关。
地址全部走环境变量，由 start_llm_forward.sh 每分钟自愈重测。
"""
import os
import socket
import sys
import threading

LISTEN_HOST = os.environ.get("DSH_FWD_HOST", "0.0.0.0")
LISTEN_PORT = int(os.environ.get("DSH_FWD_PORT", "18902"))
TARGET_HOST = os.environ.get("DSH_GW_HOST", "127.0.0.1")
TARGET_PORT = int(os.environ.get("DSH_GW_PORT", "8326"))


def pump(src: socket.socket, dst: socket.socket) -> None:
    """单向搬运字节；任一端关闭即拆除两端。"""
    try:
        while True:
            data = src.recv(65536)
            if not data:
                break
            dst.sendall(data)
    except OSError:
        pass
    finally:
        for s in (src, dst):
            try:
                s.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass


def handle(client: socket.socket) -> None:
    upstream = socket.socket()
    upstream.settimeout(10)
    try:
        upstream.connect((TARGET_HOST, TARGET_PORT))
    except OSError:
        client.close()
        return
    upstream.settimeout(None)
    threading.Thread(target=pump, args=(client, upstream), daemon=True).start()
    threading.Thread(target=pump, args=(upstream, client), daemon=True).start()


def main() -> int:
    srv = socket.socket()
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((LISTEN_HOST, LISTEN_PORT))
    srv.listen(128)
    print(
        "forward %s:%d -> %s:%d ready"
        % (LISTEN_HOST, LISTEN_PORT, TARGET_HOST, TARGET_PORT),
        flush=True,
    )
    while True:
        try:
            client, _ = srv.accept()
        except OSError:
            continue
        threading.Thread(target=handle, args=(client,), daemon=True).start()
    return 0


if __name__ == "__main__":
    sys.exit(main())
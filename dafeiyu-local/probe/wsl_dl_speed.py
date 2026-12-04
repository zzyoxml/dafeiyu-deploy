import sys
import time
import urllib.request

URL = "https://github.com/microsoft/WSL/releases/download/3.0.5/Microsoft.WSL_3.0.5.0_x64_ARM64.msixbundle"

def speed_test(url, label, seconds=6):
    req = urllib.request.Request(url, headers={"Range": "bytes=0-10485759"})
    t0 = time.time()
    total = 0
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            while time.time() - t0 < seconds:
                d = r.read(1024 * 256)
                if not d:
                    break
                total += len(d)
    except Exception as e:
        print("%-28s 失败: %r" % (label, e))
        return
    dt = time.time() - t0
    mbs = total / dt / 1e6
    eta = 679 / mbs if mbs > 0 else 0
    print("%-28s %.2f MB/s（679MB 约需 %.0f 分钟）" % (label, mbs, eta / 60))

speed_test(URL, "GitHub 直连")
speed_test("https://ghfast.top/" + URL, "ghfast.top 镜像")
speed_test("https://gh-proxy.com/" + URL, "gh-proxy.com 镜像")
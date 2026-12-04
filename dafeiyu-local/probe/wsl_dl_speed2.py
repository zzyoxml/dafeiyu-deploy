import time
import urllib.request

BUNDLE = "https://github.com/microsoft/WSL/releases/download/3.0.5/Microsoft.WSL_3.0.5.0_x64_ARM64.msixbundle"
KERNEL = "https://wslstorestorage.blob.core.windows.net/wslblob/wsl_update_x64.msi"

MIRRORS = [
    ("GitHub 直连", BUNDLE),
    ("ghfast.top", "https://ghfast.top/" + BUNDLE),
    ("gh-proxy.com", "https://gh-proxy.com/" + BUNDLE),
    ("ghproxy.net", "https://ghproxy.net/" + BUNDLE),
    ("gh.ddlc.top", "https://gh.ddlc.top/" + BUNDLE),
    ("ghproxy.cc", "https://ghproxy.cc/" + BUNDLE),
    ("Azure 内核 MSI", KERNEL),
]

def speed_test(url, label, seconds=6):
    req = urllib.request.Request(url, headers={"Range": "bytes=0-10485759"})
    t0 = time.time()
    total = 0
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            while time.time() - t0 < seconds:
                d = r.read(256 * 1024)
                if not d:
                    break
                total += len(d)
    except Exception as e:
        print("%-16s 失败: %r" % (label, repr(e)[:60]))
        return 0
    dt = time.time() - t0
    mbs = total / dt / 1e6
    print("%-16s %.2f MB/s" % (label, mbs))
    return mbs

results = []
for label, url in MIRRORS:
    m = speed_test(url, label)
    results.append((m, label, url))

results.sort(reverse=True)
best = results[0]
if best[0] > 0:
    print("\n最快: %s（%.2f MB/s）" % (best[1], best[0]))
    print("679MB 预计: %.0f 分钟" % (679 / best[0] / 60))
else:
    print("\n全部失败")
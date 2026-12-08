#!/usr/bin/env bash
# v1.1.0 发布：清理误提交脚本 → 打 tag → 创建 Release → 上传 exe 资产
cd /d/桌面/_dsh_clone || exit 1
export GIT_TERMINAL_PROMPT=0

# 1) 移除误提交的本地发布脚本
if git ls-files --error-unmatch publish.sh >/dev/null 2>&1; then
  git rm --cached -q publish.sh
  rm -f publish.sh
  git add -A
  git commit -q -m "chore: 移除误提交的本地发布脚本"
  git -c credential.helper=wincred push origin main && echo "cleanup_pushed"
fi

# 2) 打 tag 并推送
if ! git rev-parse -q --verify "refs/tags/v1.1.0" >/dev/null; then
  git tag -a v1.1.0 -m "v1.1.0 — 目录探测能力增强（注册表 / 运行记录 / 缓存 / 双队列扫描）"
  git -c credential.helper=wincred push origin v1.1.0 && echo "tag_pushed"
else
  echo "tag_exists"
fi

# 3) 取 token
TOKEN=$(printf "protocol=https\nhost=github.com\n\n" | git -c credential.helper=wincred credential fill | sed -n 's/^password=//p')
if [ -z "$TOKEN" ]; then echo "NO_TOKEN"; exit 1; fi
export GH_TOKEN="$TOKEN"

python - <<'PY'
import json, os, re, sys, urllib.parse, urllib.request
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

REPO = "HFRin/DSH-OneClick-Doctor"
tok = os.environ["GH_TOKEN"]
hdr = {"Authorization": "Bearer " + tok, "Accept": "application/vnd.github+json",
       "User-Agent": "dsh-doctor-release", "X-GitHub-Api-Version": "2022-11-28"}

txt = open("CHANGELOG.md", encoding="utf-8").read()
m = re.search(r"^## v1\.1\.0.*?(?=^## v1\.0\.5)", txt, re.S | re.M)
body = m.group(0).strip() if m else "见 CHANGELOG.md"
body = re.sub(r"^## v1\.1\.0[^\n]*\n+", "", body).strip()

payload = json.dumps({"tag_name": "v1.1.0", "name": "v1.1.0 — 目录探测能力增强",
                      "body": body, "draft": False, "prerelease": False}).encode("utf-8")
req = urllib.request.Request("https://api.github.com/repos/%s/releases" % REPO, data=payload,
                             method="POST", headers=dict(hdr, **{"Content-Type": "application/json"}))
try:
    with urllib.request.urlopen(req, timeout=60) as r:
        rel = json.load(r)
    print("RELEASE_OK", rel["tag_name"], rel["html_url"])
except Exception as e:
    print("RELEASE_FAIL", type(e).__name__, e)
    try:
        print(e.read().decode("utf-8")[:600])
    except Exception:
        pass
    sys.exit(1)

fn = "DSH一键诊断.exe"
if os.path.isfile(fn):
    up_url = "https://uploads.github.com/repos/%s/releases/%d/assets?name=%s" % (
        REPO, rel["id"], urllib.parse.quote(fn))
    with open(fn, "rb") as f:
        data = f.read()
    up = urllib.request.Request(up_url, data=data, method="POST",
                                headers=dict(hdr, **{"Content-Type": "application/octet-stream"}))
    try:
        with urllib.request.urlopen(up, timeout=180) as r:
            a = json.load(r)
        print("ASSET_OK", a["name"], a["size"], a["browser_download_url"])
    except Exception as e:
        print("ASSET_FAIL", type(e).__name__, e)
        try:
            print(e.read().decode("utf-8")[:400])
        except Exception:
            pass
PY

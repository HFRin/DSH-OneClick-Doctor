#!/usr/bin/env bash
# 修正用户名残留：仓库 homepage、文档链接、tag 与 Release 说明
cd "/d/桌面/DSH-OneClick-Doctor-v1.1.0" || exit 1
export GIT_TERMINAL_PROMPT=0
PROXY=http://127.0.0.1:44895
TOKEN=$(printf "protocol=https\nhost=github.com\n\n" | git -c credential.helper=wincred credential fill | sed -n 's/^password=//p')
[ -z "$TOKEN" ] && { echo NO_TOKEN; exit 1; }

echo "== 1) 修仓库 homepage =="
printf '{"homepage":"https://github.com/HFRin/DSH-OneClick-Doctor/releases/latest"}' > hp.json
curl -s -m 40 -X PATCH -H "Authorization: Bearer $TOKEN" -H "Accept: application/vnd.github+json" \
  -H "Content-Type: application/json" --data-binary @hp.json \
  https://api.github.com/repos/HFRin/DSH-OneClick-Doctor > hp_res.json
python -c "
import json
d=json.load(open('hp_res.json',encoding='utf-8'))
print('homepage =',d.get('homepage'))
print('full_name =',d.get('full_name'))
"
rm -f hp.json hp_res.json

echo "== 2) 提交文档修正 =="
git add -A
git commit -q -m "docs: 账号改名后统一仓库链接与版权署名（HF-MTF → HFRin）

- README / README_EN 徽章与下载链接、版权署名
- SECURITY / CODE_OF_CONDUCT 的 Issue 与私密报告链接
- LICENSE 版权署名改为 HFRin (Nie Lin)
- CHANGELOG 保留一句旧账号名说明，便于对照历史" && echo committed
git -c http.proxy=$PROXY -c https.proxy=$PROXY -c credential.helper=wincred push origin main && echo pushed

echo "== 3) tag 跟随 =="
git tag -f -a v1.1.0 -m "v1.1.0 — 目录探测能力增强（注册表 / 运行记录 / 缓存 / 双队列扫描）"
git -c http.proxy=$PROXY -c https.proxy=$PROXY -c credential.helper=wincred push -f origin v1.1.0 && echo tag_ok

echo "== 4) Release 说明（含下载与校验值）=="
python - <<'PY'
import json, re
SHA = "3456e9bb27d8afad7296794ee906257a549a1693ea1af17c04aab4b33057752b"
txt = open("CHANGELOG.md", encoding="utf-8").read()
m = re.search(r"^## v1\.1\.0.*?(?=^## v1\.0\.5)", txt, re.S | re.M)
body = re.sub(r"^## v1\.1\.0[^\n]*\n+", "", m.group(0).strip()).strip() if m else "见 CHANGELOG.md"
body += """

---

### 下载

- **可执行文件**：[DSH一键诊断.exe](https://github.com/HFRin/DSH-OneClick-Doctor/raw/v1.1.0/DSH%E4%B8%80%E9%94%AE%E8%AF%8A%E6%96%AD.exe)
  —— 114688 字节
- 直链打不开时：进仓库根目录点 `DSH一键诊断.exe`，选 **Download raw file**
- 校验（PowerShell）：`(Get-FileHash .\\DSH一键诊断.exe -Algorithm SHA256).Hash`，应为
  `""" + SHA + """`
- 自己编译：`一键编译.bat`（用系统自带 `csc.exe`）

> 本版未挂 Release 附件：发布环境到 `uploads.github.com` 的连接被阻断（直连与代理均不可达），
> 安装包由 tag 内文件直接提供，内容与本 tag 源码一致。

### 怎么验证这次探测增强

```bat
DSH一键诊断.exe --probe
DSH一键诊断.exe --probe --no-fast --no-cache
DSH一键诊断.exe --auto
```

`--probe` 会写明这次是**哪条线索**找到的；`--no-fast` 下逐条列出「已尝试 / 未命中」，
反馈探测不到时把这段贴进 issue 即可。
"""
json.dump({"body": body}, open("release_payload.json", "w", encoding="utf-8"), ensure_ascii=False)
print("payload_body_len", len(body))
PY
curl -s -m 40 -X PATCH -H "Authorization: Bearer $TOKEN" -H "Accept: application/vnd.github+json" \
  -H "Content-Type: application/json" --data-binary @release_payload.json \
  https://api.github.com/repos/HFRin/DSH-OneClick-Doctor/releases/473569757 > rel_res.json
python -c "
import json
d=json.load(open('rel_res.json',encoding='utf-8'))
b=d.get('body') or ''
print('release=',d.get('tag_name'),'body_len=',len(b),'有下载段=', '### 下载' in b, '有校验值=', '3456e9bb' in b)
"
rm -f release_payload.json rel_res.json

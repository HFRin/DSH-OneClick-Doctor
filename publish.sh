#!/usr/bin/env bash
# 提交 + 推送（直连优先，失败走系统代理）。幂等：已提交过就只推送。
cd /d/桌面/_dsh_clone || exit 1
export GIT_TERMINAL_PROMPT=0

if ! git diff --cached --quiet 2>/dev/null || ! git diff --quiet 2>/dev/null || [ -n "$(git ls-files --others --exclude-standard)" ]; then
  git add -A
  git commit -F /d/桌面/commit_msg.txt
  echo "commit_exit=$?"
else
  echo "nothing_to_commit"
fi
git log --oneline -2

if git push origin main 2>/tmp/push1.err; then
  echo "PUSH_OK_DIRECT"
else
  echo "direct_failed:"; tail -4 /tmp/push1.err
  if git -c http.proxy=http://127.0.0.1:44895 -c https.proxy=http://127.0.0.1:44895 push origin main 2>/tmp/push2.err; then
    echo "PUSH_OK_PROXY"
  else
    echo "PUSH_FAIL:"; tail -6 /tmp/push2.err
  fi
fi
git log --oneline -1 origin/main 2>/dev/null || true

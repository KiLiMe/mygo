#!/usr/bin/env bash
# 把 my-go-custom 同步到上游 egoist/mygo 之上：
# 自有提交线性重放（不产生 merge 提交），再 --force-with-lease 推送 fork。
#
# 用法：
#   scripts/sync-upstream.sh            # 同步 upstream/main
#   BRANCH=其他分支 scripts/sync-upstream.sh
#
# 前置：upstream remote 只跟踪 main（见 git config remote.upstream.fetch）。
set -euo pipefail

BRANCH=${BRANCH:-my-go-custom}
UPSTREAM_BRANCH=${UPSTREAM_BRANCH:-main}

cd "$(git rev-parse --show-toplevel)"

if [ -n "$(git status --porcelain)" ]; then
	echo "工作区不干净，先提交或 stash："
	git status --short
	exit 1
fi

current=$(git rev-parse --abbrev-ref HEAD)
if [ "$current" != "$BRANCH" ]; then
	echo "切换到 $BRANCH（当前 $current）"
	git switch "$BRANCH"
fi

git fetch --prune origin
git fetch --prune upstream

upstream_ref="upstream/$UPSTREAM_BRANCH"
behind=$(git rev-list --count "HEAD..$upstream_ref")
ahead=$(git rev-list --count "$upstream_ref..HEAD")
echo "上游 $upstream_ref = $(git rev-parse --short "$upstream_ref") $(git log -1 --pretty=%s "$upstream_ref")"
echo "落后 $behind 个提交，领先 $ahead 个自有提交"

if [ "$behind" -eq 0 ]; then
	echo "上游没有新提交，无需 rebase。"
else
	if ! git rebase "$upstream_ref"; then
		echo
		echo "rebase 冲突：手工处理后 git add -A && git rebase --continue"
		echo "放弃并回到原状：git rebase --abort"
		exit 1
	fi
fi

git push --force-with-lease origin "$BRANCH"
echo "完成：$BRANCH（$(git rev-parse --short HEAD)）已同步到 origin"

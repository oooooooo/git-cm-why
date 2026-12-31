#!/usr/bin/env bash
# git-cm を一時リポジトリで実行して確かめる。claude は、決まった文を返す偽物に置き換える
set -u

GIT_CM=$(cd "$(dirname "$0")" && pwd)/git-cm
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
FAILED=0

# git hook などから実行されても、呼び出し元のリポジトリに触らない
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export HOME=$WORK GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_EDITOR=true
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid
export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

mkdir "$WORK/bin"
cat >"$WORK/bin/claude" <<'FAKE'
#!/usr/bin/env bash
cat >"$FAKE_DIR/stdin"
cat "$FAKE_DIR/reply"
FAKE
chmod +x "$WORK/bin/claude"
export PATH=$WORK/bin:$PATH FAKE_DIR=$WORK

# 本物の claude（haiku）が返した文
MESSAGE='fix(conf): increase API timeout to 60 seconds

The overnight batch job waits about 40 seconds for the upstream API.'

# 変更が 1 つあるリポジトリを作り、その中へ移動する
setup() {
  rm -rf "$WORK/repo" "$WORK/stdin"
  git init -q "$WORK/repo"
  cd "$WORK/repo" || exit 1
  echo 'TIMEOUT = 30' >conf.py
  git add conf.py
  git commit -qm init
  echo 'TIMEOUT = 60' >conf.py
  printf '%s\n' "$MESSAGE" >"$WORK/reply"
}

check() { # 名前 期待 実際
  if [ "$2" = "$3" ]; then
    echo "ok: $1"
  else
    printf 'NG: %s\n--- 期待\n%s\n--- 実際\n%s\n' "$1" "$2" "$3"
    FAILED=1
  fi
}

setup
check "件名、空行、変更理由を表示する" "$MESSAGE" "$("$GIT_CM")"

setup
FENCE='```'
printf '%s\n' "$FENCE" "$MESSAGE" "$FENCE" >"$WORK/reply"
check "返答を囲む \`\`\` は表示しない" "$MESSAGE" "$("$GIT_CM")"

setup
"$GIT_CM" "夜間バッチで 40 秒かかる" >/dev/null
check "引数の変更理由を claude に渡す" \
  "Reason given by the author: 夜間バッチで 40 秒かかる" "$(head -n 1 "$WORK/stdin")"
check "変更理由と一緒に差分も渡す" "+TIMEOUT = 60" "$(grep '^+TIMEOUT' "$WORK/stdin")"

setup
HASH_MESSAGE="$MESSAGE
#42 reported it."
printf '%s\n' "$HASH_MESSAGE" >"$WORK/reply"
"$GIT_CM" -c "夜間バッチで 40 秒かかる" >/dev/null
check "-c は、# で始まる行も含めて全文をコミットする" "$HASH_MESSAGE" "$(git log -1 --format=%B)"
check "-c と一緒に渡した変更理由も claude に渡す" \
  "Reason given by the author: 夜間バッチで 40 秒かかる" "$(head -n 1 "$WORK/stdin")"

# 使い方の誤りは、claude を呼ばず、コミットもせずに終了コード 2 で終わる
check_usage_error() { # 名前 期待するエラー文 引数...
  local name=$1 expected=$2 status=0
  shift 2
  setup
  "$GIT_CM" "$@" >/dev/null 2>"$WORK/stderr" || status=$?
  check "$name" "2
$expected
Try 'git-cm -h'.
init" "$status
$(cat "$WORK/stderr")
$(git log --format=%s)"
  check "$name（claude を呼ばない）" "" "$(ls "$WORK/stdin" 2>/dev/null)"
}
check_usage_error "引用符のない変更理由を断る" "git-cm: 余分な引数: api" slow api
check_usage_error "変更理由の後ろの -c を断る" "git-cm: 余分な引数: -c" "slow api" -c
check_usage_error "未知のオプションを断る" "git-cm: 不明なオプション: -x" -x

check "-h は使い方を表示する" "使い方: git cm [-c] [変更理由]" "$("$GIT_CM" -h | head -n 1)"

exit "$FAILED"

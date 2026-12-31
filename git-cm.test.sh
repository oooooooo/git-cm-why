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

# 本物の claude（opus）が返した文
ENGLISH="fix(conf): increase TIMEOUT from 30 to 60

The nightly batch's upstream API takes 40 seconds to respond."
JAPANESE='fix(conf): TIMEOUT を 30 から 60 に引き上げ

夜間バッチで上流 API の応答が 40 秒かかるため。'
GUESS='- 再試行で上流 API の負荷が増えるのを避けたかった'
REPLY="$ENGLISH

[JA]
$JAPANESE

[GUESS]
$GUESS"

# 変更が 1 つあるリポジトリを作り、その中へ移動する
setup() {
  rm -rf "$WORK/repo" "$WORK/stdin"
  git init -q "$WORK/repo"
  cd "$WORK/repo" || exit 1
  echo 'TIMEOUT = 30' >conf.py
  git add conf.py
  git commit -qm init
  echo 'TIMEOUT = 60' >conf.py
  printf '%s\n' "$REPLY" >"$WORK/reply"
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
"$GIT_CM" >"$WORK/stdout" 2>"$WORK/stderr"
check "英語と日本語を、貼り付けて実行できるコマンドで 1 つずつ出す" \
"git add -A && git commit -m 'fix(conf): increase TIMEOUT from 30 to 60

The nightly batch'\\''s upstream API takes 40 seconds to respond.'

git add -A && git commit -m 'fix(conf): TIMEOUT を 30 から 60 に引き上げ

夜間バッチで上流 API の応答が 40 秒かかるため。'" "$(cat "$WORK/stdout")"
check "AI の推測は、標準エラーに分けて出す" "
AI が推測した理由:
$GUESS" "$(cat "$WORK/stderr")"

for LANGUAGE in ENGLISH JAPANESE; do
  setup
  echo 'x = 1' >new.py
  # 英語のコマンドは 1〜3 行目、日本語のコマンドは 5 行目から
  if [ "$LANGUAGE" = ENGLISH ]; then LINES_TO_RUN=1,3p; else LINES_TO_RUN=5,99p; fi
  "$GIT_CM" 2>/dev/null | sed -n "$LINES_TO_RUN" >"$WORK/command"
  bash "$WORK/command" >/dev/null
  check "出したコマンド（$LANGUAGE）を実行すると、すべての変更をその文でコミットする" \
    "${!LANGUAGE}
未コミット: " "$(git log -1 --format=%B)
未コミット: $(git status --short)"
done

# script は、端末につないだときの表示を記録する
setup
CYAN=$'\e[36m' GREEN=$'\e[32m' YELLOW=$'\e[33m' END=$'\e[0m'
check "端末では、英語・日本語・推測を色分けして表示する" \
"${CYAN}git add -A && git commit -m 'fix(conf): increase TIMEOUT from 30 to 60$END

${CYAN}The nightly batch'\\''s upstream API takes 40 seconds to respond.'$END

${GREEN}git add -A && git commit -m 'fix(conf): TIMEOUT を 30 から 60 に引き上げ$END

${GREEN}夜間バッチで上流 API の応答が 40 秒かかるため。'$END

${YELLOW}AI が推測した理由:$END
${YELLOW}$GUESS$END" "$(script -qec "$GIT_CM" /dev/null </dev/null | tr -d '\r')"

setup
FENCE='```'
printf '%s\n' "$FENCE" "$REPLY" "$FENCE" >"$WORK/reply"
check "返答を囲む \`\`\` は表示しない" "$(cat "$WORK/stdout")" "$("$GIT_CM" 2>/dev/null)"

setup
"$GIT_CM" "夜間バッチで 40 秒かかる" >/dev/null 2>&1
check "引数の変更理由を claude に渡す" \
  "Reason given by the author: 夜間バッチで 40 秒かかる" "$(head -n 1 "$WORK/stdin")"
check "変更理由と一緒に差分も渡す" "+TIMEOUT = 60" "$(grep '^+TIMEOUT' "$WORK/stdin")"

setup
HASH_MESSAGE="$ENGLISH

$JAPANESE
#42 reported it."
printf '%s\n' "$ENGLISH" "[JA]" "$JAPANESE" "#42 reported it." "[GUESS]" "$GUESS" >"$WORK/reply"
cat >"$WORK/bin/editor" <<'EDITOR'
#!/usr/bin/env bash
cp "$1" "$FAKE_DIR/edited"
EDITOR
chmod +x "$WORK/bin/editor"
# 利用者が commentChar を変えていても、推測はコミットに入らない
git config core.commentChar ';'
GIT_EDITOR=editor "$GIT_CM" -c "夜間バッチで 40 秒かかる" >/dev/null
check "-c は、# で始まる行も含めて、推測を除いた全文をコミットする" "$HASH_MESSAGE" "$(git log -1 --format=%B)"
check "-c と一緒に渡した変更理由も claude に渡す" \
  "Reason given by the author: 夜間バッチで 40 秒かかる" "$(head -n 1 "$WORK/stdin")"

check "-c は、AI の推測をエディタに出す" "$GUESS" "$(grep -xF -e "$GUESS" "$WORK/edited")"

# 60 は git add 済み、90 と new.py は git add していない
setup_staged() {
  setup
  git add conf.py
  echo 'TIMEOUT = 90' >conf.py
  echo 'x = 1' >new.py
}

setup_staged
"$GIT_CM" >"$WORK/stdout" 2>/dev/null
check "git add した変更があれば、コマンドに git add を付けない" "git commit -m 'fix(conf): increase TIMEOUT from 30 to 60" \
  "$(head -n 1 "$WORK/stdout")"
check "git add した変更があれば、それだけを claude に渡す" "+TIMEOUT = 60" \
  "$(grep -E '^\+TIMEOUT|new\.py' "$WORK/stdin")"

setup_staged
"$GIT_CM" -c >/dev/null 2>&1
check "git add した変更があれば、-c はそれだけをコミットする" "TIMEOUT = 60
 M conf.py
?? new.py" "$(git show HEAD:conf.py)
$(git status --short)"

setup
echo 'x = 1' >new.py
"$GIT_CM" -c >/dev/null 2>&1
check "git add した変更がなければ、-c は新しいファイルを含むすべての変更をコミットする" \
  "conf.py
new.py
未コミット: " "$(git show --format= --name-only HEAD)
未コミット: $(git status --short)"

setup
echo 'x = 1' >new.py
STATUS=0
GIT_EDITOR=false "$GIT_CM" -c >/dev/null 2>&1 || STATUS=$?
check "コミットを中止したら、git add していない状態に戻す" "1
 M conf.py
?? new.py" "$STATUS
$(git status --short)"

setup_staged
GIT_EDITOR=false "$GIT_CM" -c >/dev/null 2>&1
check "コミットを中止しても、利用者が git add した変更は残す" "MM conf.py
?? new.py" "$(git status --short)"

# 推測とメッセージを分けられない返答は、推測がコミットに混ざりうるので使わない
check_bad_reply() { # 名前 返答
  local status=0
  setup
  printf '%s\n' "$2" >"$WORK/reply"
  "$GIT_CM" -c >/dev/null 2>&1 || status=$?
  check "$1" "1 / init /  M conf.py" "$status / $(git log --format=%s) / $(git status --short)"
}
check_bad_reply "[GUESS] の行がない返答は、ステージもコミットもしない" "$ENGLISH
[JA]
$JAPANESE"
check_bad_reply "[JA] の行がない返答は、ステージもコミットもしない" "$ENGLISH
[GUESS]
$GUESS"
check_bad_reply "メッセージが空の返答は、ステージもコミットもしない" "[JA]
[GUESS]
$GUESS"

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

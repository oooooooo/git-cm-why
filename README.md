# git-cm-why

> コードには How  
> テストコードには What  
> コミットログには Why  
> コードコメントには Why not
>
> — [t_wada](https://x.com/t_wada/status/904916106153828352)

Claude Code CLI で、コミットメッセージの下書きを日本語と英語の両方で作る

- [Conventional Commits](https://www.conventionalcommits.org/ja/v1.0.0/) の形式で書く
- 英語と日本語の両方を、貼り付けて実行できる `git commit -m '…'` の形で出す
- 変更理由（why）は人間が決める
  - AI が推測した理由も、人間が見落としに気づくための参考として出す
- `git add` した変更があれば、それだけを対象にする。なければ、新しいファイルを
含むすべての変更を対象にする

`git cm "夜間バッチで上流 API の応答が 40 秒かかる"` の出力例：

```text
git add -A && git commit -m 'fix(conf): increase TIMEOUT from 30 to 60

The upstream API takes 40 seconds to respond during the nightly batch.'

git add -A && git commit -m 'fix(conf): TIMEOUT を 30 から 60 に引き上げ

夜間バッチで上流 API の応答が 40 秒かかるため。'

AI が推測した理由:
- 40 秒ちょうどではなく 60 にしたのは、応答時間のばらつきに備えて余裕を
  持たせるためかもしれない。
- TIMEOUT が夜間バッチ以外の処理でも共有されている場合、障害時の待ち時間が
  延びる点を許容した暫定対応の可能性がある。
```

## 必要なもの

- ログイン済みの Claude Code CLI。`ANTHROPIC_API_KEY` は使わない

## インストール

リポジトリを取得し、`PATH` の通ったディレクトリにリンクを作る。

```sh
git clone https://github.com/oooooooo/git-cm-why
cd git-cm-why
ln -s "$PWD/git-cm" ~/.local/bin/git-cm
```

## 使い方

```sh
git cm              # コミットのコマンドと AI の推測を表示する
git cm "理由"       # 理由を指定する。日本語でも英語でもよい
git cm -c           # エディタを開いてコミットする
git cm -c "理由"    # 理由を指定してコミットする
```

## 制限

- `git add` した変更がないとき、新しいファイルは、中身を渡さず、名前だけを
AI に渡す（30 個まで）。中身も伝えるには、先に `git add` する
- `*.lock`、`*-lock.*`、`*.min.*` の差分は AI に渡さない。`mutex-lock.ts` の
ようなソースも除かれる。残りの差分は先頭の 8,000 バイトだけを渡す

## テスト

```sh
./git-cm.test.sh
```

テストは偽の `claude` を使うので、AI が書く文の内容は確かめない。

## 既存ツールとの違い

|                      | git-cm        | [aicommit2](https://github.com/tak-bro/aicommit2) | [opencommit](https://github.com/di-sukharev/opencommit) | [aicommits](https://github.com/Nutlope/aicommits) |
| -------------------- | ------------- | ------------------------------------------------- | ------------------------------------------------------- | ------------------------------------------------- |
| 言語                   | 英語と日本語の両方     | 1 つを選ぶ                                            | 1 つを選ぶ                                                  | 1 つを選ぶ                                            |
| Conventional Commits | 既定            | 既定                                                | 既定                                                      | 設定で選ぶ                                             |
| 理由を決める人              | 人間。AI は推測だけ   | AI                                                | AI                                                      | AI に理由を求めない                                       |
| 理由の渡し方               | `git cm "理由"` | 専用の方法なし                                           | `--context`                                             | 専用の方法なし                                           |
| AI の推測               | メッセージと分ける     | 分けない                                              | 分けない                                                    | 分けない                                              |
| Claude のログイン         | 使える           | 使える（試験版）                                          | 使えない                                                    | 使える                                               |
| API キー               | 使えない          | 使える                                               | 使える                                                     | 使える                                               |
| `git add` した分だけを対象   | できる           | できる                                               | できる                                                     | できる                                               |
| `git add` 前の変更も対象    | 自動            | `--add-all`                                       | 確認後に全部                                                  | `--all`（新規は除く）                                    |
| git hook             | なし            | あり                                                | あり                                                      | あり                                                |
| 複数の案から選ぶ             | できない          | できる                                               | できない（作り直しは可）                                            | できる                                               |
| 過去の書き方に合わせる          | しない           | する                                                | しない                                                     | しない                                               |

2026-12-31 時点

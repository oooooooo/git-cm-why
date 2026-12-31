# git-cm

> コードには How\
> テストコードには What\
> コミットログには Why\
> コードコメントには Why not
>
> — [t_wada](https://x.com/t_wada/status/904916106153828352)

コミットしていない変更から、Claude Code CLI でコミットメッセージの下書きを作る。

- 英語と日本語の両方を出す
- 変更理由（why）は人間が指定する。AI の推測はメッセージに入れない
- AI の推測は、人間が見落としに気づくための参考として、メッセージと分けて出す

`git cm "夜間バッチで上流 API の応答が 40 秒かかる"` の出力例：

```text
fix(conf): increase TIMEOUT from 30 to 60

The upstream API takes 40 seconds to respond during the nightly batch.

fix(conf): TIMEOUT を 30 から 60 に引き上げ

夜間バッチで上流 API の応答が 40 秒かかるため。

AI が推測した理由（メッセージには入らない）:
- 40 秒ちょうどではなく 60 にしたのは、応答時間のばらつきに備えて余裕を
  持たせるためかもしれない。
- TIMEOUT が夜間バッチ以外の処理でも共有されている場合、障害時の待ち時間が
  延びる点を許容した暫定対応の可能性がある。
```

## 既存ツールとの違い

| | git-cm | [aicommit2] | [opencommit] | [aicommits] |
| --- | --- | --- | --- | --- |
| 言語 | 英語と日本語の両方 | 1 つを選ぶ | 1 つを選ぶ | 1 つを選ぶ |
| 理由を決める人 | 人間 | AI | AI | AI に理由を求めない |
| 理由の渡し方 | `git cm "理由"` | 専用の方法なし | `--context` | 専用の方法なし |
| AI の推測 | メッセージと分ける | 分けない | 分けない | 分けない |
| Claude のログイン | 使える | 使える（試験版） | 使えない | 使える |
| 対象の変更 | すべて | `git add` した分 | `git add` した分 | `git add` した分 |
| git hook | なし | あり | あり | あり |
| 候補から選ぶ | できない | できる | 作り直しだけ | できる |
| 過去の書き方に合わせる | しない | する | しない | しない |

2026-12-31 に、各ツールの README とソースを読んで比べた。ツールは実行して
いない。

## 必要なもの

- Bash と Git
- ログイン済みの [Claude Code](https://claude.com/claude-code)。
  `ANTHROPIC_API_KEY` は使わず、Claude Code にログインしたアカウントを使う

## インストール

このディレクトリで、`PATH` の通ったディレクトリにリンクを作る。

```sh
ln -s "$PWD/git-cm" ~/.local/bin/git-cm
```

## 使い方

```sh
git cm              # メッセージと AI の推測を表示する
git cm "理由"       # 理由を指定する。日本語でも英語でもよい
git cm -c           # すべての変更をステージし、エディタを開いてコミットする
git cm -c "理由"    # 理由を指定してコミットする
```

- 理由を指定せず、コードのコメントなど差分の中にも理由がなければ、件名だけに
  なる
- 推測は標準エラーに出すので、`git cm | clip.exe` のようにつなぐとメッセージ
  だけが渡る
- `-c` のエディタでは、要らない言語を消す。`>8` の線より下にある推測は
  コミットに入らない。正しい推測があれば、線より上に移す。線は消さない

## 制限

- `git add` した分だけをコミットすることはできない。`-c` はすべての変更を
  コミットする
- 未追跡のファイルは、名前だけを 30 個まで AI に渡す
- `*.lock`、`*-lock.*`、`*.min.*` の差分は AI に渡さない。`mutex-lock.ts` の
  ようなソースも除かれる。残りの差分は先頭の 8,000 バイトだけを渡す

## テスト

```sh
./git-cm.test.sh
```

テストは偽の `claude` を使うので、AI が書く文の内容は確かめない。

[aicommit2]: https://github.com/tak-bro/aicommit2
[opencommit]: https://github.com/di-sukharev/opencommit
[aicommits]: https://github.com/Nutlope/aicommits

# マンドレイク農園（仮） Phase 1

4×4の畑を歩き、耕し、種をまき、水をやり、眠ってマンドレイクを育てる試作版です。
収穫時の戦闘はフェーズ2で実装するため、フェーズ1では収穫待ち表示まで確認できます。

場面は **Title → Play ⇄ Menu（手帳）** の3つで、キーはフェーズごとに変わります:

- タイトル: `Z` / `Space` / `Enter` で開始。
- 農園（Play）: 矢印または WASD で移動、`Z` で正面の区画へ作業、`Space` / `Enter` で手帳。
- 手帳（Menu）: 上下で選択、`Z` / `Enter` で決定、`Space` で閉じる。「朝まで眠る」で一日が進みます。

## 始め方

Flix コンパイラはエンジンリポの `bin/flix` ラッパ経由で呼ぶので、devbox shell の外でも動きます。
エンジンの場所が既定（生成時に埋め込み）と違うときは `ENGINE=/path/to/flix_game_engine` を付けてください。

| コマンド | 何をするか |
|---|---|
| `make run`    | ゲームを起動する（窓が開く） |
| `make debug`  | 保存即反映(watchFile)と F8 を有効にして起動 |
| `make check`  | 型検査だけ走らせる（一番速い確認） |
| `make test`   | テストを実行する |
| `make palette` | Studio 用の色の写し(`assets/sandbox_game.palette.json`)を作り直す |
| `make bake`   | `gallery/` に title / field / ready / barnside / menu の5場面を焼く（決定的） |
| `make bench`  | 焼いた絵を golden とバイト比較する |
| `make golden` | いまの gallery を golden として祝福する |
| `make atelier-preview` | atelier/ の候補と assets/ の現行を debug/atelier/ に焼く |

## 読む順（全体像のつかみ方）

**遊ぶ → 読む（エントリ→状態→描画） → JSON をいじる** の3段で仕組みが見えます。

1. まず `make run` で遊ぶ（移動→耕す→種まき→水やり→睡眠を試す）。
2. コードは **エントリ→状態→描画** の順で読む:
   1. `src/Main.flix` … エントリ。Doc を読み込み、入力・状態更新・描画をループに登録する目次。
      冒頭 doc に**毎フレームの流れ（どの行が何か）**が書いてある。まずここ。
   2. `src/World.flix` … 状態と規則。フェーズ Title→Play⇄Menu、畑・体力・種・日数・メッセージタイマー。
   3. `src/Controls.flix` … フェーズ別のキー割当（冒頭の操作説明はここが実体）。
   4. `src/View.flix` … 画面の合成。HUD の手帳タブと図版キャプション、タイトル、手帳。
   5. `src/ViewField.flix` … 地面（小道・草株・畑床）。
   6. `src/ViewProps.flix` … 立ち物（納屋・井戸・柵・薬草・杭・作物・主人公）を Depth の帯で Y ソート。
   7. `src/MapDoc.flix` / `src/ThemeDoc.flix` / `src/SampleDoc.flix` … Doc 層（JSON→レコード、fail-open）。
      ほかに `src/Palette.flix`（Studio 用パレットの書き出し）と `src/bake/Bake.flix`（決定的な焼き出し）。
3. `assets/` の JSON を保存即反映でいじる。まずはこの3つ:
   - `sandbox_game.map.json` の `rows` … 畑 `P` や柵 `f` を増やすと間取りが変わる。
   - `sandbox_game.theme.json` の `accent` … 主人公の服の色が変わる。
   - `sample.kind.json` の `walkSpeed` … 歩く速さが変わる。

数値・色・絵は `assets/` の Doc（保存即反映）:

- `assets/sample.kind.json` … 調整値（歩行速度・体力・表示秒数 `messageSeconds`・目標本数 `goalReady` など）と、
  画面に出る全文言。
- `assets/sandbox_game.theme.json` … 色票。`accent` は主人公の藍の野良着。`src/ThemeDoc.flix` が読む。
- `assets/sandbox_game.map.json` … 農園の間取り。歩ける場所・物の置き場・畑区画・開始位置が全部ここ。
- `assets/sandbox_game.sprite.json` … ドット絵一式（hero 4方向・納屋・井戸・マンドレイク3段ほか）。
  絵は差し色 1 色で平らに塗り、ふち光・影は読み込み時に `PxShade` が乗せます。
- `assets/sandbox_game.shader.json` … 昼の草地の宣言シェーダー（背景の塗り）。
  書き方は engine の `docs/shader-doc.md`。
- `assets/fx/*.fx.json` … 農作業の手応えの粒（耕す・種まき・水やり・空振り）。
  書き方は engine の `docs/fx.schema.json`、色は `@名前` でテーマから引きます。
- `assets/sandbox_game.palette.json` … Studio のドット絵エディタに「意味色キー → 実色」を教える写し（生成物）。
  `make palette` で書き出す。手で直さない（色を変えるのはテーマ側）。

それぞれに Studio 用の schema（sections 方言 / sprite は draft-07）が並んでいて、
`project.json` の `editor.resources` が宣言しています。Studio で開けばそのまま編集できます。

## 絵の開発ループ

- **画風は最初に決めて `AGENTS.local.md` に書く**。この骨組みの見た目は一例で、
  そのまま引き継ぐ物ではありません（決め方は `.claude/skills/visual-dict`）。
- `make bake` で `gallery/` に決定的な PNG を焼き、`make golden` で祝福、`make bench` で防護。
- 候補のスプライト・テーマは `atelier/` に置き、`make atelier-preview` で `debug/atelier/` に焼いて目視。

## AI エージェント向け指針の配布（sync-agents）

エンジン側で `make sync-agents GAME=/path/to/このゲーム` を実行すると、エンジン共通の
エージェント指針（agents-pack/AGENTS.core.md）とこのゲームの `AGENTS.local.md` を連結した
`AGENTS.md` が生成され、共通スキルが `.claude/skills/` にコピーされます。`AGENTS.md` は
生成物なので直接編集せず、ゲーム固有の原則は `AGENTS.local.md` に書いて再 sync してください。

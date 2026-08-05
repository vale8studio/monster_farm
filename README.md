# マンドレイク農園（仮） Phase 1

4×4の畑を歩き、耕し、種をまき、水をやり、眠ってマンドレイクを育てる試作版です。
収穫時の戦闘はフェーズ2で実装するため、フェーズ1では収穫待ち表示まで確認できます。

操作は矢印キーまたはWASDで移動、`Z`で正面の区画へ作業、`Space`または`Enter`で
メニューを開閉します。メニューの「朝まで眠る」で一日が進みます。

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
| `make bake`   | ギャラリー PNG を焼く（決定的） |
| `make bench`  | 焼いた絵を golden とバイト比較する |
| `make golden` | いまの gallery を golden として祝福する |
| `make atelier-preview` | atelier/ の候補と assets/ の現行を debug/atelier/ に焼く |

## 読む順（全体像のつかみ方）

**遊ぶ → 読む → JSON をいじる** の順で仕組みが見えます。

1. まず `make run` で遊ぶ（移動→耕す→種まき→水やり→睡眠を試す）。
2. コードは **エントリ→状態→描画** の順で読む:
   1. `src/Main.flix` … 3 つを App に繋いで起動する目次。冒頭 doc に**毎フレームの流れ
      （入力→状態更新→描画 がどの行か）**が書いてある。まずここ。
   2. `src/World.flix` … 畑16区画、体力、種、日数と、農作業・成長の規則。
   3. `src/View.flix` … 草地、納屋、畑、作物、主人公、HUDを層に分けて描く。
   4. `src/Controls.flix` … キーの割り当てと Doc の読み直し。
   5. `src/bake/Bake.flix` … 決定的な場面を PNG に焼く（golden とアトリエ）。
3. 手触り・色・絵は下の `assets/` の Doc を保存即反映でいじる。

数値・色・絵は `assets/` の Doc（保存即反映）:

- `assets/sample.kind.json` … 歩行速度、最大体力、開始時の種、画面に表示する文言。
- `assets/*.theme.json` … 色票。`src/ThemeDoc.flix` が読む。
- `assets/sandbox_game.palette.json` … Studio のドット絵エディタに「意味色キー → 実色」を教える写し（生成物）。
  つや・影のような派生色はコードで導いていて Studio からは見えないので、`make palette` で
  書き出して `*.sprite.json` の `paletteFile` から指す。手で直さない（色を変えるのはテーマ側）。
- `assets/*.sprite.json` … ドット絵（文字格子）。entityId は `<パッケージ名>.sprites`。
  絵は差し色 1 色で平らに塗り、ふち光・影は読み込み時に `PxShade` が乗せます。
- `assets/*.shader.json` … 背景の塗り（画素ごとの計算）。単色の四角の代わり。
  書き方は engine の `docs/shader-doc.md`。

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

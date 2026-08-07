# マンドレイク農園（仮）

畑を歩き、耕し、種をまき、水をやり、眠ってマンドレイクを育て、
**育ち切った株を引き抜いて戦い、夜に出荷した金で借金を返して次の種と道具を開ける**
ところまでの試作版です。マンドレイクは6種、戦闘は三すくみだけ、
畑は 2×2 から始まり、店で買って 5×5 まで広がります。

場面は **Title → Play ⇄ Menu（手帳）** と、引き抜いたときに入る
**Confirm（確認）→ Battle（三すくみ）→ Result（決着）** です:

キーは役割ごとに 1 つずつです。**画面の一番下に、その場面で使えるキーが常に出ます。**

| キー | 役目 |
|---|---|
| 矢印 / WASD | 移動・カーソル。向いていない方向を押すと、その場で向きだけ変わります |
| `Space` | 畑の作業（耕す・まく・水やり・引き抜く）だけ |
| `Enter` | 決定（メニュー・確認・戦闘・店・帳場・タイトル・知らせの送り） |
| `Escape` | 引き返す（手帳を閉じる・店を出る・引き抜くのをやめる） |
| `M` | 手帳を開く |
| `Z` | 設定（キーの割り当て）。どの場面からでも開けます |

作業・決定・引き返す・手帳の 4 つは、`Z` の設定画面で好きなキーへ替えられます
（移動と `Z` だけは固定）。画面の一番下のキー帯は、いまの割り当てから組み立てます。

戦闘の `Escape` は「にげる」にしていません。手仕舞いは満額の2割を捨てる決断なので、
キー1つで通らないよう明示的に選ばせます。

（エンジンの `GameEngine.Key` に `F` と `E` が無いため、既定の決定は `Enter`、手帳は `M` です。）

引き抜く＝戦いを申し込むことなので、収穫できる区画での作業キーがそのまま戦闘開始です。
負けても逃げても株は土から出て、満額の2割が手に入ります（死にません。失うのは一日だけ）。
稼いだ金は高い種か道具に変わり、道具は1つで畑と戦闘の両方を動かします
（鉄の鍬＝耕しの体力-1 と 攻撃力+4）。

収穫は「いつでもできる作業」ではなく**期限つきの決断**です。育ち切った株には残り夜数が
数字で乗り、0 の夜を越すと畑から逃げます。借金は難しさではなく**時計**で、毎朝ふくらむ一方、
返した割合（返済率）が店の次の棚を開ける鍵になります。

抜いたぶんはその場では金になりません。夜の帳場でまとめて出荷され、**販路の倍率**が
掛かって初めて所持金に入ります。また同じ種に**5勝**すると抜き方を体が覚え、以後その種は
戦わずに抜けます — 戦闘画面に入る相手は、いつでも今の自分にとっての格上だけになります。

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
| `make bake`   | `gallery/` に 16 場面を焼く（決定的）。title / field / watered / ready / barnside / menu / confirm / battle / result / shop-menu / shop-seed / shop-tool / settings / ledger / escape / mastered |
| `make bench`  | 焼いた絵を golden とバイト比較する |
| `make golden` | いまの gallery を golden として祝福する |
| `make atelier-preview` | atelier/ の候補と assets/ の現行を debug/atelier/ に焼く |

## 読む順（全体像のつかみ方）

**遊ぶ → 読む（エントリ→状態→描画） → JSON をいじる** の3段で仕組みが見えます。

1. まず `make run` で遊ぶ（移動→耕す→種まき→水やり→睡眠を試す）。
2. コードは **エントリ→状態→描画** の順で読む:
   1. `src/Main.flix` … エントリ。Doc を読み込み、入力・状態更新・描画をループに登録する目次。
      冒頭 doc に**毎フレームの流れ（どの行が何か）**が書いてある。まずここ。
   2. `src/World.flix` … 状態と規則。フェーズ遷移、畑・体力・種・日数・お金、引き抜きの流れ。
   3. `src/Battle.flix` … 三すくみの読み合いだけを持つ純粋なルール（勝敗表・相手の手・1ターンの解決）。
      1戦の前提（三すくみの効き方・相手の素性・道具の効き目）は `Battle.Setup` に束ねて渡します。
   4. `src/Controls.flix` … フェーズ別のキー割当（冒頭の操作説明はここが実体）。
   5. `src/View.flix` … 画面の合成。HUD の手帳タブと図版キャプション、タイトル、手帳、引き抜きの確認。
   6. `src/ViewBattle.flix` … 穴の底の戦闘画面。
   6b. `src/ViewShop.flix` … 店（分類の一覧と、選んだ分類の棚）。
   6d. `src/ViewSettings.flix` … 設定画面（キーの割り当て）。
   6c. `src/ViewNight.flix` … 一日の終わりの2画面（夜の帳場・夜中の脱走）。
   7. `src/ViewField.flix` … 地面（小道・草株・畑床）。
   8. `src/ViewProps.flix` … 立ち物（納屋・井戸・柵・薬草・杭・作物・主人公）を Depth の帯で Y ソート。
   9. `src/ViewPaper.flix` … 畑と戦闘が共有する古紙のパネル・文字・目盛り。
   10. `src/MapDoc.flix` / `src/ThemeDoc.flix` / `src/SampleDoc.flix` / `src/BattleDoc.flix`
       / `src/MandrakeDoc.flix` / `src/ShopDoc.flix` / `src/EconomyDoc.flix`
       / `src/ControlsDoc.flix` … Doc 層（JSON→レコード、fail-open）。
      ほかに `src/Palette.flix`（Studio 用パレットの書き出し）と `src/bake/Bake.flix`（決定的な焼き出し）。
3. `assets/` の JSON を保存即反映でいじる。まずはこの3つ:
   - `sandbox_game.map.json` の `rows` … `P` は畑になりうる最大の広さ。柵 `f` を増やすと間取りが変わる。
   - `sandbox_game.theme.json` の `accent` … 主人公の服の色が変わる。
   - `sample.kind.json` の `walkSpeed` … 歩く速さが変わる。`graceDays` を 1 にすると収穫の期限が厳しくなる。

数値・色・絵は `assets/` の Doc（保存即反映）:

- `assets/sample.kind.json` … 畑の調整値（歩行速度・体力・表示秒数 `messageSeconds`・目標本数 `goalReady` など）と、
  畑に出る全文言。
- `assets/battle.kind.json` … 三すくみの効き方（`playerAttack` / `guardCounter` / `shoutDrop` /
  `clashDamage` / `stunTurns`）・負けと逃げの取り分 `salvageRate`・相手の癖
  `enemyFightRate` / `enemyGuardRate`・戦闘を飛ばすまでの勝ち数 `masterWins` と、
  確認・戦闘・決着に出る全文言。
- `assets/mandrake.kind.json` … 育てられるマンドレイクの図鑑。`rows` に1行足すと**種が増えます**
  （コードは変えません）。タネの値段・売値・HP・攻撃力・収穫待ちの姿がここ。
- `assets/shop.kind.json` … 店の品ぞろえと文言。`gear` に1行足すと**品が増えます**。
  軸が 2 本あり、`category` は**並ぶ棚**（タネ／畑を広げる／ジョウロ／販路／のうぐとツナギ）、
  `line` は**効き目の系統**（field / watering / market / hoe / suit）。
  同じ系統は重ねて買うのではなく上へ乗り換えるので、**`grade` がいちばん大きい 1 つだけが効きます**。
  「のうぐと ツナギ」の棚には鍬とツナギという別の系統が並ぶので、片方だけ買っても
  もう片方は 0 のままです。`base*` は何も買っていない時の効き目です。
- `assets/controls.kind.json` … 起動時のキー割り当てと、設定画面の文言。
- `assets/economy.kind.json` … 借金・毎朝の利息・一度に返す額と、夜の帳場の文言。
  種と道具の `unlockAt` は、ここで数える返済率と突き合わされて棚の開き方を決めます。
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

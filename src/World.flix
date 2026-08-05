mod World {

    /// 現在表示している場面を表す。
    pub enum Phase with Eq {
        case Title // 表紙を表示している。
        case Play  // 農園を操作している。
        case Menu  // 休息メニューを開いている。
    }

    /// 1区画の土とマンドレイクの成長段階を表す。
    pub enum PlotState with Eq {
        case Wild   // まだ耕していない。
        case Tilled // 耕したが種はない。
        case Seeded // 種が土の中にある。
        case Sprout // 小さな芽が出ている。
        case Young  // 葉と根が育っている。
        case Ready  // 引き抜けるまで育っている。
    }

    /// 農園手帳で選べる操作を表す。
    pub enum MenuItem with Eq {
        case Sleep // 眠って翌朝へ進む。
        case Close // 農園へ戻る。
    }

    /// 1区画の場所、成長状態、水やり状態をまとめる。
    pub type alias Plot = {
        cell = Grid.Cell,   // 区画が置かれているマス。
        state = PlotState,  // 土または作物の現在段階。
        watered = Bool      // 今夜の成長条件を満たしたか。
    }

    /// 農作業の手応えに使う粒の効果一式（fx.json 4 本の読み込み結果）。
    pub type alias FxSpecs = {
        till = FxDoc.Spec,   // 耕した瞬間の土くれ。
        sow = FxDoc.Spec,    // 種をまいた瞬間の種粒。
        water = FxDoc.Spec,  // 水やりのしぶき。
        deny = FxDoc.Spec    // 空振り（体力切れ・種切れ）の吐息。
    }

    /// 効果なしの一式。テストや読み込み前の置き場（粒が出ないだけで進行は同じ）。
    pub def emptyFx(): FxSpecs =
        { till = FxDoc.empty(), sow = FxDoc.empty(),
          water = FxDoc.empty(), deny = FxDoc.empty() }

    /// フェーズ1の進行に必要なゲーム状態をまとめる。
    pub type alias World = {
        doc = SampleDoc.Doc,          // 調整値と表示文言。
        theme = ThemeDoc.Doc,         // 描画に使う色票。
        sprites = PxSpriteDoc.Doc,    // 読み込み済みのドット絵。
        shader = ShaderDoc.Spec,      // 背景面に使う宣言シェーダー。
        map = MapDoc.Doc,             // 農園の間取り（歩ける場所と物の置き場）。
        fx = FxSpecs,                 // 農作業の手応えの粒。
        bursts = List[Fx.Burst],      // 進行中の粒の効果（寿命は Fx.expire が回収）。
        fxSeed = Int32,               // 撃つたびに変える粒の通し番号。
        wokeAt = Option[Float64],     // 最後に目覚めた時刻。朝のフェードに使う。
        phase = Phase,                // 現在の場面。
        hero = Grid.Cell,             // 主人公が立つマス。
        facing = Dir4.Dir4,           // 主人公が向く方向。
        stepGauge = Float64,          // 次のマス移動までの待ち時間。
        t = Float64,                  // 演出を動かす通算秒。
        day = Int32,                  // 農園で経過した日数。
        stamina = Int32,              // 残り体力。
        seeds = Int32,                // 種袋の残数。
        plots = List[Plot],            // 畑の全区画。
        menuCursor = Int32,            // 手帳で選択中の位置。
        message = String,             // 行動の結果を伝える文。
        messageT = Float64,           // 結果文の残り表示秒。0 で操作ヒントへ戻る。
        activeDocsWritten = String     // Studioへ通知済みのDoc情報。
    }

    /// ゲーム画面の論理幅を返す。
    pub def width(): Float64 = 480.0

    /// ゲーム画面の論理高さを返す。
    pub def height(): Float64 = 300.0

    /// マップ1マスのピクセル寸法を返す。
    pub def tileSize(): Float64 = 16.0

    /// 主人公スプライトを描く時の拡大率を返す（10×18 の等倍）。
    pub def spriteScale(): Int32 = 1

    /// 主人公スプライトの描画寸法を返し、素材欠損時は安全な寸法へ戻す。
    pub def heroBox(w: World): Vec2.Vec2 =
        PxSprite.sizeOf(w#sprites, "hero", "idle", spriteScale())
            |> Option.getWithDefault({ x = 10.0, y = 18.0 })

    /// スプライト変更を監視するファイルパスを返す。
    pub def spritePath(): String = "assets/sandbox_game.sprite.json"

    /// シェーダー変更を監視するファイルパスを返す。
    pub def shaderPath(): String = "assets/sandbox_game.shader.json"

    /// スプライト色へふち光と接地影を付ける対応関係を定義する。
    /// 中の色の文字 → (明るい側, 暗い側) の文字。sprite.json の legend と対で読む。
    def shadeRamp(): PxShade.Ramp =
        Map#{ 'a' => ('A', 'd'), 'l' => ('L', 'k'), 't' => ('T', 'g'), 'o' => ('o', 'O') }

    /// 平ら塗りの小物（人物・作物・薬草・土盛り）にだけ読み込み時の陰影を乗せる。
    /// 納屋・井戸・柵・杭は 3 階調の手塗り、アイコンは版画のような線画なので掛けない
    /// （自動のふち光が手塗りの面を汚す）。
    pub def polished(theme: ThemeDoc.Doc, doc: PxSpriteDoc.Doc): PxSpriteDoc.Doc =
        PxShade.polishWith(name -> match name {
            case "barn"      => PxShade.none()
            case "well"      => PxShade.none()
            case "fence_seg" => PxShade.none()
            case "stake"     => PxShade.none()
            case other       =>
                if (String.startsWith(prefix = "icon_", other)) PxShade.none()
                else theme#shade
        }, shadeRamp(), doc)

    /// タイトル画面から始まる新しいゲーム状態を作る。
    /// ゲームループはControls.stepが入力、World.stepが更新、View.frameが描画を担当する。
    /// 場面遷移は title -> play -> menu -> play の順で進む。
    pub def initial(doc: SampleDoc.Doc, theme: ThemeDoc.Doc, sprites: PxSpriteDoc.Doc,
                    shader: ShaderDoc.Spec, map: MapDoc.Doc, fx: FxSpecs): World =
        { doc = doc, theme = theme, sprites = polished(theme, sprites), shader = shader,
          map = map, fx = fx, bursts = Nil, fxSeed = 0, wokeAt = None,
          phase = Phase.Title, hero = startCell(map), facing = Dir4.Up,
          stepGauge = 0.0, t = 0.0, day = 1, stamina = doc#maxStamina,
          seeds = doc#startSeeds, plots = initialPlots(map), menuCursor = 0,
          message = doc#startMessage, messageT = 0.0, activeDocsWritten = "" }

    /// 間取りが指す主人公の開始マスを返す。指定が無い盤では畑の南に立つ。
    pub def startCell(map: MapDoc.Doc): Grid.Cell =
        MapDoc.cellsOf(map, "start")
            |> List.head
            |> Option.getWithDefault({ x = 14, y = 11 })

    /// エンジンのDoc編集機能へ表示するファイル一覧を返す。
    pub def activeDocs(_w: World): List[(String, List[String])] =
        ("sample", SampleDoc.path() :: Nil)
            :: ("theme", ThemeDoc.path() :: Nil)
            :: ("sprite", spritePath() :: Nil)
            :: ("shader", shaderPath() :: Nil)
            :: ("map", MapDoc.path() :: Nil)
            :: ("fx", Controls.fxTillPath() :: Controls.fxSowPath()
                :: Controls.fxWaterPath() :: Controls.fxDenyPath() :: Nil)
            :: Nil

    /// 手帳の項目を表示順で返す。
    pub def menuItems(): List[MenuItem] =
        MenuItem.Sleep :: MenuItem.Close :: Nil

    /// 手帳の項目をDocで編集可能な表示文へ変換する。
    pub def menuLabel(item: MenuItem, w: World): String =
        match item {
            case MenuItem.Sleep => w#doc#menuSleep
            case MenuItem.Close => w#doc#menuClose
        }

    /// 今日すでに水やりを済ませた区画の数を数える。
    pub def wateredCount(w: World): Int32 =
        w#plots |> List.filter(p -> p#watered) |> List.length

    /// 間取りの P マスから、初期状態が未開墾の区画一覧を作る。
    pub def initialPlots(map: MapDoc.Doc): List[Plot] =
        MapDoc.cellsOf(map, "plot")
            |> List.map(cell -> { cell = cell, state = PlotState.Wild, watered = false })

    /// 2つのグリッド座標が同じマスか判定する。
    pub def sameCell(a: Grid.Cell, b: Grid.Cell): Bool =
        a#x == b#x and a#y == b#y

    /// 指定マスにある畑区画を探す。
    pub def plotAt(cell: Grid.Cell, w: World): Option[Plot] =
        List.find(p -> sameCell(p#cell, cell), w#plots)

    /// 主人公が向いている隣のマスを返す。
    pub def targetCell(w: World): Grid.Cell =
        Grid.neighborOf(w#hero, w#facing)

    /// 畑の成長状態をテストやデバッグ用の固定名へ変換する。
    pub def plotStateName(s: PlotState): String =
        match s {
            case PlotState.Wild   => "wild"
            case PlotState.Tilled => "tilled"
            case PlotState.Seeded => "seeded"
            case PlotState.Sprout => "sprout"
            case PlotState.Young  => "young"
            case PlotState.Ready  => "ready"
        }

    /// 収穫待ちまで育ったマンドレイクの数を数える。
    pub def readyCount(w: World): Int32 =
        w#plots |> List.filter(p -> p#state == PlotState.Ready) |> List.length

    /// 結果文を残り秒つきで掲示する。秒数が尽きると View が操作ヒントへ戻す。
    def say(line: String, w: World): World =
        { message = line, messageT = w#doc#messageSeconds | w }

    /// アニメーション時間と結果文の残り秒を進め、終わった粒の効果を回収し、
    /// プレイ中だけ押し続けた移動を反映する。
    pub def step(direction: Option[Dir4.Dir4], dt: Float64, w: World): World =
        let ticked = { t = w#t + dt, messageT = Clock.countdown(w#messageT, dt),
                       bursts = Fx.expire(w#t + dt, w#bursts) | w };
        match ticked#phase {
            case Phase.Play => walk(direction, Clock.countdown(ticked#stepGauge, dt), ticked)
            case _          => ticked
        }

    /// Docで設定した歩行速度に従ってマス移動を繰り返す。
    def walk(direction: Option[Dir4.Dir4], gauge: Float64, w: World): World =
        match direction {
            case None => { stepGauge = gauge | w }
            case Some(d) =>
                if (gauge > 0.0)
                    { stepGauge = gauge, facing = d | w }
                else {
                    let stepped = stepOnce(d, { stepGauge = gauge | w });
                    if (not sameCell(stepped#hero, w#hero))
                        { stepGauge = stepInterval(w) | stepped }
                    else stepped
                }
        }

    /// 1マスの移動を試み、移動できなくても主人公の向きを更新する。
    /// 案内文はここでは書かない — 操作ヒントは View が毎フレーム hintFor から導く。
    pub def stepOnce(direction: Dir4.Dir4, w: World): World =
        let faced = { facing = direction | w };
        let target = Grid.neighborOf(w#hero, direction);
        if (walkable(target, w)) { hero = target | faced } else faced

    /// Docの歩行速度を次のマス移動までの待ち時間へ変換する。
    def stepInterval(w: World): Float64 =
        1.0 / Float64.max(1.0, w#doc#walkSpeed)

    /// 主人公が指定マスに立てるか判定する。盤の外と、物が置かれたマスには立てない
    /// — 見える物と、ぶつかる物は、同じ間取り Doc から出る。
    pub def walkable(cell: Grid.Cell, w: World): Bool =
        let d = MapDoc.dims(w#map);
        Grid.inRectOf(cell, d#cols, d#rows)
            and not blocks(MapDoc.roleAt(w#map, cell))

    /// 歩行を遮る役割かを判定する。柵・建物・杭は通れず、畑と薬草は踏み入れる。
    def blocks(role: Option[String]): Bool =
        match role {
            case Some("block") => true
            case Some("barn")  => true
            case Some("well")  => true
            case Some("fence") => true
            case Some("stake") => true
            case _             => false
        }

    /// 耕しに要る体力を返す。
    pub def tillCost(): Int32 = 2

    /// 種まきと水やりに要る体力を返す。
    pub def workCost(): Int32 = 1

    /// 現在の場面に応じて決定操作を処理する。
    pub def confirm(w: World): World =
        match w#phase {
            case Phase.Title => say(w#doc#startMessage, { phase = Phase.Play | w })
            case Phase.Menu  => confirmMenu(w)
            case Phase.Play  => workTarget(w)
        }

    /// タイトル画面を除き、農園手帳を開閉する。
    pub def toggleMenu(w: World): World =
        match w#phase {
            case Phase.Play  => say(w#doc#menuMessage, { phase = Phase.Menu, menuCursor = 0 | w })
            case Phase.Menu  => { phase = Phase.Play, messageT = 0.0 | w }
            case Phase.Title => w
        }

    /// 選択肢の範囲内に収めながら手帳のカーソルを動かす。
    pub def moveCursor(delta: Int32, w: World): World =
        if (w#phase != Phase.Menu) w
        else {
            // UiMenuは選択位置の循環を共通化する。詳細はengineのdocs/module-index.mdを参照。
            { menuCursor = UiMenu.moveCursor(delta, List.length(menuItems()), w#menuCursor) | w }
        }

    /// 現在選ばれている手帳の項目を実行する。
    def confirmMenu(w: World): World =
        match List.drop(w#menuCursor, menuItems()) |> List.head {
            case Some(MenuItem.Sleep) => sleep(w)
            case _                    => { phase = Phase.Play, messageT = 0.0 | w }
        }

    /// 主人公の正面にある畑区画へ農作業を行う。
    pub def workTarget(w: World): World =
        match plotAt(targetCell(w), w) {
            case None    => say(w#doc#emptyTargetMessage, w)
            case Some(p) => workPlot(p, w)
        }

    /// 1区画を現在の栽培状態に応じて次の作業状態へ進める。
    /// 水やり済みの区画への再作業は何も消費しない（体力の無駄打ちを防ぐ）。
    def workPlot(p: Plot, w: World): World =
        match p#state {
            case PlotState.Wild =>
                spend(tillCost(), w,
                    next -> fire(w#fx#till,
                        replacePlot({ state = PlotState.Tilled, watered = false | p }, next)),
                    w#doc#tillMessage)
            case PlotState.Tilled =>
                if (w#seeds <= 0)
                    sayDenied(w#doc#noSeedsMessage, w)
                else
                    spend(workCost(), w, next -> fire(w#fx#sow,
                        { seeds = next#seeds - 1 | replacePlot({ state = PlotState.Seeded | p }, next) }),
                        w#doc#sowMessage)
            case PlotState.Seeded => water(p, w, w#doc#waterSeedMessage)
            case PlotState.Sprout => water(p, w, w#doc#waterSproutMessage)
            case PlotState.Young  => water(p, w, w#doc#waterYoungMessage)
            case PlotState.Ready  => say(w#doc#readyMessage, w)
        }

    /// 1区画へ水をやる。今日すでに湿っていれば体力を使わず案内だけ返す
    /// （空振りの粒は出さない — ここは失敗ではなく「もう済んでいる」の知らせ）。
    def water(p: Plot, w: World, line: String): World =
        if (p#watered)
            say(w#doc#wateredHint, w)
        else
            spend(workCost(), w,
                next -> fire(w#fx#water, replacePlot({ watered = true | p }, next)), line)

    /// 正面のマスで粒の効果を 1 発焚く。seed は撃つたびに変える通し番号。
    def fire(spec: FxDoc.Spec, w: World): World =
        let c = Grid.cellCenterOf(tileSize(), targetCell(w));
        { bursts = Fx.burst(spec, w#fxSeed, c, w#t) :: w#bursts,
          fxSeed = w#fxSeed + 1 | w }

    /// 空振り（体力切れ・種切れ）の合図を焚きながら案内を出す。
    def sayDenied(line: String, w: World): World =
        fire(w#fx#deny, say(line, w))

    /// 必要な体力を先に確認して消費し、畑状態の変更と手応えの粒を一緒に出す。
    def spend(cost: Int32, w: World, apply: World -> World, line: String): World =
        if (w#stamina < cost)
            sayDenied(w#doc#tiredMessage, w)
        else
            apply(say(line, { stamina = w#stamina - cost | w }))

    /// 畑一覧の並びを保ったまま指定区画だけを置き換える。
    pub def replacePlot(newPlot: Plot, w: World): World =
        { plots = w#plots |> List.map(p -> if (sameCell(p#cell, newPlot#cell)) newPlot else p) | w }

    /// 日付を進めて体力を回復し、水やり済みの作物を一段階育てる。
    /// 収穫待ちがこの朝に初めて目標へ届いたら達成の文で迎え、
    /// 目覚めの時刻を覚えて View の朝のフェードにつなぐ。
    pub def sleep(w: World): World =
        let before = readyCount(w);
        let grown = { phase = Phase.Play, day = w#day + 1, stamina = w#doc#maxStamina,
                      plots = w#plots |> List.map(growPlot), wokeAt = Some(w#t) | w };
        let reached = before < w#doc#goalReady and readyCount(grown) >= w#doc#goalReady;
        say(if (reached) w#doc#goalMessage else w#doc#sleepMessage, grown)

    /// 水やり済みの作物を一段階育て、水やり状態を解除する。
    def growPlot(p: Plot): Plot =
        if (not p#watered) p
        else {
            let next = match p#state {
                case PlotState.Seeded => PlotState.Sprout
                case PlotState.Sprout => PlotState.Young
                case PlotState.Young  => PlotState.Ready
                case _                => p#state
            };
            { state = next, watered = false | p }
        }

    /// 主人公が向いている区画に応じた操作案内を返す。状態を保存しない導出値で、
    /// View が毎フレーム呼ぶ。体力が足りない行動は先に眠りへ誘導する。
    pub def hintFor(w: World): String =
        match plotAt(targetCell(w), w) {
            case None    => w#doc#emptyTargetMessage
            case Some(p) =>
                match p#state {
                    case PlotState.Wild   => hintCosting(tillCost(), w#doc#hintTill, w)
                    case PlotState.Tilled =>
                        if (w#seeds <= 0) w#doc#noSeedsMessage
                        else hintCosting(workCost(), w#doc#hintSow, w)
                    case PlotState.Seeded => waterHint(p, w#doc#hintWaterSeed, w)
                    case PlotState.Sprout => waterHint(p, w#doc#hintWaterSprout, w)
                    case PlotState.Young  => waterHint(p, w#doc#hintWaterYoung, w)
                    case PlotState.Ready  => w#doc#readyMessage
                }
        }

    /// 体力が要る行動の案内。足りなければ眠りへ誘導する文へ差し替える。
    def hintCosting(cost: Int32, hint: String, w: World): String =
        if (w#stamina < cost) w#doc#tiredMessage else hint

    /// 水やりの案内。今日すでに湿っている区画では水やり済みの文にする。
    def waterHint(p: Plot, hint: String, w: World): String =
        if (p#watered) w#doc#wateredHint else hintCosting(workCost(), hint, w)

    /// ゲーム調整値を再読込し、体力を新しい最大値以内に収める。
    pub def withDoc(doc: SampleDoc.Doc, w: World): World =
        { doc = doc, stamina = Int32.min(w#stamina, doc#maxStamina) | w }

    /// テーマを再読込し、元スプライトへ新しい陰影を適用する。
    /// 粒の効果もテーマ色を焼き込んでいるので一緒に差し替える。
    pub def withTheme(theme: ThemeDoc.Doc, sprites: PxSpriteDoc.Doc, fx: FxSpecs, w: World): World =
        { theme = theme, sprites = polished(theme, sprites), fx = fx | w }

    /// 粒の効果だけを差し替える（fx.json の保存即反映）。
    pub def withFx(fx: FxSpecs, w: World): World =
        { fx = fx | w }

    /// 現在のテーマ陰影を使ってスプライトデータを再読込する。
    pub def withSprites(sprites: PxSpriteDoc.Doc, w: World): World =
        { sprites = polished(w#theme, sprites) | w }

    /// 宣言シェーダーを再読込して現在の状態へ反映する。
    pub def withShader(shader: ShaderDoc.Spec, w: World): World =
        { shader = shader | w }

    /// 間取りを再読込し、既存区画の育ち具合を保ったまま盤へ合わせ直す。
    /// 盤から消えた区画は落とし、増えた区画は未開墾で迎える。
    pub def withMap(map: MapDoc.Doc, w: World): World =
        let plots = initialPlots(map)
            |> List.map(p -> plotAt(p#cell, w) |> Option.getWithDefault(p));
        let hero = if (walkable(w#hero, { map = map | w })) w#hero else startCell(map);
        { map = map, plots = plots, hero = hero | w }
}

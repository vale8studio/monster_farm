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

    /// 休息メニューで選べる操作を表す。
    pub enum MenuItem with Eq {
        case Seeds // 種袋の残数を確認する。
        case Sleep // 眠って翌朝へ進む。
        case Close // 農園へ戻る。
    }

    /// 1区画の場所、成長状態、水やり状態をまとめる。
    pub type alias Plot = {
        cell = Grid.Cell,   // 区画が置かれているマス。
        state = PlotState,  // 土または作物の現在段階。
        watered = Bool      // 今夜の成長条件を満たしたか。
    }

    /// フェーズ1の進行に必要なゲーム状態をまとめる。
    pub type alias World = {
        doc = SampleDoc.Doc,          // 調整値と表示文言。
        theme = ThemeDoc.Doc,         // 描画に使う色票。
        sprites = PxSpriteDoc.Doc,    // 読み込み済みのドット絵。
        shader = ShaderDoc.Spec,      // 背景面に使う宣言シェーダー。
        phase = Phase,                // 現在の場面。
        hero = Grid.Cell,             // 主人公が立つマス。
        facing = Dir4.Dir4,           // 主人公が向く方向。
        stepGauge = Float64,          // 次のマス移動までの待ち時間。
        t = Float64,                  // 演出を動かす通算秒。
        day = Int32,                  // 農園で経過した日数。
        stamina = Int32,              // 残り体力。
        seeds = Int32,                // 種袋の残数。
        plots = List[Plot],            // 4×4畑の全区画。
        menuCursor = Int32,            // メニューで選択中の位置。
        message = String,             // HUD下段に出す案内文。
        activeDocsWritten = String     // Studioへ通知済みのDoc情報。
    }

    /// ゲーム画面の論理幅を返す。
    pub def width(): Float64 = 480.0

    /// ゲーム画面の論理高さを返す。
    pub def height(): Float64 = 300.0

    /// マップ1マスのピクセル寸法を返す。
    pub def tileSize(): Float64 = 16.0

    /// 歩行マップの横マス数を返す。
    pub def boardCols(): Int32 = 30

    /// 歩行マップの縦マス数を返す。
    pub def boardRows(): Int32 = 18

    /// 4×4畑の左上マスを返す。
    pub def farmOrigin(): Grid.Cell = { x = 12, y = 7 }

    /// 正方形の畑の一辺をマス数で返す。
    pub def farmSize(): Int32 = 4

    /// スプライトDocを描く時の拡大率を返す。
    pub def spriteScale(): Int32 = 2

    /// 主人公スプライトの描画寸法を返し、素材欠損時は安全な寸法へ戻す。
    pub def heroBox(w: World): Vec2.Vec2 =
        PxSprite.sizeOf(w#sprites, "hero", "idle", spriteScale())
            |> Option.getWithDefault({ x = 16.0, y = 16.0 })

    /// スプライト変更を監視するファイルパスを返す。
    pub def spritePath(): String = "assets/sandbox_game.sprite.json"

    /// シェーダー変更を監視するファイルパスを返す。
    pub def shaderPath(): String = "assets/sandbox_game.shader.json"

    /// スプライト色へふち光と接地影を付ける対応関係を定義する。
    def shadeRamp(): PxShade.Ramp =
        Map#{ 'a' => ('A', 'd') }

    /// 現在のテーマに基づくドット絵の陰影をスプライトDocへ適用する。
    pub def polished(theme: ThemeDoc.Doc, doc: PxSpriteDoc.Doc): PxSpriteDoc.Doc =
        PxShade.polishDoc(theme#shade, shadeRamp(), doc)

    /// タイトル画面から始まる新しいゲーム状態を作る。
    /// ゲームループはControls.stepが入力、World.stepが更新、View.frameが描画を担当する。
    /// 場面遷移は title -> play -> menu -> play の順で進む。
    pub def initial(doc: SampleDoc.Doc, theme: ThemeDoc.Doc, sprites: PxSpriteDoc.Doc,
                    shader: ShaderDoc.Spec): World =
        { doc = doc, theme = theme, sprites = polished(theme, sprites), shader = shader,
          phase = Phase.Title, hero = { x = 14, y = 11 }, facing = Dir4.Up,
          stepGauge = 0.0, t = 0.0, day = 1, stamina = doc#maxStamina,
          seeds = doc#startSeeds, plots = initialPlots(), menuCursor = 0,
          message = doc#startMessage, activeDocsWritten = "" }

    /// エンジンのDoc編集機能へ表示するファイル一覧を返す。
    pub def activeDocs(_w: World): List[(String, List[String])] =
        ("sample", SampleDoc.path() :: Nil)
            :: ("theme", ThemeDoc.path() :: Nil)
            :: ("sprite", spritePath() :: Nil)
            :: ("shader", shaderPath() :: Nil)
            :: Nil

    /// メニュー項目を表示順で返す。
    pub def menuItems(): List[MenuItem] =
        MenuItem.Seeds :: MenuItem.Sleep :: MenuItem.Close :: Nil

    /// メニュー項目をDocで編集可能な表示文へ変換する。
    pub def menuLabel(item: MenuItem, w: World): String =
        match item {
            case MenuItem.Seeds => w#doc#menuSeeds
            case MenuItem.Sleep => w#doc#menuSleep
            case MenuItem.Close => w#doc#menuClose
        }

    /// 初期状態が未開墾の16区画を作る。
    pub def initialPlots(): List[Plot] =
        List.range(0, farmSize()) |> List.flatMap(y ->
            List.range(0, farmSize()) |> List.map(x ->
                { cell = { x = farmOrigin()#x + x, y = farmOrigin()#y + y },
                  state = PlotState.Wild, watered = false }))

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

    /// アニメーション時間を進め、プレイ中だけ押し続けた移動を反映する。
    pub def step(direction: Option[Dir4.Dir4], dt: Float64, w: World): World =
        let ticked = { t = w#t + dt | w };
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
    pub def stepOnce(direction: Dir4.Dir4, w: World): World =
        let faced = { facing = direction | w };
        let target = Grid.neighborOf(w#hero, direction);
        if (walkable(target))
            { hero = target, message = hintFor({ hero = target | faced }) | faced }
        else
            { message = hintFor(faced) | faced }

    /// Docの歩行速度を次のマス移動までの待ち時間へ変換する。
    def stepInterval(w: World): Float64 =
        1.0 / Float64.max(1.0, w#doc#walkSpeed)

    /// 主人公が指定マスに立てるか判定する。
    pub def walkable(cell: Grid.Cell): Bool =
        cell#x >= 1 and cell#x < boardCols() - 1
            and cell#y >= 3 and cell#y < boardRows() - 2
            and not (cell#x >= 11 and cell#x <= 17 and cell#y == 5)

    /// 現在の場面に応じて決定操作を処理する。
    pub def confirm(w: World): World =
        match w#phase {
            case Phase.Title => { phase = Phase.Play, message = w#doc#startMessage | w }
            case Phase.Menu  => confirmMenu(w)
            case Phase.Play  => workTarget(w)
        }

    /// タイトル画面を除き、農園メニューを開閉する。
    pub def toggleMenu(w: World): World =
        match w#phase {
            case Phase.Play  => { phase = Phase.Menu, menuCursor = 0, message = w#doc#menuMessage | w }
            case Phase.Menu  => { phase = Phase.Play, message = hintFor(w) | w }
            case Phase.Title => w
        }

    /// 選択肢の範囲内に収めながらメニューカーソルを動かす。
    pub def moveCursor(delta: Int32, w: World): World =
        if (w#phase != Phase.Menu) w
        else {
            // UiMenuは選択位置の循環を共通化する。詳細はengineのdocs/module-index.mdを参照。
            { menuCursor = UiMenu.moveCursor(delta, List.length(menuItems()), w#menuCursor) | w }
        }

    /// 現在選ばれているメニュー項目を実行する。
    def confirmMenu(w: World): World =
        match List.drop(w#menuCursor, menuItems()) |> List.head {
            case Some(MenuItem.Sleep) => sleep(w)
            case Some(MenuItem.Close) => { phase = Phase.Play, message = hintFor(w) | w }
            case _ => { phase = Phase.Play, message = "${w#doc#seedCountPrefix}${Int32.toString(w#seeds)}" | w }
        }

    /// 主人公の正面にある畑区画へ農作業を行う。
    pub def workTarget(w: World): World =
        match plotAt(targetCell(w), w) {
            case None    => { message = w#doc#emptyTargetMessage | w }
            case Some(p) => workPlot(p, w)
        }

    /// 1区画を現在の栽培状態に応じて次の作業状態へ進める。
    def workPlot(p: Plot, w: World): World =
        if (w#stamina <= 0)
            { message = w#doc#tiredMessage | w }
        else match p#state {
            case PlotState.Wild =>
                spend(2, w, next -> replacePlot({ state = PlotState.Tilled, watered = false | p }, next),
                    w#doc#tillMessage)
            case PlotState.Tilled =>
                if (w#seeds <= 0)
                    { message = w#doc#noSeedsMessage | w }
                else
                    spend(1, w, next ->
                        { seeds = next#seeds - 1 | replacePlot({ state = PlotState.Seeded | p }, next) },
                        w#doc#sowMessage)
            case PlotState.Seeded =>
                spend(1, w, next -> replacePlot({ watered = true | p }, next), w#doc#waterSeedMessage)
            case PlotState.Sprout =>
                spend(1, w, next -> replacePlot({ watered = true | p }, next), w#doc#waterSproutMessage)
            case PlotState.Young =>
                spend(1, w, next -> replacePlot({ watered = true | p }, next), w#doc#waterYoungMessage)
            case PlotState.Ready =>
                { message = w#doc#readyMessage | w }
        }

    /// 必要な体力を先に確認して消費し、その後で畑状態の変更を適用する。
    def spend(cost: Int32, w: World, apply: World -> World, line: String): World =
        if (w#stamina < cost)
            { message = w#doc#tiredMessage | w }
        else
            apply({ stamina = w#stamina - cost, message = line | w })

    /// 畑一覧の並びを保ったまま指定区画だけを置き換える。
    pub def replacePlot(newPlot: Plot, w: World): World =
        { plots = w#plots |> List.map(p -> if (sameCell(p#cell, newPlot#cell)) newPlot else p) | w }

    /// 日付を進めて体力を回復し、水やり済みの作物を一段階育てる。
    pub def sleep(w: World): World =
        { phase = Phase.Play, day = w#day + 1, stamina = w#doc#maxStamina,
          plots = w#plots |> List.map(growPlot), message = w#doc#sleepMessage | w }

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

    /// 主人公が向いている区画に応じた操作案内を返す。
    pub def hintFor(w: World): String =
        match plotAt(targetCell(w), w) {
            case None    => w#doc#emptyTargetMessage
            case Some(p) =>
                match p#state {
                    case PlotState.Wild   => w#doc#hintTill
                    case PlotState.Tilled => w#doc#hintSow
                    case PlotState.Seeded => w#doc#hintWaterSeed
                    case PlotState.Sprout => w#doc#hintWaterSprout
                    case PlotState.Young  => w#doc#hintWaterYoung
                    case PlotState.Ready  => w#doc#readyMessage
                }
        }

    /// ゲーム調整値を再読込し、体力を新しい最大値以内に収める。
    pub def withDoc(doc: SampleDoc.Doc, w: World): World =
        { doc = doc, stamina = Int32.min(w#stamina, doc#maxStamina) | w }

    /// テーマを再読込し、元スプライトへ新しい陰影を適用する。
    pub def withTheme(theme: ThemeDoc.Doc, sprites: PxSpriteDoc.Doc, w: World): World =
        { theme = theme, sprites = polished(theme, sprites) | w }

    /// 現在のテーマ陰影を使ってスプライトデータを再読込する。
    pub def withSprites(sprites: PxSpriteDoc.Doc, w: World): World =
        { sprites = polished(w#theme, sprites) | w }

    /// 宣言シェーダーを再読込して現在の状態へ反映する。
    pub def withShader(shader: ShaderDoc.Spec, w: World): World =
        { shader = shader | w }
}

mod World {

    /// 現在表示している場面を表す。
    pub enum Phase with Eq {
        case Title   // 表紙を表示している。
        case Play    // 農園を操作している。
        case Menu    // 休息メニューを開いている。
        case Confirm  // 引き抜く前の確認をしている。
        case Battle   // 三すくみの読み合いをしている。
        case Result   // 決着の知らせを読んでいる。
        case ShopMenu // 店の分類の一覧を見ている。
        case Shop     // 選んだ分類の棚を見ている。
        case Ledger   // 夜の帳場で返済を決めている。
        case Escape   // 夜中の脱走を見届けている。
        case Settings // キーの割り当てを見ている。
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
        case PickSeed // まく種を次の種類へ替える。
        case OpenShop // 店を開く。
        case Sleep    // 夜の帳場へ進む。
        case Close    // 農園へ戻る。
    }

    /// 1区画の場所、成長状態、水やり状態をまとめる。
    pub type alias Plot = {
        cell = Grid.Cell,   // 区画が置かれているマス。
        state = PlotState,  // 土または作物の現在段階。
        watered = Bool,     // 今夜の成長条件を満たしたか。
        species = String,   // まいた種の種類。引き抜く相手はこれで決まる。
        daysLeft = Int32    // 収穫待ちになってから、脱走までに残った夜の数。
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
        doc = SampleDoc.Doc,          // 畑の調整値と表示文言。
        battleDoc = BattleDoc.Doc,    // 戦闘の調整値と表示文言。
        mandrakeDoc = MandrakeDoc.Doc, // 育てられるマンドレイクの図鑑。
        shopDoc = ShopDoc.Doc,        // 店の品ぞろえと文言。
        economyDoc = EconomyDoc.Doc,  // 借金と返済の調整値と文言。
        controlsDoc = ControlsDoc.Doc, // キーの割り当ての既定と設定画面の文言。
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
        seeds = Map[String, Int32],   // 種類ごとの種袋の残数。
        seedChoice = String,          // いまタネ袋から出す種の種類。
        gear = Set[String],           // 買った品。効き目は ShopDoc.effectsOf がまとめる。
        shopTab = String,             // いま見ている棚の分類。
        wins = Map[String, Int32],    // 種ごとの勝ち数。届くと戦わずに抜けるようになる。
        gold = Int32,                 // 出荷して得た所持金。
        debt = Int32,                 // 残っている借金。毎朝ふくらむ。
        todayValue = Int32,           // 今日抜いたぶんの素の値。倍率は夜の帳場で掛かる。
        todaySales = Int32,           // 帳場で倍率まで掛けた今日の売上。朝に 0 へ戻す。
        todayRows = Map[String, Int32], // 今日抜いた種ごとの本数。
        escaped = List[String],       // 昨夜に逃げられた株の名前。
        harvested = Int32,            // これまでに引き抜けた本数。
        plots = List[Plot],            // 畑の全区画。
        cursor = Int32,               // 手帳・確認・戦闘で選択中の位置。
        keys = ControlsDoc.Bindings,  // いま効いているキーの割り当て。
        returnTo = Option[Phase],     // 設定を閉じたら戻る場面。
        awaitingKey = Bool,           // 設定画面で新しいキーを待っているか。
        battle = Option[Battle.State], // 戦闘中だけ持つ相手の状態。
        outcome = Option[Battle.Outcome], // 直前の決着。結果画面が読む。
        lastReward = Int32,           // 直前の決着で手に入った額。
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
        Map#{ 'a' => ('A', 'd'), 'l' => ('L', 'k'), 't' => ('T', 'g'), 'o' => ('b', 'O'), 'y' => ('Y', 'x') }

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
    /// 場面遷移は title -> play <-> menu で、収穫待ちの区画を引き抜くと
    /// play -> confirm -> battle -> result -> play の輪へ入る。
    pub def initial(docs: Docs, theme: ThemeDoc.Doc, sprites: PxSpriteDoc.Doc,
                    shader: ShaderDoc.Spec, map: MapDoc.Doc, fx: FxSpecs): World =
        let doc = docs#sample;
        let start = MandrakeDoc.first(docs#mandrake);
        { doc = doc, battleDoc = docs#battle, mandrakeDoc = docs#mandrake, shopDoc = docs#shop,
          economyDoc = docs#economy, controlsDoc = docs#controls,
          theme = theme, sprites = polished(theme, sprites),
          shader = shader, map = map, fx = fx, bursts = Nil, fxSeed = 0, wokeAt = None,
          phase = Phase.Title, hero = startCell(map), facing = Dir4.Up,
          stepGauge = 0.0, t = 0.0, day = 1, stamina = doc#maxStamina,
          seeds = Map#{ start#id => doc#startSeeds }, seedChoice = start#id,
          gear = Set.empty(), shopTab = ShopDoc.seedCategory(), wins = Map.empty(),
          gold = 0, debt = docs#economy#debtStart,
          todayValue = 0, todaySales = 0, todayRows = Map.empty(), escaped = Nil, harvested = 0,
          plots = initialPlots(map, docs#shop#base#fieldCols, docs#shop#base#fieldRows),
          cursor = 0, keys = docs#controls#bindings, returnTo = None, awaitingKey = false,
          battle = None, outcome = None, lastReward = 0,
          message = doc#startMessage, messageT = 0.0, activeDocsWritten = "" }

    /// 間取りが指す主人公の開始マスを返す。指定が無い盤では畑の南に立つ。
    pub def startCell(map: MapDoc.Doc): Grid.Cell =
        MapDoc.cellsOf(map, "start")
            |> List.head
            |> Option.getWithDefault({ x = 14, y = 11 })

    /// エンジンのDoc編集機能へ表示するファイル一覧を返す。
    pub def activeDocs(_w: World): List[(String, List[String])] =
        ("sample", SampleDoc.path() :: Nil)
            :: ("battle", BattleDoc.path() :: Nil)
            :: ("mandrake", MandrakeDoc.path() :: Nil)
            :: ("shop", ShopDoc.path() :: Nil)
            :: ("economy", EconomyDoc.path() :: Nil)
            :: ("controls", ControlsDoc.path() :: Nil)
            :: ("theme", ThemeDoc.path() :: Nil)
            :: ("sprite", spritePath() :: Nil)
            :: ("shader", shaderPath() :: Nil)
            :: ("map", MapDoc.path() :: Nil)
            :: ("fx", Controls.fxTillPath() :: Controls.fxSowPath()
                :: Controls.fxWaterPath() :: Controls.fxDenyPath() :: Nil)
            :: Nil

    /// 手帳の項目を表示順で返す。
    pub def menuItems(): List[MenuItem] =
        MenuItem.PickSeed :: MenuItem.OpenShop
            :: MenuItem.Sleep :: MenuItem.Close :: Nil

    /// 手帳の項目をDocで編集可能な表示文へ変換する。
    /// まく種の欄だけは、いま選んでいる種と残り数を添える。
    pub def menuLabel(item: MenuItem, w: World): String =
        match item {
            case MenuItem.PickSeed =>
                "${w#doc#menuPickSeed}（${chosen(w)#name} ×${Int32.toString(seedsOf(w#seedChoice, w))}）"
            case MenuItem.OpenShop => w#doc#menuOpenShop
            case MenuItem.Sleep   => w#doc#menuSleep
            case MenuItem.Close   => w#doc#menuClose
        }

    /// Doc 一式をまとめて渡すための束。増えるたびに initial の引数が伸びないようにする。
    pub type alias Docs = {
        sample = SampleDoc.Doc,     // 畑の調整値と表示文言。
        battle = BattleDoc.Doc,     // 戦闘の調整値と表示文言。
        mandrake = MandrakeDoc.Doc, // 育てられるマンドレイクの図鑑。
        shop = ShopDoc.Doc,         // 店の品ぞろえと文言。
        economy = EconomyDoc.Doc,   // 借金と返済の調整値と文言。
        controls = ControlsDoc.Doc  // キーの割り当ての既定と設定画面の文言。
    }

    /// いま選んでいる種の1行を返す。
    pub def chosen(w: World): MandrakeDoc.Species =
        MandrakeDoc.find(w#seedChoice, w#mandrakeDoc)

    /// 指定した種のタネ袋の残数を返す。買ったことがなければ 0。
    pub def seedsOf(id: String, w: World): Int32 =
        Map.get(id, w#seeds) |> Option.getWithDefault(0)

    /// いま返した割合を返す。店の棚はこの値で開く。
    pub def repaidRate(w: World): Float64 =
        EconomyDoc.repaidRate(w#debt, w#economyDoc)

    /// この品が棚に並ぶかを判定する。返済が進むほど良い品が並ぶ
    /// — 返済は義務であると同時に、次の種と道具を開ける鍵でもある。
    pub def unlocked(unlockAt: Float64, w: World): Bool =
        unlockAt <= repaidRate(w) + 0.000001

    /// 買った道具の効き目のまとめを返す。
    pub def bonus(w: World): ShopDoc.Effects =
        ShopDoc.effectsOf(w#gear, w#shopDoc)

    /// いま使えるいちばん良い販路を返す。1つも買っていなければ村の市場のまま。
    pub def market(w: World): Option[ShopDoc.Gear] =
        ShopDoc.marketOf(w#gear, w#shopDoc)

    /// 指定した種にこれまで何回勝ったかを返す。
    pub def winsOf(speciesId: String, w: World): Int32 =
        Map.get(speciesId, w#wins) |> Option.getWithDefault(0)

    /// その種の抜き方をもう覚えたかを判定する。覚えた相手とは戦わない
    /// — 戦闘画面に入るのは、いつでも今の自分にとっての格上だけになる。
    pub def mastered(speciesId: String, w: World): Bool =
        winsOf(speciesId, w) >= w#battleDoc#rules#masterWins

    /// 戦闘なしになるまであと何勝かを返す。0 なら、もう戦わなくてよい。
    pub def winsToMastery(speciesId: String, w: World): Int32 =
        Int32.max(0, w#battleDoc#rules#masterWins - winsOf(speciesId, w))

    /// 今日すでに水やりを済ませた区画の数を数える。
    pub def wateredCount(w: World): Int32 =
        w#plots |> List.filter(p -> p#watered) |> List.length

    /// 間取りの P マスのうち、いま耕せる範囲だけを未開墾の区画として並べる。
    /// 畑は左下を固定して右と上へ広がる — 主人公の入口（S の前のマス）が
    /// 広げても動かないので、毎朝の歩き出しが変わらない。
    pub def initialPlots(map: MapDoc.Doc, cols: Int32, rows: Int32): List[Plot] =
        MapDoc.cellsOf(map, "plot")
            |> List.filter(cell -> withinField(map, cols, rows, cell))
            |> List.map(cell -> { cell = cell, state = PlotState.Wild, watered = false,
                                  species = "", daysLeft = 0 })

    /// そのマスが、いま耕せる範囲の中かを判定する。
    def withinField(map: MapDoc.Doc, cols: Int32, rows: Int32, cell: Grid.Cell): Bool =
        match MapDoc.boundsOf(map, "plot") {
            case None    => false
            case Some(b) =>
                cell#x >= b#minX and cell#x < b#minX + cols
                    and cell#y <= b#maxY and cell#y > b#maxY - rows
        }

    /// いま耕せる畑の広さ（列数・行数）を返す。
    pub def fieldSize(w: World): { cols = Int32, rows = Int32 } =
        { cols = bonus(w)#fieldCols, rows = bonus(w)#fieldRows }

    /// いま耕せる畑の外接矩形（マス単位）。縁板と杭はこの矩形に付いてくるので、
    /// 買って広げると囲いも一緒に広がる。
    pub def fieldBounds(w: World):
            Option[{ minX = Int32, minY = Int32, maxX = Int32, maxY = Int32 }] =
        MapDoc.boundsOf(w#map, "plot") |> Option.map(b -> {
            let size = fieldSize(w);
            { minX = b#minX, minY = b#maxY - size#rows + 1,
              maxX = b#minX + size#cols - 1, maxY = b#maxY }
        })

    /// 買った畑の段に合わせて区画を並べ直す。育ち具合は残す。
    pub def refitField(w: World): World =
        let size = fieldSize(w);
        { plots = initialPlots(w#map, size#cols, size#rows)
            |> List.map(p -> plotAt(p#cell, w) |> Option.getWithDefault(p)) | w }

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

    /// Docで設定した歩行速度に従って、向き変えとマス移動を繰り返す。
    /// 向き変えも移動と同じ 1 拍を使うので、押しっぱなしでも
    /// 「まず向く → 次に進む」の順になる。
    def walk(direction: Option[Dir4.Dir4], gauge: Float64, w: World): World =
        match direction {
            case None => { stepGauge = gauge | w }
            case Some(d) =>
                if (gauge > 0.0) { stepGauge = gauge | w }
                else {
                    let stepped = stepOnce(d, { stepGauge = gauge | w });
                    if (not sameCell(stepped#hero, w#hero) or stepped#facing != w#facing)
                        { stepGauge = stepInterval(w) | stepped }
                    else stepped
                }
        }

    /// 向いていない方向を入力されたら、その場で向きだけ変える。
    /// 向いている方向なら正面のマスへ 1 つ進む（進めなければ何もしない）。
    /// 案内文はここでは書かない — 操作ヒントは View が毎フレーム hintFor から導く。
    pub def stepOnce(direction: Dir4.Dir4, w: World): World =
        if (w#facing != direction) { facing = direction | w }
        else {
            let target = Grid.neighborOf(w#hero, direction);
            if (walkable(target, w)) { hero = target | w } else w
        }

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

    /// 耕しに要る体力を返す。良い鍬を買うほど軽くなるが、0 にはしない。
    pub def tillCost(w: World): Int32 =
        Int32.max(1, baseTillCost() - bonus(w)#till)

    /// 道具を何も持たない時の耕しの体力を返す。
    pub def baseTillCost(): Int32 = 2

    /// 種まきに要る体力を返す。水やりはジョウロで変わるので bonus から引く。
    pub def workCost(): Int32 = 1

    /// 現在の場面に応じて決定操作を処理する。
    pub def confirm(w: World): World =
        match w#phase {
            case Phase.Title   => say(w#doc#startMessage, { phase = Phase.Play | w })
            case Phase.Menu    => confirmMenu(w)
            case Phase.Play    => workTarget(w)
            case Phase.Confirm => confirmPull(w)
            case Phase.Battle  => commandBattle(w)
            case Phase.Result  => leaveResult(w)
            case Phase.ShopMenu => openShelf(w)
            case Phase.Shop     => buy(w)
            case Phase.Ledger   => settle(w)
            case Phase.Settings => beginRebind(w)
            case Phase.Escape   => say(w#doc#sleepMessage,
                                       { phase = Phase.Play, escaped = Nil | w })
        }

    // ── 設定（キーの割り当て） ──

    /// 設定画面を開く。戻り先を覚えるので、戦闘の途中で開いても状態は消えない。
    pub def openSettings(w: World): World =
        match w#phase {
            case Phase.Settings => w
            case here           =>
                { phase = Phase.Settings, returnTo = Some(here), cursor = 0,
                  awaitingKey = false, messageT = 0.0 | w }
        }

    /// 設定画面を閉じて元の場面へ戻る。
    pub def closeSettings(w: World): World =
        match w#returnTo {
            case None       => { phase = Phase.Play, awaitingKey = false | w }
            case Some(back) =>
                { phase = back, returnTo = None, awaitingKey = false, cursor = 0 | w }
        }

    /// 設定画面で選んでいる役割を返す。一覧の最後は「とじる」なので None。
    pub def selectedRole(w: World): Option[String] =
        List.drop(w#cursor, ControlsDoc.roles()) |> List.head

    /// 役割を選ぶと、新しいキーの待ち受けに入る。最後の行なら設定を閉じる。
    def beginRebind(w: World): World =
        match selectedRole(w) {
            case None    => closeSettings(w)
            case Some(_) => say(w#controlsDoc#text#waiting, { awaitingKey = true | w })
        }

    /// 待ち受け中に押されたキーを、選んでいる役割へ割り当てる。
    /// 他の役割とぶつかる割り当てと、替えられないキーは断る。
    pub def assignKey(key: GameEngine.Key, w: World): World =
        match selectedRole(w) {
            case None       => { awaitingKey = false | w }
            case Some(role) => {
                let name = ControlsDoc.nameOf(key);
                if (Option.isEmpty(ControlsDoc.keyOf(name)))
                    say(w#controlsDoc#text#reserved, { awaitingKey = false | w })
                else if (ControlsDoc.takenBy(name, role, w#keys))
                    say(w#controlsDoc#text#taken, { awaitingKey = false | w })
                else
                    say(w#controlsDoc#text#changed,
                        { keys = ControlsDoc.withRole(role, name, w#keys),
                          awaitingKey = false | w })
            }
        }

    /// 指定した役割にいま割り当たっているキーを返す。
    pub def keyFor(role: String, w: World): GameEngine.Key =
        ControlsDoc.keyFor(role, w#keys)

    /// 引き返す。確認は畑へ、夜の帳場は「返さずに寝る」へ寄せる
    /// — 帳場は一日の締めなので、開いたまま畑へは戻れない。
    pub def cancel(w: World): World =
        match w#phase {
            case Phase.Confirm => leaveBattle(w)
            case Phase.Ledger  =>
                { cursor = List.length(ledgerChoices(w)) - 1 | w } |> confirm
            case _             => w
        }

    /// 農園と手帳を行き来する。戦闘の最中は手帳を開けない。
    pub def toggleMenu(w: World): World =
        match w#phase {
            case Phase.Play     => say(w#doc#menuMessage, { phase = Phase.Menu, cursor = 0 | w })
            case Phase.Menu     => { phase = Phase.Play, messageT = 0.0 | w }
            case Phase.ShopMenu => backToMenu(w)
            case Phase.Shop     => { phase = Phase.ShopMenu, cursor = 0, messageT = 0.0 | w }
            case _              => w
        }

    /// 選択肢の範囲内に収めながら、いま開いている画面のカーソルを動かす。
    pub def moveCursor(delta: Int32, w: World): World =
        match cursorLength(w) {
            // UiMenuは選択位置の循環を共通化する。詳細はengineのdocs/module-index.mdを参照。
            case Some(count) => { cursor = UiMenu.moveCursor(delta, count, w#cursor) | w }
            case None        => w
        }

    /// いま開いている画面の選択肢の数を返す。カーソルの無い画面では None。
    def cursorLength(w: World): Option[Int32] =
        match w#phase {
            case Phase.Menu    => Some(List.length(menuItems()))
            case Phase.Confirm => Some(List.length(confirmChoices(w)))
            case Phase.Battle  => Some(List.length(Battle.commands()))
            case Phase.ShopMenu => Some(List.length(w#shopDoc#categories))
            case Phase.Shop     =>
                Some(if (onSeedShelf(w)) List.length(w#mandrakeDoc#rows)
                     else List.length(shelf(w)))
            case Phase.Ledger   => Some(List.length(ledgerChoices(w)))
            case Phase.Settings => Some(List.length(ControlsDoc.roles()) + 1)
            case _             => None
        }

    /// 引き抜く前の確認に並べる選択肢を表示順で返す。抜く方が常に一番上。
    /// 覚えた相手のときは「戦闘へ」ではなく「そのまま収穫」に変わる。
    pub def confirmChoices(w: World): List[String] =
        let speciesId = w#battle |> Option.map(state -> state#speciesId)
            |> Option.getWithDefault(w#seedChoice);
        let yes = if (mastered(speciesId, w)) w#battleDoc#prompt#masteredYes
                  else w#battleDoc#prompt#yes;
        yes :: w#battleDoc#prompt#no :: Nil

    /// 現在選ばれている手帳の項目を実行する。
    def confirmMenu(w: World): World =
        match List.drop(w#cursor, menuItems()) |> List.head {
            case Some(MenuItem.PickSeed) => pickSeed(w)
            case Some(MenuItem.OpenShop) =>
                { phase = Phase.ShopMenu, cursor = 0, messageT = 0.0 | w }
            case Some(MenuItem.Sleep)    => openLedger(w)
            case _                       => { phase = Phase.Play, messageT = 0.0 | w }
        }

    /// まく種を図鑑の並びの次へ送る。持っていない種にも合わせられる
    /// — 何を買えばまけるようになるかが、この欄を回すだけで分かる。
    def pickSeed(w: World): World =
        let ids = w#mandrakeDoc#rows |> List.map(row -> row#id);
        let here = ids |> List.indexOf(w#seedChoice) |> Option.getWithDefault(0);
        let next = List.drop(Int32.modulo(here + 1, Int32.max(1, List.length(ids))), ids)
            |> List.head |> Option.getWithDefault(w#seedChoice);
        { seedChoice = next | w }

    /// 店から手帳へ戻る。
    def backToMenu(w: World): World =
        say(w#doc#menuMessage, { phase = Phase.Menu, cursor = 0 | w })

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
                spend(tillCost(w), w,
                    next -> fire(w#fx#till,
                        replacePlot({ state = PlotState.Tilled, watered = false | p }, next)),
                    w#doc#tillMessage)
            case PlotState.Tilled =>
                if (seedsOf(w#seedChoice, w) <= 0)
                    sayDenied(w#doc#noSeedsMessage, w)
                else
                    spend(workCost(), w, next -> fire(w#fx#sow,
                        { seeds = Map.insert(w#seedChoice, seedsOf(w#seedChoice, next) - 1, next#seeds)
                          | replacePlot({ state = PlotState.Seeded, species = w#seedChoice | p }, next) }),
                        w#doc#sowMessage)
            case PlotState.Seeded => water(p, w, w#doc#waterSeedMessage)
            case PlotState.Sprout => water(p, w, w#doc#waterSproutMessage)
            case PlotState.Young  => water(p, w, w#doc#waterYoungMessage)
            case PlotState.Ready  => pull(p, w)
        }

    /// 1区画へ水をやる。今日すでに湿っていれば体力を使わず案内だけ返す
    /// （空振りの粒は出さない — ここは失敗ではなく「もう済んでいる」の知らせ）。
    def water(p: Plot, w: World, line: String): World =
        if (p#watered)
            say(w#doc#wateredHint, w)
        else
            spend(bonus(w)#waterCost, w,
                next -> fire(w#fx#water, wetForward(next)), line)

    /// 正面からジョウロの届く範囲を、まとめて濡らす。範囲に畑でないマスや盤の外が
    /// 混じっても黙って飛ばす（届いた畝だけが濡れる）。体力は 1 回ぶんしか使わない。
    def wetForward(w: World): World =
        List.range(0, Int32.max(1, bonus(w)#waterRange))
            |> List.foldLeft((next, step) -> {
                let cell = aheadOf(w#hero, w#facing, step + 1);
                match plotAt(cell, next) {
                    case None    => next
                    case Some(p) => replacePlot({ watered = true | p }, next)
                }
            }, w)

    /// 指定した方向へ n マス進んだマスを返す。
    def aheadOf(cell: Grid.Cell, facing: Dir4.Dir4, n: Int32): Grid.Cell =
        let (dx, dy) = Dir4.delta(facing);
        { x = cell#x + dx * n, y = cell#y + dy * n }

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

    // ── 引き抜く（画面 3 → 4 → 6/7） ──

    /// 収穫待ちの区画を調べると、引き抜く前の確認へ移る。ここで初めて
    /// 「収穫ボタン」と「戦いを申し込むボタン」が同じ 1 つのボタンになる。
    def pull(p: Plot, w: World): World =
        say(w#battleDoc#fieldText#ready,
            { phase = Phase.Confirm, cursor = 0,
              battle = Some(Battle.start(setupFor(p#species, w), p#cell,
                  w#battleDoc#screen#opening)) | w })

    /// この1戦の前提を組み立てる。三すくみの効き方（Doc）・相手の素性（図鑑）・
    /// 買った道具の効き目が、ここで1つに合流する。
    pub def setupFor(speciesId: String, w: World): Battle.Setup =
        { rules = w#battleDoc#rules, lines = w#battleDoc#lines,
          species = MandrakeDoc.find(speciesId, w#mandrakeDoc),
          attackBonus = bonus(w)#attack, damageCut = bonus(w)#cut }

    /// いま戦っている相手の前提を返す。戦闘中でなければ選んでいる種で組み立てる。
    pub def currentSetup(w: World): Battle.Setup =
        setupFor(w#battle |> Option.map(state -> state#speciesId)
            |> Option.getWithDefault(w#seedChoice), w)

    /// 確認の選択を実行する。一番上が戦闘、それ以外は畑へ引き返す。
    /// 引き抜きにも体力が要るので、足りなければ土を掘る前に止める。
    def confirmPull(w: World): World =
        let speciesId = w#battle |> Option.map(state -> state#speciesId)
            |> Option.getWithDefault(w#seedChoice);
        let cost = if (mastered(speciesId, w)) w#battleDoc#rules#masteredCost
                   else w#battleDoc#rules#harvestCost;
        if (w#cursor != 0) leaveBattle(w)
        else if (w#stamina < cost) sayDenied(w#doc#tiredMessage, w)
        else {
            let paid = { stamina = w#stamina - cost | w };
            match (mastered(speciesId, w), w#battle) {
                // 覚えた相手は戦闘画面に入らず、畑の上で抜いて終わる。
                case (true, Some(state)) => finish(Battle.Outcome.Reaped, state, paid)
                case _                   => { phase = Phase.Battle, cursor = 0 | paid }
            }
        }

    /// 戦闘画面で選んだ行動を実行する。
    def commandBattle(w: World): World =
        match w#battle {
            case None => leaveBattle(w)
            case Some(state) =>
                match Battle.selected(w#cursor) {
                    case Battle.Command.Flee        => finish(Battle.Outcome.Fled, state, w)
                    case Battle.Command.Choose(hand) => trade(hand, state, w)
                }
        }

    /// 1 ターン打ち合う。相手を削り切れば勝ち、こちらの体力が尽きれば負けで、
    /// どちらでもなければ次のターンへ戻る。
    def trade(hand: Battle.Hand, state: Battle.State, w: World): World =
        let turn = Battle.exchange(hand, setupFor(state#speciesId, w), state);
        let stamina = Int32.max(0, w#stamina - turn#heroDamage);
        let fought = { battle = Some(turn#state), stamina = stamina | w };
        if (turn#state#enemyHp <= 0) finish(Battle.Outcome.Won, turn#state, fought)
        else if (stamina <= 0) finish(Battle.Outcome.Lost, turn#state, fought)
        else fought

    /// 決着をつける。勝ちは満額、負けと逃げはちぎれた根の 2 割が手に入る。
    /// どの終わり方でも株は土から出るので、区画は耕した土へ戻る。
    /// 決着をつける。抜いたぶんはその場では金にならず、素の値のまま今日の帳面へ積む
    /// — 出荷は夜の帳場で、販路の倍率が掛かって初めてお金になる。
    def finish(outcome: Battle.Outcome, state: Battle.State, w: World): World =
        let reward = Battle.reward(outcome, setupFor(state#speciesId, w));
        let name = MandrakeDoc.find(state#speciesId, w#mandrakeDoc)#name;
        let won = outcome == Battle.Outcome.Won;
        say(Battle.outcomeMessage(outcome, w#battleDoc),
            { phase = Phase.Result, outcome = Some(outcome), battle = None,
              lastReward = reward,
              todayValue = w#todayValue + reward,
              todayRows = Map.insertWith((a, b) -> a + b, name, 1, w#todayRows),
              wins = if (won)
                         Map.insertWith((a, b) -> a + b, state#speciesId, 1, w#wins)
                     else w#wins,
              harvested = w#harvested + (if (Battle.harvests(outcome)) 1 else 0)
              | clearPlot(state#cell, w) })

    /// 引き抜いたあとの区画を、種の無い耕した土へ戻す。
    def clearPlot(cell: Grid.Cell, w: World): World =
        match plotAt(cell, w) {
            case None    => w
            case Some(p) => replacePlot({ state = PlotState.Tilled, watered = false,
                                          species = "", daysLeft = 0 | p }, w)
        }

    /// 決着を読み終えて畑へ戻る。負けた時だけ、そのまま翌朝になる
    /// — 失うのは一日という時間だけで、持ち物は減らない。
    ///
    /// 倒れた夜は帳場に立てないので返済はできないが、その日抜いたぶんは運ばれて金になる。
    /// 出荷を飛ばすと「負けても必ず数字になって返ってくる」が崩れ、
    /// その日の収穫がまるごと消える。
    def leaveResult(w: World): World =
        if (w#outcome == Some(Battle.Outcome.Lost))
            sleep({ gold = w#gold + shipped(w), outcome = None | w })
        else say(w#doc#startMessage, { phase = Phase.Play, outcome = None | w })

    /// 引き抜くのをやめて畑へ戻る。
    def leaveBattle(w: World): World =
        { phase = Phase.Play, battle = None, messageT = 0.0 | w }

    // ── 店（画面 9・10） ──

    /// いま見ている棚に並ぶ品を返す。タネだけは図鑑から来るので、店の一覧には出ない。
    pub def shelf(w: World): List[ShopDoc.Gear] =
        if (w#shopTab == ShopDoc.seedCategory()) Nil
        else ShopDoc.rowsOf(w#shopTab, w#shopDoc)

    /// いま見ている棚がタネ屋かを判定する。
    pub def onSeedShelf(w: World): Bool =
        w#shopTab == ShopDoc.seedCategory()

    /// 分類の一覧で選んだ棚を開く。
    def openShelf(w: World): World =
        match List.drop(w#cursor, w#shopDoc#categories) |> List.head {
            case None      => backToMenu(w)
            case Some(cat) => { phase = Phase.Shop, shopTab = cat#id, cursor = 0 | w }
        }

    /// 棚で選んでいる品を買う。タネとそれ以外で品の出どころが違う。
    def buy(w: World): World =
        if (onSeedShelf(w)) buySeed(w) else buyGear(w)

    /// タネ屋で選んでいる種を買う。買えたらその種がまく種になるので、
    /// 買ってすぐ畑へ出れば迷わずまける。
    def buySeed(w: World): World =
        match List.drop(w#cursor, w#mandrakeDoc#rows) |> List.head {
            case None      => backToMenu(w)
            case Some(row) =>
                if (not unlocked(row#unlockAt, w))
                    sayDenied(w#economyDoc#text#lockedNote, w)
                else if (w#gold < row#seedPrice) sayDenied(w#shopDoc#text#tooPoor, w)
                else say(w#shopDoc#text#bought,
                    { gold = w#gold - row#seedPrice,
                      seeds = Map.insert(row#id, seedsOf(row#id, w) + 1, w#seeds),
                      seedChoice = row#id | w })
        }

    /// 棚で選んでいる品を買う。買った物はずっと効き続けるので、買い済みは選べない。
    /// 畑を広げる品を買った時だけ、区画を並べ直して増えた畝を出す。
    def buyGear(w: World): World =
        match List.drop(w#cursor, shelf(w)) |> List.head {
            case None       => backToMenu(w)
            case Some(item) =>
                if (not unlocked(item#unlockAt, w))
                    sayDenied(w#economyDoc#text#lockedNote, w)
                else if (Set.memberOf(item#id, w#gear)) say(w#shopDoc#text#owned, w)
                else if (w#gold < item#price) sayDenied(w#shopDoc#text#tooPoor, w)
                else say(w#shopDoc#text#bought,
                    refitField({ gold = w#gold - item#price,
                                 gear = Set.insert(item#id, w#gear) | w }))
        }

    // ── 夜の帳場（画面 8）と、夜中の脱走（画面 11） ──

    /// 夜の帳場に並べる選択肢を表示順で返す。返す方を上に置く。
    pub def ledgerChoices(w: World): List[String] =
        let text = w#economyDoc#text;
        if (w#debt <= 0) text#skip :: Nil
        else "${Int32.toString(w#economyDoc#repayStep)} G ${text#repay}" :: text#repayAll
                :: text#skip :: Nil

    /// 眠るを選ぶと、まず一日の締めへ移る。今日抜いたぶんはここで出荷され、
    /// 販路の倍率が掛かって初めてお金になる。返済はその金から選ぶ。
    def openLedger(w: World): World =
        let sales = shipped(w);
        say(w#economyDoc#text#title,
            { phase = Phase.Ledger, cursor = 0,
              gold = w#gold + sales, todaySales = sales, todayValue = 0 | w })

    /// 今日抜いたぶんに販路の倍率を掛けた売上を返す。
    pub def shipped(w: World): Int32 =
        Float64.floor(Int32.toFloat64(w#todayValue) * bonus(w)#sales)
            |> Float64.tryToInt32
            |> Option.getWithDefault(w#todayValue)

    /// 帳場の選択を実行して夜へ進む。返せる額は持ち金と残高の小さい方まで。
    def settle(w: World): World =
        let step = w#economyDoc#repayStep;
        let want = match List.drop(w#cursor, ledgerChoices(w)) |> List.head {
            case Some(label) =>
                if (label == w#economyDoc#text#skip) 0
                else if (label == w#economyDoc#text#repayAll) w#gold
                else step
            case None => 0
        };
        let paid = Int32.min(Int32.min(want, w#gold), w#debt);
        if (want > 0 and paid <= 0) sayDenied(w#economyDoc#text#tooPoor, w)
        else nightfall({ gold = w#gold - paid, debt = w#debt - paid | w }, paid)

    /// 一日を閉じる。逃げられた株があれば夜の知らせを先に見せる。
    def nightfall(w: World, paid: Int32): World =
        let morning = sleep(w);
        let line =
            if (w#debt - paid <= 0 and w#debt > 0) w#economyDoc#text#cleared
            else if (paid > 0) w#economyDoc#text#paid
            else morning#message;
        if (List.isEmpty(morning#escaped)) say(line, morning)
        else say(w#doc#escapeTitle, { phase = Phase.Escape | morning })

    /// 日付を進めて体力を回復し、水やり済みの作物を一段階育てる。
    /// 猶予を使い切った株はこの夜に逃げ、借金は朝までに利息のぶんふくらむ。
    /// 収穫待ちがこの朝に初めて目標へ届いたら達成の文で迎え、
    /// 目覚めの時刻を覚えて View の朝のフェードにつなぐ。
    pub def sleep(w: World): World =
        let before = readyCount(w);
        let counted = w#plots |> List.map(countdown);
        let runaways = counted |> List.filter(escapes)
            |> List.map(p -> MandrakeDoc.find(p#species, w#mandrakeDoc)#name);
        let grown = counted
            |> List.map(p -> if (escapes(p)) emptied(p) else p)
            |> List.map(p -> growPlot(w#doc, p));
        let woke = { phase = Phase.Play, day = w#day + 1, stamina = w#doc#maxStamina,
                     plots = grown, escaped = runaways, wokeAt = Some(w#t),
                     debt = EconomyDoc.withInterest(w#debt, w#economyDoc),
                     todayValue = 0, todaySales = 0, todayRows = Map.empty() | w };
        let reached = before < w#doc#goalReady and readyCount(woke) >= w#doc#goalReady;
        say(if (reached) w#doc#goalMessage else w#doc#sleepMessage, woke)

    /// 水やり済みの作物を一段階育て、水やり状態を解除する。
    /// 育ち切った株にはこの朝から猶予日数が乗る — 収穫は「いつでもできる作業」ではなく
    /// 「期限つきの決断」になる。
    def growPlot(doc: SampleDoc.Doc, p: Plot): Plot =
        if (not p#watered) p
        else {
            let next = match p#state {
                case PlotState.Seeded => PlotState.Sprout
                case PlotState.Sprout => PlotState.Young
                case PlotState.Young  => PlotState.Ready
                case _                => p#state
            };
            let grace = if (next == PlotState.Ready) doc#graceDays else p#daysLeft;
            { state = next, watered = false, daysLeft = grace | p }
        }

    /// 収穫待ちの株の残り夜数を 1 つ減らす。0 のまま夜を迎えた株は逃げる。
    def countdown(p: Plot): Plot =
        if (p#state != PlotState.Ready) p else { daysLeft = p#daysLeft - 1 | p }

    /// この夜に逃げる株かを判定する。残り夜数を 1 つ減らしたあとで見るので、
    /// 畑に 0 が出ている株は「今夜いなくなる」— 0 が見えている間はまだ抜ける。
    def escapes(p: Plot): Bool =
        p#state == PlotState.Ready and p#daysLeft < 0

    /// 逃げたあとの区画。穴だけが残る。
    def emptied(p: Plot): Plot =
        { state = PlotState.Tilled, watered = false, species = "", daysLeft = 0 | p }

    /// 主人公が向いている区画に応じた操作案内を返す。状態を保存しない導出値で、
    /// View が毎フレーム呼ぶ。体力が足りない行動は先に眠りへ誘導する。
    pub def hintFor(w: World): String =
        match plotAt(targetCell(w), w) {
            case None    => w#doc#emptyTargetMessage
            case Some(p) =>
                match p#state {
                    case PlotState.Wild   => hintCosting(tillCost(w), w#doc#hintTill, w)
                    case PlotState.Tilled =>
                        if (seedsOf(w#seedChoice, w) <= 0) w#doc#noSeedsMessage
                        else hintCosting(workCost(), w#doc#hintSow, w)
                    case PlotState.Seeded => waterHint(p, w#doc#hintWaterSeed, w)
                    case PlotState.Sprout => waterHint(p, w#doc#hintWaterSprout, w)
                    case PlotState.Young  => waterHint(p, w#doc#hintWaterYoung, w)
                    case PlotState.Ready  =>
                        hintCosting(w#battleDoc#rules#harvestCost, w#battleDoc#fieldText#hintPull, w)
                }
        }

    /// 体力が要る行動の案内。足りなければ眠りへ誘導する文へ差し替える。
    def hintCosting(cost: Int32, hint: String, w: World): String =
        if (w#stamina < cost) w#doc#tiredMessage else hint

    /// 水やりの案内。今日すでに湿っている区画では水やり済みの文にする。
    def waterHint(p: Plot, hint: String, w: World): String =
        if (p#watered) w#doc#wateredHint else hintCosting(bonus(w)#waterCost, hint, w)

    /// ゲーム調整値を再読込し、体力を新しい最大値以内に収める。
    pub def withDoc(doc: SampleDoc.Doc, w: World): World =
        { doc = doc, stamina = Int32.min(w#stamina, doc#maxStamina) | w }

    /// 図鑑を再読込する。まく種が消えていたら先頭の種へ寄せる。
    pub def withMandrakeDoc(mandrakeDoc: MandrakeDoc.Doc, w: World): World =
        let kept = MandrakeDoc.find(w#seedChoice, mandrakeDoc);
        { mandrakeDoc = mandrakeDoc, seedChoice = kept#id | w }

    /// 店を再読込する。買った道具はそのまま持ち続ける。
    pub def withShopDoc(shopDoc: ShopDoc.Doc, w: World): World =
        { shopDoc = shopDoc | w }

    /// 借金の調整値を再読込する。いま背負っている残高は据え置く
    /// — 保存のたびに借金が戻ると、返済の手応えが消える。
    pub def withEconomyDoc(economyDoc: EconomyDoc.Doc, w: World): World =
        { economyDoc = economyDoc | w }

    /// キーの割り当ての既定を再読込する。遊んでいる間に替えたぶんは
    /// Doc より新しいので上書きしない。
    pub def withControlsDoc(controlsDoc: ControlsDoc.Doc, w: World): World =
        { controlsDoc = controlsDoc | w }

    /// 戦闘の調整値を再読込する。戦いの最中でも相手の残り体力は据え置き
    /// — 保存のたびに相手が回復すると、調整のための1戦が終わらない。
    pub def withBattleDoc(battleDoc: BattleDoc.Doc, w: World): World =
        { battleDoc = battleDoc | w }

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
        let size = fieldSize(w);
        let plots = initialPlots(map, size#cols, size#rows)
            |> List.map(p -> plotAt(p#cell, w) |> Option.getWithDefault(p));
        let hero = if (walkable(w#hero, { map = map | w })) w#hero else startCell(map);
        { map = map, plots = plots, hero = hero | w }
}

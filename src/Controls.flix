mod Controls {
    use GameEngine.Key

    /// 移動キーをエンジンの上下左右へ対応付ける。
    def moveTable(): InputMap.Table[Dir4.Dir4] =
        (Key.Left, Dir4.Left) :: (Key.A, Dir4.Left)
            :: (Key.Right, Dir4.Right) :: (Key.D, Dir4.Right)
            :: (Key.Up, Dir4.Up) :: (Key.W, Dir4.Up)
            :: (Key.Down, Dir4.Down) :: (Key.S, Dir4.Down)
            :: Nil

    /// 役割に割り当たっているキーの表を作る。割り当ては設定画面で替えられるので、
    /// キーは固定で書かず、いつも World から引く。
    def tableFor(role: String, w: World.World): InputMap.Table[Unit] =
        (World.keyFor(role, w), ()) :: Nil

    /// 設定画面を開くキーの表を返す。ここだけは替えられない。
    def settingsTable(): InputMap.Table[Unit] =
        (ControlsDoc.settingsKey(), ()) :: Nil

    /// 指定した表のキーがこのフレームに押されたか判定する。
    def tapped(table: InputMap.Table[Unit], frame: App.Frame): Bool =
        not Option.isEmpty(InputMap.firstTap(table, frame))

    /// 1フレーム分の入力を場面ごとの規則で状態へ反映する。
    /// 役割は 作業・決定・引き返す・手帳 の 4 つで、どのキーが担うかは設定画面で替えられる。
    /// 移動（矢印・WASD）と、設定を開く Z だけは固定。
    /// 画面に出るキーの案内は View.keyStrip が同じ割り当てから組み立てる。
    pub def step(frame: App.Frame, w: World.World): World.World =
        let ticked = World.step(List.head(InputMap.held(moveTable(), frame)), frame#dt, w);
        if (tapped(settingsTable(), frame) and ticked#phase != World.Phase.Settings)
            World.openSettings(ticked)
        else
        match ticked#phase {
            case World.Phase.Title   => stepTitle(frame, ticked)
            case World.Phase.Play    => stepPlay(frame, ticked)
            case World.Phase.Menu    => stepMenu(frame, ticked)
            case World.Phase.Confirm => stepChoice(frame, ticked)
            case World.Phase.Battle  => stepChoice(frame, ticked)
            case World.Phase.Result  => stepResult(frame, ticked)
            case World.Phase.ShopMenu => stepShop(frame, ticked)
            case World.Phase.Shop     => stepShop(frame, ticked)
            case World.Phase.Ledger   => stepChoice(frame, ticked)
            case World.Phase.Escape   => stepResult(frame, ticked)
            case World.Phase.Settings => stepSettings(frame, ticked)
        }

    /// 設定画面。上下で役割を選び、決定でキー待ちに入る。待っている間は
    /// 押されたキーをそのまま割り当てへ渡す。Z か引き返すで元の場面へ戻る。
    def stepSettings(frame: App.Frame, w: World.World): World.World =
        if (w#awaitingKey)
            match ControlsDoc.assignable()
                    |> List.find(key -> Set.memberOf(key, frame#justPressed)) {
                case Some(key) => World.assignKey(key, w)
                case None      => w
            }
        else {
            let moved = moveCursor(frame, w);
            if (tapped(tableFor("decide", w), frame)) World.confirm(moved)
            else if (tapped(tableFor("cancel", w), frame) or tapped(settingsTable(), frame))
                World.closeSettings(moved)
            else moved
        }

    /// 表紙。決定で農園へ入る。
    def stepTitle(frame: App.Frame, w: World.World): World.World =
        if (tapped(tableFor("decide", w), frame)) World.confirm(w) else w

    /// 農園。作業のキーで正面の区画に働きかけ、手帳のキーで手帳を開く。
    def stepPlay(frame: App.Frame, w: World.World): World.World =
        if (tapped(tableFor("book", w), frame)) World.toggleMenu(w)
        else if (tapped(tableFor("act", w), frame)) World.confirm(w)
        else w

    /// カーソルを上下で動かした状態を返す。選ぶ画面はどれもこの動きを共有する。
    def moveCursor(frame: App.Frame, w: World.World): World.World =
        match InputMap.firstTap(moveTable(), frame) {
            case Some(Dir4.Up)   => World.moveCursor(-1, w)
            case Some(Dir4.Down) => World.moveCursor(1, w)
            case _               => w
        }

    /// 手帳。上下で選び、Enter で決定し、Escape か M で畑へ戻る。
    def stepMenu(frame: App.Frame, w: World.World): World.World =
        let moved = moveCursor(frame, w);
        if (tapped(tableFor("decide", w), frame)) World.confirm(moved)
        else if (tapped(tableFor("cancel", w), frame) or tapped(tableFor("book", w), frame))
            World.toggleMenu(moved)
        else moved

    /// 引き抜きの確認・戦闘・夜の帳場。上下で選び、Enter で決める。
    /// 戦闘の Escape は「にげる」にしない — 手仕舞いは 2 割を捨てる決断なので、
    /// キー 1 つで通ると事故になる。明示的に選ばせる。
    def stepChoice(frame: App.Frame, w: World.World): World.World =
        let moved = moveCursor(frame, w);
        if (tapped(tableFor("decide", w), frame)) World.confirm(moved)
        else if (tapped(tableFor("cancel", w), frame) and w#phase != World.Phase.Battle)
            World.cancel(moved)
        else moved

    /// 店。上下で棚をたどり、Enter で買い、Escape か M で手帳へ戻る。
    def stepShop(frame: App.Frame, w: World.World): World.World =
        let moved = moveCursor(frame, w);
        if (tapped(tableFor("decide", w), frame)) World.confirm(moved)
        else if (tapped(tableFor("cancel", w), frame) or tapped(tableFor("book", w), frame))
            World.toggleMenu(moved)
        else moved

    /// 決着の知らせ。Enter で畑（負けた時は翌朝）へ進む。
    def stepResult(frame: App.Frame, w: World.World): World.World =
        if (tapped(tableFor("decide", w), frame)) World.confirm(w) else w

    // ── fx（農作業の手応えの粒）の読み込み ──

    pub def fxTillPath(): String = "assets/fx/till.fx.json"
    pub def fxSowPath(): String = "assets/fx/sow.fx.json"
    pub def fxWaterPath(): String = "assets/fx/water.fx.json"
    pub def fxDenyPath(): String = "assets/fx/deny.fx.json"

    /// fx.json 4 本を Spec に読む。fx の "@色" はここでテーマから引いて焼き込まれる —
    /// テーマを保存したら fx も読み直す（reloadTheme がやる）。
    pub def loadFx(theme: ThemeDoc.Doc): World.FxSpecs \ Fs.FileRead =
        let pal = fxPalette(theme);
        { till = loadSpec(pal, fxTillPath()),
          sow = loadSpec(pal, fxSowPath()),
          water = loadSpec(pal, fxWaterPath()),
          deny = loadSpec(pal, fxDenyPath()) }

    /// fx.json 1 本を Spec に読む。読めない・壊れているときは空の効果
    /// （fail-open — 粒が出ないだけでゲームは止まらない）。
    def loadSpec(pal: Map[String, Color], p: String): FxDoc.Spec \ Fs.FileRead =
        DocJson.readJson(p)
            |> Result.flatMap(json -> FxDoc.parseWith(pal, json))
            |> Result.getWithDefault(FxDoc.empty())

    /// fx.json の "@名前" が引けるテーマ色の表。増やすときは resolver 側と一緒に。
    def fxPalette(theme: ThemeDoc.Doc): Map[String, Color] =
        Map#{"soil" => theme#soil,
             "soilLight" => ThemeDoc.resolver(theme, "soilLight"),
             "soilDark" => ThemeDoc.resolver(theme, "soilDark"),
             "water" => ThemeDoc.resolver(theme, "water"),
             "waterDeep" => ThemeDoc.resolver(theme, "waterDeep"),
             "paper" => theme#paper,
             "straw" => ThemeDoc.resolver(theme, "straw"),
             "stone" => ThemeDoc.resolver(theme, "stone"),
             "ink" => theme#ink}

    /// ゲーム調整値と表示文言をディスクから読み直す。
    pub def reloadDoc(w: World.World): World.World \ Fs.FileRead =
        World.withDoc(SampleDoc.load(SampleDoc.path()), w)

    /// 戦闘の調整値と表示文言をディスクから読み直す。
    pub def reloadBattleDoc(w: World.World): World.World \ Fs.FileRead =
        World.withBattleDoc(BattleDoc.load(BattleDoc.path()), w)

    /// 図鑑をディスクから読み直す。
    pub def reloadMandrakeDoc(w: World.World): World.World \ Fs.FileRead =
        World.withMandrakeDoc(MandrakeDoc.load(MandrakeDoc.path()), w)

    /// 店をディスクから読み直す。
    pub def reloadShopDoc(w: World.World): World.World \ Fs.FileRead =
        World.withShopDoc(ShopDoc.load(ShopDoc.path()), w)

    /// 借金の調整値をディスクから読み直す。
    pub def reloadEconomyDoc(w: World.World): World.World \ Fs.FileRead =
        World.withEconomyDoc(EconomyDoc.load(EconomyDoc.path()), w)

    /// キーの割り当ての既定をディスクから読み直す。
    pub def reloadControlsDoc(w: World.World): World.World \ Fs.FileRead =
        World.withControlsDoc(ControlsDoc.load(ControlsDoc.path()), w)

    /// 色票を読み直し、新しい色でスプライトの陰影と粒の効果を作り直す。
    pub def reloadTheme(w: World.World): World.World \ Fs.FileRead =
        let theme = ThemeDoc.load(ThemeDoc.path());
        World.withTheme(theme, PxSpriteDoc.load(World.spritePath()), loadFx(theme), w)

    /// 粒の効果をディスクから読み直す。
    pub def reloadFx(w: World.World): World.World \ Fs.FileRead =
        World.withFx(loadFx(w#theme), w)

    /// 現在の色票を保ったままスプライト形状を読み直す。
    pub def reloadSprites(w: World.World): World.World \ Fs.FileRead =
        World.withSprites(PxSpriteDoc.load(World.spritePath()), w)

    /// 宣言シェーダーを読み込み、失敗時はエンジンの既定面へ戻す。
    pub def loadShader(): ShaderDoc.Spec \ Fs.FileRead =
        ShaderJson.load(World.shaderPath())
            |> Result.getWithDefault(ShaderDoc.demoSurface())

    /// 宣言シェーダーをディスクから読み直す。
    pub def reloadShader(w: World.World): World.World \ Fs.FileRead =
        World.withShader(loadShader(), w)

    /// 農園の間取りを読み直し、区画の育ち具合を保ったまま反映する。
    pub def reloadMap(w: World.World): World.World \ Fs.FileRead =
        World.withMap(MapDoc.load(MapDoc.path()), w)

    /// 一括更新操作を受けた時に編集可能な全Docを読み直す。
    pub def reloadAll(w: World.World): World.World \ Fs.FileRead =
        w |> reloadDoc |> reloadBattleDoc |> reloadMandrakeDoc |> reloadShopDoc |> reloadEconomyDoc |> reloadControlsDoc |> reloadTheme |> reloadSprites |> reloadShader
            |> reloadMap |> reloadFx
}

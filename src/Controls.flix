mod Controls {
    use GameEngine.Key

    /// 移動キーをエンジンの上下左右へ対応付ける。
    def moveTable(): InputMap.Table[Dir4.Dir4] =
        (Key.Left, Dir4.Left) :: (Key.A, Dir4.Left)
            :: (Key.Right, Dir4.Right) :: (Key.D, Dir4.Right)
            :: (Key.Up, Dir4.Up) :: (Key.W, Dir4.Up)
            :: (Key.Down, Dir4.Down) :: (Key.S, Dir4.Down)
            :: Nil

    /// 農作業と決定に使うキーを定義する。
    def confirmTable(): InputMap.Table[Unit] =
        (Key.Z, ()) :: Nil

    /// 手帳の開閉に使うキーを定義する。
    def bookTable(): InputMap.Table[Unit] =
        (Key.Space, ()) :: Nil

    /// 決定にも使える Enter を定義する。
    def enterTable(): InputMap.Table[Unit] =
        (Key.Enter, ()) :: Nil

    /// 指定した表のキーがこのフレームに押されたか判定する。
    def tapped(table: InputMap.Table[Unit], frame: App.Frame): Bool =
        not Option.isEmpty(InputMap.firstTap(table, frame))

    /// 1フレーム分の入力を場面ごとの規則で状態へ反映する。
    /// Title: どのキーでも開始 / Play: Z=作業・Space/Enter=手帳 /
    /// Menu: 上下=選択・Z/Enter=決定・Space=閉じる。
    pub def step(frame: App.Frame, w: World.World): World.World =
        let ticked = World.step(List.head(InputMap.held(moveTable(), frame)), frame#dt, w);
        match ticked#phase {
            case World.Phase.Title => stepTitle(frame, ticked)
            case World.Phase.Play  => stepPlay(frame, ticked)
            case World.Phase.Menu  => stepMenu(frame, ticked)
        }

    /// 表紙。どの決定系キーでも農園へ入れる。
    def stepTitle(frame: App.Frame, w: World.World): World.World =
        if (tapped(confirmTable(), frame) or tapped(bookTable(), frame)
                or tapped(enterTable(), frame))
            World.confirm(w)
        else w

    /// 農園。Z で正面の区画に作業し、Space か Enter で手帳を開く。
    def stepPlay(frame: App.Frame, w: World.World): World.World =
        if (tapped(bookTable(), frame) or tapped(enterTable(), frame))
            World.toggleMenu(w)
        else if (tapped(confirmTable(), frame))
            World.confirm(w)
        else w

    /// 手帳。上下で選び、Z か Enter で決定し、Space で畑へ戻る。
    def stepMenu(frame: App.Frame, w: World.World): World.World =
        let moved = match InputMap.firstTap(moveTable(), frame) {
            case Some(Dir4.Up)   => World.moveCursor(-1, w)
            case Some(Dir4.Down) => World.moveCursor(1, w)
            case _               => w
        };
        if (tapped(confirmTable(), frame) or tapped(enterTable(), frame))
            World.confirm(moved)
        else if (tapped(bookTable(), frame))
            World.toggleMenu(moved)
        else moved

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
        w |> reloadDoc |> reloadTheme |> reloadSprites |> reloadShader |> reloadMap |> reloadFx
}

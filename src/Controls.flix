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

    /// 農園メニューを開閉するキーを定義する。
    def menuTable(): InputMap.Table[Unit] =
        (Key.Space, ()) :: (Key.Enter, ()) :: Nil

    /// 1フレーム分の移動、メニュー操作、農作業入力を順番に状態へ反映する。
    pub def step(frame: App.Frame, w: World.World): World.World =
        let ticked = World.step(List.head(InputMap.held(moveTable(), frame)), frame#dt, w);
        let cursorMoved = match InputMap.firstTap(moveTable(), frame) {
            case Some(Dir4.Up)   => World.moveCursor(-1, ticked)
            case Some(Dir4.Down) => World.moveCursor(1, ticked)
            case _               => ticked
        };
        let menuToggled = match InputMap.firstTap(menuTable(), frame) {
            case Some(_) => World.toggleMenu(cursorMoved)
            case None    => cursorMoved
        };
        match InputMap.firstTap(confirmTable(), frame) {
            case Some(_) => World.confirm(menuToggled)
            case None    => menuToggled
        }

    /// ゲーム調整値と表示文言をディスクから読み直す。
    pub def reloadDoc(w: World.World): World.World \ Fs.FileRead =
        World.withDoc(SampleDoc.load(SampleDoc.path()), w)

    /// 色票を読み直し、新しい色でスプライトの陰影を作り直す。
    pub def reloadTheme(w: World.World): World.World \ Fs.FileRead =
        World.withTheme(ThemeDoc.load(ThemeDoc.path()),
            PxSpriteDoc.load(World.spritePath()), w)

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

    /// 一括更新操作を受けた時に編集可能な全Docを読み直す。
    pub def reloadAll(w: World.World): World.World \ Fs.FileRead =
        w |> reloadDoc |> reloadTheme |> reloadSprites |> reloadShader
}

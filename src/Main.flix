// ゲームの入口。入力、状態更新、描画、Doc再読込をエンジンへ登録する。

/// 必要なDocを読み、マンドレイク農園のゲームループを起動する。
/// 毎フレームはControls.stepで入力と更新を行い、View.frameで現在状態を描画する。
def main(): Unit \ IO =
    if (GameEngine.ensureMainThread()) ()
    else {
        run {
            let docs = { sample = SampleDoc.load(SampleDoc.path()),
                         battle = BattleDoc.load(BattleDoc.path()),
                         mandrake = MandrakeDoc.load(MandrakeDoc.path()),
                         shop = ShopDoc.load(ShopDoc.path()),
                         economy = EconomyDoc.load(EconomyDoc.path()),
                         controls = ControlsDoc.load(ControlsDoc.path()) };
            let theme = ThemeDoc.load(ThemeDoc.path());
            let sprites = PxSpriteDoc.load(World.spritePath());
            let shader = Controls.loadShader();
            let map = MapDoc.load(MapDoc.path());
            let fx = Controls.loadFx(theme);
            App.game({
                init = World.initial(docs, theme, sprites, shader, map, fx),
                update = (f, w) ->
                    checked_ecast(Controls.step(f, w))
                        |> (w1 -> ActiveDocs.step(World.activeDocs(w1), w1)),
                view = (ctx, w) -> checked_ecast(View.frame(ctx, w)),
                reloads =
                    (SampleDoc.path(), Controls.reloadDoc) ::
                    (BattleDoc.path(), Controls.reloadBattleDoc) ::
                    (MandrakeDoc.path(), Controls.reloadMandrakeDoc) ::
                    (ShopDoc.path(), Controls.reloadShopDoc) ::
                    (EconomyDoc.path(), Controls.reloadEconomyDoc) ::
                    (ControlsDoc.path(), Controls.reloadControlsDoc) ::
                    (ThemeDoc.path(), Controls.reloadTheme) ::
                    (World.spritePath(), Controls.reloadSprites) ::
                    (World.shaderPath(), Controls.reloadShader) ::
                    (MapDoc.path(), Controls.reloadMap) ::
                    (Controls.fxTillPath(), Controls.reloadFx) ::
                    (Controls.fxSowPath(), Controls.reloadFx) ::
                    (Controls.fxWaterPath(), Controls.reloadFx) ::
                    (Controls.fxDenyPath(), Controls.reloadFx) :: Nil
            })
                |> App.reloadOn(GameEngine.Key.F1, Controls.reloadAll)
                |> App.onBakeRequest(Bake.allShots)
                |> App.withPixelSnap(_ -> 1.0)
                |> App.withDebug(App.debugFromEnv())
                |> App.launch
        } with LwjglLayer.withProject(".")
          with Fs.FileRead.runWithIO
          with Fs.FileWrite.runWithIO
    }

// ゲームの入口。入力、状態更新、描画、Doc再読込をエンジンへ登録する。

/// 必要なDocを読み、マンドレイク農園のゲームループを起動する。
/// 毎フレームはControls.stepで入力と更新を行い、View.frameで現在状態を描画する。
def main(): Unit \ IO =
    if (GameEngine.ensureMainThread()) ()
    else {
        run {
            let doc = SampleDoc.load(SampleDoc.path());
            let theme = ThemeDoc.load(ThemeDoc.path());
            let sprites = PxSpriteDoc.load(World.spritePath());
            let shader = Controls.loadShader();
            App.game({
                init = World.initial(doc, theme, sprites, shader),
                update = (f, w) ->
                    checked_ecast(Controls.step(f, w))
                        |> (w1 -> ActiveDocs.step(World.activeDocs(w1), w1)),
                view = (ctx, w) -> checked_ecast(View.frame(ctx, w)),
                reloads =
                    (SampleDoc.path(), Controls.reloadDoc) ::
                    (ThemeDoc.path(), Controls.reloadTheme) ::
                    (World.spritePath(), Controls.reloadSprites) ::
                    (World.shaderPath(), Controls.reloadShader) :: Nil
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

// Bake — ゲーム画面を画面なしで PNG に焼く（golden 比較用と、アトリエ候補のプレビュー用）。
// 実行: flix run --entrypoint Bake.all → gallery/main.png
//       flix run --entrypoint Bake.atelier → debug/atelier/*.png（golden の外）
mod Bake {
    import java.io.File

    /// 焼き出しに使うゲーム画面の論理寸法を返す。
    def design(): Vec2.Vec2 = { x = World.width(), y = World.height() }

    /// 焼き出しで使うフォントファイルのパスを返す。
    def ttf(): String = "assets/PixelMplus10-Regular.ttf"

    /// 出力先、フォント、背景色からPNG焼き出し設定を作る。
    def cfgOf(outDir: String, atlas: FontAtlas, bg: Color): Bakery.BakeConfig =
        { design = design(), scale = 2, background = bg,
          texturePath = Map.empty(), fontTtf = ttf(), fontAtlas = atlas,
          outDir = outDir, frameW = 960, frameH = 600, gifDelayMs = 66, gifFps = 15 }

    /// 現在のDoc一式を読み、焼き出し用の初期状態を作る。
    def loadWorld(): World.World \ IO =
        run {
            let theme = ThemeDoc.load(ThemeDoc.path());
            World.initial({ sample = SampleDoc.load(SampleDoc.path()),
                            battle = BattleDoc.load(BattleDoc.path()),
                            mandrake = MandrakeDoc.load(MandrakeDoc.path()),
                            shop = ShopDoc.load(ShopDoc.path()),
                            economy = EconomyDoc.load(EconomyDoc.path()),
                            controls = ControlsDoc.load(ControlsDoc.path()) },
                theme,
                PxSpriteDoc.load(World.spritePath()),
                Controls.loadShader(),
                MapDoc.load(MapDoc.path()),
                Controls.loadFx(theme))
        } with Fs.FileRead.runWithIO

    /// 焼くときの時刻（秒）。実時間でなく固定値を使う — 空の流れも塵の位置もこの t
    /// だけで決まるので、何度焼いても同じ PNG が出る（golden のバイト比較が成り立つ）。
    def bakeTime(): Float64 = 3.0

    /// 初期状態から決定操作を行い、農園を歩ける場面へ進める。
    def playWorld(world: World.World): World.World =
        World.confirm(world)

    /// 主人公を納屋の右肩の裏へ立たせ、前後の帯（Y ソート）の隠れを確かめる場面を作る。
    /// 足元が納屋より奥なので、体の左半分が屋根の陰に隠れれば正しい。
    def barnsideWorld(world: World.World): World.World =
        { hero = { x = 9, y = 2 }, facing = Dir4.Down | playWorld(world) }

    /// 正面の1区画を三日育て、収穫待ちの見本状態を作る。
    def readyWorld(world: World.World): World.World =
        world
            |> playWorld
            |> World.workTarget
            |> World.workTarget
            |> World.workTarget
            |> World.sleep
            |> World.workTarget
            |> World.sleep
            |> World.workTarget
            |> World.sleep

    /// 耕して種をまき、水をやった直後の場面を作る。湿った土と乾いた土の差を焼いて残す。
    def wateredWorld(world: World.World): World.World =
        playWorld(world) |> World.workTarget |> World.workTarget |> World.workTarget

    /// 収穫待ちの区画を向いて決定し、引き抜く前の確認を出した場面を作る。
    def confirmWorld(world: World.World): World.World =
        World.confirm(readyWorld(world))

    /// 確認から戦闘へ進み、1 ターン打ち合った場面を作る。相手の手はターン番号から
    /// 決まるので、ここで焼ける絵も毎回同じになる。
    def battleWorld(world: World.World): World.World =
        World.confirm(World.confirm(confirmWorld(world)))

    /// 相手を倒し切って決着の知らせを出した場面を作る。
    def resultWorld(world: World.World): World.World =
        let fighting = battleWorld(world);
        World.confirm({ battle = fighting#battle |> Option.map(state -> { enemyHp = 1 | state })
                        | fighting })

    /// 手帳から店を開き、少し稼いだ状態にした場面を作る。棚の値段と
    /// 「買える／買えない」の色分けが両方見えるだけの持ち金にしておく。
    /// 手帳から店を開く。item が 0 なら分類の一覧のまま、1 以上ならその番目の棚へ入る。
    def shopWorld(world: World.World, item: Int32): World.World =
        let menu = World.toggleMenu({ gold = 1000, debt = 4000 | playWorld(world) });
        let shelves = World.confirm(
            List.range(0, 1) |> List.foldLeft((w, _) -> World.moveCursor(1, w), menu));
        if (item <= 0) shelves
        else World.confirm(List.range(0, item - 1)
            |> List.foldLeft((w, _) -> World.moveCursor(1, w), shelves))

    /// 設定画面を開いた場面を作る。
    def settingsWorld(world: World.World): World.World =
        World.openSettings(playWorld(world))

    /// 手帳から夜の帳場を開き、今日の収穫と借金が並んだ場面を作る。
    /// 販路を1つ買ったことにして、売上に倍率が掛かった姿を焼く。
    def ledgerWorld(world: World.World): World.World =
        let won = resultWorld(world);
        let routed = { gear = Set#{"market_wholesale"} | World.confirm(won) };
        World.confirm(List.range(0, 3)
            |> List.foldLeft((w, _) -> World.moveCursor(1, w), World.toggleMenu(routed)))

    /// 同じ種に勝ち慣れた状態で収穫待ちを調べ、熟練収穫の確認を出した場面を作る。
    def masteredWorld(world: World.World): World.World =
        let ripe = readyWorld(world);
        World.confirm({ wins = Map#{"kanzo" => ripe#battleDoc#rules#masterWins} | ripe })

    /// 猶予を使い切った株を夜へ送り、脱走の知らせが出た場面を作る。
    def escapeWorld(world: World.World): World.World =
        let doomed = readyWorld(world);
        let overripe = { plots = doomed#plots |> List.map(p ->
            if (p#state == World.PlotState.Ready) { daysLeft = -1 | p } else p) | doomed };
        World.sleep(overripe) |> (w -> { phase = World.Phase.Escape | w })

    // ── 決定的な場面（golden） ──

    /// golden比較用の全場面を焼き出す入口を実行する。
    pub def all(): Unit \ IO =
        discard allShots()

    /// Bake.all の中身。焼けた PNG のパス列を返す — 走行中のゲームへの POST /bake
    /// （Main の App.onBakeRequest）もこれを呼ぶ。プレイ状態には触れず Docs から組み立てる。
    pub def allShots(): List[String] \ IO =
        discard (new File("gallery")).mkdirs();
        let atlas = HeadlessFont.buildUiAtlas(ttf(), ttf());
        let w0 = loadWorld();
        let cfg = cfgOf("gallery", atlas, w0#theme#bg);
        let ctx = App.viewCtxOf(atlas, design());
        shoot(cfg, ctx, w0, "title")
            :: shoot(cfg, ctx, playWorld(w0), "field")
            :: shoot(cfg, ctx, wateredWorld(w0), "watered")
            :: shoot(cfg, ctx, readyWorld(w0), "ready")
            :: shoot(cfg, ctx, barnsideWorld(w0), "barnside")
            :: shoot(cfg, ctx, World.toggleMenu(playWorld(w0)), "menu")
            :: shoot(cfg, ctx, confirmWorld(w0), "confirm")
            :: shoot(cfg, ctx, battleWorld(w0), "battle")
            :: shoot(cfg, ctx, resultWorld(w0), "result")
            :: shoot(cfg, ctx, shopWorld(w0, 0), "shop-menu")
            :: shoot(cfg, ctx, shopWorld(w0, 1), "shop-seed")
            :: shoot(cfg, ctx, shopWorld(w0, 5), "shop-tool")
            :: shoot(cfg, ctx, settingsWorld(w0), "settings")
            :: shoot(cfg, ctx, ledgerWorld(w0), "ledger")
            :: shoot(cfg, ctx, escapeWorld(w0), "escape")
            :: shoot(cfg, ctx, masteredWorld(w0), "mastered")
            :: Nil

    /// 1 場面を PNG に焼き、焼けたファイルパスを返す。
    /// 宣言シェーダーの面は draw に渡さず（渡すと代表色のベタ塗りになる）、
    /// surfaces として別に取り出して画素ごとに評価させる。
    def shoot(cfg: Bakery.BakeConfig, ctx: App.ViewCtx, w: World.World, name: String): String \ IO =
        let items = View.frame(ctx, { t = bakeTime() | w });
        let surfaces = Render.shaderSurfaces(items);
        let (drawables, polygons) = Render.draw(Render.withoutShaders(items));
        Bakery.renderPngWith(cfg, drawables, polygons, surfaces, name);
        let path = "${cfg#outDir}/${name}.png";
        println("baked: ${path}");
        path

    // ── アトリエ（候補スプライト・候補テーマのプレビュー。golden の外） ──

    /// atelier/*.sprite.json（候補）と assets/*.sprite.json（現行 → <名前>.current）を
    /// 実機と同じ描画経路（PxSprite.draw + ThemeDoc.resolver）でコンタクトシートに焼く。
    /// atelier/*.theme.json（候補）は代表場面（初期の盤）で焼く。
    /// 前回の焼き残し（古い候補の PNG）は先に消す。読めない・種類の違う JSON は黙って飛ばす（fail-open）。
    pub def atelier(): Unit \ IO =
        discard (new File("debug/atelier")).mkdirs();
        // 前回の焼き残しを消す（候補を消したのに絵が残ると紛らわしい）。
        jsonsIn("debug/atelier", ".png") |> List.forEach(f ->
            discard (new File("debug/atelier/${f}")).delete());
        let atlas = HeadlessFont.buildUiAtlas(ttf(), ttf());
        let theme = run { ThemeDoc.load(ThemeDoc.path()) } with Fs.FileRead.runWithIO;
        let cfg = cfgOf("debug/atelier", atlas, theme#bg);
        let ctx = App.viewCtxOf(atlas, design());
        // スプライト: 候補 + 現行。
        let jobs = List.append(
            jsonsIn("atelier", ".sprite.json") |> List.map(f -> ("atelier/${f}", stripJson(f))),
            jsonsIn("assets", ".sprite.json") |> List.map(f -> ("assets/${f}", "${stripJson(f)}.current")));
        jobs |> List.forEach(job -> {
            let (path, out) = job;
            let doc = run { PxSpriteDoc.load(path) } with Fs.FileRead.runWithIO;
            if (Map.isEmpty(doc#sprites)) ()
            else spriteSheet(cfg, doc, theme, out)
        });
        // テーマ: 候補を初期の盤で焼く（現行は Bake.all の main が兼ねる）。
        jsonsIn("atelier", ".theme.json") |> List.forEach(f -> {
            let text = run { Fs.ReadFile.read("atelier/${f}") } with Fs.ReadFile.runWithFileRead
                with Fs.FileRead.runWithIO;
            match (text |> Result.toOption |> Option.flatMap(ThemeDoc.fromJson)) {
                case None => ()
                case Some(cand) => {
                    let w = loadWorld();
                    let (sprites, fxs) = run {
                        (PxSpriteDoc.load(World.spritePath()), Controls.loadFx(cand))
                    } with Fs.FileRead.runWithIO;
                    discard shoot({ background = cand#bg | cfg }, ctx,
                        World.withTheme(cand, sprites, fxs, w), stripJson(f))
                }
            }
        })

    /// 1 コマの格子幅（文字数）を返す。
    def frameW(rows: List[String]): Int32 =
        rows |> List.head |> Option.map(String.length) |> Option.getWithDefault(0)

    /// 1 Doc の全スプライト×全コマを、大きさに合わせた棚詰めで 1 枚に並べる。
    /// 固定マスだと納屋のような大物がはみ出して他を覆うので、右端で次の棚へ折り返す。
    def spriteSheet(cfg: Bakery.BakeConfig, doc: PxSpriteDoc.Doc, theme: ThemeDoc.Doc,
                    out: String): Unit \ IO =
        let s = 3;
        let gap = 8.0;
        let final = Map.toList(doc#sprites) |> List.foldLeft((acc, sp) -> {
            let (items, x0, y0, shelfH) = acc;
            let (name, sprite) = sp;
            let frames = Map.toList(sprite#frames);
            let unitW = (frames |> List.map(fr -> { let (_, rows) = fr; frameW(rows) * s })
                |> List.sum |> Int32.toFloat64)
                + Int32.toFloat64(List.length(frames) - 1) * gap;
            let unitH = frames |> List.map(fr -> { let (_, rows) = fr; List.length(rows) * s })
                |> List.maximum |> Option.getWithDefault(0) |> Int32.toFloat64;
            let wraps = x0 + unitW > cfg#design#x - gap and x0 > gap + 0.1;
            let sx = if (wraps) gap else x0;
            let sy = if (wraps) y0 + shelfH + gap else y0;
            let newShelf = if (wraps) unitH else Float64.max(shelfH, unitH);
            let drawnAll = frames |> List.foldLeft((facc, fr) -> {
                let (fitems, fx) = facc;
                let (frame, rows) = fr;
                let drawn = PxSprite.draw(doc, name, frame, { x = fx, y = sy }, false, s,
                    key -> ThemeDoc.resolver(theme, key), 10);
                (List.append(fitems, drawn), fx + Int32.toFloat64(frameW(rows) * s) + gap)
            }, ((Nil: List[Render.PlacedItem]), sx));
            let (frameItems, _) = drawnAll;
            (List.append(items, frameItems), sx + unitW + gap, sy, newShelf)
        }, ((Nil: List[Render.PlacedItem]), gap, gap, 0.0));
        let (items, _, _, _) = final;
        let (drawables, polygons) = Render.draw(items);
        Bakery.renderPng(cfg, drawables, polygons, out);
        println("baked: ${cfg#outDir}/${out}.png")

    // ── 小物 ──

    /// 指定フォルダから末尾文字列が一致するファイル名を並べて返す。
    def jsonsIn(dir: String, suffix: String): List[String] \ IO =
        let entries = (new File(dir)).list();
        if (Object.isNull(entries)) Nil
        else Array.toList(entries)
            |> List.filter(f -> String.endsWith(suffix = suffix, f))
            |> List.sort

    /// ファイル名末尾の.jsonだけを取り除いて出力名を作る。
    def stripJson(f: String): String =
        if (String.endsWith(suffix = ".json", f))
            String.dropRight(String.length(".json"), f)
        else f
}

// マンドレイク農園フェーズ1の畑、作物、人物、情報表示を組み立てる。
mod View {

    /// 背景を描く奥側の描画順を返す。
    def zGround(): Int32 = 0

    /// 畑や建物を描く描画順を返す。
    def zScenery(): Int32 = 8

    /// 作物を描く描画順を返す。
    def zCrop(): Int32 = 20

    /// 主人公を描く描画順を返す。
    def zHero(): Int32 = 40

    /// HUDの面を描く描画順を返す。
    def zHud(): Int32 = 100

    /// HUDの文字を描く描画順を返す。
    def zText(): Int32 = 105

    /// タイトルやメニューを最前面に描く描画順を返す。
    def zVeil(): Int32 = 130

    /// 現在の状態から1フレーム分の全描画要素を作る。
    pub def frame(ctx: App.ViewCtx, w: World.World): List[Render.PlacedItem] =
        background(w)
            |> List.append(scenery(w))
            |> List.append(herbPatches(w))
            |> List.append(plots(w))
            |> List.append(targetMarker(w))
            |> List.append(hero(w))
            |> List.append(motes(w))
            |> List.append(hud(ctx#atlas, w))
            |> List.append(overlay(ctx#atlas, w))

    /// 草地の階調と土の小道を描き、画面全体に質感を与える。
    def background(w: World.World): List[Render.PlacedItem] =
           { at = { x = 0.0, y = 0.0 },
             item = Render.vgrad({ x = World.width(), y = World.height() },
                 { top = ThemeDoc.lighten(w#theme#bg, 0.18), bottom = ThemeDoc.darken(w#theme#bg, 0.18) }, zGround()) }
        :: { at = { x = 0.0, y = 202.0 },
             item = Render.vgrad({ x = World.width(), y = 62.0 },
                 { top = ThemeDoc.resolver(w#theme, "soilLight"), bottom = w#theme#soil }, zGround() + 1)
                    |> Render.fade(0.72f32) }
        :: Nil

    /// 納屋、柵、井戸、畑床を奥から手前の順に描く。
    def scenery(w: World.World): List[Render.PlacedItem] =
        let wood = ThemeDoc.resolver(w#theme, "wood");
        let dark = ThemeDoc.resolver(w#theme, "soilDark");
        let bedAt = { x = Int32.toFloat64(World.farmOrigin()#x) * World.tileSize() - 8.0,
                      y = Int32.toFloat64(World.farmOrigin()#y) * World.tileSize() - 8.0 };
           { at = { x = 30.0, y = 38.0 }, item = Render.box({ x = 116.0, y = 58.0 }, ThemeDoc.resolver(w#theme, "paper"), zScenery()) }
        :: { at = { x = 23.0, y = 27.0 }, item = Render.polygon(
                { x = 0.0, y = 20.0 } :: { x = 65.0, y = 0.0 } :: { x = 130.0, y = 20.0 } :: Nil,
                w#theme#warning, zScenery() + 2) }
        :: { at = { x = 76.0, y = 61.0 }, item = Render.box({ x = 28.0, y = 35.0 }, wood, zScenery() + 3) }
        :: { at = { x = 36.0, y = 52.0 }, item = Render.box({ x = 22.0, y = 18.0 }, ThemeDoc.resolver(w#theme, "water"), zScenery() + 3) }
        :: { at = bedAt, item = Render.vgrad({ x = 80.0, y = 80.0 },
                { top = ThemeDoc.resolver(w#theme, "soilLight"), bottom = dark }, zScenery() + 1)
                    |> Render.striped({ color = w#theme#paper, alpha = 0.10f32,
                        width = 2.0, period = 8.0, dir = 0 })
                    |> Render.outlineA({ color = wood, alpha = 0.85f32, width = 2.0 }) }
        :: { at = { x = 358.0, y = 126.0 }, item = Render.ellipse({ x = 28.0, y = 10.0 }, dark, zScenery() + 1) |> Render.fade(0.45f32) }
        :: { at = { x = 366.0, y = 105.0 }, item = Render.box({ x = 40.0, y = 27.0 }, wood, zScenery() + 2) }
        :: { at = { x = 369.0, y = 101.0 }, item = Render.box({ x = 34.0, y = 8.0 }, ThemeDoc.resolver(w#theme, "water"), zScenery() + 3) }
        :: fence(w, 180.0) |> List.append(fence(w, 276.0))

    /// 畑の周囲に薬草と赤い花を置き、農園らしい密度と手前の層を作る。
    def herbPatches(w: World.World): List[Render.PlacedItem] =
        herbPatch(w, { x = 168.0, y = 103.0 }, 0.0)
            |> List.append(herbPatch(w, { x = 318.0, y = 92.0 }, 1.2))
            |> List.append(herbPatch(w, { x = 337.0, y = 218.0 }, 2.4))
            |> List.append(herbPatch(w, { x = 125.0, y = 241.0 }, 3.6))

    /// 1か所分の茎、揺れる葉、薬草の花を小さなまとまりとして描く。
    def herbPatch(w: World.World, centerPoint: Vec2.Vec2, offset: Float64): List[Render.PlacedItem] =
        let movement = Sway.wave(w#t, offset, 0.55) * 0.025;
        let leaf = ThemeDoc.resolver(w#theme, "leafDark");
        let stem = { at = { x = centerPoint#x - 1.0, y = centerPoint#y - 8.0 },
                     item = Render.box({ x = 2.0, y = 11.0 }, leaf, zScenery() + 5) };
           stem
        :: { at = { x = centerPoint#x - 7.0, y = centerPoint#y - 8.0 },
             item = Render.ellipse({ x = 6.0, y = 2.5 }, w#theme#leaf, zScenery() + 6)
                |> Render.turned(-0.08 + movement) }
        :: { at = { x = centerPoint#x + 1.0, y = centerPoint#y - 11.0 },
             item = Render.ellipse({ x = 6.0, y = 2.5 }, ThemeDoc.resolver(w#theme, "leafLight"), zScenery() + 6)
                |> Render.turned(0.08 + movement) }
        :: Render.starAt({ x = centerPoint#x, y = centerPoint#y - 13.0 }, 5,
                { outer = 3.5, inner = 1.7 }, w#theme#warning, zScenery() + 7)
        :: Nil

    /// 指定した縦位置に農園の木柵を一列描く。
    def fence(w: World.World, y: Float64): List[Render.PlacedItem] =
        let wood = ThemeDoc.resolver(w#theme, "wood");
           { at = { x = 176.0, y = y }, item = Render.box({ x = 136.0, y = 4.0 }, wood, zScenery() + 4) }
        :: { at = { x = 186.0, y = y - 7.0 }, item = Render.box({ x = 5.0, y = 18.0 }, wood, zScenery() + 5) }
        :: { at = { x = 296.0, y = y - 7.0 }, item = Render.box({ x = 5.0, y = 18.0 }, wood, zScenery() + 5) }
        :: Nil

    /// 16区画の畑をそれぞれの成長状態に応じて描く。
    def plots(w: World.World): List[Render.PlacedItem] =
        w#plots |> List.flatMap(p -> plot(w, p))

    /// 1区画の土、湿り、畝、作物を重ねて描く。
    def plot(w: World.World, p: World.Plot): List[Render.PlacedItem] =
        let at = topLeft(p#cell);
        let c = center(p#cell);
        let base = match p#state {
            case World.PlotState.Wild => ThemeDoc.resolver(w#theme, "soilLight")
            case _                    => w#theme#soil
        };
        let wet = if (p#watered)
            { at = at, item = Render.box({ x = 15.0, y = 15.0 }, ThemeDoc.resolver(w#theme, "water"), zScenery() + 7) |> Render.fade(0.28f32) } :: Nil
        else Nil;
        { at = at, item = Render.box({ x = 15.0, y = 15.0 }, base, zScenery() + 6) }
            :: { at = { x = at#x, y = at#y + 12.0 }, item = Render.box({ x = 15.0, y = 2.0 }, ThemeDoc.resolver(w#theme, "soilDark"), zScenery() + 8) |> Render.fade(0.42f32) }
            :: List.append(wet, crop(w, p, c))

    /// 作物の成長段階を芽、葉、根の大きさとして描き分ける。
    def crop(w: World.World, p: World.Plot, c: Vec2.Vec2): List[Render.PlacedItem] =
        let leaf = ThemeDoc.resolver(w#theme, "leafLight");
        let root = ThemeDoc.resolver(w#theme, "skin");
        let sway = Sway.wave(w#t, Int32.toFloat64(p#cell#x + p#cell#y), 1.15) * 1.2;
        match p#state {
            case World.PlotState.Wild => Nil
            case World.PlotState.Tilled =>
                { at = { x = c#x - 4.0, y = c#y }, item = Render.box({ x = 8.0, y = 2.0 }, ThemeDoc.resolver(w#theme, "soilDark"), zCrop()) } :: Nil
            case World.PlotState.Seeded =>
                { at = { x = c#x - 1.0, y = c#y - 1.0 }, item = Render.box({ x = 2.0, y = 2.0 }, root, zCrop()) } :: Nil
            case World.PlotState.Sprout => leafShape({ x = c#x + sway, y = c#y }, leaf, 4.0)
            case World.PlotState.Young => leafShape({ x = c#x + sway, y = c#y - 2.0 }, leaf, 7.0)
            case World.PlotState.Ready =>
                { at = { x = c#x, y = c#y + 2.0 }, item = Render.ellipse({ x = 4.5, y = 6.0 }, root, zCrop()) }
                    :: { at = { x = c#x - 4.0, y = c#y + 6.0 }, item = Render.box({ x = 2.0, y = 5.0 }, root, zCrop()) |> Render.turned(0.05) }
                    :: { at = { x = c#x + 2.0, y = c#y + 6.0 }, item = Render.box({ x = 2.0, y = 5.0 }, root, zCrop()) |> Render.turned(-0.05) }
                    :: { at = { x = c#x - 2.0, y = c#y }, item = Render.box({ x = 1.0, y = 1.0 }, w#theme#ink, zCrop() + 3) }
                    :: { at = { x = c#x + 2.0, y = c#y }, item = Render.box({ x = 1.0, y = 1.0 }, w#theme#ink, zCrop() + 3) }
                    :: { at = { x = c#x - 1.0, y = c#y + 3.0 }, item = Render.box({ x = 3.0, y = 1.0 }, w#theme#warning, zCrop() + 3) }
                    :: leafShape({ x = c#x + sway, y = c#y - 5.0 }, leaf, 8.0)
        }

    /// 左右に開く2枚の葉を描き、成長段階ごとの大きさを表す。
    def leafShape(c: Vec2.Vec2, color: Color, size: Float64): List[Render.PlacedItem] =
           { at = { x = c#x - size, y = c#y - 3.0 }, item = Render.ellipse({ x = size / 2.0, y = 2.5 }, color, zCrop() + 2) }
        :: { at = { x = c#x, y = c#y - 3.0 }, item = Render.ellipse({ x = size / 2.0, y = 2.5 }, color, zCrop() + 2) }
        :: Nil

    /// 主人公が向いている畑区画を赤い四隅で示す。
    def targetMarker(w: World.World): List[Render.PlacedItem] =
        match (w#phase, World.plotAt(World.targetCell(w), w)) {
            case (World.Phase.Play, Some(_)) =>
                let at = topLeft(World.targetCell(w));
                let pulse = Float64.truncateToFloat32(0.58 + Sway.wave(w#t, 0.0, 2.4) * 0.18);
                { at = { x = at#x - 1.0, y = at#y - 1.0 },
                  item = Render.box({ x = 17.0, y = 17.0 }, w#theme#warning, zCrop() + 8)
                    |> Render.fade(0.08f32)
                    |> Render.outlineA({ color = w#theme#warning, alpha = pulse, width = 1.5 }) } :: Nil
            case _ => Nil
        }

    /// 接地影と農作業着を重ね、背景から読み取りやすい主人公を描く。
    def hero(w: World.World): List[Render.PlacedItem] =
        let c = center(w#hero);
        let bob = Sway.wave(w#t, 0.0, 1.7) * 0.7;
           { at = { x = c#x - 6.0, y = c#y + 5.0 }, item = Render.ellipse({ x = 6.0, y = 2.0 }, ThemeDoc.resolver(w#theme, "soilDark"), zHero()) |> Render.fade(0.52f32) }
        :: { at = { x = c#x - 5.0, y = c#y - 11.0 + bob }, item = Render.box({ x = 10.0, y = 5.0 }, ThemeDoc.resolver(w#theme, "wood"), zHero() + 2) }
        :: { at = { x = c#x - 4.0, y = c#y - 6.0 + bob }, item = Render.box({ x = 8.0, y = 5.0 }, ThemeDoc.resolver(w#theme, "skin"), zHero() + 2) }
        :: { at = { x = c#x - 5.0, y = c#y - 1.0 + bob }, item = Render.box({ x = 10.0, y = 10.0 }, w#theme#accent, zHero() + 2) }
        :: { at = { x = c#x - 5.0, y = c#y + 8.0 + bob }, item = Render.box({ x = 4.0, y = 5.0 }, ThemeDoc.resolver(w#theme, "accentDark"), zHero() + 1) }
        :: { at = { x = c#x + 1.0, y = c#y + 8.0 + bob }, item = Render.box({ x = 4.0, y = 5.0 }, ThemeDoc.resolver(w#theme, "accentDark"), zHero() + 1) }
        :: Nil

    /// 風に流れる微粒子を決定的に生成し、静止画に見えない時間表現を加える。
    def motes(w: World.World): List[Render.PlacedItem] =
        Fx.derive(18, w#t, (_i, rand, t) -> {
            let x = Num.wrapTo(World.width(), rand(0) * World.width() + t * (4.0 + rand(1) * 8.0));
            let y = 70.0 + rand(2) * 190.0 + Sway.wave(t, rand(3), 0.4) * 5.0;
            Render.circleAt({ x = x, y = y }, 0.7 + rand(4), ThemeDoc.resolver(w#theme, "paper"), zHero() + 8)
                |> Render.overItem(Render.fade(Float64.truncateToFloat32(0.16 + rand(5) * 0.24)))
        })

    /// 日数、体力、種、収穫待ち数、現在の案内文を画面上部に描く。
    def hud(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        if (w#phase == World.Phase.Title) Nil
        else {
            let ratio = Num.clamp01(Int32.toFloat64(w#stamina) / Int32.toFloat64(Int32.max(1, w#doc#maxStamina)));
               panel({ x = 8.0, y = 8.0 }, { x = 464.0, y = 42.0 }, w#theme#paper)
            :: text(atlas, "${Int32.toString(w#day)}${w#doc#dayLabel}", 18.0, 16.0, w#theme#ink, zText())
            :: text(atlas, "${w#doc#seedsLabel} ${Int32.toString(w#seeds)}", 98.0, 16.0, w#theme#ink, zText())
            :: text(atlas, "${w#doc#readyLabel} ${Int32.toString(World.readyCount(w))}", 178.0, 16.0, w#theme#warning, zText())
            :: text(atlas, w#doc#staminaLabel, 288.0, 16.0, w#theme#ink, zText())
            :: { at = { x = 352.0, y = 18.0 }, item = Render.box({ x = 100.0, y = 8.0 }, ThemeDoc.resolver(w#theme, "soilDark"), zText()) }
            :: { at = { x = 352.0, y = 18.0 }, item = Render.box({ x = 100.0 * ratio, y = 8.0 }, w#theme#leaf, zText() + 1) }
            :: text(atlas, w#message, 18.0, 33.0, w#theme#ink, zText())
            :: Nil
        }

    /// タイトル画面とポーズ中の農園メニューを描く。
    def overlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        match w#phase {
            case World.Phase.Title => titleOverlay(atlas, w)
            case World.Phase.Menu  => menuOverlay(atlas, w)
            case World.Phase.Play  => Nil
        }

    /// 農園の景色を残したままタイトルと操作説明を中央に描く。
    def titleOverlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
           { at = { x = 0.0, y = 0.0 }, item = Render.box({ x = World.width(), y = World.height() }, ThemeDoc.resolver(w#theme, "soilDark"), zVeil()) |> Render.fade(0.62f32) }
        :: TextDraw.centered({ text = w#doc#title, atlas = atlas, size = 24.0, color = w#theme#paper, z = zVeil() + 2, centerX = World.width() / 2.0, y = 104.0 })
        :: TextDraw.centered({ text = w#doc#subtitle, atlas = atlas, size = 10.0, color = ThemeDoc.resolver(w#theme, "leafLight"), z = zVeil() + 2, centerX = World.width() / 2.0, y = 140.0 })
        :: TextDraw.centered({ text = w#doc#hint, atlas = atlas, size = 9.0, color = w#theme#paper, z = zVeil() + 2, centerX = World.width() / 2.0, y = 168.0 })
        :: Nil

    /// 選択カーソル付きの休息メニューを中央に描く。
    def menuOverlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let entries = World.menuItems() |> List.zipWithIndex |> List.flatMap(entry -> {
            let (i, item) = entry;
            let color = if (i == w#menuCursor) w#theme#warning else w#theme#ink;
            let marker = if (i == w#menuCursor) "> " else "  ";
            text(atlas, "${marker}${World.menuLabel(item, w)}", 166.0, 116.0 + Int32.toFloat64(i) * 24.0, color, zVeil() + 4) :: Nil
        });
        { at = { x = 145.0, y = 75.0 }, item = Render.box({ x = 190.0, y = 126.0 }, ThemeDoc.resolver(w#theme, "soilDark"), zVeil()) |> Render.fade(0.38f32) }
            :: panelAt({ x = 151.0, y = 81.0 }, { x = 178.0, y = 114.0 }, w#theme#paper, zVeil() + 1)
            :: TextDraw.centered({ text = w#doc#menuTitle, atlas = atlas, size = 12.0, color = w#theme#ink, z = zVeil() + 3, centerX = World.width() / 2.0, y = 94.0 })
            :: entries

    /// 指定位置にHUD用の半透明な面を置く。
    def panel(at: Vec2.Vec2, size: Vec2.Vec2, color: Color): Render.PlacedItem =
        panelAt(at, size, color, zHud())

    /// 指定した描画順で半透明な面を置く。
    def panelAt(at: Vec2.Vec2, size: Vec2.Vec2, color: Color, z: Int32): Render.PlacedItem =
        { at = at, item = Render.box(size, color, z)
            |> Render.fade(0.94f32)
            |> Render.outlineA({ color = ThemeDoc.darken(color, 0.34), alpha = 0.72f32, width = 1.0 }) }

    /// 指定位置にHUD用の文字列を描く。
    def text(atlas: FontAtlas, value: String, x: Float64, y: Float64, color: Color, z: Int32): Render.PlacedItem =
        { at = { x = x, y = y }, item = Render.textTinted(value, atlas, 9.0, color, z) }

    /// グリッド座標をタイル左上の画面座標へ変換する。
    def topLeft(cell: Grid.Cell): Vec2.Vec2 =
        { x = Int32.toFloat64(cell#x) * World.tileSize(),
          y = Int32.toFloat64(cell#y) * World.tileSize() }

    /// グリッド座標をタイル中央の画面座標へ変換する。
    def center(cell: Grid.Cell): Vec2.Vec2 =
        Grid.cellCenterOf(World.tileSize(), cell)
}

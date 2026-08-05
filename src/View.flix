// マンドレイク農園フェーズ1の畑、作物、人物、情報表示を組み立てる。
mod View {

    /// 背景を描く奥側の描画順を返す。
    def zGround(): Int32 = 0

    /// 対象マーカーの描画順を返す。畑床（〜10）より手前、立ち物の帯（12..31）より奥。
    def zMarker(): Int32 = 11

    /// 漂う粒の描画順を返す。立ち物の帯より手前、HUD より奥。
    def zAir(): Int32 = 44

    /// HUDの面を描く描画順を返す。
    def zHud(): Int32 = 60

    /// HUDの文字を描く描画順を返す。
    def zText(): Int32 = 64

    /// タイトルやメニューを最前面に描く描画順を返す。
    def zVeil(): Int32 = 80

    /// 現在の状態から1フレーム分の全描画要素を作る。
    pub def frame(ctx: App.ViewCtx, w: World.World): List[Render.PlacedItem] =
        background(w)
            |> List.append(ViewField.ground(w))
            |> List.append(targetMarker(w))
            |> List.append(ViewProps.props(w))
            |> List.append(Fx.drawAll(w#t, w#bursts))
            |> List.append(motes(w))
            |> List.append(hud(ctx#atlas, w))
            |> List.append(wakeVeil(w))
            |> List.append(overlay(ctx#atlas, w))

    /// 昼の草地を宣言シェーダーの面 1 枚で塗る。上下の色の移り変わりに日なたの
    /// ムラが混ざり、ごくゆっくり流れる。何がどう効くかは shader.json の note と
    /// engine の `docs/shader-doc.md` を参照。
    def background(w: World.World): List[Render.PlacedItem] =
        Render.shaderFill(w#shader,
            { position = { x = 0.0, y = 0.0 },
              size = { x = World.width(), y = World.height() } },
            w#t, zGround()) :: Nil

    /// 主人公が向いている畑区画を赤い四隅で示す。
    def targetMarker(w: World.World): List[Render.PlacedItem] =
        match (w#phase, World.plotAt(World.targetCell(w), w)) {
            case (World.Phase.Play, Some(_)) =>
                let at = topLeft(World.targetCell(w));
                let pulse = Float64.truncateToFloat32(0.5 + Sway.wave(w#t, 0.0, 2.4) * 0.25);
                let c = w#theme#warning;
                let x0 = at#x - 1.0;
                let y0 = at#y - 1.0;
                let x1 = at#x + 16.0;
                let y1 = at#y + 16.0;
                let seg = (a, b) ->
                    Render.lineSeg(a, b, 1.5, c, zMarker())
                        |> Render.overItem(Render.fade(pulse));
                // 図版の「ここに注目」の記法: 全周の枠でなく四隅の L 字ティックだけを置く。
                   seg({ x = x0, y = y0 }, { x = x0 + 4.0, y = y0 })
                :: seg({ x = x0, y = y0 }, { x = x0, y = y0 + 4.0 })
                :: seg({ x = x1, y = y0 }, { x = x1 - 4.0, y = y0 })
                :: seg({ x = x1, y = y0 }, { x = x1, y = y0 + 4.0 })
                :: seg({ x = x0, y = y1 }, { x = x0 + 4.0, y = y1 })
                :: seg({ x = x0, y = y1 }, { x = x0, y = y1 - 4.0 })
                :: seg({ x = x1, y = y1 }, { x = x1 - 4.0, y = y1 })
                :: seg({ x = x1, y = y1 }, { x = x1, y = y1 - 4.0 })
                :: Nil
            case _ => Nil
        }

    /// 風に流れる微粒子を決定的に生成し、静止画に見えない時間表現を加える。
    def motes(w: World.World): List[Render.PlacedItem] =
        Fx.derive(18, w#t, (_i, rand, t) -> {
            let x = Num.wrapTo(World.width(), rand(0) * World.width() + t * (4.0 + rand(1) * 8.0));
            let y = 70.0 + rand(2) * 190.0 + Sway.wave(t, rand(3), 0.4) * 5.0;
            Render.circleAt({ x = x, y = y }, 0.7 + rand(4), ThemeDoc.resolver(w#theme, "paper"), zAir())
                |> Render.overItem(Render.fade(Float64.truncateToFloat32(0.16 + rand(5) * 0.24)))
        })

    /// HUD。右上の「手帳タブ」と下の「図版キャプション」の 2 つの紙片だけを置き、
    /// 画面の絵（納屋の屋根を含む）を隠さない。
    def hud(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        if (w#phase == World.Phase.Title) Nil
        else tab(atlas, w) |> List.append(caption(atlas, w))

    /// 右上の手帳タブ。版画ふうのアイコン + 数字の段と、体力の目盛りの段。
    def tab(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let o = { x = 302.0, y = 6.0 };
        let size = { x = 172.0, y = 32.0 };
        let ratio = Num.clamp01(Int32.toFloat64(w#stamina) / Int32.toFloat64(Int32.max(1, w#doc#maxStamina)));
        let ready = World.readyCount(w);
        let readyColor = if (ready > 0) w#theme#warning else w#theme#ink;
        let icon = (name, x) -> PxSprite.draw(w#sprites, name, "idle",
            { x = x, y = o#y + 7.0 }, false, 1, key -> ThemeDoc.resolver(w#theme, key), zText());
        let barAt = { x = o#x + 10.0, y = o#y + 22.0 };
        let barW = size#x - 20.0;
        paperPanel(o, size, w, zHud())
            |> List.append(icon("icon_day", o#x + 12.0))
            |> List.append(text(atlas, Int32.toString(w#day), o#x + 23.0, o#y + 7.0, w#theme#ink, zText()) :: Nil)
            |> List.append(icon("icon_seed", o#x + 66.0))
            |> List.append(text(atlas, Int32.toString(w#seeds), o#x + 77.0, o#y + 7.0, w#theme#ink, zText()) :: Nil)
            |> List.append(icon("icon_root", o#x + 114.0))
            |> List.append(text(atlas,
                "${Int32.toString(ready)}/${Int32.toString(w#doc#goalReady)}",
                o#x + 125.0, o#y + 7.0, readyColor, zText()) :: Nil)
            |> List.append(
                   { at = barAt, item = Render.box({ x = barW, y = 4.0 },
                       ThemeDoc.resolver(w#theme, "paperDark"), zText()) |> Render.rounded(1.0) }
                :: { at = barAt, item = Render.box({ x = barW * ratio, y = 4.0 },
                       ThemeDoc.resolver(w#theme, "leafDark"), zText() + 1) |> Render.rounded(1.0) }
                :: Nil)

    /// 下の図版キャプション。行動の結果文が数秒残り、そのあとは正面の区画への
    /// 操作ヒント（毎フレーム World.hintFor から導く）に戻る。
    def caption(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let o = { x = 96.0, y = 268.0 };
        let size = { x = 288.0, y = 24.0 };
        let line =
            if (w#phase == World.Phase.Menu) w#doc#menuMessage
            else if (w#messageT > 0.0) w#message
            else World.hintFor(w);
        paperPanel(o, size, w, zHud())
            |> List.append(
                TextDraw.centered({ text = line, atlas = atlas, size = 9.0,
                    color = w#theme#ink, z = zText(), centerX = World.width() / 2.0,
                    y = o#y + 8.0 }) :: Nil)

    /// 目覚めの朝のフェード。眠った直後だけ、夜の色の覆いがゆっくり晴れる
    /// （Transition は engine の docs/module-index.md 参照）。
    def wakeVeil(w: World.World): List[Render.PlacedItem] =
        let dur = 0.9;
        match w#wokeAt {
            case Some(at) =>
                if (w#t - at >= dur) Nil
                else Transition.itemsAt({ kind = Transition.Kind.FadeIn,
                    t = (w#t - at) / dur,
                    viewport = { x = World.width(), y = World.height() },
                    color = w#theme#ink, z = zVeil() - 4 })
            case None => Nil
        }

    /// タイトル画面とポーズ中の農園メニューを描く。
    def overlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        match w#phase {
            case World.Phase.Title => titleOverlay(atlas, w)
            case World.Phase.Menu  => menuOverlay(atlas, w)
            case World.Phase.Play  => Nil
        }

    /// タイトル。明るい実景の上に「図鑑の図版 1 ページ」の紙板を浮かべ、
    /// マンドレイクの博物画と題名をインクで刷る。
    def titleOverlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let o = { x = 90.0, y = 58.0 };
        let size = { x = 300.0, y = 150.0 };
        let ink = w#theme#ink;
        let corners =
            ({ x = o#x + 10.0, y = o#y + 11.0 } :: { x = o#x + size#x - 10.0, y = o#y + 11.0 }
                :: { x = o#x + 10.0, y = o#y + size#y - 11.0 }
                :: { x = o#x + size#x - 10.0, y = o#y + size#y - 11.0 } :: Nil)
            |> List.map(p -> Render.starAt(p, 4, { outer = 2.6, inner = 1.0 }, ink, zVeil() + 2)
                |> Render.overItem(Render.fade(0.55f32)));
        let plate = PxSprite.draw(w#sprites, "mandrake_ready", "idle",
            { x = 114.0, y = 106.0 }, false, 3, key -> ThemeDoc.resolver(w#theme, key), zVeil() + 2);
        paperPanel(o, size, w, zVeil())
            |> List.append(corners)
            |> List.append(TextDraw.centered({ text = w#doc#title, atlas = atlas, size = 24.0,
                color = ink, z = zVeil() + 2, centerX = World.width() / 2.0, y = o#y + 16.0 }) :: Nil)
            |> List.append(
                { at = { x = o#x + 20.0, y = o#y + 46.0 },
                  item = Render.box({ x = size#x - 40.0, y = 1.0 }, ink, zVeil() + 2)
                    |> Render.fade(0.4f32) } :: Nil)
            |> List.append(plate)
            |> List.append(
                { at = { x = 112.0, y = 144.0 },
                  item = Render.box({ x = 42.0, y = 1.0 }, ink, zVeil() + 2)
                    |> Render.fade(0.35f32) } :: Nil)
            |> List.append(TextDraw.centered({ text = w#doc#subtitle, atlas = atlas, size = 10.0,
                color = ThemeDoc.resolver(w#theme, "leafDark"), z = zVeil() + 2,
                centerX = 268.0, y = o#y + 62.0 }) :: Nil)
            |> List.append(TextDraw.centered({ text = w#doc#hint, atlas = atlas, size = 9.0,
                color = ink, z = zVeil() + 2, centerX = 268.0, y = o#y + 92.0 }) :: Nil)

    /// 農園手帳。図鑑と同じ紙板の文法に、栞リボン・今日のサマリー・三角カーソルを添える。
    def menuOverlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let o = { x = 151.0, y = 81.0 };
        let size = { x = 178.0, y = 114.0 };
        let ink = w#theme#ink;
        let summaryRows = (w#doc#summarySeeds, Int32.toString(w#seeds))
            :: (w#doc#summaryWatered, Int32.toString(World.wateredCount(w)))
            :: (w#doc#summaryReady,
                "${Int32.toString(World.readyCount(w))}/${Int32.toString(w#doc#goalReady)}")
            :: Nil;
        let summary = summaryRows
            |> List.zipWithIndex
            |> List.map(entry -> {
                let (i, row) = entry;
                let (label, value) = row;
                text(atlas, "${label}：${value}", 168.0,
                    112.0 + Int32.toFloat64(i) * 12.0, ink, zVeil() + 4)
            });
        let divider = { at = { x = o#x + 14.0, y = 150.0 },
                        item = Render.box({ x = size#x - 28.0, y = 1.0 }, ink, zVeil() + 3)
                            |> Render.fade(0.35f32) };
        let entries = World.menuItems() |> List.zipWithIndex |> List.flatMap(entry -> {
            let (i, item) = entry;
            let y = 158.0 + Int32.toFloat64(i) * 16.0;
            let color = if (i == w#menuCursor) w#theme#warning else ink;
            let cursor = if (i == w#menuCursor)
                { at = { x = 166.0, y = y + 1.0 },
                  item = Render.polygon(
                      { x = 0.0, y = 0.0 } :: { x = 5.0, y = 3.5 } :: { x = 0.0, y = 7.0 } :: Nil,
                      w#theme#warning, zVeil() + 4) } :: Nil
            else Nil;
            text(atlas, World.menuLabel(item, w), 178.0, y, color, zVeil() + 4) :: cursor
        });
        let dim = { at = { x = 0.0, y = 0.0 },
                    item = Render.box({ x = World.width(), y = World.height() },
                        ThemeDoc.resolver(w#theme, "soilDark"), zVeil() - 1)
                        |> Render.fade(0.25f32) };
        let ribbon = { at = { x = o#x + 12.0, y = o#y - 4.0 },
                       item = Render.box({ x = 8.0, y = 22.0 }, w#theme#warning, zVeil() + 3)
                           |> Render.rounded(1.0) };
        dim :: ribbon :: paperPanel(o, size, w, zVeil())
            |> List.append(TextDraw.centered({ text = w#doc#menuTitle, atlas = atlas, size = 12.0,
                color = ink, z = zVeil() + 3, centerX = World.width() / 2.0, y = 94.0 }) :: Nil)
            |> List.append(summary)
            |> List.append(divider :: Nil)
            |> List.append(entries)

    /// 古紙のパネル。角丸の紙面、インクの外罫と内罫、下辺の落ち影で「図鑑の紙」を作る。
    def paperPanel(at: Vec2.Vec2, size: Vec2.Vec2, w: World.World, z: Int32): List[Render.PlacedItem] =
        let inset = 3.0;
        let ink = w#theme#ink;
        let rule = (rx, ry, rw, rh) ->
            { at = { x = rx, y = ry }, item = Render.box({ x = rw, y = rh }, ink, z + 1)
                |> Render.fade(0.3f32) };
           { at = { x = at#x + 2.0, y = at#y + 3.0 },
             item = Render.box(size, ThemeDoc.resolver(w#theme, "soilDark"), z - 1)
                |> Render.rounded(3.0) |> Render.fade(0.25f32) }
        :: { at = at, item = Render.box(size, w#theme#paper, z)
                |> Render.rounded(3.0) |> Render.fade(0.96f32)
                |> Render.outlineA({ color = ink, alpha = 0.6f32, width = 1.0 }) }
        :: rule(at#x + inset, at#y + inset, size#x - inset * 2.0, 1.0)
        :: rule(at#x + inset, at#y + size#y - inset - 1.0, size#x - inset * 2.0, 1.0)
        :: rule(at#x + inset, at#y + inset, 1.0, size#y - inset * 2.0)
        :: rule(at#x + size#x - inset - 1.0, at#y + inset, 1.0, size#y - inset * 2.0)
        :: Nil

    /// 指定位置にHUD用の文字列を描く。
    def text(atlas: FontAtlas, value: String, x: Float64, y: Float64, color: Color, z: Int32): Render.PlacedItem =
        { at = { x = x, y = y }, item = Render.textTinted(value, atlas, 9.0, color, z) }

    /// グリッド座標をタイル左上の画面座標へ変換する。
    def topLeft(cell: Grid.Cell): Vec2.Vec2 =
        { x = Int32.toFloat64(cell#x) * World.tileSize(),
          y = Int32.toFloat64(cell#y) * World.tileSize() }
}

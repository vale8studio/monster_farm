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
    /// 引き抜いたあとは畑ごと穴の底へ切り替わる（ViewBattle）。確認だけは畑の上で
    /// 起きるので、農園の絵に紙のパネルを重ねて済ませる。
    pub def frame(ctx: App.ViewCtx, w: World.World): List[Render.PlacedItem] =
        match w#phase {
            case World.Phase.Battle => ViewBattle.frame(ctx#atlas, w)
            case World.Phase.Result => ViewBattle.frame(ctx#atlas, w)
            case _                  => farmFrame(ctx, w)
        }

    /// 農園を映す1フレーム分の描画要素を作る。
    def farmFrame(ctx: App.ViewCtx, w: World.World): List[Render.PlacedItem] =
        background(w)
            |> List.append(ViewField.ground(w))
            |> List.append(targetMarker(w))
            |> List.append(ViewProps.props(w))
            |> List.append(ViewProps.tallies(ctx#atlas, w))
            |> List.append(Fx.drawAll(w#t, w#bursts))
            |> List.append(motes(w))
            |> List.append(hud(ctx#atlas, w))
            |> List.append(wakeVeil(w))
            |> List.append(overlay(ctx#atlas, w))
            |> List.append(keyStrip(ctx#atlas, w))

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
    /// 表紙と店では畑の操作ヒントが嘘になるので出さない。
    def hud(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        match w#phase {
            case World.Phase.Title    => Nil
            case World.Phase.ShopMenu => Nil
            case World.Phase.Shop     => Nil
            case World.Phase.Ledger   => Nil
            case World.Phase.Escape   => Nil
            case World.Phase.Settings => Nil
            case _                    => tab(atlas, w) |> List.append(caption(atlas, w))
        }

    /// 場面ごとのキーの案内。位置は場面が変わっても動かさないので、
    /// 迷ったら常に画面の一番下を見れば済む。役割の呼び名は Doc が持ち、
    /// キーの名はいまの割り当てから組み立てる — 設定で替えても嘘にならない。
    pub def keyStrip(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let hint = (role, label) ->
            "${ControlsDoc.labelOf(ControlsDoc.nameOf(World.keyFor(role, w)))}：${label}";
        let settings = "${ControlsDoc.labelOf(ControlsDoc.nameOf(ControlsDoc.settingsKey()))}"
            + "：${w#controlsDoc#text#title}";
        let text = w#controlsDoc#text;
        let move = "${w#doc#keysMove}：${text#move}";
        let line = match w#phase {
            case World.Phase.Title    => "${hint("decide", w#doc#keysStart)}　${settings}"
            case World.Phase.Play     =>
                "${hint("act", w#doc#keysWork)}　${hint("book", text#book)}　${move}　${settings}"
            case World.Phase.Menu     =>
                "${move}　${hint("decide", text#decide)}　${hint("cancel", text#cancel)}　${settings}"
            case World.Phase.Settings =>
                "${move}　${hint("decide", w#doc#keysAssign)}　${hint("cancel", text#close)}"
            case World.Phase.Result   => hint("decide", w#doc#keysNext)
            case World.Phase.Escape   => hint("decide", w#doc#keysNext)
            case _                    =>
                "${move}　${hint("decide", text#decide)}　${hint("cancel", text#cancel)}　${settings}"
        };
        { at = { x = 0.0, y = 284.0 },
          item = Render.box({ x = World.width(), y = 16.0 },
              ThemeDoc.resolver(w#theme, "soilDark"), zVeil() + 8) |> Render.fade(0.55f32) }
        :: TextDraw.centered({ text = line, atlas = atlas, size = 7.0,
               color = w#theme#paper, z = zVeil() + 9,
               centerX = World.width() / 2.0, y = 288.0 })
        :: Nil

    /// 右上の手帳タブ。上から アイコン + 数字の段 / 所持金の段 / 体力の目盛りの段。
    /// 所持金は体力バーのすぐ上に置き、畑にいる間ずっと読めるようにする。
    def tab(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let o = { x = 302.0, y = 6.0 };
        let size = { x = 172.0, y = 44.0 };
        let ratio = Num.clamp01(Int32.toFloat64(w#stamina) / Int32.toFloat64(Int32.max(1, w#doc#maxStamina)));
        let ready = World.readyCount(w);
        let readyColor = if (ready > 0) w#theme#warning else w#theme#ink;
        let icon = (name, x) -> PxSprite.draw(w#sprites, name, "idle",
            { x = x, y = if (name == "icon_coin") o#y + 20.0 else o#y + 7.0 },
            false, 1, key -> ThemeDoc.resolver(w#theme, key), zText());
        let barAt = { x = o#x + 10.0, y = o#y + 34.0 };
        let barW = size#x - 20.0;
        paperPanel(o, size, w, zHud())
            |> List.append(icon("icon_day", o#x + 12.0))
            |> List.append(text(atlas, Int32.toString(w#day), o#x + 23.0, o#y + 7.0, w#theme#ink, zText()) :: Nil)
            |> List.append(icon("icon_seed", o#x + 66.0))
            |> List.append(text(atlas, Int32.toString(World.seedsOf(w#seedChoice, w)),
                o#x + 77.0, o#y + 7.0, w#theme#ink, zText()) :: Nil)
            |> List.append(icon("icon_root", o#x + 114.0))
            |> List.append(text(atlas,
                "${Int32.toString(ready)}/${Int32.toString(w#doc#goalReady)}",
                o#x + 125.0, o#y + 7.0, readyColor, zText()) :: Nil)
            |> List.append(icon("icon_coin", o#x + 12.0))
            |> List.append(text(atlas, "${Int32.toString(w#gold)} G",
                o#x + 23.0, o#y + 20.0, w#theme#ink, zText()) :: Nil)
            |> List.append(
                   { at = barAt, item = Render.box({ x = barW, y = 4.0 },
                       ThemeDoc.resolver(w#theme, "paperDark"), zText()) |> Render.rounded(1.0) }
                :: { at = barAt, item = Render.box({ x = barW * ratio, y = 4.0 },
                       ThemeDoc.resolver(w#theme, "leafDark"), zText() + 1) |> Render.rounded(1.0) }
                :: Nil)

    /// 下の図版キャプション。行動の結果文が数秒残り、そのあとは正面の区画への
    /// 操作ヒント（毎フレーム World.hintFor から導く）に戻る。
    def caption(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let o = { x = 96.0, y = 256.0 };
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

    /// 表紙、農園メニュー、引き抜く前の確認を農園の絵の上へ重ねる。
    def overlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        match w#phase {
            case World.Phase.Title   => titleOverlay(atlas, w)
            case World.Phase.Menu    => menuOverlay(atlas, w)
            case World.Phase.Confirm  => confirmOverlay(atlas, w)
            case World.Phase.ShopMenu => ViewShop.menuOverlay(atlas, w, zVeil())
            case World.Phase.Shop     => ViewShop.shelfOverlay(atlas, w, zVeil())
            case World.Phase.Ledger   => ViewNight.ledger(atlas, w, zVeil())
            case World.Phase.Escape   => ViewNight.escape(atlas, w, zVeil())
            case World.Phase.Settings => ViewSettings.frame(atlas, w, zVeil())
            case _                    => Nil
        }

    /// 引き抜く前の確認。相手の強さと残り体力を先に見せてから選ばせるので、
    /// 「知らずに事故った」が起きない。戦う選択肢は常に一番上に置く。
    def confirmOverlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let o = { x = 116.0, y = 88.0 };
        let size = { x = 248.0, y = 124.0 };
        let ink = w#theme#ink;
        let species = World.currentSetup(w)#species;
        let prompt = w#battleDoc#prompt;
        let known = World.mastered(species#id, w);
        // 覚えた相手には強さの目安を出さない。読むべきは「戦わずに済む」ことだけ。
        let rows =
            if (known)
                (prompt#masteredNote, ThemeDoc.resolver(w#theme, "leafDark"))
                    :: ("${Int32.toString(w#battleDoc#rules#masteredCost)} "
                            + prompt#masteredCost, ink)
                    :: Nil
            else
                   ("${prompt#strength}　Lv.${Int32.toString(species#level)}", ink)
                :: ("${prompt#stamina}　"
                        + "${Int32.toString(w#stamina)}/${Int32.toString(w#doc#maxStamina)}", ink)
                :: Nil;
        let choices = World.confirmChoices(w) |> List.zipWithIndex |> List.flatMap(entry -> {
            let (index, label) = entry;
            let y = o#y + 68.0 + Int32.toFloat64(index) * 17.0;
            let chosen = index == w#cursor;
            let caret = if (chosen)
                ViewPaper.caret({ x = o#x + 16.0, y = y + 1.0 }, w#theme#warning, zVeil() + 4) :: Nil
            else Nil;
            ViewPaper.text(atlas, label, { x = o#x + 28.0, y = y },
                    if (chosen) w#theme#warning else ink, zVeil() + 4) :: caret
        });
        dimVeil(w) :: ViewPaper.panel(o, size, w#theme, zVeil())
            |> List.append(TextDraw.centered({
                text = "${species#name}${if (known) prompt#masteredAsk else prompt#ask}",
                atlas = atlas,
                size = 11.0, color = ink, z = zVeil() + 3,
                centerX = World.width() / 2.0, y = o#y + 14.0 }) :: Nil)
            |> List.append(rows |> List.zipWithIndex |> List.map(entry -> {
                let (index, row) = entry;
                let (line, color) = row;
                ViewPaper.text(atlas, line,
                    { x = o#x + 18.0, y = o#y + 36.0 + Int32.toFloat64(index) * 14.0 },
                    color, zVeil() + 4)
            }))
            |> List.append(choices)

    /// 背面の農園を沈める覆い。手前の紙を読みやすくする。
    pub def dimVeil(w: World.World): Render.PlacedItem =
        { at = { x = 0.0, y = 0.0 },
          item = Render.box({ x = World.width(), y = World.height() },
              ThemeDoc.resolver(w#theme, "soilDark"), zVeil() - 1)
              |> Render.fade(0.25f32) }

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
        // 図版は罫線の下、紙の左半分に置く。題名と重ならない場所を絵の側に空ける。
        let plate = PxSprite.draw(w#sprites,
            MandrakeDoc.first(w#mandrakeDoc)#art#battle, "idle",
            { x = o#x + 22.0, y = o#y + 58.0 }, false, 2,
            key -> ThemeDoc.resolver(w#theme, key), zVeil() + 2);
        paperPanel(o, size, w, zVeil())
            |> List.append(corners)
            |> List.append(TextDraw.centered({ text = w#doc#title, atlas = atlas, size = 24.0,
                color = ink, z = zVeil() + 2, centerX = World.width() / 2.0, y = o#y + 16.0 }) :: Nil)
            |> List.append(
                { at = { x = o#x + 20.0, y = o#y + 46.0 },
                  item = Render.box({ x = size#x - 40.0, y = 1.0 }, ink, zVeil() + 2)
                    |> Render.fade(0.4f32) } :: Nil)
            |> List.append(plate)
            |> List.append(TextDraw.centered({ text = w#doc#subtitle, atlas = atlas, size = 10.0,
                color = ThemeDoc.resolver(w#theme, "leafDark"), z = zVeil() + 2,
                centerX = o#x + 200.0, y = o#y + 96.0 }) :: Nil)
            |> List.append(
                { at = { x = o#x + 128.0, y = o#y + 112.0 },
                  item = Render.box({ x = 144.0, y = 1.0 }, ink, zVeil() + 2)
                    |> Render.fade(0.35f32) } :: Nil)


    /// 農園手帳。図鑑と同じ紙板の文法に、栞リボン・今日のサマリー・三角カーソルを添える。
    /// 紙の高さはサマリーと項目の数から導く — 項目を増やしても字が紙からはみ出さない。
    def menuOverlay(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let o = { x = 151.0, y = 60.0 };
        let ink = w#theme#ink;
        let summaryRows = (w#doc#summarySeeds,
                "${World.chosen(w)#name} ×${Int32.toString(World.seedsOf(w#seedChoice, w))}")
            :: (w#doc#summaryWatered, Int32.toString(World.wateredCount(w)))
            :: (w#doc#summaryReady,
                "${Int32.toString(World.readyCount(w))}/${Int32.toString(w#doc#goalReady)}")
            :: (w#battleDoc#fieldText#summaryHarvest, Int32.toString(w#harvested))
            :: (w#battleDoc#fieldText#summaryGold, "${Int32.toString(w#gold)} G")
            :: Nil;
        let items = World.menuItems();
        let summaryTop = o#y + 31.0;
        let dividerY = summaryTop + Int32.toFloat64(List.length(summaryRows)) * 12.0 + 6.0;
        let entriesTop = dividerY + 8.0;
        let size = { x = 178.0,
                     y = entriesTop + Int32.toFloat64(List.length(items)) * 16.0 + 6.0 - o#y };
        let summary = summaryRows |> List.zipWithIndex |> List.map(entry -> {
            let (index, row) = entry;
            let (label, value) = row;
            text(atlas, "${label}：${value}", o#x + 17.0,
                summaryTop + Int32.toFloat64(index) * 12.0, ink, zVeil() + 4)
        });
        let divider = { at = { x = o#x + 14.0, y = dividerY },
                        item = Render.box({ x = size#x - 28.0, y = 1.0 }, ink, zVeil() + 3)
                            |> Render.fade(0.35f32) };
        let entries = items |> List.zipWithIndex |> List.flatMap(entry -> {
            let (index, item) = entry;
            let y = entriesTop + Int32.toFloat64(index) * 16.0;
            let chosen = index == w#cursor;
            let caret = if (chosen)
                ViewPaper.caret({ x = o#x + 15.0, y = y + 1.0 }, w#theme#warning, zVeil() + 4) :: Nil
            else Nil;
            text(atlas, World.menuLabel(item, w), o#x + 27.0, y,
                    if (chosen) w#theme#warning else ink, zVeil() + 4) :: caret
        });
        let ribbon = { at = { x = o#x + 12.0, y = o#y - 4.0 },
                       item = Render.box({ x = 8.0, y = 22.0 }, w#theme#warning, zVeil() + 3)
                           |> Render.rounded(1.0) };
        dimVeil(w) :: ribbon :: ViewPaper.panel(o, size, w#theme, zVeil())
            |> List.append(TextDraw.centered({ text = w#doc#menuTitle, atlas = atlas, size = 12.0,
                color = ink, z = zVeil() + 3, centerX = World.width() / 2.0,
                y = o#y + 13.0 }) :: Nil)
            |> List.append(summary)
            |> List.append(divider :: Nil)
            |> List.append(entries)

    /// 古紙のパネル。中身は ViewPaper と共通で、穴の底の戦闘画面と同じ紙になる。
    def paperPanel(at: Vec2.Vec2, size: Vec2.Vec2, w: World.World,
                   z: Int32): List[Render.PlacedItem] =
        ViewPaper.panel(at, size, w#theme, z)

    /// 指定位置にHUD用の文字列を描く。
    def text(atlas: FontAtlas, value: String, x: Float64, y: Float64, color: Color,
             z: Int32): Render.PlacedItem =
        ViewPaper.text(atlas, value, { x = x, y = y }, color, z)

    /// グリッド座標をタイル左上の画面座標へ変換する。
    def topLeft(cell: Grid.Cell): Vec2.Vec2 =
        { x = Int32.toFloat64(cell#x) * World.tileSize(),
          y = Int32.toFloat64(cell#y) * World.tileSize() }
}

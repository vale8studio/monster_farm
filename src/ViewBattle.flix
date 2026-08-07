// 引き抜いた穴の底を描く。畑の続きであることを見せたいので暗い土中にはせず、
// 上端に地表の草と日なたを残した明るい穴にする（画風は AGENTS.local.md）。
// 層は 奥=土の断面 / 主役=マンドレイクと主人公 / 手前=紙のパネルと落ちる土くず。
mod ViewBattle {

    /// 土の断面を塗る描画順を返す。
    def zPit(): Int32 = 0

    /// 穴のふちと地層を描く描画順を返す。
    def zWall(): Int32 = 4

    /// マンドレイクと主人公を描く描画順を返す。
    def zActor(): Int32 = 12

    /// 落ちる土くずを描く描画順を返す。主役より手前、紙より奥。
    def zDust(): Int32 = 20

    /// 紙のパネルを描く描画順を返す。
    def zPanel(): Int32 = 30

    /// 紙の上の文字を描く描画順を返す。
    def zPaperText(): Int32 = 34

    /// 地表（草と日なた）の高さを返す。ここから下が穴の壁になる。
    def surfaceY(): Float64 = 34.0

    /// 戦闘と結果の 1 フレーム分の全描画要素を作る。
    /// 決着のあとは穴に人も株も残さない。土だけになった穴の上で数字を読む画面にする。
    pub def frame(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let actors = if (w#phase == World.Phase.Result) Nil
            else hero(w) |> List.append(enemy(w));
        pit(w)
            |> List.append(actors)
            |> List.append(dust(w))
            |> List.append(panels(atlas, w))
            |> List.append(View.keyStrip(atlas, w))

    // ── 穴 ──

    /// 穴の底。上ほど明るい土の断面に地層の縞を薄く重ね、上端に地表の草を残す。
    def pit(w: World.World): List[Render.PlacedItem] =
        let wall = { x = World.width(), y = World.height() - surfaceY() };
           { at = { x = 0.0, y = surfaceY() },
             item = Render.vgrad(wall,
                 { top = ThemeDoc.resolver(w#theme, "soilLight"),
                   bottom = ThemeDoc.resolver(w#theme, "soilDark") }, zPit()) }
        :: { at = { x = 0.0, y = surfaceY() },
             item = Render.box(wall, ThemeDoc.resolver(w#theme, "soilDark"), zWall())
                 |> Render.striped({ color = ThemeDoc.resolver(w#theme, "soil"),
                                     alpha = 0.5f32, width = 3.0, period = 11.0, dir = 0 })
                 |> Render.fade(0.22f32) }
        :: { at = { x = 0.0, y = 0.0 },
             item = Render.vgrad({ x = World.width(), y = surfaceY() },
                 { top = ThemeDoc.resolver(w#theme, "leaf"),
                   bottom = ThemeDoc.resolver(w#theme, "leafDark") }, zPit()) }
        :: { at = { x = 0.0, y = surfaceY() - 3.0 },
             item = Render.box({ x = World.width(), y = 3.0 },
                 ThemeDoc.resolver(w#theme, "ink"), zWall()) |> Render.fade(0.35f32) }
        :: Nil

    /// 落ちてくる土くず。位置は時刻から決めるので、何度焼いても同じ絵になる。
    def dust(w: World.World): List[Render.PlacedItem] =
        Fx.derive(14, w#t, (_i, rand, t) -> {
            let fall = Num.wrapTo(1.0, rand(0) + t * (0.06 + rand(1) * 0.1));
            Render.circleAt(
                { x = rand(2) * World.width(),
                  y = surfaceY() + fall * (World.height() - surfaceY()) },
                0.6 + rand(3) * 0.8, ThemeDoc.resolver(w#theme, "soilLight"), zDust())
                |> Render.overItem(Render.fade(
                    Float64.truncateToFloat32(0.5 * (1.0 - fall))))
        })

    // ── 主役 ──

    /// 相手のマンドレイク。土から出た株が息づき、足元に落ち影が付く。
    /// ひるんでいる間は前のめりに傾けて、手が出せないことを絵でも見せる。
    def enemy(w: World.World): List[Render.PlacedItem] =
        let base = { x = 372.0, y = 206.0 };
        let breath = Sway.wave(w#t, 0.0, 0.7);
        let stunned = w#battle |> Option.map(state -> state#heroStun <= 0 and state#enemyStun > 0)
            |> Option.getWithDefault(false);
        let lean = if (stunned) 0.06 else breath * 0.012;
        groundShadow(base, 30.0, w)
            :: Render.turnedAll(lean, base,
                ViewProps.spriteAt(w, { name = World.currentSetup(w)#species#art#battle,
                    frame = "idle",
                    center = { x = base#x, y = base#y - 44.0 + breath * 1.5 },
                    flipX = false, scale = 2, z = zActor(), fallback = w#theme#leaf }))

    /// 主人公。相手と向き合って穴の底に立つ。畑と同じ横向きの絵を使うので、
    /// 戦闘用の絵を別に描かなくても向きが通じる。
    def hero(w: World.World): List[Render.PlacedItem] =
        let base = { x = 252.0, y = 214.0 };
        let box = World.heroBox(w);
        groundShadow(base, box#x, w)
            :: ViewProps.spriteAt(w, { name = "hero", frame = "side",
                center = { x = base#x, y = base#y - box#y },
                flipX = false, scale = 2, z = zActor(), fallback = w#theme#accent })

    /// 足元の接地影。主役が土の面から浮いて見えないように敷く。
    def groundShadow(base: Vec2.Vec2, width: Float64, w: World.World): Render.PlacedItem =
        { at = { x = base#x - width / 2.0, y = base#y - 4.0 },
          item = Render.ellipse({ x = width / 2.0, y = 4.0 },
              ThemeDoc.resolver(w#theme, "soilDark"), zActor() - 1)
           |> Render.fade(0.45f32) }

    // ── 紙のパネル ──

    /// 場面に応じた紙のパネル一式を返す。
    def panels(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        match w#phase {
            case World.Phase.Result => resultPanel(atlas, w)
            case _                  =>
                enemyPanel(atlas, w)
                    |> List.append(logPanel(atlas, w))
                    |> List.append(commandPanel(atlas, w))
                    |> List.append(heroPanel(atlas, w))
        }

    /// 相手の名前と残り体力。
    def enemyPanel(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let at = { x = 14.0, y = 12.0 };
        let size = { x = 200.0, y = 44.0 };
        let ratio = w#battle
            |> Option.map(state -> Int32.toFloat64(state#enemyHp)
                / Int32.toFloat64(Int32.max(1, World.currentSetup(w)#species#hp)))
            |> Option.getWithDefault(0.0);
        ViewPaper.panel(at, size, w#theme, zPanel())
            |> List.append(ViewPaper.text(atlas, World.currentSetup(w)#species#name,
                { x = at#x + 12.0, y = at#y + 10.0 }, w#theme#ink, zPaperText()) :: Nil)
            |> List.append(ViewPaper.gauge({ x = at#x + 12.0, y = at#y + 28.0 },
                { x = size#x - 24.0, y = 5.0 }, ratio, w#theme#warning, w#theme, zPaperText()))

    /// 直前のターンに起きたことの文。
    def logPanel(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let at = { x = 14.0, y = 64.0 };
        let size = { x = 200.0, y = 38.0 };
        let line = w#battle |> Option.map(state -> state#line)
            |> Option.getWithDefault(w#battleDoc#screen#opening);
        ViewPaper.panel(at, size, w#theme, zPanel())
            |> List.append(
                // RichText は「幅で行に折る」を持っている。詳細は engine の docs/module-index.md。
                RichText.wrapLinesBy(ch -> TextDraw.width(Char.toString(ch), atlas, 9.0),
                        size#x - 24.0, RichText.plain(line) :: Nil)
                    |> List.zipWithIndex
                    |> List.map(entry -> {
                        let (index, spans) = entry;
                        ViewPaper.text(atlas, RichText.plainText(spans),
                            { x = at#x + 12.0, y = at#y + 9.0 + Int32.toFloat64(index) * 12.0 },
                            w#theme#ink, zPaperText())
                    }))

    /// 三すくみの 3 手と手仕舞い。選択中の行に赤いカーソルが付く。
    def commandPanel(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let at = { x = 14.0, y = 110.0 };
        let size = { x = 200.0, y = 108.0 };
        ViewPaper.panel(at, size, w#theme, zPanel())
            |> List.append(ViewPaper.text(atlas, w#battleDoc#screen#title,
                { x = at#x + 12.0, y = at#y + 9.0 }, w#theme#ink, zPaperText()) :: Nil)
            |> List.append(Battle.commands() |> List.zipWithIndex |> List.flatMap(entry -> {
                let (index, command) = entry;
                let y = at#y + 28.0 + Int32.toFloat64(index) * 18.0;
                let chosen = index == w#cursor;
                let color = if (chosen) w#theme#warning else w#theme#ink;
                let caret = if (chosen)
                    ViewPaper.caret({ x = at#x + 10.0, y = y + 1.0 },
                        w#theme#warning, zPaperText()) :: Nil
                else Nil;
                ViewPaper.text(atlas, Battle.commandLabel(command, w#battleDoc),
                        { x = at#x + 22.0, y = y }, color, zPaperText())
                    :: ViewPaper.text(atlas, Battle.commandCost(command, w#battleDoc),
                        { x = at#x + 96.0, y = y },
                        ThemeDoc.resolver(w#theme, "leafDark"), zPaperText())
                    :: caret
            }))

    /// こちらの体力と操作案内。体力は畑と共通のゲージなので、畑仕事で減らした
    /// ぶんがそのままここに出る。
    def heroPanel(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let at = { x = 14.0, y = 236.0 };
        let size = { x = 452.0, y = 30.0 };
        let ratio = Int32.toFloat64(w#stamina)
            / Int32.toFloat64(Int32.max(1, w#doc#maxStamina));
        ViewPaper.panel(at, size, w#theme, zPanel())
            |> List.append(
                   ViewPaper.text(atlas, w#battleDoc#screen#playerLabel,
                       { x = at#x + 12.0, y = at#y + 10.0 }, w#theme#ink, zPaperText())
                :: ViewPaper.text(atlas,
                       "${Int32.toString(w#stamina)}/${Int32.toString(w#doc#maxStamina)}",
                       { x = at#x + 56.0, y = at#y + 10.0 }, w#theme#ink, zPaperText())
                :: Nil)
            |> List.append(ViewPaper.gauge({ x = at#x + 130.0, y = at#y + 12.0 },
                { x = size#x - 148.0, y = 6.0 }, ratio,
                ThemeDoc.resolver(w#theme, "leafDark"), w#theme, zPaperText()))

    /// 決着の知らせ。勝ちは満額、負けと逃げは 2 割が数字になって並ぶ。
    def resultPanel(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        let at = { x = 88.0, y = 84.0 };
        let size = { x = 304.0, y = 144.0 };
        let outcome = w#outcome |> Option.getWithDefault(Battle.Outcome.Fled);
        let lost = outcome == Battle.Outcome.Lost;
        let ending = w#battleDoc#ending;
        // 抜いたぶんはまだ金になっていない（出荷は夜の帳場）。だから「そうとう」で読ませる。
        let left = w#battle |> Option.map(state -> World.winsToMastery(state#speciesId, w))
            |> Option.getWithDefault(0);
        let mastery = if (outcome == Battle.Outcome.Won and left > 0)
            "あと ${Int32.toString(left)}しょう ${ending#toMastery}"
        else "";
        let rows =
               (Battle.outcomeMessage(outcome, w#battleDoc), w#theme#ink)
            :: ("${Battle.rewardLabel(outcome, w#battleDoc)}　"
                    + "${Int32.toString(w#lastReward)} G ${ending#worth}",
                if (lost) w#theme#warning else ThemeDoc.resolver(w#theme, "leafDark"))
            :: (mastery, w#theme#warning)
            :: (if (lost) ending#wake else "", w#theme#ink)
            :: Nil;
        ViewPaper.panel(at, size, w#theme, zPanel())
            |> List.append(rows
                |> List.filter(row -> { let (line, _) = row; not String.isEmpty(line) })
                |> List.zipWithIndex |> List.map(entry -> {
                let (index, row) = entry;
                let (line, color) = row;
                ViewPaper.text(atlas, line,
                    { x = at#x + 18.0, y = at#y + 18.0 + Int32.toFloat64(index) * 22.0 },
                    color, zPaperText())
            }))
}

// 地面のレイヤーを描く: 踏み固めた小道、草株の散布、畑床（区画・畝・湿り）。
// 立ち物（納屋・作物・人物）は View / ViewProps 側。ここは z の低い「床」だけを持つ。
mod ViewField {

    /// 草株を描く描画順を返す。小道より奥にして、道の上に草が生えないようにする。
    def zTuft(): Int32 = 2

    /// 小道を描く描画順を返す。
    def zPath(): Int32 = 4

    /// 畑床（土・畝・湿り）を描く描画順の基準を返す。
    def zBed(): Int32 = 6

    /// 地面の全レイヤー（小道・草株・畑床）を返す。
    pub def ground(w: World.World): List[Render.PlacedItem] =
        trail(w)
            |> List.append(tufts(w))
            |> List.append(bed(w))

    // ── 小道 ──

    /// 納屋の戸口から畑の南をまわって井戸へ続く、踏み固めた細い土の小道を描く。
    /// 折れ線の各区間を同色の四角形でつなぎ、角は同色の丸で埋めて折れ目を消す。
    /// 折れ点は手で置いた曲線（絵の形）— 間取り Doc で納屋や井戸を大きく動かしたら
    /// ここの点列も合わせて直す。
    def trail(w: World.World): List[Render.PlacedItem] =
        let earth = Color.warm(ThemeDoc.lighten(w#theme#soil, 0.30), 0.05);
        let worn = Color.warm(ThemeDoc.lighten(w#theme#soil, 0.40), 0.07);
        let pts = { x = 92.0, y = 96.0 } :: { x = 130.0, y = 130.0 }
            :: { x = 168.0, y = 166.0 } :: { x = 212.0, y = 196.0 }
            :: { x = 284.0, y = 198.0 } :: { x = 340.0, y = 168.0 }
            :: { x = 378.0, y = 136.0 } :: Nil;
        let base = segments(pts) |> List.map(seg -> {
            let (a, b) = seg;
            quad(a, b, 9.0, earth, zPath())
        });
        let joints = pts |> List.map(p ->
            Render.circleAt(p, 4.5, earth, zPath()));
        let core = segments(pts) |> List.map(seg -> {
            let (a, b) = seg;
            quad(a, b, 3.5, worn, zPath() + 1)
        });
        base |> List.append(joints) |> List.append(core)

    /// 折れ線の点列を隣り合う 2 点の区間リストへ変換する。
    def segments(pts: List[Vec2.Vec2]): List[(Vec2.Vec2, Vec2.Vec2)] =
        match pts {
            case a :: b :: rest => (a, b) :: segments(b :: rest)
            case _              => Nil
        }

    /// 2 点を結ぶ幅つきの四角形を 1 枚置く。
    def quad(a: Vec2.Vec2, b: Vec2.Vec2, width: Float64, color: Color, z: Int32): Render.PlacedItem =
        let dx = b#x - a#x;
        let dy = b#y - a#y;
        let len = Float64.max(0.001, Vec2.sqrt(dx * dx + dy * dy));
        let nx = 0.0 - dy / len * width / 2.0;
        let ny = dx / len * width / 2.0;
        { at = a,
          item = Render.polygon(
              { x = nx, y = ny } :: { x = dx + nx, y = dy + ny }
                :: { x = dx - nx, y = dy - ny } :: { x = 0.0 - nx, y = 0.0 - ny } :: Nil,
              color, z) }

    // ── 草株 ──

    /// 画面全域に草株・野花・小石を決定的に撒く。同じセルは常に同じ株を返すので
    /// 焼き直しても配置は変わらない（Scatter は engine の docs/module-index.md 参照）。
    def tufts(w: World.World): List[Render.PlacedItem] =
        let visible = { position = { x = 0.0, y = 0.0 },
                        size = { x = World.width(), y = World.height() } };
        Scatter.field(visible, { cell = 32.0, salt = 11 }, (cell, rand) -> {
            let x = Int32.toFloat64(cell#col) * 32.0 + rand(0) * 26.0 + 3.0;
            let y = Int32.toFloat64(cell#row) * 32.0 + rand(1) * 26.0 + 3.0;
            let sway = Sway.wave(w#t, rand(2) * 6.0, 0.5) * 0.03;
            if (rand(3) < 0.42)
                blades(w, { x = x, y = y }, sway, rand)
            else if (rand(3) > 0.94)
                flower(w, { x = x, y = y }) :: Nil
            else if (rand(4) > 0.86)
                pebble(w, { x = x, y = y }, rand) :: Nil
            else Nil
        })

    /// 1 株ぶんの草の葉 2〜3 枚を、先端をわずかに揺らしながら描く。
    def blades(w: World.World, c: Vec2.Vec2, sway: Float64, rand: Int32 -> Float64): List[Render.PlacedItem] =
        let dark = ThemeDoc.resolver(w#theme, "leafDark");
        let leaf = w#theme#leaf;
        let third = if (rand(5) > 0.5)
            { at = { x = c#x - 0.5, y = c#y - 4.5 },
              item = Render.ellipse({ x = 1.0, y = 2.2 }, dark, zTuft())
                |> Render.turned(0.01 + sway) |> Render.fade(0.75f32) } :: Nil
        else Nil;
           { at = { x = c#x - 2.5, y = c#y - 3.0 },
             item = Render.ellipse({ x = 1.2, y = 2.8 }, dark, zTuft())
                |> Render.turned(-0.05 + sway) |> Render.fade(0.85f32) }
        :: { at = { x = c#x + 0.8, y = c#y - 3.6 },
             item = Render.ellipse({ x = 1.1, y = 3.0 }, leaf, zTuft())
                |> Render.turned(0.045 + sway) |> Render.fade(0.8f32) }
        :: third

    /// 草地に紛れる小さな白い野花を 1 輪描く。
    def flower(w: World.World, c: Vec2.Vec2): Render.PlacedItem =
        Render.starAt(c, 5, { outer = 1.9, inner = 0.8 },
            w#theme#paper, zTuft() + 1)

    /// 土くれや小石を 1 粒描く。小道より手前に置き、道の上にも粒が乗るようにする。
    def pebble(w: World.World, c: Vec2.Vec2, rand: Int32 -> Float64): Render.PlacedItem =
        { at = c,
          item = Render.ellipse({ x = 1.1 + rand(6), y = 0.8 },
              ThemeDoc.resolver(w#theme, "stone"), zPath() + 2)
            |> Render.fade(0.35f32) }

    // ── 畑床 ──

    /// 畑全体の床を描く: 踏んだ跡ほどの淡い下地、四辺の低い縁板、四隅の杭、各区画の土。
    /// 置き場は「いま耕せる範囲」から導く — 店で畑を広げると囲いも一緒に広がる。
    def bed(w: World.World): List[Render.PlacedItem] =
        match World.fieldBounds(w) {
            case None    => Nil
            case Some(b) => {
                let o = { x = Int32.toFloat64(b#minX) * World.tileSize() - 8.0,
                          y = Int32.toFloat64(b#minY) * World.tileSize() - 8.0 };
                let sx = Int32.toFloat64(b#maxX - b#minX + 1) * World.tileSize() + 16.0;
                let sy = Int32.toFloat64(b#maxY - b#minY + 1) * World.tileSize() + 16.0;
                let wood = ThemeDoc.resolver(w#theme, "wood");
                let woodDark = ThemeDoc.resolver(w#theme, "woodDark");
                let ground0 = { at = o,
                    item = Render.box({ x = sx, y = sy }, ThemeDoc.darken(w#theme#bg, 0.10), zBed())
                        |> Render.rounded(4.0) |> Render.fade(0.22f32) };
                let boardH = { x = sx + 4.0, y = 3.0 };
                let boardV = { x = 3.0, y = sy + 4.0 };
                let boards =
                       { at = { x = o#x - 2.0, y = o#y - 3.0 }, item = Render.box(boardH, wood, zBed() + 2) }
                    :: { at = { x = o#x - 2.0, y = o#y + sy }, item = Render.box(boardH, ThemeDoc.darken(wood, 0.12), zBed() + 2) }
                    :: { at = { x = o#x - 3.0, y = o#y - 2.0 }, item = Render.box(boardV, wood, zBed() + 2) }
                    :: { at = { x = o#x + sx, y = o#y - 2.0 }, item = Render.box(boardV, ThemeDoc.darken(wood, 0.08), zBed() + 2) }
                    :: Nil;
                let posts =
                    ({ x = o#x - 4.0, y = o#y - 5.0 } :: { x = o#x + sx, y = o#y - 5.0 }
                        :: { x = o#x - 4.0, y = o#y + sy - 2.0 } :: { x = o#x + sx, y = o#y + sy - 2.0 } :: Nil)
                    |> List.map(p -> { at = p,
                        item = Render.box({ x = 4.0, y = 7.0 }, woodDark, zBed() + 3)
                            |> Render.rounded(1.0) });
                ground0 :: List.append(boards, List.append(posts,
                    w#plots |> List.flatMap(p -> plotFloor(w, p))))
            }
        }

    /// 1 区画の床を成長状態に応じて描く。未開墾は草のまま、耕して初めて土が現れる。
    def plotFloor(w: World.World, p: World.Plot): List[Render.PlacedItem] =
        let at = { x = Int32.toFloat64(p#cell#x) * World.tileSize() + 1.0,
                   y = Int32.toFloat64(p#cell#y) * World.tileSize() + 1.0 };
        let inner = { x = 14.0, y = 14.0 };
        // 湿りは畑の状態を読む一番の手がかりなので、乾いた土とはっきり差を付ける。
        let wet = if (p#watered)
            { at = at,
              item = Render.box(inner, Color.cool(ThemeDoc.darken(w#theme#soil, 0.42), 0.3), zBed() + 4)
                |> Render.rounded(2.0) |> Render.fade(0.72f32) } :: Nil
        else Nil;
        match p#state {
            case World.PlotState.Wild => wildFloor(w, p, at, inner)
            case _                    => List.append(soilFloor(w, at, inner), wet)
        }

    /// 未開墾の区画: 面は塗らず、区画ごとに向きと数の違う雑草・小石だけを置く。
    def wildFloor(w: World.World, p: World.Plot, at: Vec2.Vec2, _inner: Vec2.Vec2): List[Render.PlacedItem] =
        let seed = p#cell#x * 31 + p#cell#y * 7;
        let dark = ThemeDoc.resolver(w#theme, "leafDark");
        let sway = Sway.wave(w#t, Hash01.at(seed, 2) * 5.0, 0.6) * 0.04;
        let weedAt = k -> {
            { x = at#x + 2.0 + Hash01.at(seed, k) * 10.0,
              y = at#y + 3.0 + Hash01.at(seed, k + 1) * 9.0 }
        };
        let second = if (Hash01.at(seed, 5) > 0.45)
            { at = weedAt(6),
              item = Render.ellipse({ x = 0.9, y = 1.8 }, w#theme#leaf, zBed() + 2)
                |> Render.turned(0.05 + sway) |> Render.fade(0.7f32) } :: Nil
        else Nil;
        let stone = if (Hash01.at(seed, 8) > 0.55)
            { at = { x = at#x + 10.0 - Hash01.at(seed, 3) * 6.0, y = at#y + 10.0 },
              item = Render.ellipse({ x = 1.2, y = 0.9 }, ThemeDoc.resolver(w#theme, "stone"), zBed() + 2)
                |> Render.fade(0.35f32) } :: Nil
        else Nil;
        { at = weedAt(0),
          item = Render.ellipse({ x = 1.1, y = 2.3 }, dark, zBed() + 2)
            |> Render.turned(sway - 0.04) |> Render.fade(0.75f32) }
            :: List.append(second, stone)

    /// 耕した区画: 温かい土の面に横の畝 3 本と上縁の日なたを重ねる。
    def soilFloor(w: World.World, at: Vec2.Vec2, inner: Vec2.Vec2): List[Render.PlacedItem] =
        let soilDark = ThemeDoc.resolver(w#theme, "soilDark");
        let furrow = y ->
            { at = { x = at#x + 1.0, y = at#y + y },
              item = Render.box({ x = 12.0, y = 1.5 }, soilDark, zBed() + 2)
                |> Render.fade(0.55f32) };
           { at = at, item = Render.box(inner, w#theme#soil, zBed() + 1)
                |> Render.rounded(2.0) }
        :: { at = { x = at#x + 1.0, y = at#y + 1.0 },
             item = Render.box({ x = 12.0, y = 1.0 }, ThemeDoc.resolver(w#theme, "soilLight"), zBed() + 2)
                |> Render.fade(0.6f32) }
        :: furrow(4.0) :: furrow(7.5) :: furrow(11.0) :: Nil
}

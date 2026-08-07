// 立ち物（納屋・井戸・柵・薬草・杭・作物・主人公）をドット絵で描き、
// 足元の高さで前後が決まる帯（Depth）に載せる。主人公が納屋や井戸の
// 後ろへ回ると隠れるのはこの帯の仕事（engine の docs/module-index.md 参照）。
mod ViewProps {

    /// 立ち物すべてを載せる前後の帯。画面 1 行 1 段、奥 12 〜 手前 31。
    /// 地面（ViewField の z0..10）より手前、粒（zAir）と HUD より奥に収める。
    def band(): Depth.Band =
        let rows = Num.floorInt(World.height() / World.tileSize());
        Depth.forRows({ back = 12, originY = 0.0,
                        rows = rows, tileSize = World.tileSize() })

    /// 収穫待ちの数字を描く描画順を返す。立ち物の帯より手前。
    def zTally(): Int32 = 40

    /// 立ち物の全描画要素を返す。
    pub def props(w: World.World): List[Render.PlacedItem] =
        barn(w)
            |> List.append(well(w))
            |> List.append(fences(w))
            |> List.append(herbs(w))
            |> List.append(fieldStake(w))
            |> List.append(crops(w))
            |> List.append(hero(w))

    /// マスの左上の画面座標を返す。
    def cellPx(cell: Grid.Cell): Vec2.Vec2 =
        { x = Int32.toFloat64(cell#x) * World.tileSize(),
          y = Int32.toFloat64(cell#y) * World.tileSize() }

    // ── 建物 ──

    /// 納屋。間取りの B マスの外接矩形に、64×40 の 1 枚絵を 2 倍で重ねる
    /// （マス目で刻まず、隠れは帯が作る。屋根は当たり判定の上へ張り出す）。
    def barn(w: World.World): List[Render.PlacedItem] =
        match MapDoc.boundsOf(w#map, "barn") {
            case None    => Nil
            case Some(b) => {
                let left = Int32.toFloat64(b#minX) * World.tileSize();
                let bottom = Int32.toFloat64(b#maxY + 1) * World.tileSize();
                let at = { x = left + 8.0, y = bottom - 80.0 };
                let shadow = { at = { x = at#x + 8.0, y = bottom - 6.0 },
                               item = Render.ellipse({ x = 60.0, y = 5.0 },
                                   ThemeDoc.resolver(w#theme, "soilDark"), 0)
                                |> Render.fade(0.25f32) };
                Depth.place(band(), bottom,
                    shadow :: PxSprite.draw(w#sprites, "barn", "idle", at, false, 2,
                        key -> ThemeDoc.resolver(w#theme, key), 1))
            }
        }

    /// 井戸。間取りの W マスの外接矩形の中央に 26×22 の 1 枚絵を 2 倍で置き、
    /// 水面に時折きらめきを走らせる。
    def well(w: World.World): List[Render.PlacedItem] =
        match MapDoc.boundsOf(w#map, "well") {
            case None    => Nil
            case Some(b) => {
                let left = Int32.toFloat64(b#minX) * World.tileSize();
                let width = Int32.toFloat64(b#maxX - b#minX + 1) * World.tileSize();
                let bottom = Int32.toFloat64(b#maxY + 1) * World.tileSize();
                let at = { x = left + (width - 52.0) / 2.0, y = bottom - 48.0 };
                let foot = at#y + 44.0;
                let shadow = { at = { x = at#x + 4.0, y = foot - 5.0 },
                               item = Render.ellipse({ x = 24.0, y = 4.0 },
                                   ThemeDoc.resolver(w#theme, "soilDark"), 0)
                                |> Render.fade(0.3f32) };
                let shineT = Sway.wave(w#t, 0.7, 0.35);
                let shine = if (shineT > 0.45)
                    { at = { x = at#x + 22.0 + shineT * 8.0, y = at#y + 33.0 },
                      item = Render.box({ x = 5.0, y = 2.0 }, w#theme#paper, 2)
                        |> Render.fade(Float64.truncateToFloat32((shineT - 0.45) * 0.9)) } :: Nil
                else Nil;
                Depth.place(band(), foot,
                    shadow :: List.append(PxSprite.draw(w#sprites, "well", "idle", at, false, 2,
                        key -> ThemeDoc.resolver(w#theme, key), 1), shine))
            }
        }

    // ── 柵 ──

    /// 間取りの f マスに柵を 1 区間ずつ敷く。マスを抜けば木戸（切れ目）になる。
    def fences(w: World.World): List[Render.PlacedItem] =
        MapDoc.cellsOf(w#map, "fence") |> List.flatMap(cell -> {
            let at = cellPx(cell);
            Depth.place(band(), at#y + 16.0,
                PxSprite.draw(w#sprites, "fence_seg", "idle",
                    { x = at#x, y = at#y + 4.0 }, false, 1,
                    key -> ThemeDoc.resolver(w#theme, key), 1))
        })

    // ── 薬草と杭 ──

    /// 間取りの h / H マスに薬草を生やす。役割名がそのままドット絵の名前になる。
    def herbs(w: World.World): List[Render.PlacedItem] =
        ("herb_red" :: "herb_pale" :: Nil) |> List.flatMap(name ->
            MapDoc.cellsOf(w#map, name) |> List.flatMap(cell -> {
                let at = cellPx(cell);
                herb(w, { x = at#x + 8.0, y = at#y + 14.0 }, name,
                    Int32.toFloat64(cell#x * 2 + cell#y))
            }))

    /// 薬草 1 株。根元を軸に葉先だけが揺れる。
    def herb(w: World.World, base: Vec2.Vec2, name: String, phase: Float64): List[Render.PlacedItem] =
        let lean = Sway.wave(w#t, phase, 0.55) * 0.02;
        let items = PxSprite.draw(w#sprites, name, "idle",
            { x = base#x - 4.0, y = base#y - 10.0 }, false, 1,
            key -> ThemeDoc.resolver(w#theme, key), 1);
        Depth.place(band(), base#y, Render.turnedAll(lean, base, items))

    /// 間取りの t マスに立つ図鑑ラベルの杭。
    def fieldStake(w: World.World): List[Render.PlacedItem] =
        MapDoc.cellsOf(w#map, "stake") |> List.flatMap(cell -> {
            let at = cellPx(cell);
            Depth.place(band(), at#y + 14.0,
                PxSprite.draw(w#sprites, "stake", "idle",
                    { x = at#x + 3.0, y = at#y + 1.0 }, false, 1,
                    key -> ThemeDoc.resolver(w#theme, key), 1))
        })

    // ── 作物 ──

    /// 16 区画の作物を成長段階のドット絵で描く。
    def crops(w: World.World): List[Render.PlacedItem] =
        w#plots |> List.flatMap(p -> crop(w, p))

    /// 収穫待ちの区画に、脱走までの残り夜数を数字で乗せる。0 は赤にして
    /// 「今夜いなくなる」を知らせる。畑の上に出す印はこの数字だけ。
    pub def tallies(atlas: FontAtlas, w: World.World): List[Render.PlacedItem] =
        w#plots
            |> List.filter(p -> p#state == World.PlotState.Ready)
            |> List.flatMap(p -> {
                let c = Grid.cellCenterOf(World.tileSize(), p#cell);
                let last = p#daysLeft <= 0;
                let color = if (last) w#theme#warning else w#theme#paper;
                let blink = if (last)
                    Float64.truncateToFloat32(0.6 + Sway.wave(w#t, 0.0, 3.0) * 0.4)
                else 1.0f32;
                let plateAt = { x = c#x + 1.0, y = c#y - World.tileSize() / 2.0 - 2.0 };
                // 葉に埋もれると読めないので、小さな札を敷いてから数字を乗せる。
                   { at = plateAt,
                     item = Render.box({ x = 7.0, y = 9.0 },
                         ThemeDoc.resolver(w#theme, "soilDark"), zTally())
                         |> Render.rounded(1.0) |> Render.fade(0.7f32) }
                :: { at = { x = plateAt#x + 1.0, y = plateAt#y + 1.0 },
                     item = Render.textTinted(Int32.toString(Int32.max(0, p#daysLeft)),
                         atlas, 8.0, color, zTally() + 1) |> Render.fade(blink) }
                :: Nil
            })

    /// 1 区画の作物。足元はマスの下端で、収穫待ちだけ静かに息づく。
    def crop(w: World.World, p: World.Plot): List[Render.PlacedItem] =
        let c = Grid.cellCenterOf(World.tileSize(), p#cell);
        let foot = c#y + World.tileSize() / 2.0;
        let breath = Sway.wave(w#t, Int32.toFloat64(p#cell#x * 3 + p#cell#y), 0.8);
        let put = (name, center) -> Depth.place(band(), foot,
            spriteAt(w, { name = name, frame = "idle", center = center,
                          flipX = false, scale = 1, z = 1, fallback = w#theme#leaf }));
        match p#state {
            case World.PlotState.Wild   => Nil
            case World.PlotState.Tilled => Nil
            case World.PlotState.Seeded => put("seed_mound", { x = c#x, y = c#y + 4.0 })
            case World.PlotState.Sprout => put("mandrake_sprout", { x = c#x, y = c#y + 2.0 })
            case World.PlotState.Young  => put("mandrake_young", { x = c#x, y = c#y })
            case World.PlotState.Ready  => {
                // 熟れた合図: 株がかすかに息づき、赤い実が数秒に一度またたく。
                let glintT = Sway.wave(w#t, Int32.toFloat64(p#cell#x), 0.22);
                let glint = if (glintT > 0.72)
                    Depth.place(band(), foot,
                        Render.starAt({ x = c#x + 3.0, y = c#y - 3.0 }, 4,
                            { outer = 2.2, inner = 0.8 }, w#theme#paper, 2)
                            |> Render.overItem(Render.fade(
                                Float64.truncateToFloat32((glintT - 0.72) * 2.0))) :: Nil)
                else Nil;
                // 引き抜くまで全身は見えない。畑に出るのは地上部（花と葉と土の盛り）だけ。
                put(MandrakeDoc.find(p#species, w#mandrakeDoc)#art#bloom,
                        { x = c#x, y = c#y - 1.0 + breath * 0.6 })
                    |> List.append(glint)
            }
        }

    // ── 主人公 ──

    /// 主人公。接地影の上にドット絵を置き、向きと歩みでコマを選ぶ。
    def hero(w: World.World): List[Render.PlacedItem] =
        let c = Grid.cellCenterOf(World.tileSize(), w#hero);
        let foot = c#y + World.tileSize() / 2.0;
        let box = World.heroBox(w);
        let (frameName, flipX) = heroFrame(w);
        let shadow = { at = { x = c#x - box#x / 2.0 + 1.0, y = foot - 3.0 },
                       item = Render.ellipse({ x = box#x / 2.0 - 1.0, y = 2.0 },
                           ThemeDoc.resolver(w#theme, "soilDark"), 0)
                        |> Render.fade(0.4f32) };
        Depth.place(band(), foot,
            shadow :: spriteAt(w, { name = "hero", frame = frameName,
                center = { x = c#x, y = foot - box#y / 2.0 },
                flipX = flipX, scale = World.spriteScale(), z = 1,
                fallback = w#theme#accent }))

    /// 向きと歩みから「どのコマを、反転するか」を選ぶ。左向きは右向きの絵の左右反転。
    /// 歩いている間（次のマス移動を待つ間）は 2 コマを時刻で交互に踏む。
    /// 描かれていない向きのコマは idle へ倒す（絵の納品と独立に動く）。
    def heroFrame(w: World.World): (String, Bool) =
        let stepping = w#stepGauge > 0.0;
        let gaitB = Int32.modulo(
            Float64.floor(w#t * 6.0) |> Float64.tryToInt32 |> Option.getWithDefault(0), 2) == 1;
        let walkOf = base ->
            if (base == "idle" and gaitB) "walk_b"
            else if (base == "idle") "walk_a"
            else if (gaitB) "${base}_walk_b"
            else "${base}_walk_a";
        let pick = (base, flip) -> {
            let name = if (stepping) walkOf(base) else base;
            if (Option.isEmpty(PxSprite.sizeOf(w#sprites, "hero", name, 1))) ("idle", false)
            else (name, flip)
        };
        match w#facing {
            case Dir4.Up    => pick("up", false)
            case Dir4.Down  => pick("idle", false)
            case Dir4.Left  => pick("side", true)
            case Dir4.Right => pick("side", false)
        }

    /// ドット絵 1 体を中心指定で置く。大きさは絵から測る（PxSprite.sizeOf）ので
    /// 絵を描き替えても置き位置がずれず、読めないときは色板へ倒す（fail-open）。
    pub def spriteAt(w: World.World,
                     spec: { name = String, frame = String, center = Vec2.Vec2, flipX = Bool,
                             scale = Int32, z = Int32, fallback = Color }): List[Render.PlacedItem] =
        let side = 12.0 * Int32.toFloat64(spec#scale);
        match PxSprite.sizeOf(w#sprites, spec#name, spec#frame, spec#scale) {
            case None =>
                { at = { x = spec#center#x - side / 2.0, y = spec#center#y - side / 2.0 },
                  item = Render.box({ x = side, y = side }, spec#fallback, spec#z) } :: Nil
            case Some(_) => {
                let off = PxSprite.anchorOffsetOf(w#sprites, spec#name, spec#frame,
                    spec#flipX, spec#scale);
                let at = { x = spec#center#x + off#x, y = spec#center#y + off#y };
                PxSprite.draw(w#sprites, spec#name, spec#frame, at, spec#flipX, spec#scale,
                    key -> ThemeDoc.resolver(w#theme, key), spec#z)
            }
        }
}

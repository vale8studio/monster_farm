// 行商人の棚（画面 9・10）。まず分類の一覧を出し、選んでから品を並べる 2 階層。
// どちらの階層も「アイコンつきの縦リスト＋選んでいる 1 件の説明を下の枠へ」で形をそろえる。
mod ViewShop {

    /// 棚の紙の左上を返す。
    def origin(): Vec2.Vec2 = { x = 62.0, y = 46.0 }

    /// 棚の紙の大きさを返す。
    def size(): Vec2.Vec2 = { x = 356.0, y = 200.0 }

    /// 1 行の高さを返す。
    def rowHeight(): Float64 = 18.0

    /// 分類の一覧。どの棚に何があるかを 1 画面で見せてから中へ入る。
    pub def menuOverlay(atlas: FontAtlas, w: World.World, z: Int32): List[Render.PlacedItem] =
        let rows = w#shopDoc#categories |> List.zipWithIndex |> List.flatMap(entry -> {
            let (index, cat) = entry;
            shelfRow(atlas, w, z,
                { index = index, name = cat#name, note = cat#note, price = "",
                  affordable = true, sprite = None })
        });
        let selected = List.drop(w#cursor, w#shopDoc#categories) |> List.head;
        shell(atlas, w, z, w#shopDoc#text#menuTitle)
            |> List.append(rows)
            |> List.append(detail(atlas, w, z,
                selected |> Option.map(cat -> cat#note) |> Option.getWithDefault("")))

    /// 選んだ分類の棚。タネだけは品が図鑑から来るので、行の組み立てを分ける。
    pub def shelfOverlay(atlas: FontAtlas, w: World.World, z: Int32): List[Render.PlacedItem] =
        let title = w#shopDoc#categories
            |> List.filter(cat -> cat#id == w#shopTab)
            |> List.head |> Option.map(cat -> cat#name)
            |> Option.getWithDefault(w#shopDoc#text#menuTitle);
        let body = if (World.onSeedShelf(w)) seedRows(atlas, w, z) else gearRows(atlas, w, z);
        shell(atlas, w, z, title)
            |> List.append(body)
            |> List.append(detail(atlas, w, z, note(w)))

    /// 選んでいる 1 件の説明。未解放なら中身の代わりに開く条件だけを出す。
    def note(w: World.World): String =
        if (World.onSeedShelf(w))
            List.drop(w#cursor, w#mandrakeDoc#rows) |> List.head
                |> Option.map(species ->
                    if (World.unlocked(species#unlockAt, w)) species#desc
                    else w#economyDoc#text#lockedNote)
                |> Option.getWithDefault("")
        else
            List.drop(w#cursor, World.shelf(w)) |> List.head
                |> Option.map(item ->
                    if (World.unlocked(item#unlockAt, w)) item#effect
                    else w#economyDoc#text#lockedNote)
                |> Option.getWithDefault("")

    /// タネの棚。実物のドット絵を添えるので、値段と一緒に
    /// 「これから畑に生えて戦う相手の顔」が見える。
    def seedRows(atlas: FontAtlas, w: World.World, z: Int32): List[Render.PlacedItem] =
        w#mandrakeDoc#rows |> List.zipWithIndex |> List.flatMap(entry -> {
            let (index, species) = entry;
            let open = World.unlocked(species#unlockAt, w);
            // 覚えた種には札だけ付ける。勝ち数の数字は出さない（企画書 画面9④）。
            let tag = if (World.mastered(species#id, w))
                "　${w#battleDoc#fieldText#masteredTag}" else "";
            let held = "${w#shopDoc#text#held} ×${Int32.toString(World.seedsOf(species#id, w))}"
                + tag;
            shelfRow(atlas, w, z,
                { index = index,
                  name = if (open) species#name else w#economyDoc#text#locked,
                  note = if (open) held else "",
                  price = if (open) Int32.toString(species#seedPrice) + " G" else "",
                  affordable = not open or w#gold >= species#seedPrice,
                  sprite = if (open) Some(species#art#icon) else None })
        })

    /// タネ以外の棚。買い済みは値段の代わりに札を出す。
    def gearRows(atlas: FontAtlas, w: World.World, z: Int32): List[Render.PlacedItem] =
        World.shelf(w) |> List.zipWithIndex |> List.flatMap(entry -> {
            let (index, item) = entry;
            let open = World.unlocked(item#unlockAt, w);
            let owned = Set.memberOf(item#id, w#gear);
            shelfRow(atlas, w, z,
                { index = index,
                  name = if (open) item#name else w#economyDoc#text#locked,
                  note = if (open and owned) w#shopDoc#text#owned else "",
                  price = if (owned or not open) "" else Int32.toString(item#price) + " G",
                  affordable = owned or not open or w#gold >= item#price,
                  sprite = if (open) Some(item#sprite) else None })
        })

    /// 棚の 1 行。名前・添え書き・値段を同じ桁で並べ、選択中だけ赤くカーソルを付ける。
    /// 買えない物は値段を赤くするだけで、理由の文は出さない。
    def shelfRow(atlas: FontAtlas, w: World.World, z: Int32,
                 row: { index = Int32, name = String, note = String, price = String,
                        affordable = Bool, sprite = Option[String] }): List[Render.PlacedItem] =
        let o = origin();
        let y = o#y + 34.0 + Int32.toFloat64(row#index) * rowHeight();
        let chosen = row#index == w#cursor;
        let ink = w#theme#ink;
        let priceColor = if (row#affordable) ink else w#theme#warning;
        let caret = if (chosen)
            ViewPaper.caret({ x = o#x + 12.0, y = y + 1.0 }, w#theme#warning, z + 4) :: Nil
        else Nil;
        let icon = match row#sprite {
            case None       => Nil
            case Some(name) =>
                ViewProps.spriteAt(w, { name = name, frame = "idle",
                    center = { x = o#x + 32.0, y = y + 4.0 }, flipX = false, scale = 1,
                    z = z + 4, fallback = w#theme#leaf })
        };
        caret
            |> List.append(icon)
            |> List.append(
                   ViewPaper.text(atlas, row#name, { x = o#x + 44.0, y = y },
                       if (chosen) w#theme#warning else ink, z + 4)
                :: ViewPaper.text(atlas, row#note, { x = o#x + 170.0, y = y },
                       ThemeDoc.resolver(w#theme, "leafDark"), z + 4)
                :: ViewPaper.text(atlas, row#price, { x = o#x + 292.0, y = y },
                       priceColor, z + 4)
                :: Nil)

    /// 棚の紙・見出し・所持金・返済率。分類の一覧でも棚でも形をそろえる。
    def shell(atlas: FontAtlas, w: World.World, z: Int32,
              title: String): List[Render.PlacedItem] =
        let o = origin();
        View.dimVeil(w) :: ViewPaper.panel(o, size(), w#theme, z)
            |> List.append(
                   ViewPaper.text(atlas, title, { x = o#x + 16.0, y = o#y + 12.0 },
                       w#theme#ink, z + 4)
                :: ViewPaper.text(atlas,
                       "${w#economyDoc#text#rate} ${Int32.toString(ratePercent(w))}%",
                       { x = o#x + 130.0, y = o#y + 12.0 },
                       ThemeDoc.resolver(w#theme, "leafDark"), z + 4)
                :: ViewPaper.text(atlas,
                       "${w#shopDoc#text#gold}　${Int32.toString(w#gold)} G",
                       { x = o#x + size()#x - 128.0, y = o#y + 12.0 }, w#theme#ink, z + 4)
                :: { at = { x = o#x + 14.0, y = o#y + 28.0 },
                     item = Render.box({ x = size()#x - 28.0, y = 1.0 }, w#theme#ink, z + 3)
                         |> Render.fade(0.35f32) }
                :: Nil)

    /// 返済率を百分率の整数で返す。棚が開く条件と同じ物差しを棚の上にも出す。
    def ratePercent(w: World.World): Int32 =
        Float64.floor(World.repaidRate(w) * 100.0)
            |> Float64.tryToInt32 |> Option.getWithDefault(0)

    /// 選んでいる 1 件の説明。リストは詰めて流し、説明はここだけに出す。
    def detail(atlas: FontAtlas, w: World.World, z: Int32,
               line: String): List[Render.PlacedItem] =
        let o = origin();
        let y = o#y + size()#y - 24.0;
           { at = { x = o#x + 14.0, y = y - 8.0 },
             item = Render.box({ x = size()#x - 28.0, y = 1.0 }, w#theme#ink, z + 3)
                 |> Render.fade(0.2f32) }
        :: ViewPaper.text(atlas, line, { x = o#x + 16.0, y = y }, w#theme#ink, z + 4)
        :: Nil
}

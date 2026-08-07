// 一日の終わりの 2 画面。夜の帳場（画面 8）で返済を決め、猶予を使い切った株が
// あればそのまま夜中の脱走（画面 11）を見届ける。どちらも農園の絵の上に夜の帳を
// 下ろして紙を重ねる — 場所は畑のまま、時間だけが夜になる。
mod ViewNight {

    /// 夜の帳。畑を藍に沈めて、紙の上の数字だけを読ませる。
    def nightVeil(w: World.World, z: Int32): Render.PlacedItem =
        { at = { x = 0.0, y = 0.0 },
          item = Render.vgrad({ x = World.width(), y = World.height() },
              { top = ThemeDoc.resolver(w#theme, "accentDark"), bottom = w#theme#ink }, z - 1)
              |> Render.fade(0.82f32) }

    /// 夜の帳場。左に今日の収穫、右に借金、下に返済率。
    /// 「返して棚を開けるか、貯めて道具に届かせるか」を毎晩ここで選ぶ。
    pub def ledger(atlas: FontAtlas, w: World.World, z: Int32): List[Render.PlacedItem] =
        let o = { x = 58.0, y = 34.0 };
        let size = { x = 364.0, y = 232.0 };
        let text = w#economyDoc#text;
        let ink = w#theme#ink;
        let muted = ThemeDoc.resolver(w#theme, "leafDark");
        let harvest = Map.toList(w#todayRows) |> List.zipWithIndex |> List.map(entry -> {
            let (index, row) = entry;
            let (name, count) = row;
            ViewPaper.text(atlas, "${name}　×${Int32.toString(count)}",
                { x = o#x + 18.0, y = o#y + 60.0 + Int32.toFloat64(index) * 13.0 }, ink, z + 4)
        });
        let empty = if (Map.isEmpty(w#todayRows))
            ViewPaper.text(atlas, text#nothing, { x = o#x + 18.0, y = o#y + 60.0 },
                muted, z + 4) :: Nil
        else Nil;
        let rate = World.repaidRate(w);
        let barAt = { x = o#x + 18.0, y = o#y + size#y - 52.0 };
        let barSize = { x = size#x - 36.0, y = 6.0 };
        let choices = World.ledgerChoices(w) |> List.zipWithIndex |> List.flatMap(entry -> {
            let (index, label) = entry;
            let y = o#y + 108.0 + Int32.toFloat64(index) * 17.0;
            let chosen = index == w#cursor;
            let caret = if (chosen)
                ViewPaper.caret({ x = o#x + 194.0, y = y + 1.0 }, w#theme#warning, z + 4) :: Nil
            else Nil;
            ViewPaper.text(atlas, label, { x = o#x + 206.0, y = y },
                    if (chosen) w#theme#warning else ink, z + 4) :: caret
        });
        nightVeil(w, z) :: ViewPaper.panel(o, size, w#theme, z)
            |> List.append(
                   ViewPaper.text(atlas, text#title, { x = o#x + 18.0, y = o#y + 14.0 }, ink, z + 4)
                :: ViewPaper.text(atlas, "${text#sales}${route(w)}",
                       { x = o#x + 18.0, y = o#y + 30.0 }, muted, z + 4)
                :: ViewPaper.text(atlas, "${Int32.toString(w#todaySales)} G",
                       { x = o#x + 18.0, y = o#y + 44.0 }, ink, z + 4)
                :: ViewPaper.text(atlas, text#debt, { x = o#x + 206.0, y = o#y + 30.0 },
                       muted, z + 4)
                :: ViewPaper.text(atlas, "${Int32.toString(w#debt)} G",
                       { x = o#x + 206.0, y = o#y + 46.0 }, w#theme#warning, z + 4)
                :: ViewPaper.text(atlas, text#interest, { x = o#x + 206.0, y = o#y + 62.0 },
                       muted, z + 4)
                :: ViewPaper.text(atlas,
                       "${w#shopDoc#text#gold}　${Int32.toString(w#gold)} G",
                       { x = o#x + 206.0, y = o#y + 80.0 }, ink, z + 4)
                :: ViewPaper.text(atlas, text#rate, { x = o#x + 18.0, y = barAt#y - 16.0 },
                       muted, z + 4)
                :: ViewPaper.text(atlas,
                       "${Int32.toString(percent(rate))}%",
                       { x = o#x + 96.0, y = barAt#y - 16.0 }, ink, z + 4)
                :: Nil)
            |> List.append(empty)
            |> List.append(harvest)
            |> List.append(choices)
            |> List.append(ViewPaper.gauge(barAt, barSize, rate,
                ThemeDoc.resolver(w#theme, "leafDark"), w#theme, z + 4))

    /// 夜中の脱走。猶予を使い切った株が土から抜け出していく。
    /// なぜ逃げられたかを必ず言葉にする — 畑の赤い 0 を放っておいた結果だと分かる形で。
    pub def escape(atlas: FontAtlas, w: World.World, z: Int32): List[Render.PlacedItem] =
        let o = { x = 84.0, y = 92.0 };
        let size = { x = 312.0, y = 128.0 };
        let ink = w#theme#ink;
        let names = w#escaped |> List.zipWithIndex |> List.map(entry -> {
            let (index, name) = entry;
            ViewPaper.text(atlas, "${name}${w#doc#escapeSuffix}",
                { x = o#x + 18.0, y = o#y + 40.0 + Int32.toFloat64(index) * 14.0 },
                w#theme#warning, z + 4)
        });
        nightVeil(w, z) :: ViewPaper.panel(o, size, w#theme, z)
            |> List.append(
                   ViewPaper.text(atlas, w#doc#escapeTitle,
                       { x = o#x + 18.0, y = o#y + 16.0 }, ink, z + 4)
                :: ViewPaper.text(atlas, w#doc#escapeWhy,
                       { x = o#x + 18.0, y = o#y + size#y - 44.0 },
                       ThemeDoc.resolver(w#theme, "leafDark"), z + 4)
                :: Nil)
            |> List.append(names)

    /// 売上の見出しに添える販路の名と倍率。村の市場のままなら何も添えない。
    def route(w: World.World): String =
        match World.market(w) {
            case None       => ""
            case Some(item) => "（${item#name} ${Float64.toString(item#salesMultiplier)}×）"
        }

    /// 0〜1 の割合を百分率の整数へ落とす。
    def percent(rate: Float64): Int32 =
        Float64.floor(rate * 100.0) |> Float64.tryToInt32 |> Option.getWithDefault(0)
}

// MapDoc — sandbox_game.map.json（農園の間取り: rows と legend）の宣言ドキュメント層。
// rows の 1 文字 → 役割名（barn / well / fence / plot / …）を legend が与える。
// 「どのマスに何があるか」だけを Doc が持ち、歩ける・ぶつかる・育てられるの
// 規則はコード（World）側に置く — データは Doc・振る舞いはコード。
// fail-open — 読めない・壊れているときは defaults() へ倒し、農園は必ず立つ。
mod MapDoc {
    use Util.Json.Json

    /// 農園の間取り。legend = rows の 1 文字 → 役割名、rows = 敷き方の文字格子。
    /// legend に無い文字のマスはただの草地（歩ける・何も置かれない）。
    pub type alias Doc = {
        version = Int32,
        note = Option[String],
        legend = Map[Char, String],
        rows = List[String]
    }

    /// 農園の間取りを保存する監視対象パスを返す。
    pub def path(): String = "assets/sandbox_game.map.json"

    /// コード側の既定値（assets/sandbox_game.map.json と同じ盤から出発する）。
    /// 左上に納屋、右に井戸、中央に 4×4 の畑、南に木戸つきの柵、あちこちに薬草。
    pub def defaults(): Doc =
        { version = 1,
          note = None,
          legend = Map#{'#' => "block", 'B' => "barn", 'W' => "well", 'f' => "fence",
                        't' => "stake", 'P' => "plot", 'h' => "herb_red",
                        'H' => "herb_pale", 'S' => "start"},
          rows =
                 "##############################"
              :: "#................#############"
              :: "#................#############"
              :: "#BBBBBBBBB...................#"
              :: "#BBBBBBBBB...................#"
              :: "#BBBBBBBBffffff....H.........#"
              :: "#.........h.PPPPP.....WWWW...#"
              :: "#.........t.PPPPP.....WWWW...#"
              :: "#...........PPPPP.....WWWW...#"
              :: "#...........PPPPP............#"
              :: "#...........PPPPP............#"
              :: "#...........S................#"
              :: "#............................#"
              :: "#....................h.......#"
              :: "#......H.....................#"
              :: "#.....fffffffff.ffffffffff...#"
              :: "##############################"
              :: "##############################"
              :: Nil }

    /// 盤の列数と行数（一番長い行に合わせる）。
    pub def dims(doc: Doc): { cols = Int32, rows = Int32 } =
        Grid.dimsOfRows(doc#rows)

    /// 1 マスの役割名。legend に無い文字・盤の外は None（= ただの草地/盤外）。
    pub def roleAt(doc: Doc, cell: Grid.Cell): Option[String] =
        doc#rows
            |> List.drop(cell#y)
            |> List.head
            |> Option.flatMap(row ->
                if (cell#x < 0 or cell#x >= String.length(row)) None
                else Map.get(String.charAt(cell#x, row), doc#legend))

    /// 指定した役割を持つマスを盤の走査順（上の行から、左から）で返す。
    pub def cellsOf(doc: Doc, role: String): List[Grid.Cell] =
        Grid.cellsOfRows(doc#rows)
            |> List.filterMap(entry -> {
                let (cell, ch) = entry;
                if (Map.get(ch, doc#legend) == Some(role)) Some(cell) else None
            })

    /// 指定した役割のマスの外接矩形（無ければ None）。納屋や井戸の絵の置き場を
    /// 間取りから導くための入口 — 絵の側に座標を直書きしない。
    pub def boundsOf(doc: Doc, role: String): Option[{ minX = Int32, minY = Int32,
                                                       maxX = Int32, maxY = Int32 }] =
        match cellsOf(doc, role) {
            case Nil => None
            case c :: rest =>
                Some(List.foldLeft((acc, cell) ->
                    { minX = Int32.min(acc#minX, cell#x), minY = Int32.min(acc#minY, cell#y),
                      maxX = Int32.max(acc#maxX, cell#x), maxY = Int32.max(acc#maxY, cell#y) },
                    { minX = c#x, minY = c#y, maxX = c#x, maxY = c#y }, rest))
        }

    // ── JSON からの読み込み ──

    /// テキストから Doc へ（fail-open）。JSON でない・形が違うフィールドは既定へ倒す。
    pub def fromJson(text: String): Option[Doc] =
        DocJson.decodeObject(fromRoot, text)

    def fromRoot(root: Map[String, Json]): Doc =
        let d = defaults();
        { version = JsonCodec.intOr("version", d#version, root),
          note = Map.get("note", root) |> Option.flatMap(JsonCodec.expectString),
          legend = legendOf(root) |> Option.getWithDefault(d#legend),
          rows = Map.get("rows", root)
              |> Option.flatMap(JsonCodec.decodeList(JsonCodec.expectString))
              |> Option.getWithDefault(d#rows) }

    /// legend: {"B": "barn", ...}。キーが 1 文字でない・値が文字列でない項は
    /// 黙って捨てる（その文字のマスがただの草地になるだけ）。
    def legendOf(root: Map[String, Json]): Option[Map[Char, String]] =
        Map.get("legend", root)
            |> Option.flatMap(JsonCodec.expectObject)
            |> Option.map(m -> m
                |> Map.toList
                |> List.filterMap(entry -> {
                    let (k, v) = entry;
                    match (String.toList(k), JsonCodec.expectString(v)) {
                        case (ch :: Nil, Some(role)) => Some((ch, role))
                        case _                       => None
                    }
                })
                |> List.toMap)

    /// path の Doc を読む。読めない・壊れているときは defaults（fail-open）。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)
}

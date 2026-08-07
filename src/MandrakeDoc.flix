mod MandrakeDoc {
    use Util.Json.Json

    /// 1種の姿を、見せる場所ごとに3枚持つ。同じ絵を拡大して使い回さず、
    /// 見せたい大きさで描いた絵をそれぞれ用意する。
    pub type alias Art = {
        battle = String, // 引き抜いた先の全身（40×40）。ここでだけ姿がすべて見える。
        bloom = String,  // 畑での地上部（16×13）。花と葉と土の盛りだけ。
        icon = String    // 店の棚のミニキャラ（14×13）。
    }

    /// マンドレイク1種の素性。畑にまく前の値段と、引き抜いた先の強さと売値を1行に持つ。
    /// 種を増やすときは rows に1行足す（コードは触らない）。
    pub type alias Species = {
        id = String,        // 種を見分ける名前。畑の区画とタネ袋がこれで結びつく。
        name = String,      // 画面に出す呼び名。
        seedPrice = Int32,  // タネ屋での1粒の値段。
        price = Int32,      // 勝って収穫した時に入るお金。
        hp = Int32,         // 削り切ると勝ちになる相手の体力。
        attack = Int32,     // 読み負けた時に減る体力の量。
        level = Int32,      // 引き抜く前の確認に出す強さの目安。
        unlockAt = Float64, // この返済率に届くまで棚に並ばない。
        art = Art,          // 場面ごとの姿。
        desc = String       // 店と確認画面に出す一言。
    }

    /// 育てられるマンドレイクの一覧をまとめる。
    pub type alias Doc = {
        version = Int32,       // Doc形式の版番号。
        rows = List[Species]   // 図鑑の並び。左が弱く安い。
    }

    /// マンドレイク図鑑を保存する監視対象パスを返す。
    pub def path(): String = "assets/mandrake.kind.json"

    /// Docが欠損または壊れている時に使う安全な既定値を返す。
    pub def defaults(): Doc =
        { version = 1,
          rows = { id = "kanzo", name = "甘草", seedPrice = 20, price = 100,
                   hp = 12, attack = 4, level = 3, unlockAt = 0.0,
                   art = { battle = "kanzo_battle", bloom = "kanzo_bloom",
                           icon = "kanzo_icon" },
                   desc = "いちばん よわい。ひとふりで たおれる。" }
              :: { id = "toki", name = "当帰", seedPrice = 55, price = 180,
                   hp = 20, attack = 6, level = 7, unlockAt = 0.1,
                   art = { battle = "toki_battle", bloom = "toki_bloom",
                           icon = "toki_icon" },
                   desc = "しろい こばなを かさのように ひろげる。にげあしが はやい。" }
              :: { id = "shakuyaku", name = "芍薬", seedPrice = 120, price = 300,
                   hp = 34, attack = 14, level = 12, unlockAt = 0.1,
                   art = { battle = "shakuyaku_battle", bloom = "shakuyaku_bloom",
                           icon = "shakuyaku_icon" },
                   desc = "おおりんの はなを さかせる。はなびらを ちらして めつぶしを してくる。" }
              :: { id = "oren", name = "黄連", seedPrice = 180, price = 420,
                   hp = 40, attack = 20, level = 16, unlockAt = 0.1,
                   art = { battle = "oren_battle", bloom = "oren_bloom",
                           icon = "oren_icon" },
                   desc = "にがい。かみつかれると まもりが さがる。みつばが はの ように するどい。" }
              :: { id = "jio", name = "地黄", seedPrice = 320, price = 600,
                   hp = 70, attack = 28, level = 24, unlockAt = 0.25,
                   art = { battle = "jio_battle", bloom = "jio_bloom",
                           icon = "jio_icon" },
                   desc = "くろく ふとった ね。うごきは にぶいが、なぐっても なぐっても たおれない。" }
              :: { id = "keihi", name = "桂皮", seedPrice = 480, price = 900,
                   hp = 82, attack = 38, level = 30, unlockAt = 0.25,
                   art = { battle = "keihi_battle", bloom = "keihi_bloom",
                           icon = "keihi_icon" },
                   desc = "じゅひを まいた からだ。ひの ような いきを はき、ツナギを こがす。" }
              :: Nil }

    /// 一覧の先頭の種を返す。1行も読めなかった時のために既定の甘草へ倒す。
    pub def first(doc: Doc): Species =
        doc#rows |> List.head |> Option.getWithDefault(fallback())

    /// 指定した名前の種を探す。見つからなければ先頭の種へ倒す。
    pub def find(id: String, doc: Doc): Species =
        doc#rows |> List.find(row -> row#id == id) |> Option.getWithDefault(first(doc))

    /// 行が1つも読めなかった時に使う最後の受け皿。
    def fallback(): Species =
        { id = "kanzo", name = "甘草", seedPrice = 20, price = 100,
          hp = 12, attack = 4, level = 3, unlockAt = 0.0,
          art = { battle = "kanzo_battle", bloom = "kanzo_bloom", icon = "kanzo_icon" },
          desc = "いちばん よわい。ひとふりで たおれる。" }

    /// JSON文字列から図鑑を復元し、ルートが不正な時だけNoneを返す。
    pub def fromJson(text: String): Option[Doc] =
        DocJson.decodeObject(fromRoot, text)

    /// rows を読む。1行も読めなければ既定の並びへ戻す。
    def fromRoot(root: Map[String, Json]): Doc =
        let rows = Map.get("rows", root)
            |> Option.flatMap(JsonCodec.decodeList(speciesOf))
            |> Option.getWithDefault(Nil);
        { version = JsonCodec.intOr("version", defaults()#version, root),
          rows = if (List.isEmpty(rows)) defaults()#rows else rows }

    /// 1行を読む。欠けた項目は既定の甘草の値へ倒す。
    def speciesOf(element: Json): Option[Species] =
        JsonCodec.expectObject(element) |> Option.map(row -> {
            let d = fallback();
            { id = JsonCodec.stringOr("id", d#id, row),
              name = JsonCodec.stringOr("name", d#name, row),
              seedPrice = JsonCodec.intOr("seedPrice", d#seedPrice, row),
              price = JsonCodec.intOr("price", d#price, row),
              hp = JsonCodec.intOr("hp", d#hp, row),
              attack = JsonCodec.intOr("attack", d#attack, row),
              level = JsonCodec.intOr("level", d#level, row),
              unlockAt = JsonCodec.floatOr("unlockAt", d#unlockAt, row),
              art = { battle = JsonCodec.stringOr("spriteBattle", d#art#battle, row),
                      bloom = JsonCodec.stringOr("spriteBloom", d#art#bloom, row),
                      icon = JsonCodec.stringOr("spriteIcon", d#art#icon, row) },
              desc = JsonCodec.stringOr("desc", d#desc, row) }
        })

    /// ファイルや解析の失敗時に既定値へ戻しながら図鑑を読む。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)
}

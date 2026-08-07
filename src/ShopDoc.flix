mod ShopDoc {
    use Util.Json.Json

    /// 店に並ぶ品 1 つ。効き目は数値で持つので、品を増やしてもコードは変わらない。
    ///
    /// 軸が 2 本ある。`category` は**棚の分け方**（どの画面に並ぶか）で、
    /// `line` は**効き目の系統**（何と competing するか）。「農具とツナギ」のように、
    /// 1 つの棚に 2 系統が並ぶことがあるので分けてある。
    /// 同じ系統は重ねて買うのではなく上へ乗り換えるので、効くのは `grade` が一番大きい 1 つだけ。
    pub type alias Gear = {
        id = String,               // 品を見分ける名前。持ち物はこれで覚える。
        name = String,             // 画面に出す呼び名。
        category = String,         // 並ぶ棚。
        line = String,             // 効き目の系統。同じ系統では最上位の 1 つだけが効く。
        grade = Int32,             // 系統の中の段。大きいほど上位。
        price = Int32,             // 買うのに要るお金。
        unlockAt = Float64,        // この返済率に届くまで棚に並ばない。
        attackBonus = Int32,       // たたかうで上乗せする量。
        damageCut = Int32,         // 受ける量から差し引く量。
        tillDiscount = Int32,      // 耕しに要る体力から差し引く量。
        waterRange = Int32,        // 水やりで正面から濡らすマス数。
        waterCost = Int32,         // 水やり 1 回に要る体力。
        fieldCols = Int32,         // 耕せる畑の列数。
        fieldRows = Int32,         // 耕せる畑の行数。
        salesMultiplier = Float64, // 売値に掛かる倍率。
        sprite = String,           // 棚に置く実物のドット絵の名前。
        effect = String            // 効き目を1行で伝える文。
    }

    /// 棚の分類 1 つ。店はまずこの一覧を出し、選んでから品を並べる。
    pub type alias Category = {
        id = String,   // 棚を見分ける名前。品の category と対で読む。
        name = String, // 一覧に出す呼び名。
        note = String  // 一覧に添える一言。
    }

    /// 何も買っていない時の効き目。ここが伸びしろの原点になる。
    pub type alias Base = {
        waterRange = Int32, // 買う前は正面 1 マスだけ濡らせる。
        waterCost = Int32,  // 買う前の水やりに要る体力。
        fieldCols = Int32,  // 買う前に耕せる畑の列数。
        fieldRows = Int32   // 買う前に耕せる畑の行数。
    }

    /// 買った物から導いた、いまの効き目の一式。
    pub type alias Effects = {
        attack = Int32,      // たたかうで上乗せする量。
        cut = Int32,         // 受ける量から差し引く量。
        till = Int32,        // 耕しに要る体力から差し引く量。
        waterRange = Int32,  // 水やりで正面から濡らすマス数。
        waterCost = Int32,   // 水やり 1 回に要る体力。
        fieldCols = Int32,   // 耕せる畑の列数。
        fieldRows = Int32,   // 耕せる畑の行数。
        sales = Float64      // 売値に掛かる倍率。
    }

    /// 店に出す文言をまとめる。
    pub type alias Text = {
        menuTitle = String, // 分類の一覧の見出し。
        gold = String,      // 所持金の見出し。
        held = String,      // 所持数の見出し。
        owned = String,     // 買い済みの札。
        tooPoor = String,   // お金が足りない時の文。
        bought = String,    // 買えた時の文。
        close = String      // 店を出る選択肢。
    }

    /// 店の品ぞろえと文言をまとめる。タネの値段は図鑑（mandrake.kind.json）が持つ。
    pub type alias Doc = {
        version = Int32,             // Doc形式の版番号。
        categories = List[Category], // 棚の分類。
        gear = List[Gear],           // 並ぶ品すべて。
        base = Base,                 // 何も買っていない時の効き目。
        text = Text                  // 店に出す文言。
    }

    /// 店を保存する監視対象パスを返す。
    pub def path(): String = "assets/shop.kind.json"

    /// タネの棚だけは品が図鑑から来るので、その分類の名前をコードから引けるようにする。
    pub def seedCategory(): String = "seed"

    /// Docが欠損または壊れている時に使う安全な既定値を返す。
    pub def defaults(): Doc =
        { version = 1,
          categories =
                 { id = "seed", name = "タネ", note = "はたけに まく" }
              :: { id = "field", name = "はたけを ひろげる", note = "たがやせる ひろさ" }
              :: { id = "watering", name = "ジョウロ", note = "みずやりの はんい" }
              :: { id = "market", name = "はんろ", note = "うりあげの ばいりつ" }
              :: { id = "tool", name = "のうぐと ツナギ", note = "こうげきと まもり" }
              :: Nil,
          gear = defaultGear(),
          base = { waterRange = 1, waterCost = 2, fieldCols = 2, fieldRows = 2 },
          text = { menuTitle = "みせ",
                   gold = "おかね",
                   held = "もっている",
                   owned = "しょゆうずみ",
                   tooPoor = "おかねが たりない。",
                   bought = "かった！",
                   close = "みせを でる" } }

    /// 効き目を持たない素の品。各行はここから必要な欄だけを書き換える。
    def blank(): Gear =
        { id = "", name = "", category = "", line = "", grade = 0, price = 0, unlockAt = 0.0,
          attackBonus = 0, damageCut = 0, tillDiscount = 0, waterRange = 0, waterCost = 0,
          fieldCols = 0, fieldRows = 0, salesMultiplier = 0.0, sprite = "", effect = "" }

    /// 既定の品ぞろえ。系統ごとに段を並べる。
    def defaultGear(): List[Gear] =
        List.flatten(
               defaultFields()
            :: defaultWaterings()
            :: defaultMarkets()
            :: defaultHoes()
            :: defaultSuits()
            :: Nil)

    /// 畑を広げる段。
    def defaultFields(): List[Gear] =
           { id = "field_3x2", name = "はたけの かいこん 3×2", category = "field", line = "field",
             grade = 1, price = 600, unlockAt = 0.0, fieldCols = 3, fieldRows = 2,
             sprite = "gear_field", effect = "たがやせる ひろさ 3×2" | blank() }
        :: { id = "field_3x3", name = "はたけの かいこん 3×3", category = "field", line = "field",
             grade = 2, price = 1500, unlockAt = 0.1, fieldCols = 3, fieldRows = 3,
             sprite = "gear_field", effect = "たがやせる ひろさ 3×3" | blank() }
        :: { id = "field_4x3", name = "はたけの かいこん 4×3", category = "field", line = "field",
             grade = 3, price = 3000, unlockAt = 0.25, fieldCols = 4, fieldRows = 3,
             sprite = "gear_field", effect = "たがやせる ひろさ 4×3" | blank() }
        :: { id = "field_4x4", name = "はたけの かいこん 4×4", category = "field", line = "field",
             grade = 4, price = 6000, unlockAt = 0.4, fieldCols = 4, fieldRows = 4,
             sprite = "gear_field", effect = "たがやせる ひろさ 4×4" | blank() }
        :: { id = "field_5x5", name = "はたけの かいこん 5×5", category = "field", line = "field",
             grade = 5, price = 12000, unlockAt = 0.6, fieldCols = 5, fieldRows = 5,
             sprite = "gear_field", effect = "たがやせる ひろさ 5×5" | blank() }
        :: Nil

    /// ジョウロの段。範囲が伸びるほど 1 日に濡らせる畝が増える。
    def defaultWaterings(): List[Gear] =
           { id = "can_wood", name = "木のジョウロ", category = "watering", line = "watering",
             grade = 1, price = 500, unlockAt = 0.0, waterRange = 2, waterCost = 2,
             sprite = "gear_watering", effect = "みずやり まえ2マス ／ 体力2" | blank() }
        :: { id = "can_copper", name = "銅のジョウロ", category = "watering", line = "watering",
             grade = 2, price = 1400, unlockAt = 0.15, waterRange = 3, waterCost = 2,
             sprite = "gear_watering", effect = "みずやり まえ3マス ／ 体力2" | blank() }
        :: { id = "can_silver", name = "銀のジョウロ", category = "watering", line = "watering",
             grade = 3, price = 3200, unlockAt = 0.35, waterRange = 4, waterCost = 1,
             sprite = "gear_watering", effect = "みずやり まえ4マス ／ 体力1" | blank() }
        :: { id = "can_master", name = "名工のジョウロ", category = "watering", line = "watering",
             grade = 4, price = 8000, unlockAt = 0.6, waterRange = 5, waterCost = 1,
             sprite = "gear_watering", effect = "みずやり まえ5マス ／ 体力1" | blank() }
        :: Nil

    /// 販路の段。同じ苦労で入る金が増える。
    def defaultMarkets(): List[Gear] =
           { id = "market_wholesale", name = "薬問屋", category = "market", line = "market",
             grade = 1, price = 1200, unlockAt = 0.1, salesMultiplier = 1.4,
             sprite = "gear_market", effect = "うりあげ 1.4ばい" | blank() }
        :: { id = "market_caravan", name = "街道の隊商", category = "market", line = "market",
             grade = 2, price = 2400, unlockAt = 0.2, salesMultiplier = 1.7,
             sprite = "gear_market", effect = "うりあげ 1.7ばい" | blank() }
        :: { id = "market_capital", name = "都の薬種商", category = "market", line = "market",
             grade = 3, price = 4800, unlockAt = 0.35, salesMultiplier = 2.0,
             sprite = "gear_market", effect = "うりあげ 2.0ばい" | blank() }
        :: { id = "market_court", name = "宮廷御用達", category = "market", line = "market",
             grade = 4, price = 12000, unlockAt = 0.6, salesMultiplier = 3.0,
             sprite = "gear_market", effect = "うりあげ 3.0ばい" | blank() }
        :: Nil

    /// 鍬の段。1 つの買い物が畑（耕しの体力）と戦闘（こうげき）の両方を動かす。
    def defaultHoes(): List[Gear] =
           { id = "hoe_wood", name = "木の鍬", category = "tool", line = "hoe",
             grade = 1, price = 200, unlockAt = 0.0, attackBonus = 2,
             sprite = "gear_iron_hoe", effect = "こうげき+2" | blank() }
        :: { id = "hoe_iron", name = "鉄の鍬", category = "tool", line = "hoe",
             grade = 2, price = 400, unlockAt = 0.0, attackBonus = 4, tillDiscount = 1,
             sprite = "gear_iron_hoe", effect = "たがやし 体力-1 ／ こうげき+4" | blank() }
        :: { id = "hoe_steel", name = "鋼の鍬", category = "tool", line = "hoe",
             grade = 3, price = 1800, unlockAt = 0.3, attackBonus = 7, tillDiscount = 1,
             sprite = "gear_iron_hoe", effect = "たがやし 体力-1 ／ こうげき+7" | blank() }
        :: { id = "hoe_master", name = "名工の鍬", category = "tool", line = "hoe",
             grade = 4, price = 5000, unlockAt = 0.55, attackBonus = 11, tillDiscount = 2,
             sprite = "gear_iron_hoe", effect = "たがやし 体力-2 ／ こうげき+11" | blank() }
        :: Nil

    /// ツナギの段。鍬とは別の系統なので、片方だけ買っても もう片方は 0 のまま。
    def defaultSuits(): List[Gear] =
           { id = "suit_hemp", name = "麻のツナギ", category = "tool", line = "suit",
             grade = 1, price = 300, unlockAt = 0.0, damageCut = 1,
             sprite = "gear_thick_suit", effect = "うける ダメージ-1" | blank() }
        :: { id = "suit_thick", name = "厚手のツナギ", category = "tool", line = "suit",
             grade = 2, price = 700, unlockAt = 0.2, damageCut = 2,
             sprite = "gear_thick_suit", effect = "うける ダメージ-2" | blank() }
        :: { id = "suit_leather", name = "革の前掛け", category = "tool", line = "suit",
             grade = 3, price = 2200, unlockAt = 0.4, damageCut = 4,
             sprite = "gear_thick_suit", effect = "うける ダメージ-4" | blank() }
        :: { id = "suit_master", name = "名工の前掛け", category = "tool", line = "suit",
             grade = 4, price = 6000, unlockAt = 0.6, damageCut = 7,
             sprite = "gear_thick_suit", effect = "うける ダメージ-7" | blank() }
        :: Nil

    /// 指定した棚に並ぶ品を、系統ごと・段の低い順に返す。
    pub def rowsOf(category: String, doc: Doc): List[Gear] =
        doc#gear
            |> List.filter(item -> item#category == category)
            |> List.sortBy(item -> (item#line, item#grade))

    /// 指定した系統で、買った中のいちばん上の段を返す。1 つも持っていなければ None。
    pub def bestOf(line: String, owned: Set[String], doc: Doc): Option[Gear] =
        doc#gear
            |> List.filter(item -> item#line == line and Set.memberOf(item#id, owned))
            |> List.sortBy(item -> 0 - item#grade)
            |> List.head

    /// 買った物から、いまの効き目の一式を導く。系統ごとに最上位の 1 つだけを見るので、
    /// 下の段を買い足しても強くならないし、弱くもならない。
    pub def effectsOf(owned: Set[String], doc: Doc): Effects =
        let best = line -> bestOf(line, owned, doc);
        let intOr = (item, pick, fallback) ->
            item |> Option.map(pick) |> Option.getWithDefault(fallback);
        let hoe = best("hoe");
        let field = best("field");
        let can = best("watering");
        { attack = intOr(hoe, g -> g#attackBonus, 0),
          cut = intOr(best("suit"), g -> g#damageCut, 0),
          till = intOr(hoe, g -> g#tillDiscount, 0),
          waterRange = intOr(can, g -> g#waterRange, doc#base#waterRange),
          waterCost = intOr(can, g -> g#waterCost, doc#base#waterCost),
          fieldCols = intOr(field, g -> g#fieldCols, doc#base#fieldCols),
          fieldRows = intOr(field, g -> g#fieldRows, doc#base#fieldRows),
          sales = best("market") |> Option.map(g -> g#salesMultiplier)
              |> Option.getWithDefault(1.0) }

    /// 買い済みの中でいちばん良い販路を返す。1つも持っていなければ None
    /// （＝村の市場のまま。倍率は 1.0）。
    pub def marketOf(owned: Set[String], doc: Doc): Option[Gear] =
        bestOf("market", owned, doc)

    /// JSON文字列から店を復元し、ルートが不正な時だけNoneを返す。
    pub def fromJson(text: String): Option[Doc] =
        DocJson.decodeObject(fromRoot, text)

    /// 分類・品・買う前の効き目・文言を読む。1行も読めなければ既定へ戻す。
    def fromRoot(root: Map[String, Json]): Doc =
        let gear = Map.get("gear", root)
            |> Option.flatMap(JsonCodec.decodeList(gearOf))
            |> Option.getWithDefault(Nil);
        let categories = Map.get("categories", root)
            |> Option.flatMap(JsonCodec.decodeList(categoryOf))
            |> Option.getWithDefault(Nil);
        { version = JsonCodec.intOr("version", defaults()#version, root),
          categories = if (List.isEmpty(categories)) defaults()#categories else categories,
          gear = if (List.isEmpty(gear)) defaults()#gear else gear,
          base = baseOf(root),
          text = textOf(root) }

    /// 棚の 1 分類を読む。
    def categoryOf(element: Json): Option[Category] =
        JsonCodec.expectObject(element) |> Option.map(row ->
            { id = JsonCodec.stringOr("id", "", row),
              name = JsonCodec.stringOr("name", "", row),
              note = JsonCodec.stringOr("note", "", row) })

    /// 品の 1 行を読む。欠けた項目は効き目なしへ倒す。
    def gearOf(element: Json): Option[Gear] =
        JsonCodec.expectObject(element) |> Option.map(row ->
            { id = JsonCodec.stringOr("id", "", row),
              name = JsonCodec.stringOr("name", "", row),
              category = JsonCodec.stringOr("category", "", row),
              line = JsonCodec.stringOr("line", "", row),
              grade = JsonCodec.intOr("grade", 0, row),
              price = JsonCodec.intOr("price", 0, row),
              unlockAt = JsonCodec.floatOr("unlockAt", 0.0, row),
              attackBonus = JsonCodec.intOr("attackBonus", 0, row),
              damageCut = JsonCodec.intOr("damageCut", 0, row),
              tillDiscount = JsonCodec.intOr("tillDiscount", 0, row),
              waterRange = JsonCodec.intOr("waterRange", 0, row),
              waterCost = JsonCodec.intOr("waterCost", 0, row),
              fieldCols = JsonCodec.intOr("fieldCols", 0, row),
              fieldRows = JsonCodec.intOr("fieldRows", 0, row),
              salesMultiplier = JsonCodec.floatOr("salesMultiplier", 0.0, row),
              sprite = JsonCodec.stringOr("sprite", "", row),
              effect = JsonCodec.stringOr("effect", "", row) })

    /// 何も買っていない時の効き目を読む。
    def baseOf(root: Map[String, Json]): Base =
        let d = defaults()#base;
        { waterRange = JsonCodec.intOr("baseWaterRange", d#waterRange, root),
          waterCost = JsonCodec.intOr("baseWaterCost", d#waterCost, root),
          fieldCols = JsonCodec.intOr("baseFieldCols", d#fieldCols, root),
          fieldRows = JsonCodec.intOr("baseFieldRows", d#fieldRows, root) }

    /// 店の文言を読む。
    def textOf(root: Map[String, Json]): Text =
        let d = defaults()#text;
        { menuTitle = JsonCodec.stringOr("shopMenuTitle", d#menuTitle, root),
          gold = JsonCodec.stringOr("shopGold", d#gold, root),
          held = JsonCodec.stringOr("shopHeld", d#held, root),
          owned = JsonCodec.stringOr("shopOwned", d#owned, root),
          tooPoor = JsonCodec.stringOr("shopTooPoor", d#tooPoor, root),
          bought = JsonCodec.stringOr("shopBought", d#bought, root),
          close = JsonCodec.stringOr("shopClose", d#close, root) }

    /// ファイルや解析の失敗時に既定値へ戻しながら店を読む。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)
}

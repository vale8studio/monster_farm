mod EconomyDoc {
    use Util.Json.Json

    /// 夜の帳場に出る文言をまとめる。
    pub type alias Text = {
        title = String,      // 帳場の見出し。
        sales = String,      // 今日の売上の見出し。
        nothing = String,    // 今日は何も抜かなかった時の文。
        debt = String,       // 借金残高の見出し。
        rate = String,       // 返済率の見出し。
        interest = String,   // 利息の添え書き。
        repay = String,      // 決まった額を返す選択肢。額は前に付く。
        repayAll = String,   // 持ち金を全部つっこむ選択肢。
        skip = String,       // 返さずに寝る選択肢。
        paid = String,       // 返した時の文。
        tooPoor = String,    // 返す金が無い時の文。
        cleared = String,    // 完済した時の文。
        locked = String,     // 棚がまだ開いていない札。
        lockedNote = String  // 棚が開く条件を伝える一言。
    }

    /// 借金と、その返済にまつわる調整値をまとめる。
    /// 借金は「難しさ」ではなく時計 — 期限が来るから毎日押し引きが生まれる。
    pub type alias Doc = {
        version = Int32,        // Doc形式の版番号。
        debtStart = Int32,      // 最初に背負っている額。
        interestRate = Float64, // 毎朝ふくらむ割合。
        repayStep = Int32,      // 「返す」で一度に返す額。
        text = Text             // 帳場に出す文言。
    }

    /// 借金の調整値を保存する監視対象パスを返す。
    pub def path(): String = "assets/economy.kind.json"

    /// Docが欠損または壊れている時に使う安全な既定値を返す。
    pub def defaults(): Doc =
        { version = 1,
          debtStart = 5000,
          interestRate = 0.005,
          repayStep = 500,
          text = { title = "よるの ちょうば",
                   sales = "きょうの うりあげ",
                   nothing = "きょうは なにも ぬかなかった。",
                   debt = "しゃっきん",
                   rate = "へんさいりつ",
                   interest = "まいあさ りそくが つく",
                   repay = "へんさい する",
                   repayAll = "ぜんがく つっこむ",
                   skip = "ねる（つぎの 日へ）",
                   paid = "かえした。",
                   tooPoor = "かえす おかねが ない。",
                   cleared = "かんさい した！",
                   locked = "？？？",
                   lockedNote = "へんさいが すすむと ならぶ" } }

    /// いま返した割合を 0〜1 で返す。棚が開く条件はこの割合で決まる。
    pub def repaidRate(debt: Int32, doc: Doc): Float64 =
        if (doc#debtStart <= 0) 1.0
        else Num.clamp01(1.0 - Int32.toFloat64(debt) / Int32.toFloat64(doc#debtStart))

    /// 一晩ぶんの利息を乗せた借金額を返す。完済後はふくらまない。
    pub def withInterest(debt: Int32, doc: Doc): Int32 =
        if (debt <= 0) 0
        else Float64.round(Int32.toFloat64(debt) * (1.0 + doc#interestRate))
            |> Float64.tryToInt32
            |> Option.getWithDefault(debt)

    /// JSON文字列から借金Docを復元し、ルートが不正な時だけNoneを返す。
    pub def fromJson(text: String): Option[Doc] =
        DocJson.decodeObject(fromRoot, text)

    /// 各項目を個別に読み、欠けた項目だけを既定値へ戻す。
    def fromRoot(root: Map[String, Json]): Doc =
        let d = defaults();
        { version = JsonCodec.intOr("version", d#version, root),
          debtStart = JsonCodec.intOr("debtStart", d#debtStart, root),
          interestRate = JsonCodec.floatOr("interestRate", d#interestRate, root),
          repayStep = JsonCodec.intOr("repayStep", d#repayStep, root),
          text = textOf(root) }

    /// 帳場の文言を読む。
    def textOf(root: Map[String, Json]): Text =
        let d = defaults()#text;
        { title = JsonCodec.stringOr("ledgerTitle", d#title, root),
          sales = JsonCodec.stringOr("ledgerSales", d#sales, root),
          nothing = JsonCodec.stringOr("ledgerNothing", d#nothing, root),
          debt = JsonCodec.stringOr("ledgerDebt", d#debt, root),
          rate = JsonCodec.stringOr("ledgerRate", d#rate, root),
          interest = JsonCodec.stringOr("ledgerInterest", d#interest, root),
          repay = JsonCodec.stringOr("ledgerRepay", d#repay, root),
          repayAll = JsonCodec.stringOr("ledgerRepayAll", d#repayAll, root),
          skip = JsonCodec.stringOr("ledgerSkip", d#skip, root),
          paid = JsonCodec.stringOr("ledgerPaid", d#paid, root),
          tooPoor = JsonCodec.stringOr("ledgerTooPoor", d#tooPoor, root),
          cleared = JsonCodec.stringOr("ledgerCleared", d#cleared, root),
          locked = JsonCodec.stringOr("shelfLocked", d#locked, root),
          lockedNote = JsonCodec.stringOr("shelfLockedNote", d#lockedNote, root) }

    /// ファイルや解析の失敗時に既定値へ戻しながら借金Docを読む。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)
}

mod SampleDoc {
    use Util.Json.Json

    /// 農作業の調整値とプレイヤーに見える文言をまとめる。
    pub type alias Doc = {
        version = Int32,                 // Doc形式の版番号。
        walkSpeed = Float64,             // 1秒あたりのマス移動回数。
        maxStamina = Int32,              // 睡眠後に戻る体力の上限。
        startSeeds = Int32,              // 新しいゲームで持つ種の数。
        messageSeconds = Float64,        // 行動の結果文を出し続ける秒数。
        goalReady = Int32,               // 目標にする収穫待ち数。
        graceDays = Int32,               // 収穫待ちになってから脱走するまでの猶予日数。
        title = String,                  // 表紙の題名。
        subtitle = String,               // 表紙の副題。
        menuTitle = String,              // 農園手帳の見出し。
        menuPickSeed = String,           // まく種を替える選択文。
        menuOpenShop = String,           // 店を開く選択文。
        menuSleep = String,              // 睡眠の選択文。
        menuClose = String,              // 手帳を閉じる選択文。
        summarySeeds = String,           // 手帳サマリーの種の見出し。
        summaryWatered = String,         // 手帳サマリーの水やりの見出し。
        summaryReady = String,           // 手帳サマリーの収穫待ちの見出し。
        startMessage = String,           // プレイ開始時の案内文。
        menuMessage = String,            // 手帳を開いた時の案内文。
        emptyTargetMessage = String,     // 畑を向いていない時の案内文。
        sleepMessage = String,           // 翌朝へ進んだ時の案内文。
        goalMessage = String,            // 収穫待ちが目標に届いた朝の文。
        tiredMessage = String,           // 体力不足時の案内文。
        noSeedsMessage = String,         // 種不足時の案内文。
        wateredHint = String,            // 水やり済み区画への案内文。
        tillMessage = String,            // 耕した直後の文。
        sowMessage = String,             // 種をまいた直後の文。
        waterSeedMessage = String,       // 種へ水をやった直後の文。
        waterSproutMessage = String,     // 芽へ水をやった直後の文。
        waterYoungMessage = String,      // 若葉へ水をやった直後の文。
        hintTill = String,               // 未開墾区画への操作案内。
        hintSow = String,                // 耕した区画への操作案内。
        hintWaterSeed = String,          // 種入り区画への操作案内。
        hintWaterSprout = String,        // 芽の区画への操作案内。
        hintWaterYoung = String,         // 若葉の区画への操作案内。
        escapeTitle = String,            // 夜の脱走の見出し。
        escapeSuffix = String,           // 脱走した株の名前に続く文。
        escapeWhy = String,              // なぜ逃げられたかを伝える一言。
        keysMove = String,               // キー帯に出す移動キーの呼び名。
        keysStart = String,              // キー帯に出す「はじめる」の呼び名。
        keysWork = String,               // キー帯に出す「さぎょう」の呼び名。
        keysNext = String,               // キー帯に出す「つぎへ」の呼び名。
        keysAssign = String              // キー帯に出す「わりあてる」の呼び名。
    }

    /// ゲーム調整値と表示文言を保存する監視対象パスを返す。
    pub def path(): String = "assets/sample.kind.json"

    /// Docが欠損または壊れている時に使う安全な既定値を返す。
    pub def defaults(): Doc =
        { version = 1,
          walkSpeed = 8.0,
          maxStamina = 12,
          startSeeds = 8,
          messageSeconds = 4.0,
          goalReady = 2,
          graceDays = 3,
          title = "マンドレイク農園（仮）",
          subtitle = "フェーズ1　耕す・まく・水やり・眠る",
          menuTitle = "農園手帳",
          menuPickSeed = "まく種",
          menuOpenShop = "みせを ひらく",
          menuSleep = "朝まで眠る",
          menuClose = "畑へ戻る",
          summarySeeds = "種の残り",
          summaryWatered = "今日の水やり",
          summaryReady = "収穫待ち",
          startMessage = "畑の区画を向いてSpaceで作業します。",
          menuMessage = "眠ると一日が進み、水やりした株が育ちます。",
          emptyTargetMessage = "畑の区画へ向いてください。",
          sleepMessage = "朝になりました。水やりしたマンドレイクが育ちます。",
          goalMessage = "収穫待ちが目標の数に届きました。引き抜いて戦いましょう。",
          tiredMessage ="もうくたくたです。手帳を開いて眠りましょう。",
          noSeedsMessage = "種袋が空です。朝まで眠りましょう。",
          wateredHint = "この区画は今日はもう湿っています。眠ると育ちます。",
          tillMessage = "固い土をやわらかく耕しました。",
          sowMessage = "畝にマンドレイクの種を埋めました。",
          waterSeedMessage = "水を吸って土の色が濃くなりました。",
          waterSproutMessage = "小さな芽が静かに水を飲みます。",
          waterYoungMessage = "土の下から根を打つ音がします。",
          hintTill = "Space：この区画を耕す",
          hintSow = "Space：マンドレイクの種をまく",
          hintWaterSeed = "Space：種に水をやる",
          hintWaterSprout = "Space：芽に水をやる",
          hintWaterYoung = "Space：ざわめく葉に水をやる",
          escapeTitle = "!! よなか、はたけが さわがしい……",
          escapeSuffix = "が つちから ぬけだした！",
          escapeWhy = "（のこり日数 0 の まま よるを むかえた）",
          keysMove = "やじるし／WASD",
          keysStart = "はじめる",
          keysWork = "さぎょう",
          keysNext = "つぎへ",
          keysAssign = "わりあてる" }

    /// JSON文字列からゲームDocを復元し、ルートが不正な時だけNoneを返す。
    pub def fromJson(text: String): Option[Doc] =
        DocJson.decodeObject(fromRoot, text)

    /// 各項目を個別に読み、欠けた項目だけを既定値へ戻す。
    def fromRoot(root: Map[String, Json]): Doc =
        let d = defaults();
        { version = JsonCodec.intOr("version", d#version, root),
          walkSpeed = JsonCodec.floatOr("walkSpeed", d#walkSpeed, root),
          maxStamina = JsonCodec.intOr("maxStamina", d#maxStamina, root),
          startSeeds = JsonCodec.intOr("startSeeds", d#startSeeds, root),
          messageSeconds = JsonCodec.floatOr("messageSeconds", d#messageSeconds, root),
          goalReady = JsonCodec.intOr("goalReady", d#goalReady, root),
          graceDays = JsonCodec.intOr("graceDays", d#graceDays, root),
          title = JsonCodec.stringOr("title", d#title, root),
          subtitle = JsonCodec.stringOr("subtitle", d#subtitle, root),
          menuTitle = JsonCodec.stringOr("menuTitle", d#menuTitle, root),
          menuPickSeed = JsonCodec.stringOr("menuPickSeed", d#menuPickSeed, root),
          menuOpenShop = JsonCodec.stringOr("menuOpenShop", d#menuOpenShop, root),
          menuSleep = JsonCodec.stringOr("menuSleep", d#menuSleep, root),
          menuClose = JsonCodec.stringOr("menuClose", d#menuClose, root),
          summarySeeds = JsonCodec.stringOr("summarySeeds", d#summarySeeds, root),
          summaryWatered = JsonCodec.stringOr("summaryWatered", d#summaryWatered, root),
          summaryReady = JsonCodec.stringOr("summaryReady", d#summaryReady, root),
          startMessage = JsonCodec.stringOr("startMessage", d#startMessage, root),
          menuMessage = JsonCodec.stringOr("menuMessage", d#menuMessage, root),
          emptyTargetMessage = JsonCodec.stringOr("emptyTargetMessage", d#emptyTargetMessage, root),
          sleepMessage = JsonCodec.stringOr("sleepMessage", d#sleepMessage, root),
          goalMessage = JsonCodec.stringOr("goalMessage", d#goalMessage, root),
          tiredMessage =JsonCodec.stringOr("tiredMessage", d#tiredMessage, root),
          noSeedsMessage = JsonCodec.stringOr("noSeedsMessage", d#noSeedsMessage, root),
          wateredHint = JsonCodec.stringOr("wateredHint", d#wateredHint, root),
          tillMessage = JsonCodec.stringOr("tillMessage", d#tillMessage, root),
          sowMessage = JsonCodec.stringOr("sowMessage", d#sowMessage, root),
          waterSeedMessage = JsonCodec.stringOr("waterSeedMessage", d#waterSeedMessage, root),
          waterSproutMessage = JsonCodec.stringOr("waterSproutMessage", d#waterSproutMessage, root),
          waterYoungMessage = JsonCodec.stringOr("waterYoungMessage", d#waterYoungMessage, root),
          hintTill = JsonCodec.stringOr("hintTill", d#hintTill, root),
          hintSow = JsonCodec.stringOr("hintSow", d#hintSow, root),
          hintWaterSeed = JsonCodec.stringOr("hintWaterSeed", d#hintWaterSeed, root),
          hintWaterSprout = JsonCodec.stringOr("hintWaterSprout", d#hintWaterSprout, root),
          hintWaterYoung = JsonCodec.stringOr("hintWaterYoung", d#hintWaterYoung, root),
          escapeTitle = JsonCodec.stringOr("escapeTitle", d#escapeTitle, root),
          escapeSuffix = JsonCodec.stringOr("escapeSuffix", d#escapeSuffix, root),
          escapeWhy = JsonCodec.stringOr("escapeWhy", d#escapeWhy, root),
          keysMove = JsonCodec.stringOr("keysMove", d#keysMove, root),
          keysStart = JsonCodec.stringOr("keysStart", d#keysStart, root),
          keysWork = JsonCodec.stringOr("keysWork", d#keysWork, root),
          keysNext = JsonCodec.stringOr("keysNext", d#keysNext, root),
          keysAssign = JsonCodec.stringOr("keysAssign", d#keysAssign, root) }

    /// ファイルや解析の失敗時に既定値へ戻しながらゲームDocを読む。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)
}

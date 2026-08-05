mod SampleDoc {
    use Util.Json.Json

    /// 農作業の調整値とプレイヤーに見える文言をまとめる。
    pub type alias Doc = {
        version = Int32,                 // Doc形式の版番号。
        walkSpeed = Float64,             // 1秒あたりのマス移動回数。
        maxStamina = Int32,              // 睡眠後に戻る体力の上限。
        startSeeds = Int32,              // 新しいゲームで持つ種の数。
        title = String,                  // 表紙の題名。
        subtitle = String,               // 表紙の副題。
        hint = String,                   // 表紙の操作案内。
        dayLabel = String,               // 日数表示の見出し。
        staminaLabel = String,           // 体力表示の見出し。
        seedsLabel = String,             // 種数表示の見出し。
        readyLabel = String,             // 収穫待ち数の見出し。
        menuTitle = String,              // 休息メニューの見出し。
        menuSeeds = String,              // 種袋確認の選択文。
        menuSleep = String,              // 睡眠の選択文。
        menuClose = String,              // メニューを閉じる選択文。
        seedCountPrefix = String,        // 種数を伝える文の前半。
        startMessage = String,           // プレイ開始時の案内文。
        menuMessage = String,            // メニューを開いた時の案内文。
        emptyTargetMessage = String,     // 畑を向いていない時の案内文。
        sleepMessage = String,           // 翌朝へ進んだ時の案内文。
        readyMessage = String,           // 収穫待ち区画を調べた時の案内文。
        tiredMessage = String,           // 体力不足時の案内文。
        noSeedsMessage = String,         // 種不足時の案内文。
        tillMessage = String,            // 耕した直後の文。
        sowMessage = String,             // 種をまいた直後の文。
        waterSeedMessage = String,       // 種へ水をやった直後の文。
        waterSproutMessage = String,     // 芽へ水をやった直後の文。
        waterYoungMessage = String,      // 若葉へ水をやった直後の文。
        hintTill = String,               // 未開墾区画への操作案内。
        hintSow = String,                // 耕した区画への操作案内。
        hintWaterSeed = String,          // 種入り区画への操作案内。
        hintWaterSprout = String,        // 芽の区画への操作案内。
        hintWaterYoung = String          // 若葉の区画への操作案内。
    }

    /// ゲーム調整値と表示文言を保存する監視対象パスを返す。
    pub def path(): String = "assets/sample.kind.json"

    /// Docが欠損または壊れている時に使う安全な既定値を返す。
    pub def defaults(): Doc =
        { version = 1,
          walkSpeed = 8.0,
          maxStamina = 12,
          startSeeds = 8,
          title = "マンドレイク農園（仮）",
          subtitle = "フェーズ1　耕す・まく・水やり・眠る",
          hint = "矢印/WASD：移動　Z：作業　Space：メニュー",
          dayLabel = "日目",
          staminaLabel = "体力",
          seedsLabel = "種",
          readyLabel = "収穫待ち",
          menuTitle = "農園手帳",
          menuSeeds = "種袋を調べる",
          menuSleep = "朝まで眠る",
          menuClose = "畑へ戻る",
          seedCountPrefix = "種袋の残り：",
          startMessage = "畑の区画を向いてZで作業します。",
          menuMessage = "眠ると一日が進み、水やりした株が育ちます。",
          emptyTargetMessage = "4×4の畑へ向いてください。",
          sleepMessage = "朝になりました。水やりしたマンドレイクが育ちます。",
          readyMessage = "引き抜けるほど育ちました。戦闘はフェーズ2で実装します。",
          tiredMessage = "もうくたくたです。メニューを開いて眠りましょう。",
          noSeedsMessage = "種袋が空です。袋を調べるか、朝まで眠りましょう。",
          tillMessage = "固い土をやわらかく耕しました。",
          sowMessage = "畝にマンドレイクの種を埋めました。",
          waterSeedMessage = "水を吸って土の色が濃くなりました。",
          waterSproutMessage = "小さな芽が静かに水を飲みます。",
          waterYoungMessage = "土の下から根を打つ音がします。",
          hintTill = "Z：この区画を耕す",
          hintSow = "Z：マンドレイクの種をまく",
          hintWaterSeed = "Z：種に水をやる",
          hintWaterSprout = "Z：芽に水をやる",
          hintWaterYoung = "Z：ざわめく葉に水をやる" }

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
          title = JsonCodec.stringOr("title", d#title, root),
          subtitle = JsonCodec.stringOr("subtitle", d#subtitle, root),
          hint = JsonCodec.stringOr("hint", d#hint, root),
          dayLabel = JsonCodec.stringOr("dayLabel", d#dayLabel, root),
          staminaLabel = JsonCodec.stringOr("staminaLabel", d#staminaLabel, root),
          seedsLabel = JsonCodec.stringOr("seedsLabel", d#seedsLabel, root),
          readyLabel = JsonCodec.stringOr("readyLabel", d#readyLabel, root),
          menuTitle = JsonCodec.stringOr("menuTitle", d#menuTitle, root),
          menuSeeds = JsonCodec.stringOr("menuSeeds", d#menuSeeds, root),
          menuSleep = JsonCodec.stringOr("menuSleep", d#menuSleep, root),
          menuClose = JsonCodec.stringOr("menuClose", d#menuClose, root),
          seedCountPrefix = JsonCodec.stringOr("seedCountPrefix", d#seedCountPrefix, root),
          startMessage = JsonCodec.stringOr("startMessage", d#startMessage, root),
          menuMessage = JsonCodec.stringOr("menuMessage", d#menuMessage, root),
          emptyTargetMessage = JsonCodec.stringOr("emptyTargetMessage", d#emptyTargetMessage, root),
          sleepMessage = JsonCodec.stringOr("sleepMessage", d#sleepMessage, root),
          readyMessage = JsonCodec.stringOr("readyMessage", d#readyMessage, root),
          tiredMessage = JsonCodec.stringOr("tiredMessage", d#tiredMessage, root),
          noSeedsMessage = JsonCodec.stringOr("noSeedsMessage", d#noSeedsMessage, root),
          tillMessage = JsonCodec.stringOr("tillMessage", d#tillMessage, root),
          sowMessage = JsonCodec.stringOr("sowMessage", d#sowMessage, root),
          waterSeedMessage = JsonCodec.stringOr("waterSeedMessage", d#waterSeedMessage, root),
          waterSproutMessage = JsonCodec.stringOr("waterSproutMessage", d#waterSproutMessage, root),
          waterYoungMessage = JsonCodec.stringOr("waterYoungMessage", d#waterYoungMessage, root),
          hintTill = JsonCodec.stringOr("hintTill", d#hintTill, root),
          hintSow = JsonCodec.stringOr("hintSow", d#hintSow, root),
          hintWaterSeed = JsonCodec.stringOr("hintWaterSeed", d#hintWaterSeed, root),
          hintWaterSprout = JsonCodec.stringOr("hintWaterSprout", d#hintWaterSprout, root),
          hintWaterYoung = JsonCodec.stringOr("hintWaterYoung", d#hintWaterYoung, root) }

    /// ファイルや解析の失敗時に既定値へ戻しながらゲームDocを読む。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)
}

mod BattleDoc {
    use Util.Json.Json

    /// 三すくみの効き方。どの手が何点動かすかをまとめる。
    pub type alias Rules = {
        playerAttack = Int32,  // たたかうで読み勝った時に与える量。
        guardCounter = Int32,  // まもるで受け止めた時に返す量。
        shoutDrop = Int32,     // さけぶで読み勝った時に下げる攻撃力。
        clashDamage = Int32,   // たたかう同士がぶつかった時に双方が受ける量。
        stunTurns = Int32,     // 反撃を受けた側が動けなくなるターン数。
        harvestCost = Int32,   // 引き抜きに要る体力。
        masterWins = Int32,    // この勝ち数に届くと、その種は戦わずに抜ける。
        masteredCost = Int32,  // 熟練収穫で使う体力。タダ働きにはしない。
        salvageRate = Float64, // 負け・逃げで手に入る満額への割合。
        fightRate = Float64,   // 相手がたたかうを選ぶ上限。
        guardRate = Float64    // 相手がまもるを選ぶ上限。ここから上はさけぶ。
    }

    /// 引き抜く前の確認に出る文言。
    pub type alias Prompt = {
        ask = String,      // 引き抜くかの問いかけ。
        strength = String, // 強さの目安の見出し。
        stamina = String,  // 残り体力の見出し。
        yes = String,      // 戦闘へ進む選択肢。
        no = String,       // 畑へ引き返す選択肢。
        masteredAsk = String,  // もう慣れた相手だと伝える文。名前に続く。
        masteredNote = String, // 戦わずに抜けることを伝える一言。
        masteredCost = String, // 熟練収穫で使う体力の一言。数は前に付く。
        masteredYes = String   // そのまま収穫する選択肢。
    }

    /// 戦闘画面に出る見出しと選択肢の文言。
    pub type alias Screen = {
        title = String,        // 三すくみの選択欄の見出し。
        commandFight = String, // たたかうの表示名。
        commandGuard = String, // まもるの表示名。
        commandShout = String, // さけぶの表示名。
        commandFlee = String,  // にげるの表示名。
        costFight = String,    // たたかうの相性の一言。
        costGuard = String,    // まもるの相性の一言。
        costShout = String,    // さけぶの相性の一言。
        costFlee = String,     // にげるの説明の一言。
        opening = String,      // 戦闘に入った最初のターンの文。
        playerLabel = String   // 自分側の体力欄の呼び名。
    }

    /// 1 ターンに何が起きたかを伝える文。三すくみの目の数だけ用意する。
    pub type alias Lines = {
        clash = String,              // たたかう同士がぶつかった。
        bothGuard = String,          // まもる同士で何も起きなかった。
        bothShout = String,          // さけぶ同士で双方の力が落ちた。
        fightHitsShout = String,     // さけぶ相手へたたかうが通った。
        guardCounters = String,      // たたかうを受け止めて反撃した。
        shoutDeafens = String,       // まもる相手へさけびが通り、耳鳴りで動けなくした。
        enemyFightHits = String,     // 読み負けて殴られた。
        enemyGuardCounters = String, // たたかうを受け止められて反撃を受けた。
        enemyShoutDeafens = String,  // 相手のさけびを至近で浴び、耳鳴りで動けない。
        playerStunned = String,      // ひるんでいて手を出せない。
        enemyStunned = String        // 相手がひるんでいて動けない。
    }

    /// 決着の知らせに出る文言。
    pub type alias Ending = {
        won = String,     // 倒して収穫した時の文。
        lost = String,    // 体力が尽きた時の文。
        fled = String,    // 手仕舞いした時の文。
        gain = String,    // 満額で収穫した行の見出し。
        salvage = String, // 負け・逃げで手に入る行の見出し。
        wake = String,      // 負けた翌朝に添える文。
        reaped = String,    // 戦わずに抜いた時の文。
        toMastery = String, // あと何勝で戦闘なしになるかの文。数は前に付く。
        worth = String      // 手取りに添える「そうとう」。金は夜の帳場で入る。
    }

    /// 引き抜きにまつわる、畑の画面に出る文言。
    pub type alias FieldText = {
        ready = String,          // 収穫待ち区画を調べた時の案内。
        hintPull = String,       // 収穫待ち区画を向いた時の操作案内。
        summaryGold = String,    // 手帳サマリーの所持金の見出し。
        summaryHarvest = String, // 手帳サマリーの収穫本数の見出し。
        masteredTag = String     // 慣れた相手に付ける札。勝ち数は出さない。
    }

    /// 引き抜いた先の戦闘の調整値と文言をまとめる。
    /// JSON 側のキーは入れ子にせず平らに並べる（Studio のスキーマが群を見た目だけで作るため）。
    /// ここで意味の単位ごとに束ねているのは、読む側が「相手の素性」「三すくみの効き方」
    /// 「どの画面の文言か」を一目で切り分けられるようにするため。
    pub type alias Doc = {
        version = Int32,      // Doc形式の版番号。
        rules = Rules,        // 三すくみの効き方。
        prompt = Prompt,      // 引き抜く前の確認の文言。
        screen = Screen,      // 戦闘画面の文言。
        lines = Lines,        // 1 ターンの経過を伝える文。
        ending = Ending,      // 決着の知らせの文言。
        fieldText = FieldText // 畑の画面に出る引き抜きの文言。
    }

    /// 戦闘の調整値と文言を保存する監視対象パスを返す。
    pub def path(): String = "assets/battle.kind.json"

    /// Docが欠損または壊れている時に使う安全な既定値を返す。
    pub def defaults(): Doc =
        { version = 1,
          rules = { playerAttack = 4, guardCounter = 3, shoutDrop = 2, clashDamage = 2,
                    stunTurns = 1, harvestCost = 2, masterWins = 5, masteredCost = 2,
                    salvageRate = 0.2,
                    fightRate = 0.45, guardRate = 0.75 },
          prompt = { ask = "を ひきぬきますか？",
                     strength = "つよさ の めやす",
                     stamina = "いまの 体力",
                     yes = "ひきぬく（せんとうへ）",
                     no = "やめておく",
                     masteredAsk = "は もう なれた あいて だ。",
                     masteredNote = "せんとう なし で ぬける",
                     masteredCost = "の たいりょくで しゅうかく",
                     masteredYes = "ひきぬく（そのまま しゅうかく）" },
          screen = { title = "こうどう ── 三すくみ",
                     commandFight = "たたかう",
                     commandGuard = "まもる",
                     commandShout = "さけぶ",
                     commandFlee = "にげる",
                     costFight = "さけぶ に かつ",
                     costGuard = "たたかう に かつ",
                     costShout = "まもる に かつ",
                     costFlee = "２わり で てじまい",
                     opening = "つちの なかから ひめいが きこえる！",
                     playerLabel = "おれ" },
          lines = { clash = "たがいの ひとふりが ぶつかった！",
                    bothGuard = "にらみあい。どちらも うごかない。",
                    bothShout = "さけびが かさなり、たがいの ちからが おちた。",
                    fightHitsShout = "さけぶ すきを ついて うちこんだ！",
                    guardCounters = "うけとめて はんげき！ あいてが ひるんだ。",
                    shoutDeafens = "かまえた みみに どなりこんだ！ あいては みみなりで うごけない。",
                    enemyFightHits = "さけんだ ところへ ねが とんできた！",
                    enemyGuardCounters = "はんげきを うけて 1ターン スタン！",
                    enemyShoutDeafens = "かまえた みみに ひめいが ひびく。みみなりで つぎが うごけない。",
                    playerStunned = "しびれて うごけない……",
                    enemyStunned = "あいては まだ ひるんでいる。" },
          ending = { won = "たおした！ ねを ひきぬいて しゅうかく。",
                     lost = "めのまえが まっくらに なった……",
                     fled = "てを はなして あとずさった。",
                     gain = "しゅうかく",
                     salvage = "きれはし",
                     wake = "きが つくと、いえの ベッドで あさを むかえていた。",
                     reaped = "なれた てつきで ひきぬいた！",
                     toMastery = "したら、せんとうなしで しゅうかく できる",
                     worth = "そうとう" },
          fieldText = { ready = "じゅうぶんに そだった。ひきぬけば たたかいになる。",
                        hintPull = "Space：ひきぬく（せんとうへ）",
                        summaryGold = "おかね",
                        summaryHarvest = "しゅうかく",
                        masteredTag = "せんとうなし" } }

    /// JSON文字列から戦闘Docを復元し、ルートが不正な時だけNoneを返す。
    pub def fromJson(text: String): Option[Doc] =
        DocJson.decodeObject(fromRoot, text)

    /// 平らなJSONを意味の単位ごとに束ね直す。欠けた項目だけを既定値へ戻す。
    def fromRoot(root: Map[String, Json]): Doc =
        { version = JsonCodec.intOr("version", defaults()#version, root),
          rules = rulesOf(root),
          prompt = promptOf(root),
          screen = screenOf(root),
          lines = linesOf(root),
          ending = endingOf(root),
          fieldText = fieldTextOf(root) }

    /// 三すくみの効き方を読む。
    def rulesOf(root: Map[String, Json]): Rules =
        let d = defaults()#rules;
        { playerAttack = JsonCodec.intOr("playerAttack", d#playerAttack, root),
          guardCounter = JsonCodec.intOr("guardCounter", d#guardCounter, root),
          shoutDrop = JsonCodec.intOr("shoutDrop", d#shoutDrop, root),
          clashDamage = JsonCodec.intOr("clashDamage", d#clashDamage, root),
          stunTurns = JsonCodec.intOr("stunTurns", d#stunTurns, root),
          harvestCost = JsonCodec.intOr("harvestCost", d#harvestCost, root),
          masterWins = JsonCodec.intOr("masterWins", d#masterWins, root),
          masteredCost = JsonCodec.intOr("masteredCost", d#masteredCost, root),
          salvageRate = JsonCodec.floatOr("salvageRate", d#salvageRate, root),
          fightRate = JsonCodec.floatOr("enemyFightRate", d#fightRate, root),
          guardRate = JsonCodec.floatOr("enemyGuardRate", d#guardRate, root) }

    /// 引き抜く前の確認の文言を読む。
    def promptOf(root: Map[String, Json]): Prompt =
        let d = defaults()#prompt;
        { ask = JsonCodec.stringOr("confirmPrompt", d#ask, root),
          strength = JsonCodec.stringOr("confirmStrength", d#strength, root),
          stamina = JsonCodec.stringOr("confirmStamina", d#stamina, root),
          yes = JsonCodec.stringOr("confirmYes", d#yes, root),
          no = JsonCodec.stringOr("confirmNo", d#no, root),
          masteredAsk = JsonCodec.stringOr("masteredAsk", d#masteredAsk, root),
          masteredNote = JsonCodec.stringOr("masteredNote", d#masteredNote, root),
          masteredCost = JsonCodec.stringOr("masteredCost", d#masteredCost, root),
          masteredYes = JsonCodec.stringOr("masteredYes", d#masteredYes, root) }

    /// 戦闘画面の文言を読む。
    def screenOf(root: Map[String, Json]): Screen =
        let d = defaults()#screen;
        { title = JsonCodec.stringOr("battleTitle", d#title, root),
          commandFight = JsonCodec.stringOr("commandFight", d#commandFight, root),
          commandGuard = JsonCodec.stringOr("commandGuard", d#commandGuard, root),
          commandShout = JsonCodec.stringOr("commandShout", d#commandShout, root),
          commandFlee = JsonCodec.stringOr("commandFlee", d#commandFlee, root),
          costFight = JsonCodec.stringOr("costFight", d#costFight, root),
          costGuard = JsonCodec.stringOr("costGuard", d#costGuard, root),
          costShout = JsonCodec.stringOr("costShout", d#costShout, root),
          costFlee = JsonCodec.stringOr("costFlee", d#costFlee, root),
          opening = JsonCodec.stringOr("battleOpening", d#opening, root),
          playerLabel = JsonCodec.stringOr("playerLabel", d#playerLabel, root) }

    /// 1 ターンの経過を伝える文を読む。
    def linesOf(root: Map[String, Json]): Lines =
        let d = defaults()#lines;
        { clash = JsonCodec.stringOr("lineClash", d#clash, root),
          bothGuard = JsonCodec.stringOr("lineBothGuard", d#bothGuard, root),
          bothShout = JsonCodec.stringOr("lineBothShout", d#bothShout, root),
          fightHitsShout = JsonCodec.stringOr("lineFightHitsShout", d#fightHitsShout, root),
          guardCounters = JsonCodec.stringOr("lineGuardCounters", d#guardCounters, root),
          shoutDeafens = JsonCodec.stringOr("lineShoutDeafens", d#shoutDeafens, root),
          enemyFightHits = JsonCodec.stringOr("lineEnemyFightHits", d#enemyFightHits, root),
          enemyGuardCounters =
              JsonCodec.stringOr("lineEnemyGuardCounters", d#enemyGuardCounters, root),
          enemyShoutDeafens =
              JsonCodec.stringOr("lineEnemyShoutDeafens", d#enemyShoutDeafens, root),
          playerStunned = JsonCodec.stringOr("linePlayerStunned", d#playerStunned, root),
          enemyStunned = JsonCodec.stringOr("lineEnemyStunned", d#enemyStunned, root) }

    /// 決着の知らせの文言を読む。
    def endingOf(root: Map[String, Json]): Ending =
        let d = defaults()#ending;
        { won = JsonCodec.stringOr("wonMessage", d#won, root),
          lost = JsonCodec.stringOr("lostMessage", d#lost, root),
          fled = JsonCodec.stringOr("fledMessage", d#fled, root),
          gain = JsonCodec.stringOr("resultGain", d#gain, root),
          salvage = JsonCodec.stringOr("resultSalvage", d#salvage, root),
          wake = JsonCodec.stringOr("resultWake", d#wake, root),
          reaped = JsonCodec.stringOr("reapedMessage", d#reaped, root),
          toMastery = JsonCodec.stringOr("toMasteryMessage", d#toMastery, root),
          worth = JsonCodec.stringOr("resultWorth", d#worth, root) }

    /// 畑の画面に出る引き抜きの文言を読む。
    def fieldTextOf(root: Map[String, Json]): FieldText =
        let d = defaults()#fieldText;
        { ready = JsonCodec.stringOr("readyMessage", d#ready, root),
          hintPull = JsonCodec.stringOr("hintPull", d#hintPull, root),
          summaryGold = JsonCodec.stringOr("summaryGold", d#summaryGold, root),
          summaryHarvest = JsonCodec.stringOr("summaryHarvest", d#summaryHarvest, root),
          masteredTag = JsonCodec.stringOr("masteredTag", d#masteredTag, root) }

    /// ファイルや解析の失敗時に既定値へ戻しながら戦闘Docを読む。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)
}

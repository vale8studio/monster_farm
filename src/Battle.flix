// 引き抜いた先の三すくみの読み合いだけを持つ。畑・体力・フェーズは World の仕事で、
// ここは「両者が同時に出した手から、このターン何が起きたか」を決めることに専念する。
// たたかう ＞ さけぶ ＞ まもる ＞ たたかう。
mod Battle {

    /// 三すくみで同時に出す手を表す。
    pub enum Hand with Eq {
        case Fight // 相手の体力を削る。
        case Guard // たたかうを受け止めて反撃し、相手をひるませる。
        case Shout // 相手の攻撃力を下げる。
    }

    /// 戦闘画面で選べる項目を表す。
    pub enum Command with Eq {
        case Choose(Hand) // 三すくみの手を出す。
        case Flee         // 取り分を減らして手仕舞いする。
    }

    /// 決着のつき方を表す。
    pub enum Outcome with Eq, ToString {
        case Won    // 倒して満額で収穫した。
        case Lost   // 体力が尽きた。
        case Fled   // 自分から手を引いた。
        case Reaped // もう慣れた相手なので、戦わずに満額で抜いた。
    }

    /// この1戦の前提。三すくみの効き方（Doc）・相手の素性（図鑑の1行）・
    /// 買った道具の効き目を1つに束ねる。World が組み立てて Battle へ渡す。
    pub type alias Setup = {
        rules = BattleDoc.Rules,        // 三すくみの効き方。
        lines = BattleDoc.Lines,        // 経過を伝える文。
        species = MandrakeDoc.Species,  // 相手の素性。
        attackBonus = Int32,            // 道具で上乗せする攻撃力。
        damageCut = Int32               // 道具で差し引く被害。
    }

    /// 1 戦のあいだだけ持つ状態をまとめる。こちらの体力は畑と共通のゲージなので
    /// ここには持たず、World の stamina を直接削る。
    pub type alias State = {
        cell = Grid.Cell,   // 引き抜いている区画。
        speciesId = String, // 引き抜いている種。
        enemyHp = Int32,    // 相手の残り体力。
        turn = Int32,       // 何ターン目か。相手の手はこの番号から決まる。
        heroStun = Int32,   // こちらが動けない残りターン数。
        enemyStun = Int32,  // 相手が動けない残りターン数。
        heroDrop = Int32,   // 叫びで下がったこちらの攻撃力。
        enemyDrop = Int32,  // 叫びで下がった相手の攻撃力。
        line = String       // 直前のターンに起きたことの文。
    }

    /// 1 ターンで動いた量をまとめる。誰の体力がいくつ減り、誰がひるみ、
    /// 誰の攻撃力が落ちたか。State への反映は exchange が行う。
    pub type alias Blow = {
        enemyDamage = Int32, // 相手の体力から引く量。
        heroDamage = Int32,  // こちらの体力から引く量。
        enemyStun = Int32,   // 相手に与えるひるみのターン数。
        heroStun = Int32,    // こちらが受けるひるみのターン数。
        enemyDrop = Int32,   // 相手の攻撃力を下げる量。
        heroDrop = Int32,    // こちらの攻撃力が下がる量。
        line = String        // このターンに起きたことの文。
    }

    /// 1 ターン進めた結果。State は次のターンの状態、heroDamage は
    /// World の体力ゲージから引く量。
    pub type alias Turn = {
        state = State,      // ターン後の戦闘状態。
        heroDamage = Int32  // こちらの体力から引く量。
    }

    /// 指定した区画で戦いを始める状態を作る。
    pub def start(setup: Setup, cell: Grid.Cell, opening: String): State =
        { cell = cell, speciesId = setup#species#id, enemyHp = setup#species#hp, turn = 0,
          heroStun = 0, enemyStun = 0, heroDrop = 0, enemyDrop = 0, line = opening }

    /// 戦闘画面に並べる行動を表示順で返す。読み合いの 3 手が先で、手仕舞いが最後。
    pub def commands(): List[Command] =
        Command.Choose(Hand.Fight) :: Command.Choose(Hand.Guard)
            :: Command.Choose(Hand.Shout) :: Command.Flee :: Nil

    /// 行動をDocで編集できる表示名へ変換する。
    pub def commandLabel(command: Command, doc: BattleDoc.Doc): String =
        match command {
            case Command.Choose(Hand.Fight) => doc#screen#commandFight
            case Command.Choose(Hand.Guard) => doc#screen#commandGuard
            case Command.Choose(Hand.Shout) => doc#screen#commandShout
            case Command.Flee               => doc#screen#commandFlee
        }

    /// 行動の右に添える相性の一言を返す。
    pub def commandCost(command: Command, doc: BattleDoc.Doc): String =
        match command {
            case Command.Choose(Hand.Fight) => doc#screen#costFight
            case Command.Choose(Hand.Guard) => doc#screen#costGuard
            case Command.Choose(Hand.Shout) => doc#screen#costShout
            case Command.Flee               => doc#screen#costFlee
        }

    /// カーソルの位置にある行動を返す。範囲外はたたかうへ倒す。
    pub def selected(cursor: Int32): Command =
        List.drop(cursor, commands())
            |> List.head
            |> Option.getWithDefault(Command.Choose(Hand.Fight))

    /// 三すくみの勝敗。1 = 手 a の勝ち、-1 = 手 b の勝ち、0 = あいこ。
    pub def beats(a: Hand, b: Hand): Int32 =
        match (a, b) {
            case (Hand.Fight, Hand.Shout) => 1
            case (Hand.Guard, Hand.Fight) => 1
            case (Hand.Shout, Hand.Guard) => 1
            case (Hand.Shout, Hand.Fight) => -1
            case (Hand.Fight, Hand.Guard) => -1
            case (Hand.Guard, Hand.Shout) => -1
            case _                        => 0
        }

    /// 相手の手をターン番号と区画から決める。乱数を使わないので、同じ戦いは
    /// 何度焼いても同じ手順になる（理由は engine の Hash01 の doc コメント）。
    pub def enemyHand(setup: Setup, state: State): Hand =
        let roll = Hash01.at(state#turn, state#cell#x * 31 + state#cell#y);
        if (roll < setup#rules#fightRate) Hand.Fight
        else if (roll < setup#rules#guardRate) Hand.Guard
        else Hand.Shout

    /// 何も起きなかったターンを表す。各 Blow はここから必要な欄だけを書き換える。
    def calm(line: String): Blow =
        { enemyDamage = 0, heroDamage = 0, enemyStun = 0, heroStun = 0,
          enemyDrop = 0, heroDrop = 0, line = line }

    /// こちらの攻撃力。道具のぶんを足し、叫びで落ちたぶんを引く。必ず 1 は通す。
    def heroPower(setup: Setup, state: State): Int32 =
        Int32.max(1, setup#rules#playerAttack + setup#attackBonus - state#heroDrop)

    /// 受ける量。相手の攻撃力から叫びで落ちたぶんと道具の守りを引く。必ず 1 は通る。
    def enemyPower(setup: Setup, state: State): Int32 =
        Int32.max(1, setup#species#attack - state#enemyDrop - setup#damageCut)

    /// 両者が手を出せるターンを解決する。
    def opposed(hand: Hand, enemy: Hand, setup: Setup, state: State): Blow =
        let rules = setup#rules;
        let lines = setup#lines;
        match beats(hand, enemy) {
            case 1 => match hand {
                case Hand.Fight => { enemyDamage = heroPower(setup, state)
                                     | calm(lines#fightHitsShout) }
                case Hand.Guard => { enemyDamage = rules#guardCounter, enemyStun = rules#stunTurns
                                     | calm(lines#guardCounters) }
                case Hand.Shout => { enemyStun = rules#stunTurns | calm(lines#shoutDeafens) }
            }
            case -1 => match enemy {
                case Hand.Fight => { heroDamage = enemyPower(setup, state)
                                     | calm(lines#enemyFightHits) }
                case Hand.Guard => { heroDamage = rules#guardCounter, heroStun = rules#stunTurns
                                     | calm(lines#enemyGuardCounters) }
                case Hand.Shout => { heroStun = rules#stunTurns | calm(lines#enemyShoutDeafens) }
            }
            case _ => match hand {
                case Hand.Fight => { enemyDamage = rules#clashDamage, heroDamage = rules#clashDamage
                                     | calm(lines#clash) }
                case Hand.Guard => calm(lines#bothGuard)
                case Hand.Shout => { enemyDrop = rules#shoutDrop, heroDrop = rules#shoutDrop
                                     | calm(lines#bothShout) }
            }
        }

    /// 相手がひるんでいて、こちらの手だけが通るターンを解決する。
    def heroAlone(hand: Hand, setup: Setup, state: State): Blow =
        let line = setup#lines#enemyStunned;
        match hand {
            case Hand.Fight => { enemyDamage = heroPower(setup, state) | calm(line) }
            case Hand.Guard => calm(line)
            case Hand.Shout => { enemyDrop = setup#rules#shoutDrop | calm(line) }
        }

    /// こちらがひるんでいて、相手の手だけが通るターンを解決する。
    def enemyAlone(enemy: Hand, setup: Setup, state: State): Blow =
        let line = setup#lines#playerStunned;
        match enemy {
            case Hand.Fight => { heroDamage = enemyPower(setup, state) | calm(line) }
            case Hand.Guard => calm(line)
            case Hand.Shout => { heroDrop = setup#rules#shoutDrop | calm(line) }
        }

    /// このターンに起きたことを決める。ひるんでいる側は手を出せず、
    /// 相手の手だけが一方的に通る。
    pub def blowOf(hand: Hand, setup: Setup, state: State): Blow =
        let enemy = enemyHand(setup, state);
        match (state#heroStun <= 0, state#enemyStun <= 0) {
            case (true, true)   => opposed(hand, enemy, setup, state)
            case (true, false)  => heroAlone(hand, setup, state)
            case (false, true)  => enemyAlone(enemy, setup, state)
            case (false, false) => calm(setup#lines#playerStunned)
        }

    /// 1 ターン進める。ひるみは今回ぶんを 1 減らしてから新しいひるみを足すので、
    /// まもるを反撃で崩された側と、まもるへ叫びを浴びた側は、次の 1 ターンを棒に振る。
    pub def exchange(hand: Hand, setup: Setup, state: State): Turn =
        let blow = blowOf(hand, setup, state);
        { state =
            { enemyHp = state#enemyHp - blow#enemyDamage,
              turn = state#turn + 1,
              heroStun = Int32.max(0, state#heroStun - 1) + blow#heroStun,
              enemyStun = Int32.max(0, state#enemyStun - 1) + blow#enemyStun,
              heroDrop = state#heroDrop + blow#heroDrop,
              enemyDrop = state#enemyDrop + blow#enemyDrop,
              line = blow#line | state },
          heroDamage = blow#heroDamage }

    /// 満額に取り分の割合を掛けた、負け・逃げの手取りを返す。
    pub def salvage(setup: Setup): Int32 =
        Float64.floor(Int32.toFloat64(setup#species#price) * setup#rules#salvageRate)
            |> Float64.tryToInt32
            |> Option.getWithDefault(0)

    /// 決着に応じて手に入るお金を返す。
    pub def reward(outcome: Outcome, setup: Setup): Int32 =
        match outcome {
            case Outcome.Won    => setup#species#price
            case Outcome.Reaped => setup#species#price
            case _              => salvage(setup)
        }

    /// 決着を伝える文を返す。
    pub def outcomeMessage(outcome: Outcome, doc: BattleDoc.Doc): String =
        match outcome {
            case Outcome.Won    => doc#ending#won
            case Outcome.Lost   => doc#ending#lost
            case Outcome.Fled   => doc#ending#fled
            case Outcome.Reaped => doc#ending#reaped
        }

    /// 結果画面で手取りに添える見出しを返す。
    pub def rewardLabel(outcome: Outcome, doc: BattleDoc.Doc): String =
        match outcome {
            case Outcome.Won    => doc#ending#gain
            case Outcome.Reaped => doc#ending#gain
            case _              => doc#ending#salvage
        }

    /// 収穫として数える決着かを判定する。負けと逃げは株を取り逃がしている。
    pub def harvests(outcome: Outcome): Bool =
        outcome == Outcome.Won or outcome == Outcome.Reaped
}

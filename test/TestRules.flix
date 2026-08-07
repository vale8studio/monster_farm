// 描画座標ではなく、農作業と一日の進行ルールだけを確認する。
mod TestRules {

    /// テストで共通利用する畑の調整値を返す。
    def d(): SampleDoc.Doc = SampleDoc.defaults()

    /// テストで共通利用する戦闘の調整値を返す。
    def b(): BattleDoc.Doc = BattleDoc.defaults()

    /// テストで共通利用する借金の調整値を返す。
    def e(): EconomyDoc.Doc = EconomyDoc.defaults()

    /// テストで共通利用するキー割り当ての調整値を返す。
    def c(): ControlsDoc.Doc = ControlsDoc.defaults()

    /// テストで共通利用する、道具なしで最初の種と戦う前提を返す。
    def setup(): Battle.Setup =
        { rules = b()#rules, lines = b()#lines,
          species = MandrakeDoc.first(MandrakeDoc.defaults()),
          attackBonus = 0, damageCut = 0 }

    /// 最初に持っている種の残り数を返す。
    def heldSeeds(w: World.World): Int32 =
        World.seedsOf(w#seedChoice, w)

    /// テストで共通利用する Doc 一式を返す。
    def docs(): World.Docs =
        { sample = d(), battle = b(), mandrake = MandrakeDoc.defaults(),
          shop = ShopDoc.defaults(), economy = EconomyDoc.defaults(),
          controls = ControlsDoc.defaults() }

    /// タイトルを決定して、すぐ操作できる初期状態を作る。
    def playing(): World.World =
        World.initial(docs(), ThemeDoc.defaults(), PxSpriteDoc.empty(),
            ShaderDoc.demoSurface(), MapDoc.defaults(), World.emptyFx())
            |> World.confirm

    /// 主人公が現在向いている区画の状態を返す。
    def targetState(w: World.World): String =
        World.plotAt(World.targetCell(w), w)
            |> Option.map(p -> World.plotStateName(p#state))
            |> Option.getWithDefault("wild")

    /// 耕す、種をまく、水をやる、眠るの順で芽へ進むことを確認する。
    @Test
    def testFirstDayProducesSprout(): Unit \ Assert =
        let w0 = playing();
        let w1 = World.workTarget(w0);
        let w2 = World.workTarget(w1);
        let w3 = World.workTarget(w2);
        let w4 = World.sleep(w3);
        Assert.assertEq(expected = ("sprout", d()#startSeeds - 1, d()#maxStamina),
            (targetState(w4), heldSeeds(w4), w4#stamina))

    /// 水やりと睡眠を三日分繰り返すと収穫待ちになることを確認する。
    @Test
    def testWateredCropReachesReady(): Unit \ Assert =
        let w0 = playing() |> World.workTarget |> World.workTarget |> World.workTarget |> World.sleep;
        let w1 = w0 |> World.workTarget |> World.sleep;
        let w2 = w1 |> World.workTarget |> World.sleep;
        Assert.assertEq(expected = ("ready", 1), (targetState(w2), World.readyCount(w2)))

    /// 体力不足では区画も種も変化しないことを確認する。
    @Test
    def testTiredWorkDoesNotChangePlot(): Unit \ Assert =
        let w0 = { stamina = 0 | playing() };
        let w1 = World.workTarget(w0);
        Assert.assertEq(expected = ("wild", d()#startSeeds, 0),
            (targetState(w1), heldSeeds(w1), w1#stamina))

    /// 種切れでは種まきが空振りし、区画も体力も変わらないことを確認する。
    @Test
    def testSowWithoutSeedsIsNoOp(): Unit \ Assert =
        let tilled = playing() |> World.workTarget;
        let w0 = { seeds = Map#{tilled#seedChoice => 0} | tilled };
        let w1 = World.workTarget(w0);
        Assert.assertEq(expected = ("tilled", w0#stamina, d()#noSeedsMessage),
            (targetState(w1), w1#stamina, w1#message))

    /// 耕しの体力が 1 足りないだけでも区画が変わらないことを確認する。
    @Test
    def testTillNeedsFullCost(): Unit \ Assert =
        let w0 = { stamina = World.baseTillCost() - 1 | playing() };
        let w1 = World.workTarget(w0);
        Assert.assertEq(expected = ("wild", World.baseTillCost() - 1),
            (targetState(w1), w1#stamina))

    /// 水やりしていない区画は眠っても育たないことを確認する。
    @Test
    def testUnwateredDoesNotGrow(): Unit \ Assert =
        let sown = playing() |> World.workTarget |> World.workTarget;
        Assert.assertEq(expected = "seeded", targetState(World.sleep(sown)))

    /// 水やり済みの区画への再作業は体力を消費しないことを確認する。
    @Test
    def testRewateringCostsNothing(): Unit \ Assert =
        let watered = playing() |> World.workTarget |> World.workTarget |> World.workTarget;
        let again = World.workTarget(watered);
        Assert.assertEq(expected = (watered#stamina, d()#wateredHint),
            (again#stamina, again#message))

    /// 収穫待ちが目標へ初めて届いた朝だけ達成の文になることを確認する。
    @Test
    def testGoalCrossingShowsGoalMessage(): Unit \ Assert =
        let w0 = playing();
        let target = World.targetCell(w0);
        let promoted = w0#plots |> List.zipWithIndex |> List.map(entry -> {
            let (i, p) = entry;
            if (World.sameCell(p#cell, target))
                { state = World.PlotState.Young, watered = true | p }
            else if (i < d()#goalReady - 1)
                { state = World.PlotState.Ready, daysLeft = d()#graceDays | p }
            else p
        });
        let morning = World.sleep({ plots = promoted | w0 });
        Assert.assertEq(expected = (d()#goalMessage, d()#sleepMessage),
            (morning#message, World.sleep(morning)#message))

    /// 体力が足りない時の操作案内は眠りへ誘導する文になることを確認する。
    @Test
    def testHintTurnsTiredWhenLowStamina(): Unit \ Assert =
        let w0 = { stamina = World.baseTillCost() - 1 | playing() };
        Assert.assertEq(expected = d()#tiredMessage, World.hintFor(w0))

    /// 帳場を素通りして翌朝まで進める。眠るは帳場を1枚はさむようになったので、
    /// 「返さずに寝る」を選んでから朝を迎える。
    def restUntilMorning(w: World.World): World.World =
        let ledger = World.confirm(World.toggleMenu(w) |> moveTo(World.MenuItem.Sleep));
        let skipAt = List.length(World.ledgerChoices(ledger)) - 1;
        World.confirm(List.range(0, skipAt)
            |> List.foldLeft((next, _) -> World.moveCursor(1, next), ledger))

    /// 手帳のカーソルを指定の項目まで送る。
    def moveTo(item: World.MenuItem, w: World.World): World.World =
        let at = World.menuItems() |> List.indexOf(item) |> Option.getWithDefault(0);
        List.range(0, at) |> List.foldLeft((next, _) -> World.moveCursor(1, next), w)

    /// 手帳で Enter を押すと「閉じる」ではなく選択中の項目が実行されることを確認する。
    /// 「朝まで眠る」までカーソルを送ってから押し、帳場が開くかで見る。
    @Test
    def testMenuEnterConfirmsSelection(): Unit \ Assert =
        let menu = moveTo(World.MenuItem.Sleep, World.toggleMenu(playing()));
        let frame = App.frameOf({ prev = Set.empty() },
            { current = Set#{GameEngine.Key.Enter} }, 0.016,
            { x = World.width(), y = World.height() },
            { prevCursor = None, cursor = { x = 0.0, y = 0.0 } },
            { prevDown = false, down = false, wheel = 0.0 });
        let after = Controls.step(frame, menu);
        Assert.assertEq(expected = true, after#phase == World.Phase.Ledger)

    /// 間取りで物が置かれたマスへは歩けず、開始マスには立てることを確認する。
    @Test
    def testMapBlocksOccupiedCells(): Unit \ Assert =
        let w = playing();
        let barnCell = MapDoc.cellsOf(w#map, "barn")
            |> List.head |> Option.getWithDefault({ x = 0, y = 0 });
        Assert.assertEq(expected = (false, true),
            (World.walkable(barnCell, w), World.walkable(World.startCell(w#map), w)))

    /// 買う前の畑は「買う前の広さ」ぶんしか無く、間取りの P すべてではないことを確認する。
    /// P は畑になりうる最大の広さで、耕せるのは買った段までの範囲だけ。
    @Test
    def testFieldStartsAtTheBaseSize(): Unit \ Assert =
        let w = playing();
        let base = ShopDoc.defaults()#base;
        Assert.assertEq(expected = (base#fieldCols * base#fieldRows, true),
            (List.length(w#plots),
             List.length(w#plots) < List.length(MapDoc.cellsOf(w#map, "plot"))))

    // ── 向きと移動 ──

    /// 向いていない方向を入力したら、その場で向きだけ変わることを確認する。
    @Test
    def testFacingTurnsInPlace(): Unit \ Assert =
        let w = { facing = Dir4.Up | playing() };
        let turned = World.stepOnce(Dir4.Left, w);
        Assert.assertEq(expected = (true, true),
            (turned#facing == Dir4.Left, World.sameCell(turned#hero, w#hero)))

    /// 向いている方向を入力したら、正面のマスへ進むことを確認する。
    @Test
    def testFacingDirectionMovesForward(): Unit \ Assert =
        let w = { facing = Dir4.Up | playing() };
        let moved = World.stepOnce(Dir4.Up, w);
        Assert.assertEq(expected = (true, true),
            (moved#facing == Dir4.Up, World.sameCell(moved#hero, Grid.neighborOf(w#hero, Dir4.Up))))

    /// 進めない向きへ同じ方向を入力しても、向きも位置も変わらないことを確認する。
    @Test
    def testBlockedForwardKeepsEverything(): Unit \ Assert =
        let w = playing();
        let wall = MapDoc.cellsOf(w#map, "barn") |> List.head
            |> Option.getWithDefault({ x = 0, y = 0 });
        let facing = { hero = { x = wall#x, y = wall#y + 1 }, facing = Dir4.Up | w };
        let blocked = World.stepOnce(Dir4.Up, facing);
        Assert.assertEq(expected = (true, true),
            (blocked#facing == Dir4.Up, World.sameCell(blocked#hero, facing#hero)))

    // ── 引き抜く（確認 → 三すくみ → 決着） ──

    /// 正面の区画を収穫待ちまで進めた状態を作る。
    def ripe(): World.World =
        let w = playing();
        let target = World.targetCell(w);
        { plots = w#plots |> List.map(p ->
            if (World.sameCell(p#cell, target))
                { state = World.PlotState.Ready, watered = false,
                  daysLeft = d()#graceDays, species = "kanzo" | p }
            else p) | w }

    /// 相手を残り体力 1 まで削った戦闘中の状態を作る。次の一撃で決着がつく。
    def cornered(): World.World =
        let confirmed = World.confirm(World.confirm(ripe()));
        { battle = confirmed#battle |> Option.map(state -> { enemyHp = 1 | state }) | confirmed }

    /// 三すくみの相性が たたかう＞さけぶ＞まもる＞たたかう の輪になっていることを、
    /// 9 通りすべてで確認する。
    ///
    ///        たたかう  まもる  さけぶ   ← 相手
    ///  たたかう   0      -1      1
    ///  まもる     1       0     -1
    ///  さけぶ    -1       1      0
    @Test
    def testRockPaperScissorsFormsACycle(): Unit \ Assert =
        let hands = Battle.Hand.Fight :: Battle.Hand.Guard :: Battle.Hand.Shout :: Nil;
        Assert.assertEq(
            expected = (0 :: -1 :: 1 :: Nil) ::: (1 :: 0 :: -1 :: Nil) ::: (-1 :: 1 :: 0 :: Nil),
            hands |> List.flatMap(mine -> hands |> List.map(theirs -> Battle.beats(mine, theirs))))

    /// 収穫待ちの区画を調べると確認画面へ移り、まだ体力は減らないことを確認する。
    @Test
    def testPullOpensConfirmWithoutSpending(): Unit \ Assert =
        let asked = World.confirm(ripe());
        Assert.assertEq(expected = (true, ripe()#stamina, true),
            (asked#phase == World.Phase.Confirm, asked#stamina, Option.isEmpty(asked#battle) == false))

    /// 確認で「やめておく」を選ぶと畑へ戻り、株も体力もそのまま残ることを確認する。
    @Test
    def testDecliningKeepsTheCrop(): Unit \ Assert =
        let declined = World.confirm(World.moveCursor(1, World.confirm(ripe())));
        Assert.assertEq(expected = (true, "ready", ripe()#stamina),
            (declined#phase == World.Phase.Play, targetState(declined), declined#stamina))

    /// 確認で引き抜くと戦闘へ移り、引き抜きぶんの体力だけが減ることを確認する。
    @Test
    def testAcceptingEntersBattleAtACost(): Unit \ Assert =
        let fighting = World.confirm(World.confirm(ripe()));
        Assert.assertEq(expected = (true, ripe()#stamina - b()#rules#harvestCost),
            (fighting#phase == World.Phase.Battle, fighting#stamina))

    /// 相手を倒すと満額が今日の帳面に積まれ、区画が耕した土へ戻ることを確認する。
    /// 抜いた時点ではまだ金にならない — 出荷は夜の帳場。
    @Test
    def testWinningHarvestsForFullPrice(): Unit \ Assert =
        let won = World.confirm(cornered());
        Assert.assertEq(
            expected = (Some(Battle.Outcome.Won), setup()#species#price, 0, 1, "tilled"),
            (won#outcome, won#todayValue, won#gold, won#harvested, targetState(won)))

    /// 逃げると満額の 2 割だけが積まれ、収穫本数は増えないことを確認する。
    @Test
    def testFleeingPaysTheSalvageShare(): Unit \ Assert =
        let fled = World.confirm(World.moveCursor(3, cornered()));
        Assert.assertEq(
            expected = (Some(Battle.Outcome.Fled), Battle.salvage(setup()), 0, "tilled"),
            (fled#outcome, fled#todayValue, fled#harvested, targetState(fled)))

    /// 体力が尽きると負けになり、2 割を手にしたまま翌朝から再開できることを確認する。
    /// 死なない — 失うのは一日という時間だけ。
    @Test
    def testLosingWakesUpNextMorningWithSalvage(): Unit \ Assert =
        let doomed = { stamina = 1 | cornered() };
        let lost = World.confirm(World.moveCursor(2, doomed));
        let morning = World.confirm(lost);
        Assert.assertEq(
            expected = (Some(Battle.Outcome.Lost), Battle.salvage(setup()),
                        doomed#day + 1, d()#maxStamina, true),
            (lost#outcome, lost#todayValue, morning#day, morning#stamina,
             morning#phase == World.Phase.Play))

    /// まもるでたたかうを受け止めると、反撃が入って相手が次のターン動けなくなることを
    /// 確認する。相手の手はターン番号から決まるので、たたかうを出す番号を選んで確かめる。
    @Test
    def testGuardCountersAndStunsTheAttacker(): Unit \ Assert =
        let fighting = World.confirm(World.confirm(ripe()));
        let state = fighting#battle
            |> Option.getWithDefault(Battle.start(setup(), { x = 0, y = 0 }, ""));
        let attacking = { turn = attackingTurn(state) | state };
        let turn = Battle.exchange(Battle.Hand.Guard, setup(), attacking);
        Assert.assertEq(
            expected = (attacking#enemyHp - b()#rules#guardCounter, b()#rules#stunTurns, 0),
            (turn#state#enemyHp, turn#state#enemyStun, turn#heroDamage))

    /// まもるへ さけぶ を当てると、耳鳴りで相手が次のターン動けなくなることを確認する。
    /// 力を削るのではなく、無防備な 1 ターンを作る手にする。
    @Test
    def testShoutDeafensTheGuard(): Unit \ Assert =
        let state = { turn = guardingTurn(Battle.start(setup(), { x = 4, y = 4 }, "")) |
                      Battle.start(setup(), { x = 4, y = 4 }, "") };
        let turn = Battle.exchange(Battle.Hand.Shout, setup(), state);
        Assert.assertEq(
            expected = (b()#rules#stunTurns, state#enemyDrop, b()#lines#shoutDeafens),
            (turn#state#enemyStun, turn#state#enemyDrop, turn#state#line))

    /// 相手がまもるを出す最初のターン番号を探す。
    def guardingTurn(state: Battle.State): Int32 =
        List.range(0, 64)
            |> List.find(turn ->
                Battle.enemyHand(setup(), { turn = turn | state }) == Battle.Hand.Guard)
            |> Option.getWithDefault(0)

    /// 相手がたたかうを出す最初のターン番号を探す。
    def attackingTurn(state: Battle.State): Int32 =
        List.range(0, 64)
            |> List.find(turn ->
                Battle.enemyHand(setup(), { turn = turn | state }) == Battle.Hand.Fight)
            |> Option.getWithDefault(0)

    // ── 店（画面 9・10） ──

    /// 手帳から店を開き、指定した分類の棚でカーソルを指定の行へ動かした状態を作る。
    def shopping(category: String, row: Int32, gold: Int32, debt: Int32): World.World =
        let menu = World.toggleMenu({ gold = gold, debt = debt | playing() })
            |> moveTo(World.MenuItem.OpenShop);
        let shelves = World.confirm(menu);
        let at = shelves#shopDoc#categories |> List.zipWithIndex
            |> List.flatMap(entry -> {
                let (index, cat) = entry;
                if (cat#id == category) index :: Nil else Nil
            })
            |> List.head |> Option.getWithDefault(0);
        let opened = World.confirm(List.range(0, at)
            |> List.foldLeft((w, _) -> World.moveCursor(1, w), shelves));
        List.range(0, row) |> List.foldLeft((w, _) -> World.moveCursor(1, w), opened)

    /// 指定した系統の指定した段の品を返す。
    def gradeOf(line: String, grade: Int32): ShopDoc.Gear =
        ShopDoc.defaults()#gear
            |> List.filter(item -> item#line == line and item#grade == grade)
            |> List.head
            |> Option.getWithDefault(
                List.head(ShopDoc.defaults()#gear)
                    |> Option.getWithDefault(
                        { id = "", name = "", category = "", line = "", grade = 0, price = 0,
                          unlockAt = 0.0, attackBonus = 0, damageCut = 0, tillDiscount = 0,
                          waterRange = 0, waterCost = 0, fieldCols = 0, fieldRows = 0,
                          salesMultiplier = 0.0, sprite = "", effect = "" }))

    /// 手帳の「みせを ひらく」で分類の一覧が開き、選ぶと棚に入ることを確認する。
    @Test
    def testMenuOpensShopInTwoSteps(): Unit \ Assert =
        let shelves = World.confirm(
            World.toggleMenu(playing()) |> moveTo(World.MenuItem.OpenShop));
        Assert.assertEq(expected = (true, true),
            (shelves#phase == World.Phase.ShopMenu,
             shopping("seed", 0, 0, e()#debtStart)#phase == World.Phase.Shop))

    /// タネを買うと、お金が値段ぶん減って袋が1粒増え、まく種がそれに替わることを確認する。
    /// 当帰は返済率が届いて初めて棚に並ぶので、借金を半分返した状態で開く。
    @Test
    def testBuyingASeedFillsTheBagAndSwitchesChoice(): Unit \ Assert =
        let rows = MandrakeDoc.defaults()#rows;
        let second = List.drop(1, rows) |> List.head
            |> Option.getWithDefault(MandrakeDoc.first(MandrakeDoc.defaults()));
        let before = shopping("seed", 1, 1000, e()#debtStart / 2);
        let after = World.confirm(before);
        Assert.assertEq(
            expected = (1000 - second#seedPrice, World.seedsOf(second#id, before) + 1, second#id),
            (after#gold, World.seedsOf(second#id, after), after#seedChoice))

    /// お金が足りなければ何も買えず、所持金も袋も動かないことを確認する。
    @Test
    def testBuyingWithoutGoldChangesNothing(): Unit \ Assert =
        let poor = shopping("seed", 0, 0, e()#debtStart);
        let after = World.confirm(poor);
        Assert.assertEq(expected = (0, World.seedsOf(poor#seedChoice, poor), b()#fieldText#ready),
            (after#gold, World.seedsOf(after#seedChoice, after), b()#fieldText#ready))

    /// 道具を買うと持ち物に入り、耕しの体力と戦闘の攻撃力が同時に動くことを確認する
    /// （企画書の柱の三 — 1回の買い物が畑と戦闘の2つの目盛りを動かす）。
    @Test
    def testBuyingGearMovesBothFarmAndBattle(): Unit \ Assert =
        let hoe = gradeOf("hoe", 1);
        let before = shopping("tool", 0, 9999, e()#debtStart);
        let after = World.confirm(before);
        Assert.assertEq(
            expected = (true, 9999 - hoe#price,
                        World.tillCost(before) - hoe#tillDiscount, hoe#attackBonus),
            (Set.memberOf(hoe#id, after#gear), after#gold,
             World.tillCost(after), World.setupFor("kanzo", after)#attackBonus))

    /// 同じ道具は二度買えず、お金が減らないことを確認する。
    @Test
    def testBuyingOwnedGearIsFree(): Unit \ Assert =
        let bought = World.confirm(shopping("tool", 0, 9999, e()#debtStart));
        let again = World.confirm(bought);
        Assert.assertEq(expected = (bought#gold, Set.size(bought#gear)),
            (again#gold, Set.size(again#gear)))

    // ── 収穫の期限と脱走（画面 1 の数字・画面 11） ──

    /// 育ち切った朝に猶予が乗り、眠るたびに 1 つずつ減ることを確認する。
    @Test
    def testRipeningStartsTheGraceCountdown(): Unit \ Assert =
        let ripened = World.sleep({ plots = playing()#plots |> List.map(p ->
            { state = World.PlotState.Young, watered = true | p }) | playing() });
        let nextDay = World.sleep(ripened);
        Assert.assertEq(expected = (d()#graceDays, d()#graceDays - 1),
            (daysLeftAt(ripened), daysLeftAt(nextDay)))

    /// 主人公が向いている区画の残り夜数を返す。
    def daysLeftAt(w: World.World): Int32 =
        World.plotAt(World.targetCell(w), w)
            |> Option.map(p -> p#daysLeft) |> Option.getWithDefault(-1)

    /// 残り 0 のまま夜を迎えた株は逃げ、区画が耕した土に戻ることを確認する。
    /// 名前が控えられるので、翌朝「何に逃げられたか」を言葉にできる。
    @Test
    def testOverripeCropEscapesAtNight(): Unit \ Assert =
        let doomed = { plots = ripe()#plots |> List.map(p ->
            if (p#state == World.PlotState.Ready) { daysLeft = 0, species = "kanzo" | p } else p)
            | ripe() };
        let morning = World.sleep(doomed);
        Assert.assertEq(
            expected = (1, "tilled", 0),
            (List.length(morning#escaped), targetState(morning), World.readyCount(morning)))

    /// 猶予が残っているうちは逃げないことを確認する。
    @Test
    def testRipeCropStaysWhileGraceRemains(): Unit \ Assert =
        let safe = { plots = ripe()#plots |> List.map(p ->
            if (p#state == World.PlotState.Ready) { daysLeft = 1 | p } else p) | ripe() };
        let morning = World.sleep(safe);
        Assert.assertEq(expected = (0, "ready"),
            (List.length(morning#escaped), targetState(morning)))

    // ── 借金と夜の帳場（画面 8） ──

    /// 帳場で返すと、持ち金と借金が同じ額だけ減ることを確認する。
    /// 今日の収穫はゼロなので、売上は所持金を動かさない。
    @Test
    def testRepayingMovesGoldAndDebtTogether(): Unit \ Assert =
        let rich = { gold = 2000 | playing() };
        let ledger = World.confirm(World.toggleMenu(rich) |> moveTo(World.MenuItem.Sleep));
        let after = World.confirm(ledger);
        Assert.assertEq(
            expected = (2000 - e()#repayStep,
                        EconomyDoc.withInterest(e()#debtStart - e()#repayStep, e())),
            (after#gold, after#debt))

    /// 返さずに寝ると持ち金は減らず、借金は利息のぶんだけ増えることを確認する。
    @Test
    def testSkippingRepaymentLetsInterestGrow(): Unit \ Assert =
        let rich = { gold = 2000 | playing() };
        let after = restUntilMorning(rich);
        Assert.assertEq(expected = (2000, EconomyDoc.withInterest(e()#debtStart, e()), true),
            (after#gold, after#debt, after#debt > e()#debtStart))

    /// 返す金が無ければ何も動かないことを確認する。
    @Test
    def testRepayingWithoutGoldChangesNothing(): Unit \ Assert =
        let broke = World.confirm(World.toggleMenu(playing()) |> moveTo(World.MenuItem.Sleep));
        let after = World.confirm(broke);
        Assert.assertEq(expected = (0, e()#debtStart, e()#text#tooPoor),
            (after#gold, after#debt, after#message))

    // ── 返済率で棚が開く（画面 9・10） ──

    /// 返済が進むまで棚は開かず、届くと開くことを確認する。
    /// 返済は義務であると同時に、次の種と道具を開ける鍵でもある。
    @Test
    def testShelvesOpenAsDebtIsRepaid(): Unit \ Assert =
        let locked = playing();
        let halfway = { debt = e()#debtStart / 2 | locked };
        Assert.assertEq(expected = (false, true, true),
            (World.unlocked(0.2, locked), World.unlocked(0.0, locked),
             World.unlocked(0.2, halfway)))

    /// 倒したぶんが、夜の帳場を通ると所持金になることを確認する（通しの経路）。
    @Test
    def testWonHarvestReachesGoldAfterLedger(): Unit \ Assert =
        let won = World.confirm(cornered());
        let back = World.confirm(won);
        let morning = restUntilMorning(back);
        Assert.assertEq(expected = (setup()#species#price, 0, setup()#species#price),
            (won#todayValue, won#gold, morning#gold))

    /// 負けた日も、その日抜いたぶんは夜の帳場を通って所持金になることを確認する。
    /// 失うのは一日という時間だけで、収穫は必ず数字になって返ってくる。
    @Test
    def testLostDayStillShipsTheHarvest(): Unit \ Assert =
        let doomed = { stamina = 1 | cornered() };
        let lost = World.confirm(World.moveCursor(2, doomed));
        let morning = World.confirm(lost);
        Assert.assertEq(expected = (Battle.salvage(setup()), Battle.salvage(setup())),
            (lost#todayValue, morning#gold))

    // ── 設定（キーの割り当て） ──

    /// 設定画面を開き、指定した役割の行へカーソルを送った状態を作る。
    def settingsAt(role: String, w: World.World): World.World =
        let at = ControlsDoc.roles() |> List.indexOf(role) |> Option.getWithDefault(0);
        List.range(0, at)
            |> List.foldLeft((next, _) -> World.moveCursor(1, next), World.openSettings(w))

    /// どの場面からでも設定を開けて、閉じると元の場面へ戻ることを確認する。
    /// 戦闘の途中で開いても、相手の状態は消えない。
    @Test
    def testSettingsReturnsToWhereItOpened(): Unit \ Assert =
        let fighting = World.confirm(World.confirm(ripe()));
        let opened = World.openSettings(fighting);
        let closed = World.closeSettings(opened);
        Assert.assertEq(expected = (true, true, true),
            (opened#phase == World.Phase.Settings,
             closed#phase == World.Phase.Battle,
             Option.isEmpty(closed#battle) == false))

    /// 役割を選んでキーを割り当てると、その役割が新しいキーで通ることを確認する。
    @Test
    def testAssigningAKeyMovesTheRole(): Unit \ Assert =
        let waiting = World.confirm(settingsAt("book", playing()));
        let after = World.assignKey(GameEngine.Key.X, waiting);
        Assert.assertEq(expected = (true, GameEngine.Key.X, false),
            (waiting#awaitingKey, World.keyFor("book", after), after#awaitingKey))

    /// 他の役割が使っているキーは割り当てられず、元のままなことを確認する。
    @Test
    def testAssigningATakenKeyIsRefused(): Unit \ Assert =
        let before = playing();
        let waiting = World.confirm(settingsAt("book", before));
        let after = World.assignKey(World.keyFor("decide", before), waiting);
        Assert.assertEq(
            expected = (World.keyFor("book", before), c()#text#taken),
            (World.keyFor("book", after), after#message))

    /// 移動キーや設定を開くキーは割り当て先に選べないことを確認する。
    @Test
    def testReservedKeysCannotBeAssigned(): Unit \ Assert =
        let before = playing();
        let waiting = World.confirm(settingsAt("act", before));
        let moved = World.assignKey(GameEngine.Key.W, waiting);
        let opened = World.assignKey(ControlsDoc.settingsKey(), waiting);
        Assert.assertEq(
            expected = (World.keyFor("act", before), World.keyFor("act", before),
                        c()#text#reserved),
            (World.keyFor("act", moved), World.keyFor("act", opened), moved#message))

    // ── 熟練収穫（同じ種に5勝で戦闘スキップ） ──

    /// 指定した種の勝ち数を積んだ状態を返す。
    def veteran(count: Int32, w: World.World): World.World =
        { wins = Map#{"kanzo" => count} | w }

    /// 勝つたびに、その種の勝ち数が 1 つずつ増えることを確認する。
    @Test
    def testWinningCountsTowardMastery(): Unit \ Assert =
        let won = World.confirm(cornered());
        Assert.assertEq(expected = (1, b()#rules#masterWins - 1),
            (World.winsOf("kanzo", won), World.winsToMastery("kanzo", won)))

    /// 勝ち数が足りないうちは、確認から戦闘へ入ることを確認する。
    @Test
    def testUnfamiliarSeedStillFights(): Unit \ Assert =
        let almost = veteran(b()#rules#masterWins - 1, ripe());
        let after = World.confirm(World.confirm(almost));
        Assert.assertEq(expected = (true, false, almost#stamina - b()#rules#harvestCost),
            (after#phase == World.Phase.Battle, World.mastered("kanzo", almost), after#stamina))

    /// 勝ち数が届くと戦闘を飛ばして即収穫になり、減る体力は熟練収穫のぶんだけに
    /// なることを確認する。戦闘画面に入る相手は、いつでも今の格上だけになる。
    @Test
    def testMasteredSeedSkipsTheBattle(): Unit \ Assert =
        let known = veteran(b()#rules#masterWins, ripe());
        let reaped = World.confirm(World.confirm(known));
        Assert.assertEq(
            expected = (true, Some(Battle.Outcome.Reaped),
                        known#stamina - b()#rules#masteredCost, true),
            (reaped#phase == World.Phase.Result, reaped#outcome, reaped#stamina,
             Option.isEmpty(reaped#battle)))

    /// 熟練収穫でも満額が積まれ、収穫本数が増えることを確認する。
    @Test
    def testMasteredHarvestStillPaysFullPrice(): Unit \ Assert =
        let known = veteran(b()#rules#masterWins, ripe());
        let reaped = World.confirm(World.confirm(known));
        Assert.assertEq(expected = (setup()#species#price, 1, "tilled"),
            (reaped#todayValue, reaped#harvested, targetState(reaped)))

    // ── 販路（売値の倍率） ──

    /// 今日の収穫を積んだまま夜の帳場を開いた状態を返す。
    def shipping(value: Int32, owned: Set[String]): World.World =
        let stocked = { todayValue = value, gear = owned | playing() };
        World.confirm(World.toggleMenu(stocked) |> moveTo(World.MenuItem.Sleep))

    /// 販路を持たなければ、売上は素の額のまま所持金に入ることを確認する。
    @Test
    def testVillageMarketSellsAtFaceValue(): Unit \ Assert =
        let shipped = shipping(1000, Set.empty());
        Assert.assertEq(expected = (1000, 1000), (shipped#todaySales, shipped#gold))

    /// 販路を買うと売上が倍率ぶん増え、その額が所持金に入ることを確認する。
    /// 同じ苦労で入る金が増える、が販路の役目。
    @Test
    def testTradeRouteMultipliesTheSale(): Unit \ Assert =
        let route = marketRow(0);
        let shipped = shipping(1000, Set#{route#id});
        let want = Float64.floor(1000.0 * route#salesMultiplier)
            |> Float64.tryToInt32 |> Option.getWithDefault(0);
        Assert.assertEq(expected = (want, want), (shipped#todaySales, shipped#gold))

    /// 販路を 2 つ持っても合計されず、いちばん良い 1 つだけが効くことを確認する
    /// （販路は重ねる物ではなく、上へ乗り換える段）。
    @Test
    def testTradeRoutesDoNotStack(): Unit \ Assert =
        let low = marketRow(0);
        let high = marketRow(1);
        let both = shipping(1000, Set#{low#id, high#id});
        let want = Float64.floor(1000.0 * high#salesMultiplier)
            |> Float64.tryToInt32 |> Option.getWithDefault(0);
        Assert.assertEq(expected = (want, Some(high#salesMultiplier)),
            (both#todaySales, World.market(both) |> Option.map(item -> item#salesMultiplier)))

    /// 販路の棚を弱い順に数えて、指定した番目の行を返す。
    def marketRow(nth: Int32): ShopDoc.Gear =
        gradeOf("market", nth + 1)

    /// 開いていない棚は買えず、お金も持ち物も動かないことを確認する。
    @Test
    def testBuyingLockedShelfIsRefused(): Unit \ Assert =
        let locked = gradeOf("suit", 4);
        let suitAt = ShopDoc.rowsOf("tool", ShopDoc.defaults()) |> List.zipWithIndex
            |> List.flatMap(entry -> {
                let (index, item) = entry;
                if (item#id == locked#id) index :: Nil else Nil
            })
            |> List.head |> Option.getWithDefault(0);
        let before = shopping("tool", suitAt, 9999, e()#debtStart);
        let after = World.confirm(before);
        Assert.assertEq(expected = (9999, 0, e()#text#lockedNote),
            (after#gold, Set.size(after#gear), after#message))
}

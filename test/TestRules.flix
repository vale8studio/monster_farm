// 描画座標ではなく、農作業と一日の進行ルールだけを確認する。
mod TestRules {

    /// テストで共通利用するゲーム調整値を返す。
    def d(): SampleDoc.Doc = SampleDoc.defaults()

    /// タイトルを決定して、すぐ操作できる初期状態を作る。
    def playing(): World.World =
        World.initial(d(), ThemeDoc.defaults(), PxSpriteDoc.empty(), ShaderDoc.demoSurface(),
            MapDoc.defaults(), World.emptyFx())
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
            (targetState(w4), w4#seeds, w4#stamina))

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
            (targetState(w1), w1#seeds, w1#stamina))

    /// 種切れでは種まきが空振りし、区画も体力も変わらないことを確認する。
    @Test
    def testSowWithoutSeedsIsNoOp(): Unit \ Assert =
        let tilled = playing() |> World.workTarget;
        let w0 = { seeds = 0 | tilled };
        let w1 = World.workTarget(w0);
        Assert.assertEq(expected = ("tilled", w0#stamina, d()#noSeedsMessage),
            (targetState(w1), w1#stamina, w1#message))

    /// 耕しの体力が 1 足りないだけでも区画が変わらないことを確認する。
    @Test
    def testTillNeedsFullCost(): Unit \ Assert =
        let w0 = { stamina = World.tillCost() - 1 | playing() };
        let w1 = World.workTarget(w0);
        Assert.assertEq(expected = ("wild", World.tillCost() - 1),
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
                { state = World.PlotState.Ready | p }
            else p
        });
        let morning = World.sleep({ plots = promoted | w0 });
        Assert.assertEq(expected = (d()#goalMessage, d()#sleepMessage),
            (morning#message, World.sleep(morning)#message))

    /// 体力が足りない時の操作案内は眠りへ誘導する文になることを確認する。
    @Test
    def testHintTurnsTiredWhenLowStamina(): Unit \ Assert =
        let w0 = { stamina = World.tillCost() - 1 | playing() };
        Assert.assertEq(expected = d()#tiredMessage, World.hintFor(w0))

    /// 手帳で Enter を押すと「閉じる」ではなく選択中の項目が実行されることを確認する。
    @Test
    def testMenuEnterConfirmsSelection(): Unit \ Assert =
        let menu = World.toggleMenu(playing());
        let frame = App.frameOf({ prev = Set.empty() },
            { current = Set#{GameEngine.Key.Enter} }, 0.016,
            { x = World.width(), y = World.height() },
            { prevCursor = None, cursor = { x = 0.0, y = 0.0 } },
            { prevDown = false, down = false, wheel = 0.0 });
        let after = Controls.step(frame, menu);
        Assert.assertEq(expected = menu#day + 1, after#day)

    /// 間取りで物が置かれたマスへは歩けず、開始マスには立てることを確認する。
    @Test
    def testMapBlocksOccupiedCells(): Unit \ Assert =
        let w = playing();
        let barnCell = MapDoc.cellsOf(w#map, "barn")
            |> List.head |> Option.getWithDefault({ x = 0, y = 0 });
        Assert.assertEq(expected = (false, true),
            (World.walkable(barnCell, w), World.walkable(World.startCell(w#map), w)))

    /// 区画の数が間取りの P マスの数に追随することを確認する。
    @Test
    def testPlotsFollowMapPlotCells(): Unit \ Assert =
        let w = playing();
        Assert.assertEq(expected = List.length(MapDoc.cellsOf(w#map, "plot")),
            List.length(w#plots))
}

// 描画座標ではなく、農作業と一日の進行ルールだけを確認する。
mod TestRules {

    /// テストで共通利用するゲーム調整値を返す。
    def d(): SampleDoc.Doc = SampleDoc.defaults()

    /// タイトルを決定して、すぐ操作できる初期状態を作る。
    def playing(): World.World =
        World.initial(d(), ThemeDoc.defaults(), PxSpriteDoc.empty(), ShaderDoc.demoSurface())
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
}

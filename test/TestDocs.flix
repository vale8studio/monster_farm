// JSONとゲーム内Docの橋渡しを、規約どおり最小限の本数で確認する。
mod TestDocs {

    /// 壊れたJSONが安全な既定値へ戻ることを確認する。
    @Test
    def testSampleBrokenJsonFallsBackToDefaults(): Unit \ Assert =
        let doc = SampleDoc.fromJson("{ broken") |> Option.getWithDefault(SampleDoc.defaults());
        Assert.assertEq(expected = SampleDoc.defaults()#walkSpeed, doc#walkSpeed)

    /// JSONで指定した歩行速度だけが上書きされることを確認する。
    @Test
    def testSampleOverridesOneField(): Unit \ Assert =
        let doc = SampleDoc.fromJson("{\"version\":1, \"walkSpeed\": 9.0}")
            |> Option.getWithDefault(SampleDoc.defaults());
        Assert.assertEq(expected = (9.0, SampleDoc.defaults()#maxStamina),
            (doc#walkSpeed, doc#maxStamina))

    /// 壊れたJSONが安全な既定値へ戻ることを確認する。
    @Test
    def testBattleBrokenJsonFallsBackToDefaults(): Unit \ Assert =
        let doc = BattleDoc.fromJson("{ broken") |> Option.getWithDefault(BattleDoc.defaults());
        Assert.assertEq(expected = BattleDoc.defaults()#rules#playerAttack, doc#rules#playerAttack)

    /// 平らなJSONの1キーが入れ子のDocの正しい場所へ入り、他は既定のままなことを確認する。
    @Test
    def testBattleOverridesOneField(): Unit \ Assert =
        let doc = BattleDoc.fromJson("{\"version\":1, \"playerAttack\": 40}")
            |> Option.getWithDefault(BattleDoc.defaults());
        Assert.assertEq(expected = (40, BattleDoc.defaults()#rules#guardCounter),
            (doc#rules#playerAttack, doc#rules#guardCounter))

    /// 壊れたJSONが安全な既定の図鑑へ戻ることを確認する。
    @Test
    def testMandrakeBrokenJsonFallsBackToDefaults(): Unit \ Assert =
        let doc = MandrakeDoc.fromJson("{ broken")
            |> Option.getWithDefault(MandrakeDoc.defaults());
        Assert.assertEq(expected = List.length(MandrakeDoc.defaults()#rows),
            List.length(doc#rows))

    /// rows を書き換えると種の並びが追随することを確認する。
    @Test
    def testMandrakeRowsFollowJson(): Unit \ Assert =
        let doc = MandrakeDoc.fromJson(
                "{\"version\":1, \"rows\": [{\"id\":\"jio\", \"name\":\"地黄\", \"price\": 600}]}")
            |> Option.getWithDefault(MandrakeDoc.defaults());
        Assert.assertEq(expected = (1, "jio", 600),
            (List.length(doc#rows), MandrakeDoc.first(doc)#id, MandrakeDoc.first(doc)#price))

    /// 何も買っていない時は、効き目が「買う前」の値に倒れることを確認する。
    @Test
    def testShopFallsBackToBaseEffects(): Unit \ Assert =
        let doc = ShopDoc.defaults();
        let none = ShopDoc.effectsOf(Set.empty(), doc);
        Assert.assertEq(
            expected = (0, 0, doc#base#waterRange, doc#base#fieldCols, 1.0),
            (none#attack, none#cut, none#waterRange, none#fieldCols, none#sales))

    /// 同じ系統は合計されず、いちばん上の段だけが効くことを確認する。
    /// 下の段を買い足しても強くならないし、弱くもならない。
    @Test
    def testShopTakesTheTopGradeOfEachLine(): Unit \ Assert =
        let doc = ShopDoc.defaults();
        let low = gradeOf("hoe", 1, doc);
        let high = gradeOf("hoe", 4, doc);
        let onlyHigh = ShopDoc.effectsOf(Set#{high#id}, doc);
        let both = ShopDoc.effectsOf(Set#{low#id, high#id}, doc);
        Assert.assertEq(expected = (high#attackBonus, high#attackBonus, low#attackBonus),
            (onlyHigh#attack, both#attack, ShopDoc.effectsOf(Set#{low#id}, doc)#attack))

    /// 鍬とツナギは同じ棚でも別の系統なので、鍬だけ買っても守りは 0 のままなことを確認する。
    @Test
    def testHoeAndSuitAreSeparateLines(): Unit \ Assert =
        let doc = ShopDoc.defaults();
        let hoe = gradeOf("hoe", 2, doc);
        let effects = ShopDoc.effectsOf(Set#{hoe#id}, doc);
        Assert.assertEq(expected = (hoe#attackBonus, 0), (effects#attack, effects#cut))

    /// 「のうぐと ツナギ」の棚に、鍬とツナギの両方が並ぶことを確認する。
    @Test
    def testToolShelfHoldsBothLines(): Unit \ Assert =
        let rows = ShopDoc.rowsOf("tool", ShopDoc.defaults());
        let lines = rows |> List.map(item -> item#line) |> List.distinct |> List.sort;
        Assert.assertEq(expected = ("hoe" :: "suit" :: Nil, 8), (lines, List.length(rows)))

    /// 指定した系統の指定した段を返す。
    def gradeOf(line: String, grade: Int32, doc: ShopDoc.Doc): ShopDoc.Gear =
        doc#gear
            |> List.filter(item -> item#line == line and item#grade == grade)
            |> List.head
            |> Option.getWithDefault(
                List.head(doc#gear) |> Option.getWithDefault(blankGear()))

    /// 効き目を持たない品。行が 1 つも無い時の受け皿。
    def blankGear(): ShopDoc.Gear =
        { id = "", name = "", category = "", line = "", grade = 0, price = 0, unlockAt = 0.0,
          attackBonus = 0, damageCut = 0, tillDiscount = 0, waterRange = 0, waterCost = 0,
          fieldCols = 0, fieldRows = 0, salesMultiplier = 0.0, sprite = "", effect = "" }

    /// 壊れたJSONが安全な既定の間取りへ戻ることを確認する。
    @Test
    def testMapBrokenJsonFallsBackToDefaults(): Unit \ Assert =
        let doc = MapDoc.fromJson("{ broken") |> Option.getWithDefault(MapDoc.defaults());
        Assert.assertEq(expected = MapDoc.defaults()#rows, doc#rows)

    /// legend だけを上書きすると新しい対応が効き、rows は既定のままなことを確認する。
    @Test
    def testMapOverridesLegendOnly(): Unit \ Assert =
        let doc = MapDoc.fromJson("{\"version\":1, \"legend\": {\"#\": \"wall\"}}")
            |> Option.getWithDefault(MapDoc.defaults());
        Assert.assertEq(expected = (Some("wall"), MapDoc.defaults()#rows),
            (Map.get('#', doc#legend), doc#rows))

    /// rows を上書きすると盤の寸法が追随することを確認する。
    @Test
    def testMapDimsFollowRows(): Unit \ Assert =
        let doc = MapDoc.fromJson("{\"version\":1, \"rows\": [\"###\", \"#S#\"]}")
            |> Option.getWithDefault(MapDoc.defaults());
        Assert.assertEq(expected = (3, 2), (MapDoc.dims(doc)#cols, MapDoc.dims(doc)#rows))

    /// fx.json 4 本が空の効果へ倒れずに読めることを確認する。
    /// （シェーダー同様、知らない kind が 1 つあると黙って空へ倒れるので機械で見張る。）
    @Test
    def testFxSlotsParseNonEmpty(): Unit \ {Assert, IO} =
        let fx = run { Controls.loadFx(ThemeDoc.defaults()) } with Fs.FileRead.runWithIO;
        Assert.assertEq(expected = (true, true, true, true),
            (fx#till#duration > 0.0, fx#sow#duration > 0.0,
             fx#water#duration > 0.0, fx#deny#duration > 0.0))

    /// accent だけを上書きすると服の色が変わり、他の色は既定のままなことを確認する。
    @Test
    def testThemeOverridesOneColorOnly(): Unit \ Assert =
        let doc = ThemeDoc.fromJson("{\"version\":1, \"accent\": \"#102030\"}")
            |> Option.getWithDefault(ThemeDoc.defaults());
        let want = Color.hex("#102030") |> Option.getWithDefault(ThemeDoc.defaults()#accent);
        Assert.assertEq(
            expected = (Color.channels(want), Color.channels(ThemeDoc.defaults()#bg)),
            (Color.channels(doc#accent), Color.channels(doc#bg)))
}

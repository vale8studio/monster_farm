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

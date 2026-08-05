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
}

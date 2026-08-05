mod ThemeDoc {
    use Util.Json.Json

    /// 農園の基準色とドット絵の陰影設定をまとめる。
    pub type alias Doc = {
        version = Int32,      // Doc形式の版番号。
        bg = Color,           // 草地の基準色。
        soil = Color,         // 土と小道の基準色。
        leaf = Color,         // マンドレイクの葉の基準色。
        warning = Color,      // 対象区画や収穫待ちを示す色。
        paper = Color,        // HUDとメニューの面色。
        ink = Color,          // 文字と濃い影の色。
        accent = Color,       // 主人公の藍の野良着。画面で唯一の寒色にして背景から浮かせる。
        shade = PxShade.Spec  // スプライトへ加えるふち光と粒。
    }

    /// 農園の色票を保存する監視対象パスを返す。
    pub def path(): String = "assets/sandbox_game.theme.json"

    /// 読み込み失敗時に使う土と葉を中心にした既定色票を返す。
    /// accent は葉と同色にしない — 主人公が背景へ溶けるので、既定でも寒色の藍に倒す。
    pub def defaults(): Doc =
        { version = 1,
          bg = Color.rgb(0.678431, 0.768627, 0.552941),
          soil = Color.rgb(0.360784, 0.227451, 0.12549),
          leaf = Color.rgb(0.282353, 0.552941, 0.227451),
          warning = Color.rgb(0.694118, 0.176471, 0.141176),
          paper = Color.rgb(0.917647, 0.823529, 0.623529),
          ink = Color.rgb(0.145098, 0.094118, 0.058824),
          accent = Color.rgb(0.290196, 0.419608, 0.541176),
          shade = { rim = 1.0, contact = 1.0, dither = 0.45, grain = 0.15,
                    grainScale = 2, lightX = -1, lightY = -1 } }

    /// JSON文字列からテーマDocを復元し、ルートが不正な時だけNoneを返す。
    pub def fromJson(text: String): Option[Doc] =
        DocJson.decodeObject(fromRoot, text)

    /// 各テーマ項目を個別に読み、欠けた色だけを既定色へ戻す。
    def fromRoot(root: Map[String, Json]): Doc =
        let d = defaults();
        { version = JsonCodec.intOr("version", d#version, root),
          bg = colorOr(d#bg, "bg", root),
          soil = colorOr(d#soil, "soil", root),
          leaf = colorOr(d#leaf, "leaf", root),
          warning = colorOr(d#warning, "warning", root),
          paper = colorOr(d#paper, "paper", root),
          ink = colorOr(d#ink, "ink", root),
          accent = colorOr(d#accent, "accent", root),
          shade = shadeOr(d#shade, root) }

    /// 1つの色項目を解析し、失敗時は指定された予備色を返す。
    def colorOr(fallbackColor: Color, key: String, obj: Map[String, Json]): Color =
        Map.get(key, obj)
            |> Option.flatMap(json -> UiDoc.colorOf(Map.empty(), key, json) |> Result.toOption)
            |> Option.getWithDefault(fallbackColor)

    /// 入れ子のドット絵陰影設定を項目ごとの既定値付きで解析する。
    def shadeOr(fallback: PxShade.Spec, root: Map[String, Json]): PxShade.Spec =
        match Map.get("shade", root) |> Option.flatMap(JsonCodec.expectObject) {
            case None => fallback
            case Some(o) =>
                { rim = JsonCodec.floatOr("rim", fallback#rim, o),
                  contact = JsonCodec.floatOr("contact", fallback#contact, o),
                  dither = JsonCodec.floatOr("dither", fallback#dither, o),
                  grain = JsonCodec.floatOr("grain", fallback#grain, o),
                  grainScale = JsonCodec.intOr("grainScale", fallback#grainScale, o),
                  lightX = JsonCodec.intOr("lightX", fallback#lightX, o),
                  lightY = JsonCodec.intOr("lightY", fallback#lightY, o) }
        }

    /// ファイルや解析の失敗時に既定値へ戻しながらテーマを読む。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)

    /// テーマ色から明るい派生色を作る。
    pub def lighten(c: Color, k: Float64): Color =
        Color.lighten(c, k)

    /// テーマ色から暗い派生色を作る。
    pub def darken(c: Color, k: Float64): Color =
        Color.darken(c, k)

    /// 納屋の屋根の基準色。合図の赤(warning)を沈めた弁柄にして、赤の意味を薄めない。
    def roofBase(doc: Doc): Color =
        Color.cool(darken(doc#warning, 0.28), 0.12)

    /// 井戸や水たまりの基準色。葉の色相から起こした澄んだ水色。
    def waterBase(doc: Doc): Color =
        Color.cool(lighten(doc#leaf, 0.55), 0.55)

    /// 肌の基準色。テーマの色相に依らない固定色。
    def skinBase(): Color =
        Color.rgb(0.760784, 0.545098, 0.352941)

    /// マンドレイクの根の基準色。肌より温かく明るい根菜の色。
    def rootBase(): Color =
        Color.warm(lighten(skinBase(), 0.28), 0.10)

    /// スプライトや描画で使う意味色名を実際の色へ解決する。
    pub def resolver(doc: Doc, key: String): Color =
        match key {
            case "accent"      => doc#accent
            case "accentLight" => Color.warm(lighten(doc#accent, 0.5), 0.15)
            case "accentDark"  => Color.cool(darken(doc#accent, 0.45), 0.15)
            case "soil"        => doc#soil
            case "soilLight"   => Color.warm(lighten(doc#soil, 0.28), 0.12)
            case "soilDark"    => Color.cool(darken(doc#soil, 0.38), 0.05)
            case "leaf"        => doc#leaf
            case "leafLight"   => Color.warm(lighten(doc#leaf, 0.36), 0.12)
            case "leafDark"    => Color.cool(darken(doc#leaf, 0.34), 0.08)
            case "warning"     => doc#warning
            case "paper"       => doc#paper
            case "paperDark"   => darken(doc#paper, 0.18)
            case "ink"         => doc#ink
            case "wood"        => Color.warm(lighten(doc#soil, 0.18), 0.20)
            case "woodLight"   => Color.warm(lighten(doc#soil, 0.35), 0.18)
            case "woodDark"    => Color.cool(darken(doc#soil, 0.30), 0.10)
            case "roof"        => roofBase(doc)
            case "roofLight"   => Color.warm(lighten(roofBase(doc), 0.18), 0.10)
            case "roofDark"    => Color.cool(darken(roofBase(doc), 0.25), 0.08)
            case "straw"       => Color.warm(darken(doc#paper, 0.12), 0.10)
            case "strawDark"   => darken(doc#paper, 0.32)
            case "stone"       => Color.cool(lighten(doc#ink, 0.48), 0.08)
            case "stoneDark"   => Color.cool(lighten(doc#ink, 0.28), 0.08)
            case "water"       => waterBase(doc)
            case "waterDeep"   => Color.cool(darken(waterBase(doc), 0.35), 0.20)
            case "skin"        => skinBase()
            case "skinShade"   => darken(skinBase(), 0.25)
            case "root"        => rootBase()
            case "rootDark"    => darken(rootBase(), 0.30)
            case _             => { r = 1.0f32, g = 0.0f32, b = 1.0f32 }
        }
}

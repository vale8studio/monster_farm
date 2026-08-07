// 古紙の板と、その上に載る文字・目盛り。畑の手帳（View）と穴の底の戦闘（ViewBattle）が
// 同じ紙の文法を共有するための置き場。
mod ViewPaper {

    /// 古紙のパネル。角丸の紙面、インクの外罫と内罫、下辺の落ち影で「図鑑の紙」を作る。
    pub def panel(at: Vec2.Vec2, size: Vec2.Vec2, theme: ThemeDoc.Doc,
                  z: Int32): List[Render.PlacedItem] =
        let inset = 3.0;
        let ink = theme#ink;
        let rule = (rx, ry, rw, rh) ->
            { at = { x = rx, y = ry }, item = Render.box({ x = rw, y = rh }, ink, z + 1)
                |> Render.fade(0.3f32) };
           { at = { x = at#x + 2.0, y = at#y + 3.0 },
             item = Render.box(size, ThemeDoc.resolver(theme, "soilDark"), z - 1)
                |> Render.rounded(3.0) |> Render.fade(0.25f32) }
        :: { at = at, item = Render.box(size, theme#paper, z)
                |> Render.rounded(3.0) |> Render.fade(0.96f32)
                |> Render.outlineA({ color = ink, alpha = 0.6f32, width = 1.0 }) }
        :: rule(at#x + inset, at#y + inset, size#x - inset * 2.0, 1.0)
        :: rule(at#x + inset, at#y + size#y - inset - 1.0, size#x - inset * 2.0, 1.0)
        :: rule(at#x + inset, at#y + inset, 1.0, size#y - inset * 2.0)
        :: rule(at#x + size#x - inset - 1.0, at#y + inset, 1.0, size#y - inset * 2.0)
        :: Nil

    /// 指定位置に文字列を描く。
    pub def text(atlas: FontAtlas, value: String, at: Vec2.Vec2, color: Color,
                 z: Int32): Render.PlacedItem =
        { at = at, item = Render.textTinted(value, atlas, 9.0, color, z) }

    /// 残量を示す横棒。溝を敷いてから中身を重ねる。
    pub def gauge(at: Vec2.Vec2, size: Vec2.Vec2, ratio: Float64, fill: Color,
                  theme: ThemeDoc.Doc, z: Int32): List[Render.PlacedItem] =
           { at = at, item = Render.box(size, ThemeDoc.resolver(theme, "paperDark"), z)
                |> Render.rounded(1.0) }
        :: { at = at, item = Render.box({ x = size#x * Num.clamp01(ratio), y = size#y }, fill, z + 1)
                |> Render.rounded(1.0) }
        :: Nil

    /// 選択中の行に添える三角のカーソル。
    pub def caret(at: Vec2.Vec2, color: Color, z: Int32): Render.PlacedItem =
        { at = at,
          item = Render.polygon(
              { x = 0.0, y = 0.0 } :: { x = 5.0, y = 3.5 } :: { x = 0.0, y = 7.0 } :: Nil,
              color, z) }
}

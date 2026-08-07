// 設定画面。役割ごとに割り当たっているキーを並べ、選ぶと次に押したキーへ差し替える。
// どの場面からでも開けるので、背面はいま遊んでいた画面のまま沈めて重ねる。
mod ViewSettings {

    /// 設定の紙の左上を返す。
    def origin(): Vec2.Vec2 = { x = 88.0, y = 68.0 }

    /// 設定の紙の大きさを返す。
    def size(): Vec2.Vec2 = { x = 304.0, y = 152.0 }

    /// 1 行の高さを返す。
    def rowHeight(): Float64 = 17.0

    /// 設定画面の全描画要素を返す。
    pub def frame(atlas: FontAtlas, w: World.World, z: Int32): List[Render.PlacedItem] =
        let o = origin();
        let text = w#controlsDoc#text;
        let ink = w#theme#ink;
        let muted = ThemeDoc.resolver(w#theme, "leafDark");
        let roles = ControlsDoc.roles() |> List.zipWithIndex |> List.flatMap(entry -> {
            let (index, role) = entry;
            let y = o#y + 34.0 + Int32.toFloat64(index) * rowHeight();
            let chosen = index == w#cursor;
            let waiting = chosen and w#awaitingKey;
            let key = if (waiting) text#waiting
                else ControlsDoc.labelOf(ControlsDoc.nameOf(World.keyFor(role, w)));
            row(atlas, w, z, { y = y, chosen = chosen,
                               label = ControlsDoc.roleLabel(role, w#controlsDoc),
                               value = key,
                               color = if (waiting) w#theme#warning else ink })
        });
        // 移動だけは替えられないので、同じ並びに札として置く。無い物のように見せない。
        let fixed = row(atlas, w, z,
            { y = o#y + 34.0 + Int32.toFloat64(List.length(ControlsDoc.roles())) * rowHeight(),
              chosen = false, label = text#move, value = text#fixed, color = muted });
        let close = {
            let index = List.length(ControlsDoc.roles());
            let y = o#y + size()#y - 30.0;
            let chosen = index == w#cursor;
            let caret = if (chosen)
                ViewPaper.caret({ x = o#x + 18.0, y = y + 1.0 }, w#theme#warning, z + 4) :: Nil
            else Nil;
            ViewPaper.text(atlas, text#close, { x = o#x + 30.0, y = y },
                    if (chosen) w#theme#warning else ink, z + 4) :: caret
        };
        View.dimVeil(w) :: ViewPaper.panel(o, size(), w#theme, z)
            |> List.append(
                   ViewPaper.text(atlas, text#title, { x = o#x + 18.0, y = o#y + 14.0 },
                       ink, z + 4)
                :: { at = { x = o#x + 14.0, y = o#y + 28.0 },
                     item = Render.box({ x = size()#x - 28.0, y = 1.0 }, ink, z + 3)
                         |> Render.fade(0.35f32) }
                :: Nil)
            |> List.append(roles)
            |> List.append(fixed)
            |> List.append(close)

    /// 役割 1 行。左に役割名、右にいま担っているキー。
    def row(atlas: FontAtlas, w: World.World, z: Int32,
            spec: { y = Float64, chosen = Bool, label = String, value = String,
                    color = Color }): List[Render.PlacedItem] =
        let o = origin();
        let caret = if (spec#chosen)
            ViewPaper.caret({ x = o#x + 18.0, y = spec#y + 1.0 }, w#theme#warning, z + 4) :: Nil
        else Nil;
        caret
            |> List.append(
                   ViewPaper.text(atlas, spec#label, { x = o#x + 30.0, y = spec#y },
                       if (spec#chosen) w#theme#warning else w#theme#ink, z + 4)
                :: ViewPaper.text(atlas, spec#value, { x = o#x + 126.0, y = spec#y },
                       spec#color, z + 4)
                :: Nil)
}

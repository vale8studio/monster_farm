mod ControlsDoc {
    use Util.Json.Json
    use GameEngine.Key

    /// 役割ごとに割り当てたキーの名前。移動（矢印・WASD）は替えられないので持たない。
    pub type alias Bindings = {
        act = String,    // 畑の作業。
        decide = String, // 選択肢の決定。
        cancel = String, // 引き返す・閉じる。
        book = String    // 手帳を開く。
    }

    /// 設定画面に出る文言をまとめる。
    pub type alias Text = {
        title = String,     // 設定画面の見出し。
        act = String,       // 作業の役割名。
        decide = String,    // 決定の役割名。
        cancel = String,    // 引き返すの役割名。
        book = String,      // 手帳の役割名。
        move = String,      // 移動の役割名（替えられないので札だけ）。
        fixed = String,     // 替えられない役割に添える札。
        waiting = String,   // キー待ちの文。
        taken = String,     // 他の役割で使っているキーを選んだ時の文。
        reserved = String,  // 移動や設定キーを選んだ時の文。
        changed = String,   // 割り当てを変えた時の文。
        close = String      // 設定を閉じる選択肢。
    }

    /// キーの割り当てと、設定画面の文言をまとめる。
    pub type alias Doc = {
        version = Int32,       // Doc形式の版番号。
        bindings = Bindings,   // 役割ごとの既定キー。
        text = Text            // 設定画面の文言。
    }

    /// キーの割り当てを保存する監視対象パスを返す。
    pub def path(): String = "assets/controls.kind.json"

    /// Docが欠損または壊れている時に使う安全な既定値を返す。
    pub def defaults(): Doc =
        { version = 1,
          bindings = { act = "Space", decide = "Enter", cancel = "Escape", book = "M" },
          text = { title = "せってい ── キーわりあて",
                   act = "さぎょう",
                   decide = "きめる",
                   cancel = "ひきかえす",
                   book = "てちょう",
                   move = "いどう",
                   fixed = "やじるし／WASD（かえられません）",
                   waiting = "あたらしい キーを おしてください",
                   taken = "その キーは ほかで つかっています。",
                   reserved = "その キーは かえられません。",
                   changed = "わりあてを かえました。",
                   close = "とじる" } }

    /// 設定画面を開くキー。ここだけは割り当てを替えられない
    /// — 替えられると、設定画面そのものを開けなくする事故が作れてしまう。
    pub def settingsKey(): Key = Key.Z

    /// 移動に使うキー。役割の割り当て先には選べない。
    pub def movementKeys(): List[Key] =
        Key.W :: Key.A :: Key.S :: Key.D
            :: Key.Up :: Key.Down :: Key.Left :: Key.Right :: Nil

    /// 割り当て先に選べるキーを表示順で返す。移動・設定・デバッグ・修飾キーは外す。
    pub def assignable(): List[Key] =
        Key.Space :: Key.Enter :: Key.Escape
            :: Key.B :: Key.C :: Key.H :: Key.M :: Key.X :: Nil

    /// キーを Doc に書く名前へ変換する。
    pub def nameOf(key: Key): String =
        match key {
            case Key.Space  => "Space"
            case Key.Enter  => "Enter"
            case Key.Escape => "Escape"
            case Key.B      => "B"
            case Key.C      => "C"
            case Key.H      => "H"
            case Key.M      => "M"
            case Key.X      => "X"
            case other      => "${other}"
        }

    /// Doc に書かれた名前をキーへ戻す。知らない名前は None（呼び側が既定へ倒す）。
    pub def keyOf(name: String): Option[Key] =
        assignable() |> List.find(key -> nameOf(key) == name)

    /// 画面に出す短いキー名。長い名前だけ縮める。
    pub def labelOf(name: String): String =
        if (name == "Escape") "Esc" else name

    /// 指定した役割にいま割り当たっているキーを返す。読めない名前は既定へ倒す。
    pub def keyFor(role: String, bindings: Bindings): Key =
        let name = match role {
            case "act"    => bindings#act
            case "decide" => bindings#decide
            case "cancel" => bindings#cancel
            case _        => bindings#book
        };
        keyOf(name) |> Option.getWithDefault(Key.Enter)

    /// 指定した役割のキーを差し替えた割り当てを返す。
    pub def withRole(role: String, name: String, bindings: Bindings): Bindings =
        match role {
            case "act"    => { act = name | bindings }
            case "decide" => { decide = name | bindings }
            case "cancel" => { cancel = name | bindings }
            case _        => { book = name | bindings }
        }

    /// 役割を表示順で返す。設定画面の行の並びと、キー帯の並びがこれで揃う。
    pub def roles(): List[String] =
        "act" :: "decide" :: "cancel" :: "book" :: Nil

    /// 役割の呼び名を返す。
    pub def roleLabel(role: String, doc: Doc): String =
        match role {
            case "act"    => doc#text#act
            case "decide" => doc#text#decide
            case "cancel" => doc#text#cancel
            case _        => doc#text#book
        }

    /// そのキーが、すでに別の役割で使われているかを判定する。
    pub def takenBy(name: String, role: String, bindings: Bindings): Bool =
        roles()
            |> List.filter(other -> other != role)
            |> List.exists(other -> nameOf(keyFor(other, bindings)) == name)

    /// JSON文字列から割り当てを復元し、ルートが不正な時だけNoneを返す。
    pub def fromJson(text: String): Option[Doc] =
        DocJson.decodeObject(fromRoot, text)

    /// 各項目を個別に読み、欠けた項目だけを既定値へ戻す。
    def fromRoot(root: Map[String, Json]): Doc =
        let d = defaults();
        { version = JsonCodec.intOr("version", d#version, root),
          bindings = { act = JsonCodec.stringOr("keyAct", d#bindings#act, root),
                       decide = JsonCodec.stringOr("keyDecide", d#bindings#decide, root),
                       cancel = JsonCodec.stringOr("keyCancel", d#bindings#cancel, root),
                       book = JsonCodec.stringOr("keyBook", d#bindings#book, root) },
          text = textOf(root) }

    /// 設定画面の文言を読む。
    def textOf(root: Map[String, Json]): Text =
        let d = defaults()#text;
        { title = JsonCodec.stringOr("settingsTitle", d#title, root),
          act = JsonCodec.stringOr("roleAct", d#act, root),
          decide = JsonCodec.stringOr("roleDecide", d#decide, root),
          cancel = JsonCodec.stringOr("roleCancel", d#cancel, root),
          book = JsonCodec.stringOr("roleBook", d#book, root),
          move = JsonCodec.stringOr("roleMove", d#move, root),
          fixed = JsonCodec.stringOr("roleFixed", d#fixed, root),
          waiting = JsonCodec.stringOr("settingsWaiting", d#waiting, root),
          taken = JsonCodec.stringOr("settingsTaken", d#taken, root),
          reserved = JsonCodec.stringOr("settingsReserved", d#reserved, root),
          changed = JsonCodec.stringOr("settingsChanged", d#changed, root),
          close = JsonCodec.stringOr("settingsClose", d#close, root) }

    /// ファイルや解析の失敗時に既定値へ戻しながら割り当てを読む。
    pub def load(p: String): Doc \ Fs.FileRead =
        DocJson.loadOr(fromJson, defaults(), p)
}

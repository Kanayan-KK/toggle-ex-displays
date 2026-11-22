/// ディスプレイの製造元・機種・シリアル番号の組です。ディスプレイIDが変わっても同じ物理ディスプレイを見分けるために使います。
public struct DisplayIdentity: Codable, Hashable, Sendable, CustomStringConvertible {
    public var vendor: UInt32
    public var model: UInt32
    public var serial: UInt32

    /// 製造元・機種・シリアル番号から識別情報を作成します。
    public init(vendor: UInt32, model: UInt32, serial: UInt32) {
        self.vendor = vendor
        self.model = model
        self.serial = serial
    }

    /// すべての値が0のとき、実体のない登録とみなすために真を返します。
    public var isEmpty: Bool { vendor == 0 && model == 0 && serial == 0 }

    /// ログと状態表示に使う文字列です。
    public var description: String {
        "vendor=0x\(String(vendor, radix: 16)) model=0x\(String(model, radix: 16)) serial=\(serial)"
    }
}

/// ディスプレイの解像度とリフレッシュレートです。
public struct DisplayMode: Codable, Equatable, Sendable, CustomStringConvertible {
    public var width: Int
    public var height: Int
    public var pixelWidth: Int
    public var pixelHeight: Int
    public var refreshRate: Double

    /// 論理解像度・物理解像度・リフレッシュレートから表示モードを作成します。
    public init(width: Int, height: Int, pixelWidth: Int, pixelHeight: Int, refreshRate: Double) {
        self.width = width
        self.height = height
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.refreshRate = refreshRate
    }

    /// 状態表示に使う文字列です。
    public var description: String {
        let scale = pixelWidth > width ? " HiDPI" : ""
        return "\(width)x\(height)\(scale) @\(Int(refreshRate.rounded()))Hz"
    }
}

/// デスクトップ全体の中でのディスプレイ左上の位置です。
public struct DisplayOrigin: Codable, Equatable, Sendable {
    public var x: Int
    public var y: Int

    /// 座標から位置を作成します。
    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }
}

/// ある時点で取得した1台のディスプレイの状態です。
public struct Display: Equatable, Sendable {
    public var id: UInt32
    public var name: String?
    public var uuid: String?
    public var identity: DisplayIdentity
    public var isBuiltin: Bool
    public var isOnline: Bool
    public var isActive: Bool
    public var isMain: Bool
    public var isMirrored: Bool
    public var origin: DisplayOrigin?
    public var mode: DisplayMode?

    /// 取得したディスプレイの状態から値を作成します。
    public init(
        id: UInt32,
        name: String? = nil,
        uuid: String? = nil,
        identity: DisplayIdentity,
        isBuiltin: Bool,
        isOnline: Bool,
        isActive: Bool,
        isMain: Bool = false,
        isMirrored: Bool = false,
        origin: DisplayOrigin? = nil,
        mode: DisplayMode? = nil
    ) {
        self.id = id
        self.name = name
        self.uuid = uuid
        self.identity = identity
        self.isBuiltin = isBuiltin
        self.isOnline = isOnline
        self.isActive = isActive
        self.isMain = isMain
        self.isMirrored = isMirrored
        self.origin = origin
        self.mode = mode
    }

    /// 接続を解除された後も一覧に残った、実体のない登録のとき真を返します。
    public var isGhost: Bool { !isOnline && identity.isEmpty }

    /// 操作対象になり得る外部ディスプレイのとき真を返します。
    public var isExternal: Bool { !isBuiltin && !isGhost }

    /// 状態表示に使う日本語の状態名です。
    public var stateLabel: String {
        if isGhost { return "不明（接続解除または古い登録）" }
        if !isOnline { return "無効" }
        if isMirrored { return "ミラーリング中" }
        return isActive ? "有効" : "不明"
    }
}

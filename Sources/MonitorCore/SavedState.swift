import Foundation

/// 無効化する直前の外部ディスプレイ1台分の情報です。再有効化後に配置と解像度を戻すために使います。
public struct SavedDisplay: Codable, Equatable, Sendable {
    public var id: UInt32
    public var name: String?
    public var uuid: String?
    public var identity: DisplayIdentity
    public var origin: DisplayOrigin?
    public var mode: DisplayMode?

    /// 現在のディスプレイ状態から保存用の値を作成します。
    public init(_ display: Display) {
        id = display.id
        name = display.name
        uuid = display.uuid
        identity = display.identity
        origin = display.origin
        mode = display.mode
    }
}

/// state.json に保存する内容です。
public struct SavedState: Codable, Equatable, Sendable {
    public var version = 1
    public var savedAt: Date
    public var displays: [SavedDisplay]

    /// 保存日時と対象ディスプレイから保存内容を作成します。
    public init(savedAt: Date, displays: [SavedDisplay]) {
        self.savedAt = savedAt
        self.displays = displays
    }
}

/// 配置と解像度を戻すディスプレイと、戻さないディスプレイの振り分け結果です。
public struct LayoutRestore: Equatable, Sendable {
    public var restore: [SavedDisplay]
    public var skipped: [SavedDisplay]
}

/// 保存時と同じディスプレイだと確認できたものだけを、配置と解像度の復元対象にします。
///
/// ディスプレイIDと識別情報の両方が一致し、現在有効な外部ディスプレイだけを復元対象にします。
/// 同型のディスプレイでIDが入れ替わった場合に、左右を取り違えて復元することを防ぎます。
public func planLayoutRestore(saved: SavedState, current: [Display]) -> LayoutRestore {
    var result = LayoutRestore(restore: [], skipped: [])
    for entry in saved.displays {
        let match = current.contains {
            $0.id == entry.id && $0.identity == entry.identity && $0.isExternal && $0.isOnline
        }
        if match {
            result.restore.append(entry)
        } else {
            result.skipped.append(entry)
        }
    }
    return result
}

/// state.json の読み込み・保存・削除を行います。
public struct StateStore {
    public let url: URL

    /// 指定した場所の state.json を扱う値を作成します。
    public init(url: URL) {
        self.url = url
    }

    /// 既定の保存場所（~/.config/toggle-ex-displays/state.json）です。
    public static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/toggle-ex-displays/state.json")
    }

    /// 保存内容を読み込みます。ファイルがなければ nil を返し、内容が壊れていればエラーを投げます。
    public func load() throws -> SavedState? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SavedState.self, from: Data(contentsOf: url))
    }

    /// 保存内容を書き込みます。途中で失敗しても壊れたファイルが残らないよう、一括で置き換えます。
    public func save(_ state: SavedState) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(state).write(to: url, options: .atomic)
    }

    /// 保存内容を削除します。ファイルがなければ何もしません。
    public func remove() throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }
}

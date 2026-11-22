import CoreGraphics
import Foundation

/// SkyLight の非公開APIを実行時に取得して呼び出します。非公開APIの使用箇所はこの型に限定します。
struct SkyLight {
    typealias GetDisplayList = @convention(c) (
        UInt32, UnsafeMutablePointer<CGDirectDisplayID>?, UnsafeMutablePointer<UInt32>?
    ) -> CGError
    typealias ConfigureDisplayEnabled = @convention(c) (
        CGDisplayConfigRef?, CGDirectDisplayID, Bool
    ) -> CGError

    static let path = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
    static let maxDisplays: UInt32 = 32

    let getDisplayList: GetDisplayList
    let configureDisplayEnabled: ConfigureDisplayEnabled

    /// 必要なシンボルを取得します。1つでも見つからなければエラーを投げ、何も操作せずに終了できるようにします。
    static func load() throws -> SkyLight {
        guard let handle = dlopen(path, RTLD_LAZY) else {
            throw ToolError.privateAPIUnavailable("\(path) を読み込めません。")
        }
        /// 名前を指定してシンボルを取得し、関数の型に変換します。
        func symbol<T>(_ name: String, as type: T.Type) throws -> T {
            guard let pointer = dlsym(handle, name) else {
                throw ToolError.privateAPIUnavailable("シンボル \(name) が見つかりません。")
            }
            return unsafeBitCast(pointer, to: type)
        }
        return SkyLight(
            getDisplayList: try symbol("CGSGetDisplayList", as: GetDisplayList.self),
            configureDisplayEnabled: try symbol("CGSConfigureDisplayEnabled", as: ConfigureDisplayEnabled.self)
        )
    }

    /// 無効化中を含むすべてのディスプレイIDを取得します。
    func displayIDs() throws -> [CGDirectDisplayID] {
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(Self.maxDisplays))
        var count: UInt32 = 0
        let error = getDisplayList(Self.maxDisplays, &ids, &count)
        guard error == .success else {
            throw ToolError.apiFailed("CGSGetDisplayList", error)
        }
        return Array(ids.prefix(Int(min(count, Self.maxDisplays))))
    }

    /// 1台のディスプレイを有効または無効にします。変更はセッション限りで、再起動・ログアウトで元に戻ります。
    func setEnabled(_ id: CGDirectDisplayID, _ enabled: Bool) -> CGError {
        var config: CGDisplayConfigRef?
        let begin = CGBeginDisplayConfiguration(&config)
        guard begin == .success, let config else { return begin == .success ? .failure : begin }
        let configure = configureDisplayEnabled(config, id, enabled)
        guard configure == .success else {
            CGCancelDisplayConfiguration(config)
            return configure
        }
        return CGCompleteDisplayConfiguration(config, .forSession)
    }
}

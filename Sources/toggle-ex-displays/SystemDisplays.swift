import AppKit
import ColorSync
import CoreGraphics
import IOKit
import MonitorCore

/// macOS の機能を呼び出したときの失敗です。
enum ToolError: Error, CustomStringConvertible {
    case privateAPIUnavailable(String)
    case apiFailed(String, CGError)

    /// ログに記録する説明文です。
    var description: String {
        switch self {
        case .privateAPIUnavailable(let detail):
            return "非公開APIを利用できないため、何も操作せずに終了します。\(detail)"
        case .apiFailed(let name, let error):
            return "\(name) が失敗しました（CGError \(error.rawValue)）。"
        }
    }
}

/// 公開APIと非公開APIを使って、ディスプレイの状態を取得・変更します。
struct SystemDisplays {
    let skyLight: SkyLight

    /// 無効化中を含むすべてのディスプレイの現在の状態を取得します。
    func snapshot() throws -> [Display] {
        let names = screenNames()
        return try skyLight.displayIDs().map { id in
            let online = CGDisplayIsOnline(id) != 0
            let bounds = CGDisplayBounds(id)
            return Display(
                id: id,
                name: names[id],
                uuid: uuid(of: id),
                identity: DisplayIdentity(
                    vendor: CGDisplayVendorNumber(id),
                    model: CGDisplayModelNumber(id),
                    serial: CGDisplaySerialNumber(id)
                ),
                isBuiltin: CGDisplayIsBuiltin(id) != 0,
                isOnline: online,
                isActive: CGDisplayIsActive(id) != 0,
                isMain: CGDisplayIsMain(id) != 0,
                isMirrored: CGDisplayIsInMirrorSet(id) != 0,
                origin: online ? DisplayOrigin(x: Int(bounds.origin.x), y: Int(bounds.origin.y)) : nil,
                mode: online ? CGDisplayCopyDisplayMode(id).map(modeValue) : nil
            )
        }
    }

    /// IOKit から蓋の開閉状態を取得します。取得できなければ unknown を返します。
    func lidState() -> LidState {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard service != 0 else { return .unknown }
        defer { IOObjectRelease(service) }
        let property = IORegistryEntryCreateCFProperty(
            service, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)
        guard let closed = property?.takeRetainedValue() as? Bool else { return .unknown }
        return closed ? .closed : .open
    }

    /// 保存済みの配置と解像度を1回の構成変更でまとめて適用します。
    func applyLayout(_ entries: [SavedDisplay]) -> CGError {
        var config: CGDisplayConfigRef?
        let begin = CGBeginDisplayConfiguration(&config)
        guard begin == .success, let config else { return begin == .success ? .failure : begin }
        for entry in entries {
            if let saved = entry.mode, let mode = matchingMode(saved, for: entry.id) {
                let error = CGConfigureDisplayWithDisplayMode(config, entry.id, mode, nil)
                guard error == .success else {
                    CGCancelDisplayConfiguration(config)
                    return error
                }
            }
            if let origin = entry.origin {
                let error = CGConfigureDisplayOrigin(config, entry.id, Int32(origin.x), Int32(origin.y))
                guard error == .success else {
                    CGCancelDisplayConfiguration(config)
                    return error
                }
            }
        }
        return CGCompleteDisplayConfiguration(config, .forSession)
    }

    /// 保存済みの解像度と同じ表示モードを探します。リフレッシュレートは最も近いものを選びます。
    private func matchingMode(_ saved: DisplayMode, for id: CGDirectDisplayID) -> CGDisplayMode? {
        let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
        let modes = CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode] ?? []
        let sameSize = modes.filter {
            let value = modeValue($0)
            return value.width == saved.width && value.height == saved.height
                && value.pixelWidth == saved.pixelWidth && value.pixelHeight == saved.pixelHeight
        }
        return sameSize.min { abs($0.refreshRate - saved.refreshRate) < abs($1.refreshRate - saved.refreshRate) }
    }

    /// CoreGraphics の表示モードを保存用の値に変換します。
    private func modeValue(_ mode: CGDisplayMode) -> DisplayMode {
        DisplayMode(
            width: mode.width,
            height: mode.height,
            pixelWidth: mode.pixelWidth,
            pixelHeight: mode.pixelHeight,
            refreshRate: mode.refreshRate
        )
    }

    /// ディスプレイのUUID（Universally Unique Identifier）を文字列で取得します。
    private func uuid(of id: CGDirectDisplayID) -> String? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String?
    }

    /// 有効なディスプレイの表示名を取得します。無効化中のディスプレイは名前を取得できません。
    private func screenNames() -> [CGDirectDisplayID: String] {
        var names: [CGDirectDisplayID: String] = [:]
        for screen in NSScreen.screens {
            if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
                names[number.uint32Value] = screen.localizedName
            }
        }
        return names
    }
}

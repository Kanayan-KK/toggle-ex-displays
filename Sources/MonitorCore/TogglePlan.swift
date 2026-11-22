/// MacBook の蓋の開閉状態です。
public enum LidState: Equatable, Sendable {
    case open
    case closed
    case unknown
}

/// 1回の実行で行う操作と、その対象の外部ディスプレイです。
public enum TogglePlan: Equatable, Sendable {
    case enable([Display])
    case disable([Display])
}

/// 安全を確認できないため操作しない理由です。
public enum Refusal: Error, Equatable, CustomStringConvertible {
    case noExternalDisplay
    case lidClosed
    case lidStateUnknown
    case builtinUnavailable
    case externalIsMain(UInt32)
    case mirrored(UInt32)

    /// ログに記録する説明文です。
    public var description: String {
        switch self {
        case .noExternalDisplay:
            return "外部ディスプレイが見つからないため、何も操作しません。"
        case .lidClosed:
            return "蓋が閉じているため、無効化を拒否しました。"
        case .lidStateUnknown:
            return "蓋の開閉状態を取得できないため、無効化を拒否しました。"
        case .builtinUnavailable:
            return "内蔵ディスプレイが有効ではないため、無効化を拒否しました。"
        case .externalIsMain(let id):
            return "外部ディスプレイ #\(id) がメインディスプレイのため、無効化を拒否しました。システム設定で内蔵ディスプレイをメインにしてから再実行してください。"
        case .mirrored(let id):
            return "ディスプレイ #\(id) がミラーリング中のため、無効化を拒否しました。ミラーリングを解除してから再実行してください。"
        }
    }
}

/// 現在のディスプレイ状態から、再有効化・無効化・拒否のどれを行うかを決めます。
///
/// 無効化中の外部ディスプレイが1台でもあれば、その外部ディスプレイを再有効化します。
/// それ以外で有効な外部ディスプレイがあれば、安全条件をすべて満たす場合に限り、すべての外部ディスプレイを無効化します。
public func planToggle(displays: [Display], lid: LidState) -> Result<TogglePlan, Refusal> {
    let externals = displays.filter(\.isExternal).sorted { $0.id < $1.id }
    let disabled = externals.filter { !$0.isOnline }
    if !disabled.isEmpty {
        return .success(.enable(disabled))
    }

    let enabled = externals.filter(\.isOnline)
    if enabled.isEmpty {
        return .failure(.noExternalDisplay)
    }
    switch lid {
    case .closed: return .failure(.lidClosed)
    case .unknown: return .failure(.lidStateUnknown)
    case .open: break
    }
    guard let builtin = displays.first(where: { $0.isBuiltin && $0.isOnline && $0.isActive }) else {
        return .failure(.builtinUnavailable)
    }
    if let main = enabled.first(where: \.isMain) {
        return .failure(.externalIsMain(main.id))
    }
    if let mirrored = ([builtin] + enabled).first(where: \.isMirrored) {
        return .failure(.mirrored(mirrored.id))
    }
    return .success(.disable(enabled))
}

/// 保存済みの対象を、最新のディスプレイ一覧から探し直します。
///
/// ディスプレイIDと識別情報の両方が一致するものを優先します。
/// IDが変わっていた場合は、識別情報が一致する外部ディスプレイがちょうど1台のときだけ同じディスプレイとみなします。
/// 区別できない場合は nil を返し、誤操作を防ぎます。
public func resolveTarget(_ target: Display, in displays: [Display]) -> Display? {
    let externals = displays.filter(\.isExternal)
    if let same = externals.first(where: { $0.id == target.id && $0.identity == target.identity }) {
        return same
    }
    let candidates = externals.filter { $0.identity == target.identity }
    return candidates.count == 1 ? candidates[0] : nil
}

/// 再有効化をやり直すまでの待ち時間（秒）です。要素数がやり直しの最大回数になります。
public let retryDelays: [Double] = [1, 2, 4]

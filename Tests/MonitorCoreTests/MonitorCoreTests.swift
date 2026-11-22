import Foundation
import Testing
@testable import MonitorCore

let dellA = DisplayIdentity(vendor: 0x10AC, model: 0xA0C4, serial: 111)
let dellB = DisplayIdentity(vendor: 0x10AC, model: 0xA0C4, serial: 222)
let twin = DisplayIdentity(vendor: 0x10AC, model: 0xA0C4, serial: 0)

/// テスト用の内蔵ディスプレイを作成します。
func builtin(active: Bool = true, main: Bool = true, mirrored: Bool = false) -> Display {
    Display(
        id: 1, identity: DisplayIdentity(vendor: 0x610, model: 0xA050, serial: 0),
        isBuiltin: true, isOnline: active, isActive: active, isMain: main, isMirrored: mirrored)
}

/// テスト用の外部ディスプレイを作成します。
func external(_ id: UInt32, _ identity: DisplayIdentity, online: Bool = true, main: Bool = false, mirrored: Bool = false) -> Display {
    Display(
        id: id, identity: identity, isBuiltin: false, isOnline: online, isActive: online,
        isMain: main, isMirrored: mirrored, origin: DisplayOrigin(x: 1512, y: 0))
}

/// 再有効化・無効化・拒否の判定を検証します。
@Suite struct PlanToggleTests {
    @Test func 外部2台が有効なら両方を無効化する() {
        let a = external(2, dellA), b = external(3, dellB)
        #expect(planToggle(displays: [builtin(), a, b], lid: .open) == .success(.disable([a, b])))
    }

    @Test func 外部1台だけでも無効化する() {
        let a = external(2, dellA)
        #expect(planToggle(displays: [builtin(), a], lid: .open) == .success(.disable([a])))
    }

    @Test func 無効化中の外部があれば再有効化する() {
        let a = external(2, dellA, online: false), b = external(3, dellB, online: false)
        #expect(planToggle(displays: [builtin(), a, b], lid: .closed) == .success(.enable([a, b])))
    }

    @Test func 有効と無効が混在すれば無効化中の外部だけを再有効化する() {
        let a = external(2, dellA, online: false), b = external(3, dellB)
        #expect(planToggle(displays: [builtin(), a, b], lid: .open) == .success(.enable([a])))
    }

    @Test func 接続解除された登録は無効化中の外部として扱わない() {
        let ghost = Display(id: 4, identity: DisplayIdentity(vendor: 0, model: 0, serial: 0),
                            isBuiltin: false, isOnline: false, isActive: false)
        #expect(planToggle(displays: [builtin(), ghost], lid: .open) == .failure(.noExternalDisplay))
    }

    @Test(arguments: [(LidState.closed, Refusal.lidClosed), (LidState.unknown, Refusal.lidStateUnknown)])
    func 蓋が開いていると確認できなければ無効化を拒否する(lid: LidState, refusal: Refusal) {
        #expect(planToggle(displays: [builtin(), external(2, dellA)], lid: lid) == .failure(refusal))
    }

    @Test func 内蔵ディスプレイが有効でなければ無効化を拒否する() {
        let displays = [builtin(active: false, main: false), external(2, dellA, main: true)]
        #expect(planToggle(displays: displays, lid: .open) == .failure(.builtinUnavailable))
    }

    @Test func 外部ディスプレイがメインなら無効化を拒否する() {
        let displays = [builtin(main: false), external(2, dellA, main: true), external(3, dellB)]
        #expect(planToggle(displays: displays, lid: .open) == .failure(.externalIsMain(2)))
    }

    @Test func ミラーリング中なら無効化を拒否する() {
        let displays = [builtin(mirrored: true), external(2, dellA, mirrored: true)]
        #expect(planToggle(displays: displays, lid: .open) == .failure(.mirrored(1)))
    }
}

/// ディスプレイIDが変わったときの対象の探し直しを検証します。
@Suite struct ResolveTargetTests {
    @Test func IDが変わっても識別情報が一意なら同じディスプレイとして扱う() {
        let saved = external(2, dellA, online: false)
        let current = external(7, dellA, online: false)
        #expect(resolveTarget(saved, in: [builtin(), current, external(8, dellB)]) == current)
    }

    @Test func 同じIDでも識別情報が異なるディスプレイは操作対象にしない() {
        let saved = external(2, dellA, online: false)
        #expect(resolveTarget(saved, in: [builtin(), external(2, dellB)]) == nil)
    }

    @Test func IDが変わり同型の2台を区別できなければ操作対象を決めない() {
        let saved = external(2, twin, online: false)
        let current = [builtin(), external(7, twin, online: false), external(8, twin, online: false)]
        #expect(resolveTarget(saved, in: current) == nil)
    }
}

/// 配置と解像度を戻す対象の振り分けを検証します。
@Suite struct LayoutRestoreTests {
    @Test func IDと識別情報が一致したディスプレイだけ配置を復元する() {
        let saved = SavedState(savedAt: Date(), displays: [
            SavedDisplay(external(2, twin)), SavedDisplay(external(3, twin)),
        ])
        let plan = planLayoutRestore(saved: saved, current: [builtin(), external(2, twin), external(9, twin)])
        #expect(plan.restore.map(\.id) == [2])
        #expect(plan.skipped.map(\.id) == [3])
    }
}

/// state.json の保存と読み込みを検証します。
@Suite struct StateStoreTests {
    let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)

    @Test func 保存した構成を読み込める() throws {
        let store = StateStore(url: directory.appendingPathComponent("state.json"))
        #expect(try store.load() == nil)
        let state = SavedState(savedAt: Date(timeIntervalSince1970: 1_800_000_000), displays: [
            SavedDisplay(external(2, dellA)),
        ])
        try store.save(state)
        #expect(try store.load() == state)
        try store.remove()
        #expect(try store.load() == nil)
    }

    @Test func 壊れた状態ファイルは読み込みエラーにする() throws {
        let url = directory.appendingPathComponent("state.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: url)
        #expect(throws: (any Error).self) { try StateStore(url: url).load() }
    }
}

import Foundation
import MonitorCore

let usage = """
    使い方: toggle-ex-displays [--status | --dry-run]
      引数なし   外部ディスプレイの有効・無効を切り替える
      --status   ディスプレイの状態を表示する
      --dry-run  操作せずに、対象と予定する操作を表示する
    """

/// すべてのディスプレイの状態、蓋の状態、state.json の有無を表示します。
func printStatus(_ system: SystemDisplays, _ store: StateStore) -> Int32 {
    let displays: [Display]
    do {
        displays = try system.snapshot()
    } catch {
        print("\(error)")
        return 1
    }
    let saved: SavedState?
    let stateText: String
    do {
        saved = try store.load()
        stateText = saved.map { "あり（\($0.displays.count) 台、\($0.savedAt)）" } ?? "なし"
    } catch {
        saved = nil
        stateText = "読み込み不可（\(error.localizedDescription)）"
    }
    for display in displays {
        let savedName = saved?.displays
            .first { $0.id == display.id && $0.identity == display.identity }?.name
            .map { "\($0)（無効化前の名前）" }
        let mode = display.mode.map(\.description) ?? (display.isOnline ? "取得不可" : "取得不可（無効化中）")
        print(
            """
            #\(display.id) \(display.name ?? savedName ?? "名前不明")
              種類: \(display.isBuiltin ? "内蔵" : "外部")  状態: \(display.stateLabel)  メイン: \(display.isMain ? "はい" : "いいえ")
              解像度: \(mode)
              識別情報: \(display.identity)  UUID: \(display.uuid ?? "取得不可")
            """)
    }
    let lid =
        switch system.lidState() {
        case .open: "開"
        case .closed: "閉"
        case .unknown: "不明"
        }
    print("蓋の状態: \(lid)")
    print("state.json: \(stateText)")
    return 0
}

let log = Log()
let arguments = CommandLine.arguments.dropFirst().filter { !$0.hasPrefix("-psn_") }
let skyLight: SkyLight
do {
    skyLight = try SkyLight.load()
} catch {
    log.write("\(error)")
    exit(3)
}
let system = SystemDisplays(skyLight: skyLight)
let store = StateStore(url: StateStore.defaultURL)
let toggler = Toggler(system: system, store: store, log: log)

switch arguments {
case []:
    exit(toggler.run(dryRun: false))
case ["--dry-run"]:
    exit(toggler.run(dryRun: true))
case ["--status"]:
    exit(printStatus(system, store))
default:
    FileHandle.standardError.write(Data((usage + "\n").utf8))
    exit(64)
}

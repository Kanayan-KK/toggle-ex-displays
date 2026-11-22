import Foundation
import MonitorCore

/// 外部ディスプレイの無効化と再有効化を、1台ずつ確認しながら実行します。
struct Toggler {
    let system: SystemDisplays
    let store: StateStore
    let log: Log

    static let settleSeconds = 1.0
    static let verifyTimeoutSeconds = 3.0
    static let pollSeconds = 0.25

    /// 現在の状態から操作を決めて実行し、終了コードを返します。dryRun が真なら予定する操作の表示だけを行います。
    func run(dryRun: Bool) -> Int32 {
        let displays: [Display]
        do {
            displays = try system.snapshot()
        } catch {
            log.write("ディスプレイ一覧を取得できません。\(error)")
            return 1
        }
        switch planToggle(displays: displays, lid: system.lidState()) {
        case .failure(let refusal):
            log.write("拒否：\(refusal)")
            return 2
        case .success(let plan) where dryRun:
            print(describe(plan))
            return 0
        case .success(.disable(let targets)):
            return disable(targets)
        case .success(.enable(let targets)):
            return enable(targets)
        }
    }

    /// 予定する操作を表示用の文字列にします。
    private func describe(_ plan: TogglePlan) -> String {
        let (action, targets): (String, [Display]) = switch plan {
        case .disable(let targets): ("無効化", targets)
        case .enable(let targets): ("再有効化", targets)
        }
        let lines = targets.map { "  #\($0.id) \($0.name ?? "名前不明") \($0.identity)" }
        return (["予定する操作：外部ディスプレイ \(targets.count) 台を\(action)"] + lines).joined(separator: "\n")
    }

    /// 構成を保存してから外部ディスプレイを1台ずつ無効化します。途中で失敗したらロールバックします。
    private func disable(_ targets: [Display]) -> Int32 {
        log.write("無効化を開始します：\(targets.map { "#\($0.id)" }.joined(separator: ", "))")
        do {
            try store.save(SavedState(savedAt: Date(), displays: targets.map(SavedDisplay.init)))
        } catch {
            log.write("state.json を保存できないため、無効化を中止しました。\(error)")
            return 1
        }

        var touched: [Display] = []
        for (index, target) in targets.enumerated() {
            if index > 0 { Thread.sleep(forTimeInterval: Self.settleSeconds) }
            guard let current = try? system.snapshot(), builtinActive(current) else {
                return rollback(touched, reason: "内蔵ディスプレイが有効であることを確認できません。")
            }
            guard let display = resolveTarget(target, in: current), display.isOnline else {
                return rollback(touched, reason: "対象 #\(target.id) を識別できません。")
            }
            touched.append(display)
            let error = system.skyLight.setEnabled(display.id, false)
            guard error == .success else {
                return rollback(touched, reason: "#\(display.id) の無効化に失敗しました（CGError \(error.rawValue)）。")
            }
            let verified = waitUntil { displays in
                displays.first { $0.id == display.id }?.isOnline != true && builtinActive(displays)
            }
            guard verified else {
                return rollback(touched, reason: "#\(display.id) の無効化を確認できません。")
            }
            log.write("#\(display.id) を無効化しました。")
        }
        log.write("外部ディスプレイ \(touched.count) 台の無効化が完了しました。")
        return 0
    }

    /// 無効化の途中で失敗したときに、操作済みのディスプレイを再有効化して元の構成に戻します。
    private func rollback(_ touched: [Display], reason: String) -> Int32 {
        log.write("失敗：\(reason)")
        guard !touched.isEmpty else {
            try? store.remove()
            return 1
        }
        log.write("ロールバックを開始します。")
        let failed = enableAll(touched)
        if failed.isEmpty {
            try? store.remove()
            log.write("ロールバックが完了しました。元の構成に戻しました。")
        } else {
            log.write("ロールバックに失敗しました：\(failed.map { "#\($0.id)" }.joined(separator: ", "))\n\(recoverySteps)")
        }
        return 1
    }

    /// 外部ディスプレイを再有効化し、保存済みの配置と解像度を戻します。
    private func enable(_ targets: [Display]) -> Int32 {
        log.write("再有効化を開始します：\(targets.map { "#\($0.id)" }.joined(separator: ", "))")
        let failed = enableAll(targets)
        Thread.sleep(forTimeInterval: Self.settleSeconds)
        restoreLayout()
        guard failed.isEmpty else {
            log.write("再有効化に失敗しました：\(failed.map { "#\($0.id)" }.joined(separator: ", "))\n\(recoverySteps)")
            return 1
        }
        try? store.remove()
        log.write("外部ディスプレイ \(targets.count) 台の再有効化が完了しました。")
        return 0
    }

    /// 対象をすべて再有効化し、再有効化できなかったディスプレイを返します。
    private func enableAll(_ targets: [Display]) -> [Display] {
        targets.filter { !enableOne($0) }
    }

    /// 1台を再有効化します。試行のたびにディスプレイを再列挙して対象を探し直し、上限回数までやり直します。
    private func enableOne(_ target: Display) -> Bool {
        for (attempt, delay) in ([0] + retryDelays).enumerated() {
            if delay > 0 { Thread.sleep(forTimeInterval: delay) }
            guard let current = try? system.snapshot() else { continue }
            guard let display = resolveTarget(target, in: current) else {
                log.write("試行 \(attempt + 1)：#\(target.id)（\(target.identity)）を識別できないため、操作しません。")
                continue
            }
            if display.isOnline { return true }
            let error = system.skyLight.setEnabled(display.id, true)
            if waitUntil({ $0.first { $0.id == display.id }?.isOnline == true }) {
                log.write("#\(display.id) を再有効化しました。")
                return true
            }
            log.write("試行 \(attempt + 1)：#\(display.id) の再有効化に失敗しました（CGError \(error.rawValue)）。")
        }
        return false
    }

    /// state.json の情報で配置と解像度を戻します。同じディスプレイと確認できないものは戻しません。
    private func restoreLayout() {
        let saved: SavedState
        do {
            guard let loaded = try store.load() else {
                log.write("state.json がないため、配置と解像度は macOS の既定のままにします。")
                return
            }
            saved = loaded
        } catch {
            log.write("state.json を読み込めないため、配置と解像度は macOS の既定のままにします。\(error)")
            return
        }
        guard let current = try? system.snapshot() else { return }
        let plan = planLayoutRestore(saved: saved, current: current)
        for entry in plan.skipped {
            log.write("警告：#\(entry.id)（\(entry.identity)）を保存時と同じディスプレイとして確認できないため、配置と解像度を復元しません。")
        }
        guard !plan.restore.isEmpty else { return }
        let error = system.applyLayout(plan.restore)
        if error == .success {
            log.write("配置と解像度を復元しました：\(plan.restore.map { "#\($0.id)" }.joined(separator: ", "))")
        } else {
            log.write("配置と解像度の復元に失敗しました（CGError \(error.rawValue)）。")
        }
    }

    /// 内蔵ディスプレイが有効なとき真を返します。
    private func builtinActive(_ displays: [Display]) -> Bool {
        displays.contains { $0.isBuiltin && $0.isOnline && $0.isActive }
    }

    /// 条件を満たすまで、上限時間の範囲でディスプレイの状態を取得し直します。
    private func waitUntil(_ condition: ([Display]) -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(Self.verifyTimeoutSeconds)
        repeat {
            if let displays = try? system.snapshot(), condition(displays) { return true }
            Thread.sleep(forTimeInterval: Self.pollSeconds)
        } while Date() < deadline
        return false
    }
}

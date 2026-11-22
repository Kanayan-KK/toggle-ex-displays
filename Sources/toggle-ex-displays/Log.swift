import Foundation

/// ~/Library/Logs/toggle-ex-displays.log に実行結果を記録します。ターミナルから実行した場合は標準エラー出力にも表示します。
struct Log {
    static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/toggle-ex-displays.log")

    let echo = isatty(STDERR_FILENO) != 0

    /// 日時を付けて1行を記録します。
    func write(_ message: String) {
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"
        if echo {
            FileHandle.standardError.write(Data(line.utf8))
        }
        let data = Data(line.utf8)
        if let handle = try? FileHandle(forWritingTo: Self.url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? FileManager.default.createDirectory(
                at: Self.url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: Self.url)
        }
    }
}

/// 再有効化やロールバックに失敗したときにログへ記録する手動復旧手順です。
let recoverySteps = """
    手動復旧手順（上から順に試してください）：
      1. 再度このツールを実行する。
      2. システム設定 > ディスプレイ で外部ディスプレイが表示されているか確認する。
      3. 外部ディスプレイのケーブルを抜き差しする。
      4. ログアウトして再ログインする（無効化はセッション限りのため、外部ディスプレイが復帰する）。
      5. Mac を再起動する。
    """

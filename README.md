# toggle-ex-displays

toggle-ex-displays は、MacBook に接続した外部ディスプレイの有効・無効を、1回の実行で切り替えるツールです。
toggle-ex-displays は画面を暗くするのではなく、macOS のディスプレイ構成から外部ディスプレイを外します。
toggle-ex-displays は無料の Apple 公式開発ツールだけで作成でき、有料アプリや常駐するプロセスを必要としません。

## 動作の流れ

toggle-ex-displays は実行のたびにディスプレイの実際の状態を取得し、行う操作を決めます。

```mermaid
flowchart TD
    start([toggle-ex-displays を起動]) --> list[無効化中を含む全ディスプレイを取得]
    list --> q1{無効化中の外部ディスプレイがある?}
    q1 -- ある --> enable[無効化中の外部ディスプレイを再有効化]
    enable --> layout[保存済みの配置と解像度を復元]
    q1 -- ない --> q2{有効な外部ディスプレイがある?}
    q2 -- ない --> refuse([何もせず終了])
    q2 -- ある --> safe{安全条件をすべて満たす?}
    safe -- 満たさない --> refuse
    safe -- 満たす --> save[state.json に配置と解像度を保存]
    save --> disable[外部ディスプレイを1台ずつ無効化して確認]
    disable -- 途中で失敗 --> rollback[無効化済みのディスプレイを再有効化]
```

無効化の安全条件は次のとおりです。条件を1つでも満たさない場合、toggle-ex-displays は何も操作しません。

| 条件 | 確認方法 |
| --- | --- |
| 蓋が開いている | IOKit の `AppleClamshellState` を取得する。取得できない場合も拒否する |
| 内蔵ディスプレイが有効である | ディスプレイ一覧で内蔵ディスプレイの状態を確認する |
| メインディスプレイが内蔵ディスプレイである | 外部ディスプレイがメインの場合は拒否する |
| ミラーリングしていない | ミラーリング中のディスプレイがあれば拒否する |

再有効化は画面を失う危険がないため、蓋の状態にかかわらず実行します。

## 必要な環境

- Apple Silicon の MacBook
- macOS 14 以降（動作確認済みは macOS 26.7.3 のみ）

## インストール

ターミナルで、次のコマンドを実行します。

```sh
repo=https://raw.githubusercontent.com/Kanayan-KK/toggle-ex-displays/main
curl -fsSL "$repo/install.sh" | bash
```

```mermaid
flowchart LR
    A["install.sh"] -->|ダウンロード| B["GitHub の Releases の<br>組み立て済みのアプリ"]
    B -->|入れる| C["~/Applications/<br>toggle-ex-displays.app"]
```

更新するときも、同じコマンドを実行します。

`install.sh` が行う操作は、次の3つだけです。実行前に内容を確認したい場合は、[install.sh](install.sh) を読んでください。

1. Apple Silicon の Mac であることを確認する。
2. Releases から `toggle-ex-displays.zip` をダウンロードして展開する。
3. `~/Applications/toggle-ex-displays.app` を置き換える。

### Apple の正式な署名について

toggle-ex-displays.app には、Apple の開発者証明書による署名と、Apple の公証（Apple による事前の確認）がありません。
作者が Apple の開発者登録をしていないためです。

| 影響 | 内容 |
| --- | --- |
| Apple の確認 | Apple は、このアプリに悪意のある処理がないかを確認していません |
| ブラウザーで zip を取得した場合 | 「開発元を確認できません」と表示されます。システム設定の「プライバシーとセキュリティ」で「このまま開く」を押します |

不安な場合は、次の「ソースから組み立てる」の手順で、自分で組み立ててください。

### ソースから組み立てる

ソースから組み立てるには、Xcode Command Line Tools（`xcode-select --install` で無料で導入できます）が必要です。

```sh
git clone https://github.com/Kanayan-KK/toggle-ex-displays.git
cd toggle-ex-displays
./scripts/build-app.sh
cp -R build/toggle-ex-displays.app ~/Applications/
```

`build-app.sh` は、Swift Package Manager でビルドした実行ファイルを `toggle-ex-displays.app` にまとめ、アドホック署名（開発者証明書を使わない署名）を付けます。

アプリのアイコン（`Resources/AppIcon.icns`）は、`scripts/make-icon.swift` で描画した画像から作成しています。アイコンを作り直す場合は、次のコマンドを実行します。

```sh
swiftc scripts/make-icon.swift -o build/make-icon
build/make-icon build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
```

## 使い方

| 起動方法 | 手順 |
| --- | --- |
| Finder | `~/Applications/toggle-ex-displays.app` をダブルクリックする |
| Spotlight | 「toggle-ex-displays」と入力して起動する |
| Dock | `toggle-ex-displays.app` を Dock にドラッグし、クリックする |
| キーボードショートカット | ショートカット App で「App を開く」に toggle-ex-displays.app を指定し、ショートカットのキーを割り当てる |

toggle-ex-displays は画面に何も表示しません。結果は `~/Library/Logs/toggle-ex-displays.log` に記録されます。
ログは macOS の「コンソール」App、または次のコマンドで確認できます。

```sh
tail -n 20 ~/Library/Logs/toggle-ex-displays.log
```

ターミナルからは、検証用の引数を指定して実行できます。

```sh
~/Applications/toggle-ex-displays.app/Contents/MacOS/toggle-ex-displays --status
~/Applications/toggle-ex-displays.app/Contents/MacOS/toggle-ex-displays --dry-run
```

| 引数 | 動作 |
| --- | --- |
| なし | 外部ディスプレイの有効・無効を切り替える |
| `--status` | 全ディスプレイの名前、内蔵・外部の区別、ID（識別番号）、識別情報、状態、メインかどうか、解像度を表示する |
| `--dry-run` | ディスプレイを操作せず、対象と予定する操作を表示する |

| 終了コード | 意味 |
| --- | --- |
| 0 | 成功 |
| 1 | 操作に失敗した |
| 2 | 安全条件を満たさないため拒否した |
| 3 | 必要な非公開APIが見つからないため、何も操作せずに終了した |
| 64 | 引数が正しくない |

## 保存するファイル

| ファイル | 内容 |
| --- | --- |
| `~/.config/toggle-ex-displays/state.json` | 無効化する直前の外部ディスプレイの識別情報、配置、解像度。再有効化に成功すると削除する |
| `~/Library/Logs/toggle-ex-displays.log` | 実行結果、拒否の理由、失敗時の手動復旧手順 |

## アンインストール

アプリと保存したファイルを削除するには、次のコマンドを実行します。

```sh
rm -rf ~/Applications/toggle-ex-displays.app
rm -rf ~/.config/toggle-ex-displays
rm -f ~/Library/Logs/toggle-ex-displays.log
```

## 開発

```sh
swift build
./scripts/test.sh
```

`scripts/test.sh` は、Command Line Tools だけの環境で `swift test` がテスト用フレームワーク（Swift Testing）を見つけられない問題を補います。
Xcode を使う環境では `swift test` と同じ動作をします。

```text
Sources/
  MonitorCore/     macOS に依存しない判定処理（単体テストの対象）
  toggle-ex-displays/      macOS の機能を呼び出す処理と起動処理
    SkyLight.swift 非公開APIの呼び出し（使用箇所をこのファイルに限定）
Tests/MonitorCoreTests/
docs/
  adr/             設計判断の記録
  manual-test.md   実機テスト手順
```

## 配布

作者が新しい版を配るときは、配布用の zip を作り、GitHub の Releases に置きます。

```sh
./scripts/build-app.sh release
gh release create v1.0.0 build/toggle-ex-displays.zip
```

`install.sh` は、最新の Releases の `toggle-ex-displays.zip` を取得します。

## 技術的な制約

### 非公開APIへの依存

公開API（CoreGraphics）で可能な操作は、配置の変更とミラーリングだけです。
外部ディスプレイをディスプレイ構成から外すため、toggle-ex-displays は SkyLight の非公開APIを使います。

| 関数 | 用途 |
| --- | --- |
| `CGSConfigureDisplayEnabled(CGDisplayConfigRef, CGDirectDisplayID, bool) -> CGError` | ディスプレイの有効・無効を切り替える |
| `CGSGetDisplayList(uint32_t, CGDirectDisplayID *, uint32_t *) -> CGError` | 無効化中を含む全ディスプレイを取得する |

- toggle-ex-displays は起動時に `dlopen` と `dlsym` で両方の関数の存在を確認します。
  どちらかが見つからない場合、toggle-ex-displays は何も操作せずに終了コード3で終了します。
- 関数の引数の型は、参考にした3件のOSS（displayplacer、aspace、MacDisplay）の宣言と一致させました。
- macOS の更新によって、関数が削除されたり動作が変わったりする可能性があります。Apple はこれらの関数の動作を保証していません。

### 公開APIで取得・変更できる情報

| API | 取得・変更できる情報 | 無効化中のディスプレイ |
| --- | --- | --- |
| `CGGetOnlineDisplayList` | 接続中のディスプレイ一覧 | 一覧から消える |
| `CGGetActiveDisplayList` | 描画に使われているディスプレイ一覧 | 一覧から消える |
| `CGDisplayIsBuiltin` | 内蔵ディスプレイかどうか | 取得できる |
| `CGMainDisplayID` | メインディスプレイのID | 対象外 |
| `CGBeginDisplayConfiguration` / `CGCompleteDisplayConfiguration` | 構成変更の開始と確定 | 非公開APIと組み合わせて使う |
| `CGConfigureDisplayOrigin` | ディスプレイの配置 | 再有効化後の配置の復元に使う |

### 無効化の持続範囲

無効化はセッション限り（`kCGConfigureForSession`）です。ログアウトまたは再起動をすると、外部ディスプレイは自動的に有効に戻ります。
この設計により、どのような失敗が起きても、再起動で必ずすべてのディスプレイを有効に戻せます（`docs/adr/0001-private-api-session-scoped-disable.md`）。

### 状態の変化への対応

| 状態の変化 | toggle-ex-displays の動作 |
| --- | --- |
| 再起動・ログアウト | 外部ディスプレイが自動的に有効に戻る。次の実行では有効な外部ディスプレイを無効化する |
| スリープからの復帰 | 実行のたびに状態を取得し直すため、復帰後の実際の状態に合わせて操作を決める |
| ケーブルの再接続 | ディスプレイIDが変わっても、識別情報（製造元・機種・シリアル番号）が一意に一致すれば同じディスプレイとして扱う |
| 同型のディスプレイ2台 | 区別できない場合は配置と解像度を復元せず、ログに警告を記録する |
| `state.json` がない・壊れている | 無効化中の外部ディスプレイを再有効化し、配置と解像度は macOS の既定に任せる |

### 実機での検証結果

検証環境は、MacBook Pro（Apple Silicon）、macOS 26.7.3、内蔵ディスプレイ1台、
外部ディスプレイ2台（JAPANNEXT MNT 縦向き 1440x2560、XV270K V4 2560x1440）です。

| テスト | 結果 |
| --- | --- |
| T0 確認だけ | 3台を正しく取得し、外部2台を無効化の対象として選んだ |
| T1 無効化 | 外部2台が約1秒で無効化された。無効化中もディスプレイIDと識別情報は変わらなかった |
| T2 再有効化 | 外部2台が約2秒で再有効化され、縦向きを含む解像度と配置が無効化前に戻った |
| T3 繰り返し | 無効化と再有効化を4回連続で実行し、すべて成功した |
| T6 .app 起動 | `toggle-ex-displays.app` から起動し、問題なく切り替わった |

### 未検証の事項

次の事項は、実機テスト（`docs/manual-test.md`）で確認する必要があります。

- 拒否条件（外部ディスプレイがメインの場合、ミラーリング中の場合）
- スリープ復帰後に、無効化した外部ディスプレイが無効のまま維持されるかどうか（参考OSSの間で記述が異なります）
- 外部ディスプレイを接続解除した後に、ディスプレイ一覧に実体のない登録が残るかどうか
- ケーブルの再接続でディスプレイIDが変わった場合の再識別

## 復旧方法

toggle-ex-displays は、再有効化に失敗するとディスプレイを探し直し、1秒・2秒・4秒の間隔で最大3回やり直します。
すべて失敗した場合は、次の手順を上から順に試してください。

1. toggle-ex-displays をもう一度実行する。
2. システム設定の「ディスプレイ」で、外部ディスプレイが表示されているか確認する。
3. 外部ディスプレイのケーブルを抜き差しする。
4. ログアウトして再ログインする。
5. Mac を再起動する。

## 参考にしたOSS

toggle-ex-displays は次のOSSの実装方式と制限事項を参考にしました。toggle-ex-displays はこれらのコードを流用していません。

| OSS | ライセンス | 参考にした点 |
| --- | --- | --- |
| [jakehilborn/displayplacer](https://github.com/jakehilborn/displayplacer) | MIT | 非公開APIの関数宣言 |
| [asumaran/aspace](https://github.com/asumaran/aspace) | MIT | 非公開APIの関数宣言 |
| [jjongkwann/MacDisplay](https://github.com/jjongkwann/MacDisplay) | MIT | 無効化中のディスプレイの再列挙、再有効化前のID再取得、実体のない登録の判定 |
| [SamuelRioTz/SimpleDisplay](https://github.com/SamuelRioTz/SimpleDisplay) | GPL-3.0 | 再有効化後に解像度が既定値に戻る問題、連続した構成変更の危険性（説明のみ参照） |

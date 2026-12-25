<p align="center">
  <img src="assets/banner.png" alt="netdot" width="900">
</p>

<p align="center">
  <b>今ネットが本当に使えるかを、メニューバーで一目で。</b><br>
  Is the internet actually up? Your menu bar knows.
</p>

<p align="center">
  <img alt="license: MIT" src="https://img.shields.io/badge/license-MIT-30d158">
  <img alt="platform: macOS 13+" src="https://img.shields.io/badge/platform-macOS%2013%2B-0a84ff">
  <img alt="built with Swift" src="https://img.shields.io/badge/built%20with-Swift-f05138">
  <img alt="no telemetry" src="https://img.shields.io/badge/telemetry-none-3f9c6d">
</p>

<p align="center">
  <a href="#日本語">日本語</a> · <a href="#english">English</a>
</p>

---

## 日本語

メニューバーに「今インターネットが実際に使えるか」を、応答時間つきの信号機として出すだけの、小さな macOS アプリです。

新幹線の車内 Wi-Fi は、トンネルに入るたびに途切れます。Wi-Fi のアイコンはつながって見えるので、本当に使えるのか、いつ戻ったのかがわかりません。netdot は、使えるときは緑、遅いときは橙、本当に切れているときは赤で、ひと目で教えてくれます。

<p align="center">
  <img src="assets/menubar-dark.png" alt="メニューバーの netdot: 緑 12ms は使える、橙 286ms は遅い、赤はオフライン" width="520">
</p>

### 赤なら本当に切れている

一瞬の途切れでは赤になりません。続けて 2 回確認に失敗したときだけ赤になるので、赤なら本当につながっていません。つながりが戻ればすぐ元に戻り、メニューの 1 行目には今の状態になった時刻が出ます（`使える（21:03:15 から）`）。いつ戻ったか、いつから切れているかがいつでもわかります。

![赤なら本当に切れている: 新幹線の道中をタイムラインで](assets/timeline.png)

応答時間が 200 ms 以下なら緑、200 ms を超えると橙で、応答時間も表示します。赤は `✕ オフライン` と表示されます。

### Wi-Fi のログイン切れも分かる

新幹線の無料 Wi-Fi は、しばらくするとログインが切れます。ネットワークにはつながったままなのに、ログインし直すまで何も開かず、ただの赤いオフラインではトンネルと見分けがつきません。netdot はこれを専用の状態として、紫の `⚠︎ 要ログイン` で表示します。メニューの **ログイン画面を開く…** をクリックすればログイン画面が開き、ログインできればひとりでに緑へ戻ります。

<p align="center">
  <img src="assets/captive-dark.png" alt="メニューバーに紫の「要ログイン」。メニューを開き「ログイン画面を開く…」を選んでいるところ" width="520">
</p>

### Wi-Fi のようすもひと目で

状態の隣に、Wi-Fi の規格・チャネル・空間ストリーム数をメニューバーに表示します（例: `ax/36 2x2` は Wi-Fi 6・チャネル 36・2 ストリーム）。帯域・チャネル幅・信号の強さ・通信速度はメニューで見られます。ストリーム数は推定値です（仕組みを参照）。有線 LAN のときは Wi-Fi の詳細はなく、使えるかどうかだけを表示します。

<p align="center">
  <img src="assets/menu-dark.png" alt="チャネル分布のサブメニューを開いた netdot のメニュー" width="640">
</p>

### チャネル分布

メニューの **チャネル分布** を開くと、Wi-Fi の混み具合を図で確認できます。自分のネットワークはアクセントカラー、周囲のネットワークはグレーの山で描かれます。横軸はチャネル、縦軸は信号強度（dBm）です。各帯域の見出しに、周囲の件数と、自分のチャネルと重なっている件数が表示されます。

<p align="center">
  <img src="assets/chart-dark.png" alt="2.4・5・6 GHz 帯のチャネル分布グラフ" width="380">
</p>

### 動作環境

- macOS 13 Ventura 以降
- Xcode Command Line Tools（`xcode-select --install`）

### インストール

**かんたんな方法（おすすめ）:** [リリースページ](https://github.com/ksn0ky/netdot/releases/latest) から `netdot-〈バージョン〉.zip` をダウンロードし、中の **netdot** を「アプリケーション」フォルダに入れて開きます。公証されていないため、初回だけ macOS に止められます。開きかたはリリースページに書いてあります。

**自分でビルドする:** Xcode のコマンドラインツールが必要です。

```bash
git clone https://github.com/ksn0ky/netdot.git
cd netdot
./build.sh
```

`build.sh` はビルドし、ad-hoc 署名して `~/Applications/netdot.app` に入れ、起動（再起動）します。もう一度実行すれば、再ビルドして再起動します。

### メニュー

上から:

1. 現在の状態と、その状態になった時刻（`使える（21:03:15 から）`）。ログインが切れているときは、すぐ下に **ログイン画面を開く…** が出ます
2. Wi-Fi の詳細: 規格、チャネル、帯域、チャネル幅、ストリーム数と MCS、RSSI、Tx レート
3. **チャネル分布**（サブメニュー）
4. 確認先ごとの応答時間（届かなければ「失敗」）と、ログイン確認の行（`captive.apple.com`、確認したときだけ）
5. **今すぐ確認**（⌘R）、**ログイン時に起動**、**終了**（⌘Q）

### 仕組み

- Swift 1 ファイル（`main.swift`）で、依存ライブラリはありません。
- 3 秒ごとに `/sbin/ping` で 1.1.1.1 へ ICMP を 1 回送ります（タイムアウト 2 秒）。失敗したときだけ 8.8.8.8 にも送ります。応答時間は往復時間で、200 ms 以下を緑、超えると橙にします。
- 2 回続けて失敗したときだけ「使えない」（赤）にします。一瞬の取りこぼしで赤くしないためで、1 回の失敗では直前の状態を保ちます。
- ネットワーク変化時とスリープ復帰時は、すぐに再チェックします。
- ping が失敗したとき（と、使えている間も 1 分に 1 回、ネットワークが変わった直後）は、macOS 自身が使っているのと同じ Apple のログイン確認ページ（`http://captive.apple.com/hotspot-detect.html`）を `/usr/bin/curl` で取得します。Apple の「Success」ページ以外が返ってきたら、途中にログイン画面があるということなので、2 回失敗を待たずにすぐ 要ログイン（紫）にします。要ログインの間は毎回の確認でこのページを取得するので、ログインできればすぐ元に戻ります。ping は失敗でもページが開けるなら、Web は使えているので赤ではなく橙にします。
- **ログイン画面を開く…** は、この確認がリダイレクトされた先を開きます。ただし開くのは、通常の `http` / `https` の Web アドレスだけです。平文の HTTP への応答はネットワーク上の誰でも返せるので、それ以外（`file:`、`smb:`、アプリ独自のスキームなど）は無視して、確認ページそのものを開きます。同じ理由で、応答は 256 KB までしか読みません。curl は `-q` を付けて実行するので、`~/.curlrc` の設定（追加のヘッダーやプロキシ）がこのリクエストに混ざることもありません。
- 宛先は IP アドレスなので、DNS だけの障害は検出できません。
- Wi-Fi の情報は CoreWLAN の公開 API から取得します。
- 空間ストリーム数と MCS は公開 API にありません。netdot は Tx レートを 802.11n/ac/ax/be のレート表から逆引きして推定します。同じレートに複数の組み合わせが当てはまるときは、直前に確定したストリーム数とガードインターバルで絞り込みます（同じ接続のあいだ、この 2 つはほとんど変わらないため）。
- チャネル分布のスキャンはサブメニューを開いている間だけ行います（スキャン中は無線が一瞬別チャネルに移ります）。2.4 GHz の 40 MHz でセカンダリチャネルがどちら側かは推測です。
- 「ログイン時に起動」は SMAppService を使っています。

### プライバシー

netdot が送るのは次のものだけです。アナリティクス、クラッシュ送信、更新確認はありません。

| いつ | 送信先 | 送る内容 | 目的 |
|---|---|---|---|
| 3 秒ごと（1 日約 28,800 回） | `1.1.1.1`（Cloudflare） | ICMP echo を 1 回 | 使えるかの確認 |
| 上の確認に失敗したときだけ | `8.8.8.8`（Google） | ICMP echo を 1 回 | 1.1.1.1 側の障害か、自分側の障害かの切り分け |
| 1 分に 1 回（1 日約 1,440 回）。ping が失敗している間と、要ログインの間は毎回の確認でも | `captive.apple.com`（Apple） | Apple のログイン確認ページへの、ふつうの HTTP GET。識別子は含みません | 途中のログイン画面と、オフラインとの切り分け |
| チャネル分布を開いている間 | 周囲の Wi-Fi アクセスポイント（電波で。インターネットには出ない） | 通常の Wi-Fi スキャンの探索フレーム | 周囲のネットワークを見つけて描くため |

- 位置情報の権限は要求しないため、SSID や BSSID は読みません（チャートが使うのはチャネル・帯域幅・信号強度だけです）。
- データ収集やテレメトリはありません。

### 制限

- UI は日本語のみです。
- DNS だけの障害は検出できません。
- `captive.apple.com` を遮断・書き換えているネットワークでは、誤って 要ログイン と表示することがあります。
- 有線 LAN のときは Wi-Fi の詳細はなく、使えるかどうかだけを表示します。
- ストリーム数と MCS は推定値です。
- 公証（notarization）されていません。初回だけ、リリースページの手順で開いてください。

### アンインストール

1. 「ログイン時に起動」をオフにする
2. メニューから「終了」を選ぶ
3. `netdot.app` を削除する（リリース版は「アプリケーション」、`build.sh` なら `~/Applications`）

### ライセンス

MIT。[LICENSE](LICENSE) を参照してください。

---

## English

> **Note:** the app's UI is Japanese only.

A small macOS menu bar app that shows one thing: whether the internet actually works right now, as a traffic light with the connection's response time.

Wi-Fi on the Shinkansen drops every time the train enters a tunnel. The Wi-Fi icon still looks connected, so you can't tell whether you're really online, or when it came back. netdot tells you at a glance: green when you're online, orange when it's slow, red when it's really down.

<p align="center">
  <img src="assets/menubar-dark.png" alt="netdot in the menu bar: green 12ms online, orange 286ms slow, red offline" width="520">
</p>

### Red means really down

A single hiccup never turns netdot red. It turns red only when the second check in a row fails, so red means you're really offline. When the connection comes back, it turns back right away, and the first row of the menu tells you when the current state began: `使える（21:03:15 から）`, "online since 21:03:15". So you always know when it came back, or how long it has been down.

![Red means really down: a Shinkansen ride as a timeline](assets/timeline.png)

Green shows the response time when it's 200 ms or less, orange when it's over 200 ms. The red state reads `✕ オフライン`.

### Wi-Fi login expired? It tells you

The free Wi-Fi on the Shinkansen also drops your login after a while. You stay on the network, but nothing loads until you log in again, and a plain red offline would look the same as a tunnel. netdot shows this as its own state, a purple `⚠︎ 要ログイン` ("login required"), and one click on **ログイン画面を開く…** in the menu opens the login page. Once you're logged in, it goes back to green on its own.

<p align="center">
  <img src="assets/captive-dark.png" alt="netdot in the menu bar showing a purple 要ログイン, with the menu open and ログイン画面を開く… highlighted" width="520">
</p>

### Wi-Fi at a glance

Next to the status, the menu bar shows your Wi-Fi's standard, channel and number of spatial streams, for example `ax/36 2x2`: Wi-Fi 6, channel 36, 2 streams. The menu has the rest: band, channel width, signal strength and link rate. The stream count is an estimate (see How it works). On Ethernet there is no Wi-Fi detail, just whether you're online.

<p align="center">
  <img src="assets/menu-dark.png" alt="The netdot menu with the channel distribution submenu open" width="640">
</p>

### Channel distribution

Open **チャネル分布** in the menu to see how crowded your Wi-Fi is: your own network in the accent color, nearby networks as grey hills. The x axis is the channel, the y axis is signal strength in dBm. Each band's header shows how many networks are nearby and how many overlap your channel.

<p align="center">
  <img src="assets/chart-dark.png" alt="Channel chart for the 2.4, 5 and 6 GHz bands" width="380">
</p>

### Requirements

- macOS 13 Ventura or later
- Xcode Command Line Tools (`xcode-select --install`)

### Install

**Easy way (recommended):** download `netdot-<version>.zip` from the [latest release](https://github.com/ksn0ky/netdot/releases/latest), move **netdot** to Applications and open it. It isn't notarized, so macOS blocks the first launch; the release page explains how to open it.

**Build it yourself:** needs the Xcode command line tools.

```bash
git clone https://github.com/ksn0ky/netdot.git
cd netdot
./build.sh
```

`build.sh` builds the app, ad-hoc signs it, installs it to `~/Applications/netdot.app` and (re)launches it. Running it again rebuilds and restarts.

### Menu

Top to bottom:

1. The current state and when it started, e.g. `使える（21:03:15 から）`. While the login has expired, **ログイン画面を開く…** (open the login page) sits right under it
2. Wi-Fi details: standard, channel, band, channel width, streams and MCS, RSSI, Tx rate
3. **チャネル分布** (channel distribution), a submenu
4. The response time per check target (失敗 if there was no reply), plus the login check row (`captive.apple.com`) whenever it ran
5. **今すぐ確認** (check now, ⌘R), **ログイン時に起動** (launch at login), **終了** (quit, ⌘Q)

### How it works

- A single Swift file (`main.swift`), no dependencies.
- Every 3 seconds it sends one ICMP ping to 1.1.1.1 via `/sbin/ping` (2 s timeout), and to 8.8.8.8 only if that fails. The response time is the round trip: green up to 200 ms, orange above.
- It turns red only after two failures in a row, so a single dropped ping doesn't count; one miss keeps the previous state.
- It re-checks immediately on a network change and on wake.
- When ping fails (and once a minute while it works, and right after a network change), netdot fetches Apple's captive-check page, `http://captive.apple.com/hotspot-detect.html`, the same one macOS uses, with `/usr/bin/curl`. If something other than Apple's "Success" page comes back, a login page is in the way, and netdot shows 要ログイン (purple) at once, without waiting for two failures. While 要ログイン is shown it fetches the page on every check, so it goes back as soon as you've logged in. If ping fails but the page loads, the web works, so it shows orange instead of red.
- **ログイン画面を開く…** opens the address that check was redirected to, but only if it is an ordinary `http`/`https` web address. The answer to a plain HTTP request can come from anyone on the network, so anything else (`file:`, `smb:`, app-specific schemes and so on) is ignored and the check page itself is opened instead. For the same reason netdot reads at most 256 KB of the answer, and runs curl with `-q` so that nothing in your `~/.curlrc` (extra headers, a proxy) is added to the request.
- Targets are IP addresses, so DNS-only outages aren't detected.
- Wi-Fi info comes from the public CoreWLAN API.
- Spatial streams and MCS aren't exposed by public API. netdot estimates them by reverse-looking-up the Tx rate in the 802.11n/ac/ax/be rate tables. When one rate fits several combinations, it uses the stream count and guard interval it last pinned down, since those rarely change during a connection.
- The channel chart scans only while its submenu is open (a scan briefly takes the radio off-channel). Which side the secondary channel of a 2.4 GHz 40 MHz network sits on is a guess.
- The **ログイン時に起動** item uses SMAppService.

### Privacy

This is everything netdot sends. No analytics, no crash reporting, no update checks:

| When | Where to | What is sent | Why |
|---|---|---|---|
| Every 3 s (about 28,800 times a day) | `1.1.1.1` (Cloudflare) | One ICMP echo | Checking that you're online |
| Only when that check fails | `8.8.8.8` (Google) | One ICMP echo | Telling a 1.1.1.1 outage from yours |
| Once a minute (about 1,440 times a day), plus every check while ping fails or 要ログイン is shown | `captive.apple.com` (Apple) | A plain HTTP GET of Apple's captive-check page, with no identifiers | Telling a login page in the way from being offline |
| While the channel chart is open | Nearby Wi-Fi access points, over the air (not the internet) | The probe frames of an ordinary Wi-Fi scan | Finding nearby networks to draw |

- It doesn't request Location permission, so it never reads SSIDs or BSSIDs (the chart uses only channel, width and signal strength).
- No data collection, no telemetry.

### Caveats

- DNS-only outages aren't detected.
- A network that filters or rewrites `captive.apple.com` may show 要ログイン by mistake.
- On Ethernet there is no Wi-Fi detail, only whether you're online.
- Streams and MCS are estimates.
- Not notarized: the first launch needs the steps on the release page.

### Uninstall

1. Turn off **ログイン時に起動**
2. Choose **終了** from the menu
3. Delete `netdot.app` (from Applications for the release, or `~/Applications` if you used `build.sh`)

### License

MIT. See [LICENSE](LICENSE).

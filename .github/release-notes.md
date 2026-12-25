メニューバーに「今インターネットが本当に使えるか」を信号機の色で出す macOS アプリです。ターミナルやビルドは不要で、ダウンロードしてすぐ使えます。

## 使えるパソコン

- macOS 13 Ventura 以降の Mac（Intel / Apple シリコンどちらでも）
- 画面の表示は日本語のみです

## インストールのしかた

1. このページの一番下にある **Assets** の **netdot-〈バージョン〉.zip** をクリックしてダウンロードします。
2. 「ダウンロード」フォルダにできた **netdot**（アプリ）を、Finder の **アプリケーション** フォルダへドラッグします。zip のままなら、先にダブルクリックして開いてください。
3. アプリケーション フォルダの **netdot** をダブルクリックします。

### 初回だけ「開けません」と出たとき

netdot は Apple の公証を受けていないため、最初の 1 回だけ macOS に止められます。次の手順で開けます。

**macOS 15 Sequoia 以降**

1. 出てきた画面で **完了** を押します（「ゴミ箱に入れる」は押さないでください）。
2. **システム設定** →  **プライバシーとセキュリティ** を開きます。
3. 下のほうにある「"netdot" は Mac を保護するためにブロックされました」の横の **このまま開く** を押します。
4. パスワード（または Touch ID）で確認し、もう一度出る画面で **このまま開く** を押します。

**macOS 13 Ventura / 14 Sonoma**

1. Finder で **netdot** を **control キーを押しながらクリック**（または右クリック）し、**開く** を選びます。
2. 出てきた画面で **開く** を押します。

2 回目からは、普通にダブルクリックで開けます。

## 使いかた

起動すると、画面右上のメニューバーに丸い印と応答時間（例: `12ms`）が出ます。

- 🟢 **緑**: 使える
- 🟠 **橙**: 遅い、または一部につながらない
- 🔴 **赤**: 本当に切れている
- 🟣 **紫（要ログイン）**: ホテルや駅の Wi-Fi でログインが必要。メニューの **ログイン画面を開く…** から開けます

印をクリックするとメニューが開き、Wi-Fi の詳細やチャネルの混み具合が見られます。Mac を起動したときに自動で立ち上げたいときは、メニューの **ログイン時に起動** をオンにしてください。

## やめるとき

1. メニューの **ログイン時に起動** をオフにします。
2. メニューの **終了** を選びます。
3. アプリケーション フォルダの **netdot** をゴミ箱に入れます。

---

**English:** A macOS menu bar app (macOS 13+, Intel and Apple silicon) that shows whether the internet actually works right now. The UI is Japanese only. Download the zip from **Assets**, move **netdot** to Applications and open it. It is not notarized: on macOS 15+, click **Done**, then **System Settings → Privacy & Security → Open Anyway**; on macOS 13–14, control-click the app and choose **Open**.

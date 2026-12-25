// netdot: メニューバーに「今インターネットが実際に使えるか」を出すだけのアプリ。
// Checks reachability by pinging external IPs.
import AppKit
import Network
import CoreWLAN
import ServiceManagement

// ICMP ping only (84 bytes per round trip). Targets are IPs, so DNS failures aren't detected.
let targets = ["1.1.1.1", "8.8.8.8"]

/// Sends one ping and returns the RTT in ms (nil on failure)
func ping(_ host: String) -> Double? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/sbin/ping")
    p.arguments = ["-c", "1", "-n", "-q", "-t", "2", host]
    let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
    do { try p.run() } catch { return nil }
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { return nil }
    let s = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    // "round-trip min/avg/max/stddev = 12.3/12.3/12.3/0.000 ms"
    guard let r = s.range(of: "= ") else { return nil }
    return Double(s[r.upperBound...].split(separator: "/").first ?? "")
}

// The check macOS itself uses for captive portals: plain HTTP, so a login page can intercept it
let probeURL = URL(string: "http://captive.apple.com/hotspot-detect.html")!
// Apple's page is under 100 bytes. Whatever answers with far more isn't Apple, and isn't worth holding in memory.
let probeMaxBytes = 256 * 1024

enum Web { case success(Double) /* ms */, portal(URL?) /* login page to open, if the redirect names a web page */ }

/// The login page an intercepted probe was redirected to, if it is safe to open in the browser.
/// The string comes from whoever answered a plain-HTTP request, so it is untrusted: only an http(s) address
/// with a host and without user@ passes. Handed to NSWorkspace, anything else (file:, smb:, tel:, app-specific
/// schemes…) would launch apps, mount shares or change settings instead of showing a web page.
func loginURL(_ s: String) -> URL? {
    guard let c = URLComponents(string: s.trimmingCharacters(in: .whitespacesAndNewlines)),
          let scheme = c.scheme?.lowercased(), scheme == "http" || scheme == "https",
          let host = c.host, !host.isEmpty, c.user == nil, c.password == nil else { return nil }
    return c.url
}

/// Fetches the probe page with curl (redirects are not followed). nil = unreachable (timeout, DNS, connect).
/// Not URLSession: ATS blocks plain HTTP, and we want to see the portal's redirect itself.
func probeWeb() -> Web? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
    // -q (must come first): ignore ~/.curlrc, which could add headers, a proxy or -L to what should be one plain GET.
    // --proto =http: speak nothing but HTTP, whatever the answer says.
    p.arguments = ["-q", "-s", "-m", "3", "--proto", "=http", "-o", "-",
                   "-w", "\n%{http_code} %{time_total} %{redirect_url}", probeURL.absoluteString]
    let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
    do { try p.run() } catch { return nil }
    // Read to EOF before waiting: a portal page can fill the pipe buffer and deadlock curl.
    // But stop at probeMaxBytes: the sender is untrusted and could stream megabytes into memory on every check.
    var data = Data()
    while data.count <= probeMaxBytes, let chunk = try? out.fileHandleForReading.read(upToCount: 65536), !chunk.isEmpty {
        data.append(chunk)
    }
    if data.count > probeMaxBytes {
        p.terminate(); p.waitUntilExit()
        return .portal(nil)   // something answered, and it isn't Apple's page
    }
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { return nil }
    // "<body>\n200 0.123456 <redirect url>": split at the last newline byte
    guard let nl = data.lastIndex(of: 0x0A) else { return nil }
    let body = String(decoding: data[..<nl], as: UTF8.self)
    let f = String(decoding: data[data.index(after: nl)...], as: UTF8.self)
        .split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false)
    guard f.count == 3, let sec = Double(f[1]) else { return nil }
    if f[0] == "200" && body.contains("Success") { return .success(sec * 1000) }
    return .portal(loginURL(String(f[2])))
}

// The Tx rate is our own: every Apple Silicon Mac is 2x2, Intel Macs are at most 3x3
#if arch(arm64)
let maxNSS = 2
#else
let maxNSS = 3
#endif

/// Every (streams, per-stream MCS, symbol time µs) whose 802.11 n/ac/ax/be rate matches the Tx rate (Mbps).
/// phy = CWPHYMode.rawValue (4 n, 5 ac, 6 ax, 7 be), width in MHz. Pure: no AppKit/CoreWLAN types.
func candidates(rate: Double, phy: Int, width: Int) -> [(n: Int, m: Int, t: Double)] {
    guard (4...7).contains(phy), rate > 0 else { return [] }
    // MCS 0-13 → (bits per subcarrier, coding rate)
    let mcsTab: [(b: Double, r: Double)] = [(1, 0.5), (2, 0.5), (2, 0.75), (4, 0.5), (4, 0.75), (6, 2.0 / 3), (6, 0.75),
        (6, 5.0 / 6), (8, 0.75), (8, 5.0 / 6), (10, 0.75), (10, 5.0 / 6), (12, 0.75), (12, 5.0 / 6)]
    // Data subcarriers per width (MHz)
    let nsd: [Int: Double]
    switch phy {
    case 4: nsd = [20: 52, 40: 108]
    case 5: nsd = [20: 52, 40: 108, 80: 234, 160: 468]
    case 6: nsd = [20: 234, 40: 468, 80: 980, 160: 1960]
    default: nsd = [20: 234, 40: 468, 80: 980, 160: 1960, 320: 3920]
    }
    let maxMcs = [4: 7, 5: 9, 6: 11, 7: 13][phy] ?? 0
    // Symbol time in µs: n/ac 4.0 (LGI) / 3.6 (SGI); ax/be 12.8 + GI (0.8 / 1.6 / 3.2)
    let tsym: [Double] = phy <= 5 ? [4.0, 3.6] : [13.6, 14.4, 16.0]
    // The operating width first, then narrower ones (a frame can go out at a narrower bandwidth)
    for w in nsd.keys.sorted(by: >) where w <= width {
        var c: [(n: Int, m: Int, t: Double)] = []
        for n in 1...maxNSS {
            for m in 0...maxMcs {
                // VHT combinations the standard forbids (NSS <= 4, and only NSS <= maxNSS is searched)
                if phy == 5 && ((w == 20 && m == 9 && n != 3) || (w == 80 && m == 6 && n == 3) || (w == 160 && m == 9 && n == 3)) { continue }
                let bits = (nsd[w] ?? 0) * mcsTab[m].b * mcsTab[m].r * Double(n)
                for t in tsym {
                    // Reported rate is floor() or round() of the exact one: accept (exact - 1, exact + 0.5]
                    let e = bits / t
                    if rate > e - 1 && rate <= e + 0.5 { c.append((n, m, t)) }
                }
            }
        }
        if !c.isEmpty { return c }
    }
    return []
}

/// Streams and MCS from the Tx rate (CoreWLAN has no public API for them). One rate can match several
/// combinations (2SS 16-QAM 3/4 = 1SS 256-QAM 3/4, and the guard intervals overlap too), but on one link the
/// stream count and guard interval rarely change while the MCS follows the signal. So whatever a rate pins
/// down is remembered and breaks later ties; with both fixed, the MCS is always unique.
struct StreamGuess {
    var link = [Int](), nss: Int?, tsym: Double?, mcs: Int?

    /// band = CWChannelBand.rawValue; returns (streams, MCS as usually shown: 0-31 for 11n)
    mutating func update(rate: Double, phy: Int, band: Int, width: Int) -> (nss: Int, mcs: Int)? {
        if link != [phy, band, width] { self = StreamGuess(); link = [phy, band, width] }
        let c = candidates(rate: rate, phy: phy, width: width)
        guard let f = c.first else { return nil }
        // A field every match agrees on is a fact
        if c.allSatisfy({ $0.n == f.n }) { nss = f.n }
        if c.allSatisfy({ $0.t == f.t }) { tsym = f.t }
        // Prefer the remembered guard interval, then stream count (until known: short GI, all antennas),
        // then the MCS nearest the last one
        let t0 = tsym ?? (phy <= 5 ? 3.6 : 13.6), n0 = nss ?? maxNSS, m0 = mcs
        let rank = { (x: (n: Int, m: Int, t: Double)) in (x.t == t0 ? 0 : 1, x.n == n0 ? 0 : 1, abs(x.m - (m0 ?? x.m))) }
        guard let b = c.min(by: { rank($0) < rank($1) }) else { return nil }
        mcs = b.m
        return (b.n, phy == 4 ? 8 * (b.n - 1) + b.m : b.m)
    }
}

/// Wi-Fi standard and channel. Short form for the title ("ac/48"), long form for the menu
func wifiInfo(_ g: inout StreamGuess) -> (short: String, long: String)? {
    guard let i = CWWiFiClient.shared().interface(), i.powerOn(), let ch = i.wlanChannel() else { return nil }
    let phy = [1: "a", 2: "b", 3: "g", 4: "n", 5: "ac", 6: "ax", 7: "be"][i.activePHYMode().rawValue] ?? "?"
    let band = [1: "2.4GHz", 2: "5GHz", 3: "6GHz"][ch.channelBand.rawValue] ?? "?"
    let mhz = [1: 20, 2: 40, 3: 80, 4: 160, 5: 320][ch.channelWidth.rawValue]
    let width = mhz.map { "\($0)MHz" } ?? "?"
    // Streams/MCS: estimated from the Tx rate (see StreamGuess). Omitted when no table entry matches.
    var mimo = "", nssShort = ""
    if let e = g.update(rate: i.transmitRate(), phy: i.activePHYMode().rawValue,
                        band: ch.channelBand.rawValue, width: mhz ?? 0) {
        mimo = "  \(e.nss)x\(e.nss) MCS\(e.mcs)"; nssShort = " \(e.nss)x\(e.nss)"
    }
    return ("\(phy)/\(ch.channelNumber)\(nssShort)",
            "802.11\(phy)  ch\(ch.channelNumber)  \(band) \(width)\(mimo)  \(i.rssiValue())dBm  \(Int(i.transmitRate()))Mbps")
}

// MARK: - Channel distribution

/// One network as a span on the channel axis (1 unit = 5 MHz, so a 20 MHz channel is ±2)
struct Net { let band: Int; let ch: Int; let lo: Double; let hi: Double; let rssi: Int }

func net(_ c: CWChannel, _ rssi: Int) -> Net {
    let p = c.channelNumber
    let w = [2: 40, 3: 80, 4: 160, 5: 320][c.channelWidth.rawValue] ?? 20
    var center = Double(p)
    if c.channelBand == .band2GHz {
        // Which side the 40 MHz secondary channel is on isn't exposed; guess the usual side
        if w > 20 { center += p <= 7 ? 2 : -2 }
    } else if w > 20 {
        // 5/6 GHz bond fixed blocks of 20 MHz channels (e.g. 80 MHz = 36-48, 52-64, …)
        let base = c.channelBand == .band6GHz ? 1 : (p >= 149 ? 149 : 36)
        let n = w / 20
        let first = base + max(0, p - base) / 4 / n * n * 4
        center = Double(first + (n - 1) * 2)
    }
    let half = Double(w) / 10
    return Net(band: c.channelBand.rawValue, ch: p, lo: center - half, hi: center + half, rssi: rssi)
}

/// Spectrum view of nearby networks per band, with our own network highlighted.
/// Without Location permission scans hide SSIDs, but channel and RSSI are still there.
final class ChannelChart: NSView {
    static let width: CGFloat = 380, bandH: CGFloat = 122
    // Per band: visible channel ranges (5 GHz skips the unused 68–96) and labeled channels
    static let axes: [Int: (name: String, segs: [(Double, Double)], labels: [Int])] = [
        1: ("2.4GHz", [(-1, 15)], Array(1...13)),
        2: ("5GHz", [(32, 66), (98, 179)], [36, 52, 64, 100, 116, 132, 149, 165]),
        3: ("6GHz", [(-1, 235)], [1, 33, 65, 97, 129, 161, 193, 225]),
    ]
    var others: [Net] = []
    var mine: Net?
    var note: String? = "スキャン中…"

    override var isFlipped: Bool { true }

    var bands: [Int] { (others + [mine].compactMap { $0 }).contains { $0.band == 3 } ? [1, 2, 3] : [1, 2] }

    func show(_ scan: Set<CWNetwork>, _ i: CWInterface) {
        var all = scan.compactMap { n in n.wlanChannel.map { net($0, n.rssiValue) } }
        mine = i.wlanChannel().map { net($0, i.rssiValue()) }
        // Our own AP is in the scan too: drop the entry on our primary channel whose RSSI is closest to ours.
        // Not matched by span: the interface's width can differ from the one advertised in the scan.
        if let m = mine, let k = all.indices
            .filter({ all[$0].band == m.band && all[$0].ch == m.ch })
            .min(by: { abs(all[$0].rssi - m.rssi) < abs(all[$1].rssi - m.rssi) }) {
            all.remove(at: k)
        }
        others = all
        note = nil
        setFrameSize(NSSize(width: Self.width, height: 6 + CGFloat(bands.count) * Self.bandH))
        needsDisplay = true
    }

    func show(note s: String) {
        note = s
        setFrameSize(NSSize(width: Self.width, height: 26))
        needsDisplay = true
    }

    override func draw(_ dirty: NSRect) {
        if let note { text(note, 14, 5, 12, .secondaryLabelColor); return }
        for (k, b) in bands.enumerated() { drawBand(b, top: 4 + CGFloat(k) * Self.bandH) }
    }

    func drawBand(_ b: Int, top: CGFloat) {
        guard let ax = Self.axes[b] else { return }
        let nets = others.filter { $0.band == b }
        let own = mine?.band == b ? mine : nil
        text("\(ax.name)  周囲 \(nets.count) 件", 14, top, 11, .labelColor, bold: true)
        if let m = own {
            let n = nets.filter { $0.lo < m.hi && $0.hi > m.lo }.count
            // Text in the label color: the menu is translucent, so accent-colored text gets lost on some wallpapers.
            // A swatch in the accent color ties it to the highlighted hump instead.
            let w = text("自分のチャネルと重なる: \(n) 件", bounds.width - 12, top, 11, .labelColor, align: 1, bold: true)
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: NSRect(x: bounds.width - 12 - w - 14, y: top + 3, width: 9, height: 9),
                         xRadius: 2, yRadius: 2).fill()
        }
        let r = NSRect(x: 40, y: top + 22, width: bounds.width - 52, height: 76)
        let x = xmap(ax.segs, r)
        let y = { (dbm: Int) in r.maxY - CGFloat(min(max(Double(dbm + 95) / 70, 0.03), 1)) * r.height }

        for db in [-40, -60, -80] {
            let p = NSBezierPath()
            p.move(to: NSPoint(x: r.minX, y: y(db))); p.line(to: NSPoint(x: r.maxX, y: y(db)))
            p.setLineDash([2, 3], count: 2, phase: 0); p.lineWidth = 0.5
            NSColor.tertiaryLabelColor.setStroke(); p.stroke()
            text("\(db)", r.minX - 4, y(db) - 6, 9, .tertiaryLabelColor, align: 1)
        }
        func hump(_ n: Net, _ color: NSColor, fill: CGFloat, line: CGFloat) {
            let x0 = x(n.lo), x1 = x(n.hi), w = x1 - x0, top = y(n.rssi)
            let p = NSBezierPath()
            p.move(to: NSPoint(x: x0, y: r.maxY))
            p.curve(to: NSPoint(x: x0 + w / 2, y: top), controlPoint1: NSPoint(x: x0 + w * 0.12, y: top),
                    controlPoint2: NSPoint(x: x0 + w * 0.2, y: top))
            p.curve(to: NSPoint(x: x1, y: r.maxY), controlPoint1: NSPoint(x: x1 - w * 0.2, y: top),
                    controlPoint2: NSPoint(x: x1 - w * 0.12, y: top))
            color.withAlphaComponent(fill).setFill(); p.fill()
            color.withAlphaComponent(min(1, fill * 5)).setStroke(); p.lineWidth = line; p.stroke()
        }
        for n in nets.sorted(by: { $0.rssi < $1.rssi }) { hump(n, .labelColor, fill: 0.09, line: 1) }
        if let m = own { hump(m, .controlAccentColor, fill: 0.3, line: 1.5) }

        for (lo, hi) in ax.segs {
            let p = NSBezierPath()
            p.move(to: NSPoint(x: x(lo), y: r.maxY)); p.line(to: NSPoint(x: x(hi), y: r.maxY))
            NSColor.secondaryLabelColor.setStroke(); p.lineWidth = 1; p.stroke()
        }
        for c in ax.labels { text("\(c)", x(Double(c)), r.maxY + 2, 9, .secondaryLabelColor, align: 0.5) }
    }

    /// Channel number → x, laying the visible segments side by side with a small gap
    func xmap(_ segs: [(Double, Double)], _ r: NSRect, gap: CGFloat = 8) -> (Double) -> CGFloat {
        let units = segs.reduce(0) { $0 + $1.1 - $1.0 }
        let scale = (r.width - gap * CGFloat(segs.count - 1)) / CGFloat(units)
        return { ch in
            var x = r.minX
            for (lo, hi) in segs {
                if ch <= hi { return x + CGFloat(max(ch, lo) - lo) * scale }
                x += CGFloat(hi - lo) * scale + gap
            }
            return r.maxX
        }
    }

    @discardableResult
    func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: NSColor,
              align: CGFloat = 0, bold: Bool = false) -> CGFloat {
        let a = NSAttributedString(string: s, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: bold ? .semibold : .regular),
            .foregroundColor: color,
        ])
        a.draw(at: NSPoint(x: x - a.size().width * align, y: y))
        return a.size().width
    }
}

let interval: TimeInterval = 3
let slowMs = 200.0

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    let monitor = NWPathMonitor()
    var timer: Timer?
    var running = false
    var lastResults: [(String, Double?)] = []
    var lastChange = Date()
    var lastState = ""
    var failStreak = 0
    var nextProbe = Date.distantPast   // when the web probe is next due (distantPast = on the next check)
    var portalURL: URL?
    var lastProbe: String?
    var wifi: (short: String, long: String)?
    var guess = StreamGuess()
    let chart = ChannelChart(frame: NSRect(x: 0, y: 0, width: ChannelChart.width, height: 26))
    let chartItem = NSMenuItem(title: "チャネル分布", action: nil, keyEquivalent: "")
    var scanning = false
    var menuOpen = false, dirty = false

    func applicationDidFinishLaunching(_ n: Notification) {
        setTitle("○", .secondaryLabelColor)
        item.menu = menu
        menu.delegate = self
        let chartMenu = NSMenu()
        let v = NSMenuItem(); v.view = chart
        chartMenu.addItem(v)
        chartMenu.delegate = self
        chartItem.submenu = chartMenu
        rebuildMenu()
        // 回線の切り替え（Wi-Fi 変更・スリープ復帰など）で即再チェック
        monitor.pathUpdateHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.checkNow() }
        }
        monitor.start(queue: .global())
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(checkNow), name: NSWorkspace.didWakeNotification, object: nil)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in self?.check() }
        check()
    }

    func setTitle(_ s: String, _ color: NSColor) {
        item.button?.attributedTitle = NSAttributedString(string: s, attributes: [
            .foregroundColor: color,
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
        ])
    }

    /// Check now and force a web probe (if a check is already running, the next one probes)
    @objc func checkNow() {
        nextProbe = .distantPast
        check()
    }

    @objc func check() {
        if running { return }
        running = true
        // Probe when due, and while captive (so recovery after login shows within one check). Also whenever all pings fail.
        let due = Date() >= nextProbe || lastState == "captive"
        DispatchQueue.global().async {
            // Only ping the next target when the previous one fails (normally one ping per check)
            var results: [(String, Double?)] = []
            for t in targets {
                let r = ping(t)
                results.append((t, r))
                if r != nil { break }
            }
            let probed = due || results.allSatisfy { $0.1 == nil }
            let web = probed ? probeWeb() : nil
            DispatchQueue.main.async { [weak self] in
                self?.running = false
                if probed { self?.nextProbe = Date().addingTimeInterval(60) }
                self?.update(results, web, probed: probed)
            }
        }
    }

    func update(_ results: [(String, Double?)], _ web: Web?, probed: Bool) {
        lastResults = results
        wifi = wifiInfo(&guess)
        let w = wifi.map { " \($0.short)" } ?? ""
        let oks = results.compactMap { $0.1 }
        var portal = false, webMs: Int?
        lastProbe = nil
        if probed {
            switch web {
            case .portal(let u)?: portal = true; portalURL = u; lastProbe = "ログイン画面"
            case .success(let ms)?: let r = Int(ms.rounded()); webMs = r; lastProbe = "\(r) ms"
            case nil: lastProbe = "失敗"
            }
        }
        let state: String
        if portal {
            // A login page is in the way: show it at once, no 2-failure rule
            failStreak = 0
            state = "captive"; setTitle("⚠︎ 要ログイン\(w)", .systemPurple)
        } else if let best = oks.min() {
            failStreak = 0
            let ms = Int(best.rounded())
            if best > slowMs {
                state = "slow"; setTitle("● \(ms)ms\(w)", .systemOrange)
            } else {
                state = "ok"; setTitle("● \(ms)ms\(w)", .systemGreen)
            }
        } else if let ms = webMs {
            // The web works but ping doesn't
            failStreak = 0
            state = "slow"; setTitle("● \(ms)ms\(w)", .systemOrange)
        } else {
            failStreak += 1
            // 一瞬の取りこぼしで赤くしないよう、2 回連続失敗で「不通」
            if failStreak >= 2 { state = "down"; setTitle("✕ オフライン\(w)", .systemRed) }
            else { state = lastState; }
        }
        if state != lastState { lastState = state; lastChange = Date() }
        refresh()
    }

    /// Rebuilding removes all items, which would close or flicker the open menu and its submenu: defer until it closes
    func refresh() {
        if menuOpen { dirty = true } else { rebuildMenu() }
    }

    func rebuildMenu() {
        menu.removeAllItems()
        let fmt = DateFormatter(); fmt.dateFormat = "HH:mm:ss"
        let label: String = ["ok": "使える", "slow": "遅い / 一部不通", "down": "使えない",
                                  "captive": "要ログイン（Wi-Fi のログインが切れています）"][lastState] ?? "確認中…"
        menu.addItem(withTitle: "\(label)（\(fmt.string(from: lastChange)) から）", action: nil, keyEquivalent: "")
        if lastState == "captive" {
            let go = NSMenuItem(title: "ログイン画面を開く…", action: #selector(openLogin), keyEquivalent: "")
            go.target = self; menu.addItem(go)
        }
        menu.addItem(withTitle: wifi?.long ?? "Wi-Fi 未接続", action: nil, keyEquivalent: "")
        menu.addItem(chartItem)
        menu.addItem(.separator())
        for (name, ms) in lastResults {
            let s = ms.map { "\(Int($0.rounded())) ms" } ?? "失敗"
            menu.addItem(withTitle: "\(name): \(s)", action: nil, keyEquivalent: "")
        }
        if let p = lastProbe { menu.addItem(withTitle: "\(probeURL.host ?? "web"): \(p)", action: nil, keyEquivalent: "") }
        menu.addItem(.separator())
        let now = NSMenuItem(title: "今すぐ確認", action: #selector(checkNow), keyEquivalent: "r")
        now.target = self; menu.addItem(now)
        let login = NSMenuItem(title: "ログイン時に起動", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(withTitle: "終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    /// Scan only while the channel submenu is open (a scan briefly takes the radio off-channel).
    /// Shows the cached results right away, then the fresh scan when it finishes.
    func menuWillOpen(_ m: NSMenu) {
        if m === menu { menuOpen = true; return }
        guard let i = CWWiFiClient.shared().interface(), i.powerOn() else { chart.show(note: "Wi-Fi がオフ"); return }
        if let c = i.cachedScanResults(), !c.isEmpty { chart.show(c, i) }
        if scanning { return }
        scanning = true
        DispatchQueue.global().async {
            let r = try? i.scanForNetworks(withName: nil, includeHidden: true)
            DispatchQueue.main.async { [weak self] in
                self?.scanning = false
                if let r { self?.chart.show(r, i) }
                else if self?.chart.note != nil { self?.chart.show(note: "スキャンできませんでした") }
            }
        }
    }

    func menuDidClose(_ m: NSMenu) {
        guard m === menu else { return }
        menuOpen = false
        if dirty { dirty = false; rebuildMenu() }
    }

    /// Opening the probe URL makes the portal redirect to its login page
    @objc func openLogin() {
        NSWorkspace.shared.open(portalURL ?? probeURL)
    }

    @objc func toggleLogin() {
        let s = SMAppService.mainApp
        do { if s.status == .enabled { try s.unregister() } else { try s.register() } }
        catch { NSSound.beep() }
        refresh()
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

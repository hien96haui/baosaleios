import Foundation
import CoreFoundation
import WebKit
import UIKit
import SwiftUI

@MainActor
final class MonitorModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    static let ordersURL = URL(string: "https://dashboard.mayzing.com/dashboard/orders")!
    static let intervals = [30,60,120,180,300]
    let webView: WKWebView
    private let defaults = UserDefaults.standard
    private var loop: Task<Void,Never>?
    private var action: Task<Void,Never>?
    private var generation = 0
    private var foreground = true
    private var confirmedCount: Int?
    private var failures = 0
    private var needsReload=false

    @Published var interval = 30 { didSet { defaults.set(interval, forKey:"interval") } }
    @Published var alertMode = AlertMode.system { didSet { defaults.set(alertMode.rawValue, forKey:"alertMode") } }
    @Published var keepAwake = true { didSet {
        defaults.set(keepAwake, forKey:"keepAwake"); updateIdleTimer()
    } }
    @Published private(set) var running = false
    @Published private(set) var busy = false
    @Published private(set) var status = "Đăng nhập Mayzing để bắt đầu"
    @Published private(set) var count: Int?
    @Published private(set) var baseline: Int?
    @Published private(set) var lastChecked: Date?
    @Published var showConfirmation = false
    @Published var pendingCount: Int?
    @Published var showReset = false
    @Published private(set) var diagnostic = "Chưa ghi nhận lỗi."

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.defaultWebpagePreferences.preferredContentMode = .desktop
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        let saved = defaults.integer(forKey:"interval")
        interval = Self.intervals.contains(saved) ? saved : 30
        alertMode = AlertMode(rawValue: defaults.string(forKey:"alertMode") ?? "") ?? .system
        keepAwake = defaults.object(forKey:"keepAwake") as? Bool ?? true
        baseline = defaults.object(forKey:"baseline") as? Int
        count = defaults.object(forKey:"lastCount") as? Int
        lastChecked = defaults.object(forKey:"lastChecked") as? Date
        diagnostic = defaults.string(forKey:"diagnostic") ?? "Chưa ghi nhận lỗi."
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.load(URLRequest(url: Self.ordersURL))
    }

    func intervalLabel(_ seconds: Int) -> String { seconds == 30 ? "30 giây" : "\(seconds/60) phút" }
    private var isOrders: Bool {
        guard let url=webView.url else { return false }
        return url.scheme == "https" && url.host == "dashboard.mayzing.com" &&
            url.path.trimmingCharacters(in: CharacterSet(charactersIn:"/")) == "dashboard/orders"
    }
    private func script(_ file: String) throws -> String {
        guard let url=Bundle.main.url(forResource:file,withExtension:"js") else {
            throw MonitorError.problem("Thiếu tài nguyên "+file)
        }
        return try String(contentsOf:url,encoding:.utf8)
    }
    private func js(_ source: String) async throws -> Any? {
        try await webView.evaluateJavaScript(source)
    }
    private func readOrders() async throws -> Int? {
        guard isOrders else { throw MonitorError.problem("Mở đúng Orders hoặc đăng nhập lại") }
        let selector = defaults.string(forKey:"selector") ?? ""
        let encoded = try JSONEncoder().encode(selector)
        let literal = String(data: encoded, encoding:.utf8) ?? "\"\""
        let parser = try script("read_count")
        let result = try await js("window.__mayzingSelector="+literal+";\n"+parser)
        if let n=result as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue >= 0,
           n.doubleValue <= 1_000_000_000, n.doubleValue.rounded() == n.doubleValue { return n.intValue }
        return nil
    }
    func openOrders() {
        guard !running && !busy else { status="Bấm Stop trước khi chỉnh trang Orders";return }
        confirmedCount=nil
        if isOrders && !needsReload {
            runAction { model in
                let result=try await model.js(model.script("refresh_orders")) as? String
                model.status=result == "CLICKED" ? "Đã bấm Refresh; đợi dữ liệu cập nhật" : "Không tìm thấy Refresh; không tải lại trang"
            }
        } else { needsReload=false;webView.load(URLRequest(url:Self.ordersURL)) }
    }
    private func runAction(_ work: @escaping @MainActor (MonitorModel) async throws -> Void) {
        guard !busy && !running else { return }
        busy=true
        action=Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.busy=false; self.action=nil }
            do { try await work(self) }
            catch is CancellationError {}
            catch { self.record(error, context:"Thao tác") }
        }
    }
    func verify() {
        runAction { model in
            guard let n=try await model.readOrders() else {
                model.status="Không tìm thấy ORDERS. Bấm Chọn ô số.";return
            }
            model.pendingCount=n; model.showConfirmation=true
        }
    }
    func pick() {
        runAction { model in
            guard model.isOrders else { throw MonitorError.problem("Mở đúng trang Orders trước") }
            let ok=try await model.js(model.script("pick_count")) as? Bool
            guard ok == true else { throw MonitorError.problem("Không thể chọn ô số") }
            model.status="Chạm vào con số bên dưới ORDERS"
            defer { Task { @MainActor in
                _ = try? await model.js("if(window.__mayzingPicker){document.removeEventListener('click',window.__mayzingPicker,true);window.__mayzingPicker=null;}window.__mayzingPicked=null;")
            } }
            for _ in 0..<60 {
                try await Task.sleep(nanoseconds:500_000_000)
                guard model.foreground && model.isOrders else { throw CancellationError() }
                if let s=try await model.js("window.__mayzingPicked || null") as? String, !s.isEmpty {
                    model.defaults.set(s,forKey:"selector")
                    guard let n=try await model.readOrders() else { throw MonitorError.problem("Ô đã chọn không phải số ORDERS") }
                    model.pendingCount=n;model.showConfirmation=true;return
                }
            }
            model.status="Hết thời gian chọn ô số"
        }
    }
    func confirm() {
        guard let n=pendingCount else { return }
        confirmedCount=n;count=n;defaults.set(n,forKey:"lastCount")
        status="Đã xác nhận ORDERS: \(n)"
        pendingCount=nil
    }
    func reject() { pendingCount=nil;confirmedCount=nil }
    func reset() {
        guard !running && !busy else { return }
        baseline=nil;count=nil;confirmedCount=nil;lastChecked=nil
        for key in ["baseline","lastCount","lastChecked","selector"] { defaults.removeObject(forKey:key) }
        status="Đã đặt lại mốc. Đọc ORDERS trước khi Start."
    }
    func start() {
        guard foreground,!running,!busy,isOrders,let n=confirmedCount else {
            status="Đọc ORDERS và xác nhận số trước khi Start.";return
        }
        busy=true
        action=Task { @MainActor [weak self] in
            guard let self else {return}
            defer { self.busy=false;self.action=nil }
            guard await SaleAlerts.authorize(), !Task.isCancelled else {
                self.status="Cần cấp quyền thông báo";return
            }
            if self.baseline==nil { self.baseline=n;self.defaults.set(n,forKey:"baseline") }
            self.running=true;self.failures=0
            self.updateIdleTimer()
            if self.foreground { self.startLoop() }
            else { self.status="Tạm dừng do app không ở tiền cảnh" }
        }
    }
    func stop() {
        generation += 1
        loop?.cancel();loop=nil
        action?.cancel();action=nil;busy=false
        running=false;status="Đã dừng"
        updateIdleTimer()
    }
    func setForeground(_ active: Bool) {
        guard foreground != active else { return }
        foreground=active
        if !active {
            generation += 1
            loop?.cancel();loop=nil
            action?.cancel()
            if running { status="Tạm dừng — iOS không cho quét liên tục khi khóa máy." }
        } else if running {
            startLoop()
        }
        updateIdleTimer()
    }
    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = keepAwake && running && foreground
    }
    private func startLoop() {
        generation += 1
        let token=generation
        loop?.cancel()
        loop=Task { @MainActor [weak self] in
            guard let self else { return }
            while !Task.isCancelled && self.running && self.foreground && token==self.generation {
                let began=Date()
                do {
                    try await self.scan(token)
                    self.failures=0
                } catch is CancellationError { return }
                catch {
                    guard token==self.generation else {return}
                    self.failures+=1
                    self.record(error,context:"Kiểm tra ORDERS")
                    if self.failures>=3 || !self.isOrders {
                        self.running=false;self.status += " – đã dừng";self.updateIdleTimer();return
                    }
                }
                let delay=max(1,Double(self.interval)-Date().timeIntervalSince(began))
                do { try await Task.sleep(nanoseconds:UInt64(delay*1_000_000_000)) }
                catch { return }
            }
        }
    }
    private func scan(_ token: Int) async throws {
        guard isOrders else { throw MonitorError.problem("Phiên Mayzing đã hết hoặc không ở trang Orders") }
        status="Đang cập nhật ORDERS…"
        let deadline=Date().addingTimeInterval(25)
        var clicked=false
        while Date()<deadline && !clicked {
            try Task.checkCancellation()
            guard foreground && running && token==generation else { throw CancellationError() }
            let result=try await js(script("refresh_orders")) as? String
            switch result {
            case "CLICKED": clicked=true
            case "BUSY": try await Task.sleep(nanoseconds:1_200_000_000)
            default: throw MonitorError.problem("Không nhận diện được nút Refresh; không tự F5")
            }
        }
        guard clicked else {throw MonitorError.problem("Refresh bận quá lâu")}
        var ready=false
        while Date()<deadline && !ready {
            try await Task.sleep(nanoseconds:1_200_000_000)
            guard foreground && running && token==generation else { throw CancellationError() }
            let result=try await js(script("refresh_ready")) as? String
            switch result {
            case "READY": ready=true
            case "WAIT": break
            default: throw MonitorError.problem("Không xác nhận được Refresh; không đọc dữ liệu cũ")
            }
        }
        guard ready else { throw MonitorError.problem("Refresh quá thời gian") }
        var previous: Int?
        while Date()<deadline {
            try Task.checkCancellation()
            guard foreground && running && token==generation else { throw CancellationError() }
            let n=try await readOrders()
            if let n, n==previous {
                await process(n)
                return
            }
            previous=n
            try await Task.sleep(nanoseconds:1_200_000_000)
        }
        throw MonitorError.problem("Không đọc được số ORDERS ổn định")
    }
    private func process(_ n: Int) async {
        let old=baseline ?? n
        let high=max(old,n)
        baseline=high;count=n;lastChecked=Date()
        defaults.set(high,forKey:"baseline")
        defaults.set(n,forKey:"lastCount")
        if let checked=lastChecked { defaults.set(checked,forKey:"lastChecked") }
        status=n<high ? "ORDERS giảm; giữ mốc \(high)" : "Đang theo dõi – ORDERS: \(n)"
        if n>old {
            do { try await SaleAlerts.send(alertMode) }
            catch { record(error,context:"Có sale mới nhưng không gửi được thông báo") }
        }
    }
    func testAlert() {
        Task { @MainActor [weak self] in
            guard let self, await SaleAlerts.authorize() else {return}
            do {try await SaleAlerts.send(self.alertMode,test:true)}
            catch {self.record(error,context:"Thử âm báo")}
        }
    }
    private func record(_ error: Error, context: String) {
        let detail=(error as? MonitorError)?.message ?? String(describing:type(of:error))
        status=context+": "+detail
        diagnostic=status
        defaults.set(diagnostic,forKey:"diagnostic")
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if !running && isOrders { status="Trang Orders đã mở. Bấm Đọc ORDERS." }
    }
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        if !running { confirmedCount=nil }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { record(error,context:"Trang web lỗi") }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { record(error,context:"Lỗi tải trang") }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        needsReload=true;stop();status="WebKit bị dừng. Bấm Mở Orders để đăng nhập lại."
        diagnostic=status;defaults.set(diagnostic,forKey:"diagnostic")
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy)->Void) {
        let scheme=navigationAction.request.url?.scheme
        decisionHandler(scheme=="https" || scheme=="about" ? .allow : .cancel)
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame==nil, navigationAction.request.url?.scheme=="https" {webView.load(navigationAction.request)}
        return nil
    }
}
private enum MonitorError: Error {
    case problem(String)
    var message: String { switch self {case .problem(let s):return s} }
}

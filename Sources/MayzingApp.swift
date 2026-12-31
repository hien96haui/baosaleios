import SwiftUI
import WebKit
import UIKit
import UserNotifications

@main
@MainActor
struct MayzingSaleNotifierApp: App {
    init() { UNUserNotificationCenter.current().delegate = NotificationDelegate.shared }
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

@MainActor
struct BrowserView: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

@MainActor
struct ContentView: View {
    @StateObject private var model = MonitorModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showDiagnostics = false
    private let accent = Color(red:0.06,green:0.52,blue:0.36)

    var body: some View {
        VStack(spacing:0) {
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Text("Mayzing Sale Notifier").font(.headline)
                    Spacer()
                    Label(model.running ? "Start" : "Stop",systemImage:model.running ? "circle.fill":"circle")
                        .font(.caption).foregroundStyle(model.running ? accent : .secondary)
                }
                HStack(alignment:.firstTextBaseline) {
                    Text("ORDERS").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(model.count.map { String($0) } ?? "—").font(.system(size:34,weight:.bold,design:.rounded)).foregroundStyle(accent)
                    Spacer()
                    if let baseline=model.baseline { Text("Mốc: \(baseline)").font(.caption).foregroundStyle(.secondary) }
                }
                Text(model.status).font(.footnote).foregroundStyle(.primary).lineLimit(3)
                if let checked=model.lastChecked {
                    Text("Kiểm tra cuối: "+checked.formatted(date:.omitted,time:.standard)).font(.caption2).foregroundStyle(.secondary)
                }
                HStack(spacing:8) {
                    Button { model.start() } label: {Label("Start",systemImage:"play.fill").frame(maxWidth:.infinity)}
                        .buttonStyle(.borderedProminent).tint(accent).disabled(model.running || model.busy)
                    Button { model.stop() } label: {Label("Stop",systemImage:"stop.fill").frame(maxWidth:.infinity)}
                        .buttonStyle(.bordered).disabled(!model.running && !model.busy)
                }
                HStack {
                    Text("Kiểm tra mỗi").font(.subheadline)
                    Spacer()
                    Picker("Kiểm tra mỗi",selection:$model.interval) {
                        ForEach(MonitorModel.intervals,id:\.self){ seconds in Text(model.intervalLabel(seconds)).tag(seconds) }
                    }.pickerStyle(.menu).tint(accent)
                }
                HStack {
                    Text("Âm báo sale").font(.subheadline)
                    Spacer()
                    Picker("Âm báo sale",selection:$model.alertMode) {
                        ForEach(AlertMode.allCases){mode in Text(mode.title).tag(mode)}
                    }.pickerStyle(.menu).tint(accent)
                    Button {model.testAlert()} label:{Image(systemName:"speaker.wave.2.fill").accessibilityLabel("Thử âm báo")}.buttonStyle(.bordered)
                }
                Toggle("Giữ màn hình sáng khi Start",isOn:$model.keepAwake).font(.subheadline).tint(accent)
                HStack(spacing:5) {
                    Button("Đọc ORDERS"){model.verify()}
                        .buttonStyle(.bordered).disabled(model.running || model.busy)
                    Button("Chọn ô số"){model.pick()}
                        .buttonStyle(.bordered).disabled(model.running || model.busy)
                    Menu {
                        Button("Mở Orders"){model.openOrders()}.disabled(model.running || model.busy)
                        Button("Đặt lại mốc",role:.destructive){model.showReset=true}.disabled(model.running || model.busy)
                        Button("Lỗi gần nhất"){showDiagnostics=true}
                    } label: {Image(systemName:"ellipsis.circle").font(.title3).accessibilityLabel("Tùy chọn").frame(minWidth:32,minHeight:30)}
                }
                Text("Chỉ quét theo chu kỳ khi app đang mở. Khóa máy hoặc chuyển app sẽ tạm dừng.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(12)
            .background(Color(uiColor:.systemGroupedBackground))
            BrowserView(webView:model.webView).frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        .onChange(of:scenePhase){phase in
            if phase == .background {model.setForeground(false)}
            else if phase == .active {model.setForeground(true)}
        }
        .alert("Xác nhận số ORDERS",isPresented:$model.showConfirmation) {
            Button("Đúng"){model.confirm()}
            Button("Không đúng",role:.cancel){model.reject()}
        } message: {
            Text("App đọc được \(model.pendingCount ?? 0). Đây có phải số dưới nhãn ORDERS không?")
        }
        .alert("Đặt lại mốc ORDERS?",isPresented:$model.showReset){
            Button("Đặt lại",role:.destructive){model.reset()}
            Button("Hủy",role:.cancel){}
        } message:{
            Text("Chỉ dùng khi đổi store, bộ lọc hoặc muốn lấy mốc mới.")
        }
        .alert("Lỗi gần nhất",isPresented:$showDiagnostics){
            Button("Sao chép"){UIPasteboard.general.string=model.diagnostic}
            Button("Đóng",role:.cancel){}
        } message:{Text(model.diagnostic)}
    }
}

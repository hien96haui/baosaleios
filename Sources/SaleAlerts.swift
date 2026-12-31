import Foundation
import UserNotifications
import AudioToolbox
import UIKit

enum AlertMode: String, CaseIterable, Identifiable {
    case system, vibrate, short, double, triple, ting
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "Mặc định"
        case .vibrate: return "Chỉ rung"
        case .short: return "Bíp ngắn"
        case .double: return "Bíp đôi"
        case .triple: return "Bíp 3 lần"
        case .ting: return "Ting nhẹ"
        }
    }
    var sound: UNNotificationSound? {
        switch self {
        case .system: return .default
        case .vibrate: return nil
        case .short: return UNNotificationSound(named: UNNotificationSoundName(rawValue: "sale_beep_short.wav"))
        case .double: return UNNotificationSound(named: UNNotificationSoundName(rawValue: "sale_beep_double.wav"))
        case .triple: return UNNotificationSound(named: UNNotificationSoundName(rawValue: "sale_beep_triple.wav"))
        case .ting: return UNNotificationSound(named: UNNotificationSoundName(rawValue: "sale_ting_soft.wav"))
        }
    }
}
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        var options: UNNotificationPresentationOptions = [.banner, .list]
        if notification.request.content.sound != nil { options.insert(.sound) }
        completionHandler(options)
    }
}
@MainActor
enum SaleAlerts {
    static func authorize() async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = NotificationDelegate.shared
        do { return try await center.requestAuthorization(options: [.alert,.sound,.badge]) }
        catch { return false }
    }
    static func send(_ mode: AlertMode, test: Bool = false) async throws {
        let content = UNMutableNotificationContent()
        content.title = test ? "Thử thông báo sale" : "🎉 Bạn có sale mới!"
        content.body = test ? "Đây không phải đơn hàng thật" : "Mayzing"
        content.sound = mode.sound
        if mode == .vibrate && UIApplication.shared.applicationState == .active {
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try await UNUserNotificationCenter.current().add(request)
    }
}

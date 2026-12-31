# Mayzing Sale Notifier iOS V1.0

Bản SwiftUI + WKWebView cho iPhone/iPad, iOS 16+. Theo dõi ô ORDERS trên https://dashboard.mayzing.com/dashboard/orders bằng nút Refresh của trang, không F5 mỗi chu kỳ. Không VPS/Firebase.

**GIỚI HẠN:** Apple không cho app WebKit quét trang mỗi 30 giây khi bị khóa màn hình, đóng app hay chuyển sang app khác. Bản này chỉ quét khi ở tiền cảnh (app đang mở). Khi đưa app ra nền sẽ hủy lịch quét, khi quay lại tiếp tục nếu vẫn bật Start. Có tùy chọn giữ màn hình sáng. Không có báo sale tức thì ở nền. Muốn thông báo push liên tục cần nguồn sự kiện sale (API/webhook được Mayzing cho phép) và dịch vụ gửi APNs.

## Cài đặt và sử dụng
- Đăng nhập ngay trong WKWebView; cookie lưu bằng kho mặc định của WebKit trên thiết bị.
- Chọn đúng store/vùng lọc, bấm Đọc ORDERS và xác nhận. Nếu auto không nhận diện thì Chọn ô số, chạm đúng số ORDERS.
- Chọn 30 giây / 1 phút / 2 phút / 3 phút / 5 phút, chế độ âm thanh / chỉ rung; bấm Start và cấp quyền thông báo.
- Quét bằng nút Refresh, chờ ít nhất 4,5 giây, kiểm tra 2 mẫu trùng nhau trước xử lý.
- Chỉ thông báo nếu ORDERS tăng quá mốc đã lưu. Nếu nhiều đơn tăng cùng lúc, báo một lần. Stop để đổi store, Đặt lại mốc nếu phạm vi dữ liệu thay đổi. Không đọc riêng thông tin khách.
- Nút thử âm dùng local notification; chế độ chỉ rung khi đang mở app dùng rung hệ thống (tùy hỗ trợ phần cứng, cài đặt haptics/Focus). Không dùng âm thanh để duy trì chạy nền.
- Nếu nút Refresh không tìm thấy thì không tự tải lại cả trang.

## Build bằng Xcode trên Mac
1. Cài Xcode và XcodeGen (Homebrew: `brew install xcodegen`).
2. Tại thư mục source, chạy `xcodegen generate`, mở `MayzingSaleNotifier.xcodeproj`.
3. Trong Signing & Capabilities, chọn đội Apple Developer/cá nhân của bạn và đổi bundle identifier nếu cần.
4. Kết nối iPhone, chọn thiết bị và Run. Tuân theo yêu cầu Developer Mode, chứng chỉ và provisioning profile của Apple.
5. Có thể archive và phân phối qua TestFlight theo cơ chế Apple nếu tài khoản hỗ trợ.

## Build bằng GitHub
Upload nội dung thư mục này vào gốc repo, kể cả thư mục ẩn `.github`. Mở Actions → Build iOS → Run workflow. Workflow tạo project bằng XcodeGen, chạy test JavaScript và build app iPhone không ký trên macOS runner. Artifact là IPA **UNSIGNED**, không cài trực tiếp được; cần ký/provisioning bằng tài khoản Apple được phép. Không chia sẻ mật khẩu, private key hoặc chứng chỉ ra repo công khai.

## Kiểm tra
`node tests/read_count.test.js` và `node tests/refresh_orders.test.js` chạy các fixture mô phỏng ORDERS/Refresh. Môi trường tạo source hiện tại là Linux, không có Xcode/iOS SDK, chưa compile hoặc test app trên iPhone thật; workflow GitHub phải chạy thành công và thiết bị phải được thử mới xác nhận hoạt động. Selector Mayzing dựa trên giao diện Android đã biết, chưa xác minh phiên Mayzing thật trên WKWebView.
# baosaleios
# baosaleios

import XCTest
import InputSwitchCore
@testable import InputSwitch
final class LifecycleAdapterTests: XCTestCase {
    func testNotificationMatchingIsExactAndLoginApprovalIsNotReportedEnabled() throws {
        let binding = KeyboardBinding(vendorID: 1, productID: 2, locationID: 3, serial: "known", transport: "USB")
        let match = try DeviceWatcher.matching(binding)
        let props = try XCTUnwrap(match["IOPropertyMatch"] as? [String: Any])
        XCTAssertEqual(props["SerialNumber"] as? String, "known")
        XCTAssertEqual((props["LocationID"] as? NSNumber)?.intValue, 3)
        var status = LoginState.off
        let login = LoginControl(status: { status }, register: { status = .approvalRequired }, unregister: { status = .off })
        try login.setEnabled(true)
        XCTAssertEqual(login.state, .approvalRequired)
        try login.setEnabled(false)
        XCTAssertEqual(login.state, .off)
    }
}

import XCTest
@testable import ADBToolApp

final class ADBServiceTests: XCTestCase {
    func testEscapeForInputTextSpacesAndSpecialChars() {
        XCTAssertEqual(ADBService.escapeForInputText("hello world"), "hello%sworld")
        XCTAssertEqual(
            ADBService.escapeForInputText("https://example.com?a=1&b=2"),
            "https://example.com\\?a=1\\&b=2"
        )
        XCTAssertEqual(
            ADBService.escapeForInputText("p@ss(123)$!"),
            "p@ss\\(123\\)\\$\\!"
        )
        XCTAssertEqual(ADBService.escapeForInputText("simple123"), "simple123")
    }

    func testParseDevicesOutput() {
        let sample = """
        * daemon not running; starting now at tcp:5037
        * daemon started successfully
        List of devices attached
        R58M123456A            device usb:336592896X product:beyond1ltexx model:SM_G973F device:beyond1 transport_id:1
        192.168.1.100:5555     device product:coral model:Pixel_4_XL device:coral transport_id:2
        emulator-5554          offline
        ABC999                 unauthorized usb:1-2 transport_id:4
        """

        let devices = ADBService.parseDevicesOutput(sample)
        XCTAssertEqual(devices.count, 4)

        XCTAssertEqual(devices[0].id, "R58M123456A")
        XCTAssertEqual(devices[0].state, .device)
        XCTAssertEqual(devices[0].model, "SM G973F")
        XCTAssertEqual(devices[0].connectionType, .usb)

        XCTAssertEqual(devices[1].id, "192.168.1.100:5555")
        XCTAssertEqual(devices[1].state, .device)
        XCTAssertEqual(devices[1].model, "Pixel 4 XL")
        XCTAssertEqual(devices[1].connectionType, .wifi)

        XCTAssertEqual(devices[2].id, "emulator-5554")
        XCTAssertEqual(devices[2].state, .offline)
        XCTAssertEqual(devices[2].connectionType, .emulator)

        XCTAssertEqual(devices[3].id, "ABC999")
        XCTAssertEqual(devices[3].state, .unauthorized)
        XCTAssertEqual(devices[3].connectionType, .usb)
    }

    func testResolveADBPathFindsSystemOrCustom() {
        // Just verify it does not crash and returns nil or an executable path
        if let path = ADBService.resolveADBPath() {
            XCTAssertTrue(FileManager.default.isExecutableFile(atPath: path))
        }
    }
}

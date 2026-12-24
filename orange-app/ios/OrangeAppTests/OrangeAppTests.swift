import XCTest
@testable import OrangeApp

final class OrangeAppTests: XCTestCase {
    func testPhoneMaskAndE164() {
        XCTAssertEqual(PhoneFormat.mask("61987654321"), "(61) 98765-4321")
        XCTAssertEqual(PhoneFormat.e164("61987654321"), "+5561987654321")
        XCTAssertTrue(PhoneFormat.isValid("61987654321"))
        XCTAssertFalse(PhoneFormat.isValid("6187654321"))
    }

    func testMoneyFormatting() {
        XCTAssertTrue(Money.format(1840).contains("18,40"))
        XCTAssertTrue(Money.signed(-800).hasPrefix("–"))
    }

    func testErrorDecodingFollowsContract() {
        let json = #"{"error":{"code":"invalid_code","message":"Código incorreto."}}"#.data(using: .utf8)!
        let error = APIError.decode(json)
        XCTAssertEqual(error?.code, "invalid_code")
        XCTAssertEqual(error?.localizedDescription, "Código incorreto.")
    }

    func testUserDecodesRole() throws {
        let json = #"{"id":"1","name":"Enzo","phone":"+5561987654321","email":null,"role":"manager","avatar":"gomo","foundersNumber":12,"createdAt":"2026-12-23T02:50:00Z"}"#
        let user = try APIClient.decoder.decode(User.self, from: Data(json.utf8))
        XCTAssertTrue(user.role.isAdmin)
        XCTAssertEqual(user.firstName, "Enzo")
    }

    func testPlanWithoutPriceIsComingSoon() {
        let plan = Plan(id: "x", name: "Família", subtitle: "", bottles: 8, frequency: .monthly, priceCents: nil,
                        cashbackPercent: 5, highlight: false, available: false)
        XCTAssertEqual(plan.priceText, "Em breve")
        XCTAssertNil(plan.perBottleText)
    }
}

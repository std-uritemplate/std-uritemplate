import XCTest
import stduritemplate

final class StdUriTemplateTests: XCTestCase {
    func testExpandsRfcExample() throws {
        let result = try StdUriTemplate.expand("{?x,y}", substitutions: ["x": "1024", "y": "768"])
        XCTAssertEqual(result, "?x=1024&y=768")
    }
}

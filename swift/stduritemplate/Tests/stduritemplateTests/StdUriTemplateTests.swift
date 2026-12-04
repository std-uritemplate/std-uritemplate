import XCTest
import stduritemplate

final class StdUriTemplateTests: XCTestCase {
    func testExpandsRfcExample() throws {
        let result = try StdUriTemplate.expand("{?x,y}", substitutions: ["x": "1024", "y": "768"])
        XCTAssertEqual(result, "?x=1024&y=768")
    }

    func testRejectsMapWithNonStringKeys() throws {
        XCTAssertEqual(try StdUriTemplate.expand("{?m*}", substitutions: ["m": ["a": "b"]]), "?a=b")
        XCTAssertThrowsError(try StdUriTemplate.expand("{?m*}", substitutions: ["m": [1: "b"]]))
    }

    func testExpandsFloat() throws {
        let result = try StdUriTemplate.expand("{f,g,z}", substitutions: ["f": Float(0.1), "g": Float(1), "z": Float(-0.0)])
        XCTAssertEqual(result, "0.1,1,0")
    }
}

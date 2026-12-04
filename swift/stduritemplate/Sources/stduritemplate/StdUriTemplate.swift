import Foundation

public class StdUriTemplate {

    // Public API
    public static func expand(_ template: String, substitutions: [String: Any]) throws -> String {
        return try expandImpl(template, substitutions)
    }

    // Private implementation
    private enum Operator {
        case NO_OP
        case PLUS
        case HASH
        case DOT
        case SLASH
        case SEMICOLON
        case QUESTION_MARK
        case AMP
    }
    
    private static func validateLiteral(_ c: Unicode.Scalar, _ col: Int) throws {
        switch c {
            case "+", "#", "/", ";", "?", "&", " ", "!", "=", "$", "|", "*", ":", "~", "-":
                throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Illegal character identified in the token at col: \(col)"])
            default:
                break
        }
    }
    
    private static func getMaxChar(_ buffer: String?, _ col: Int) throws -> Int {
        if buffer == nil {
            return -1
        } else {
            guard let value = buffer, !value.isEmpty else {
                return -1
            }
            guard let maxChar = Int(value) else {
                throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Cannot parse max chars at col: \(col)"])
            }
            if value.hasPrefix("0") || maxChar < 1 || maxChar > 9999 {
                throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Invalid max char value at col: \(col)"])
            }
            return maxChar
        }
    }
    
    private static func getOperator(_ c: Unicode.Scalar, _ token: inout String, _ col: Int) throws -> Operator {
        switch c {
            case "+": return .PLUS
            case "#": return .HASH
            case ".": return .DOT
            case "/": return .SLASH
            case ";": return .SEMICOLON
            case "?": return .QUESTION_MARK
            case "&": return .AMP
            default:
                try validateLiteral(c, col)
                token.unicodeScalars.append(c)
                return .NO_OP
        }
    }
    
    private static func expandImpl(_ str: String, _ substitutions: [String: Any]) throws -> String {
        var result = String()
        var token: String?
        
        var op: Operator?
        var composite = false
        var maxCharBuffer: String?
        var firstToken = true
        
        for (i, character) in str.unicodeScalars.enumerated() {
            switch character {
                case "{":
                    token = String()
                    firstToken = true
                case "}":
                    if let tk = token {
                        if maxCharBuffer != nil && maxCharBuffer!.isEmpty {
                            throw NSError(domain: "IllegalArgumentException", code: i, userInfo: [NSLocalizedDescriptionKey: "Empty prefix at col: \(i)"])
                        }
                        let expanded = try expandToken(op, tk, composite, try getMaxChar(maxCharBuffer, i), firstToken, substitutions, &result, i)
                        if expanded && firstToken {
                            firstToken = false
                        }
                        token = nil
                        op = nil
                        composite = false
                        maxCharBuffer = nil
                    } else {
                        throw NSError(domain: "IllegalArgumentException", code: i, userInfo: [NSLocalizedDescriptionKey: "Failed to expand token, invalid at col: \(i)"])
                    }
                case ",":
                    if let tk = token {
                        if maxCharBuffer != nil && maxCharBuffer!.isEmpty {
                            throw NSError(domain: "IllegalArgumentException", code: i, userInfo: [NSLocalizedDescriptionKey: "Empty prefix at col: \(i)"])
                        }
                        let expanded = try expandToken(op, tk, composite, try getMaxChar(maxCharBuffer, i), firstToken, substitutions, &result, i)
                        if expanded && firstToken {
                            firstToken = false
                        }
                        token = String()
                        composite = false
                        maxCharBuffer = nil
                        break
                    }
                    // Intentional fall-through for commas outside the {}
                    fallthrough
                default:
                    if let _ = token {
                        if op == nil {
                            op = try getOperator(character, &token!, i)
                        } else if let _ = maxCharBuffer {
                            if ("0"..."9").contains(character) {
                                maxCharBuffer!.unicodeScalars.append(character)
                            } else {
                                throw NSError(domain: "IllegalArgumentException", code: i, userInfo: [NSLocalizedDescriptionKey: "Illegal character identified in the token at col: \(i)"])
                            }
                        } else {
                            if character == ":" {
                                maxCharBuffer = String()
                            } else if character == "*" {
                                composite = true
                            } else {
                                try validateLiteral(character, i)
                                token!.unicodeScalars.append(character)
                            }
                        }
                    } else {
                        if character.value > 0x7F {
                            String(character).utf8.forEach { result.append(String(format: "%%%02X", $0)) }
                        } else {
                            result.unicodeScalars.append(character)
                        }
                    }
            }
        }
        
        if token == nil {
            return result
        } else {
            throw NSError(domain: "IllegalArgumentException", code: 0, userInfo: [NSLocalizedDescriptionKey: "Unterminated token"])
        }
    }
    
    private static func addPrefix(_ op: Operator, _ result: inout String) {
        switch op {
            case .HASH:
                result.append("#")
            case .DOT:
                result.append(".")
            case .SLASH:
                result.append("/")
            case .SEMICOLON:
                result.append(";")
            case .QUESTION_MARK:
                result.append("?")
            case .AMP:
                result.append("&")
            default:
                return
        }
    }
    
    private static func addSeparator(_ op: Operator, _ result: inout String) {
        switch op {
            case .DOT:
                result.append(".")
            case .SLASH:
                result.append("/")
            case .SEMICOLON:
                result.append(";")
            case .QUESTION_MARK, .AMP:
                result.append("&")
            default:
                result.append(",")
                return
        }
    }
    
    private static func addValue(_ op: Operator, _ token: String, _ value: Any, _ result: inout String, _ maxChar: Int) throws {
        switch op {
            case .PLUS, .HASH:
                try addExpandedValue("", value, &result, maxChar, replaceReserved: false)
            case .QUESTION_MARK, .AMP:
                result.append(token + "=")
                try addExpandedValue("", value, &result, maxChar, replaceReserved: true)
            case .SEMICOLON:
                result.append(token)
                try addExpandedValue("=", value, &result, maxChar, replaceReserved: true)
            case .DOT, .SLASH, .NO_OP:
                try addExpandedValue("", value, &result, maxChar, replaceReserved: true)
        }
    }
    
    private static func addValueElement(_ op: Operator, _ token: String, _ value: Any, _ result: inout String, _ maxChar: Int) throws {
        switch op {
            case .PLUS, .HASH:
                try addExpandedValue("", value, &result, maxChar, replaceReserved: false)
            case .QUESTION_MARK, .AMP, .SEMICOLON, .DOT, .SLASH, .NO_OP:
                try addExpandedValue("", value, &result, maxChar, replaceReserved: true)
        }
    }

    // from https://github.com/kylef/URITemplate.swift/blob/a309673fdf86e4919a0250730e461ac533a03b3a/Sources/URITemplate.swift#L590C1-L607C8
    private static let unreserved = {
      let upperAlpha = CharacterSet(charactersIn: "A"..."Z")
      let lowerAlpha = CharacterSet(charactersIn: "a"..."z")

      let digits = CharacterSet(charactersIn: "0"..."9")
      let unreservedSymbols = CharacterSet(charactersIn: "-._~")
      return upperAlpha.union(lowerAlpha).union(digits).union(unreservedSymbols)
    }()

    private static func isReserved(_ c: Unicode.Scalar) -> Bool {
        switch c {
            case ":", "/", "?", "#", "[", "]", "@", "!", "$", "&", "'", "(", ")", "*", "+", ",", ";", "=":
                return true
            default:
                return false
        }
    }
    
    private static func addExpandedValue(_ prefixStr: String, _ value: Any, _ result: inout String, _ maxChar: Int, replaceReserved: Bool) throws {
        let stringValue = try convertNativeTypes(value)
        let scalars = Array(stringValue.unicodeScalars)
        let max = (maxChar != -1) ? min(maxChar, scalars.count) : scalars.count
        result.reserveCapacity(max * 2)

        if max > 0 && !prefixStr.isEmpty {
            result.append(prefixStr)
        }

        for scalarIdx in 0..<max {
            let character = Character(scalars[scalarIdx])

            var toAppend = String(character)
            if replaceReserved || !isReserved(scalars[scalarIdx]) {
                toAppend = toAppend.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
            }
            if character == "%" && !replaceReserved && scalarIdx + 2 < max && scalars[scalarIdx + 1].properties.isASCIIHexDigit && scalars[scalarIdx + 2].properties.isASCIIHexDigit {
                // the hex digits that follow are unreserved and get copied raw
                result.append("%")
            } else {
                if character == " " {
                    result.append("%20")
                } else if character == "%" {
                    result.append("%25")
                } else {
                    result.append(toAppend)
                }
            }
        }
    }
    
    private static func isList(_ value: Any) -> Bool {
        return value is [Any]
    }
    
    private static func isMap(_ value: Any) -> Bool {
        return value is [String: Any]
    }
    
    private enum SubstitutionType {
        case EMPTY
        case STRING
        case LIST
        case MAP
    }

    private static func isNil(_ value: Any?) -> Bool {
        if value is NSNull {
            return true
        } else if case Optional<Any>.none = value {
            return true
        } else {
            return false
        }
    }
    
    private static func getSubstitutionType(_ value: Any?, _ col: Int) throws -> SubstitutionType {
        if isNil(value) {
            return .EMPTY
        } else if isNativeType(value!) {
            return .STRING
        } else if isList(value!) {
            return .LIST
        } else if isMap(value!) {
            return .MAP
        } else {
            throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Illegal class passed as substitution, found \(type(of: value)) at col: \(col)"])
        }
    }
    
    private static func isEmpty(_ substType: SubstitutionType, _ value: Any?) -> Bool {
        if isNil(value) {
            return true
        }
        guard let value = value else {
            return true
        }
        switch substType {
            case .EMPTY: return true
            case .STRING: return false
            case .LIST: return (value as! [Any]).allSatisfy { isNil($0) }
            case .MAP: return (value as! [String: Any]).values.allSatisfy { isNil($0) }
        }
    }

    private static func isNativeType(_ value: Any) -> Bool {
        if value is String ||
            value is Bool ||
            value is Int ||
            value is Int64 ||
            value is Float ||
            value is Double {
            return true
        } else {
            return false
        }
    }

    // based on: https://stackoverflow.com/a/49641395/7898052
    private static func isBool(_ value: NSNumber) -> Bool {
        return type(of: value) == type(of: NSNumber(booleanLiteral: true))
    }

    private static func convertNativeTypes(_ value: Any) throws -> String {
        if let stringValue = value as? String {
            return stringValue
        } else if let nsNumberValue = value as? NSNumber, isBool(nsNumberValue), let boolValue = value as? Bool {
            return String(boolValue)
        } else if let intValue = value as? Int {
            return String(intValue)
        } else if let longValue = value as? Int64 {
            return String(longValue)
        } else if let floatValue = value as? Float, type(of: value) == Float.self {
            return floatValue == 0 ? "0" : formatDecimal(floatValue.description)
        } else if let decimalValue = value as? NSDecimalNumber, let doubleValue = Double(decimalValue.stringValue) {
            // NSDecimalNumber.doubleValue can be off by one unit in the last place, the decimal string is exact
            return doubleValue == 0 ? "0" : formatDecimal(doubleValue.description)
        } else if let doubleValue = value as? Double {
            return doubleValue == 0 ? "0" : formatDecimal(doubleValue.description)
        } else {
            throw NSError(domain: "IllegalArgumentException", code: 0, userInfo: [NSLocalizedDescriptionKey: "Illegal class passed as substitution, found: \(value)"])
        }
    }

    // Rewrites the shortest round-trip description of a nonzero float without an exponent; nan and inf are kept.
    private static func formatDecimal(_ number: String) -> String {
        guard let first = number.first, first == "-" || first.isNumber else {
            return number
        }
        let negative = first == "-"
        let unsigned = negative ? String(number.dropFirst()) : number
        let parts = unsigned.split(whereSeparator: { $0 == "e" || $0 == "E" }).map(String.init)
        let mantissa = parts[0]
        let exponent = parts.count > 1 ? Int(parts[1].replacingOccurrences(of: "+", with: "")) ?? 0 : 0
        let mantissaParts = mantissa.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        let integerPart = mantissaParts[0]
        var digits = integerPart + (mantissaParts.count > 1 ? mantissaParts[1] : "")
        var point = integerPart.count + exponent
        let leadingZeros = digits.prefix(while: { $0 == "0" }).count
        digits = String(digits.dropFirst(leadingZeros))
        point -= leadingZeros
        while digits.last == "0" {
            digits.removeLast()
        }
        if digits.isEmpty {
            return "0"
        }
        let plain: String
        if point <= 0 {
            plain = "0." + String(repeating: "0", count: -point) + digits
        } else if point >= digits.count {
            plain = digits + String(repeating: "0", count: point - digits.count)
        } else {
            let index = digits.index(digits.startIndex, offsetBy: point)
            plain = String(digits[..<index]) + "." + String(digits[index...])
        }
        return negative ? "-" + plain : plain
    }
    
    private static func checkVarname(_ token: String, _ col: Int) throws {
        let chars = Array(token.unicodeScalars)
        if chars.first == "." || chars.last == "." {
            throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Invalid variable name at col: \(col)"])
        }
        if zip(chars, chars.dropFirst()).contains(where: { $0 == "." && $1 == "." }) {
            throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Invalid variable name at col: \(col)"])
        }
        for (i, c) in chars.enumerated() {
            if c == "%" {
                if i + 2 >= chars.count {
                    throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Invalid variable name at col: \(col)"])
                }
                let h1 = chars[i + 1]
                let h2 = chars[i + 2]
                if !h1.properties.isASCIIHexDigit || !h2.properties.isASCIIHexDigit {
                    throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Invalid variable name at col: \(col)"])
                }
            }
        }
    }

    private static func expandToken(_ op: Operator?, _ token: String, _ composite: Bool, _ maxChar: Int, _ firstToken: Bool, _ substitutions: [String: Any], _ result: inout String, _ col: Int) throws -> Bool {
        guard !token.isEmpty else {
            throw NSError(domain: "IllegalArgumentException", code: col, userInfo: [NSLocalizedDescriptionKey: "Found an empty token at col: \(col)"])
        }
        try checkVarname(token, col)
        
        let value = substitutions[token]
        let substType = try getSubstitutionType(value, col)
        if substType == .EMPTY || isEmpty(substType, value) {
            return false
        }
        
        if firstToken {
            addPrefix(op ?? .NO_OP, &result)
        } else {
            addSeparator(op ?? .NO_OP, &result)
        }
        
        switch substType {
            case .EMPTY:
                break
            case .STRING:
                try addStringValue(op ?? .NO_OP, token, value!, &result, maxChar)
            case .LIST:
                try addListValue(op ?? .NO_OP, token, value as! [Any], &result, maxChar, composite)
            case .MAP:
                try addMapValue(op ?? .NO_OP, token, value as! [String: Any], &result, maxChar, composite)
        }
        
        return true
    }
    
    private static func addStringValue(_ op: Operator, _ token: String, _ value: Any, _ result: inout String, _ maxChar: Int) throws {
        try addValue(op, token, value, &result, maxChar)
    }
    
    private static func addListValue(_ op: Operator, _ token: String, _ value: [Any], _ result: inout String, _ maxChar: Int, _ composite: Bool) throws {
        var first = true
        for v in value {
            if isNil(v) {
                continue
            }
            if first {
                try addValue(op, token, v, &result, maxChar)
                first = false
            } else {
                if composite {
                    addSeparator(op, &result)
                    try addValue(op, token, v, &result, maxChar)
                } else {
                    result.append(",")
                    try addValueElement(op, token, v, &result, maxChar)
                }
            }
        }
    }
    
    private static func addMapValue(_ op: Operator, _ token: String, _ value: [String: Any], _ result: inout String, _ maxChar: Int, _ composite: Bool) throws {
        var first = true
        if maxChar != -1 {
            throw NSError(domain: "IllegalArgumentException", code: 0, userInfo: [NSLocalizedDescriptionKey: "Value trimming is not allowed on Maps"])
        }
        // workaround to make Map ordering not random
        // https://github.com/uri-templates/uritemplate-test/pull/58#issuecomment-1640029982
        for (k, v) in value.sorted( by: { $0.0.unicodeScalars.lexicographicallyPrecedes($1.0.unicodeScalars) }) {
            if isNil(v) {
                continue
            }
            if composite {
                if !first {
                    addSeparator(op, &result)
                }
                try addValueElement(op, token, k, &result, maxChar)
                if try op != .SEMICOLON || !convertNativeTypes(v).isEmpty {
                    result.append("=")
                }
            } else {
                if first {
                    try addValue(op, token, k, &result, maxChar)
                } else {
                    result.append(",")
                    try addValueElement(op, token, k, &result, maxChar)
                }
                result.append(",")
            }
            try addValueElement(op, token, v, &result, maxChar)
            first = false
        }
    }
}

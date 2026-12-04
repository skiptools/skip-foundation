// Copyright 2023–2026 Skip
import Foundation
import XCTest

// These tests are adapted from https://github.com/apple/swift-corelibs-foundation/blob/main/Tests/Foundation/Tests which have the following license:


// This source file is part of the Swift.org open source project
//
// Copyright (c) 2014 - 2019 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//

/// Reads the test data plist file and returns the list of objects
private func getTestData() -> [Any]? {
        #if SKIP
        throw XCTSkip("TODO")
        #else
    let testFilePath = testBundle().url(forResource: "NSURLTestData", withExtension: "plist")
    let data = try! Data(contentsOf: testFilePath!)
    guard let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) else {
        XCTFail("Unable to deserialize property list data")
        return nil
    }
    guard let testRoot = plist as? [String : Any] else {
        XCTFail("Unable to deserialize property list data")
        return nil
    }
    guard let parsingTests = testRoot[kURLTestParsingTestsKey] as? [Any] else {
        XCTFail("Unable to create the parsingTests dictionary")
        return nil
    }
    return parsingTests
        #endif // !SKIP
}

class TestURLComponents: XCTestCase {

    func test_queryItems() {
        let urlString = "http://localhost:8080/foo?bar=&bar=baz"
        let url = URL(string: urlString)!

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)

        var query = [String: String]()
        components?.queryItems?.forEach {
            query[$0.name] = $0.value ?? ""
        }
        XCTAssertEqual(["bar": "baz"], query)
    }

    func test_percentEncodedQueryItems() {
        let urlString = "http://localhost:8080/foo?feed%20me=feed%20me"
        let url = URL(string: urlString)!

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)

        var query = [String: String]()
        components?.percentEncodedQueryItems?.forEach {
            query[$0.name] = $0.value ?? ""
        }
        XCTAssertEqual(["feed%20me": "feed%20me"], query)
    }

    func test_queryItemsRoundTripReservedCharacters() throws {
        // Each value, with the encoding that Darwin gives it
        let values = [
            ("x+y", "x+y"),
            ("x & y", "x%20%26%20y"),
            ("a=b", "a%3Db"),
            ("100%", "100%25"),
            ("%26", "%2526"),
            ("a#b", "a%23b"),
            ("a;b/c?d:e@f", "a;b/c?d:e@f"),
            ("日本", "%E6%97%A5%E6%9C%AC")
        ]
        for (value, encoded) in values {
            let items = [URLQueryItem(name: "q", value: value), URLQueryItem(name: value, value: "x")]
            var components = URLComponents()
            components.scheme = "https"
            components.host = "example.com"
            components.path = "/search"
            components.queryItems = items
            XCTAssertEqual(components.queryItems, items)
            XCTAssertEqual(components.percentEncodedQuery, "q=\(encoded)&\(encoded)=x")
            XCTAssertEqual(components.string, "https://example.com/search?q=\(encoded)&\(encoded)=x")

            let url = try XCTUnwrap(components.url)
            let parsed = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            XCTAssertEqual(parsed.queryItems, items)
            XCTAssertEqual(parsed, components)
        }
    }

    func test_queryItemsFromPercentEncodedURL() throws {
        // Delimiters are only significant before decoding, and `+` is not a space
        let string = "https://example.com/search?a=x+y&b=x%2By&c=x%26y&d%3D=e%3Df=g&h=100%2525"
        let components = try XCTUnwrap(URLComponents(string: string))
        XCTAssertEqual(components.queryItems, [
            URLQueryItem(name: "a", value: "x+y"),
            URLQueryItem(name: "b", value: "x+y"),
            URLQueryItem(name: "c", value: "x&y"),
            URLQueryItem(name: "d=", value: "e=f=g"),
            URLQueryItem(name: "h", value: "100%25")
        ])
        XCTAssertEqual(components.percentEncodedQueryItems, [
            URLQueryItem(name: "a", value: "x+y"),
            URLQueryItem(name: "b", value: "x%2By"),
            URLQueryItem(name: "c", value: "x%26y"),
            URLQueryItem(name: "d%3D", value: "e%3Df=g"),
            URLQueryItem(name: "h", value: "100%2525")
        ])
        XCTAssertEqual(components.query, "a=x+y&b=x+y&c=x&y&d==e=f=g&h=100%25")
        // The original encoding is preserved
        XCTAssertEqual(components.string, string)
        XCTAssertEqual(components.url?.absoluteString, string)
    }

    func test_queryItemsWithoutValues() throws {
        let string = "https://example.com/?flag&empty=&&=value"
        let components = try XCTUnwrap(URLComponents(string: string))
        XCTAssertEqual(components.queryItems, [
            URLQueryItem(name: "flag", value: nil),
            URLQueryItem(name: "empty", value: ""),
            URLQueryItem(name: "", value: nil),
            URLQueryItem(name: "", value: "value")
        ])
        XCTAssertEqual(components.string, string)

        var copy = components
        copy.queryItems = components.queryItems
        XCTAssertEqual(copy.string, string)

        copy.queryItems = []
        XCTAssertEqual(copy.queryItems?.count, 0)
        XCTAssertEqual(copy.string, "https://example.com/?")
        copy.queryItems = nil
        XCTAssertNil(copy.queryItems)
        XCTAssertNil(copy.query)
        XCTAssertNil(copy.percentEncodedQuery)
        XCTAssertEqual(copy.string, "https://example.com/")
    }

    func test_querySetters() {
        var components = URLComponents()
        components.query = "a=b c&d=e+f%26g"
        XCTAssertEqual(components.percentEncodedQuery, "a=b%20c&d=e+f%2526g")
        XCTAssertEqual(components.queryItems, [URLQueryItem(name: "a", value: "b c"), URLQueryItem(name: "d", value: "e+f%26g")])

        components.percentEncodedQuery = "q=x%20%26%20y"
        XCTAssertEqual(components.query, "q=x & y")
        XCTAssertEqual(components.queryItems, [URLQueryItem(name: "q", value: "x & y")])

        components.percentEncodedQueryItems = [URLQueryItem(name: "g%26", value: "x%2By+z%26")]
        XCTAssertEqual(components.percentEncodedQuery, "g%26=x%2By+z%26")
        XCTAssertEqual(components.queryItems, [URLQueryItem(name: "g&", value: "x+y+z&")])

        components.queryItems?.append(URLQueryItem(name: "h", value: "x&y"))
        XCTAssertEqual(components.percentEncodedQuery, "g%26=x+y+z%26&h=x%26y")
    }

    func test_queryEncodingInvalidCharacters() {
        // A query containing invalid characters is encoded in its entirety, including any `%`
        let expected = [
            ("https://example.com/?x=a b", "https://example.com/?x=a%20b"),
            ("https://example.com/?x=a b+c&y=x%26y", "https://example.com/?x=a%20b+c&y=x%2526y"),
            ("https://example.com/?x=100%", "https://example.com/?x=100%25"),
            ("https://example.com/?x=a b#f%20g", "https://example.com/?x=a%20b#f%20g"),
            ("https://example.com/?x=a%20b#f g", "https://example.com/?x=a%20b#f%20g"),
            ("https://example.com/#f g", "https://example.com/#f%20g"),
            ("https://example.com/#f?x y#z", "https://example.com/#f?x%20y%23z")
        ]
        for (string, encoded) in expected {
            XCTAssertEqual(URL(string: string)?.absoluteString, encoded)
            if #available(macOS 14, iOS 17, tvOS 17, watchOS 10, *) {
                XCTAssertNil(URL(string: string, encodingInvalidCharacters: false))
            }
        }
        XCTAssertEqual(URLComponents(string: "https://example.com/?x=a b+c&y=x%26y")?.queryItems, [
            URLQueryItem(name: "x", value: "a b+c"),
            URLQueryItem(name: "y", value: "x%26y")
        ])
        XCTAssertEqual(URLComponents(string: "https://example.com/?x=é")?.string, "https://example.com/?x=%C3%A9")
    }

    func test_fragment() throws {
        // Each URL, with its decoded query and fragment
        let urls: [(String, String?, String)] = [
            ("https://example.com/p?x=1#frag", "x=1", "frag"),
            ("https://example.com/p?x=1#f%20g", "x=1", "f g"),
            ("https://example.com/p?x=1#a%2Fb?c=d", "x=1", "a/b?c=d"),
            ("https://example.com/p#f?x=1", nil, "f?x=1"),
            ("https://example.com/p#50%25", nil, "50%")
        ]
        for (string, query, fragment) in urls {
            let url = try XCTUnwrap(URL(string: string))
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            XCTAssertEqual(components.query, query)
            XCTAssertEqual(components.fragment, fragment)
            XCTAssertEqual(components.string, string)
            XCTAssertEqual(components.url?.absoluteString, string)
            XCTAssertEqual(url.appendingPathComponent("z").absoluteString, string.replacingOccurrences(of: "/p", with: "/p/z"))
        }

        var components = try XCTUnwrap(URLComponents(string: "https://example.com/"))
        components.fragment = "a b%20#é"
        components.query = "x=1"
        XCTAssertEqual(components.percentEncodedFragment, "a%20b%2520%23%C3%A9")
        XCTAssertEqual(components.string, "https://example.com/?x=1#a%20b%2520%23%C3%A9")

        components.percentEncodedFragment = "q%2Fr"
        XCTAssertEqual(components.fragment, "q/r")
        XCTAssertEqual(components.string, "https://example.com/?x=1#q%2Fr")

        components.fragment = nil
        XCTAssertNil(components.percentEncodedFragment)
        XCTAssertEqual(components.string, "https://example.com/?x=1")
    }

    func test_mailtoBodyPreservesNewlinesAsPercentEncoding() throws {
        let letterBody = "Dear Kate,\n\nHere's to the crazy ones.\n\nTake care,\nJohn Appleseed"
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "support@example.com"
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Diagnostics"),
            URLQueryItem(name: "body", value: letterBody)
        ]

        // Query encoding matches Darwin once `urlQueryAllowed` includes comma, apostrophe, etc.
        let expectedEncodedBody =
            "Dear%20Kate,%0A%0AHere's%20to%20the%20crazy%20ones.%0A%0ATake%20care,%0AJohn%20Appleseed"
        let percentEncodedItems = try XCTUnwrap(components.percentEncodedQueryItems)
        let encodedBody = try XCTUnwrap(percentEncodedItems.first(where: { $0.name == "body" })?.value)
        XCTAssertEqual(encodedBody, expectedEncodedBody)

        let expectedPercentEncodedQuery = "subject=Diagnostics&body=\(expectedEncodedBody)"
        let percentEncodedQuery = try XCTUnwrap(components.percentEncodedQuery)
        XCTAssertEqual(percentEncodedQuery, expectedPercentEncodedQuery)

        let expectedAbsolute = "mailto:support@example.com?\(expectedPercentEncodedQuery)"
        XCTAssertEqual(components.string, expectedAbsolute)
        let url = try XCTUnwrap(components.url)
        let absolute = url.absoluteString
        XCTAssertEqual(absolute, expectedAbsolute)
    }

    func test_string() {
        #if SKIP
        throw XCTSkip("TODO")
        #else
        for obj in getTestData()! {
            let testDict = obj as! [String: Any]
            let unencodedString = testDict[kURLTestUrlKey] as! String
            let expectedString = NSString(string: unencodedString).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
            guard let components = URLComponents(string: expectedString) else { continue }
            XCTAssertEqual(components.string!, expectedString, "should be the expected string (\(components.string!) != \(expectedString))")
        }
        #endif // !SKIP
    }

    func test_portSetter() {
        let urlString = "http://myhost.mydomain.com"
        let port: Int = 8080
        let expectedString = "http://myhost.mydomain.com:8080"
        var url = URLComponents(string: urlString)
        url!.port = port
        let receivedString = url!.string
        XCTAssertEqual(receivedString, expectedString, "expected \(expectedString) but received \(String(describing: receivedString))")
    }

    func test_url() throws {
        #if SKIP
        throw XCTSkip("TODO")
        #else

        let baseURL = try XCTUnwrap(URL(string: "https://www.example.com"))

        /* test NSURLComponents without authority */
        guard var compWithAuthority = URLComponents(string: "https://www.swift.org") else {
            XCTFail("Failed to create URLComponents using 'https://www.swift.org'")
            return
        }
        compWithAuthority.path = "/path/to/file with space.html"
        compWithAuthority.query = "id=23&search=Foo Bar"
        var expectedString = "https://www.swift.org/path/to/file%20with%20space.html?id=23&search=Foo%20Bar"
        XCTAssertEqual(compWithAuthority.string, expectedString, "expected \(expectedString) but received \(String(describing: compWithAuthority.string))")

        guard let urlA = compWithAuthority.url(relativeTo: baseURL) else {
            XCTFail("URLComponents with authority failed to create relative URL to '\(baseURL)'")
            return
        }
        XCTAssertNil(urlA.baseURL)
        XCTAssertEqual(urlA.absoluteString, expectedString, "expected \(expectedString) but received \(urlA.absoluteString)")

        compWithAuthority.path = "path/to/file with space.html" //must start with /
        XCTAssertNil(compWithAuthority.string) // must be nil
        XCTAssertNil(compWithAuthority.url(relativeTo: baseURL)) //must be nil

        /* test NSURLComponents without authority */
        var compWithoutAuthority = URLComponents()
        compWithoutAuthority.path = "path/to/file with space.html"
        compWithoutAuthority.query = "id=23&search=Foo Bar"
        expectedString = "path/to/file%20with%20space.html?id=23&search=Foo%20Bar"
        XCTAssertEqual(compWithoutAuthority.string, expectedString, "expected \(expectedString) but received \(String(describing: compWithoutAuthority.string))")

        guard let urlB = compWithoutAuthority.url(relativeTo: baseURL) else {
            XCTFail("URLComponents without authority failed to create relative URL to '\(baseURL)'")
            return
        }
        expectedString = "https://www.example.com/path/to/file%20with%20space.html?id=23&search=Foo%20Bar"
        XCTAssertEqual(urlB.absoluteString, expectedString, "expected \(expectedString) but received \(urlB.absoluteString)")

        compWithoutAuthority.path = "//path/to/file with space.html" //shouldn't start with //
        XCTAssertNil(compWithoutAuthority.string) // must be nil
        XCTAssertNil(compWithoutAuthority.url(relativeTo: baseURL)) //must be nil
        #endif // !SKIP
    }

    func test_copy() {
        #if SKIP
        throw XCTSkip("TODO")
        #else
        let urlString = "https://www.swift.org/path/to/file.html?id=name"
        let urlComponent = NSURLComponents(string: urlString)!
        let copy = urlComponent.copy() as! NSURLComponents

        /* Assert that NSURLComponents.copy did not return self */
        XCTAssertFalse(copy === urlComponent)

        /* Assert that NSURLComponents.copy is actually a copy of NSURLComponents */
        XCTAssertTrue(copy.isEqual(urlComponent))
        #endif // !SKIP
    }

    func test_hash() {
        #if SKIP
        throw XCTSkip("TODO")
        #else
        let c1 = URLComponents(string: "https://www.swift.org/path/to/file.html?id=name")!
        let c2 = URLComponents(string: "https://www.swift.org/path/to/file.html?id=name")!

        XCTAssertEqual(c1, c2)
        XCTAssertEqual(c1.hashValue, c2.hashValue)

        let strings: [String?] = (0..<20).map { "s\($0)" as String? }
        checkHashing_ValueType(
            initialValue: URLComponents(),
            byMutating: \URLComponents.scheme,
            throughValues: strings)
        checkHashing_ValueType(
            initialValue: URLComponents(),
            byMutating: \URLComponents.user,
            throughValues: strings)
        checkHashing_ValueType(
            initialValue: URLComponents(),
            byMutating: \URLComponents.password,
            throughValues: strings)
        checkHashing_ValueType(
            initialValue: URLComponents(),
            byMutating: \URLComponents.host,
            throughValues: strings)
        checkHashing_ValueType(
            initialValue: URLComponents(),
            byMutating: \URLComponents.port,
            throughValues: (0..<20).map { $0 as Int? })
        checkHashing_ValueType(
            initialValue: URLComponents(),
            byMutating: \URLComponents.path,
            throughValues: strings.compactMap { $0 })
        checkHashing_ValueType(
            initialValue: URLComponents(),
            byMutating: \URLComponents.query,
            throughValues: strings)
        checkHashing_ValueType(
            initialValue: URLComponents(),
            byMutating: \URLComponents.fragment,
            throughValues: strings)

        checkHashing_NSCopying(
            initialValue: NSURLComponents(),
            byMutating: \NSURLComponents.scheme,
            throughValues: strings)
        checkHashing_NSCopying(
            initialValue: NSURLComponents(),
            byMutating: \NSURLComponents.user,
            throughValues: strings)
        checkHashing_NSCopying(
            initialValue: NSURLComponents(),
            byMutating: \NSURLComponents.password,
            throughValues: strings)
        checkHashing_NSCopying(
            initialValue: NSURLComponents(),
            byMutating: \NSURLComponents.host,
            throughValues: strings)
        checkHashing_NSCopying(
            initialValue: NSURLComponents(),
            byMutating: \NSURLComponents.port,
            throughValues: (0..<20).map { $0 as NSNumber? })
        checkHashing_NSCopying(
            initialValue: NSURLComponents(),
            byMutating: \NSURLComponents.path,
            throughValues: strings)
        checkHashing_NSCopying(
            initialValue: NSURLComponents(),
            byMutating: \NSURLComponents.query,
            throughValues: strings)
        checkHashing_NSCopying(
            initialValue: NSURLComponents(),
            byMutating: \NSURLComponents.fragment,
            throughValues: strings)
        #endif // !SKIP
    }

    func test_createURLWithComponents() {
        var urlComponents = URLComponents()
        urlComponents.scheme = "https";
        urlComponents.host = "com.test.swift";
        urlComponents.path = "/test/path";
        let date = Date()
        let query1 = URLQueryItem(name: "date", value: date.description)
        let query2 = URLQueryItem(name: "simpleDict", value: "false")
        let query3 = URLQueryItem(name: "checkTest", value: "false")
        let query4 = URLQueryItem(name: "someKey", value: "afsdjhfgsdkf^fhdjgf")
        urlComponents.queryItems = [query1, query2, query3, query4]
        XCTAssertNotNil(urlComponents.url?.query)
        XCTAssertEqual(urlComponents.queryItems?.count, 4)
    }

    func test_createURLWithComponentsPercentEncoded() {
        var urlComponents = URLComponents()
        urlComponents.scheme = "https";
        urlComponents.host = "com.test.swift";
        urlComponents.path = "/test/path";
        let query = URLQueryItem(name: "simple%20string", value: "true%20is%20false")
        urlComponents.percentEncodedQueryItems = [query]
        XCTAssertNotNil(urlComponents.url?.query)
        XCTAssertEqual(urlComponents.queryItems?.count, 1)
        XCTAssertEqual(urlComponents.percentEncodedQueryItems?.count, 1)
        guard let item = urlComponents.percentEncodedQueryItems?[0] else {
            XCTFail("first element is missing")
            return
        }
        XCTAssertEqual(item.name, "simple%20string")
        XCTAssertEqual(item.value, "true%20is%20false")
    }

    func test_path() {
        let c1 = URLComponents()
        XCTAssertEqual(c1.path, "")

        let c2 = URLComponents(string: "http://swift.org")
        XCTAssertEqual(c2?.path, "")

        let c3 = URLComponents(string: "http://swift.org/")
        XCTAssertEqual(c3?.path, "/")

        let c4 = URLComponents(string: "http://swift.org/foo/bar")
        XCTAssertEqual(c4?.path, "/foo/bar")

        let c5 = URLComponents(string: "http://swift.org:80/foo/bar")
        XCTAssertEqual(c5?.path, "/foo/bar")

        let c6 = URLComponents(string: "http://swift.org:80/foo/b%20r")
        XCTAssertEqual(c6?.path, "/foo/b r")
    }

    func test_percentEncodedPath() {
        let c1 = URLComponents()
        XCTAssertEqual(c1.percentEncodedPath, "")

        let c2 = URLComponents(string: "http://swift.org")
        XCTAssertEqual(c2?.percentEncodedPath, "")

        let c3 = URLComponents(string: "http://swift.org/")
        XCTAssertEqual(c3?.percentEncodedPath, "/")

        let c4 = URLComponents(string: "http://swift.org/foo/bar")
        XCTAssertEqual(c4?.percentEncodedPath, "/foo/bar")

        let c5 = URLComponents(string: "http://swift.org:80/foo/bar")
        XCTAssertEqual(c5?.percentEncodedPath, "/foo/bar")

        let c6 = URLComponents(string: "http://swift.org:80/foo/b%20r")
        XCTAssertEqual(c6?.percentEncodedPath, "/foo/b%20r")
    }

}



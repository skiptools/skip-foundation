// Copyright 2023–2026 Skip
// This code is adapted from https://github.com/swiftlang/swift-corelibs-foundation/blob/main/Sources/Foundation/URL.swift which has the following license:

//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2014 - 2021 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

#if SKIP
public typealias NSURL = URL

public struct URL : Hashable, CustomStringConvertible, Codable, KotlinConverting<java.net.URI>, SwiftCustomBridged {
    public enum DirectoryHint: Hashable, Sendable {
        case isDirectory
        case notDirectory
        case checkFileSystem
        case inferFromPath
    }

    internal let platformValue: java.net.URI

    public let baseURL: URL?

    public init(platformValue: java.net.URI, isDirectory: Bool? = nil, baseURL: URL? = nil) {
        // A trailing slash is what makes a URL a directory (see hasDirectoryPath), so isDirectory adds or removes one
        if let isDirectory, !platformValue.isOpaque, let rawPath = platformValue.rawPath {
            let adjustedPath = isDirectory ? URL.addingTrailingSlash(rawPath) : URL.trimmingTrailingSlashes(rawPath)
            self.platformValue = adjustedPath == rawPath ? platformValue : URL.uri(platformValue, replacingRawPath: adjustedPath)
        } else {
            self.platformValue = platformValue
        }
        self.baseURL = baseURL
    }

    public init(_ url: URL) {
        self.platformValue = url.platformValue
        self.baseURL = url.baseURL
    }

    public static func currentDirectory() -> URL {
        URL(fileURLWithPath: System.getProperty("user.dir"), isDirectory: true)
    }

    public static var homeDirectory: URL {
        URL(fileURLWithPath: System.getProperty("user.home"), isDirectory: true)
    }

    public static var temporaryDirectory: URL {
        URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    }

    public static var cachesDirectory: URL {
        return URL(platformValue: ProcessInfo.processInfo.androidContext.getCacheDir().toURI(), isDirectory: true)
    }

    @available(*, unavailable)
    public static var applicationDirectory: URL {
        fatalError("applicationDirectory unimplemented in Skip")
    }

    @available(*, unavailable)
    public static var libraryDirectory: URL {
        fatalError("libraryDirectory unimplemented in Skip")
    }

    @available(*, unavailable)
    public static var userDirectory: URL {
        fatalError("desktopDirectory unimplemented in Skip")
    }

    public static var documentsDirectory: URL {
        return URL(platformValue: ProcessInfo.processInfo.androidContext.getFilesDir().toURI(), isDirectory: true)
    }

    @available(*, unavailable)
    public static var desktopDirectory: URL {
        fatalError("desktopDirectory unimplemented in Skip")
    }

    public static var applicationSupportDirectory: URL {
        return URL(platformValue: ProcessInfo.processInfo.androidContext.getFilesDir().toURI(), isDirectory: true)
    }

    @available(*, unavailable)
    public static var downloadsDirectory: URL {
        fatalError("downloadsDirectory unimplemented in Skip")
    }

    @available(*, unavailable)
    public static var moviesDirectory: URL {
        fatalError("moviesDirectory unimplemented in Skip")
    }

    @available(*, unavailable)
    public static var musicDirectory: URL {
        fatalError("musicDirectory unimplemented in Skip")
    }

    @available(*, unavailable)
    public static var picturesDirectory: URL {
        fatalError("picturesDirectory unimplemented in Skip")
    }

    @available(*, unavailable)
    public static var sharedPublicDirectory: URL {
        fatalError("sharedPublicDirectory unimplemented in Skip")
    }

    @available(*, unavailable)
    public static var trashDirectory: URL {
        fatalError("trashDirectory unimplemented in Skip")
    }

    public init?(string: String, relativeTo baseURL: URL? = nil) {
        guard let url = URL(string: string, encodingInvalidCharacters: true) else {
            return nil
        }
        self.platformValue = url.platformValue
        self.baseURL = baseURL
    }

    public init?(string: String, encodingInvalidCharacters: Bool) {
        do {
            self.platformValue = java.net.URI(string) // throws on malformed
        } catch {
            guard encodingInvalidCharacters else {
                return nil
            }
            // As of iOS 17, URLs are automatically encoded if needed. We're only doing the query and fragment
            let baseAndFragment = string.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
            let baseAndQuery = baseAndFragment[0].split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
            var encoded = baseAndQuery[0]
            if baseAndQuery.count > 1 {
                encoded += "?" + URL.encodingIfInvalid(baseAndQuery[1], prefix: "?")
            }
            if baseAndFragment.count > 1 {
                encoded += "#" + URL.encodingIfInvalid(baseAndFragment[1], prefix: "#")
            }
            do {
                self.platformValue = java.net.URI(encoded)
            } catch {
                return nil
            }
        }
        self.baseURL = nil
    }

    /// Percent-encode the given query or fragment if it contains invalid characters.
    ///
    /// Like Darwin, we leave a valid component alone, but encode all of an invalid one, including any `%`.
    private static func encodingIfInvalid(_ component: String, prefix: String) -> String {
        do {
            java.net.URI(prefix + component) // throws on malformed
            return component
        } catch {
            return component.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlQueryAllowed) ?? component
        }
    }

    public init(fileURLWithPath path: String, isDirectory: Bool? = nil, relativeTo base: URL? = nil) {
        // Foundation checks the file system when isDirectory is nil (.checkFileSystem);
        // Skip infers from the path instead, as the modern init(filePath:) does by default.
        self.init(filePath: path, directoryHint: isDirectory == true ? DirectoryHint.isDirectory : (isDirectory == false ? DirectoryHint.notDirectory : DirectoryHint.inferFromPath), relativeTo: base)
    }

    public init(filePath path: String, directoryHint: DirectoryHint = .inferFromPath, relativeTo base: URL? = nil) {
        // Like Foundation, an empty path refers to the base directory
        var filePath = path.isEmpty ? "./" : path
        switch directoryHint {
        case .isDirectory:
            filePath = URL.addingTrailingSlash(filePath)
        case .notDirectory:
            filePath = URL.trimmingTrailingSlashes(filePath)
        case .checkFileSystem, .inferFromPath:
            break
        }
        let isAbsolute = filePath.hasPrefix("/")
        // Like Foundation, an absolute path ignores the base, and a relative path with no base is relative to the current directory
        let baseURL: URL? = isAbsolute ? nil : (base ?? URL.currentDirectory())
        // Like Foundation, escape colons in the first segment of a relative path so they aren't parsed as a scheme
        let encodedPath = isAbsolute ? URL.percentEncodedPath(filePath) : URL.escapingColonsInFirstSegment(URL.percentEncodedPath(filePath))
        var uri = java.net.URI(isAbsolute ? "file://" + encodedPath : encodedPath)
        if directoryHint == .checkFileSystem && !encodedPath.hasSuffix("/") {
            let candidate = URL(platformValue: uri, baseURL: baseURL)
            if candidate.isFileURL && URL.isDirectoryOnFileSystem(candidate.path) {
                uri = URL.uri(uri, replacingRawPath: encodedPath + "/")
            }
        }
        self.platformValue = uri
        self.baseURL = baseURL
    }

    @available(*, unavailable)
    init(fileURLWithFileSystemRepresentation: Any, isDirectory: Bool, relativeTo: URL? = nil, unusedp: Nothing? = nil) {
        self.platformValue = java.net.URI("")
        self.baseURL = nil
    }

    @available(*, unavailable)
    public init(fileReferenceLiteralResourceName: String) {
        self.platformValue = java.net.URI("")
        self.baseURL = nil
    }

    @available(*, unavailable)
    init(resolvingBookmarkData: Data, options: Any? = nil, relativeTo: URL? = nil, bookmarkDataIsStale: inout Bool) {
        self.platformValue = java.net.URI("")
        self.baseURL = nil
    }

    @available(*, unavailable)
    init(resolvingAliasFileAt: URL, options: Any? = nil) throws {
        self.platformValue = java.net.URI("")
        self.baseURL = nil
    }

    @available(*, unavailable)
    init?(resource: URLResource) {
        self.platformValue = java.net.URI("")
        self.baseURL = nil
    }

    @available(*, unavailable)
    init(_ parseInput: Any, strategy: Any, unusedp: Nothing? = nil) {
        self.platformValue = java.net.URI("")
        self.baseURL = nil
    }

    @available(*, unavailable)
    public init?(dataRepresentation: Data, relativeTo: URL?, isAbsolute: Bool) {
        self.platformValue = java.net.URI("")
        self.baseURL = nil
    }

    public init(from decoder: Decoder) throws {
        let container = decoder.singleValueContainer()
        self = URL(string: container.decode(String.self))!
    }

    public func encode(to encoder: Encoder) throws {
        let container = encoder.singleValueContainer()
        container.encode(absoluteString)
    }

    public var description: String {
        guard let base = baseURL else {
            return relativeString
        }
        return "\(relativeString) -- \(base.description)"
    }

    /// Converts this URL to a `java.nio.file.Path`.
    public func toPath() -> java.nio.file.Path {
        return java.nio.file.Paths.get(absoluteURL.platformValue)
    }

    /// Converts this URL to a `android.net.Uri`.
    public func toAndroidUri() -> android.net.Uri {
        return android.net.Uri.parse(absoluteString)
    }

    public var host: String? {
        return absoluteURL.platformValue.host
    }

    public func host(percentEncoded: Bool = true) -> String? {
        return absoluteURL.platformValue.host
    }

    public var hasDirectoryPath: Bool {
        // Like Foundation, a URL is a directory if its path ends with a slash (or a "." or ".." segment)
        let path = absoluteURL.platformValue.rawPath ?? ""
        return path.hasSuffix("/") || path.hasSuffix("/.") || path.hasSuffix("/..") || path == "." || path == ".."
    }

    public var path: String {
        // Like Foundation, the legacy path omits any trailing slash; path(percentEncoded:) retains it
        return URL.trimmingTrailingSlashes(absoluteURL.platformValue.path ?? "")
    }

    public func path(percentEncoded: Bool = true) -> String {
        return (percentEncoded ? absoluteURL.platformValue.rawPath : absoluteURL.platformValue.path) ?? ""
    }

    public var port: Int? {
        let port = absoluteURL.platformValue.port
        return port == -1 ? nil : port
    }

    public var scheme: String? {
        return absoluteURL.platformValue.scheme
    }

    public var query: String? {
        return absoluteURL.platformValue.query
    }

    public func query(percentEncoded: Bool = true) -> String? {
        return percentEncoded ? absoluteURL.platformValue.rawQuery : absoluteURL.platformValue.query
    }

    @available(*, unavailable)
    public var user: String? {
        fatalError()
    }

    @available(*, unavailable)
    public func user(percentEncoded: Bool = true) -> String? {
        fatalError()
    }

    @available(*, unavailable)
    public var password: String? {
        fatalError()
    }

    @available(*, unavailable)
    public func password(percentEncoded: Bool = true) -> String? {
        fatalError()
    }

    public var fragment: String? {
        return absoluteURL.platformValue.fragment
    }

    public func fragment(percentEncoded: Bool = true) -> String? {
        return percentEncoded ? absoluteURL.platformValue.rawFragment : absoluteURL.platformValue.fragment
    }

    @available(*, unavailable)
    public var dataRepresentation: Data {
        fatalError()
    }

    public var standardized: URL {
        return URL(platformValue: toPath().normalize().toUri(), isDirectory: hasDirectoryPath)
    }

    public var absoluteString: String {
        return absoluteURL.platformValue.toString()
    }

    public var lastPathComponent: String {
        return pathComponents.last ?? ""
    }

    public var pathExtension: String {
        guard let lastPathComponent = pathComponents.last else {
            return ""
        }
        let parts = lastPathComponent.split(separator: ".")
        guard parts.count >= 2 else {
            return ""
        }
        return parts.last!
    }

    public var isFileURL: Bool {
        return scheme == "file"
    }

    public var pathComponents: [String] {
        let path = absoluteURL.platformValue.path ?? ""
        guard !path.isEmpty else {
            return []
        }
        var result = [String]()
        var start = path.startIndex
        if path.first == "/" {
            result.append("/")
            start = path.firstIndex { $0 != "/" } ?? path.endIndex
        }
        var end = start
        while end != path.endIndex {
            end = path[end...].firstIndex(of: "/") ?? path.endIndex
            if start != end {
                let subpath = String(path[start..<end])
                result.append(subpath)
            }
            start = path[end...].firstIndex { $0 != "/" } ?? path.endIndex
            end = start
        }
        // Mimic swift-foundation representing any number of multiple trailing slashes with "/"
        if path.count > 2 && path.hasSuffix("//") {
            result.append("/")
        }
        return result
    }

    public var relativePath: String {
        return URL.trimmingTrailingSlashes(platformValue.path ?? "")
    }

    public var relativeString: String {
        return platformValue.toString()
    }

    public var standardizedFileURL: URL {
        return isFileURL ? standardized : self
    }

    public mutating func standardize() {
        self = standardized
    }

    public var absoluteURL: URL {
        guard let baseURL = self.baseURL else {
            return self
        }
        let base = baseURL.absoluteURL.platformValue
        let resolved = base.resolve(platformValue)
        // java.net.URI.resolve renders an inherited empty authority as "file:/path"; keep Foundation's "file:///path"
        if platformValue.scheme == nil, URL.hasAuthorityMarker(base), !URL.hasAuthorityMarker(resolved), let rawPath = resolved.rawPath, rawPath.hasPrefix("/") {
            return URL(platformValue: URL.uri(resolved, replacingRawPath: rawPath, emptyAuthority: true))
        }
        return URL(platformValue: resolved)
    }

    public func appendingPathComponent(_ pathComponent: String) -> URL {
        // Foundation uses .checkFileSystem for file URLs here; Skip infers from the path, like appending(path:)
        return appending(path: pathComponent)
    }

    public func appendingPathComponent(_ pathComponent: String, isDirectory: Bool) -> URL {
        return appending(path: pathComponent, directoryHint: isDirectory ? .isDirectory : .notDirectory)
    }

    public func appending(path: String, directoryHint: DirectoryHint = .inferFromPath) -> URL {
        // For opaque URIs like Android's "jar:file:/app.apk!/path" or "mailto:a@b?subject=c", append to the scheme-specific part before any query
        let basePath = platformValue.isOpaque ? URL.opaquePath(platformValue) : (platformValue.rawPath ?? "")
        var encodedPath = URL.percentEncodedPath(directoryHint == .isDirectory ? URL.addingTrailingSlash(path) : path)
        if basePath.hasSuffix("/") && encodedPath.hasPrefix("/") {
            encodedPath = encodedPath.dropFirst()
        } else if !basePath.hasSuffix("/") && !encodedPath.hasPrefix("/") && (!basePath.isEmpty || platformValue.rawAuthority != nil) {
            encodedPath = "/" + encodedPath
        } else if basePath.isEmpty && platformValue.scheme == nil && platformValue.rawAuthority == nil && encodedPath != URL.escapingColonsInFirstSegment(encodedPath) {
            // Like Foundation, prefix "./" so the first segment isn't parsed as a scheme
            encodedPath = "./" + encodedPath
        }
        var newPath = basePath + encodedPath
        if directoryHint == .checkFileSystem && !newPath.hasSuffix("/") {
            let candidate = URL(platformValue: URL.uri(platformValue, replacingRawPath: newPath), baseURL: baseURL)
            if candidate.isFileURL && URL.isDirectoryOnFileSystem(candidate.path) {
                newPath += "/"
            }
        }
        return URL(platformValue: URL.uri(platformValue, replacingRawPath: newPath), baseURL: baseURL)
    }

    public mutating func append(path: String, directoryHint: DirectoryHint = .inferFromPath) {
        self = appending(path: path, directoryHint: directoryHint)
    }

    public mutating func appendPathComponent(_ pathComponent: String) {
        self = appendingPathComponent(pathComponent)
    }

    public mutating func appendPathComponent(_ pathComponent: String, isDirectory: Bool) {
        self = appendingPathComponent(pathComponent, isDirectory: isDirectory)
    }

    @available(*, unavailable)
    public func appendingPathComponent(_ pathComponent: String, conformingTo type: Any) -> URL {
        fatalError()
    }

    @available(*, unavailable)
    public mutating func appendPathComponent(_ pathComponent: String, conformingTo type: Any) {
        fatalError()
    }

    public func appendingPathExtension(_ pathExtension: String) -> URL {
        guard !pathExtension.isEmpty else {
            return self
        }
        guard var components = URLComponents(url: self, resolvingAgainstBaseURL: true) else {
            return self
        }
        var newPath = components.percentEncodedPath
        guard !newPath.isEmpty else {
            return self
        }
        var endsWithSlash = newPath.hasSuffix("/")
        while newPath.hasSuffix("/") {
            newPath = newPath.dropLast(1)
        }
        if newPath.isEmpty {
            newPath = components.percentEncodedPath
            endsWithSlash = false
        }
        newPath += ".\(pathExtension)"
        if endsWithSlash {
            newPath += "/"
        }
        components.percentEncodedPath = newPath
        return components.url(relativeTo: baseURL)!
    }

    public mutating func appendPathExtension(_ pathExtension: String) {
        self = appendingPathExtension(pathExtension)
    }

    @available(*, unavailable)
    public func appendingPathExtension(for type: Any, unusedp: Nothing? = nil) -> URL {
        fatalError()
    }

    @available(*, unavailable)
    public mutating func appendPathExtension(for type: Any, unusedp: Nothing? = nil) {
        fatalError()
    }

    public func deletingLastPathComponent() -> URL {
        guard var components = URLComponents(url: self, resolvingAgainstBaseURL: true) else {
            return self
        }
        var newPath = components.percentEncodedPath.deletingLastPathComponent
        if !newPath.isEmpty && newPath.last != "/" {
            newPath += "/"
        }
        components.percentEncodedPath = newPath
        return components.url(relativeTo: baseURL)!
    }

    public mutating func deleteLastPathComponent() {
        self = deletingLastPathComponent()
    }

    public func deletingPathExtension() -> URL {
        guard var components = URLComponents(url: self, resolvingAgainstBaseURL: true) else {
            return self
        }
        var newPath = components.percentEncodedPath
        guard newPath.count > 2 else {
            return self
        }
        let hasTrailingSlash = newPath.hasSuffix("/")
        let lastSlash = newPath.lastIndex(of: "/")
        let previousSlash = hasTrailingSlash ? (lastSlash != nil ? String(newPath[..<lastSlash!]).lastIndex(of: "/") : nil) : lastSlash
        guard !newPath.hasSuffix("."), let lastDot = newPath.lastIndex(of: "."), previousSlash == nil || lastDot > previousSlash! else {
            return self
        }
        newPath = String(newPath[..<lastDot])
        guard newPath != "/" else {
            return self
        }
        if hasTrailingSlash {
            newPath += "/"
        }
        components.percentEncodedPath = newPath
        return components.url(relativeTo: baseURL)!
    }

    public mutating func deletePathExtension() {
        self = deletingPathExtension()
    }

    public func resolvingSymlinksInPath() -> URL {
        guard isFileURL else {
            return self
        }
        let originalPath = toPath()
        //if !java.nio.file.Files.isSymbolicLink(originalPath) {
        //    return self // not a link
        //} else {
        //    let normalized = java.nio.file.Files.readSymbolicLink(originalPath).normalize()
        //    return URL(platformValue: normalized.toUri().toURL())
        //}
        do {
            // Path.toUri() adds a trailing slash to existing directories; Foundation keeps the original URL's directory hint
            return URL(platformValue: originalPath.toRealPath().toUri(), isDirectory: hasDirectoryPath)
        } catch {
            // this will fail if the file does not exist, but Foundation expects it to return the path itself
            return self
        }
    }

    public mutating func resolveSymlinksInPath() {
        self = resolvingSymlinksInPath()
    }

    public func checkResourceIsReachable() throws -> Bool {
        guard isFileURL else {
            // “This method is currently applicable only to URLs for file system resources. For other URL types, `false` is returned.”
            return false
        }
        // check whether the resource can be reached by opening and closing a connection
        absoluteURL.platformValue.toURL().openConnection().getInputStream().close()
        return true
    }

    @available(*, unavailable)
    public func resourceValues(forKeys: Set<URLResourceKey>) -> URLResourceValues {
        fatalError()
    }

    @available(*, unavailable)
    public func setResourceValues(_ values: URLResourceValues) {
        fatalError()
    }

    @available(*, unavailable)
    public func removeCachedResourceValue(forKey: URLResourceKey) {
        fatalError()
    }

    @available(*, unavailable)
    public func setTemporaryResourceValue(_ value: Any, forKey: URLResourceKey) {
        fatalError()
    }

    @available(*, unavailable)
    public mutating func removeAllCachedResourceValues() {
        fatalError()
    }

    @available(*, unavailable)
    public func bookmarkData(options: Any, includingResourceValuesForKeys: Set<URLResourceKey>?, relativeTo: URL?) -> Data {
        fatalError()
    }

    @available(*, unavailable)
    public static func bookmarkData(withContentsOf: URL) -> Data {
        fatalError()
    }

    @available(*, unavailable)
    public static func writeBookmarkData(_ data: Data, to: URL) {
        fatalError()
    }

    @available(*, unavailable)
    public var resourceBytes: Any {
        fatalError()
    }

    @available(*, unavailable)
    public var lines: Any {
        fatalError()
    }

    @available(*, unavailable)
    public func checkPromisedItemIsReachable() -> Bool {
        fatalError()
    }

    @available(*, unavailable)
    public func promisedItemResourceValues(forKeys: Set<URLResourceKey>) -> URLResourceValues {
        fatalError()
    }

    @available(*, unavailable)
    public func startAccessingSecurityScopedResource() -> Bool {
        fatalError()
    }

    @available(*, unavailable)
    public func stopAccessingSecurityScopedResource() {
        fatalError()
    }

    public override func kotlin(nocopy: Bool = false) -> java.net.URI {
        return absoluteURL.platformValue
    }

    private static func percentEncodedPath(_ path: String) -> String {
        return path.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlPathAllowed) ?? path
    }

    private static func addingTrailingSlash(_ path: String) -> String {
        return path.hasSuffix("/") ? path : path + "/"
    }

    private static func trimmingTrailingSlashes(_ path: String) -> String {
        var trimmed = path
        while trimmed.count > 1 && trimmed.hasSuffix("/") {
            trimmed = trimmed.dropLast()
        }
        return trimmed
    }

    /// Whether the URI was written with a "//" authority marker, even if the authority is empty, as in "file:///tmp".
    private static func hasAuthorityMarker(_ uri: java.net.URI) -> Bool {
        return uri.rawAuthority != nil || (uri.rawSchemeSpecificPart ?? "").hasPrefix("//")
    }

    /// Returns the URI with only its raw path replaced, preserving the original encoding of its other components.
    private static func uri(_ original: java.net.URI, replacingRawPath rawPath: String, emptyAuthority: Bool = false) -> java.net.URI {
        var string = ""
        if let scheme = original.scheme {
            string += scheme + ":"
        }
        if original.isOpaque {
            string += rawPath
            if let query = opaqueQuery(original) {
                string += "?" + query
            }
            if let fragment = original.rawFragment {
                string += "#" + fragment
            }
            return java.net.URI(string)
        }
        if let authority = original.rawAuthority {
            string += "//" + authority
        } else if emptyAuthority || hasAuthorityMarker(original) {
            string += "//"
        }
        string += rawPath
        if let query = original.rawQuery {
            string += "?" + query
        }
        if let fragment = original.rawFragment {
            string += "#" + fragment
        }
        return java.net.URI(string)
    }

    /// The part of an opaque URI's scheme-specific part before any query, like "a@b" in "mailto:a@b?subject=c"
    private static func opaquePath(_ uri: java.net.URI) -> String {
        let part = uri.rawSchemeSpecificPart ?? ""
        guard let queryIndex = part.firstIndex(of: "?") else {
            return part
        }
        return part.prefix(upTo: queryIndex)
    }

    /// The query in an opaque URI's scheme-specific part, like "subject=c" in "mailto:a@b?subject=c"
    private static func opaqueQuery(_ uri: java.net.URI) -> String? {
        let part = uri.rawSchemeSpecificPart ?? ""
        guard let queryIndex = part.firstIndex(of: "?") else {
            return nil
        }
        return part.suffix(from: queryIndex + 1)
    }

    private static func escapingColonsInFirstSegment(_ path: String) -> String {
        var escaped = ""
        var inFirstSegment = true
        for character in path {
            if character == "/" {
                inFirstSegment = false
            }
            escaped += inFirstSegment && character == ":" ? "%3A" : "\(character)"
        }
        return escaped
    }

    private static func isDirectoryOnFileSystem(_ path: String) -> Bool {
        do {
            // Like Foundation, don't follow a symbolic link in the last path component
            return java.nio.file.Files.isDirectory(java.nio.file.Paths.get(path), java.nio.file.LinkOption.NOFOLLOW_LINKS)
        } catch {
            return false // e.g., InvalidPathException for a path containing NUL
        }
    }
}

public struct URLResource: Hashable {
    public let bundle: Bundle
    public let name: String
    public let subdirectory: String?
    public let locale: Locale

    public init(name: String, subdirectory: String? = nil, locale: Locale = Locale.current, bundle: Bundle = Bundle.main) {
        self.bundle = bundle
        self.name = name
        self.subdirectory = subdirectory
        self.locale = locale
    }
}

public struct URLResourceKey : Hashable, Equatable, RawRepresentable {
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

public struct URLResourceValues {
    public var allValues: [URLResourceKey : Any]
}

#endif

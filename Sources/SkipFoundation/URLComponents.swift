// Copyright 2023–2026 Skip
#if SKIP

public struct URLComponents : Hashable, Equatable, Sendable {
    public init() {
    }

    public init?(url: URL, resolvingAgainstBaseURL resolve: Bool) {
        self.url = url
    }

    public init?(string: String) {
        self.init(string: string, encodingInvalidCharacters: true)
    }

    public init?(string: String, encodingInvalidCharacters: Bool) {
        guard let url = URL(string: string, encodingInvalidCharacters: encodingInvalidCharacters) else {
            return nil
        }
        self.url = url
    }

    public var url: URL? {
        get {
            guard let string = self.string else {
                return nil
            }
            return URL(string: string)
        }
        set {
            var jarURL: URL?
            if let absoluteString = newValue?.absoluteString, absoluteString.hasPrefix("jar:file:") {
                jarURL = URL(string: "jarfile" + absoluteString.dropFirst(8))
                self.scheme = "jar:file"
            } else {
                self.scheme = newValue?.scheme
            }
            let validURL = jarURL ?? newValue
            self.host = validURL?.host(percentEncoded: false)
            self.port = validURL?.port
            self.percentEncodedPath = validURL?.path(percentEncoded: true) ?? ""
            // `java.net.URI` permits some unencoded characters that Darwin does not, e.g. non-ASCII characters
            self.percentEncodedQuery = validURL?.query(percentEncoded: true)?.addingPercentEncoding(withAllowedCharacters: URLComponents.percentEncodedAllowed)
            self.percentEncodedFragment = validURL?.fragment(percentEncoded: true)?.addingPercentEncoding(withAllowedCharacters: URLComponents.percentEncodedAllowed)
        }
    }

    public func url(relativeTo base: URL?) -> URL? {
        guard let string = self.string else {
            return nil
        }
        return URL(string: string, relativeTo: base)
    }

    public var string: String? {
        get {
            var string = ""
            if let scheme {
                string += scheme + ":"
            }
            if let host {
                if scheme != nil {
                    string += "//"
                }
                string += host
                if let port {
                    string += ":\(port)"
                }
            }
            string += percentEncodedPath
            if let percentEncodedQuery {
                string += "?" + percentEncodedQuery
            }
            if let percentEncodedFragment {
                string += "#" + percentEncodedFragment
            }
            return string.isEmpty ? nil : string
        }
        set {
            if let newValue {
                self.url = URL(string: newValue)
            } else {
                self.url = nil
            }
        }
    }

    public var scheme: String? = nil
    public var host: String? = nil
    public var port: Int? = nil
    public var percentEncodedPath = ""
    // We store the encoded query and fragment because decoding is lossy: e.g. once decoded, we can't tell a `&`
    // or `=` in a query item's name or value from a delimiter
    public var percentEncodedQuery: String? = nil
    public var percentEncodedFragment: String? = nil

    /// The characters to leave alone when completing the encoding of an already-encoded query or fragment.
    private static let percentEncodedAllowed = CharacterSet.urlQueryAllowed.union(CharacterSet(charactersIn: "%"))
    /// The characters to leave alone in a query item's name and value. Like Darwin, this includes `+`.
    private static let queryItemAllowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&="))

    public var queryItems: [URLQueryItem]? {
        get {
            return percentEncodedQueryItems?.map { URLQueryItem(name: $0.name.removingPercentEncoding ?? $0.name, value: $0.value?.removingPercentEncoding) }
        }
        set {
            percentEncodedQueryItems = newValue?.map { URLQueryItem(name: $0.name.addingPercentEncoding(withAllowedCharacters: URLComponents.queryItemAllowed) ?? "", value: $0.value?.addingPercentEncoding(withAllowedCharacters: URLComponents.queryItemAllowed)) }
        }
    }

    @available(*, unavailable)
    public var user: String? {
        get {
            fatalError()
        }
        set {
        }
    }

    @available(*, unavailable)
    public var password: String? {
        get {
            fatalError()
        }
        set {
        }
    }

    public var query: String? {
        get {
            return percentEncodedQuery?.removingPercentEncoding
        }
        set {
            percentEncodedQuery = newValue?.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlQueryAllowed)
        }
    }

    @available(*, unavailable)
    public var percentEncodedUser: String? {
        get {
            fatalError()
        }
        set {
        }
    }

    @available(*, unavailable)
    public var percentEncodedPassword: String? {
        get {
            fatalError()
        }
        set {
        }
    }

    public var percentEncodedHost: String? {
        get {
            return host?.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlHostAllowed)
        }
        set {
            host = newValue?.removingPercentEncoding
        }
    }

    public var encodedHost: String? {
        get {
            return percentEncodedHost
        }
        set {
            percentEncodedHost = newValue
        }
    }

    public var path: String {
        get { percentEncodedPath.removingPercentEncoding ?? "" }
        set {
            percentEncodedPath = newValue.split(separator: "/", omittingEmptySubsequences: false)
                .map { $0.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlPathAllowed) ?? "" }
                .joined(separator: "/")
        }
    }

    public var fragment: String? {
        get {
            return percentEncodedFragment?.removingPercentEncoding
        }
        set {
            percentEncodedFragment = newValue?.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlFragmentAllowed)
        }
    }

    public var percentEncodedQueryItems: [URLQueryItem]? {
        get {
            guard let percentEncodedQuery else {
                return nil
            }
            guard !percentEncodedQuery.isEmpty else {
                return Array<URLQueryItem>()
            }
            return percentEncodedQuery.split(separator: "&", omittingEmptySubsequences: false).map { item in
                let nameAndValue = item.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                return URLQueryItem(name: nameAndValue[0], value: nameAndValue.count > 1 ? nameAndValue[1] : nil)
            }
        }
        set {
            percentEncodedQuery = newValue?.map { item in
                if let value = item.value {
                    return item.name + "=" + value
                } else {
                    return item.name
                }
            }.joined(separator: "&")
        }
    }

    @available(*, unavailable)
    public var rangeOfScheme: Range<Int>? {
        fatalError()
    }

    @available(*, unavailable)
    public var rangeOfUser: Range<Int>? {
        fatalError()
    }

    @available(*, unavailable)
    public var rangeOfPassword: Range<Int>? {
        fatalError()
    }

    @available(*, unavailable)
    public var rangeOfHost: Range<Int>? {
        fatalError()
    }

    @available(*, unavailable)
    public var rangeOfPort: Range<Int>? {
        fatalError()
    }

    @available(*, unavailable)
    public var rangeOfPath: Range<Int>? {
        fatalError()
    }

    @available(*, unavailable)
    public var rangeOfQuery: Range<Int>? {
        fatalError()
    }

    @available(*, unavailable)
    public var rangeOfFragment: Range<Int>? {
        fatalError()
    }
}

public struct URLQueryItem : Hashable, Equatable, Sendable {
    public var name: String
    public var value: String?
}

#endif

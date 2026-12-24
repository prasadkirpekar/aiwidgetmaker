import Foundation

// Open-Meteo: free, no key, rounded ~1km lat/lon, hourly cadence.
public struct OpenMeteoClient: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public static func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }

    public static func forecastURL(latitude: Double, longitude: Double) -> URL? {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        c?.queryItems = [
            URLQueryItem(name: "latitude", value: String(rounded(latitude))),
            URLQueryItem(name: "longitude", value: String(rounded(longitude))),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,wind_speed_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,uv_index"),
            URLQueryItem(name: "daily", value: "sunrise,sunset"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]
        return c?.url
    }

    public struct Forecast: Equatable, Sendable {
        public var temperatureC: Double?
        public var temperatureF: Double?
        public var windMph: Double?
        public var weatherCode: Int?
        public var conditionLabel: String
        public var precipProb: Double?
        public var uvIndex: Double?
        public var hourlyTempsF: [Double] = []
        public var hourlyLabels: [String] = []
        public var bestHourLabel: String?
        public var summaryLine: String {
            var parts: [String] = []
            if let t = temperatureF { parts.append("\(Int(t.rounded()))°F") }
            if !conditionLabel.isEmpty { parts.append(conditionLabel) }
            if let w = windMph { parts.append("Wind \(Int(w.rounded())) mph") }
            return parts.isEmpty ? "Open-Meteo" : parts.joined(separator: " · ")
        }

        public func asFields() -> [String: StateValue] {
            var out: [String: StateValue] = [
                "condition": .text(conditionLabel),
                "summaryLine": .text(summaryLine),
                "kicker": .text(summaryLine),
                "headline": .text(bestHourLabel ?? conditionLabel),
            ]
            if let tempF = temperatureF {
                out["tempF"] = .number(tempF.rounded())
                out["tempLabel"] = .text("\(Int(tempF.rounded()))°F")
            }
            if let tempC = temperatureC {
                out["tempC"] = .number(tempC.rounded())
                out["tempCLabel"] = .text("\(Int(tempC.rounded()))°C")
            }
            if let windMph {
                out["windMph"] = .number(windMph.rounded())
                out["windLabel"] = .text("\(Int(windMph.rounded())) mph")
            }
            if let precipProb {
                out["precipProb"] = .number(precipProb.rounded())
                out["precipLabel"] = .text("\(Int(precipProb.rounded()))% rain")
            }
            if let uvIndex {
                out["uvIndex"] = .number((uvIndex * 10).rounded() / 10)
            }
            if let bestHourLabel {
                out["bestHourLabel"] = .text(bestHourLabel)
            }
            if !hourlyTempsF.isEmpty {
                out["hourlyTemps"] = .series(hourlyTempsF)
            }
            if !hourlyLabels.isEmpty {
                out["hourlyLabels"] = .list(hourlyLabels)
            }
            return out
        }
    }

    public func fetch(latitude: Double, longitude: Double) async throws -> Forecast {
        guard let url = Self.forecastURL(latitude: latitude, longitude: longitude) else {
            throw MCPError.transport("Invalid Open-Meteo URL")
        }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw MCPError.httpStatus(http.statusCode)
        }
        return try Self.parse(data)
    }

    public func geocode(place: String) async throws -> (lat: Double, lon: Double, resolvedName: String) {
        let trimmed = place.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw MCPError.transport("Place name is empty")
        }
        var comps = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        comps?.queryItems = [
            URLQueryItem(name: "name", value: trimmed),
            URLQueryItem(name: "count", value: "1"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "format", value: "json"),
        ]
        guard let url = comps?.url else {
            throw MCPError.transport("Invalid geocoding URL")
        }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw MCPError.httpStatus(http.statusCode)
        }
        struct GeoResp: Decodable {
            struct Item: Decodable {
                var name: String?
                var country: String?
                var latitude: Double?
                var longitude: Double?
            }
            var results: [Item]?
        }
        let decoded = try JSONDecoder().decode(GeoResp.self, from: data)
        guard let first = decoded.results?.first,
              let lat = first.latitude,
              let lon = first.longitude else {
            throw MCPError.transport("Location '\(trimmed)' not found")
        }
        let resolved = [first.name, first.country].compactMap { $0 }.joined(separator: ", ")
        return (Self.rounded(lat), Self.rounded(lon), resolved.isEmpty ? trimmed : resolved)
    }

    public func fetch(place: String) async throws -> Forecast {
        let geo = try await geocode(place: place)
        return try await fetch(latitude: geo.lat, longitude: geo.lon)
    }

    public static func parse(_ data: Data) throws -> Forecast {
        struct Resp: Decodable {
            struct Current: Decodable { var temperature_2m: Double?; var wind_speed_10m: Double?; var weather_code: Int? }
            struct Hourly: Decodable {
                var time: [String]?
                var temperature_2m: [Double?]?
                var precipitation_probability: [Double?]?
                var uv_index: [Double?]?
            }
            var current: Current?
            var hourly: Hourly?
        }
        let r = try JSONDecoder().decode(Resp.self, from: data)
        var best: String?
        if let times = r.hourly?.time, let probs = r.hourly?.precipitation_probability {
            var bestIdx: Int?
            for (i, p) in probs.enumerated() {
                let v = p ?? 100
                if times.indices.contains(i), v <= 20 { bestIdx = i; break }
            }
            if let i = bestIdx, times.indices.contains(i) {
                let raw = times[i]
                best = "Best window: " + String(raw.suffix(5))
            }
        }
        let tempC = r.current?.temperature_2m
        let tempF = tempC.map { $0 * 9 / 5 + 32 }
        let wind = r.current?.wind_speed_10m.map { $0 * 2.237 }
        let code = r.current?.weather_code
        let precip = r.hourly?.precipitation_probability?.first ?? nil
        let uv = r.hourly?.uv_index?.first ?? nil
        let tempsF = Array((r.hourly?.temperature_2m ?? []).prefix(8).compactMap { $0.map { ($0 * 9 / 5 + 32).rounded() } })
        let labels = Array((r.hourly?.time ?? []).prefix(8).map { String($0.suffix(5).prefix(2)) })
        return Forecast(
            temperatureC: tempC,
            temperatureF: tempF,
            windMph: wind,
            weatherCode: code,
            conditionLabel: describeWeatherCode(code),
            precipProb: precip,
            uvIndex: uv,
            hourlyTempsF: tempsF,
            hourlyLabels: labels,
            bestHourLabel: best
        )
    }

    private static func describeWeatherCode(_ code: Int?) -> String {
        switch code ?? -1 {
        case 0: return "Clear"
        case 1, 2: return "Partly Cloudy"
        case 3: return "Overcast"
        case 45, 48: return "Foggy"
        case 51, 53, 55: return "Drizzle"
        case 61, 63, 65: return "Rain"
        case 71, 73, 75: return "Snow"
        case 80, 81, 82: return "Showers"
        case 95, 96, 99: return "Storms"
        default: return "Fair"
        }
    }
}

public struct RESTTokenClient: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public static let allowedMethods: Set<String> = ["GET", "POST", "PUT", "PATCH", "DELETE"]

    /// Builds an HTTPS URLRequest with optional HTTP method, multiple query params, JSON body, and Keychain auth. Supports:
    /// - `""` / `"Authorization: Bearer"` / `"Bearer"` -> `Authorization: Bearer <token>`
    /// - `"Header: Scheme"` -> `<Header>: <Scheme> <token>`
    /// - `"Header"` -> `<Header>: <token>`
    /// - `"query:<paramName>"` (case-insensitive) -> appends `<paramName>=<token>` via URLComponents in-memory (legacy compatibility)
    public static func buildRequest(
        urlString: String,
        authHeader: String,
        token: String?,
        httpMethod: String = "GET",
        queryParams: [RESTQueryParam] = [],
        requestBody: String? = nil
    ) throws -> URLRequest {
        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let initialURL = URL(string: trimmedURL),
              initialURL.scheme?.lowercased() == "https",
              initialURL.host?.isEmpty == false else {
            throw MCPError.transport("Endpoint URL must start with https://")
        }

        var finalURL = initialURL
        let trimmedAuth = authHeader.trimmingCharacters(in: .whitespacesAndNewlines)
        let isQueryAuth = trimmedAuth.lowercased().hasPrefix("query:")

        let validParams = queryParams.compactMap { p -> (name: String, value: String)? in
            let name = p.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            return (name, p.value)
        }

        if !validParams.isEmpty || (isQueryAuth && token?.isEmpty == false) {
            if var comps = URLComponents(url: initialURL, resolvingAgainstBaseURL: false) {
                var items = comps.queryItems ?? []
                for param in validParams {
                    items.removeAll { $0.name == param.name }
                    items.append(URLQueryItem(name: param.name, value: param.value))
                }
                if isQueryAuth, let token, !token.isEmpty {
                    let paramName = String(trimmedAuth.dropFirst("query:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !paramName.isEmpty {
                        items.removeAll { $0.name == paramName }
                        items.append(URLQueryItem(name: paramName, value: token))
                    }
                }
                comps.queryItems = items.isEmpty ? nil : items
                if let built = comps.url {
                    finalURL = built
                }
            }
        }

        let normalizedMethod = httpMethod.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let method = allowedMethods.contains(normalizedMethod) ? normalizedMethod : "GET"

        var req = URLRequest(url: finalURL, timeoutInterval: 8)
        req.httpMethod = method
        req.setValue("application/json, application/rss+xml, application/atom+xml, application/xml, text/xml;q=0.9, */*;q=0.8", forHTTPHeaderField: "Accept")
        if method != "GET", let body = requestBody?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty {
            req.httpBody = Data(body.utf8)
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if !isQueryAuth, let token, !token.isEmpty {
            if trimmedAuth.isEmpty || trimmedAuth.lowercased() == "authorization: bearer" || trimmedAuth.lowercased() == "bearer" {
                req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            } else if trimmedAuth.contains(":") {
                let parts = trimmedAuth.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                let field = parts[0].isEmpty ? "Authorization" : String(parts[0])
                let scheme = parts.count > 1 ? String(parts[1]) : ""
                let value = scheme.isEmpty ? token : "\(scheme) \(token)"
                req.setValue(value, forHTTPHeaderField: field)
            } else {
                req.setValue(token, forHTTPHeaderField: trimmedAuth)
            }
        }
        return req
    }

    public func fetchData(
        urlString: String,
        authHeader: String,
        token: String?,
        httpMethod: String = "GET",
        queryParams: [RESTQueryParam] = [],
        requestBody: String? = nil
    ) async throws -> (status: Int, data: Data) {
        let req = try Self.buildRequest(
            urlString: urlString,
            authHeader: authHeader,
            token: token,
            httpMethod: httpMethod,
            queryParams: queryParams,
            requestBody: requestBody
        )
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        return (status, data)
    }

    public func fetchText(
        urlString: String,
        authHeader: String,
        token: String?,
        httpMethod: String = "GET",
        queryParams: [RESTQueryParam] = [],
        requestBody: String? = nil
    ) async throws -> (status: Int, text: String) {
        let (status, data) = try await fetchData(
            urlString: urlString,
            authHeader: authHeader,
            token: token,
            httpMethod: httpMethod,
            queryParams: queryParams,
            requestBody: requestBody
        )
        let text = String(data: data, encoding: .utf8) ?? ""
        return (status, String(text.prefix(4000)))
    }
}

import Foundation

// LLD §1 — Open-Meteo: free, no key, rounded ~1km lat/lon, hourly cadence.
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

        public func apply(to snapshot: inout WidgetSnapshot) {
            if let tempF = temperatureF {
                snapshot.numbers["tempF"] = tempF.rounded()
                snapshot.strings["tempLabel"] = "\(Int(tempF.rounded()))°F"
            }
            if let tempC = temperatureC {
                snapshot.numbers["tempC"] = tempC.rounded()
                snapshot.strings["tempCLabel"] = "\(Int(tempC.rounded()))°C"
            }
            if let windMph {
                snapshot.numbers["windMph"] = windMph.rounded()
                snapshot.strings["windLabel"] = "\(Int(windMph.rounded())) mph"
            }
            if let precipProb {
                snapshot.numbers["precipProb"] = precipProb.rounded()
                snapshot.strings["precipLabel"] = "\(Int(precipProb.rounded()))% rain"
            }
            if let uvIndex {
                snapshot.numbers["uvIndex"] = (uvIndex * 10).rounded() / 10
            }
            snapshot.strings["condition"] = conditionLabel
            snapshot.strings["summaryLine"] = summaryLine
            snapshot.strings["kicker"] = summaryLine
            if let bestHourLabel {
                snapshot.strings["bestHourLabel"] = bestHourLabel
                snapshot.strings["headline"] = bestHourLabel
            } else if snapshot.strings["headline"] == nil {
                snapshot.strings["headline"] = conditionLabel
            }
            if !hourlyTempsF.isEmpty { snapshot.numberArrays["hourlyTemps"] = hourlyTempsF }
            if !hourlyLabels.isEmpty { snapshot.stringArrays["hourlyLabels"] = hourlyLabels }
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

// LLD §6.5 REST PAT / RSS fetcher — generic read-only HTTPS GET with optional Keychain token.
public struct RESTTokenClient: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func fetchData(urlString: String, authHeader: String, token: String?) async throws -> (status: Int, data: Data) {
        guard let url = URL(string: urlString) else { throw MCPError.transport("Invalid URL") }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.httpMethod = "GET"
        req.setValue("application/json, application/rss+xml, application/atom+xml, application/xml, text/xml;q=0.9, */*;q=0.8", forHTTPHeaderField: "Accept")
        if let token, !token.isEmpty {
            let trimmedAuth = authHeader.trimmingCharacters(in: .whitespacesAndNewlines)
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
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        return (status, data)
    }

    public func fetchText(urlString: String, authHeader: String, token: String?) async throws -> (status: Int, text: String) {
        let (status, data) = try await fetchData(urlString: urlString, authHeader: authHeader, token: token)
        let text = String(data: data, encoding: .utf8) ?? ""
        return (status, String(text.prefix(4000)))
    }
}

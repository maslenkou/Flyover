import MapKit
import CoreLocation

struct Airport: Decodable {
    let iata_code: String?
    let icao_code: String
    let municipality: String?
    var latitude, longitude: Double?

    func distance(from position: CLLocation) -> Double? {
        guard let latitude, let longitude else { return nil }
        return position.distance(from: CLLocation(latitude: latitude, longitude: longitude))
    }

    var code: String { iata_code ?? icao_code }

    var city: String {
        switch code {
        case "IST", "SAW", "LTFM", "LTFJ": return "Istanbul"
        case "JFK", "LGA": return "New York"
        case "LHR", "LGW", "STN", "LTN", "LCY": return "London"
        case "CDG", "ORY": return "Paris"
        case "FCO", "CIA": return "Rome"
        case "MXP", "LIN": return "Milan"
        default:
            return municipality?.split(separator: ",").first?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
    }
}

struct Route: Decodable {
    struct Airline: Decodable { let name: String }
    let airline: Airline?
    let origin, destination: Airport
}

enum AirlineDirectory {
    // Virtual Radar Server standing-data, airlines/schema-01 (CC0).
    static let names: [String: String] = {
        guard let url = Bundle.main.url(forResource: "Airlines", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }()

    static func name(for callsign: String) -> String? {
        guard callsign.range(of: "^[A-Z]{3}[0-9]", options: .regularExpression) != nil else { return nil }
        return names[String(callsign.prefix(3))]
    }
}

struct StandingRoute: Decodable {
    struct Stop: Decodable {
        let icao: String
        let iata, location: String?
        let lat, lon: Double?

        var airport: Airport {
            Airport(iata_code: iata, icao_code: icao, municipality: location, latitude: lat, longitude: lon)
        }
    }

    let callsign: String
    let airline_code: String?
    let _airports: [Stop]

    var route: Route? {
        guard _airports.count == 2 else { return nil }
        let name = airline_code.flatMap { AirlineDirectory.names[$0.uppercased()] }
        return Route(airline: name.map(Route.Airline.init), origin: _airports[0].airport, destination: _airports[1].airport)
    }
}

enum AircraftMarker: String, Codable {
    case airliner = "Plane"
    case helicopter = "Helicopter"
    case military = "Military"
    case light = "Light-aircraft"

    // Type codes cover common aircraft that don't broadcast an emitter category.
    static func select(type: String?, category: String?, flags: Int) -> Self {
        let code = type?.uppercased() ?? ""
        switch code {
        case "R22", "R44", "R66", "EC20", "EC25", "EC30", "EC35", "EC45", "EC55",
             "AS50", "AS55", "AS65", "AS32", "B06", "B407", "B412", "B429", "B505",
             "A109", "A119", "A139", "A169", "A189", "S76", "S92", "H60", "H64",
             "H47", "H53", "UH1", "NH90", "MI8", "MI17", "MI24", "W3", "MD52":
            return .helicopter
        default: break
        }
        // Keep rotorcraft recognizable even when the military flag is set.
        if category == "A7" { return .helicopter }
        if flags & 1 != 0 { return .military }
        switch code {
        case "F14", "F15", "F16", "F18", "F22", "F35", "EUFI", "RFAL", "SB39",
             "A10", "C130", "C17", "A400", "B52", "SU27", "SU30", "MG29":
            return .military
        case "P208", "P06T", "P200", "C150", "C152", "C162", "C172", "C177",
             "C180", "C182", "C185", "C206", "C210", "PA18", "PA28", "P28A",
             "P28B", "P28R", "P28T", "PA32", "PA34", "DA20", "DA40", "DA42",
             "DA62", "SR20", "SR22", "BE36", "BE58", "M20P", "RV7", "RV8":
            return .light
        default:
            return category == "A1" ? .light : .airliner
        }
    }
}

struct Aircraft: Decodable {
    let marker: AircraftMarker
    let flight, r, t, hex: String?
    let lat, lon, track, seen_pos: Double?
    let alt_baro: Double?
    let verticalRate: Double?
    var callsign: String { flight?.trimmingCharacters(in: .whitespaces) ?? "" }

    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: Keys.self)
        let category = try? data.decode(String.self, forKey: .category)
        let flags = (try? data.decode(Int.self, forKey: .dbFlags)) ?? 0
        hex = try? data.decode(String.self, forKey: .hex)
        flight = try? data.decode(String.self, forKey: .flight)
        r = try? data.decode(String.self, forKey: .r)
        t = try? data.decode(String.self, forKey: .t)
        marker = AircraftMarker.select(type: t, category: category, flags: flags)
        lat = try? data.decode(Double.self, forKey: .lat)
        lon = try? data.decode(Double.self, forKey: .lon)
        track = try? data.decode(Double.self, forKey: .track)
        seen_pos = try? data.decode(Double.self, forKey: .seen_pos)
        verticalRate = (try? data.decode(Double.self, forKey: .baro_rate))
            ?? (try? data.decode(Double.self, forKey: .geom_rate))
        alt_baro = try? data.decode(Double.self, forKey: .alt_baro)
    }
    enum Keys: CodingKey { case category, dbFlags, flight, r, t, hex, lat, lon, track, seen_pos, alt_baro, baro_rate, geom_rate }
}

enum FlightPhase: String, Codable {
    case departure = "airplane.departure"
    case arrival = "airplane.arrival"
    case airborne = "airplane"

    static func infer(rate: Double?, position: CLLocation, route: Route?) -> FlightPhase {
        guard let rate, abs(rate) >= 300, let route else { return .airborne }
        // Limit the estimate to the terminal area to ignore cruise altitude changes.
        let airport = rate > 0 ? route.origin : route.destination
        guard let distance = airport.distance(from: position), distance <= 80_000 else {
            return .airborne
        }
        return rate > 0 ? .departure : .arrival
    }
}

struct Reading: Codable {
    var phase: FlightPhase = .airborne
    var date = Date()
    var message: String?
    var approximate = false
    var airline = ""
    var callsign = ""
    var from = ""
    var to = ""
    var origin = ""
    var destination = ""
    var distance = ""
    var altitude = ""
    var heading: Double?
    var mapData: Data?
    var map: NSImage? { mapData.flatMap { NSImage(data: $0) } }

    private static var snapshotURL: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "FlyoverGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("LatestFlight.plist")
    }

    func share() throws {
        guard message == nil, let url = Self.snapshotURL else { return }
        let data = try PropertyListEncoder().encode(self)
        try data.write(to: url, options: .atomic)
    }

    static func latest() -> Reading? {
        guard let url = snapshotURL, let data = try? Data(contentsOf: url),
              let flight = try? PropertyListDecoder().decode(Self.self, from: data),
              (0...3600).contains(-flight.date.timeIntervalSinceNow) else { return nil }
        return flight
    }
    var aircraftID: String?
    var marker: AircraftMarker = .airliner

    var trackingURL: URL? {
        guard let aircraftID, aircraftID.range(of: "^~?[0-9a-fA-F]{6}$", options: .regularExpression) != nil else {
            return nil
        }
        return URL(string: "https://adsb.lol/?icao=" + aircraftID.lowercased())
    }

    static let example = Reading(airline: "Emirates", callsign: "UAE69R", from: "DXB", to: "JFK",
        origin: "Dubai", destination: "New York", distance: "2 km NE", altitude: "36,025 ft", heading: 340)

    static func bearing(_ start: CLLocationCoordinate2D, _ end: CLLocationCoordinate2D) -> String {
        let radians = Double.pi / 180
        let a = start.latitude * radians
        let b = end.latitude * radians
        let delta = (end.longitude - start.longitude) * radians
        let angle = atan2(sin(delta) * cos(b), cos(a) * sin(b) - sin(a) * cos(b) * cos(delta))
        return ["N","NE","E","SE","S","SW","W","NW"][(Int((angle * 4 / .pi).rounded()) + 8) % 8]
    }

    static func get<T: Decodable>(_ url: URL) async throws -> T {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    static func route(for code: String) async -> Route? {
        struct Lookup: Decodable {
            struct Result: Decodable { let flightroute: Route }
            let response: Result
        }
        guard code.range(of: "^[A-Z0-9]{3,10}$", options: .regularExpression) != nil,
              let url = URL(string: "https://api.adsbdb.com/v0/callsign/" + code) else { return nil }
        let lookup: Lookup? = try? await get(url)
        if let route = lookup?.response.flightroute { return route }
        let base = "https://vrs-standing-data.adsb.lol/routes/"
        guard let backup = URL(string: base + String(code.prefix(2)) + "/" + code + ".json") else { return nil }
        let record: StandingRoute? = try? await get(backup)
        guard record?.callsign == code else { return nil }
        return record?.route
    }

    static func mapMetersPerPoint(distance: CLLocationDistance) -> Double {
        let localWidth = min(25_000, 11_000 + max(0, distance - 5_000) * 2.8)
        let regionalWidth = max(0, min(distance, 50_000) - 10_000) * 3
        return (localWidth + regionalWidth) / 344
    }

    static func background(_ position: CLLocationCoordinate2D, distance: CLLocationDistance) async -> NSImage? {
        let options = MKMapSnapshotter.Options()
        let scale = MKMapPointsPerMeterAtLatitude(position.latitude) * mapMetersPerPoint(distance: distance)
        let point = MKMapPoint(position)
        options.mapRect = MKMapRect(x: point.x - 276 * scale, y: point.y - 84 * scale,
                                    width: 344 * scale, height: 164 * scale)
        options.size = CGSize(width: 344, height: 164)
        options.appearance = NSAppearance(named: .aqua)
        let configuration = MKStandardMapConfiguration(emphasisStyle: .default)
        configuration.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = configuration
        return try? await MKMapSnapshotter(options: options).start().image
    }

    static func load(at location: CLLocation) async -> Reading {
        struct Feed: Decodable { let ac: [Aircraft] }
        let center = location.coordinate
        let path = String(format: "%.2f/lon/%.2f", locale: Locale(identifier: "en_US_POSIX"),
                          center.latitude, center.longitude)
        let url = URL(string: "https://api.adsb.lol/v2/lat/" + path + "/dist/30")!
        guard let feed: Feed = try? await get(url) else {
            return Reading(message: "Flight feed unavailable")
        }
        let candidates = feed.ac.compactMap { aircraft -> (Aircraft, CLLocation, Double)? in
            guard let lat = aircraft.lat, let lon = aircraft.lon, aircraft.alt_baro != nil,
                  (aircraft.seen_pos ?? 0) < 60 else { return nil }
            let position = CLLocation(latitude: lat, longitude: lon)
            return (aircraft, position, position.distance(from: location))
        }
        guard let (plane, position, meters) = candidates.min(by: { $0.2 < $1.2 }) else {
            return Reading(message: "No aircraft nearby")
        }
        let observed = Date().addingTimeInterval(-(plane.seen_pos ?? 0))
        async let snapshot = background(position.coordinate, distance: meters)
        let match = await route(for: plane.callsign)
        let distance = meters < 500 ? "<1 km" : "\(Int((meters / 1000).rounded())) km"
        let approximate = location.horizontalAccuracy > 3000 || abs(location.timestamp.timeIntervalSinceNow) >= 300
        let phase = FlightPhase.infer(rate: plane.verticalRate, position: position, route: match)
        let operatorName = match?.airline?.name ?? AirlineDirectory.name(for: plane.callsign)
        return await Reading(phase: phase, date: observed, approximate: approximate, airline: operatorName ?? plane.t ?? "Aircraft",
            callsign: plane.callsign.isEmpty ? plane.r ?? "Unknown" : plane.callsign,
            from: match?.origin.code ?? "", to: match?.destination.code ?? "",
            origin: match?.origin.city ?? "", destination: match?.destination.city ?? "",
            distance: (approximate ? "≈" : "") + distance + " " + bearing(center, position.coordinate),
            altitude: Int(plane.alt_baro ?? 0).formatted() + " ft", heading: plane.track, mapData: snapshot?.tiffRepresentation, aircraftID: plane.hex, marker: plane.marker)
    }
}

@MainActor
final class Locator: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var pending: CheckedContinuation<CLLocation, Error>?
    private var timeout: Task<Void, Never>?
    private var updating = false
    private var fallback: CLLocation?
    private var lastError: Error?

    enum Failure: LocalizedError {
        case permission, restricted, timeout, widget
        var errorDescription: String? {
            switch self {
            case .permission: return "Allow Flyover in Location Services"
            case .restricted: return "Location access is restricted"
            case .timeout: return "Location timed out. Try again."
            case .widget: return "Allow location for the Flyover widget"
            }
        }
    }

    static func usable(_ location: CLLocation) -> Bool {
        location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= 3000 &&
            abs(location.timestamp.timeIntervalSinceNow) < 300
    }

    static func acceptableFallback(_ location: CLLocation) -> Bool {
        location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= 10000 &&
            abs(location.timestamp.timeIntervalSinceNow) < 3600
    }

    private func consider(_ location: CLLocation) {
        if Self.usable(location) {
            finish(.success(location))
        } else if Self.acceptableFallback(location) {
            fallback = location
        }
    }

    func locate(prompt: Bool) async throws -> CLLocation {
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        return try await withCheckedThrowingContinuation { continuation in
            pending = continuation
            manager.delegate = self
            timeout = Task {
                do { try await Task.sleep(for: .seconds(prompt ? 15 : 10)) }
                catch { return }
                if manager.authorizationStatus == .authorizedAlways, let fallback {
                    finish(.success(fallback))
                } else {
                    if !prompt && !manager.isAuthorizedForWidgetUpdates {
                        finish(.failure(Failure.widget))
                    } else {
                        finish(.failure(lastError ?? Failure.timeout))
                    }
                }
            }
            if manager.authorizationStatus == .notDetermined {
                if prompt { manager.requestWhenInUseAuthorization() }
                else if manager.isAuthorizedForWidgetUpdates { manager.startUpdatingLocation() }
            } else {
                locationManagerDidChangeAuthorization(manager)
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pending != nil else { return }
        switch manager.authorizationStatus {
        case .denied: finish(.failure(Failure.permission))
        case .restricted: finish(.failure(Failure.restricted))
        case .notDetermined: break
        default:
            guard !updating else { return }
            if let cached = manager.location { consider(cached) }
            guard pending != nil else { return }
            updating = true
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for location in locations.reversed() where pending != nil {
            consider(location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if let code = (error as? CLError)?.code, code == .locationUnknown || code == .network {
            lastError = error
            return
        }
        finish(.failure(error))
    }

    private func finish(_ result: Result<CLLocation, Error>) {
        guard let continuation = pending else { return }
        pending = nil
        timeout?.cancel()
        manager.stopUpdatingLocation()
        manager.delegate = nil
        continuation.resume(with: result)
    }
}

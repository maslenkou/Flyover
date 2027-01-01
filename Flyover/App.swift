import SwiftUI
import WidgetKit
import CoreLocation
import OSLog

@main
struct Flyover: App {
    var body: some Scene {
        Window("Flyover", id: "main") { Setup() }.windowResizability(.contentSize)
    }
}

struct Setup: View {
    @State private var flight: Reading?
    @State private var busy = false
    var body: some View {
        VStack(spacing: 16) {
            FlightCard(flight: flight ?? .example).frame(width: 344, height: 164)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            if let flight, flight.message == nil {
                if flight.approximate { Text("Using an approximate or recent location").font(.caption) }
                Text("Last seen \(flight.date, style: .time)")
            } else if flight == nil {
                Text("Example flight").foregroundStyle(.secondary)
            }
            Button(busy ? "Looking for aircraft…" : flight == nil ? "Use My Location" : "Refresh") {
                Task { await refresh() }
            }.disabled(busy).buttonStyle(.borderedProminent)
            Text("Control-click your desktop, choose Edit Widgets, then add Flyover and allow widget location access.")
            Text("Rounded coordinates go to ADSB.lol. Callsigns go to ADSBdb for route estimates. Maps by Apple.")
                .font(.caption).foregroundStyle(.secondary)
        }.multilineTextAlignment(.center).frame(width: 344).padding(24)
        .task {
            if CLLocationManager().authorizationStatus == .authorizedAlways {
                await refresh()
            }
        }
    }

    @MainActor
    private func refresh() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let log = Logger(subsystem: "com.ruslanmaslenkou.Flyover", category: "Refresh")
        do {
            let location = try await Locator().locate(prompt: true)
            log.notice("Location obtained")
            flight = await Reading.load(at: location)
            log.notice("Flight data available: \(flight?.message == nil, privacy: .public)")
            do {
                try flight?.share()
            } catch {
                log.error("Widget snapshot write failed: \(error.localizedDescription, privacy: .public)")
            }
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            log.error("Location lookup failed: \(error.localizedDescription, privacy: .public)")
            flight = Reading(message: error.localizedDescription)
        }
    }
}

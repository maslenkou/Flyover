import SwiftUI
import WidgetKit
import CoreLocation
import OSLog

@main
struct Flyover: App {
    var body: some Scene {
        Window("Flyover", id: "main") { Setup() }
            .windowResizability(.contentSize)
            .windowToolbarStyle(.unifiedCompact)
    }
}

struct Setup: View {
    @State private var flight: Reading?
    @State private var busy = false
    @State private var family: WidgetFamily = .systemMedium
    @State private var selected = 0
    @State private var issue: String?
    @State private var needsSettings = false
    @State private var showingHelp = false
    @State private var showingPrivacy = false
    @Environment(\.controlActiveState) private var active

    private var preview: Reading {
        var entry = flight ?? .example
        entry.selectedIndex = selected
        return entry
    }

    private var current: Reading? {
        guard family == .systemLarge, selected > 0, let nearby = flight?.nearby,
              nearby.indices.contains(selected - 1) else { return flight }
        return nearby[selected - 1]
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Widget size", selection: $family) {
                Text("Small").tag(WidgetFamily.systemSmall)
                Text("Medium").tag(WidgetFamily.systemMedium)
                Text("Large").tag(WidgetFamily.systemLarge)
            }
            .labelsHidden().pickerStyle(.segmented).frame(width: 248)
            .padding(.top, 16)

            FlightCard(flight: preview, family: family, onSelect: { selected = $0 })
                .frame(width: family == .systemSmall ? 164 : 344,
                       height: family == .systemLarge ? 344 : 164)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .contentShape(Rectangle())
                .shadow(color: .black.opacity(0.13), radius: 10, y: 4)
                .padding(.top, 20)

            HStack(spacing: 6) {
                if busy {
                    ProgressView().controlSize(.small)
                    Text("Finding nearby aircraft…")
                } else if let flight = current {
                    Image(systemName: "clock")
                    Text("Last seen \(flight.date, style: .time)")
                    if flight.approximate { Text("· Approximate location") }
                } else {
                    Text("Example flight")
                }
            }
            .font(.subheadline).foregroundStyle(.secondary)
            .frame(height: 20).padding(.top, 10).padding(.bottom, 16)

            Divider()
            if let issue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24).padding(.top, 16)
            }
            if flight == nil && issue == nil {
                Text("Use your location to see the closest aircraft and its route.")
                    .lineLimit(2, reservesSpace: true)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                    .frame(width: 290).padding(.top, 16)
            }
            HStack {
                Button { showingHelp = true } label: {
                    Label("Add Widget", systemImage: "plus.rectangle.on.rectangle")
                }
                .buttonStyle(.borderless)
                .popover(isPresented: $showingHelp) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Add Flyover to your desktop").font(.headline)
                        Text("1. Control-click the desktop and choose **Edit Widgets**.")
                        Text("2. Search for **Flyover** and drag your preferred size to the desktop.")
                        Text("3. Allow location access when prompted.")
                    }.frame(width: 264, alignment: .leading).padding(20)
                }
                Spacer()
                if needsSettings {
                    Link("Location Settings", destination: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
                } else if issue != nil || flight == nil {
                    Button(issue == nil ? "Use My Location" : "Try Again") {
                        Task { await refresh() }
                    }.buttonStyle(.borderedProminent).disabled(busy)
                } else if let url = current?.trackingURL {
                    Link(destination: url) {
                        Label("Track Flight", systemImage: "arrow.up.right.square")
                    }
                }
            }.frame(minHeight: 28).padding(.horizontal, 24).padding(.vertical, 14)
        }
        .frame(width: 392)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { Task { await refresh() } } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r").disabled(busy || needsSettings).help("Refresh nearby flights")
                Button { showingPrivacy = true } label: {
                    Label("Data and Privacy", systemImage: "info.circle")
                }
                .help("Data and privacy")
                .popover(isPresented: $showingPrivacy) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Data and privacy").font(.headline)
                        Text("Flyover sends rounded coordinates and aircraft callsigns to [ADSB.lol](https://adsb.lol/) to find nearby flights and look up routes.")
                        Text("Flight positions © ADSB.lol contributors ([ODbL](https://opendatacommons.org/licenses/odbl/1-0/)). Routes and airlines from [Virtual Radar Server](https://github.com/vradarserver/standing-data) (CC0). Maps by Apple.")
                        Link("Privacy policy", destination: URL(string: "https://maslenkou.com/flyover/privacy")!)
                        Text("Select a plane in the large preview to see its details.")
                    }.frame(width: 280, alignment: .leading).padding(20)
                }
            }
        }
        .task {
            if CLLocationManager().authorizationStatus == .authorizedAlways {
                await refresh()
            }
        }
        .onChange(of: active) { _, state in
            if state != .inactive && needsSettings && CLLocationManager().authorizationStatus == .authorizedAlways {
                Task { await refresh() }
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
            needsSettings = false
            let reading = await Reading.load(at: location)
            issue = reading.message
            guard issue == nil else { return }
            selected = 0
            flight = reading
            do {
                try reading.share()
            } catch {
                log.error("Widget snapshot write failed: \(error.localizedDescription, privacy: .public)")
            }
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            log.error("Location lookup failed: \(error.localizedDescription, privacy: .public)")
            needsSettings = CLLocationManager().authorizationStatus == .denied
            issue = error.localizedDescription
        }
    }
}

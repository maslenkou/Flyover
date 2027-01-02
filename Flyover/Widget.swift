import SwiftUI
import WidgetKit
import AppIntents

struct RefreshFlight: AppIntent {
    static var title: LocalizedStringResource = "Refresh nearby flight"
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        // WidgetKit requests a fresh timeline when this intent returns.
        return .result()
    }
}

// WidgetKit shows the optimistic on-state until the refreshed timeline arrives.
private struct RefreshStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Group {
                if configuration.isOn {
                    if #available(macOS 15, *) {
                        Image(systemName: "circle.dashed")
                            .symbolEffect(.rotate.clockwise, options: .repeating)
                    } else {
                        Image(systemName: "circle.dashed")
                            .symbolEffect(.pulse, options: .repeating)
                    }
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(.black.opacity(0.42), in: Circle())
            .background(.ultraThinMaterial, in: Circle())
            .frame(width: 32, height: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(configuration.isOn)
        .accessibilityLabel(configuration.isOn ? "Refreshing nearby flight" : "Refresh nearby flight")
    }
}

extension Reading: TimelineEntry {}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Reading { .example }
    func getSnapshot(in context: Context, completion: @escaping (Reading) -> Void) {
        completion(context.isPreview ? .example : (Reading.latest() ?? .example))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Reading>) -> Void) {
        Task { @MainActor in
            let defaults = UserDefaults.standard
            if context.family == .systemLarge,
               let index = defaults.object(forKey: "pendingAircraft") as? Int {
                defaults.removeObject(forKey: "pendingAircraft")
                if var cached = Reading.latest(large: true), (0...(cached.nearby?.count ?? 0)).contains(index) {
                    cached.selectedIndex = index
                    completion(Timeline(entries: [cached], policy: .after(cached.date.addingTimeInterval(3600))))
                    return
                }
            }
            // The companion requests a reload immediately after saving its reading.
            if let cached = Reading.latest(), -cached.date.timeIntervalSinceNow < 15 {
                if context.family == .systemLarge { try? cached.share(large: true) }
                completion(Timeline(entries: [cached], policy: .after(cached.date.addingTimeInterval(3600))))
                return
            }
            // Bound the combined location, aircraft, route and map wait.
            var delivered = false
            let deadline = Task { @MainActor in
                do { try await Task.sleep(for: .seconds(15)) } catch { return }
                guard !delivered else { return }
                delivered = true
                let fallback = Reading.latest() ?? Reading(message: "Refresh timed out. Try again.")
                if context.family == .systemLarge { try? fallback.share(large: true) }
                completion(Timeline(entries: [fallback], policy: .after(Date().addingTimeInterval(300))))
            }
            let entry: Reading
            var refreshInterval: TimeInterval = 3600
            do {
                let position = try await Locator().locate(prompt: false)
                entry = await Reading.load(at: position)
            } catch {
                entry = Reading.latest() ?? Reading(message: error.localizedDescription)
                refreshInterval = 300
            }
            guard !delivered else { return }
            delivered = true
            deadline.cancel()
            if refreshInterval == 3600 { try? entry.share() }
            if context.family == .systemLarge { try? entry.share(large: true) }
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(refreshInterval))))
        }
    }
}

@main
struct FlyoverWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FlyoverWidget", provider: Provider()) { entry in
            WidgetContent(entry: entry)
                .overlay(alignment: .topTrailing) {
                    Toggle(isOn: false, intent: RefreshFlight()) {
                        Text("Refresh nearby flight")
                    }
                    .toggleStyle(RefreshStyle())
                    .padding(8)
                }
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Flyover")
        .description("Explore nearby aircraft and their routes.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
        .containerBackgroundRemovable(false)
    }
}

private struct WidgetContent: View {
    @Environment(\.widgetFamily) var family
    let entry: Reading

    var body: some View {
        FlightCard(flight: entry, family: family)
            .overlay(alignment: .bottomTrailing) {
                if family == .systemMedium && entry.message == nil {
                    Text(entry.date, style: .time).font(.caption2).foregroundStyle(.white)
                        .padding(4)
                        .background(.black.opacity(0.45), in: Capsule())
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(12)
                }
            }
    }
}

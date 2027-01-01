import SwiftUI
import WidgetKit
import AppIntents

struct PickAircraft: AppIntent {
    static var title: LocalizedStringResource = "Select nearby aircraft"
    static var isDiscoverable: Bool { false }
    @Parameter(title: "Aircraft") var index: Int

    init() {}
    init(_ index: Int) { self.index = index }

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(index, forKey: "pendingAircraft")
        return .result()
    }
}

struct FlightCard: View {
    let flight: Reading
    var family: WidgetFamily = .systemMedium
    var onSelect: ((Int) -> Void)?
    @Environment(\.colorScheme) var scheme
    private var small: Bool { family == .systemSmall }
    private var large: Bool { family == .systemLarge }
    private var medium: Bool { !small && !large }
    private var flights: [Reading] { [flight] + (flight.nearby ?? []) }

    var body: some View {
        let width: CGFloat = small ? 164 : 344
        let height: CGFloat = large ? 344 : 164
        GeometryReader { proxy in
            ZStack {
                background(width: width, height: height)
                    .allowsHitTesting(false)
                if let message = flight.message {
                    Label(message, systemImage: "airplane").font(.headline).padding()
                } else if medium {
                    marker.position(x: 276, y: 84)
                    details.frame(width: 176, height: height).position(x: 108, y: height / 2)
                } else if small {
                    marker.position(x: 92, y: 59).mask(fade)
                    compact
                } else {
                    expanded
                }
            }
            .frame(width: width, height: height)
            .foregroundStyle(.white)
            .clipped()
            .scaleEffect(x: proxy.size.width / width, y: proxy.size.height / height, anchor: .topLeading)
        }
        .overlay(ContainerRelativeShape().strokeBorder(.white.opacity(0.15), lineWidth: 1))
    }

    private var fade: LinearGradient {
        LinearGradient(stops: [.init(color: .black, location: 0.49), .init(color: .clear, location: 0.62)],
                       startPoint: .top, endPoint: .bottom)
    }

    private func background(width: CGFloat, height: CGFloat) -> some View {
        let data = scheme == .dark ? flight.darkMapData ?? flight.mapData : flight.mapData ?? flight.darkMapData
        let mask = LinearGradient(stops: [
            .init(color: .black, location: medium ? 0.59 : small ? 0.32 : 0.38),
            .init(color: .clear, location: medium ? 0.76 : small ? 0.65 : 0.55)
        ], startPoint: medium ? .leading : .bottom, endPoint: medium ? .trailing : .top)
        return ZStack {
            LinearGradient(colors: [.teal, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let data, let image = NSImage(data: data) {
                let map = Image(nsImage: image).resizable()
                    .frame(width: 432, height: 344)
                    .offset(x: small ? -184 : large ? -88 : 0, y: small ? -43 : large ? 0 : -18)
                    .frame(width: width, height: height, alignment: .topLeading)
                map
                map.blur(radius: medium ? 7 : 8, opaque: true).mask(mask)
            }
            if medium {
                LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0.59),
                                       .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
            } else {
                Color.black.opacity(small ? 0.53 : 0.47).mask(mask)
            }
        }.frame(width: width, height: height).clipped()
    }

    private var compact: some View {
        VStack(alignment: .leading, spacing: 2) {
            callsign.padding(.horizontal, 6).background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
            Spacer()
            if flight.from.isEmpty {
                Text(flight.airline).font(.headline)
            } else {
                HStack {
                    Text(flight.from)
                    Spacer(minLength: 2)
                    Image(systemName: flight.phase.rawValue).font(.system(size: 13))
                    Spacer(minLength: 2)
                    Text(flight.to)
                }.font(.system(size: 20, weight: .bold)).frame(height: 28)
            }
            HStack(spacing: 2) {
                metric(flight.distance, "location.fill")
                Spacer(minLength: 2)
                metric(flight.altitude, "arrow.up")
            }.frame(height: 16)
        }.padding(16).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75)
    }

    private var expanded: some View {
        let index = flight.selectedIndex ?? 0
        let selected = flights.indices.contains(index) ? index : 0
        let card = FlightCard(flight: flights[selected])
        return ZStack(alignment: .bottom) {
            ForEach(flights.indices, id: \.self) { i in
                let item = flights[i]
                let point = item.mapPoint ?? CGPoint(x: 188, y: 102)
                let active = i == selected
                if active {
                    card.marker.position(point).mask(fade).allowsHitTesting(false)
                }
                let markerLabel = Group {
                    VStack(spacing: 2) {
                        if active {
                            Color.clear.frame(width: 36, height: 36)
                        } else {
                            FlightCard(flight: item).aircraft.frame(width: 28, height: 28).frame(height: 36)
                        }
                        Text(item.callsign).font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(active ? Color.black : Color.white)
                            .padding(.horizontal, 6).frame(height: 18)
                            .background(active ? Color.white : Color.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 6))
                    }.contentShape(Rectangle())
                }
                Group {
                    if let onSelect {
                        Button { onSelect(i) } label: { markerLabel }
                    } else {
                        Button(intent: PickAircraft(i)) { markerLabel }
                    }
                }.buttonStyle(.plain).position(x: point.x, y: point.y + 10)
            }
            card.panel.padding(.horizontal, 20).padding(.bottom, 16)
        }
    }

    private var panel: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(flight.airline).font(.system(size: 14, weight: .semibold))
                Spacer()
                callsign
            }.frame(height: 20)
            if flight.from.isEmpty {
                Text("Route unavailable").frame(height: 46)
            } else {
                VStack(spacing: 2) {
                    HStack {
                        Text(flight.from)
                        dots
                        Image(systemName: flight.phase.rawValue).font(.system(size: 14))
                        dots
                        Text(flight.to)
                    }.font(.system(size: 24, weight: .bold)).frame(height: 28)
                    HStack { Text(flight.origin); Spacer(); Text(flight.destination) }.frame(height: 16)
                }
            }
            HStack(spacing: 20) {
                metric(flight.distance, "location.fill")
                metric(flight.altitude, "arrow.up")
                Spacer(minLength: 0)
                Text(flight.date, style: .time).opacity(0.8)
            }.frame(height: 16)
        }.font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75)
    }

    @ViewBuilder private var callsign: some View {
        if let url = flight.trackingURL {
            Link(destination: url) {
                Text(flight.callsign).foregroundStyle(.white).opacity(0.9)
                    .frame(height: 20).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityLabel("Track \(flight.callsign) on ADSB.lol")
        } else {
            Text(flight.callsign).opacity(0.85).fixedSize()
        }
    }

    var marker: some View {
        ZStack {
            if let heading = flight.heading {
                VStack(spacing: 40) {
                    Rectangle().fill(LinearGradient(colors: [.clear, .orange.opacity(0.6)],
                                                   startPoint: .top, endPoint: .bottom))
                    Rectangle().fill(LinearGradient(colors: [.orange, .orange.opacity(0.35)],
                                                   startPoint: .top, endPoint: .bottom))
                }.frame(width: 2, height: 360).rotationEffect(.degrees(heading))
            }
            aircraft.frame(width: 36, height: 36)
        }.allowsHitTesting(false)
    }

    @ViewBuilder private var aircraft: some View {
        if let url = Bundle.main.url(forResource: flight.marker.rawValue, withExtension: "svg"),
           let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().scaledToFit()
                .rotationEffect(.degrees(flight.heading ?? 0)).shadow(color: .black.opacity(0.5), radius: 2, y: 2)
        } else {
            Image(systemName: "airplane").font(.title).rotationEffect(.degrees((flight.heading ?? 0) - 90))
        }
    }

    var details: some View {
        ZStack {
            VStack {
                HStack(alignment: .firstTextBaseline) {
                    Text(flight.airline).font(.system(size: 14, weight: .semibold))
                    Spacer(minLength: 4)
                    callsign
                }.frame(height: 20)
                Spacer()
                HStack {
                    metric(flight.distance, "location.fill")
                    Spacer(minLength: 4)
                    metric(flight.altitude, "arrow.up")
                }.frame(height: 16)
            }.padding(.vertical, 16)
            if flight.from.isEmpty {
                Text("Route unavailable").font(.headline)
            } else {
                VStack(spacing: 0) {
                    HStack { Text(flight.from); Spacer(); Text(flight.to) }
                        .font(.system(size: 24, weight: .bold)).frame(height: 28)
                    HStack(spacing: 4) {
                        Circle().frame(width: 4, height: 4)
                        dots
                        Image(systemName: flight.phase.rawValue).font(.system(size: 14)).frame(width: 20)
                        dots
                        Circle().frame(width: 4, height: 4)
                    }.frame(height: 16)
                    HStack { Text(flight.origin); Spacer(minLength: 6); Text(flight.destination) }
                        .frame(height: 16).opacity(0.92)
                }.frame(height: 60)
            }
        }
        .font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75)
        .shadow(color: .black.opacity(0.18), radius: 1, y: 1)
    }

    var dots: some View {
        HStack(spacing: 0) {
            ForEach(0..<16, id: \.self) { _ in
                Circle()
                    .fill(.white.opacity(0.8))
                    .frame(width: 2, height: 2)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 4)
    }

    func metric(_ value: String, _ symbol: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 10)).frame(width: 12).opacity(0.84)
            Text(value).monospacedDigit()
        }
    }
}

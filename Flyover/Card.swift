import SwiftUI

struct FlightCard: View {
    let flight: Reading

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [.teal, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let map = flight.map {
                    let image = Image(nsImage: map).resizable()
                    image
                    image.blur(radius: 7, opaque: true)
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0.59),
                             .init(color: .clear, location: 0.76)], startPoint: .leading, endPoint: .trailing))
                }
                LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0.59),
                                       .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
                if let message = flight.message {
                    Label(message, systemImage: "airplane").font(.headline).padding()
                } else {
                    marker.position(x: proxy.size.width * 276 / 344, y: proxy.size.height * 84 / 164)
                    details.frame(width: proxy.size.width * 176 / 344, height: proxy.size.height)
                        .position(x: proxy.size.width * 108 / 344, y: proxy.size.height / 2)
                }
            }
            .foregroundStyle(.white)
            .clipped()
            .overlay(ContainerRelativeShape().strokeBorder(.white.opacity(0.15), lineWidth: 1))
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
            if let url = Bundle.main.url(forResource: flight.marker.rawValue, withExtension: "svg"),
               let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().scaledToFit().frame(width: 36, height: 36)
                    .rotationEffect(.degrees(flight.heading ?? 0)).shadow(color: .black.opacity(0.5), radius: 2, y: 2)
            } else {
                Image(systemName: "airplane").font(.title).rotationEffect(.degrees((flight.heading ?? 0) - 90))
            }
        }
    }

    var details: some View {
        ZStack {
            VStack {
                HStack(alignment: .firstTextBaseline) {
                    Text(flight.airline).font(.system(size: 14, weight: .semibold))
                    Spacer(minLength: 4)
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

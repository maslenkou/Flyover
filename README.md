# Flyover

Flyover is a macOS widget that shows the nearest aircraft on a map, along with its callsign, altitude, distance, and direction from you. When route data is available, you’ll also see the departure and destination airports.

## Get started

1. Open Flyover on macOS 14 or later and click **Use My Location**.
2. Control-click the desktop, choose **Edit Widgets**, and add **Flyover**.
3. Allow location access for the widget when prompted.

Click the refresh arrow for a fresh reading or the callsign to follow the aircraft on [ADSB.lol](https://adsb.lol/). Flyover requests an update every hour. macOS controls the exact timing.

## Build from source

Open `Flyover.xcodeproj` in Xcode. Select your development team for both the **Flyover** and **FlyoverWidget** targets, then run the **Flyover** scheme on your Mac.

## Data and privacy

Flyover sends rounded coordinates to [ADSB.lol](https://adsb.lol/) to find nearby aircraft. It looks up routes by callsign using [ADSBdb](https://www.adsbdb.com/) and ADSB.lol. Maps come from Apple Maps. Airline names also come from the [Virtual Radar Server airline directory](https://github.com/vradarserver/standing-data/tree/main/airlines/schema-01) (CC0).

## License

Flyover is available under the [MIT License](LICENSE).

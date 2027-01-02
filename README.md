<p align="center">
  <img src="docs/Flyover-Graphite.svg" width="112" height="112" alt="">
</p>

<h1 align="center">Flyover</h1>

<p align="center">See what’s flying overhead with a widget for your Mac.</p>

<p align="center">
  <strong><a href="https://github.com/maslenkou/Flyover/releases/latest">Download for macOS</a></strong>
  &nbsp; · &nbsp; <a href="#get-started">Get started</a>
  &nbsp; · &nbsp; <a href="#build-from-source">Build from source</a>
</p>

![Flyover showing American Airlines flight AAL1 from New York to Los Angeles over Manhattan](docs/gh-hero.png)

Flyover maps the nearest aircraft and shows its callsign, altitude, distance, and direction from you. When route data is available, you’ll also see where it took off and where it’s headed.

## Get started

1. Unzip the download and drag **Flyover** to **Applications**.
2. Open Flyover on macOS 14 or later and click **Use My Location**.
3. Control-click the desktop, choose **Edit Widgets**, and add **Flyover**.
4. Allow location access for the widget when prompted.

Click the refresh arrow for a fresh reading or the callsign to follow the aircraft on [ADSB.lol](https://adsb.lol/). Flyover requests an update every hour. macOS controls the exact timing.

## Build from source

Open `Flyover.xcodeproj` in Xcode. Select your development team for both the **Flyover** and **FlyoverWidget** targets, then run the **Flyover** scheme on your Mac.

## Data and privacy

Flyover sends rounded coordinates and aircraft callsigns to [ADSB.lol](https://adsb.lol/) for nearby flights and route estimates. Flight positions © ADSB.lol contributors ([ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/)). Routes and airline names come from [Virtual Radar Server](https://github.com/vradarserver/standing-data) (CC0). Maps by Apple.

[Privacy policy](https://maslenkou.com/flyover/privacy) · [Support](https://maslenkou.com/flyover/support)

If you enjoy Flyover, consider [supporting ADSB.lol on GitHub Sponsors](https://github.com/sponsors/iakat) to help keep the flight data available.

## License

Flyover is available under the [MIT License](LICENSE).

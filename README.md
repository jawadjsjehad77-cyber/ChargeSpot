# ChargeSpot

ChargeSpot is a Flutter EV charging-station finder focused on Saudi Arabia.

## Run locally

\`\`\`bash
flutter pub get
flutter run
\`\`\`

Build an Android APK:

\`\`\`bash
flutter build apk --release
\`\`\`

## What works

- Local on-device driver profile (no online authentication service).
- Search and filter the Saudi station directory by station, city, operator, and fast-charging power.
- Save and filter favourite stations.
- Open nearby EV charging stations in Google Maps using the device's Google Maps app or browser.
- Open turn-by-turn directions to a selected station.
- Open the station operator's official website.
- Save vehicle details and submit station reports locally.

## Data and important limitations

Station names, listed addresses, connector types, and rated power are sourced from the EVGulf Saudi charging directory. ROSHN Front and SASCO Aljazeera are also supported by EVIQ's official announcements. Directory information can change; users should confirm the location, connector compatibility, current availability, opening hours, and tariff with the operator before travelling.

Google Maps is opened externally, so ChargeSpot does not need a Google Maps API key or an embedded map SDK.

This version does **not** claim live connector availability, real-time prices, remote charger start/stop, payment processing, push notifications, or station-manager controls. Those require authenticated APIs and agreements with the charging network operators, plus a production backend. The app intentionally removes the non-functional wallet/card and simulated charging-session screens instead of presenting fake transactions or charger states.

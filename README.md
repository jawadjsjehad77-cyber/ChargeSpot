# ChargeSpot

Flutter EV charging station application based on the ChargeSpot Figma Make prototype.

## Run locally

1. Install Flutter (Dart SDK constraint: `^3.10.7`).
2. Run `flutter pub get`.
3. Run `flutter run`.
4. Run checks with `flutter analyze` and `flutter test`.

## Included

- Splash, onboarding and validated sign-in screens.
- Driver home, station search/filter, charging-session demo, activity/reports, wallet, profile and notifications.
- Station-manager dashboard, station listing and maintenance issue demo.
- Local persistence for demo profile and submitted reports using SharedPreferences.
- Dummy station records in `test_data/stations.json`.

## Demo limitations

This branch is a functional UI/demo foundation, not a production EV charging backend. Sign-in currently validates form input and stores a local demo profile; it does not authenticate credentials against a server. Charging progress, station availability, revenue, payments and notifications are sample/demo data. Real deployment requires an authenticated backend, a station/operator API (such as OCPP integration), maps/location provider, push-notification service and a PCI-compliant payment provider. Never store raw card details in this app.

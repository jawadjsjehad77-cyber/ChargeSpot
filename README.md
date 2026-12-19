# ChargeSpot

ChargeSpot is a Flutter EV-charging station directory and session tracker.

## Backend setup (required)

1. Create a Supabase project.
2. In Supabase Dashboard > SQL Editor, run [supabase/schema.sql](supabase/schema.sql).
3. Disable email confirmation for the classroom prototype (the mobile app currently expects a session immediately after registration). For production, implement a verified email flow.
4. Apply the SQL migrations in `supabase/migrations` in chronological order; the new charging workflow uses virtual stations, ports and server-side RPCs. The provided hosted project has these migrations applied.
5. Configure a trusted administrator by setting the user's server-managed app metadata role to `admin`; never grant roles by email or client-side user metadata.
6. The configured project URL and publishable key are prefilled in `lib/main.dart`. For key rotation or a different Supabase project, override them at build time. The publishable key is designed for client apps; never put a service-role/secret key in Flutter.

Run the app with your project URL and Supabase publishable key:

```bash
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

Do not use a Supabase service-role key in the mobile app. The client uses the public publishable key and row-level security policies. The database tables and ownership policies have already been applied to project `bitgdkdmfkatwnjngrxf`.

## Location and station discovery

The app requests foreground location permission and queries OpenStreetMap's Overpass API for mapped `amenity=charging_station` objects within 30 km. Results are sorted by GPS straight-line distance using the Haversine-equivalent distance calculation provided by Geolocator. OpenStreetMap coverage can be incomplete; the listing does not report live charger availability, pricing, or connector uptime.

Android location permissions are in `android/app/src/main/AndroidManifest.xml`; iOS usage text is in `ios/Runner/Info.plist`.

## Sessions and notifications

Adding a station reserves a virtual charger and time window in Supabase. Activity records can be edited or cancelled, checked in, completed with simulated energy, paid with a simulated transaction and viewed as a receipt. Overlapping bookings are rejected server-side; a scheduled job releases missed check-ins. Existing completed activity records are preserved in history. No real charger is controlled and no real payment is processed. The notification setting is persisted per user; actual push delivery and live session-change alerts require a push-notification provider and a compatible charger-operator event/API integration.

## Security

Passwords are handled by Supabase Auth and are never stored in app tables. User profile, vehicle, session, report, and notification rows are protected by row-level security. Never commit project credentials or SMTP secrets.

## Virtual charger network
- OSM provides real-world locations, while a previously unregistered listing gets a single virtual port (50 kW, SAR 1/kWh) on its first reservation. These defaults are clearly labeled simulated and are not operator prices or hardware specifications.
- Administrators can add/edit/archive stations and charger ports, change virtual sensor status, and view daily, weekly, and monthly usage, simulated revenue and recorded utilization. Active reservations prevent archival.
- The database test `supabase/tests/virtual_charging_flow.sql` uses synthetic accounts in a rolled-back transaction. It exercises role enforcement, overlapping reservations, modification, check-in, simulated payment outcomes, cancellation, missed check-in expiry and archived history.
- Simulation remains a classroom release: real hardware, operator availability, real processing, and production-scale load tests are outside this version.

## Final project release

- Check-in opens 15 minutes before the booked start; users can modify or move a future or legacy booking to an available one-hour slot now. The server continues to enforce exclusivity.
- A driver cannot reserve overlapping time windows across different stations; the app shows actionable floating error messages.
- Charging automatically completes when the reserved period ends. The simulated energy calculation uses virtual power × elapsed hours, capped at 300 kWh. A manual end with an entered simulated meter reading remains available.
- The profile supports editing the driver name; card details expose only masked information and expiry, never the full number or CVC.
- Build the separate web administrator app with `flutter build web --release --dart-define=ADMIN_WEB=true`. It uses the same trusted server-managed administrator roles; drivers cannot open the admin panel. This web view lists registered virtual stations without requiring GPS.

See [testing and recovery](docs/testing-and-recovery.md).

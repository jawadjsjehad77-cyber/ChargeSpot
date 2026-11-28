# ChargeSpot

ChargeSpot is a Flutter EV-charging station directory and session tracker.

## Backend setup (required)

1. Create a Supabase project.
2. In Supabase Dashboard > SQL Editor, run [supabase/schema.sql](supabase/schema.sql).
3. In Authentication > Providers > Email, enable email confirmations.
4. In Authentication > Email Templates > Confirm signup, configure the message to display the one-time code using `{{ .Token }}`. The app asks for this code after sign-up.
5. Configure a trusted SMTP provider in Supabase Authentication > SMTP Settings. If using Gmail SMTP, use a Google App Password for the SMTP configuration; never put Gmail credentials in the Flutter app or repository.
6. Run the app with your project URL and Supabase anon/publishable key:

```bash
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY
```

Do not use a Supabase service-role key in the mobile app. The client uses the public anon/publishable key and row-level security policies.

## Location and station discovery

The app requests foreground location permission and queries OpenStreetMap's Overpass API for mapped `amenity=charging_station` objects within 30 km. Results are sorted by GPS straight-line distance using the Haversine-equivalent distance calculation provided by Geolocator. OpenStreetMap coverage can be incomplete; the listing does not report live charger availability, pricing, or connector uptime.

Android location permissions are in `android/app/src/main/AndroidManifest.xml`; iOS usage text is in `ios/Runner/Info.plist`.

## Sessions and notifications

Adding a station creates a per-user planned session record in Supabase. It does not start or control the physical charger. The notification setting is persisted per user; actual push delivery and live session-change alerts require a push-notification provider and a compatible charger-operator event/API integration.

## Security

Passwords are handled by Supabase Auth and are never stored in app tables. User profile, vehicle, session, report, and notification rows are protected by row-level security. Never commit project credentials or SMTP secrets.

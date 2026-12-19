# ChargeSpot — Sprint 3 testing and recovery

The Android and administrator web clients use the hosted Supabase database. Record physical-device results in the test plan before claiming the app is fully tested. Do not use a real payment card or physical charger during classroom testing.

## Automated verification

- Run `flutter analyze` and `flutter test` (CI does both).
- Run `supabase/tests/virtual_charging_flow.sql` in the SQL editor of a test project. It uses synthetic users and rolls back all records.
- Verify station/port creation, authorization, booking conflicts, editing, checking in, ending a session, simulated billing, failed payment and retry, receipt, release after missed check-in, automatic completion and retained history.
- Record the workflow run, result, and commit SHA when reporting actual test outcomes. Automated tests are not a substitute for Android device testing.

## Physical device acceptance

Install the release APK on a test Android phone. Sign in with a test driver, allow device location, add a dummy vehicle and masked test card, open card details, search and filter, book a virtual charger, attempt a conflicting booking, check in during its window (or move it to now), end charging and test payment failure/retry and receipt. Check that a cancelled reservation releases its port and that archived completed sessions remain in history. Sign into the administrator dashboard using a designated administrator account; verify station and charger edits, driver management and reports. Record Pass/Fail and any observed defect.

## Database backups and recovery procedure

1. Keep the database schema and all migrations in Git. Protect the database connection string and privileged backup credentials; never put them in Git, the APK, or the web app.
2. In Supabase Dashboard, review Database > Backups. If a managed backup/restore is available for the project's plan, record its recovery point and perform a restore to a **separate test project**, not production. The hosted project must not be paused, reset or overwritten for a recovery exercise.
3. Keep an encrypted off-site logical backup of the project database using a trusted local PostgreSQL connection and the Supabase-supported dump process (see https://supabase.com/docs/guides/platform/backups and https://supabase.com/docs/guides/platform/migrating-within-supabase). Ensure the backup covers roles, schema, data and Auth users as appropriate. Storage object contents, if used, require separate backup. Do not export real user data into public files.
4. Restore in an isolated Supabase test project; verify row counts and referential integrity, auth, policies, functions, scheduled expiry/automatic finish task, and run the synthetic integration test. Validate mobile/web configuration before considering a production cutover.
5. Take a fresh backup before applying destructive database changes. Restrict access to backup files and define retention and recovery targets with the project owner.

No destructive recovery operation is performed against the live user database. A successful schema migration and rolled-back transaction test verify database behavior, not full disaster recovery.

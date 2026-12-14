# parthrajsinh


# Daymark for Android

Daymark is a Flutter Android app with Firebase sign-in and an in-app admin panel. The package name is `in.daymark.attendance`. Students open their daily timetable, mark attendance and track subject totals across semesters. Lecture reminders are a later stage.

## Windows setup

Open the folder in VS Code. In PowerShell run the following from the project root. The first line selects the project-local Git, Flutter 3.50.3 (Dart 3.14.3), and Node.js 22 for this terminal. On a different computer install the same tools on PATH. The .toolchain folder is local and excluded from source control.

```powershell
. .\tools\use-sdk.ps1
flutter pub get
Push-Location .\functions
npm.cmd ci
Pop-Location
```

Use [Flutter's Android setup guide](https://docs.flutter.dev/platform-integration/android/setup) to install the SDK and Java toolchain. Install Android Studio with its bundled JDK, Android SDK, command-line tools and platform tools. Complete the Android license prompts with `flutter doctor --android-licenses` and check `flutter doctor -v`. Use an Android device with Google Play services. Android minSdk is the larger of API 24 and the Flutter SDK minimum.

## Connect a new Firebase project

1. In the [Firebase console](https://console.firebase.google.com/) create the project, note the project ID and register an Android app with the exact package name above. Create the default Firestore database in Native mode. Use production rules initially.
2. Under Authentication, enable Email/Password and Google. Set the support email Google asks for.
3. Download the Android configuration to `android/app/google-services.json`. The Google services Gradle plugin reads this file. The Android app uses native Firebase resources. No Dart credentials or service account are needed in the APK.
4. Generate your [signing report](https://developers.google.com/android/guides/client-auth) using the commands below. Copy the debug SHA-1 and SHA-256 into Project settings > Your apps > Android > Add fingerprint. Add the release key fingerprints when the release key is created. If using Play App Signing, also add the Play app signing fingerprints. Download the updated JSON after adding fingerprints and enabling Google. It must include the web OAuth client. Rebuild after replacing it.

```powershell
Push-Location .\android
.\gradlew.bat :app:signingReport
Pop-Location
```

## Deploy Firestore rules and Cloud Functions

Cloud Functions deployment requires the [Blaze plan](https://firebase.google.com/docs/functions/get-started). These commands target the project you enter. Use a new project. The bundled rules deny all collections except the specific reads described below. The callables use us-central1. Enable the Firebase Cloud Messaging API and grant the function runtime identity access to manage Firebase Auth users, read and write Firestore documents and send FCM messages. Deploy before the first sign-in.

```powershell
$projectId = Read-Host 'Firebase project ID'
npx.cmd --yes firebase-tools@latest login
npx.cmd --yes firebase-tools@latest deploy --project $projectId --only 'firestore:rules,functions'
flutter run
```

Google sign-in creates a student on the first visit. Email and password sign-in uses an existing account. To bootstrap with email, create the first user under Authentication > Users. After promoting the first admin, create additional accounts in People. A user can request a reset at sign-in and a verification email from their account page.

## Grant the first admin role

Sign in once with the intended account, verify its email and get its UID from Authentication > Users. The script checks the UID and verified email against an enabled account. Run it on a trusted computer with [Admin SDK Application Default Credentials](https://firebase.google.com/docs/admin/setup) for that project. The credentials need to manage Firebase Auth users and update Firestore. If you already use a service account file, keep it outside the repository and supply its path only in the current terminal.

```powershell
$projectId = Read-Host 'Firebase project ID'
$adminUid = Read-Host 'Firebase Auth UID'
$adminEmail = Read-Host 'Verified email'
$env:GOOGLE_APPLICATION_CREDENTIALS = Read-Host 'Absolute path to local service account JSON'
node .\functions\scripts\admin.js $projectId $adminUid $adminEmail
Remove-Item Env:\GOOGLE_APPLICATION_CREDENTIALS
```

Choose **Refresh access** in Daymark to fetch the updated token. The admin route requires both the token claim and an enabled matching profile. If the script is interrupted after updating the claim, run it again for the same UID. Students never submit their own role. Only the server can write profiles.

## Working in the admin panel

- **Overview** shows Firebase Auth totals and the sum of the listed Daymark collections, including the semester control document. Auth counts include accounts that have never signed in. Refresh retrieves a new snapshot. Counts may differ from profile totals.
- **People** searches Firebase Auth by name, email or UID. Use Next to continue a long search. New accounts have a random password. Confirm the setup email after creation or choose Send password reset later. Firebase Auth sends the email directly. Promotion requires an enabled account and a verified email. Admins cannot remove their own access. Deletion removes the login, profile, notification preferences and registered devices. Historical attendance is retained by UID.
- **Semesters** uses inclusive India dates (UTC+05:30). Dates cannot overlap. Phase is derived from the date without a background job. The server rejects changes to ended semesters and blocks deletion of referenced subjects. Only empty upcoming semesters can be removed. Use a unique code per semester, 1–99 sessions per week and 0–100% minimum attendance.
- **Account** lets students and admins opt in to campus announcements. On Android 13 and above, allow notifications. Daymark uses Firebase Installation IDs and a dedicated announcements channel. In Overview, write a title and message, preview the announcement and confirm before sending. A success count means FCM accepted the request for that many devices. It does not confirm that a person read it.

Admin changes require a connection. The rules allow signed-in members to read semesters, subjects, weekly slots and date changes. Users can read their own profile and notification settings. Admins can read all profiles, settings, attendance records and adjustments. Catalog mutations, profile updates and device registration go through Cloud Functions. Raw installation IDs cannot be queried from the app.

## Timetable

1. Go to **Admin > Semesters**, select a semester and add subjects. Choose **Manage timetable** and open **Weekly**. Each day shows the number of classes assigned. The list below shows assignments against each subject's weekly target.
2. Select a weekday and choose **Add weekly class**. Pick a subject, weekday and start and end times. The schedule repeats each week in the semester, including weekends when assigned. Times use India time and must fall on the same day. Adjacent classes may share a boundary. Overlapping sessions and assignments above the subject's weekly count are rejected.
3. Tap a class to edit it or use its menu to remove it. Restore linked cancellations before moving the class to a different day or subject, or before deleting it. A class linked to attendance history cannot be moved or removed.
4. Under **Date changes**, tap a specific day or the date heading. Add a named holiday to suspend the whole day, or choose **Cancel this class** to cancel just one occurrence. Reasons are optional for cancellations. A holiday takes precedence over individual cancellations. Removing a holiday reveals any previously cancelled sessions. Use the undo action in **All date changes** to restore an individual item.
5. Archived semesters are view-only. The server uses the semester's inclusive date range. Editing the range cannot exclude saved date changes or remove every occurrence of an assigned weekday.

Students land on **Home** with the current campus date selected. Use the week arrows, tap the date for a picker or use **Today** to return. Between semesters, jump to the next or previous term. Previously loaded data is available from Firestore's local cache. A student sees a cancelled session and its reason, while a holiday replaces the whole day.

### Timetable data

- `timetableSlots` stores one weekly class per document with cycle and subject IDs, weekday (Monday 1 through Sunday 7), start and end minutes after midnight, and a revision number.
- `timetableExceptions` stores one override per semester, ISO date and optional slot ID. A null slot denotes a holiday. A slot ID denotes a cancellation. The same daily occurrence is identified by slot ID and ISO day, including on days with several classes for the same subject.
- `manageTimetable` authorizes the admin, checks dates and revisions, then writes in a transaction with the semester document. Deploy the current Firestore rules and all functions together following the deployment section above.

## Attendance and calendar

- **Home** shows the schedule and semester totals for the selected day. Choose Present, Absent or Cancelled for each session. Tap a different status to correct a mark, or Clear mark to leave it unmarked. Students can change today and earlier dates during the active semester. Campus dates follow India time.
- **Calendar** shows a filled dot for a fully marked day, a half dot for partial marking, an outline for no marks and a dash for no scheduled class. Upcoming lectures have no mark yet. Select a day to see and edit its classes. Both Calendar and Subjects can display a past semester in read-only mode.
- **Subjects** shows attended and total lectures, the minimum, and how many lectures can be missed or must be attended. Select a subject and use **Edit base counts** for attendance from outside the daily log. The latest base replaces earlier bases. All dated marks are added on top. Reset both counts to zero to remove the base without erasing the history.
- Admins can open **People > a student > View attendance** to read the student's calendar, subject breakdowns and manual edit history.

### What counts

Present adds one to both attended and total. Absent adds one to total. Student cancellations count as completed marks but add nothing to the attendance ratio. Unmarked lectures, holidays and admin cancellations are excluded. A holiday or admin cancellation added later hides earlier marks for the affected sessions. Restoring the timetable brings those marks back.

For a subject with A attended out of T and a required percentage M, Daymark uses the exact difference `100 × A − M × T`. At or above the target, divide that difference by M and round down to find how many lectures can be missed. Below the target, divide the shortfall by `100 − M` and round up to find how many consecutive lectures are needed. A zero minimum has no limit. With a 100% minimum, a past absence makes the target unreachable by attendance alone. Percentages stay blank until there is at least one counted lecture.

### Storage and synchronization

Each document in `attendanceRecords` is identified by student UID, weekly slot ID and ISO date. It also includes the semester, subject, status and server update time. A second lecture with the same subject on a single date has its own slot ID. Each document in `attendanceAdjustments` is an immutable manual edit. The newest server commit supplies the current base. Pending local changes display immediately.

The app uses Firestore persistence on Android. Open a semester online before using its cached timetable offline. A pending label indicates unsynced changes. When reconnecting, writes are checked against current rules. For example, an edit reaching the server after the semester is archived may be rejected. Firestore then reverts that local change. For conflicting edits on separate devices, the last accepted write wins.

### Local source checks

The standalone rules linter uses Firebase's ESLint plugin and does not deploy. It checks syntax and basic policy patterns. Authorization, sync and login on a device require separate integration checks.

```powershell
. .\tools\use-sdk.ps1
dart analyze lib
Push-Location .\tools\rules
npm.cmd ci --ignore-scripts
npm.cmd run lint
Pop-Location
```

## Optional sample semester

After granting the first admin role, run this from the project root to create Semester III with three subjects and nine weekly slots. The script skips weekdays that never occur in the selected date range. Choose a date range that does not overlap an existing cycle and ends today or later. The script uses the same validation as the app. It will reject a second run for the same dates.

```powershell
. .\tools\use-sdk.ps1
$projectId = Read-Host 'Firebase project ID'
$env:GOOGLE_APPLICATION_CREDENTIALS = Read-Host 'Absolute path to local service account JSON'
$startDay = Read-Host 'First day (YYYY-MM-DD)'
$endDay = Read-Host 'Last day (YYYY-MM-DD)'
node .\functions\scripts\semester.js $projectId $startDay $endDay
Remove-Item Env:\GOOGLE_APPLICATION_CREDENTIALS
```

## Source map

- `lib/main.dart` initializes Firebase, Firestore persistence and Riverpod.
- `lib/app/router.dart` guards the sign-in, access, admin and student routes.
- `lib/features/auth/` contains the session model, Firebase repository, providers and screens.
- `lib/core/design/glass.dart` contains the light and dark themes and shared panels and buttons.
- `lib/features/admin/` contains the four tabs, directory, reports and account actions.
- `lib/features/academics/` contains shared cycle and subject models, streams and changes.
- `lib/features/announcements/` manages notification preferences and device registration.
- `lib/features/attendance/` contains per-user records, offline writes, semester totals, the monthly calendar and manual edit history.
- `lib/features/timetable/` contains weekly classes, date overrides, the admin editor and student schedule.
- `functions/index.js` exports account, catalog, timetable, dashboard and messaging functions. `firestore.rules` enforces client access.
- `functions/scripts/admin.js` is a local administrator tool excluded from function deployment.

No Firebase project configuration, admin credentials or signing key is included. Live authentication and release signing still require setup.
#   a t t e n d e n c e - 
 
 #   a t t e n d e n c e - 
 
 #   a t t e n d e n c e - 
 
 #   a t t e n d e n c e - 
 
 
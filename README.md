# Daymark for Android

Daymark is a Flutter Android app with Firebase sign-in and an in-app admin panel. The package name is `in.daymark.attendance`. Students open their daily timetable, mark attendance and track subject totals across semesters. Students can also schedule class and evening reminders.

## Windows setup

If PowerShell blocks `use-sdk.ps1`, run these commands from the project root instead of loading the script. They affect only the current terminal session.

```powershell
$env:Path = "$PWD\.toolchain\git\cmd;$PWD\.toolchain\flutter\bin;$PWD\.toolchain\node;" + $env:Path
$env:PUB_CACHE = "$PWD\.toolchain\pub"
```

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

## Signed Android release on Windows

Keep `android/daymark-release.jks` and `android/key.properties` private. Back both up together in secure storage. The properties file contains the signing password in plain text. Both files are excluded from Git. Restore these files before building an update on another machine.

On a **new app only**, with Node and the JDK on PATH, run `node.exe tools/create-release-key.cjs` once. This runs keytool to generate a 3072-bit RSA key with alias `daymark` and a random password. It writes the two files above and refuses to overwrite either. This workspace already has a release key. Register its SHA-1 and SHA-256 in Firebase and update the Android JSON as described above.

From the project root, run the following to check the Firebase client, print the signing fingerprints, build and verify the signed APK. The helper uses the local JDK and SDK if available.

```powershell
.\.toolchain\node\node.exe .\tools\release.cjs
```

For a manual build with the local tools, use the following commands after completing the Windows setup above. Install Android platforms 36 and 37, build tools 36.0.0 and 37.0.0, platform tools and NDK 28.2.13676358.

```powershell
$env:JAVA_HOME = "$PWD\.toolchain\jdk"
$env:ANDROID_HOME = "$PWD\.toolchain\android-sdk"
$env:Path = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;" + $env:Path
flutter build apk --release
$apk = "build\app\outputs\flutter-apk\app-release.apk"
& "$env:ANDROID_HOME\build-tools\36.0.0\apksigner.bat" verify --verbose --print-certs $apk
Get-FileHash $apk -Algorithm SHA256
```

Check the signer SHA-256 against the release certificate. The separate file hash identifies the APK itself. Install on a connected test phone with `adb install -r $apk`. Verify sign-in, role routing, offline marks, notification permissions and reminders after reboot before distributing the build. Increase the version code in pubspec.yaml for updates.

## Student sign-in on Spark

The default build uses Firebase Authentication and Firestore directly. Deploy `firestore.rules` to the default database with `firebase deploy --only firestore:rules --project attendance-82e97` before installing the update. Sign in online once. A new student can create only their own enabled student profile with the email in their Firebase token. The app reads existing profiles without overwriting them. Disabled profiles stay blocked. A missing role claim gives student access only with a matching enabled profile. Admin access always needs both a trusted admin claim and an enabled admin profile.

Spark supports student sign-in, attendance, calendar and local reminders. An empty timetable is expected until a semester is added. The local seed script below can populate a semester. Admin operations that call Cloud Functions are unavailable on Spark. Announcement registration and its switch are disabled in this build.

To check access locally, install the dependencies in tools/rules and run `firebase emulators:exec --only firestore --project demo-daymark "node tools/rules/profile.test.mjs"` from the repository root.

## Optional Cloud Functions deployment

After deploying the functions, use `flutter build apk --release --dart-define=DAYMARK_FUNCTIONS=true` to enable server provisioning and announcements.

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

Choose **Refresh access** in Daymark to fetch the updated token. The admin route requires both the token claim and an enabled matching profile. If the script is interrupted after updating the claim, run it again for the same UID. Only a trusted backend can change an existing profile or grant admin access.

## Working in the admin panel

On Spark, use **Overview > Manage semesters**. Choose a name and start date and leave **Ends** on **Set later**. Open semesters use 2199-12-31 internally as a sortable date limit. When the last day is known, tap the pencil in the semester and set it before creating the following semester. To finish today, select today as the last day. It becomes read-only tomorrow.

For each subject, keep **Count from timetable** enabled to derive the weekly count from scheduled slots. Zero in the weeklyCount field means automatic counting. Turn the switch off to set a fixed weekly limit. Neither option requires a semester lecture total. A student's attendance denominator includes only present and absent marks plus any manual starting total.

Spark uses admin-only Firestore writes for schedules. The app checks overlaps and existing attendance references before changing a schedule. The rules require the admin claim, an enabled admin profile, a shared revision write and an editable semester. Use the app for changes because direct database edits can bypass the app's scheduling checks.

Firebase Auth reports, account management and broadcasts below require the optional Cloud Functions deployment.

- **Overview** shows Firebase Auth totals and the sum of the listed Daymark collections, including the semester control document. Auth counts include accounts that have never signed in. Refresh retrieves a new snapshot. Counts may differ from profile totals.
- **People** searches Firebase Auth by name, email or UID. Use Next to continue a long search. New accounts have a random password. Confirm the setup email after creation or choose Send password reset later. Firebase Auth sends the email directly. Promotion requires an enabled account and a verified email. Admins cannot remove their own access. Deletion removes the login, profile, notification preferences and registered devices. Historical attendance is retained by UID.
- **Semesters** uses inclusive India dates (UTC+05:30). Dates cannot overlap. Phase is derived from the date without a background job. The server rejects changes to ended semesters and blocks deletion of referenced subjects. Only empty upcoming semesters can be removed. Use a unique code per semester, automatic counting or a limit of 1–99 sessions per week, and 0–100% minimum attendance.
- **Account** lets students and admins opt in to campus announcements. On Android 13 and above, allow notifications. Daymark uses Firebase Installation IDs and a dedicated announcements channel. In Overview, write a title and message, preview the announcement and confirm before sending. A success count means FCM accepted the request for that many devices. It does not confirm that a person read it.

Admin changes require a connection. The rules allow signed-in members to read semesters, subjects, weekly slots and date changes. Users can read their own profile and notification settings. Admins can read all profiles, settings, attendance records and adjustments. In the Cloud Functions build, catalog mutations, profile updates and device registration go through Cloud Functions. Raw installation IDs cannot be queried from the app.

## Timetable

1. Go to **Admin > Semesters**, select a semester and add subjects. Choose **Manage timetable** and open **Weekly**. Each day shows the number of classes assigned. The list below shows assignments against each subject's weekly target.
2. Select a weekday and choose **Add weekly class**. Pick a subject, weekday and start and end times. The schedule repeats each week in the semester, including weekends when assigned. In **Add subject** or **Edit subject**, enter the usual **Classroom / venue** below Lecture and Lab. Enter a different room in a weekly slot only when needed. It appears in the timetable, calendar day details and pre-class reminders. Clear the weekly field to use the subject room again. Editing the venue affects every occurrence of that weekly slot. Times use India time and must fall on the same day. Adjacent classes may share a boundary. Overlapping sessions and assignments above the subject's weekly count are rejected.
3. Tap a class to edit it or use its menu to remove it. Restore linked cancellations before moving the class to a different day or subject, or before deleting it. A class linked to attendance history cannot be moved or removed.
4. Under **Date changes**, tap a specific day or the date heading. Add a named holiday to suspend the whole day, or choose **Cancel this class** to cancel just one occurrence. Reasons are optional for cancellations. A holiday takes precedence over individual cancellations. Removing a holiday reveals any previously cancelled sessions. Use the undo action in **All date changes** to restore an individual item.
5. Archived semesters are view-only. The server uses the semester's inclusive date range. Editing the range cannot exclude saved date changes or remove every occurrence of an assigned weekday.

Students land on **Home** with the current campus date selected. Use the week arrows, tap the date for a picker or use **Today** to return. Between semesters, jump to the next or previous term. Previously loaded data is available from Firestore's local cache. A student sees a cancelled session and its reason, while a holiday replaces the whole day.

### Timetable data

- `timetableSlots` stores one weekly class per document with cycle and subject IDs, weekday (Monday 1 through Sunday 7), start and end minutes after midnight, and a revision number.
- `timetableExceptions` stores one override per semester, ISO date and optional slot ID. A null slot denotes a holiday. A slot ID denotes a cancellation. The same daily occurrence is identified by slot ID and ISO day, including on days with several classes for the same subject.
- `manageTimetable` authorizes the admin, checks dates and revisions, then writes in a transaction with the semester document. Deploy the current Firestore rules and all functions together following the deployment section above.

## Attendance and calendar

Home displays the selected semester's combined attendance percentage, attended count, total and absences. Tap **By subject** for the graph. Both use the same subject totals.

**Admin > Overview** combines the active semester's recorded attendance across students. Each student-class pair counts once. The admin summary reads the semester's records and adjustment histories while open, so Firestore reads scale with class size. No extra database writes are needed.

Run `dart run tools/check_attendance.dart` for the aggregation checks.

- **Home** shows the schedule and semester totals for the selected day. Choose Present, Absent or Cancelled for each session. Tap a different status to correct a mark, or tap the selected status again to clear it. The progress ring counts marked sessions for that day. Students can change today and earlier dates during the active semester. Campus dates follow India time.
- **Calendar** shows a filled dot for a fully marked day, a half dot for partial marking, an outline for no marks and a dash for no scheduled class. Upcoming lectures have no mark yet. Select a day to see and edit its classes. Both Calendar and Subjects can display a past semester in read-only mode.
- **Subjects** shows attended and total lectures, the minimum, and how many lectures can be missed or must be attended. Select a subject and use **Edit base counts** for attendance from outside the daily log. The latest base replaces earlier bases. All dated marks are added on top. Reset both counts to zero to remove the base without erasing the history.
- Admins can open **People > a student > View attendance** to read the student's calendar, subject breakdowns and manual edit history.

### What counts

Present adds one to both attended and total. Absent adds one to total. Student cancellations count as completed marks but add nothing to the attendance ratio. Unmarked lectures, holidays and admin cancellations are excluded. A holiday or admin cancellation added later hides earlier marks for the affected sessions. Restoring the timetable brings those marks back.

For a subject with A attended out of T and a required percentage M, Daymark uses the exact difference `100 × A − M × T`. At or above the target, divide that difference by M and round down to find how many lectures can be missed. Below the target, divide the shortfall by `100 − M` and round up to find how many consecutive lectures are needed. A zero minimum has no limit. With a 100% minimum, a past absence makes the target unreachable by attendance alone. Percentages stay blank until there is at least one counted lecture.

### Storage and synchronization

Each document in `attendanceRecords` is identified by student UID, weekly slot ID and ISO date. It also includes the semester, subject, status and server update time. A second lecture with the same subject on a single date has its own slot ID. Each document in `attendanceAdjustments` is an immutable manual edit. The newest server commit supplies the current base. Pending local changes display immediately.

The app uses Firestore persistence on Android. Open a semester online before using its cached timetable offline. A pending label indicates unsynced changes. When reconnecting, writes are checked against current rules. For example, an edit reaching the server after the semester is archived may be rejected. Firestore then reverts that local change. For conflicting edits on separate devices, the last accepted write wins.

## Reminders

Deploy the updated Firestore rules before enabling reminders. Sign in as a student, open **Account > Reminders** and enable either or both alerts. On Android 13 and later, allow notifications when prompted.

- **Upcoming classes** alerts you 1 to 120 minutes before each unmarked lecture. The default is 10 minutes.
- **Attendance check** sends one evening reminder if lectures remain unmarked. Choose a time from 17:00 to 23:59. The default is 20:00.

All times follow India Standard Time. Both alerts start off. Use **Allow exact alarms** for more precise timing. Without this access Android can delay alerts. The app restores scheduled notifications after a reboot.

The app schedules the nearest 350 reminders within 28 days. Holidays, cancelled classes and lectures already marked are excluded. Changes to marks, settings and the timetable update the schedule while the app is open. Android also attempts a refresh about every six hours. If the device is offline or background work is restricted, existing reminders may reflect older data. Reopen the app online to refresh them.

Preferences sync through `notificationSettings/{uid}.reminders`. Broadcast announcements have separate settings. Signing out clears local lecture and attendance reminders.

## Icon package compatibility

The project uses a local copy of Lucide Icons 0.257.0 in `third_party/lucide_icons`. This Flutter SDK makes IconData final. The local declarations construct IconData directly with the original font package, family and code points. Keep the font and license with the source when copying the project.

## Appearance and accessibility

Daymark follows the Android light or dark theme and uses Roboto and Lucide icons. If the navigation labels do not fit, long-press an icon to read its label. Screen readers announce each destination and its selection state.

## Local source checks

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
- `lib/features/reminders/` plans alerts, schedules Android notifications and syncs student preferences.
- `lib/features/timetable/` contains weekly classes, date overrides, the admin editor and student schedule.
- `functions/index.js` exports account, catalog, timetable, dashboard and messaging functions. `firestore.rules` enforces client access.
- `functions/scripts/admin.js` is a local administrator tool excluded from function deployment.

Firebase configuration, admin credentials and signing keys are local and excluded from source control.

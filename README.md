# SetWise

**ASE 456 · Cross-Platform Development · Basil Wazwaz**

SetWise is a Flutter workout log for beginner and intermediate lifters. It saves routines and sets, tracks records at each exact rep count, and suggests a rep target for the next session.

- [VS Code ZIP](https://raw.githubusercontent.com/basilwaz/ASE-456-SetWise-App/downloads/SetWise-VSCode.zip)
- [Final presentation](presentation/SetWise-Final-Presentation.pptx)
- [15-minute demo and rehearsal guide](presentation/DEMO_GUIDE.md)
- [GitHub repository](https://github.com/basilwaz/ASE-456-SetWise-App)

## Run from VS Code

1. Extract the project and open the **SetWise** folder that contains `pubspec.yaml`. Install Flutter **3.38.9 or newer** and the **Flutter** extension in VS Code.
2. For Android, install Android Studio with its SDK and emulator. Create and start a virtual phone from **Device Manager**. Run `flutter doctor -v` to check setup and `flutter doctor --android-licenses` if the licenses need acceptance. This project uses the Android 36 compile SDK, Android Build-Tools 35.0.0, NDK 28.2.13676358, and a JDK at version 17 or later.
3. In VS Code, open a terminal and run `flutter pub get`. Click the device in the bottom status bar, select your running emulator, choose **SetWise (selected device)** in Run and Debug, and press **F5**.
4. To use a browser, choose **SetWise (Chrome)** and press **F5**. The launch configuration uses the same port each time so Chrome uses the same local storage.

Terminal equivalents:

```bash
flutter devices
flutter run -d <android-device-id>
flutter run -d chrome --web-port 7357
```

On macOS, iOS project files are included. Install Xcode, start an iOS simulator, and select it in VS Code. A physical iPhone requires Apple signing. The iOS build was not run for this delivery.

## What you can do

- Create an account, keep your session signed in, or continue as a guest. On signup, copy the recovery code. Use the code in **Forgot password?** or change a known password from **Profile**.
- Create, edit, and reorder routines. Log, edit, or delete sets, and leave and resume a saved draft. The rest timer supports pause, reset, and skip.
- In an active workout, open **Exercise guide** for start and finish photos for the five default exercises. Add a gallery photo or an HTTPS video link for any exercise.
- Search **History** by routine, by date, or both. **Progress** shows a labeled chart with point selection, exact-rep records, and the most reps at a chosen load.
- In **Progressive overload** or **Progress**, choose a training goal. The coach uses completed, non-sample sets. It starts at the low end of the range, suggests another rep at the current load, and only offers a small increase after matching work reaches the top of the range in two sessions. **Use this target** fills the workout form for you to review.
- **Profile** shows total workouts and sets and current and longest streaks. Real finished workout days count once. Sample sessions stay out of the coach and profile totals.

## Accounts and profile sharing

Accounts, passwords, and workouts are local to this device or browser origin. Passwords are stored as salted PBKDF2 hashes. Keep the recovery code because local password reset uses it. Sign-out clears the remembered session, and the account's workout data is still available on the same installation after sign-in. The app has no email reset or cross-device workout sync.

Profiles start private. Switching on **Public profile** makes the display name and aggregate stats visible in this installation. For a shareable web link, the repository includes a small optional Python and SQLite service. Switching the profile back to private removes a previously published link while that service is reachable. Published stats are a snapshot and can be refreshed by publishing again.

For a local web test of profile sharing, run these commands in separate terminals:

```bash
python3 server/profiles.py --bind 127.0.0.1 --port 8765
flutter run -d chrome --web-port 7357 --dart-define=SETWISE_PROFILE_SERVER=http://127.0.0.1:8765
```

Create an account, turn on **Public profile**, select **Publish profile totals**, and copy the returned link. To share between devices, host the service at an HTTPS domain with a persistent SQLite file and use that origin as `SETWISE_PROFILE_SERVER` in the Flutter build. Varying the origin creates a separate profile service. The default setup needs no server, API key, or AI subscription.

## Checks and builds

```bash
flutter analyze
flutter test
flutter build web
flutter build apk --debug
```

The analyzer and eight Flutter tests passed. The final workout flow was exercised in Chromium at 412 and 1100 CSS pixels. An Android x86-64 debug APK was built and installed on an API 25 emulator. That check covered guest mode, opening an active workout, and viewing the exercise guide. The app is packaged as source for class use. The debug APK command is for emulator or development use. The project is not distributed through an app store.

## Code and credits

- `lib/main.dart` contains the main screens, workout editing, navigation, and rest timer.
- `lib/models.dart`, `lib/store.dart`, and `lib/coaching.dart` contain records, device storage, and rep and streak rules.
- `lib/accounts.dart`, `lib/sign_in.dart`, `lib/profile.dart`, and `lib/profile_service.dart` handle signed-in and guest profiles, recovery, visibility, and optional publishing.
- Built-in exercise photos and cues are from [Free Exercise DB](https://github.com/yuhonas/free-exercise-db). The source license is in [assets/exercises/LICENSE.txt](assets/exercises/LICENSE.txt).

d

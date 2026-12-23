# Dashavataram 2027 Planner

Interactive Flutter version of the printable planner, for Android and the web. No AI. Entries stay on the device unless you set up Firebase and sign in.

## Get the app on your phone
1. Push this folder to the `main` branch.
2. Open the repo's **Actions** tab and wait for **Build app** to turn green.
3. Open the run, download **dashavataram-apk**, unzip it and install the APK.

## Google sign-in and sync (optional)
Fill in `assets/data/firebase.json` from your Firebase project and publish `firestore.rules` there. These values are identifiers, not passwords; the rules are what protect the entries. Voice notes are never uploaded.

## Run it on your PC (optional)
Run `bash native/setup_android.sh` once, then `flutter run`.

## Where things are
- `assets/data/planner.json`: morals, prompts, month text and colours. Edit wording here.
- `assets/art`, `assets/stories`: month art and Telugu story images.
- `lib/data.dart`: content and saving. `lib/style.dart`: borders, muggu and gopuram. `lib/pages.dart`: screens.
- `tool/extract_content.py`: rebuilds the assets from the PDF.

## Notes
- `tool/debug.keystore` is a throwaway test key. Do not publish with it; create a private Play Store key and keep it out of the repo.
- Uninstalling the app deletes its entries unless Android has backed them up.
- Fonts download once on first launch, then stay cached.

# Dashavataram 2027 Planner

Interactive Flutter version of the printable planner. No AI and no server: entries stay in the app's storage on the phone.

## Get the app on your phone
1. Push this folder to the `main` branch.
2. Open the repo's **Actions** tab and wait for **Build APK** to turn green.
3. Open the run, download **dashavataram-apk**, unzip it and install the APK.

## Run it on your PC (optional)
Run `flutter create --platforms=android --project-name dashavataram_planner .` once, then `flutter run`.

## Where things are
- `assets/data/planner.json`: morals, prompts, month text and colours. Edit wording here.
- `assets/art`, `assets/stories`: month art and Telugu story images.
- `lib/data.dart`: content and saving. `lib/style.dart`: borders, muggu and gopuram. `lib/pages.dart`: screens.
- `tool/extract_content.py`: rebuilds the assets from the PDF.

## Notes
- `tool/debug.keystore` is a throwaway test key. Do not publish with it; create a private Play Store key and keep it out of the repo.
- Uninstalling the app deletes its entries unless Android has backed them up.
- Fonts download once on first launch, then stay cached.

# SpaceTag

Give each macOS Space (desktop) a name. The name shows:

- in Mission Control (four-finger swipe up), on top of the "Desktop N" caption
- in the menu bar, for the Space you are on
- in the middle of the screen for a moment after you switch Spaces (can be turned off).
  It does not show when you go to a full-screen app.

## Build and install

```sh
./build.sh install     # builds, removes old copies, copies to /Applications, launches
```

Then allow it in **System Settings → Privacy & Security → Accessibility**.
The app needs this to read where Mission Control draws each Space.
Without it, the app shows one line with all names under the Spaces bar.

macOS ties the Accessibility grant to the app's signature.

### Keep the Accessibility grant across builds

Make a self-signed signing certificate once per Mac:

1. Open **Keychain Access** → **Keychain Access → Certificate Assistant → Create a Certificate…**
2. Name: `SpaceTag Dev`. Identity Type: **Self Signed Root**. Certificate Type: **Code Signing**.
3. Run `./build.sh install` and allow Accessibility one last time.
   If macOS asks whether `codesign` may use the key, click **Always Allow**.

After that, each build has the same signature, and the grant stays.
Without the certificate, `build.sh` signs ad hoc, and you must allow Accessibility after each install.
To use it on another Mac, export it from Keychain Access as `.p12` and import it there.

### Installer for another Mac

```sh
./build.sh dmg         # builds build/SpaceTag-<version>.dmg
```

On the other Mac (Apple Silicon only):

1. Open the `.dmg` and drag **SpaceTag** onto **Applications**.
2. Open SpaceTag. The app is not notarized, so macOS blocks it the first time.
   Go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. Allow it in **Privacy & Security → Accessibility**.

## Use

Click the name in the menu bar → click a Space → type a name (emoji works).
Leave the name empty to remove it.

## How it works

```
 every 150 ms                       while Mission Control is open (every 70 ms)
┌───────────────────────┐  open   ┌────────────────────────────────────────────┐
│ Window list: Dock has │ ──────▶ │ Dock AX tree: mc → mc.display → mc.spaces  │
│ full-screen window at │         │ → mc.spaces.list → one button per Space    │
│ layer 18/20?          │         └────────────────────────────────────────────┘
└───────────────────────┘                          │ button i  ↔  Space i
                                                   ▼ (same order as CGSCopyManagedDisplaySpaces)
                                   ┌────────────────────────────────────────────┐
                                   │ Name pill windows (made at launch, alpha 0)│
                                   │ move over each button's caption, alpha 1   │
                                   └────────────────────────────────────────────┘
```

- Names are saved in `UserDefaults` (`local.spacetag`), keyed by Space UUID.
  They stay with a Space when you reorder Spaces in Mission Control.
- Space data comes from private CoreGraphics calls (`CGSCopyManagedDisplaySpaces`,
  `CGSGetActiveSpace`). A future macOS update can break them.

## Debug

```sh
defaults write local.spacetag debugLog -bool true   # log Spaces bar frames
tail -f ~/Library/Logs/SpaceTag.log
```

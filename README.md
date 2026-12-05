# DataSwipe

An iPhone app for sorting through your photos Tinder-style:
**swipe left = delete, swipe right = keep.**

Nothing is deleted until you tap the trash can at the top. iOS then asks for confirmation,
and the photos go to "Recently Deleted", where you can restore them for 30 days.

## What the app can do (version 0.1)

- Access your photo library, in random order by default (or newest/oldest first via the menu at the top)
- Swipe or use the buttons to keep or delete
- Undo button
- Delete all marked photos at once

## Requirements

- Mac with **Xcode 16 or newer**
- iPhone with **iOS 17 or newer**
- An Apple ID (a free one is enough)

## First install on your iPhone

1. Clone the repo, ideally into `~/Projects` (not Desktop or Documents, otherwise the
   automatic reinstall can't access the folder later):
   ```bash
   mkdir -p ~/Projects && cd ~/Projects
   git clone https://github.com/LunaMooncraft/DataSwipe.git
   open DataSwipe/DataSwipe.xcodeproj
   ```
2. In Xcode, click **DataSwipe** (blue icon) on the left, then **Signing & Capabilities**.
   Under **Team**, pick your Apple ID (sign in via "Add an Account…" if needed).
   If Xcode says the bundle ID is already taken: enter your own **Bundle Identifier** and use
   the same value for `BUNDLE_ID` in `scripts/reinstall.sh`.
3. Connect your iPhone with a cable and trust the Mac.
4. Turn on **Developer Mode** on the iPhone:
   Settings → Privacy & Security → Developer Mode → on (the iPhone restarts).
5. In Xcode, pick your iPhone as the run destination at the top and click ▶︎ (Run).
6. On first launch on the iPhone: Settings → General → VPN & Device Management →
   trust your Apple ID.

## Automatic reinstall (every 7 days)

With a free Apple ID, the app stops launching after 7 days. The script
`scripts/reinstall.sh` rebuilds the app, gets a fresh 7-day profile and reinstalls it.
**Your data in the app is kept.**

One-time setup:

1. Connect your iPhone to the Mac with a cable once, unlock it, and open
   **Window → Devices and Simulators** in Xcode (⇧⌘2). Once your iPhone shows up there,
   unplug the cable. If it stays in the list with a small globe icon 🌐, it also works over Wi-Fi,
   as long as the iPhone and the Mac are on the same network. (Older Xcode versions have a
   **Connect via network** checkbox there instead; newer ones do this automatically.)
2. In Terminal:
   ```bash
   cd ~/Projects/DataSwipe
   scripts/setup-auto-reinstall.sh
   ```
   The script asks for your iPhone's name and sets up a background job.
3. Test it:
   ```bash
   scripts/reinstall.sh --force
   ```

From then on, your Mac checks every day at 12:00 whether the last install was at least 5 days
ago and reinstalls if so. If the Mac is asleep at 12:00, it catches up when it wakes.
If something goes wrong (e.g. the iPhone can't be reached), you get a notification on the Mac
and it tries again the next day.

- View the log: `cat ~/Library/Logs/DataSwipe-reinstall.log`
- Turn it off: `scripts/setup-auto-reinstall.sh --remove`

## Planned features

- [ ] Remember progress, filter by month or album, show how much storage was freed
- [ ] Swipe up to sort photos into albums
- [ ] Detect duplicates and very similar photos
- [ ] Sort files too: pick a folder in the Files app (e.g. iCloud Drive) and swipe through its files

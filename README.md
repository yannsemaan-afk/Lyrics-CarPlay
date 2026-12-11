# Car Lyrics

Synced Spotify lyrics on CarPlay, your Lock Screen and the Dynamic Island, shown as a Live Activity.
This is a personal app: you sideload it with a free Apple ID, and you don't need a Mac.

**You'll need:** an iPhone on iOS 26 or later (CarPlay only shows Live Activities from iOS 26), Spotify Premium (Spotify requires it for developer apps), a Windows PC and a free GitHub account.

---

## 1. Create a Spotify developer app (5 min)
1. Go to https://developer.spotify.com/dashboard and log in with your Spotify account.
2. Click **Create app**.
   - Name: `Car Lyrics` (anything works)
   - Redirect URI: `carlyrics://callback` (type it exactly like this, then click **Add**)
   - API: tick **Web API**
3. Save the app, open **Settings** and copy the **Client ID**. You'll paste it into the app later.

## 2. Build the app on GitHub (10 min)
1. Create a new repository on GitHub. Make it **public** so the macOS build minutes are free.
2. Upload everything in this folder, including the hidden `.github` folder.
   The easiest way: on the repo page click **Add file → Upload files**, drag the files in, then **Commit**.
   > If the web uploader skips `.github`, create the file `.github/workflows/build.yml` by hand
   > (**Add file → Create new file**) and paste in its contents.
3. Open the **Actions** tab. The **Build IPA** run should start (if it doesn't, click it, then **Run workflow**).
4. After about 5 to 10 minutes it should turn green. Open the run and download the **CarLyrics-ipa** artifact.
   Unzip it to get `CarLyrics.ipa`.

If the build fails, copy the red error lines and send them to Claude to fix.

## 3. Install it on your iPhone with Sideloadly (Windows)
1. Install **iTunes** and **iCloud** from Apple's website. Use the non–Microsoft Store versions if Sideloadly asks for them.
2. Install **Sideloadly** from https://sideloadly.io.
3. Plug in your iPhone and tap **Trust** on the phone.
4. In Sideloadly, drag in `CarLyrics.ipa`, enter your Apple ID and click **Start**.
5. On the iPhone:
   - **Settings → Privacy & Security → Developer Mode → On** (the phone will restart)
   - **Settings → General → VPN & Device Management →** your Apple ID **→ Trust**

⚠️ Apps signed with a free Apple ID expire after **7 days**. Re-run Sideloadly to renew it
(Sideloadly can also refresh it automatically over Wi-Fi if you leave it running on your PC).

## 4. Use it
1. Open **Car Lyrics**, paste your Client ID and tap **Connect Spotify**.
2. Play something on Spotify, then tap **Start** in Car Lyrics.
3. The lyrics show up on your Lock Screen and, once your iPhone is connected, on the CarPlay dashboard.
   - If they don't appear on CarPlay: **Settings → General → CarPlay →** your car, and make sure Live Activities are allowed.
   - If they don't appear at all: **Settings → Car Lyrics → Live Activities → On**.
4. If the lines feel early or late, adjust **Timing** in the app.
5. Tap **Stop** when you're done. The app keeps itself awake with silent audio, so it uses a bit of battery while it's running.

## Good to know
- Lyrics come from LRCLIB (free and community-made), so some songs won't have synced lyrics.
- iOS can still end a Live Activity after about 8 hours. Just tap Start again.
- Lyrics are best followed by passengers. Keep your eyes on the road.

## Files
| Path | What it does |
|---|---|
| `App/SpotifyAuth.swift` | Spotify login (PKCE) and token refresh |
| `App/SpotifyAPI.swift` | Fetches what's currently playing |
| `App/LRCLib.swift` | Gets synced lyrics and parses LRC timestamps |
| `App/LyricsEngine.swift` | Works out the current line and updates the Live Activity |
| `App/KeepAlive.swift` | Silent background audio so the app keeps running |
| `Widget/LyricsLiveActivity.swift` | How the lyrics look on CarPlay, the Lock Screen and the Dynamic Island |
| `project.yml` | Project definition (XcodeGen turns it into an Xcode project in the cloud) |
| `.github/workflows/build.yml` | Builds the unsigned `.ipa` on GitHub's Macs |

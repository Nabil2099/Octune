# Octune

Octune is a deep-water themed music player built with Flutter. It combines a local device music library with YouTube Music search through FastAPI and on-device audio streaming.

The app includes a dark visual style, mini and full-screen player controls, synced/plain lyrics, queue management, favorites, playlists, sleep timer options, playback speed and pitch controls, equalizer support, dynamic Now Playing colors from album artwork, and a local library organized by songs, albums, artists, favorites, and playlists.

## Tech Stack

- Flutter 3.29+ and Dart 3.7+
- Flutter BLoC and Equatable for feature state management
- GoRouter for navigation
- just_audio and audio_service for playback
- Sembast for cross-platform local persistence
- FastEmbed with `sentence-transformers/all-MiniLM-L6-v2` for backend ML recommendations
- on_audio_query for reading local audio files
- FastAPI backend for search, metadata, lyrics, and recommendations
- ytmusicapi, youtube_explode_dart, and LRCLIB for metadata, on-device streaming, and lyrics lookup

## Project Structure

```text
lib/
  core/                 App routing, theme, utilities
  data/                 Models, local database, repositories, YouTube API client
  presentation/         Pages, player UI, and reusable widgets
  features/             Feature BLoCs, events, states, and domain logic
  services/             Audio services

backend/
  main.py               FastAPI app
  models/               API response schemas
  services/             YouTube Music, lyrics, and recommendation services
```

## Requirements

Install these before running the project:

- Flutter SDK 3.29 or newer
- Dart SDK 3.7 or newer, included with Flutter
- Android Studio or Xcode if you want to run on mobile
- Python 3.11 or newer for the backend
- A device or emulator with audio files if you want to test local library scanning

## Install Dependencies

Install Flutter dependencies:

```bash
flutter pub get
```

Install backend dependencies:

```bash
cd backend
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

On Windows, activate the virtual environment with:

```powershell
.\.venv\Scripts\activate
```

## Run The Backend

Start the FastAPI server from the `backend` directory:

```bash
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

Check that it is running:

```bash
curl http://127.0.0.1:8000/
```

You should see:

```json
{"status":"ok","service":"octune-api"}
```

## Run The Flutter App

From the project root:

```bash
flutter run
```

To choose a specific device:

```bash
flutter devices
flutter run -d <device-id>
```

The Flutter app uses the temporary staging backend by default in debug,
release, and across all platforms:

```txt
https://api.octune.tech
```

To use a local backend on a physical Android device over USB, forward the backend port and pass an explicit override:

```bash
adb reverse tcp:8000 tcp:8000
flutter run --dart-define=OCTUNE_API_URL=http://127.0.0.1:8000
```

If the phone is not connected through ADB and you want to use a local backend, pass your computer's LAN address explicitly:

```bash
flutter run --dart-define=OCTUNE_API_URL=http://YOUR_LAN_IP:8000
```

The app resolves YouTube audio when playback or a download starts. It uses a
public Invidious API if native extraction fails. Set
`--dart-define=OCTUNE_INVIDIOUS_URL=https://your-invidious-instance` to use
another instance.

## Staging API

Temporary staging backend:

```txt
https://api.octune.tech
```

All builds use this URL by default unless `OCTUNE_API_URL` is provided.

Override:

```bash
flutter run --dart-define=OCTUNE_API_URL=https://your-api-url
flutter build apk --release --dart-define=OCTUNE_API_URL=https://your-api-url
```

This staging URL currently depends on the developer laptop running the backend
behind Cloudflare Tunnel.

## Lyrics Layer

Octune fetches lyrics through the backend `GET /lyrics` endpoint. The backend uses LRCLIB as the v1 provider, so no API key or extra environment variable is required.

Example backend request:

```bash
curl "http://127.0.0.1:8000/lyrics?id=dQw4w9WgXcQ&title=Song&artist=Artist&duration=210"
```

The response is normalized as:

```json
{
  "status": "synced",
  "plain_text": "Full lyrics text",
  "synced_lines": [{"start_ms": 1200, "end_ms": 3400, "text": "Line"}],
  "provider": "lrclib",
  "language": null
}
```

Flutter caches lyrics in Sembast for offline repeat access. Found lyrics expire after 30 days, while not-found results expire after 7 days to avoid repeatedly hammering the provider. Local tracks are matched by metadata only; Octune does not fingerprint audio.

## Useful Commands

Analyze the project:

```bash
flutter analyze
```

Run tests:

```bash
flutter test
```

Regenerate app icons:

```bash
dart run flutter_launcher_icons
```

Regenerate splash screens:

```bash
dart run flutter_native_splash:create
```

Build an Android APK:

```bash
flutter build apk
```

## Main Features

- Scan and sync local audio files from the device
- Browse library songs, favorites, albums, artists, and playlists
- Create playlists and mark songs as favorites
- Search local music and YouTube Music from one search screen
- Play local tracks and streamed YouTube Music tracks
- Mini player and full player sheet
- Synced and plain lyrics panel in the full player
- Queue panel, playback controls, and media notification support
- Sleep timer choices
- Playback speed and pitch controls
- Equalizer UI where platform support is available
- Dynamic Now Playing colors based on current track artwork
- Personalized recommendations generated by the Python backend from favorites, play history, play count, and song metadata embeddings
- Backend recommendation endpoint powered by a pretrained embedding model

## Improvement Ideas

1. Strengthen recommendations
   - Store skip events, completion percentage, listening time of day, and explicit dislikes so the model can learn negative feedback too.
   - Add hybrid recommendations that blend local library matches with YouTube Music discovery.
   - Consider adding an audio embedding model such as MusicNN later if the backend starts receiving audio feature data.

2. Persist user settings
   - Save dynamic color, playback speed, pitch, equalizer, and sleep timer preferences instead of keeping them only in memory.

3. Improve offline and loading states
   - Add clearer messages when the backend is offline, YouTube stream extraction fails, or the local library is empty.
   - Add retry buttons for failed search and stream requests.

4. Add tests around the core flows
   - Unit test repositories, API error mapping, queue behavior, and settings state.
   - Add widget tests for search, library tabs, mini player, and full player controls.

5. Polish playback behavior
   - Add repeat modes, shuffle persistence, queue editing, and better handling when a YouTube stream URL expires.
   - Consider caching metadata and thumbnails for recently played YouTube tracks.

6. Improve playlist management
   - Add rename, delete, reorder, and remove-song actions.
   - Support mixed playlists with both local and YouTube Music tracks.

7. Add onboarding
   - First-run screens can explain storage permission, backend setup, and how local and YouTube Music search work.

8. Prepare for release
   - Add app signing docs, release build steps, privacy notes, and platform-specific limitations.
   - Review YouTube Music usage and distribution requirements before publishing.

9. Refine UI consistency
   - Align card radii, spacing, and typography across screens.
   - Add responsive layouts for tablets, desktop, and web.
   - Replace temporary settings text with actionable release/build controls or remove it from the app UI.

10. Add data migration tools
   - Add import/export for playlists, favorites, and listening history so users can keep their data across reinstalls.

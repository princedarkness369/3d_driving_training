# Driving Track 3D

Driver training management and 3D driving simulator for Aqaba, Jordan.

| Folder | Contents |
|---|---|
| `backend/` | FastAPI + SQLAlchemy async API and readiness engine |
| `geospatial_pipeline/` | OpenStreetMap to metric 3D world (`aqaba_ayla_world.json`) |
| `simulator_3d/` | Three.js + Vite driving simulator |
| `frontend_flutter/` | Flutter app (screens S-01 to S-10) |

All commands are for PowerShell, starting in this folder.

## 0. Install once

- Python 3.12 (tick "Add python.exe to PATH")
- Node.js LTS
- PostgreSQL 16 with pgAdmin 4
- Flutter (already installed). Turn on Windows Developer Mode: `start ms-settings:developers`
- Windows desktop builds: Visual Studio with "Desktop development with C++" (include the ATL
  component), the NuGet CLI on PATH, and the WebView2 runtime
- Android builds: Android Studio / SDK

Check with `flutter doctor`.

## 1. Database (you do this in pgAdmin 4)

1. Create the database `driving_track_3d`.
2. Open its Query Tool, load `backend/schema.sql` and run it. It creates the 9 tables and
   inserts the 3 Aqaba scenarios.

If the tables already exist, do not run it again. Use the check in step 2 instead.
The application never creates or alters tables.

## 2. Backend

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
notepad .env              # replace YOUR_PASSWORD (encode @ as %40, # as %23)
python check_schema.py    # read-only comparison with your database
python seed_demo_data.py  # optional demo accounts; prints their password
pytest
uvicorn app.main:app --reload
```

- API docs: http://127.0.0.1:8000/docs
- Health: http://127.0.0.1:8000/health

If PowerShell blocks activation: `Set-ExecutionPolicy -Scope Process RemoteSigned`.

`.env` already holds a random `JWT_SECRET_KEY` and `INSTRUCTOR_INVITE_CODE`. Instructors type
that code when registering. Never commit or share `.env`.

## 3. Map data

A built-in approximate Aqaba layout is already generated. To use real OpenStreetMap data:

```powershell
cd geospatial_pipeline
python osm_to_3d_world.py            # falls back to built-in data if Overpass is unreachable
python osm_to_3d_world.py --offline  # restore the built-in layout
```

Scenario spawn points and checkpoints (`simulator_3d/src/config.js`) are tuned to the built-in
layout. With live data they are moved to the nearest road, so drive each scenario once and adjust
them before a demonstration.

## 4. Simulator

```powershell
cd simulator_3d
npm install
npm test        # driver bot: compliant run = 100, violations detected
npm run dev     # http://localhost:5173 for browser testing
npm run build   # builds and copies into frontend_flutter/assets/simulator_3d
```

Keys: WASD or arrows, Q/E indicators, C camera.
Browser options: `?scenario=aqaba_corniche_coastal&camera=COCKPIT&time=SUNSET&npc=LOW`.

Run `npm run build` before building the app so the simulator is bundled. Without a bundle the app
loads it from the `npm run dev` server.

## 5. Flutter app

```powershell
cd frontend_flutter
flutter pub get
flutter test
flutter run -d windows
flutter run -d <android-device-id>    # see: flutter devices
```

URLs live in `lib/core/config/api_config.dart`. The defaults work for Windows and the Android
emulator. For a real phone or tablet on the same Wi-Fi, start the API with
`uvicorn app.main:app --host 0.0.0.0` and run:

```powershell
flutter run --dart-define=API_BASE_URL=http://<your-pc-ip>:8000
```

Do this only on a network you trust: development builds use plain HTTP. Release builds require
HTTPS for any server other than the device itself.

## Security

- Bcrypt (cost 12) password hashes; JWT expires after 8 hours; roles are read from the database.
- Trainees read only their own data; instructors only trainees who have a lesson with them.
- Instructor sign-up needs the invite code; failed logins are rate limited (per server process).
- Simulator scores are recalculated by the server from the violation list. The list itself comes
  from the device, so results are not proof against a modified client.
- The app keeps the token and offline copies in the platform's encrypted storage.

## Differences from the specification

- No `alembic/` or `docker-compose.yml`: the database is managed by hand in pgAdmin 4.
- Section 7.1 roundabout cross product: `p.x*vz - p.z*vx` is negative for correct
  counter-clockwise travel in this coordinate system, so the code uses the opposite sign.
- Missing indicator costs 5 points (section 7.1); the chapter 8 example shows 10.
- Violation codes not named in the document: `OFF_ROAD`, `NPC_COLLISION`, `YIELD_CUTOFF`,
  `ROUNDABOUT_DIRECTION`, `WRONG_WAY`.
- Extra endpoints: `/auth/me`, `/readiness/history`, `GET /simulator/runs`.
- 3D objects are built in code; there are no GLB models or image textures.
- The weakness recommendation text is English only, as written in chapter 9.
- Desktop: Windows only (not macOS or Web).

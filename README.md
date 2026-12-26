<p align="center">
  <img src="Yield/Assets.xcassets/AppIcon.appiconset/Yield%20Icon-iOS-Default-1024%401x.png" width="120" alt="Yield app icon">
</p>

<h1 align="center">Yield</h1>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-27.0%2B-blue" alt="iOS 27.0+">
  <img src="https://img.shields.io/badge/Swift-5-orange" alt="Swift 5 language mode">
  <img src="https://img.shields.io/badge/code-MIT-green" alt="MIT License">
</p>

<p align="center">
  Yield is an iOS foraging, wildlife and fishing log. Save your spots, record what you find (or don't), and see what's likely in season near you.
</p>

## Screenshots

| Today | Map | Identify |
| --- | --- | --- |
| <img src="Screenshots/Today.png" width="200"> | <img src="Screenshots/Map.png" width="200"> | <img src="Screenshots/Identify.png" width="200"> |

| Insights | Spot | Species |
| --- | --- | --- |
| <img src="Screenshots/Insights.png" width="200"> | <img src="Screenshots/Spot.png" width="200"> | <img src="Screenshots/Species.png" width="200"> |

## Features

- **Spot logging:** pin spots, log finds and empty visits across fungi, plants, animals and fish, and see reliability scores for each spot
- **Teach me this spot:** see which species are commonly sighted around a location
- **Identification:** match up to 5 photos, or identify animal sounds from the microphone, an audio file or a video
- **Seasonal insight:** likely species this week and month, a season heatmap, a yearly almanac and reminders
- **Species library:** search species and read notes on edibility, lookalikes and habitat where available
- **Trips:** record your route in the background, follow it in a Live Activity and Dynamic Island, and replay it later. The Live Activity has Log, Pin, Camera and End trip shortcuts. Trips end automatically after 2 hours of inactivity or 8 hours in total
- **Field mode:** bigger buttons and text
- **Settings:** light or dark appearance, metric or imperial units, strict matching, reminder toggles and auto-deletion of old trips
- **Maps and your data:** bundled map tiles when there's no connection, JSON backup and restore, CSV and GPX export
- **Offline:** logging, identification, species notes, insights and trip recording need no connection. Maps switch to less detailed bundled tiles when offline

## Privacy

Your log is stored on your device, and identification runs on-device. When online, maps come from Apple MapKit and some species photos load from the web. 

## Tech Stack and Architecture

| Area | Frameworks |
| --- | --- |
| UI | SwiftUI, UIKit bridges, Swift Charts |
| Data | [GRDB.swift](https://github.com/groue/GRDB.swift), SQLite |
| Maps and location | MapKit, Core Location |
| Machine learning | Core ML, Vision, Accelerate |
| Media | AVFoundation, PhotosUI |
| System | ActivityKit, WidgetKit, UserNotifications, Network |

Shared state lives in `@Observable` objects (such as `SpotStore` and `LocationManager`) passed through the SwiftUI environment. A read-only `reference.sqlite` holds species data, and a separate database in Application Support holds your log.

## Requirements

- Apple silicon Mac with macOS Tahoe 26.6 or later
- Xcode 27 or later
- iOS or iPadOS 27.0 or later (iPhone and iPad)
- Swift 5 language mode
- [Git LFS](https://git-lfs.com), for the species database (about 129 MB)

## Installation

```bash
git lfs install
git clone https://github.com/ErzChen/Yield.git
cd Yield
open Yield.xcodeproj
```

### Signing and capabilities

1. Select your Development Team for both the `Yield` and `YieldWidgetExtension` targets.
2. Change the bundle identifiers from `com.erzchen.Yield` and `com.erzchen.Yield.YieldWidget` to your own. The widget's identifier must start with the app's.

### Permissions

| Permission | Used for |
| --- | --- |
| Location | Nearby spots, seasonal results and trip routes (including in the background) |
| Camera | Photo identification |
| Microphone | Sound identification |
| Notifications | Season and trip reminders |

## Building and Running

In Xcode, choose the `Yield` scheme and a simulator or device, then press `Cmd + R`. Use a physical device for the camera.

To build from the command line:

```bash
xcodebuild -project Yield.xcodeproj -scheme Yield \
  -destination 'generic/platform=iOS Simulator' build
```

## Credits

- **Species photos:** iNaturalist contributors (CC0, CC BY, CC BY-SA, CC BY-NC, CC BY-NC-SA)
- **Species names and sighting patterns:** iNaturalist
- **Satellite imagery:** ESA WorldCover Sentinel-2 2021 RGB composite (CC BY 4.0)
- **Land cover overlay:** MODIS MCD12C1
- **Sound model:** Perch 2.0 by Google (Apache 2.0), with a classifier trained for Yield
- **Training data:** iNaturalist, GBIF, Mushroom Observer, Xeno-canto and Wikimedia Commons (Creative Commons licences, some non-commercial); ESC-50 by Karol J. Piczak (CC BY-NC)
- **Libraries and fonts:** GRDB.swift (MIT); Besley and Manrope (SIL OFL)
- **Category images:** Unsplash

Individual creators are listed in `Yield/Resources/training_credits.txt`.

## License

The source code is released under the [MIT License](LICENSE). Bundled photos, data, models, imagery and fonts keep their own terms.
# infsoft Location Detection SDK

 [![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Finfsoft-org%2Finfsoft-location-detection%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/infsoft-org/infsoft-location-detection)
 [![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Finfsoft-org%2Finfsoft-location-detection%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/infsoft-org/infsoft-location-detection)

Use the infsoft location detection SDK to collect device sensor data, send it to the location calculation service, and receive calculated user positions for indoor and outdoor positioning.
This repo is a wrapper around the distributed binary sdk for usage with the Swift Package Manager.

## Overview

`location_detection` is a framework for iOS and macOS that coordinates local sensors and forwards their data to the infsoft positioning backend. The framework periodically emits ``UserLocation`` values through the callback passed to ``UserLocationManager/initialize(handler:config:)``.

The SDK can use the following sensor inputs, depending on configuration, device support, and app permissions:

| Sensor | iOS | macOS |
| --- | --- | --- |
| ARKit camera motion | ✓ | – |
| GPS / Core Location | ✓ | ✓ |
| BLE beacon ranging | ✓ | ✓ |
| UWB accessory ranging with Nearby Interaction | ✓ | – |
| Barometer pressure | ✓ | – |
| Compass heading | ✓ | – |

On macOS, Core Location cannot range beacons (`CLLocationManager.isRangingAvailable()` is false), so the SDK reads the iBeacon frames of ``SdkConfiguration/iBeaconId`` from a CoreBluetooth scan and reports one mean RSSI per beacon and second, as ranging does on iOS. It needs the Bluetooth permission only.

On macOS, enabling AR or UWB reports ``Permissions/arKit`` or ``Permissions/uwb`` through ``UserLocationManager/getNonGrantedPermissions()``; barometer and compass are skipped silently, as on iOS devices without these sensors.

The host app remains responsible for requesting user permissions before initializing the SDK. The SDK checks permission state, starts only the scanners that are available, and exposes missing permissions through ``UserLocationManager/getNonGrantedPermissions()``.

## Installation

Use the public [Swift Package Index](https://swiftpackageindex.com/infsoft-org/infsoft-location-detection).
The package repository points to the published binary framework and is updated with each SDK release.

In Xcode, choose **File > Add Package Dependencies**, enter `https://github.com/infsoft-org/infsoft-location-detection.git`, and select version `2.0.0` or newer.

The package has two products: `location_detection`, and for an AR view on iOS `location_detection_ar`, which brings `location_detection` along. An app that only locates adds the first one only.

## Usage

Import the framework and create a configuration with your API key:

```swift
import location_detection

let config = SdkConfiguration(
    apiKey: "YOUR_API_KEY",
    arCameraEnabled: true,
    gpsEnabled: true,
    bleEnabled: true,
    uwbEnabled: true,
    barometerEnabled: true,
    compassEnabled: true,
    language: "en",
    iBeaconId: UUID(uuidString: "<your custom iBeacon id>")! // only required if you are not using infsoft's hardware
)
```

Initialize the manager on the main actor and keep the returned instance for as long as location detection should continue:

```swift
private var locationManager: UserLocationManager?

@MainActor
func startLocationDetection() {
    locationManager = UserLocationManager.initialize(
        handler: { location in
            Task { @MainActor in
                print(location.latitude, location.longitude, location.level)
            }
        },
        config: config
    )
}
```

Stop the SDK when location detection is no longer needed:

```swift
Task {
    await locationManager?.stop()
}
```

### Permissions

Request permissions in the app before calling ``UserLocationManager/initialize(handler:config:)``. The SDK does not present permission prompts itself.

Add the required usage descriptions to the app target's `Info.plist` for the sensors you enable:

- `NSLocationWhenInUseUsageDescription` for GPS and, on iOS, BLE beacon ranging.
- `NSBluetoothAlwaysUsageDescription` for BLE and UWB accessory scanning.
- `NSCameraUsageDescription` for ARKit camera motion.
- `NSNearbyInteractionUsageDescription` for UWB accessory ranging.
- `NSMotionUsageDescription` if the app uses motion features that require it in the target deployment environment.

On macOS, sandboxed apps additionally need the `com.apple.security.personal-information.location` and `com.apple.security.device.bluetooth` entitlements (and `com.apple.security.device.camera` if requesting camera access).

Request runtime access in your app flow before SDK initialization. For example, request Core Location and camera access from the sample app or onboarding screen, then call ``UserLocationManager/initialize(handler:config:)`` after the user has answered.

After initialization, inspect missing permissions, e.g., to show the user a banner:

```swift
Task {
    let missing = await locationManager?.getNonGrantedPermissions() ?? []
    print(missing.map(\.rawValue).joined(separator: ", "))
}
```

### Configuration

Use ``SdkConfiguration`` to control which sensors are active.

- ``SdkConfiguration/apiKey``: API key used for backend requests.
- ``SdkConfiguration/identifier``: Optional identifier sent with requests, useful for debugging purposes, so infsoft can correlate your specific requests.
- ``SdkConfiguration/arCameraEnabled``: Enables ARKit motion collection.
- ``SdkConfiguration/gpsEnabled``: Enables Core Location GPS data.
- ``SdkConfiguration/bleEnabled``: Enables BLE beacon ranging.
- ``SdkConfiguration/uwbEnabled``: Enables UWB accessory ranging through CoreBluetooth and Nearby Interaction.
- ``SdkConfiguration/barometerEnabled``: Enables pressure readings when the device supports barometer data.
- ``SdkConfiguration/compassEnabled``: Enables compass heading readings when available.
- ``SdkConfiguration/language``: Language code sent to the backend, this localizes the metadata information.
- ``SdkConfiguration/photoPositioningEnabled``: Enables the exact position from photos (iOS), see below; off by default.
- `SdkConfiguration/iBeaconId`: UUID used as constraint for iBeacon ranging, only required to be set, when custom hardware is used.

Disabled sensors are not started and are marked disabled in debug sensor output.

### Location Updates

The SDK calls the initialization handler with a ``UserLocation`` each time the backend returns a valid calculated position.

A location contains:

- ``UserLocation/latitude`` and ``UserLocation/longitude`` in WGS84 decimal degrees.
- ``UserLocation/level`` for indoor floor / level selection.
- ``UserLocation/accuracyInMeters`` with the backend accuracy estimate.
- ``UserLocation/visualFix`` and ``UserLocation/height`` with an exact position from photos.
- ``UserLocation/meta`` with building, space, source, timestamp, subscription, and map API key metadata, this is localized to the configured language.

The callback can arrive from SDK work, so dispatch UI updates to the main actor:

```swift
locationManager = UserLocationManager.initialize(
    handler: { location in
        Task { @MainActor in
            latitudeLabel.text = "\(location.latitude)"
            longitudeLabel.text = "\(location.longitude)"
            levelLabel.text = "\(location.level)"
        }
    },
    config: config
)
```

### Position Metadata

``MetaInformation`` describes the calculated position context:

- ``MetaInformation/levelName``: Human-readable level name, when provided by the backend.
- ``MetaInformation/buildingName`` and ``MetaInformation/buildingId``: Building context.
- ``MetaInformation/spaceName`` and ``MetaInformation/spaceId``: Space or room context.
- ``MetaInformation/positionSource``: Set of ``PositionSource`` values used for the calculation.
- ``MetaInformation/timestamp``: Backend position timestamp in milliseconds since Unix epoch.
- ``MetaInformation/subscriptionId``: Subscription identifier returned by the backend.
- ``MetaInformation/mapApiKey``: Map API key for loading related map styling and assets.

Format the position sources by joining their raw values:

```swift
let sources = location.meta.positionSource
    .map(\.rawValue)
    .sorted()
    .joined(separator: ", ")
```

### Sensor Sources

``PositionSource`` indicates which sensor families contributed to a returned position:

- ``PositionSource/gps``: GPS contributed.
- ``PositionSource/ble``: BLE beacon ranging contributed.
- ``PositionSource/uwb``: UWB ranging contributed.
- ``PositionSource/camera``: The exact position from photos.
- ``PositionSource/unknown``: No specific source was identified.

The value is exposed as ``PositionSources``, a set of ``PositionSource`` values, because multiple sensors can contribute to a single calculated position.

### Exact Position from Photos

In a building with a LiDAR scan the SDK can find the phone from camera photos, to a few decimeters. It is off by default
and needs two things: the option ``SdkConfiguration/photoPositioningEnabled`` (with
``SdkConfiguration/arCameraEnabled``), and the user's consent. The SDK neither asks for the consent nor stores it.

```swift
UserLocationManager.setPhotoConsent(consentGiven) // your app's own setting, at every start
let config = SdkConfiguration(apiKey: "YOUR_API_KEY", photoPositioningEnabled: true)
```

Tell the user to look around slowly while there is no fix: a blank wall or the floor shows nothing to find the phone by.

Photos (1024 x 768, on devices with a LiDAR sensor with their depth) are sent only where the backend knows a scan:
one after the other until the phone is found, then about every 10 s. They are used for the calculation only, not stored.
In between ARKit carries the position on, on the phone; the backend is asked every 5 s instead of continuously. Without a
scan, consent or fix everything works as without the option.

``UserLocationManager/visualFix`` tells whether the phone is found - ``VisualFix/lidar``, ``VisualFix/photo`` or
``VisualFix/none`` - and ``UserLocationManager/setVisualFixHandler(_:)`` hears of every change:

```swift
UserLocationManager.setVisualFixHandler { fix in
    Task { @MainActor in arView.isHidden = fix == .none }
}
```

The camera serves one AR session only, and the SDK owns it. An AR view of your app shows
``UserLocationManager/arSession`` instead of one of its own, and places things with ``UserLocationManager/arAnchor`` -
or uses the AR package.

In the first 5 s of a session the handler gets a location only from a photo or LiDAR. After that, and as long as there is
no fix, it gets the usual one.

### AR View

The product `location_detection_ar` (iOS) shows the camera picture with things of the building in their places. It needs
the exact position from photos; without a fix it hides everything and asks the user to look around.

```swift
import location_detection_ar

let arView = ArLocationView()
let pois = ArPoiLayer()
pois.items = [
    ArPoi(
        id: "exit-1",
        position: ArPosition(lat: 48.1374, lon: 11.5755, level: 0, height: 1.8),
        title: "Exit", subline: "Main staircase"
    )
]
pois.onTap = { [weak pois] poi in pois?.selectedId = poi.id }
arView.addLayer(pois)
```

Heights are meters above the floor of the level. The app brings the data; only what is on the user's floor is shown.

| Layer | Shows |
| --- | --- |
| `ArPoiLayer` | Points of interest: the nearest as cards with icon, title, subline and distance, the others as dots |
| `ArRouteLayer` | A route on the floor |
| `ArAreaLayer` | Areas on the floor, with a title |
| `ArBoxLayer` | Boxes: a rectangle with a height, for things or rooms |

- On phones with a LiDAR sensor, things behind a wall are hidden. Turn it off with `arView.hidesBehindWalls = false`.
- `arView.searchingText` is the hint without a fix; pass it in the user's language, or `nil` for none.
- Add the view only when it is shown, and remove it when it is not: its drawing takes power.

### Geofences

Once geofences are set, the SDK sends to the positioning backend only while the device is inside one of them; outside
of all of them it sends nothing and drops the readings collected there. Without fences everything is sent, as before.
While nothing is sent - outside the fences or without a current fix - only GPS runs, to notice entering a fence;
the AR camera, BLE, UWB, the barometer and the compass are off and start again once the device is inside.

Whether the device is inside is decided on the device from the location fix of the platform's location service, so the
fences need GPS enabled and the location permission (approximate location is enough). A fix counts as inside when the circle of its accuracy touches
a fence; a fix less accurate than the maximum accuracy (1 km unless the app passes another to `setGeofences`) counts as
if it were that accurate - an approximate fix kilometers off does not count as inside a fence kilometers away.

The SDK fails closed: while fences are set and there is no current fix - none taken since location detection
(re)started, or location detection paused - the status is unknown and nothing is sent. Without a maximum fix age (the
default) the last fix counts until the next one, however old; pass one to `setGeofences` so that losing the location
(turned off, permission revoked) stops sending too. Set the fences before initializing, so not even the first request goes out unchecked; they
hold for every manager until they are changed. The callback runs on a background thread of the SDK, one event at a time
and in order.

To keep fixes jittering at a fence's edge from flipping sending and the collectors on and off, pass a switch delay to
`setGeofences`: a change between inside and outside then takes effect only once the fixes have agreed with it for that
long, and a fix on the old side cancels it. Meanwhile the old status holds - after leaving a fence the SDK keeps sending
for up to the delay. It is off by default; a start, a pause, a lost fix and new fences still take effect at once.

```swift
UserLocationManager.setGeofenceHandler { event in
    // event.status: .inside (sending), .outside or .unknown (not sending), .none (no fences, sending); event.fences: the fences the device is inside of
}
try UserLocationManager.setGeofences([
    .circle(id: "home", center: GeoPoint(latitude: 49.0134, longitude: 12.1016)!, radiusInMeters: 150)!,
])
try UserLocationManager.setGeofences(fences, maxAccuracyInMeters: 500) // a fix counts with at most 500 m accuracy
try UserLocationManager.setGeofences(fences, maxFixAge: 120) // no fix for 2 minutes: unknown, nothing is sent
try UserLocationManager.setGeofences(fences, switchDelay: 30) // inside/outside must hold for 30 s
try UserLocationManager.setGeofences([]) // removes them
```

## Notes

### Raw sensor Data

``SharedSensorData`` exposes the latest raw values held by the SDK for debug displays:

- ``SharedSensorData/latitude``
- ``SharedSensorData/longitude``
- ``SharedSensorData/altitude``
- ``SharedSensorData/accuracy``
- ``SharedSensorData/azimuth``
- ``SharedSensorData/pressure``
- ``SharedSensorData/arX``
- ``SharedSensorData/arY``
- ``SharedSensorData/arZ``

Use this type for diagnostics only. Production app logic should rely on ``UserLocation`` updates from the manager callback.

### UWB

UWB ranging requires:

- A device that supports Nearby Interaction precise distance measurement.
- Bluetooth permission.
- Nearby Interaction permission.
- Compatible UWB accessories advertising the expected service and characteristics (infsoft's LocatorBeacons).

The SDK scans for accessories, exchanges Nearby Interaction configuration data, and forwards distance measurements as `UwbData` in backend requests. The public result remains ``UserLocation``; raw UWB packets are internal implementation details.

### Lifecycle

`UserLocationManager` automatically observes lifecycle notifications. On iOS, when the app enters the background, it schedules scanner shutdown after a short delay, and resumes scanners when the app becomes active again. On macOS, scanners keep running while the app is inactive; they are paused when the system goes to sleep and resumed on wake.

Call ``UserLocationManager/stop()`` when the app no longer needs active location detection. This stops all scanners and cancels the SDK worker loop.

## Automatic Updates

This repository is updated automatically whenever a new binary is available.
The pipeline updates `main` and creates a matching [semantic version](https://semver.org/) tag.


## Licensing

The source code contained in this repository is licensed under the MIT License.
 
This package depends on a proprietary binary artifact that is distributed separately and is not licensed under the terms of this repository.
 
Use of the binary artifact requires a valid purchased license.
A license includes the API key required to use the SDK.
 
Unauthorized use or distribution of the binary artifact is prohibited.
 
For licensing, purchase requests, or additional information, contact [contact@infsoft.com](mailto:contact@infsoft.com).

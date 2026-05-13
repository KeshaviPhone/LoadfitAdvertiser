# Loadfit Advertiser

An **iOS app** that acts as a **Bluetooth Low Energy (BLE) peripheral** mimicking a Loadfit-style scale interface. It advertises under a compatible name and service so the client application can discover it, connect, and receive **mock weight frames**—useful for demos, integration testing, and QA without physical hardware.

---

## What it does

- Publishes a BLE peripheral named **`K4-Mock`** (the app filters peripherals whose name starts with **`K4`**).
- Exposes the same **GATT service and characteristic UUIDs** as the real device integration path, so discovery and connection behave like production.
- Periodically sends **text frames** that match the format parses (semicolon-delimited fields including time, unit, per-channel gross/net weights, totals, and checksum).
- Provides an on-device UI to toggle **which of 12 channels (A–L) are “advertised”**, whether individual channels should report **Error**, and whether **GWT** (Gross Total) and **NTT** (Net Total) should send **Error** instead of numeric totals.

---

## Architecture (Swift modules)

| Component | Role |
|-----------|------|
| **`TransferService.swift`** | Central place for **BLE UUIDs** (`FFF0` service, `FFF1` read/notify, `FFF2` write) and the advertised peripheral name **`K4-Mock`**. These values are aligned with app so pairing works the same way as with hardware. |
| **`AdvertiserChannel.swift`** | Model for channels **A–L**, default state (A and B on by default), and **`buildPayloadFrame`**—builds the full frame string app expects. |
| **`BLEPeripheralManager.swift`** | **`CBPeripheralManager`** delegate: adds the service, starts advertising, handles subscribe/unsubscribe, acknowledges writes, and pushes **complete UTF-8 frames** via notify on a timer (~every **3 seconds**) once a central subscribes. Frames are sent as **one notification** per frame so parsing stays aligned with the client’s `match()` logic. |
| **`ViewController.swift`** | Simple UI: status line, **Start / Stop advertising**, global **GWT / NTT Error** switches, and a scrollable list of **12 channel rows** (Advertise + Error), implemented with **UIScrollView + UIStackView**. |

Background mode **`bluetooth-peripheral`** is declared in **`Info.plist`** so the app can operate in the peripheral role as expected by iOS.

---

## Payload format (high level)

Each notify delivers a single string like:

```text
;TIME;11-11-20;06:13:37;UNIT;kg;GWA;…;GWB;…;…;GWT;…;NTT;…;CKS;48;
```

- **Channels**: For each channel that is “advertised”, the frame includes **`GW{letter}`** and **`NT{letter}`** segments—either random numeric values or **`Error`** if that channel’s error switch is on.
- **Totals**: **GWT** and **NTT** aggregate advertised channels unless their respective error toggles force **`GWT;Error;`** / **`NTT;Error;`**.
- **Checksum**: A fixed **`CKS;48;`** suffix matches the illustrative format used in code comments.

Values like date/time in the sample are static in the current implementation; random ranges apply to simulated gross/net weights when errors are off.

---

## Requirements

- **Xcode** (project targets iOS as set in the Xcode project’s deployment settings).
- A physical **iPhone or iPad** with **Bluetooth** enabled (the Simulator does not support full BLE peripheral behavior for real-world testing with the app).
- **App** (or another central app configured for the same UUIDs and naming rules) to scan, connect, and subscribe to notifications.

---

## How to run

1. Open **`Loadfit-Advertiser.xcodeproj`** in Xcode.
2. Select a **physical iOS device** as the run destination.
3. Build and run (**⌘R**).
4. Grant **Bluetooth** permission when prompted.
5. Tap **Start advertising**; confirm the status shows advertising as **`K4-Mock`**.
6. On the app side, scan for peripherals whose name starts with **`K4`**, connect, and subscribe to the data characteristic—mock frames should appear on the expected cadence once connected.

Use **Stop advertising** to tear down the peripheral session.

---

## Scope and disclaimer

This repository is **reference work**: it demonstrates BLE peripheral behavior, payload shaping, and UI controls for mock scenarios. It is **not** a substitute for certification, full protocol coverage, or production firmware behavior. Adjust UUIDs, timing, payload fields, and identity strings to match your exact product and partner agreements before shipping.

---

## License / usage

If you share this repo with a client, add your preferred **license** and **contact** details here so expectations around use and support are clear.

//
//  TransferService.swift
//  Loadfit-Advertiser
//
//  UUIDs must match the PASCAL app so it can discover and connect.
//

import CoreBluetooth

enum TransferService {
    static let serviceUUID = CBUUID(string: "0000fff0-0000-1000-8000-00805f9b34fb")
    static let readCharacteristicUUID = CBUUID(string: "0000fff1-0000-1000-8000-00805f9b34fb")
    static let writeCharacteristicUUID = CBUUID(string: "0000fff2-0000-1000-8000-00805f9b34fb")
    
    /// Advertised name — PASCAL only shows peripherals whose name starts with "K4"
    static let peripheralName = "K4-Mock"
}

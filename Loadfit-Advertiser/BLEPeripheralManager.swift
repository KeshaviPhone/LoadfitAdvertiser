//
//  BLEPeripheralManager.swift
//  Loadfit-Advertiser
//
//  Acts as a BLE peripheral advertising the same service/characteristics as the
//  real device so the PASCAL app can connect and receive mock weight data.
//

import Foundation
import CoreBluetooth

final class BLEPeripheralManager: NSObject {
    private var peripheralManager: CBPeripheralManager!
    private var transferService: CBMutableService?
    private var transferCharacteristic: CBMutableCharacteristic?
    private var writeCharacteristic: CBMutableCharacteristic?
    private var dataTimer: Timer?
    private var subscribedCentrals: [CBCentral] = []
    private let queue = DispatchQueue(label: "com.loadfit.advertiser.ble")

    var isAdvertising: Bool { peripheralManager?.isAdvertising == true }
    var onStateChange: ((String) -> Void)?
    /// Closure that returns the current frame string. Called on each broadcast.
    var frameGenerator: (() -> String)?

    override init() {
        super.init()
        peripheralManager = CBPeripheralManager(delegate: self, queue: queue, options: [CBPeripheralManagerOptionShowPowerAlertKey: true])
    }

    func startAdvertising() {
        queue.async { [weak self] in
            self?.addServiceAndAdvertise()
        }
    }

    func stopAdvertising() {
        DispatchQueue.main.async { [weak self] in
            self?.dataTimer?.invalidate()
            self?.dataTimer = nil
        }
        queue.async { [weak self] in
            guard let self = self else { return }
            self.peripheralManager.stopAdvertising()
            if let svc = self.transferService {
                self.peripheralManager.remove(svc)
                self.transferService = nil
            }
            self.transferCharacteristic = nil
            self.writeCharacteristic = nil
            self.subscribedCentrals.removeAll()
            DispatchQueue.main.async {
                self.onStateChange?("Stopped")
            }
        }
    }

    private func addServiceAndAdvertise() {
        guard peripheralManager.state == .poweredOn else {
            DispatchQueue.main.async { [weak self] in
                self?.onStateChange?("Bluetooth is not powered on")
            }
            return
        }

        let readCharacteristic = CBMutableCharacteristic(
            type: TransferService.readCharacteristicUUID,
            properties: [.read, .notify],
            value: nil,
            permissions: .readable
        )
        let writeChar = CBMutableCharacteristic(
            type: TransferService.writeCharacteristicUUID,
            properties: .write,
            value: nil,
            permissions: .writeable
        )

        transferCharacteristic = readCharacteristic
        writeCharacteristic = writeChar

        let service = CBMutableService(type: TransferService.serviceUUID, primary: true)
        service.characteristics = [readCharacteristic, writeChar]
        transferService = service
        peripheralManager.add(service)
    }

    private func beginAdvertising() {
        let advertisementData: [String: Any] = [
            CBAdvertisementDataServiceUUIDsKey: [TransferService.serviceUUID],
            CBAdvertisementDataLocalNameKey: TransferService.peripheralName
        ]
        peripheralManager.startAdvertising(advertisementData)
        DispatchQueue.main.async { [weak self] in
            self?.onStateChange?("Advertising as \(TransferService.peripheralName)")
        }
    }

    private func startSendingData() {
        DispatchQueue.main.async { [weak self] in
            self?.dataTimer?.invalidate()
            let timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
                self?.sendNextFrame()
            }
            timer.tolerance = 0.3
            RunLoop.current.add(timer, forMode: .common)
            self?.dataTimer = timer
            self?.sendNextFrame()
        }
    }

    private func stopSendingData() {
        DispatchQueue.main.async { [weak self] in
            self?.dataTimer?.invalidate()
            self?.dataTimer = nil
        }
    }

    private func sendNextFrame() {
        let frame = frameGenerator?() ?? ""
        guard !frame.isEmpty,
              let data = frame.data(using: .utf8),
              let characteristic = transferCharacteristic,
              !subscribedCentrals.isEmpty else { return }

        queue.async { [weak self] in
            guard let self = self else { return }
            // Send the entire frame in one notification so the central receives a complete
            // frame (;TIME;...;CKS;48;) and match() can parse it. Chunking caused only
            // the first 20 bytes to be sent when updateValue returned false, so the table never updated.
            _ = self.peripheralManager.updateValue(
                data,
                for: characteristic,
                onSubscribedCentrals: self.subscribedCentrals
            )
        }
    }
}

extension BLEPeripheralManager: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn:
            break
        case .poweredOff:
            DispatchQueue.main.async { [weak self] in
                self?.onStateChange?("Bluetooth off")
            }
        case .unsupported, .unauthorized, .resetting:
            DispatchQueue.main.async { [weak self] in
                self?.onStateChange?("Bluetooth unavailable")
            }
        case .unknown:
            break
        @unknown default:
            break
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error = error {
            DispatchQueue.main.async { [weak self] in
                self?.onStateChange?("Add service failed: \(error.localizedDescription)")
            }
            return
        }
        beginAdvertising()
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let error = error {
            DispatchQueue.main.async { [weak self] in
                self?.onStateChange?("Advertising failed: \(error.localizedDescription)")
            }
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        if !subscribedCentrals.contains(where: { $0.identifier == central.identifier }) {
            subscribedCentrals.append(central)
        }
        startSendingData()
        DispatchQueue.main.async { [weak self] in
            self?.onStateChange?("Connected – sending mock data")
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        subscribedCentrals.removeAll { $0.identifier == central.identifier }
        if subscribedCentrals.isEmpty {
            stopSendingData()
            DispatchQueue.main.async { [weak self] in
                self?.onStateChange?("Advertising as \(TransferService.peripheralName)")
            }
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for request in requests {
            peripheral.respond(to: request, withResult: .success)
        }
    }
}

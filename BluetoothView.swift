//
//  BluetoothView.swift
//  SampleBluetooth
//
//  Created by Bharathi on 24/09/25.


import Foundation
import CoreBluetooth
import UIKit
import SwiftUI


// MARK: - BluetoothManager

class BluetoothManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    var centralManager: CBCentralManager!
    
    @Published var discoveredPeripherals: [ScannedPeripheral] = []
    @Published var isScanning: Bool = false
    
    private var peripheralsSet: Set<UUID> = []
    
    private var scanTimer: Timer?
    
    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            startScanning()
        } else {
            print("Bluetooth not available")
            stopScanning()
        }
    }
    
    func startScanning() {
        peripheralsSet.removeAll()
        discoveredPeripherals.removeAll()
        centralManager.scanForPeripherals(withServices: nil, options: nil)
        DispatchQueue.main.async {
            self.isScanning = true
        }
        print("Started scanning...")
        
        // Auto-stop after 5 seconds
        scanTimer?.invalidate()
        scanTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: false) { [weak self] _ in
            self?.stopScanning()
        }
    }
    
    func stopScanning() {
        centralManager.stopScan()
        DispatchQueue.main.async {
            self.isScanning = false
        }
        scanTimer?.invalidate()
        scanTimer = nil
        print("Stopped scanning.")
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String : Any], rssi RSSI: NSNumber) {
        guard !peripheralsSet.contains(peripheral.identifier) else { return }
        peripheralsSet.insert(peripheral.identifier)
        
        let scanned = ScannedPeripheral(
            peripheral: peripheral,
            rssi: RSSI.intValue,
            advertisementData: advertisementData
        )
        
        DispatchQueue.main.async {
            self.discoveredPeripherals.append(scanned)
        }
    }
}

// MARK: - ScannedPeripheral

struct ScannedPeripheral: Identifiable {
    var id: UUID { peripheral.identifier }
    let peripheral: CBPeripheral
    let rssi: Int
    let advertisementData: [String: Any]
}


struct BluetoothView: View {
    @StateObject var bluetoothManager = BluetoothManager()
    @State private var searchText = ""
    
    // Hardcoded name to check for
    let targetName = "My Device Name"
    
    // Filtered list with search
    var filteredPeripherals: [ScannedPeripheral] {
        if searchText.isEmpty {
            return bluetoothManager.discoveredPeripherals
        } else {
            return bluetoothManager.discoveredPeripherals.filter {
                $0.peripheral.name?.localizedCaseInsensitiveContains(searchText) ?? false
            }
        }
    }
    
    // Devices matching the target name
    var matchedDevices: [ScannedPeripheral] {
        filteredPeripherals.filter { $0.peripheral.name == targetName }
    }
    
    // Devices NOT matching the target name
    var otherDevices: [ScannedPeripheral] {
        filteredPeripherals.filter { $0.peripheral.name != targetName }
    }
    
    var body: some View {
        NavigationView {
            VStack {
                if bluetoothManager.isScanning {
                    HStack {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle())
                        Text("Scanning...")
                            .font(.subheadline)
                            .foregroundColor(.blue)
                    }
                    .padding(8)
                }
                
                List {
                    // Section 1: Target device(s) or error
                    Section(header: Text("Target Device")) {
                        if matchedDevices.isEmpty {
                            Text("ERROR: Device '\(targetName)' not found.")
                                .foregroundColor(.red)
                        } else {
                            ForEach(matchedDevices) { scanned in
                                NavigationLink(destination: BluetoothDetailView(scanned: scanned)) {
                                    VStack(alignment: .leading) {
                                        Text(scanned.peripheral.name ?? "Unknown Device")
                                            .font(.headline)
                                        Text("RSSI: \(scanned.rssi) | UUID: \(scanned.peripheral.identifier.uuidString)")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                }
                            }
                        }
                    }
                    
                    // Section 2: Other devices
                    Section(header: Text("Other Devices")) {
                        if otherDevices.isEmpty {
                            Text("No other devices found.")
                                .foregroundColor(.secondary)
                        } else {
                            ForEach(otherDevices) { scanned in
                                NavigationLink(destination: BluetoothDetailView(scanned: scanned)) {
                                    VStack(alignment: .leading) {
                                        Text(scanned.peripheral.name ?? "Unknown Device")
                                            .font(.headline)
                                        Text("RSSI: \(scanned.rssi) | UUID: \(scanned.peripheral.identifier.uuidString)")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(InsetGroupedListStyle())
            }
            .navigationTitle("Bluetooth Devices")
            .searchable(text: $searchText)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        bluetoothManager.stopScanning()
                        bluetoothManager.startScanning()
                    }) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Refresh Bluetooth Scan")
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}




struct BluetoothDetailView: View {
    let scanned: ScannedPeripheral

    var body: some View {
        List {
            Section(header: Text("Device Info")) {
                HStack {
                    Text("Name")
                    Spacer()
                    Text(scanned.peripheral.name ?? "Unknown")
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("UUID")
                    Spacer()
                    Text(scanned.peripheral.identifier.uuidString)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                HStack {
                    Text("RSSI")
                    Spacer()
                    Text("\(scanned.rssi)")
                        .foregroundColor(.secondary)
                }
            }

            Section(header: Text("Advertisement Data")) {
                ForEach(scanned.advertisementData.keys.sorted(), id: \.self) { key in
                    HStack {
                        Text(key)
                        Spacer()
                        Text("\(String(describing: scanned.advertisementData[key]!))")
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(3)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(scanned.peripheral.name ?? "Device Details")
    }
}

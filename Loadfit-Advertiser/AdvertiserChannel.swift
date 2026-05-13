//
//  AdvertiserChannel.swift
//  Loadfit-Advertiser
//
//  Data model and payload generator for dynamic 12-channel BLE advertising.
//

import Foundation

/// Tracks the state of each advertised channel (A through L).
struct AdvertiserChannel {
    let channelID: String
    var isAdvertised: Bool
    var sendError: Bool
}

/// Channel letters supported by the payload format.
let channelLetters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L"]

/// Creates the default array of 12 channels (A–L), with A and B advertised by default.
func makeDefaultChannels() -> [AdvertiserChannel] {
    channelLetters.map { id in
        AdvertiserChannel(
            channelID: id,
            isAdvertised: id == "A" || id == "B",
            sendError: false
        )
    }
}

/// Builds a frame string in the exact format the PASCAL app expects:
/// `;TIME;11-11-20;06:13:37;UNIT;kg;GWA;5000;GWB;Error;...;GWT;5000;NTT;5000;CKS;48;`
///
/// - Parameters:
///   - channels: Array of 12 channel states (index 0=A, 1=B, … 11=L)
///   - gwtSendError: If true, append `GWT;Error;` instead of numeric total
///   - nttSendError: If true, append `NTT;Error;` instead of numeric total
///   - unit: "kg" or "pound"
/// - Returns: Complete semicolon-separated frame string
func buildPayloadFrame(
    channels: [AdvertiserChannel],
    gwtSendError: Bool,
    nttSendError: Bool,
    unit: String = "kg"
) -> String {
    let dateStr = "11-11-20"
    let timeStr = "06:13:37"
    var parts: [String] = [";TIME;\(dateStr);\(timeStr);UNIT;\(unit);"]

    var grossTotal = 0
    var netTotal = 0

    for channel in channels where channel.isAdvertised {
        if channel.sendError {
            parts.append("GW\(channel.channelID);Error;NT\(channel.channelID);Error;")
        } else {
            let gw = Int.random(in: 2000..<8000)
            let nt = Int.random(in: 1000..<10000)
            grossTotal += gw
            netTotal += nt
            parts.append("GW\(channel.channelID);\(gw);NT\(channel.channelID);\(nt);")
        }
    }

    if gwtSendError {
        parts.append("GWT;Error;")
    } else {
        parts.append("GWT;\(grossTotal);")
    }
    if nttSendError {
        parts.append("NTT;Error;")
    } else {
        parts.append("NTT;\(netTotal);")
    }
    parts.append("CKS;48;")
    return parts.joined()
}

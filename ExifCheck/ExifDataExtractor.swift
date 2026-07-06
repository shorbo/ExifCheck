//
//  ExifDataExtractor.swift
//  ExifCheck
//
//  Created by Sarbajit Banerjea on 3/29/26.
//

import Foundation
import ImageIO
import UniformTypeIdentifiers
import Combine

struct ExifData: Identifiable {
    let id = UUID()
    let key: String
    let value: String
}

@MainActor
class ExifDataExtractor: ObservableObject {
    @Published var exifData: [ExifData] = []
    @Published var isLoading = false
    
    func extractExif(from url: URL) async {
        isLoading = true
        defer { isLoading = false }
        
        guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            exifData = [ExifData(key: "Error", value: "Unable to read image file")]
            return
        }
        
        guard let imageProperties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [String: Any] else {
            exifData = [ExifData(key: "Error", value: "No metadata found")]
            return
        }
        
        var allData: [ExifData] = []
        
        // Extract basic file info
        if let fileSize = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
            allData.append(ExifData(key: "File Size", value: formatFileSize(fileSize)))
        }
        
        // Extract image dimensions
        if let width = imageProperties[kCGImagePropertyPixelWidth as String] as? Int,
           let height = imageProperties[kCGImagePropertyPixelHeight as String] as? Int {
            allData.append(ExifData(key: "Dimensions", value: "\(width) × \(height) pixels"))
        }
        
        // Extract DPI
        if let dpiWidth = imageProperties[kCGImagePropertyDPIWidth as String] as? Double,
           let dpiHeight = imageProperties[kCGImagePropertyDPIHeight as String] as? Double {
            allData.append(ExifData(key: "DPI", value: "\(Int(dpiWidth)) × \(Int(dpiHeight))"))
        }
        
        // Extract color model
        if let colorModel = imageProperties[kCGImagePropertyColorModel as String] as? String {
            allData.append(ExifData(key: "Color Model", value: colorModel))
        }
        
        // Extract EXIF data
        if let exifDict = imageProperties[kCGImagePropertyExifDictionary as String] as? [String: Any] {
            allData.append(contentsOf: parseExifDictionary(exifDict, prefix: "EXIF"))
        }
        
        // Extract TIFF data
        if let tiffDict = imageProperties[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            allData.append(contentsOf: parseDictionary(tiffDict, prefix: "TIFF"))
        }
        
        // Extract GPS data
        if let gpsDict = imageProperties[kCGImagePropertyGPSDictionary as String] as? [String: Any] {
            allData.append(contentsOf: parseGPSDictionary(gpsDict))
        }
        
        // Extract IPTC data
        if let iptcDict = imageProperties[kCGImagePropertyIPTCDictionary as String] as? [String: Any] {
            allData.append(contentsOf: parseDictionary(iptcDict, prefix: "IPTC"))
        }
        
        // Extract PNG data
        if let pngDict = imageProperties[kCGImagePropertyPNGDictionary as String] as? [String: Any] {
            allData.append(contentsOf: parseDictionary(pngDict, prefix: "PNG"))
        }
        
        // Extract JFIF data
        if let jfifDict = imageProperties[kCGImagePropertyJFIFDictionary as String] as? [String: Any] {
            allData.append(contentsOf: parseDictionary(jfifDict, prefix: "JFIF"))
        }
        
        exifData = allData.isEmpty ? [ExifData(key: "Info", value: "No metadata found")] : allData
    }
    
    private func parseExifDictionary(_ dict: [String: Any], prefix: String) -> [ExifData] {
        var results: [ExifData] = []
        
        for (key, value) in dict.sorted(by: { $0.key < $1.key }) {
            let readableKey = formatExifKey(key)
            let formattedValue = formatValue(value, forKey: key)
            results.append(ExifData(key: "\(prefix) - \(readableKey)", value: formattedValue))
        }
        
        return results
    }
    
    private func parseGPSDictionary(_ dict: [String: Any]) -> [ExifData] {
        var results: [ExifData] = []
        
        // Format GPS coordinates specially
        if let lat = dict[kCGImagePropertyGPSLatitude as String] as? Double,
           let latRef = dict[kCGImagePropertyGPSLatitudeRef as String] as? String,
           let lon = dict[kCGImagePropertyGPSLongitude as String] as? Double,
           let lonRef = dict[kCGImagePropertyGPSLongitudeRef as String] as? String {
            results.append(ExifData(key: "GPS - Coordinates", value: "\(lat)°\(latRef), \(lon)°\(lonRef)"))
        }
        
        if let altitude = dict[kCGImagePropertyGPSAltitude as String] as? Double {
            let altRef = dict[kCGImagePropertyGPSAltitudeRef as String] as? Int ?? 0
            let direction = altRef == 0 ? "above" : "below"
            results.append(ExifData(key: "GPS - Altitude", value: "\(altitude) meters \(direction) sea level"))
        }
        
        // Add other GPS data
        for (key, value) in dict.sorted(by: { $0.key < $1.key }) {
            if key != kCGImagePropertyGPSLatitude as String &&
               key != kCGImagePropertyGPSLatitudeRef as String &&
               key != kCGImagePropertyGPSLongitude as String &&
               key != kCGImagePropertyGPSLongitudeRef as String &&
               key != kCGImagePropertyGPSAltitude as String &&
               key != kCGImagePropertyGPSAltitudeRef as String {
                let readableKey = formatExifKey(key)
                results.append(ExifData(key: "GPS - \(readableKey)", value: "\(value)"))
            }
        }
        
        return results
    }
    
    private func parseDictionary(_ dict: [String: Any], prefix: String) -> [ExifData] {
        var results: [ExifData] = []
        
        for (key, value) in dict.sorted(by: { $0.key < $1.key }) {
            let readableKey = formatExifKey(key)
            let formattedValue = formatValue(value, forKey: key)
            results.append(ExifData(key: "\(prefix) - \(readableKey)", value: formattedValue))
        }
        
        return results
    }
    
    private func formatExifKey(_ key: String) -> String {
        // Convert camelCase or keys to readable format
        let result = key.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
        return result.prefix(1).uppercased() + result.dropFirst()
    }
    
    private func formatValue(_ value: Any, forKey key: String) -> String {
        if let array = value as? [Any] {
            return array.map { "\($0)" }.joined(separator: ", ")
        } else if let double = value as? Double {
            // Format aperture, focal length, etc.
            if key.lowercased().contains("aperture") || key.lowercased().contains("fnumber") {
                return "f/\(String(format: "%.1f", double))"
            } else if key.lowercased().contains("exposuretime") || key.lowercased().contains("shutterspeed") {
                if double < 1 {
                    return "1/\(Int(1/double))s"
                } else {
                    return "\(String(format: "%.1f", double))s"
                }
            } else if key.lowercased().contains("focal") && !key.lowercased().contains("35") {
                return "\(String(format: "%.1f", double))mm"
            } else {
                return String(format: "%.2f", double)
            }
        }
        return "\(value)"
    }
    
    private func formatFileSize(_ bytes: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}

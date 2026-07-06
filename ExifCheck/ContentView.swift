//
//  ContentView.swift
//  ExifCheck
//
//  Created by Sarbajit Banerjea on 3/29/26.
//

import SwiftUI
import PhotosUI
import Combine

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct ContentView: View {
    @StateObject private var extractor = ExifDataExtractor()
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImageData: Data?
    @State private var searchText = ""
    @State private var showingFilePicker = false
    
    var filteredExifData: [ExifData] {
        if searchText.isEmpty {
            return extractor.exifData
        } else {
            return extractor.exifData.filter { data in
                data.key.localizedCaseInsensitiveContains(searchText) ||
                data.value.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Image preview section
                if let imageData = selectedImageData {
                    #if canImport(UIKit)
                    if let uiImage = UIImage(data: imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 250)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .padding()
                            .background(Color(.systemGroupedBackground))
                    }
                    #elseif canImport(AppKit)
                    if let nsImage = NSImage(data: imageData) {
                        Image(nsImage: nsImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 250)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .padding()
                            .background(Color(NSColor.controlBackgroundColor))
                    }
                    #endif
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 60))
                            .foregroundStyle(.secondary)
                        
                        Text("No Image Selected")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        
                        HStack(spacing: 12) {
                            Button {
                                showingFilePicker = true
                            } label: {
                                Label("Browse Files", systemImage: "folder.badge.plus")
                                    .font(.headline)
                                    .padding()
                                    .background(Color.accentColor)
                                    .foregroundStyle(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                            
                            PhotosPicker(selection: $selectedItem, matching: .images) {
                                Label("Photo Library", systemImage: "photo.badge.plus")
                                    .font(.headline)
                                    .padding()
                                    .background(Color.accentColor)
                                    .foregroundStyle(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: 250)
                    #if canImport(UIKit)
                    .background(Color(.systemGroupedBackground))
                    #elseif canImport(AppKit)
                    .background(Color(NSColor.controlBackgroundColor))
                    #endif
                }
                
                Divider()
                
                // EXIF data list
                if extractor.isLoading {
                    VStack {
                        ProgressView()
                            .padding()
                        Text("Reading EXIF data...")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if !extractor.exifData.isEmpty {
                    List {
                        ForEach(filteredExifData) { data in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(data.key)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text(data.value)
                                    .font(.body)
                                    .textSelection(.enabled)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .searchable(text: $searchText, prompt: "Search metadata")
                } else {
                    ContentUnavailableView {
                        Label("No Metadata", systemImage: "doc.text.magnifyingglass")
                    } description: {
                        Text("Select an image to view its EXIF data")
                    }
                }
            }
            .navigationTitle("EXIF Viewer")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showingFilePicker = true
                        } label: {
                            Label("Browse Files", systemImage: "folder.badge.plus")
                        }
                        
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            Label("Photo Library", systemImage: "photo.badge.plus")
                        }
                    } label: {
                        Label("Select Image", systemImage: "photo.badge.plus")
                    }
                }
                
                if !extractor.exifData.isEmpty {
                    ToolbarItem(placement: .secondaryAction) {
                        ShareLink(item: generateExifReport()) {
                            Label("Export Data", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .fileImporter(
                isPresented: $showingFilePicker,
                allowedContentTypes: [.image],
                allowsMultipleSelection: false
            ) { result in
                handleFileSelection(result)
            }
        }
        .onChange(of: selectedItem) { oldValue, newValue in
            Task {
                if let data = try? await newValue?.loadTransferable(type: Data.self) {
                    selectedImageData = data
                    
                    // Save to temporary file for EXIF extraction
                    let tempURL = FileManager.default.temporaryDirectory
                        .appendingPathComponent(UUID().uuidString)
                        .appendingPathExtension("jpg")
                    
                    try? data.write(to: tempURL)
                    await extractor.extractExif(from: tempURL)
                    
                    // Clean up temp file
                    try? FileManager.default.removeItem(at: tempURL)
                }
            }
        }
    }
    
    private func generateExifReport() -> String {
        var report = "EXIF Data Report\n"
        report += "================\n\n"
        
        for data in extractor.exifData {
            report += "\(data.key): \(data.value)\n"
        }
        
        return report
    }
    
    private func handleFileSelection(_ result: Result<[URL], Error>) {
        Task {
            do {
                guard let fileURL = try result.get().first else { return }
                
                // Start accessing security-scoped resource
                guard fileURL.startAccessingSecurityScopedResource() else {
                    print("Failed to access security-scoped resource")
                    return
                }
                
                defer {
                    fileURL.stopAccessingSecurityScopedResource()
                }
                
                // Read the image data
                let data = try Data(contentsOf: fileURL)
                selectedImageData = data
                
                // Extract EXIF data directly from the file URL
                await extractor.extractExif(from: fileURL)
                
            } catch {
                print("Error loading image: \(error.localizedDescription)")
            }
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}

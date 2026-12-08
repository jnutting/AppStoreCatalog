//
//  ContentView.swift
//  SampleApp
//
//  Created by Jack Nutting on 2025-07-31.
//

import AppStoreCatalog
import SwiftUI

struct ContentView: View {
    /// The catalog hosted in this package's GitHub repo, which differs from the bundled one so you can tell them apart.
    private static let remoteCatalogURL = "https://raw.githubusercontent.com/jnutting/AppStoreCatalog/refs/heads/main/SampleApp/SampleApp/ExampleCatalog.json"

    /// Loaded synchronously from the app bundle.
    private let localCatalog: AppStoreCatalog?

    /// Starts as the saved remote copy or the bundled fallback, then updates when the remote fetch completes.
    @State private var remoteCatalog: AppStoreCatalog?

    @State var presentingSheet = false
    @State var presentingFullScreenCover = false

    init() {
        do {
            let catalogUrl = Bundle.main.url(forResource: "LocalExampleCatalog", withExtension: "json")!
            let data = try Data(contentsOf: catalogUrl)
            localCatalog = try AppStoreCatalog(data: data)
        } catch {
            localCatalog = nil
        }
    }

    var body: some View {
        VStack {
            if let localCatalog {
                Button("Show local catalog using sheet") {
                    presentingSheet = true
                }
                .sheet(isPresented: $presentingSheet) {
                    AppStoreCatalogView(catalog: localCatalog) { identifier, error in
                        print("AppStoreCatalogView failed to show App Store view for product \(identifier):\n\(error.localizedDescription)")
                    }
                }
            } else {
                Text("Failed to initialize local AppStoreCatalog!")
            }

            Button("Show remote catalog using full screen cover") {
                presentingFullScreenCover = true
            }
            .disabled(remoteCatalog == nil)
            .fullScreenCover(isPresented: $presentingFullScreenCover) {
                if let remoteCatalog {
                    AppStoreCatalogView(catalog: remoteCatalog,
                                        enableCloseButton: true) { identifier, error in
                        print("AppStoreCatalogView failed to show App Store view for product \(identifier):\n\(error.localizedDescription)")
                    }
                }
            }
        }
        .padding()
        .task {
            do {
                for try await catalog in AppStoreCatalog.updates(
                    from: Self.remoteCatalogURL,
                    fallbackResource: "LocalExampleCatalog"
                ) {
                    remoteCatalog = catalog
                }
            } catch {
                print("Fetching remote catalog failed: \(error.localizedDescription)")
            }
        }
    }
}

#Preview {
    ContentView()
}

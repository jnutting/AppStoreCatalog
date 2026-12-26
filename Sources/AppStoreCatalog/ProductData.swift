//
//  ProductData.swift
//  AppStoreCatalog
//
//  Created by Jack Nutting on 2025-07-23.
//

import Foundation

struct Product: Codable, Identifiable, Hashable, Sendable {
    let name: String
    let details: String
    let identifier: String
    let imageURL: URL
    /// An optional web page for the product, such as a marketing page. When present, the
    /// product's cell shows a link button that opens it. The JSON key is `externalUrl`.
    let externalURL: URL?

    var id: String { identifier }

    enum CodingKeys: String, CodingKey {
        case name, details, identifier, imageURL
        case externalURL = "externalUrl"
    }

    init(name: String, details: String, identifier: String, imageURL: URL, externalURL: URL? = nil) {
        self.name = name
        self.details = details
        self.identifier = identifier
        self.imageURL = imageURL
        self.externalURL = externalURL
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        details = try container.decode(String.self, forKey: .details)
        identifier = try container.decode(String.self, forKey: .identifier)
        imageURL = try container.decode(URL.self, forKey: .imageURL)
        // The link is optional decoration, so a missing, empty or malformed value just
        // hides the link button instead of making the whole catalog fail to load.
        let externalString = try? container.decodeIfPresent(String.self, forKey: .externalURL)
        externalURL = externalString.flatMap { $0.isEmpty ? nil : URL(string: $0) }
    }
}

struct ProductGroup: Codable, Identifiable, Sendable {
    let title: String
    let products: [Product]

    var id: String { title }
}

struct ProductGroupsCollection: Codable, Sendable {
    let productGroups: [ProductGroup]
}

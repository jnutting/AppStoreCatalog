//
//  PreviewData.swift
//  AppStoreCatalog
//
//  Created by Jack Nutting on 2026-01-26.
//

import Foundation

// Static data for use in previews. As long as these are not referenced anywhere else, Xcode's
// dead code stripping should ensure that they aren't taking up space in compiled binaries.

enum PreviewData {
    static let product1 = Product(name: "Great Product",
                                         details: "This is such a cool app, you would not believe how amazing it is. This app will rock your world! Truly the best app of its kind, as you will see.",
                                         identifier: "12345678",
                                         imageURL: URL(string: "https://picsum.photos/200")!)
    static let product2 = Product(name: "Great Product",
                                         details: "This is such a cool app, you would not believe how amazing it is. This app will rock your world! Truly the best app of its kind, as you will see.",
                                         identifier: "12345678x",
                                         imageURL: URL(string: "https://picsum.photos/200")!)

    static let productGroup = ProductGroup(title: "Cool Group", products: [product1, product2])
    
    static let jsonString = """
{ "productGroups" : [
    {   "title" : "Awesome Games",
        "products" : [
            {
                "name" : "FlippyBit",
                "details" : "Party like it's 1979! Flippy Bit takes the great action of early 2014, and makes it look like it's on an old Atari.",
                "identifier" : "825459863",
                "imageURL" : "https://rebisoft.com/appicons/flippybit512.png"
            },
            {
                "name" : "Short Description",
                "details" : "Not much to say here",
                "identifier" : "825459863x",
                "imageURL" : "https://rebisoft.com/appicons/flippybit512.png"
            },
            {
                "name" : "Scribattle",
                "details" : "Put your finger-flicking abilities to the test in this all-but-forgotten 2009 App Store hit game!",
                "identifier" : "301618970",
                "imageURL" : "https://rebisoft.com/appicons/scribattle100.png"
            },
        ]
    },
    {   "title" : "Other Apps",
        "products" : [
            {
                "name" : "Goldy",
                "details" : "Goldy is a web browser for iPhone, iPad, and iPod touch that offers one simple feature: Privacy.",
                "identifier" : "417317449",
                "imageURL" : "https://rebisoft.com/_Media/screen_shot_2011-08-19_at_med.png"
            },
            {
                "name" : "Goldy",
                "details" : "Goldy is a web browser for iPhone, iPad, and iPod touch that offers one simple feature: Privacy.",
                "identifier" : "417317449x",
                "imageURL" : "https://rebisoft.com/_Media/screen_shot_2011-08-19_at_med.png"
            },
        ]
    },
]}
"""

    static let jsonData = Data(String(jsonString).utf8)
}

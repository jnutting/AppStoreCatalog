//
//  PreviewData.swift
//  AppStoreCatalog
//
//  Created by Jack Nutting on 2026-01-26.
//

#if DEBUG
import Foundation

/// Example data for Xcode previews and tests.
///
/// It's compiled only in debug builds, and it's internal, so it never ships in apps that use
/// this package and isn't visible to them. Everything here comes from one embedded copy of a
/// real catalog. The variants (links, longer descriptions, smaller groups) are derived from it
/// in code, so there's no duplicated JSON.
enum PreviewData {
    /// A snapshot of https://rebisoft.com/xp/RebisoftAppCatalog.json, taken 2026-12-26, with
    /// `externalUrl` values for each app's marketing page (from
    /// https://rebisoft.com/software/index.html) added. TextShooter doesn't have a page.
    static let rebisoftCatalogJSON = """
    { "productGroups" : [
    {   "title" : "Rebisoft Apps",
        "products" : [
            {
                "name" : "Percupio",
                "details" : "Shared gift lists for friends and family, with no spoiled surprises.",
                "identifier" : "6825074608",
                "imageURL" : "https://rebisoft.com/_Media/Percupio-icon-360.png",
                "externalUrl" : "https://rebisoft.com/software/percupio.html"
            },
            {
                "name" : "Codiferus",
                "details" : "Your door, gate and lock codes, shown when you need them.",
                "identifier" : "6833965391",
                "imageURL" : "https://rebisoft.com/_Media/Codiferus-icon-360.png",
                "externalUrl" : "https://rebisoft.com/software/codiferus.html"
            },
            {
                "name" : "Skrollan",
                "details" : "A hands-free autoscrolling PDF viewer.",
                "identifier" : "6810284954",
                "imageURL" : "https://rebisoft.com/_Media/Skrollan-icon-360.png",
                "externalUrl" : "https://rebisoft.com/software/skrollan.html"
            },
            {
                "name" : "Goldy",
                "details" : "A private web browser. When you leave, Goldy forgets everything.",
                "identifier" : "417317449",
                "imageURL" : "https://rebisoft.com/_Media/Goldy-icon-360.png",
                "externalUrl" : "https://rebisoft.com/software/goldy.html"
            }
        ]
    },
    {   "title" : "Rebisoft Games",
        "products" : [
            {
                "name" : "FlippyBit",
                "details" : "A retro reimagining of one of 2014's biggest mobile hits.",
                "identifier" : "825459863",
                "imageURL" : "https://rebisoft.com/_Media/FlippyBit-icon-360.png",
                "externalUrl" : "https://rebisoft.com/software/flippybit.html"
            },
            {
                "name" : "Pits of Death",
                "details" : "Search a dungeon full of deadly pits for an arrow, and slay the dragon!",
                "identifier" : "989109750",
                "imageURL" : "https://rebisoft.com/_Media/PitsOfDeath-icon-360.png",
                "externalUrl" : "https://rebisoft.com/software/pits-of-death.html"
            },
            {
                "name" : "Scribattle",
                "details" : "Test your finger-flicking skills in the classic 2009 App Store hit!",
                "identifier" : "301618970",
                "imageURL" : "https://rebisoft.com/_Media/Scribattle-icon-360.png",
                "externalUrl" : "https://rebisoft.com/software/scribattle.html"
            },
            {
                "name" : "TextShooter",
                "details" : "A simple shooter. When the X's start falling, you'll need every finger!",
                "identifier" : "814735204",
                "imageURL" : "https://rebisoft.com/_Media/TextShooter-icon-360.png"
            }
        ]
    }
    ]}
    """

    /// App Store identifiers of the products in the snapshot.
    enum ID {
        static let percupio = "6825074608"
        static let codiferus = "6833965391"
        static let skrollan = "6810284954"
        static let goldy = "417317449"
        static let flippyBit = "825459863"
        static let pitsOfDeath = "989109750"
        static let scribattle = "301618970"
        static let textShooter = "814735204"
    }

    /// Longer descriptions, condensed from each app's marketing page. They vary in length,
    /// so cells in the same row need different heights. TextShooter has no page, so it keeps
    /// its short description.
    static let longDetails: [String: String] = [
        ID.percupio: "Shared gift lists for friends and family, with no spoiled surprises. Create a list, fill it with ideas, and share it privately through iCloud. Everyone can see what's been bought, so nobody gives the same gift twice. Making a wishlist for your own birthday? Choose \u{201C}Keep me spoiler-free,\u{201D} and you'll never see what's been bought or what anyone said about it.",
        ID.codiferus: "Your door, gate and lock codes, shown when you need them. Pin each code to the place where you use it, and a notification pops up on your iPhone or Apple Watch the moment you arrive. No more standing at a keypad trying to remember the code.",
        ID.skrollan: "A hands-free autoscrolling PDF viewer. Set a comfortable speed and let the page glide by while you read, play, present or rehearse. Jump straight to any page, stop at each page break, and put the controls along whichever edge of the screen suits you.",
        ID.goldy: "A private web browser. Goldy works like any browser while you use it, and forgets everything the moment you leave: your history, cookies and local web storage are all cleared. Your Safari history stays just as it was.",
        ID.flippyBit: "A retro reimagining of one of 2014's biggest mobile hits. Tap to flip your bit upward, let go to let it fall, and steer it through a digital cave that never ends, in chunky pixels straight out of an Atari 2600. Free, with no ads and no in-app purchases.",
        ID.pitsOfDeath: "Search a dungeon full of deadly pits for an arrow, and slay the dragon! Swipe to run from chamber to chamber while the map keeps track of where you've been. Warning triangles light up when you're next to a pit or close to the dragon, so work out where the danger lies before you take the next step. Once you've found the arrow, you get one shot. Get it right and victory is yours. Get it wrong, and the dragon's breath will find you.",
        ID.scribattle: "Test your finger-flicking skills in the classic 2009 App Store hit! Touch a stick-figure warrior and flick to fire; the speed of your flick sets the speed of the shot. Press and hold to raise a shield against furious Flingers and pernicious Pents.",
    ]

    // MARK: - Catalogs

    /// The JSON as-is: two groups of four, with short descriptions and (mostly) links.
    static let snapshot = try! AppStoreCatalog(data: Data(rebisoftCatalogJSON.utf8))

    /// Every product with its marketing link (where there is one) and long description.
    static let enriched = derived { _, _, product in
        variant(product, link: true, long: true)
    }

    /// Long and short descriptions, with and without links, so the cells in a row differ.
    static let mixed = derived { _, index, product in
        variant(product, link: index % 3 != 1, long: index % 2 == 0)
    }

    /// Groups of two and one, so there are never more than two columns.
    static let twoPerGroup = derived { groupIndex, index, product in
        index < (groupIndex == 0 ? 2 : 1) ? variant(product, link: true, long: true) : nil
    }

    /// A single product in each group, so there's only ever one column.
    static let onePerGroup = derived { _, index, product in
        index == 2 ? variant(product, link: true, long: true) : nil
    }

    // MARK: - Single products

    static let shortNoLink = product(ID.textShooter)
    static let shortWithLink = product(ID.goldy, link: true)
    static let longWithLink = product(ID.pitsOfDeath, link: true, long: true)
    static let longNoLink = product(ID.percupio, long: true)

    // MARK: - Helpers

    /// A snapshot product, with or without its link, optionally with its long description.
    static func product(_ identifier: String, link: Bool = false, long: Bool = false) -> Product {
        let base = snapshot.productGroups.flatMap(\.products).first { $0.identifier == identifier }!
        return variant(base, link: link, long: long)
    }

    /// A copy of `product`, keeping or removing its link, and optionally with its long
    /// description (if it has one).
    static func variant(_ product: Product, link: Bool, long: Bool) -> Product {
        Product(name: product.name,
                details: long ? longDetails[product.identifier] ?? product.details : product.details,
                identifier: product.identifier,
                imageURL: product.imageURL,
                externalURL: link ? product.externalURL : nil)
    }

    /// A catalog built by transforming each snapshot product, given its group's index and its
    /// index within that group. Returning `nil` leaves the product out; groups left empty are dropped.
    private static func derived(_ transform: (_ groupIndex: Int, _ index: Int, _ product: Product) -> Product?) -> AppStoreCatalog {
        let groups = snapshot.productGroups.enumerated().map { groupIndex, group in
            ProductGroup(title: group.title,
                         products: group.products.enumerated().compactMap { index, product in
                             transform(groupIndex, index, product)
                         })
        }
        return AppStoreCatalog(productGroups: groups.filter { !$0.products.isEmpty })
    }

    /// A view model with some products already expanded or marked as failed.
    static func viewModel(expanding expanded: [Product] = [], failing failed: [Product] = []) -> ViewModel {
        let viewModel = ViewModel()
        viewModel.expandedProducts = Set(expanded.map(\.id))
        viewModel.failedProducts = Set(failed)
        return viewModel
    }
}
#endif

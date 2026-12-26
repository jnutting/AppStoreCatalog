[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fjnutting%2FAppStoreCatalog%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/jnutting/AppStoreCatalog)
[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fjnutting%2FAppStoreCatalog%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/jnutting/AppStoreCatalog)

AppStoreCatalog
----

AppStoreCatalog implements a GUI for displaying multiple App Store products in
a scrolling grid. By tapping on a product, the user is taken to a page where
they can see more info about the app, and optionally purchase it using
`SKStoreProductViewController`. In a narrow space like an iPhone, the grid is
shown as a single column. In a wider space such as an iPad or a Mac window, it
will expand to more columns, but never more than the largest group needs, and
cells don't stretch beyond a comfortable width. Each product's description flows
around its icon; long descriptions (or large Dynamic Type sizes) start out
collapsed, and the user can expand them with a chevron button.

This project is a SwiftUI rewrite/replacement of an older package called 
[MultiProductViewer](https://github.com/jnutting/MultiProductViewer).

![screenshot](https://raw.githubusercontent.com/jnutting/AppStoreCatalog/refs/heads/main/Screens/ScreenRecording.gif)


Background:
-----

This functionality was originally (in iOS 5 and iOS 6) implemented by
`SKStoreProductViewController` itself. You could just pass it your company
identifier, and it would present all of your company's products in a list, and
let the user drill down to get more info and purchase apps. That functionality
stopped working in iOS 7 due to a bug; It was later restored in iOS 8, but by
that time I had already created my own library, the now defunct 
MultiProductViewer, which was more flexible and useful than Apple's own. 
AppStoreCatalog is a re-implementation which does even more.

What it does:
-----

Instead of just imitating the old behavior, AppStoreCatalog improves upon it by
showing a larger icon, and giving the user the ability to include a small piece
of text for each app. It also lets you pick exactly which apps you want to show
by supplying multiple lists of your own. This can be used to promote not only
your own company's apps, but also groups of apps belonging to clients or
friends, or just any apps you like for any reason :)

In the simplistic way of doing things that `SKStoreProductViewController` 
includes, you just provide a company identifier, and StoreKit does the rest.
Since that's not really feasible from the client side using public APIs,
AppStoreCatalog requires you to provide four pieces of data for each app you
want to show: A name, an App Store identifier, an icon URL, and a string
containing a brief description.

The configuration can be easily specified using JSON data, as described later
in this document.

How it looks:
-----

Here's the iPhone layout, presented with `.sheet()`:
![screenshot](https://raw.githubusercontent.com/jnutting/AppStoreCatalog/refs/heads/main/Screens/iPhone-screenshot.png)

Here's the iPad layout, presented with `.fullScreenCover()`:
![screenshot](https://raw.githubusercontent.com/jnutting/AppStoreCatalog/refs/heads/main/Screens/iPad-screenshot.png)

Setup:
-----

Start off by importing this SPM package into your project in the usual way,
using [this URL](https://github.com/jnutting/AppStoreCatalog).

Then, create a JSON file with the following structure, containing information
for the products you want to display, as shown below. The images referenced
as URLs will be sized to fit a screen size of a 100-point square. Most screens
in use on modern devices have a pixel density of at least two pixels per point,
so it's recommended to use images that are roughly 200x200.

Each product can also have an optional `externalUrl`, such as a marketing page
for the app. When it's present, the product's cell shows a link button in its
upper right corner, which opens the page in the user's browser. Products without
one simply don't show the button.

The JSON can be contained within your project or hosted on a server, it's up
to you.

```
{ "productGroups" : [
    {   "title" : "Awesome Games",
        "products" : [
            {
                "name" : "FlippyBit",
                "details" : "Party like it's 1979! Flippy Bit makes one of 2014's biggest mobile hits look like it's on an old Atari.",
                "identifier" : "825459863",
                "imageURL" : "https://rebisoft.com/appicons/flippybit512.png"
            },
            {
                "name" : "Pits of Death",
                "details" : "Find your way through a mysterious dungeon. Find the arrow and defeat the dragon before you fall into a pit!",
                "identifier" : "989109750",
                "imageURL" : "https://rebisoft.com/appicons/PitsOfDeathIcon128.png",
                "externalUrl" : "https://rebisoft.com/software/pits-of-death.html"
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
        ]
    },
]}
```

## Very basic usage: 

In your application, import this framework into the view where you want to display it:

```
import AppStoreCatalog
```

Prepare the catalog data somewhere:
```
    // In production code, you should probably do better than using "try!"
    // and force-unwrapping! This snippet just shows the general outline. 
    let data = try! Data(
        contentsOf: Bundle.main.url(
            forResource: "ExampleCatalog",
            withExtension: "json"
        )!
    )
    
    // ... or ...
    let url = URL(string: "https://sample.com/all_products.json")!
    let (data, response) = try await URLSession.shared.data(from: url)
    
    let catalog = try! AppStoreCatalog(data: data) 
```

## Better Usage: Load a remote catalog, with a bundled fallback

A common setup is to host the catalog on a server, so you can update it at any
time, while also bundling a copy in the app for when the network isn't
available. AppStoreCatalog can handle this for you. Each successfully fetched
remote catalog is saved in the session's `URLCache`, and that saved copy is
preferred over the bundled one when the network can't be reached.

The easiest option is a single async call. It tries the remote URL first, then
the last saved remote copy, then the bundled resource:

```
let catalog = try await AppStoreCatalog.load(
    from: "https://sample.com/all_products.json",
    fallbackResource: "ExampleCatalog",   // ExampleCatalog.json in Bundle.main; nil for none
    excluding: "1234567890"               // e.g. the current app's own App Store identifier
)
```

To show something right away and update when the network responds, iterate
`updates(...)` instead. It first yields the saved remote copy (or the bundled
resource), then the fresh remote catalog when it arrives. If the remote fetch
fails, the loop throws after delivering the local value:

```
@State private var catalog: AppStoreCatalog?

    .task {
        do {
            for try await latest in AppStoreCatalog.updates(
                from: "https://sample.com/all_products.json",
                fallbackResource: "ExampleCatalog",
                excluding: "1234567890"
            ) {
                catalog = latest
            }
        } catch {
            print("Couldn't fetch the remote catalog: \(error)")
        }
    }
```

Both functions also accept:

- `in:` — the `Bundle` containing the fallback resource (default `Bundle.main`)
- `session:` — the `URLSession` to fetch with, e.g. one with authentication
  configured (default `URLSession.shared`). Its configuration's `urlCache`
  holds the saved copy.
- `cachePolicy:` — `.fallback` (the default) saves the remote catalog and falls
  back to that saved copy. `.disabled` never reads or writes the cache.

## Displaying the catalog

Whatever method you use to create your AppStoreCatalog instance, when you want
to display the view, do something like this. The closure is optional; If it's provided,
it will be called any time StoreKit fails to show a product page.

```
    // assuming the existence of `@State var presentingSheet: Bool`...
    .sheet(isPresented: $presentingSheet) {
        AppStoreCatalogView(catalog: catalog) { identifier, error in
            print("AppStoreCatalogView failed to show App Store view for product \(identifier):\n\(error.localizedDescription)")
        }
    }

```

It's also possible to choose whether or not `AppStoreCatalogView` will include a
close button, using its `enableCloseButton` parameter. This is not typically
necessary for presentation within a Sheet on iOS, but is definitely useful for a
full screen presentation, and for a sheet on macOS (where it also responds to
the Escape key). The button appears in the toolbar, so the view wraps itself in
a `NavigationStack` to provide one; don't enable the close button if you push
`AppStoreCatalogView` onto a navigation stack of your own. See the included
example applications for full usage details and examples.

Additional notes
-----

Tapping on a displayed product will attempt to display StoreKit's purchase page
for that product. If the product's identifier is invalid or cannot be found on
the app store for any reason, a message will be displayed to the user. You can
also give `AppStoreCatalogView` a closure to be called whenever this happens, in
case you want to log this in some way.

Due to StoreKit limitations, every attempt to display a purchase page fails when
running in the Simulator, so you'll see the failure message for every product.
Run on a device to see it actually work.

### macOS

AppStoreCatalog also works on macOS. The macOS support is newer and has seen
less real-world use than iOS, so please report any problems you run into. Pull
requests to improve this, or any other aspect of this package, are welcome!

On macOS, clicking a product opens its App Store page in a separate, resizable
window, rather than a sheet. That's because StoreKit's macOS product page has no
close button of its own; the window's standard close button (or Command-W)
returns the user to the catalog.

The number of columns adapts to the width available, just as on iOS. When shown
in a sheet, the catalog sizes the sheet to fit three columns on macOS 15 and
later; on macOS 14, sheets use the system's default (narrower) width, which fits
just one. Sheets can't be resized by the user, so if you want the columns to
adapt as the user resizes, show `AppStoreCatalogView` in a window of its own
instead, such as one from a `Window` or `WindowGroup` scene.

**Sandboxed Mac apps must allow outgoing network connections**, or none of the
product images will load (each product will show the placeholder image
instead), and a remote catalog can't be fetched. In Xcode, select your app's
target, go to **Signing & Capabilities > App Sandbox**, and check **Outgoing
Connections (Client)**. This adds the `com.apple.security.network.client`
entitlement. iOS apps don't need anything like this.

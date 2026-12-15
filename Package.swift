// swift-tools-version:5.9
import PackageDescription

// Motor de videos promocionales: `swift run -c release promo <guion.json>`.
let package = Package(
    name: "TCDPromoStudio",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "promo", path: "motor/promo")]
)

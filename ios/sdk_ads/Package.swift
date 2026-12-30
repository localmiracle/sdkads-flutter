// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "sdk_ads",
    platforms: [.iOS(.v15)],
    products: [.library(name: "sdk-ads", targets: ["sdk_ads"])],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/localmiracle/sdkads-ios.git", exact: "0.11.1"),
    ],
    targets: [
        .target(name: "sdk_ads", dependencies: [
            .product(name: "FlutterFramework", package: "FlutterFramework"),
            .product(name: "SDKAds", package: "sdkads-ios"),
        ]),
    ]
)

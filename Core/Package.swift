// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "PersonalCore", products: [.library(name: "PersonalCore", targets: ["PersonalCore"])], targets: [.target(name: "PersonalCore"), .testTarget(name: "PersonalCoreTests", dependencies: ["PersonalCore"])])

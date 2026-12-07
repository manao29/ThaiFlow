// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "ThaiFlow", platforms: [.macOS(.v13)], products: [.executable(name: "ThaiFlow", targets: ["ThaiFlow"])], targets: [.target(name: "ThaiFlowCore"), .executableTarget(name: "ThaiFlow", dependencies: ["ThaiFlowCore"]), .testTarget(name: "ThaiFlowCoreTests", dependencies: ["ThaiFlowCore"])])

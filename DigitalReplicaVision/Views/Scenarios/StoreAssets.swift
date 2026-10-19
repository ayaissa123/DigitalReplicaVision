//
//  StoreAssets.swift
//  DigitalReplicaVision
//
//  Optional realistic models for the supermarket. Every model is looked up by
//  file name in RealityKitContent.rkassets/Store/ (see ASSETS_GUIDE.md). A
//  missing file is not an error: the store keeps today's simple-shape version
//  of that object and the console prints "[Assets] … missing — using
//  placeholder", so assets can be added one at a time.
//
//  Each model is loaded once, turned the right way up, scaled to its real-world
//  size from its measured bounds and moved so its base sits on y = 0. The store
//  then places clones of that prepared copy.
//
//  Debug launch argument: `--preview-asset-test` places the test crate in
//  Store/Debug/ next to the start of the store, to check scaling and facing.
//

import Foundation
import RealityKit
import RealityKitContent

/// Which measurement a model is scaled to match.
nonisolated enum AssetFit: Sendable, Equatable {
    case height(Float)
    case length(Float)
    case longestSide(Float)
}

nonisolated struct AssetSpec: Sendable, Hashable {
    /// File name without extension, inside RealityKitContent.rkassets/Store/.
    let file: String
    let fit: AssetFit
    /// Degrees about the up axis, so the model's front (or the cart's handle side) faces +Z.
    var yawFix: Float = 0
    /// True for models authored Z-up (they load lying on their back).
    var zUp: Bool = false

    static func == (lhs: AssetSpec, rhs: AssetSpec) -> Bool { lhs.file == rhs.file }
    func hash(into hasher: inout Hasher) { hasher.combine(file) }
}

/// Every model, size and rotation fix in one place. Tune here, not in the scene code.
nonisolated enum AssetCatalog {
    static let folder = "Store"

    // a) The participant's cart.
    static let cart = AssetSpec(file: "Cart", fit: .height(1.0), yawFix: 180)
    /// Where the handle bar's centre is on the fitted cart model (metres, base centre = origin),
    /// measured from the Mixall trolley.
    static let cartHandle = SIMD3<Float>(0, 0.97, 0.37)
    static let cartHandleHalfWidth: Float = 0.23
    /// Centre of the basket floor on the fitted cart model, where picked items land.
    static let cartBasketFloor = SIMD3<Float>(0, 0.45, -0.07)

    // b) Products. Index = shelf slot type: 0 tall bottle, 1 large box, 2 can/jar, 3 small box/bag.
    static let slotHeights: [Float] = [0.22, 0.15, 0.12, 0.10]
    static let productsByAisle: [String: [AssetSpec]] = {
        // Flat or lying products are sized by their longest side instead of their height.
        let longest: [String: Float] = ["Product_BreadLoaf": 0.30, "Product_RollsBag": 0.18, "Product_PizzaBox": 0.22,
                                        "Product_TeaBox": 0.16, "Product_SpongePack": 0.15]
        func four(_ names: [String]) -> [AssetSpec] {
            names.enumerated().map { AssetSpec(file: $0.element, fit: longest[$0.element].map { .longestSide($0) } ?? .height(slotHeights[$0.offset])) }
        }
        return [
            "Snacks": four(["Product_SnackBag", "Product_CrackerBox", "Product_NutsJar", "Product_ChipsBag"]),
            "Beverages": four(["Product_WaterBottle", "Product_JuiceCarton", "Product_SodaCan", "Product_TeaBox"]),
            "BeveragesR": four(["Product_WaterBottle", "Product_JuiceCarton", "Product_SodaCan", "Product_TeaBox"]),
            "Bakery": four(["Product_BreadLoaf", "Product_OatsBox", "Product_RollsBag", "Product_CrackerBox"]),
            "Frozen": four(["Product_SmoothieBottle", "Product_PizzaBox", "Product_IceCreamTub", "Product_PeasBag"]),
            "Household": four(["Product_DetergentBottle", "Product_LaundryBox", "Product_SprayBottle", "Product_SpongePack"]),
            "PersonalCare": four(["Product_ShampooBottle", "Product_TissueBox", "Product_Deodorant", "Product_Toothpaste"]),
            "Health": four(["Product_VitaminBottle", "Product_FirstAidBox", "Product_Sunscreen", "Product_Plasters"]),
            "Pantry": four(["Product_CerealBox", "Product_PastaBag", "Product_SauceJar", "Product_RiceBag"]),
        ]
    }()
    static let milk = AssetSpec(file: "Product_MilkCarton", fit: .height(0.22))
    static let yoghurt = AssetSpec(file: "Product_Yoghurt", fit: .height(0.09))
    static let cheese = AssetSpec(file: "Product_Cheese", fit: .height(0.05))
    static let apple = AssetSpec(file: "Fruit_Apple", fit: .height(0.08))
    static let orange = AssetSpec(file: "Fruit_Orange", fit: .height(0.08))
    static let peach = AssetSpec(file: "Fruit_Peach", fit: .height(0.07))
    static let banana = AssetSpec(file: "Fruit_Banana", fit: .longestSide(0.20))
    static let tomato = AssetSpec(file: "Veg_Tomato", fit: .height(0.06))
    static let broccoli = AssetSpec(file: "Veg_Broccoli", fit: .height(0.14))
    static let lettuce = AssetSpec(file: "Veg_Lettuce", fit: .height(0.15))
    static let crate = AssetSpec(file: "Produce_Crate", fit: .height(0.25))

    // c) Fittings. Products on a model shelf sit at these heights (match the model).
    static let shelf = AssetSpec(file: "Shelf_Gondola", fit: .height(1.9))
    /// The Mixall gondola shelf (1.2 m wide, front +Z): tops of its bottom deck and two shelves.
    static let shelfBoardHeights: [Float] = [0.14, 0.67, 1.17]
    static let shelfColumns = 6
    static let shelfLength: Float = 1.2
    static let fridge = AssetSpec(file: "Fridge_Upright", fit: .height(2.11))
    /// Shelf heights inside the fridge model (Mixall open dairy fridge, front faces +Z, 0.82 m deep).
    static let fridgeShelfHeights: [Float] = [0.35, 1.01]
    static let fridgeDepth: Float = 0.82
    /// Mixall checkout counter, scaled 1.43x so its belt is 0.80 m high (4.8 m long, 1.6 m deep,
    /// customer side +Z, belt on the front half towards +X).
    static let checkout = AssetSpec(file: "CheckoutCounter", fit: .height(1.415))
    static let checkoutBeltTop: Float = 0.80
    static let selfCheckout = AssetSpec(file: "SelfCheckout", fit: .height(1.37))
    static let ceilingLight = AssetSpec(file: "CeilingLight", fit: .longestSide(1.2))
    static let basket = AssetSpec(file: "Basket", fit: .height(0.25))
    static let produceStand = AssetSpec(file: "Display_ProduceStand", fit: .height(1.14))
    static let tieredStand = AssetSpec(file: "Display_Pallet", fit: .height(0.69))
    static let stockBox = AssetSpec(file: "Box_ShopLarge", fit: .height(0.24))
    static let register = AssetSpec(file: "Checkout_Register", fit: .height(0.40))

    // d) People and their animations (Mixamo; see the guide).
    static let replica = AssetSpec(file: "Character_Replica", fit: .height(1.70))
    static let shoppers = ["Character_Shopper_A", "Character_Shopper_B", "Character_Shopper_C"].map { AssetSpec(file: $0, fit: .height(1.72)) }
    static let cashier = AssetSpec(file: "Character_Cashier", fit: .height(1.70))
    static let walkAnimation = "Anim_Walk"
    static let idleAnimation = "Anim_Idle"
    static let reachAnimation = "Anim_Reach"

    // e) Lighting and surface images.
    static let environment = "StoreLighting"
    static let floorTexture = "Floor_Tile"
    static let wallTexture = "Wall_Paint"
    static let ceilingTexture = "Ceiling_Panel"

    /// Debug-only test model (a crate authored in centimetres, off-centre).
    static let testAsset = AssetSpec(file: "Debug/TestAsset_Crate", fit: .height(0.4))

    static var allModels: [AssetSpec] {
        var specs: [AssetSpec] = [cart, milk, yoghurt, cheese, apple, orange, peach, banana, tomato, broccoli, lettuce, crate,
                                  shelf, fridge, checkout, ceilingLight, basket, produceStand, tieredStand, stockBox, register, selfCheckout,
                                  replica, cashier] + shoppers
        for list in productsByAisle.values { specs += list }
        var seen = Set<String>()
        return specs.filter { seen.insert($0.file).inserted }
    }
}

/// Loads the optional models once, before the immersive space opens.
@MainActor
final class StoreAssets {
    static let shared = StoreAssets()

    private(set) var isLoaded = false
    private(set) var loadSeconds: Double = 0
    private var prototypes: [String: Entity] = [:]
    private(set) var animations: [String: AnimationResource] = [:]
    private(set) var environment: EnvironmentResource?
    private(set) var textures: [String: TextureResource] = [:]

    var loadedCount: Int { prototypes.count }

    func preload() async {
        guard !isLoaded else { return }
        let start = Date()
        var missing: [String] = []
        var specs = AssetCatalog.allModels
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-asset-test") { specs.append(AssetCatalog.testAsset) }
        #endif
        for spec in specs {
            guard let source = await Self.load("\(AssetCatalog.folder)/\(spec.file)") else { missing.append(spec.file); continue }
            let prepared = Self.normalised(source, spec: spec)
            prototypes[spec.file] = prepared
            let size = prepared.visualBounds(relativeTo: prepared).extents
            print(String(format: "[Assets] %@/%@ loaded (%.2f × %.2f × %.2f m after fitting)", AssetCatalog.folder, spec.file, size.x, size.y, size.z))
        }
        for name in [AssetCatalog.walkAnimation, AssetCatalog.idleAnimation, AssetCatalog.reachAnimation] {
            if let animation = await Self.load("\(AssetCatalog.folder)/\(name)")?.availableAnimations.first {
                animations[name] = animation
            } else {
                missing.append(name)
            }
        }
        environment = try? await EnvironmentResource(named: "\(AssetCatalog.folder)/\(AssetCatalog.environment)", in: realityKitContentBundle)
        if environment == nil { missing.append(AssetCatalog.environment) }
        for name in [AssetCatalog.floorTexture, AssetCatalog.wallTexture, AssetCatalog.ceilingTexture] {
            if let texture = try? await TextureResource(named: "\(AssetCatalog.folder)/\(name)", in: realityKitContentBundle) {
                textures[name] = texture
            } else {
                missing.append(name)
            }
        }
        for name in missing { print("[Assets] \(AssetCatalog.folder)/\(name) missing — using placeholder") }
        loadSeconds = Date().timeIntervalSince(start)
        print(String(format: "[Assets] %d models, %d animations loaded in %.2f s", prototypes.count, animations.count, loadSeconds))
        isLoaded = true
    }

    func has(_ spec: AssetSpec) -> Bool { prototypes[spec.file] != nil }

    /// A fresh copy (sharing meshes and materials) of a prepared model, or nil
    /// when the file is missing and the placeholder should be built instead.
    func instance(_ spec: AssetSpec, named name: String? = nil) -> Entity? {
        guard let prototype = prototypes[spec.file] else { return nil }
        let copy = prototype.clone(recursive: true)
        copy.name = name ?? spec.file
        return copy
    }

    private static func load(_ path: String) async -> Entity? {
        try? await Entity(named: path, in: realityKitContentBundle)
    }

    /// Wraps a loaded model so that its base centre is the origin, its front
    /// faces +Z, and it has the catalogue's real-world size.
    static func normalised(_ source: Entity, spec: AssetSpec) -> Entity {
        let pivot = Entity()
        pivot.name = spec.file
        let holder = Entity()
        holder.name = "\(spec.file)_Model"
        holder.addChild(source)
        var rotation = simd_quatf(angle: degrees(spec.yawFix), axis: [0,1,0])
        if spec.zUp { rotation = rotation * simd_quatf(angle: -.pi / 2, axis: [1,0,0]) }
        holder.orientation = rotation
        pivot.addChild(holder)
        let size = holder.visualBounds(relativeTo: pivot).extents
        let measured: Float
        let target: Float
        switch spec.fit {
        case .height(let value): measured = size.y; target = value
        case .length(let value): measured = size.z; target = value
        case .longestSide(let value): measured = max(size.x, size.y, size.z); target = value
        }
        holder.scale = SIMD3<Float>(repeating: target / max(measured, 0.0001))
        let fitted = holder.visualBounds(relativeTo: pivot)
        holder.position -= SIMD3<Float>(fitted.center.x, fitted.min.y, fitted.center.z)
        return flattened(pivot)
    }

    /// The same model as one parent with its mesh pieces directly under it, each
    /// with its full position, turn and size baked in. A loaded file is several
    /// nested entities per copy; this cuts every copy to 1 + its pieces, which
    /// matters when the store places hundreds of copies (see the entity budget).
    /// Animated or rigged models (characters) are left as they are.
    static func flattened(_ pivot: Entity) -> Entity {
        var parts: [(Entity, ModelComponent)] = []
        var animated = false
        func collect(_ entity: Entity) {
            if !entity.availableAnimations.isEmpty { animated = true }
            if let model = entity.components[ModelComponent.self] {
                parts.append((entity, model))
                if let rigged = entity as? ModelEntity, !rigged.jointNames.isEmpty { animated = true }
            }
            entity.children.forEach(collect)
        }
        collect(pivot)
        guard !animated, !parts.isEmpty else { return pivot }
        let flat = Entity()
        flat.name = pivot.name
        for (entity, model) in parts {
            let piece = ModelEntity()
            piece.name = entity.name
            piece.model = model
            piece.transform = Transform(matrix: entity.transformMatrix(relativeTo: pivot))
            flat.addChild(piece)
        }
        return flat
    }
}

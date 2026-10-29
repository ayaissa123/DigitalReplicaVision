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

    // b) The store: the MixWall supermarket, exported zone by zone from the Unity scene
    //    (see ~/VisionProPipeline/mixwall). Each zone is placed as it is, at the origin.
    static let mixWallFolder = "MixWall"
    static let storeZones = ["Shell", "Ceiling", "Signs", "ZoneProduce", "ZoneBakery", "ZoneBackFridges",
                             "ZoneAisles", "ZoneCandy", "ZoneFreshCounters", "ZoneCheckout", "ZoneEntrance"]

    // c) Separate product models (picked items and the shelf spots they come from),
    //    sized to their real longest side in metres.
    static let mixWallProducts: [AssetSpec] = [
        ("Mix_Bottle_1", 0.400), ("Mix_Bottle_5", 0.170), ("Mix_Bottle_juice_1_1", 0.290),
        ("Mix_Bottle_milk_m_1", 0.280), ("Mix_Bottle_milk_s_1", 0.260), ("Mix_Bottle_water_m_1", 0.260),
        ("Mix_Bottle_water_s_1", 0.240), ("Mix_Box_candy_1_1", 0.170), ("Mix_Box_crispie_1_1", 0.320),
        ("Mix_Box_juice_1_1", 0.250), ("Mix_Box_milk_1_1", 0.220), ("Mix_Box_milk_2_1", 0.180),
        ("Mix_Box_milk_2_5", 0.180), ("Mix_Box_tea_1_1", 0.160), ("Mix_Broccoli", 0.080),
        ("Mix_Cabbage", 0.190), ("Mix_Can_corn_1__1", 0.100), ("Mix_Can_peas_1__1", 0.100),
        ("Mix_Can_soda_1", 0.140), ("Mix_Carrot", 0.190), ("Mix_Cheese_1_1", 0.370),
        ("Mix_Cheese_6_1", 0.110), ("Mix_Cucumber", 0.160), ("Mix_Garlic", 0.070),
        ("Mix_Icecream_5_1", 0.160), ("Mix_Lemon", 0.120), ("Mix_Mushroom", 0.050),
        ("Mix_Orange", 0.080), ("Mix_Pack_chips_1", 0.350), ("Mix_Pack_chips_5", 0.350), ("Mix_Pack_chips_4", 0.350), ("Mix_Pack_chips_7", 0.350),
        ("Mix_Pack_coffe_1", 0.200), ("Mix_Pack_crips_1", 0.100), ("Mix_Pack_pasta_1", 0.250),
        ("Mix_Papaya", 0.150), ("Mix_Pear", 0.140), ("Mix_Potato", 0.130),
        ("Mix_Tomato", 0.120), ("Mix_apple", 0.070), ("Mix_banana", 0.190),
    ].map { AssetSpec(file: "\(mixWallFolder)/Products/\($0.0)", fit: .longestSide($0.1)) }

    /// The model each catalogue product is shown with (product id -> MixWall model).
    /// Products without one keep a simple shape in their own colour.
    static let productModels: [String: String] = [
        // Fresh Produce
        "apples": "Mix_apple", "organic-apples": "Mix_apple", "bananas": "Mix_banana", "avocados": "Mix_Pear",
        "baby-spinach": "Mix_Cabbage", "tomatoes": "Mix_Tomato", "organic-carrots": "Mix_Carrot", "salad-kit": "Mix_Cabbage",
        "sweet-potatoes": "Mix_Potato", "lemons": "Mix_Lemon", "mushrooms": "Mix_Mushroom", "broccoli": "Mix_Broccoli",
        "oranges": "Mix_Orange", "lettuce": "Mix_Cabbage", "garlic": "Mix_Garlic", "exotic-fruit": "Mix_Papaya",
        // Dairy
        "full-cream-milk": "Mix_Box_milk_1_1", "oat-milk": "Mix_Box_milk_2_1", "almond-milk": "Mix_Box_milk_2_5",
        "lactose-free-milk": "Mix_Bottle_milk_s_1", "greek-yoghurt": "Mix_Icecream_5_1", "protein-yoghurt": "Mix_Icecream_5_1",
        "cheese-block": "Mix_Cheese_6_1", "vegan-cheese": "Mix_Cheese_6_1", "kefir": "Mix_Bottle_milk_m_1",
        "cottage-cheese": "Mix_Icecream_5_1", "cream": "Mix_Bottle_milk_s_1", "kids-yoghurt": "Mix_Icecream_5_1",
        // Pantry Snacks
        "crackers": "Mix_Box_crispie_1_1", "mixed-nuts": "Mix_Can_corn_1__1", "protein-bars": "Mix_Box_candy_1_1",
        "potato-chips": "Mix_Pack_chips_1", "rice-cakes": "Mix_Pack_crips_1", "dark-chocolate": "Mix_Box_candy_1_1",
        "granola": "Mix_Box_crispie_1_1", "instant-noodles": "Mix_Pack_pasta_1", "gf-biscuits": "Mix_Box_candy_1_1",
        "dried-fruit": "Mix_Pack_crips_1", "pasta": "Mix_Pack_pasta_1", "pasta-sauce": "Mix_Can_corn_1__1",
        "rice": "Mix_Pack_pasta_1", "spice-mix": "Mix_Can_peas_1__1", "baking-mix": "Mix_Box_crispie_1_1",
        "peanut-butter": "Mix_Can_peas_1__1", "popcorn": "Mix_Pack_crips_1", "cereal": "Mix_Box_crispie_1_1",
        // Drinks
        "cola": "Mix_Can_soda_1", "sugar-free-cola": "Mix_Can_soda_1", "sparkling-water": "Mix_Bottle_water_s_1",
        "still-water": "Mix_Bottle_water_m_1", "energy-drink": "Mix_Can_soda_1", "iced-coffee": "Mix_Bottle_juice_1_1",
        "ground-coffee": "Mix_Pack_coffe_1", "tea": "Mix_Box_tea_1_1", "green-tea": "Mix_Box_tea_1_1",
        "kombucha": "Mix_Bottle_juice_1_1", "orange-juice": "Mix_Box_juice_1_1", "sports-drink": "Mix_Bottle_1",
        "cold-brew": "Mix_Bottle_juice_1_1", "coconut-water": "Mix_Bottle_water_s_1", "oat-latte": "Mix_Box_milk_2_1",
        "lemonade": "Mix_Bottle_juice_1_1", "protein-shake": "Mix_Bottle_milk_s_1",
    ]

    static func mixWallProduct(_ name: String) -> AssetSpec? {
        mixWallProducts.first { $0.file.hasSuffix("/" + name) }
    }

    static let basket = AssetSpec(file: "Basket", fit: .height(0.25))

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
        let specs: [AssetSpec] = [cart, basket, replica, cashier] + shoppers + mixWallProducts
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
    /// The store's zones (MixWall), ready to add to the scene.
    private(set) var zones: [String: Entity] = [:]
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
        for name in AssetCatalog.storeZones {
            let path = "\(AssetCatalog.folder)/\(AssetCatalog.mixWallFolder)/\(name)"
            guard let source = await Self.load(path) else { missing.append("\(AssetCatalog.mixWallFolder)/\(name)"); continue }
            // Placed exactly where the export put it: no fitting, only the hierarchy flattened.
            let pivot = Entity()
            pivot.name = name
            pivot.addChild(source)
            zones[name] = Self.flattened(pivot)
        }
        print("[Assets] \(zones.count) of \(AssetCatalog.storeZones.count) store zones loaded")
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

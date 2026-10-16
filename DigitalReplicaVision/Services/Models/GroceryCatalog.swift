//
//  GroceryCatalog.swift
//  DigitalReplicaVision
//
//  The products the supermarket stocks at each stop. Brands are fictional and
//  the 3D labels stay generic; only the panel text may name real stores or
//  brands, and only when they come from the participant's own data.
//

import Foundation

nonisolated enum PriceLevel: String, Sendable {
    case low = "$ low", mid = "$$ mid", premium = "$$$ premium"
}

/// Simple shape used when a product has no 3D model yet.
nonisolated enum ProductShape: Sendable {
    case round, bunch, leafy, carton, tub, block, bottle, box, can, bag, jar, tray, pack
}

nonisolated struct GroceryProduct: Sendable, Hashable, Identifiable {
    let id: String
    let name: String
    let brand: String
    let price: PriceLevel
    let tags: [String]
    /// Words that, found in the evidence, point straight at this product.
    let keywords: [String]
    let shape: ProductShape
    /// Placeholder colour (r, g, b, 0–1).
    let color: SIMD3<Float>
    /// File name in RealityKitContent.rkassets/Store/ (see AssetCatalog); nil = placeholder shape.
    let model: String?

    /// "Oat milk — Green Leaf · $$ mid"
    var displayLine: String { "\(name) — \(brand) · \(price.rawValue)" }
}

nonisolated enum GroceryCatalog {
    static let stopNames = ["Fresh Produce", "Dairy & Health", "Pantry Snacks", "Drinks"]

    private static func p(_ id: String, _ name: String, _ brand: String, _ price: PriceLevel, _ tags: [String],
                          _ keywords: [String], _ shape: ProductShape, _ color: SIMD3<Float>, _ model: String? = nil) -> GroceryProduct {
        GroceryProduct(id: id, name: name, brand: brand, price: price, tags: tags, keywords: keywords, shape: shape, color: color, model: model)
    }

    static let freshProduce: [GroceryProduct] = [
        p("apples", "Apples", "Fresh Market", .low, ["healthy", "budget", "classic", "snacking"], ["apple", "apples"], .round, [0.85, 0.12, 0.10], "Fruit_Apple"),
        p("organic-apples", "Organic apples", "Green Leaf Organics", .mid, ["organic", "healthy", "ethical"], ["organic apple", "apple"], .round, [0.80, 0.18, 0.12], "Fruit_Apple"),
        p("bananas", "Bananas", "Fresh Market", .low, ["healthy", "budget", "breakfast", "high-protein", "classic"], ["banana", "bananas", "smoothie"], .bunch, [0.98, 0.88, 0.10], "Fruit_Banana"),
        p("avocados", "Avocados", "Fresh Market", .mid, ["healthy", "vegan", "trendy", "breakfast"], ["avocado", "avo", "guacamole"], .round, [0.20, 0.35, 0.12]),
        p("baby-spinach", "Baby spinach", "Green Leaf Organics", .mid, ["healthy", "vegan", "organic", "cooking"], ["spinach", "salad", "green smoothie"], .leafy, [0.16, 0.50, 0.18]),
        p("mixed-berries", "Mixed berries", "Premium Select", .premium, ["healthy", "premium", "breakfast", "trendy"], ["berries", "blueberry", "strawberry", "acai"], .tub, [0.45, 0.10, 0.35]),
        p("tomatoes", "Truss tomatoes", "Fresh Market", .low, ["cooking", "budget", "vegan", "classic"], ["tomato", "tomatoes"], .round, [0.88, 0.15, 0.10], "Veg_Tomato"),
        p("organic-carrots", "Organic carrots", "Green Leaf Organics", .mid, ["organic", "healthy", "cooking", "ethical"], ["carrot", "carrots"], .bag, [0.92, 0.50, 0.10]),
        p("salad-kit", "Pre-cut salad kit", "Everyday Range", .mid, ["convenience", "healthy", "vegetarian"], ["salad kit", "salad"], .bag, [0.40, 0.65, 0.30]),
        p("sweet-potatoes", "Sweet potatoes", "Fresh Market", .low, ["healthy", "cooking", "high-protein", "budget"], ["sweet potato", "sweet potatoes"], .round, [0.65, 0.30, 0.15]),
        p("lemons", "Lemons", "Fresh Market", .low, ["cooking", "healthy", "classic"], ["lemon", "lemons", "lemon juice"], .round, [0.98, 0.90, 0.20]),
        p("mushrooms", "Mushrooms", "Fresh Market", .mid, ["cooking", "vegetarian", "vegan"], ["mushroom", "mushrooms"], .tub, [0.75, 0.65, 0.55]),
        p("fresh-herbs", "Fresh herbs", "Green Leaf Organics", .mid, ["cooking", "organic", "premium"], ["basil", "coriander", "parsley", "herbs", "pesto"], .leafy, [0.20, 0.60, 0.25]),
        p("broccoli", "Broccoli", "Fresh Market", .low, ["healthy", "high-protein", "cooking", "budget"], ["broccoli"], .leafy, [0.15, 0.55, 0.15], "Veg_Broccoli"),
        p("oranges", "Oranges", "Orchard Select", .low, ["healthy", "budget", "classic", "breakfast"], ["orange", "oranges", "mandarin"], .round, [0.95, 0.52, 0.08], "Fruit_Orange"),
        p("lettuce", "Iceberg lettuce", "Fresh Market", .low, ["healthy", "budget", "classic"], ["lettuce", "iceberg"], .leafy, [0.55, 0.78, 0.40], "Veg_Lettuce"),
        p("garlic", "Garlic", "Fresh Market", .low, ["cooking", "budget", "classic"], ["garlic", "garlic bread"], .round, [0.95, 0.93, 0.88]),
        p("exotic-fruit", "Dragon fruit", "Premium Select", .premium, ["premium", "trendy", "healthy"], ["dragon fruit", "exotic", "tropical"], .round, [0.90, 0.20, 0.50]),
    ]

    static let dairyHealth: [GroceryProduct] = [
        p("full-cream-milk", "Full cream milk", "Farmhouse", .low, ["classic", "budget", "family-size", "breakfast"], ["milk", "full cream"], .carton, [1.0, 1.0, 1.0], "Product_MilkCarton"),
        p("oat-milk", "Oat milk", "Green Leaf", .mid, ["vegan", "trendy", "caffeine", "ethical"], ["oat milk", "oat latte", "dairy free", "plant based"], .carton, [0.85, 0.78, 0.60], "Product_MilkCarton"),
        p("almond-milk", "Almond milk", "Green Leaf", .mid, ["vegan", "healthy", "sugar-free"], ["almond milk", "dairy free", "plant based"], .carton, [0.90, 0.85, 0.75], "Product_MilkCarton"),
        p("lactose-free-milk", "Lactose-free milk", "Farmhouse", .mid, ["classic", "healthy"], ["lactose free", "lactose"], .carton, [0.80, 0.90, 1.0], "Product_MilkCarton"),
        p("greek-yoghurt", "Greek yoghurt", "Farmhouse", .mid, ["healthy", "high-protein", "breakfast"], ["greek yoghurt", "greek yogurt", "yoghurt", "yogurt"], .tub, [0.95, 0.95, 0.92], "Product_Yoghurt"),
        p("protein-yoghurt", "High-protein yoghurt", "Everyday Range", .mid, ["high-protein", "healthy", "sugar-free"], ["protein yoghurt", "protein yogurt", "skyr"], .tub, [0.80, 0.88, 1.0], "Product_Yoghurt"),
        p("cheese-block", "Cheese block", "Farmhouse", .low, ["classic", "budget", "family-size", "cooking"], ["cheese", "cheddar", "toastie"], .block, [0.95, 0.85, 0.35], "Product_Cheese"),
        p("vegan-cheese", "Vegan cheese", "Green Leaf", .premium, ["vegan", "trendy"], ["vegan cheese", "plant based", "dairy free"], .block, [0.95, 0.90, 0.60], "Product_Cheese"),
        p("free-range-eggs", "Free-range eggs", "Farmhouse", .mid, ["ethical", "high-protein", "breakfast"], ["eggs", "egg", "free range", "omelette"], .tray, [0.90, 0.80, 0.65]),
        p("cage-eggs", "Eggs (value pack)", "Everyday Range", .low, ["budget", "high-protein", "family-size"], ["eggs", "egg"], .tray, [0.95, 0.90, 0.80]),
        p("butter", "Butter", "Farmhouse", .mid, ["classic", "baking", "cooking"], ["butter"], .block, [0.98, 0.92, 0.55]),
        p("kefir", "Kefir", "Premium Select", .premium, ["healthy", "trendy", "premium"], ["kefir", "gut health", "probiotic"], .bottle, [0.92, 0.92, 0.95]),
        p("multivitamins", "Multivitamins", "Everyday Range", .mid, ["healthy", "convenience"], ["vitamin", "vitamins", "supplement", "multivitamin"], .jar, [0.30, 0.55, 0.85]),
        p("protein-powder", "Protein powder", "Premium Select", .premium, ["high-protein", "premium"], ["protein powder", "whey"], .jar, [0.25, 0.25, 0.30]),
        p("cottage-cheese", "Cottage cheese", "Farmhouse", .low, ["high-protein", "healthy", "budget"], ["cottage cheese"], .tub, [0.98, 0.98, 0.95], "Product_Yoghurt"),
        p("cream", "Thickened cream", "Farmhouse", .mid, ["baking", "cooking", "classic"], ["cream", "thickened cream"], .carton, [0.98, 0.95, 0.85], "Product_MilkCarton"),
        p("kids-yoghurt", "Kids' yoghurt pouches", "Everyday Range", .mid, ["family-size", "convenience", "snacking"], ["kids yoghurt", "lunchbox", "yoghurt pouch"], .pack, [0.95, 0.60, 0.70], "Product_Yoghurt"),
    ]

    static let pantrySnacks: [GroceryProduct] = [
        p("crackers", "Crackers", "Everyday Range", .low, ["budget", "classic", "snacking"], ["crackers", "cheese board"], .box, [0.90, 0.75, 0.40], "Product_CrackerBox"),
        p("mixed-nuts", "Mixed nuts", "Premium Select", .premium, ["healthy", "high-protein", "snacking", "vegan"], ["nuts", "almonds", "cashews", "trail mix"], .jar, [0.70, 0.50, 0.30], "Product_NutsJar"),
        p("protein-bars", "Protein bars", "Everyday Range", .mid, ["high-protein", "convenience", "snacking"], ["protein bar", "protein bars", "muesli bar"], .box, [0.20, 0.45, 0.80]),
        p("potato-chips", "Potato chips", "Everyday Range", .low, ["snacking", "budget", "classic"], ["chips", "crisps"], .bag, [0.95, 0.80, 0.15], "Product_ChipsBag"),
        p("rice-cakes", "Rice cakes", "Green Leaf", .low, ["healthy", "gluten-free", "vegan"], ["rice cakes", "low calorie", "gluten free"], .pack, [0.95, 0.92, 0.85]),
        p("dark-chocolate", "Dark chocolate", "Premium Select", .premium, ["premium", "snacking", "vegan", "ethical"], ["chocolate", "dark chocolate"], .box, [0.35, 0.20, 0.12]),
        p("granola", "Granola", "Green Leaf", .mid, ["breakfast", "healthy", "trendy"], ["granola", "muesli", "oats"], .bag, [0.80, 0.60, 0.30]),
        p("instant-noodles", "Instant noodles", "Everyday Range", .low, ["budget", "convenience"], ["noodles", "ramen", "instant noodles"], .pack, [0.95, 0.35, 0.15]),
        p("gf-biscuits", "Gluten-free biscuits", "Green Leaf", .mid, ["gluten-free", "snacking"], ["gluten free", "gluten-free", "biscuits"], .box, [0.85, 0.70, 0.45]),
        p("dried-fruit", "Dried fruit mix", "Fresh Market", .mid, ["healthy", "vegan", "snacking"], ["dried fruit", "trail mix", "dates"], .bag, [0.65, 0.30, 0.25]),
        p("pasta", "Pasta", "Everyday Range", .low, ["cooking", "budget", "family-size", "classic"], ["pasta", "spaghetti", "penne"], .bag, [0.95, 0.85, 0.50], "Product_PastaBag"),
        p("pasta-sauce", "Pasta sauce", "Farmhouse", .low, ["cooking", "convenience", "vegetarian"], ["pasta sauce", "bolognese", "pasta"], .jar, [0.80, 0.20, 0.12], "Product_SauceJar"),
        p("rice", "Rice", "Everyday Range", .low, ["cooking", "budget", "family-size", "gluten-free"], ["rice", "fried rice", "sushi"], .bag, [0.97, 0.97, 0.95], "Product_RiceBag"),
        p("spice-mix", "Spice mix", "Premium Select", .mid, ["cooking", "trendy"], ["spice", "spices", "curry", "taco", "seasoning"], .jar, [0.75, 0.35, 0.10]),
        p("baking-mix", "Brownie baking mix", "Farmhouse", .mid, ["baking", "family-size"], ["brownie", "cake mix", "baking mix"], .box, [0.40, 0.25, 0.15]),
        p("peanut-butter", "Peanut butter", "Everyday Range", .low, ["high-protein", "budget", "breakfast"], ["peanut butter"], .jar, [0.70, 0.45, 0.20]),
        p("popcorn", "Microwave popcorn", "Everyday Range", .low, ["snacking", "convenience", "budget"], ["popcorn", "movie night"], .box, [0.95, 0.90, 0.60]),
        p("cereal", "Breakfast cereal", "Farmhouse", .low, ["breakfast", "family-size", "classic"], ["cereal", "cornflakes"], .box, [0.85, 0.30, 0.20], "Product_CerealBox"),
    ]

    static let drinks: [GroceryProduct] = [
        p("cola", "Cola", "Classic Cola", .low, ["classic", "caffeine", "snacking"], ["cola", "coke", "soft drink", "soda"], .can, [0.80, 0.10, 0.10], "Product_SodaCan"),
        p("sugar-free-cola", "Sugar-free cola", "Classic Cola", .low, ["sugar-free", "caffeine"], ["sugar free", "diet coke", "zero sugar", "keto"], .can, [0.15, 0.15, 0.15], "Product_SodaCan"),
        p("sparkling-water", "Sparkling water", "Spring Select", .low, ["healthy", "sugar-free", "trendy"], ["sparkling water", "soda water", "mineral water"], .bottle, [0.55, 0.80, 0.95], "Product_WaterBottle"),
        p("still-water", "Still water (value pack)", "Spring Select", .low, ["budget", "healthy", "family-size", "classic"], ["bottled water", "water bottle"], .bottle, [0.70, 0.88, 1.0], "Product_WaterBottle"),
        p("energy-drink", "Energy drink", "Volt", .mid, ["caffeine", "convenience"], ["energy drink", "red bull", "monster energy"], .can, [0.20, 0.75, 0.30], "Product_SodaCan"),
        p("iced-coffee", "Iced coffee", "Farmhouse", .mid, ["caffeine", "convenience"], ["iced coffee", "coffee", "latte"], .carton, [0.55, 0.35, 0.20], "Product_JuiceCarton"),
        p("ground-coffee", "Ground coffee", "Premium Select", .premium, ["caffeine", "premium", "ethical"], ["coffee", "espresso", "barista", "cafe", "café"], .bag, [0.30, 0.18, 0.10]),
        p("tea", "Black tea", "Daily Brew", .low, ["classic", "caffeine", "budget"], ["tea", "english breakfast"], .box, [0.70, 0.20, 0.15], "Product_TeaBox"),
        p("green-tea", "Green tea", "Daily Brew", .mid, ["healthy", "caffeine", "ethical"], ["green tea", "matcha"], .box, [0.40, 0.65, 0.30], "Product_TeaBox"),
        p("kombucha", "Kombucha", "Green Leaf", .premium, ["healthy", "trendy", "premium"], ["kombucha", "gut health", "probiotic"], .bottle, [0.85, 0.55, 0.30], "Product_WaterBottle"),
        p("orange-juice", "Orange juice", "Orchard Select", .mid, ["breakfast", "healthy", "family-size", "classic"], ["orange juice", "juice"], .carton, [0.98, 0.65, 0.10], "Product_JuiceCarton"),
        p("sports-drink", "Sports drink", "Volt", .low, ["high-protein", "convenience"], ["sports drink", "electrolyte", "gatorade", "powerade"], .bottle, [0.20, 0.50, 0.95], "Product_WaterBottle"),
        p("cold-brew", "Cold brew coffee", "Premium Select", .premium, ["caffeine", "trendy", "premium"], ["cold brew", "coffee"], .bottle, [0.25, 0.15, 0.10], "Product_WaterBottle"),
        p("coconut-water", "Coconut water", "Green Leaf", .mid, ["healthy", "vegan", "trendy"], ["coconut water", "coconut", "hydration"], .carton, [0.95, 0.95, 0.90], "Product_JuiceCarton"),
        p("oat-latte", "Oat latte (bottled)", "Green Leaf", .mid, ["vegan", "caffeine", "trendy"], ["oat latte", "oat milk", "latte"], .bottle, [0.80, 0.70, 0.55], "Product_WaterBottle"),
        p("lemonade", "Lemonade", "Classic Cola", .low, ["classic", "family-size", "snacking"], ["lemonade", "soft drink"], .bottle, [0.98, 0.95, 0.60], "Product_WaterBottle"),
        p("protein-shake", "Protein shake", "Everyday Range", .mid, ["high-protein", "convenience"], ["protein shake", "protein smoothie", "shake"], .bottle, [0.30, 0.30, 0.70], "Product_WaterBottle"),
    ]

    /// Products for a stop (0 = Fresh Produce … 3 = Drinks); the checkout has none.
    static func products(forStop stop: Int) -> [GroceryProduct] {
        switch stop {
        case 0: freshProduce
        case 1: dairyHealth
        case 2: pantrySnacks
        case 3: drinks
        default: []
        }
    }

    static func product(id: String) -> GroceryProduct? {
        (freshProduce + dairyHealth + pantrySnacks + drinks).first { $0.id == id }
    }
}

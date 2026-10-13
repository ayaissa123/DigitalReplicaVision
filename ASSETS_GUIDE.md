# Store assets guide

This guide lists the 3D models the supermarket can use, and how to get them
into the app. You can add them **one at a time**: any file that is missing is
replaced by today's simple shapes, and Xcode's console prints a line such as

```
[Assets] Store/Cart missing — using placeholder
```

All names, sizes and rotation fixes live in one place: `AssetCatalog` in
`DigitalReplicaVision/Views/Scenarios/StoreAssets.swift`.

---

## 1. What the scene needs

Put every file in
`Packages/RealityKitContent/Sources/RealityKitContent/RealityKitContent.rkassets/Store/`
with **exactly** the file name in the table (the extension can be `.usdz` or
`.usda`).

Sizes are real-world sizes. The app measures each model and scales it to this
size automatically, so the units in the source file do not matter, but the
model must be the right way up (see step 7).

"Fit" says which measurement the app matches: *height*, *length* (front to
back) or *longest side*.

### a) Shopping cart (most important — the participant holds this)

| File | Used for | Copies | Target size | Fit | Budget |
|---|---|---|---|---|---|
| `Cart.usdz` | Participant's cart; also the trolleys some shoppers push | 1 + up to 3 | Handle 1.00 m high, 0.95 m long, ~0.55 m wide | height | ≤ 30k triangles, 2048 px textures |

The handle must be at the **back** of the model (the side facing +Z after the
rotation fix) and at the **top**. Wheels are spun if their object names contain
`wheel`.

### b) Grocery products

Each shelf has 5 shelves × 7 slots. Each slot type has its own model. Products
are copied many times, so keep them very light.

| File | Aisle / use | Target height | Budget |
|---|---|---|---|
| `Fruit_Apple.usdz` | Produce stop (picked item) | 0.08 m | ≤ 1k triangles, 1024 px |
| `Fruit_Orange.usdz` | Produce stop (picked item) | 0.08 m | ≤ 1k, 1024 px |
| `Fruit_Banana.usdz` | Produce stop (picked item, a small bunch) | 0.06 m (longest side ~0.2 m) | ≤ 2k, 1024 px |
| `Veg_Tomato.usdz`, `Veg_Broccoli.usdz`, `Veg_Lettuce.usdz` | Produce display | 0.06 / 0.14 / 0.15 m | ≤ 1k each |
| `Produce_Crate.usdz` | Wooden/plastic crates on the produce table (×8) | 0.25 m (≈ 0.5 × 0.35 m top) | ≤ 2k |
| `Product_MilkCarton.usdz` | Dairy (picked item) | 0.22 m | ≤ 500 |
| `Product_Yoghurt.usdz` | Dairy (picked item) | 0.09 m | ≤ 500 |
| `Product_Cheese.usdz` | Dairy (picked item) | 0.05 m | ≤ 500 |
| `Product_SnackBag.usdz` | Snacks "snack mix" (picked item) | 0.22 m | ≤ 500 |
| `Product_CrackerBox.usdz` | Snacks + bakery "crackers" (picked item) | 0.15 m | ≤ 300 |
| `Product_NutsJar.usdz` | Snacks "nuts" (picked item) | 0.12 m | ≤ 800 |
| `Product_ChipsBag.usdz` | Snacks "crisps" (picked item) | 0.10 m | ≤ 500 |
| `Product_WaterBottle.usdz` | Drinks (picked item) | 0.22 m | ≤ 800 |
| `Product_JuiceCarton.usdz` | Drinks (picked item) | 0.15 m | ≤ 300 |
| `Product_SodaCan.usdz` | Drinks "cola" (picked item) — **no real brand** | 0.12 m | ≤ 500 |
| `Product_TeaBox.usdz` | Drinks "tea" (picked item) | 0.10 m | ≤ 300 |
| `Product_CerealBox.usdz`, `Product_PastaBag.usdz`, `Product_SauceJar.usdz`, `Product_RiceBag.usdz` | Pantry-style filler | 0.22 / 0.15 / 0.12 / 0.10 m | ≤ 500 each |
| `Product_BreadLoaf.usdz`, `Product_OatsBox.usdz`, `Product_RollsBag.usdz` | Bakery | 0.22 / 0.15 / 0.12 m | ≤ 500 each |
| `Product_SmoothieBottle.usdz`, `Product_PizzaBox.usdz`, `Product_IceCreamTub.usdz`, `Product_PeasBag.usdz` | Frozen | 0.22 / 0.15 / 0.12 / 0.10 m | ≤ 500 each |
| `Product_DetergentBottle.usdz`, `Product_LaundryBox.usdz`, `Product_SprayBottle.usdz`, `Product_SpongePack.usdz` | Household | 0.22 / 0.15 / 0.12 / 0.10 m | ≤ 500 each |
| `Product_ShampooBottle.usdz`, `Product_TissueBox.usdz`, `Product_Deodorant.usdz`, `Product_Toothpaste.usdz` | Personal care | 0.22 / 0.15 / 0.12 / 0.10 m | ≤ 500 each |
| `Product_VitaminBottle.usdz`, `Product_FirstAidBox.usdz`, `Product_Sunscreen.usdz`, `Product_Plasters.usdz` | Health | 0.22 / 0.15 / 0.12 / 0.10 m | ≤ 500 each |

Only the first 4 snack and drink products, and the dairy and fruit models, are
"picked" items that fly into the cart. Get those first.

### c) Store fittings

| File | Used for | Copies | Target size | Fit | Budget |
|---|---|---|---|---|---|
| `Shelf_Gondola.usdz` | Single-sided shelf unit (frame only, no products) | 9 | 2.2 m high, 1.44 m wide, 0.55 m deep | height | ≤ 5k, 2048 px |
| `Fridge_Upright.usdz` | Dairy fridge (glass-door upright) | 1 | 2.0 m high, ~1.9 m wide | height | ≤ 10k |
| `CheckoutCounter.usdz` | Checkout lane with belt and register | 4 | 0.95 m high to the belt, ~1.8 m long | height | ≤ 10k |
| `CeilingLight.usdz` | Ceiling light fitting (troffer) | ~20 | 0.10 m deep, ~1.2 m long | longest side | ≤ 500 |
| `Basket.usdz` | Hand baskets some shoppers carry | 1–2 | 0.25 m high | height | ≤ 3k |

### d) People (Mixamo — see step 5)

| File | Used for | Copies | Target size | Budget |
|---|---|---|---|---|
| `Character_Replica.usdz` | The replica | 1 | 1.70 m tall | ≤ 40k triangles, 2048 px |
| `Character_Shopper_A.usdz`, `_B`, `_C` | Other shoppers (reused) | up to 6 | 1.65–1.80 m | ≤ 30k each |
| `Character_Cashier.usdz` (optional; Shopper_A is used if missing) | Cashier | 1 | 1.70 m | ≤ 30k |
| `Anim_Walk.usdz` | Walking animation | — | — | — |
| `Anim_Idle.usdz` | Standing idle animation | — | — | — |
| `Anim_Reach.usdz` | Reaching / picking up animation | — | — | — |

### e) Lighting and surfaces (images, not models)

| File | Used for | Notes |
|---|---|---|
| `StoreLighting.exr` (or `.hdr`) | Image-based lighting for the whole store | An indoor, evenly lit HDRI, 2K is plenty |
| `Floor_Tile.png` | Floor tile colour | One tile per image (the app repeats it per 1.2 m tile), 1024 px |
| `Wall_Paint.png` | Painted wall finish | 1024 px, very subtle |
| `Ceiling_Panel.png` | Ceiling tile | One panel per image, 1024 px |

### Performance budget (whole scene)

- About **0.5–1 million triangles** in total. Products are the risk: there are
  roughly 300 of them, so 500 triangles each is already 150k.
- Textures: **2048 × 2048 maximum**, **1024 × 1024 for products and fruit**.
- Prefer one material per product. Avoid packs where a single box is
  thousands of triangles; write the asset down below as "too heavy" and look
  for a lighter one.
- The 8 long background shelves at the sides of the store stay as simple
  batched shapes on purpose; they would add over 1,000 extra objects.

---

## 2. Where to look

**Unity Asset Store** (assetstore.unity.com, filter *Price: Free*). Search for:
`free supermarket`, `grocery store props`, `supermarket pack`, `shopping cart`,
`shopping trolley`, `food pack`, `low poly food`, `fruit and vegetables`,
`retail shelves`, `store shelf`, `refrigerator`, `checkout counter`,
`cash register`.

**Mixamo** (mixamo.com, free Adobe account). Characters: pick any realistic
character such as those in the *Characters* tab (e.g. a casual adult).
Animations: search `Walking`, `Idle` (or `Standing Idle`), `Picking Up` or
`Reaching`.

**Other free sources with clear licences**

- **Poly Haven** (polyhaven.com, CC0): HDRIs for `StoreLighting.exr` (search
  "indoor", "warehouse", "office" or "studio"), and floor/wall textures.
- **Kenney** (kenney.nl) and **Quaternius** (quaternius.com), CC0: simpler,
  stylised food and furniture — backup only.
- **Sketchfab**: only models marked **CC0** or **CC-BY** with downloads
  enabled. Sketchfab can download as USDZ directly for many models.

Before using anything, add it to `ASSET_CREDITS.md`.

**No real brands.** If a product shows a real logo (for example a real cola
can), either replace its label texture with a plain one (any image editor), or
don't use it.

---

## 3. Step by step

### Step 1 — Get the asset into Unity

1. Open the asset's page on the Unity Asset Store, click **Add to My Assets**.
2. Check **"Supported Unity versions"** on the page and install that version
   with **Unity Hub** (any later LTS version usually works).
3. In Unity Hub create a new **3D (Built-In Render Pipeline)** project.
4. In Unity: **Window → Package Manager → My Assets**, find the asset,
   **Download**, then **Import** (keep everything ticked).

### Step 2 — Find the model and texture files

1. In Unity's **Project** window, open the asset's folder (usually under
   `Assets/<PackName>/`).
2. Models are in a `Models` or `Meshes` folder (`.fbx` files). Textures are in
   `Textures` (`.png`/`.tga`).
3. Right-click the folder → **Show in Finder** to get to the real files.
4. Copy the `.fbx` you need and its textures into a working folder on your
   Mac, e.g. `~/Desktop/StoreAssets/Cart/`.

Some packs contain **audio files** (`.wav`, `.mp3`, `.ogg`). Do not copy those
anywhere near the app.

### Step 3 — Convert FBX to USDZ

Use Apple's **Reality Converter** (free, from developer.apple.com → Augmented
Reality → Tools).

1. Drag the `.fbx` into Reality Converter.
2. If the model is lying on its side, it was made Z-up: in the **Properties**
   panel (right side) rotate it −90° around X (or set the up axis to Y, if
   your version shows that option).
3. Check the size readout. Exact size doesn't matter (the app rescales it),
   but if it is shown as e.g. 100 m tall, set the **units** to centimetres so
   the preview is sensible.
4. **File → Export** as `.usdz` with the exact name from the table, e.g.
   `Cart.usdz`.

(Alternative: open the RealityKitContent package in **Reality Composer Pro**
— double-click `Packages/RealityKitContent/Package.realitycomposerpro` — and
drag the FBX into the project browser; it converts on import.)

### Step 4 — Put the textures back on (PBR)

Unity materials don't survive conversion, so the model may look white.

In Reality Converter, select the material in the **Materials** panel and drop
each texture into the matching slot:

| Unity texture | Reality Converter slot |
|---|---|
| Albedo / Base Map / `_BaseColor` / `_MainTex` | **Base Color** |
| Normal Map (`_Normal`, `_BumpMap`) | **Normal** |
| Metallic (`_Metallic`) | **Metallic** |
| Smoothness (often stored in the metallic map's alpha channel) | **Roughness**, but **inverted** |
| Occlusion (`_AO`) | **Ambient Occlusion** |

**Roughness = 1 − smoothness.** If the pack has a roughness map, use it
directly. Otherwise:

1. Open the smoothness image (or the metallic map, if smoothness is in its
   alpha channel) in an image editor (Photoshop, GIMP, Pixelmator, Affinity).
2. If smoothness is in the alpha channel, copy the alpha into a new greyscale
   image first.
3. Invert it (**Image → Adjustments → Invert**, GIMP: **Colors → Invert**).
4. Save as `<name>_Roughness.png` and drop it in the **Roughness** slot.

If there is no smoothness map at all, leave roughness at about 0.5 (plastic)
or 0.3 (glossy packaging).

Resize textures larger than 2048 px (1024 px for products) before adding them
(Preview → Tools → Adjust Size works).

### Step 5 — Characters and animations (Mixamo)

1. On mixamo.com choose a character, then **Download** with
   *Format: FBX Binary*, *Pose: T-pose*. This is the character file.
2. With **the same character selected**, choose the **Walking** animation.
   Tick **In Place**. Download with *Format: FBX Binary*, *Skin: With Skin*,
   *Frames per second: 30*.
3. Do the same for **Idle** and **Picking Up** (or **Reaching**).
4. Convert each FBX in Reality Converter (step 3) and name them:
   - character → `Character_Replica.usdz`
   - walk → `Anim_Walk.usdz`, idle → `Anim_Idle.usdz`, pick → `Anim_Reach.usdz`

The app keeps **animations in separate files** and plays them on the
character. That only works when the skeletons match, which is why every
animation must be downloaded with the same Mixamo skeleton. Every Mixamo
character uses the same bone names, so the shoppers (`Character_Shopper_A/B/C`)
can share the same three animation files.

### Step 6 — Add the files to the app

1. In Finder, open
   `Packages/RealityKitContent/Sources/RealityKitContent/RealityKitContent.rkassets/`.
2. Create a folder `Store` if it isn't there, and copy the `.usdz` / image
   files into it.
3. In Xcode, build and run. In the console, files that loaded print e.g.
   `[Assets] Store/Cart loaded (1.00 m tall after fitting)`; files still
   missing print `… missing — using placeholder`.

### Step 7 — Check size and direction in Reality Composer Pro

1. Open `Packages/RealityKitContent/Package.realitycomposerpro`.
2. Select the model in the project browser and look at it in the viewport:
   - **Up** must be up (+Y).
   - The **front** of shelves, fridges and products, and the **handle side**
     of the cart, should face **+Z** (towards you in the default view).
     Characters should face +Z too (Mixamo characters already do).
3. If a model faces the wrong way, you don't need to edit it: change its
   `yawFix` (degrees) in `AssetCatalog`. If it is lying down, set
   `zUp: true`.
4. Run the app with the debug launch argument `--preview-asset-test` (see the
   README section in `StoreAssets.swift`) to place a test model next to the
   start of the store.

---

## 4. Notes on assets that turned out too heavy

| Asset | Problem | Replacement |
|---|---|---|
| _(add here)_ | | |

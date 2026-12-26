import Foundation

/// Original, hand-tuned pixel art for the built-in Pikachu character.
///
/// Frames are generated from a small parametric pose description instead of a binary asset so the
/// repository stays text-only, diffable, and easy to tune. The output is an ordinary
/// `Character`, identical in shape to one decoded from a `.pokechar` bundle.
public enum PikachuArt {
    public static let canvasWidth = 48
    public static let canvasHeight = 48

    public static let character: Character = {
        do {
            return try build()
        } catch {
            preconditionFailure("Built-in Pikachu artwork failed validation: \(error)")
        }
    }()

    // MARK: - Palette

    enum Color: UInt8 {
        case clear = 0
        case ink
        case black
        case yellow
        case yellowLight
        case yellowShade
        case cheek
        case cheekGlow
        case white
        case brown
        case brownDark
        case spark
        case pink
    }

    static let palette = PixelPalette(colors: [
        .clear,
        PixelColor(r: 0x2B, g: 0x1D, b: 0x18), // ink outline
        PixelColor(r: 0x17, g: 0x13, b: 0x13), // ear tips, eyes
        PixelColor(r: 0xFF, g: 0xD4, b: 0x3B), // Pikachu yellow
        PixelColor(r: 0xFF, g: 0xEA, b: 0x75), // highlight
        PixelColor(r: 0xF2, g: 0xA9, b: 0x1D), // shade
        PixelColor(r: 0xF0, g: 0x4B, b: 0x3F), // cheeks
        PixelColor(r: 0xFF, g: 0x9B, b: 0x85), // cheek glow, tongue
        PixelColor(r: 0xFF, g: 0xFF, b: 0xFF), // glints, sparks
        PixelColor(r: 0xA4, g: 0x5E, b: 0x2A), // tail base brown
        PixelColor(r: 0x6F, g: 0x3D, b: 0x1D), // deep tail shadow
        PixelColor(r: 0x69, g: 0xE4, b: 0xFF), // electric cyan
        PixelColor(r: 0xFF, g: 0x7A, b: 0x9C), // hearts
    ])

    // MARK: - Pose model

    struct Pose {
        enum Eyes { case open, closed, happy, wink, determined }
        enum Mouth { case smile, open, flat }
        enum Tail { case rest, swishA, swishB, low, lowB }
        enum Paws { case rest, leftUp, rightUp, bothUp }

        enum Effect {
            case sparkle(x: Int, y: Int, big: Bool)
            case heart(x: Int, y: Int)
            case bolt(x: Int, y: Int)
            case z(x: Int, y: Int, size: Int)
            case sweat(x: Int, y: Int)
        }

        var eyes: Eyes = .open
        var mouth: Mouth = .smile
        var bounce: Int = 0
        var headDrop: Int = 0
        var earLeft: (dx: Int, dy: Int) = (0, 0)
        var earRight: (dx: Int, dy: Int) = (0, 0)
        var tail: Tail = .rest
        var paws: Paws = .rest
        /// Index into the four-frame side-view run cycle; when set the frame is drawn in profile.
        var runFrame: Int? = nil
        var effects: [Effect] = []
    }

    // MARK: - Build

    static func build() throws -> Character {
        var frames: [SpriteFrame] = []
        var frameIndex: [String: Int] = [:]

        func add(_ name: String, _ pose: Pose) {
            guard let frame = render(pose).makeFrame() else { return }
            frameIndex[name] = frames.count
            frames.append(frame)
        }

        func clip(_ kind: ClipKind, _ names: [String], _ durations: [TimeInterval]) -> (ClipKind, AnimationClip) {
            let indices = names.compactMap { frameIndex[$0] }
            return (kind, AnimationClip(frameIndices: indices, frameDurations: durations))
        }

        // Idle: slow breath with a swaying tail.
        add("idle-0", Pose(tail: .rest))
        add("idle-1", Pose(bounce: 1, tail: .swishA))
        add("idle-2", Pose(tail: .rest))
        add("idle-3", Pose(tail: .swishB))

        // Blink.
        add("blink", Pose(eyes: .closed, tail: .swishA))

        // Ear twitch: flick left, flick right, perk, settle.
        add("ears-0", Pose(earLeft: (-1, -1), tail: .rest))
        add("ears-1", Pose(earLeft: (-1, 0), earRight: (1, -1), tail: .swishA))
        add("ears-2", Pose(bounce: -1, earLeft: (0, -1), earRight: (1, -1), tail: .swishA))
        add("ears-3", Pose(bounce: 1, earLeft: (0, 0), earRight: (0, 0), tail: .swishB))

        // Wink with a tiny sparkle.
        add("wink", Pose(eyes: .wink, tail: .swishA, effects: [.sparkle(x: 5, y: 25, big: false)]))

        // Tail wag one-shot.
        add("tail-0", Pose(tail: .swishA, effects: [.sparkle(x: 4, y: 33, big: false)]))
        add("tail-1", Pose(tail: .swishB))
        add("tail-2", Pose(bounce: -1, tail: .swishA))
        add("tail-3", Pose(tail: .swishB))

        // Cheer: squash, launch, apex with hearts, descend, land.
        add("cheer-0", Pose(eyes: .happy, mouth: .open, bounce: 2, tail: .low, paws: .rest))
        add("cheer-1", Pose(eyes: .happy, mouth: .open, bounce: -2, tail: .swishA, paws: .bothUp,
                            effects: [.heart(x: 2, y: 5), .sparkle(x: 42, y: 7, big: true)]))
        add("cheer-2", Pose(eyes: .happy, mouth: .open, bounce: -3, tail: .swishA, paws: .bothUp,
                            effects: [.heart(x: 2, y: 3), .heart(x: 39, y: 10), .sparkle(x: 11, y: 1, big: false)]))
        add("cheer-3", Pose(eyes: .happy, mouth: .open, bounce: -1, tail: .swishB, paws: .bothUp,
                            effects: [.sparkle(x: 4, y: 10, big: true), .heart(x: 38, y: 21)]))
        add("cheer-4", Pose(eyes: .happy, mouth: .open, bounce: 1, tail: .rest, paws: .rest,
                            effects: [.sparkle(x: 5, y: 28, big: false), .sparkle(x: 40, y: 22, big: false)]))

        // Typing: bouncy paws with alternating cheek sparks.
        add("typing-0", Pose(bounce: 0, tail: .swishA, paws: .leftUp,
                             effects: [.sparkle(x: 4, y: 26, big: false)]))
        add("typing-1", Pose(bounce: -1, tail: .swishB, paws: .rightUp,
                             effects: [.sparkle(x: 40, y: 22, big: false)]))
        add("typing-2", Pose(mouth: .open, bounce: 0, tail: .swishA, paws: .leftUp,
                             effects: [.bolt(x: 5, y: 17)]))
        add("typing-3", Pose(bounce: 1, tail: .swishB, paws: .rightUp,
                             effects: [.bolt(x: 40, y: 25)]))

        // Frenzy: determined brows, rapid bounce, sweat, and two electric bolts.
        add("frenzy-0", Pose(eyes: .determined, mouth: .open, bounce: 0, tail: .swishA, paws: .bothUp,
                             effects: [.bolt(x: 3, y: 16), .bolt(x: 41, y: 19), .sweat(x: 33, y: 15)]))
        add("frenzy-1", Pose(eyes: .determined, mouth: .open, bounce: -1, tail: .swishB, paws: .bothUp,
                             effects: [.bolt(x: 5, y: 21), .bolt(x: 39, y: 14), .sweat(x: 34, y: 17)]))
        add("frenzy-2", Pose(eyes: .determined, mouth: .smile, bounce: 0, tail: .swishA, paws: .bothUp,
                             effects: [.bolt(x: 4, y: 19), .bolt(x: 40, y: 22), .sparkle(x: 39, y: 36, big: false)]))
        add("frenzy-3", Pose(eyes: .determined, mouth: .open, bounce: 1, tail: .swishB, paws: .bothUp,
                             effects: [.bolt(x: 3, y: 14), .bolt(x: 41, y: 16), .sweat(x: 32, y: 16)]))

        // Sleep: drooped ears, closed eyes, slow breathing, rising Zzz.
        add("sleep-0", Pose(eyes: .closed, mouth: .flat, headDrop: 2, earLeft: (-3, 6), earRight: (3, 6),
                            tail: .low, effects: [.z(x: 36, y: 15, size: 3)]))
        add("sleep-1", Pose(eyes: .closed, mouth: .flat, bounce: 1, headDrop: 2, earLeft: (-3, 6),
                            earRight: (3, 6), tail: .lowB,
                            effects: [.z(x: 36, y: 13, size: 3), .z(x: 40, y: 7, size: 4)]))
        add("sleep-2", Pose(eyes: .closed, mouth: .flat, headDrop: 2, earLeft: (-3, 6), earRight: (3, 6),
                            tail: .low, effects: [.z(x: 35, y: 11, size: 3), .z(x: 39, y: 5, size: 4)]))
        add("sleep-3", Pose(eyes: .closed, mouth: .flat, bounce: 1, headDrop: 2, earLeft: (-3, 6),
                            earRight: (3, 6), tail: .lowB,
                            effects: [.z(x: 36, y: 9, size: 3), .z(x: 40, y: 3, size: 4),
                                      .z(x: 33, y: 6, size: 2)]))

        // Walk: a four-frame side-profile run cycle used while travelling between perches:
        // crouch, push-off, airborne stretch, and landing. The app mirrors it to face the direction
        // of travel, so one set of right-facing art reads correctly both ways.
        for frame in 0..<4 {
            add("walk-\(frame)", Pose(runFrame: frame))
        }

        let clips: [ClipKind: AnimationClip] = Dictionary(uniqueKeysWithValues: [
            clip(.idle, ["idle-0", "idle-1", "idle-2", "idle-3"], [0.46, 0.40, 0.46, 0.40]),
            clip(.blink, ["blink"], [0.15]),
            clip(.ears, ["ears-0", "ears-1", "ears-2", "ears-3"], [0.09, 0.11, 0.10, 0.08]),
            clip(.wink, ["wink"], [0.72]),
            clip(.tailWag, ["tail-0", "tail-1", "tail-2", "tail-3"], [0.11, 0.11, 0.11, 0.11]),
            clip(.cheer, ["cheer-0", "cheer-1", "cheer-2", "cheer-3", "cheer-4"], [0.12, 0.16, 0.20, 0.16, 0.16]),
            clip(.typing, ["typing-0", "typing-1", "typing-2", "typing-3"], [0.09, 0.09, 0.09, 0.09]),
            clip(.frenzy, ["frenzy-0", "frenzy-1", "frenzy-2", "frenzy-3"], [0.07, 0.07, 0.07, 0.07]),
            clip(.sleep, ["sleep-0", "sleep-1", "sleep-2", "sleep-3"], [0.80, 0.65, 0.80, 0.65]),
            clip(.walk, ["walk-0", "walk-1", "walk-2", "walk-3"], [0.085, 0.075, 0.095, 0.075]),
        ])

        return try Character(
            id: "pikachu",
            name: "Pikachu",
            author: "Pokekute",
            summary: "An electric little buddy who loves to keep you company while you type.",
            width: canvasWidth,
            height: canvasHeight,
            palette: palette,
            frames: frames,
            clips: clips
        )
    }

    // MARK: - Rendering

    static func render(_ pose: Pose) -> PixelCanvas {
        if let runFrame = pose.runFrame {
            return renderRun(runFrame)
        }
        var canvas = PixelCanvas(width: canvasWidth, height: canvasHeight)
        let bounce = pose.bounce
        let headShift = bounce + pose.headDrop

        drawTail(pose.tail, bounce: bounce, onto: &canvas)
        drawEar(isLeft: true, dx: pose.earLeft.dx, dy: pose.earLeft.dy, shiftY: headShift, onto: &canvas)
        drawEar(isLeft: false, dx: pose.earRight.dx, dy: pose.earRight.dy, shiftY: headShift, onto: &canvas)
        drawBody(bounce: bounce, onto: &canvas)
        drawFeet(bounce: bounce, onto: &canvas)
        drawHead(pose: pose, shiftY: headShift, onto: &canvas)
        drawFace(pose: pose, shiftY: headShift, onto: &canvas)
        drawPaws(pose.paws, bounce: bounce, onto: &canvas)
        drawEffects(pose.effects, onto: &canvas)
        return canvas
    }

    private static func drawTail(_ tail: Pose.Tail, bounce: Int, onto canvas: inout PixelCanvas) {
        var colors = PixelCanvas(width: canvasWidth, height: canvasHeight)
        let blade: [(Int, Int)]
        let stem: [(Int, Int)]
        let base: [(Int, Int)]
        switch tail {
        case .rest:
            blade = [(44, 7), (46, 17), (36, 25), (31, 17)]
            stem = [(31, 19), (36, 24), (31, 28), (36, 31)]
            base = [(36, 31), (32, 38)]
        case .swishA:
            blade = [(44, 7), (46, 17), (37, 24), (32, 16)]
            stem = [(32, 18), (37, 23), (32, 27), (37, 30)]
            base = [(37, 30), (32, 38)]
        case .swishB:
            blade = [(43, 8), (45, 18), (35, 26), (30, 18)]
            stem = [(30, 20), (35, 25), (30, 29), (35, 32)]
            base = [(35, 32), (32, 38)]
        case .low:
            blade = [(42, 19), (45, 28), (36, 34), (30, 27)]
            stem = [(30, 29), (36, 33), (32, 35), (36, 36)]
            base = [(36, 36), (32, 39)]
        case .lowB:
            blade = [(42, 20), (45, 29), (36, 35), (30, 28)]
            stem = [(30, 30), (36, 34), (32, 36), (36, 37)]
            base = [(36, 37), (32, 39)]
        }
        let shift: ((Int, Int)) -> (Int, Int) = { point in (point.0, point.1 + bounce) }
        let shiftedBlade = blade.map(shift)
        let shiftedStem = stem.map(shift)
        let shiftedBase = base.map(shift)

        // A broad diagonal blade above a compact zigzag stem: Pikachu's lightning-bolt tail.
        colors.fillPolygon(shiftedBlade, index: Color.yellow.rawValue)
        colors.stroke(shiftedStem, brush: 4, index: Color.yellow.rawValue)
        colors.stroke(shiftedBase, brush: 5, index: Color.brown.rawValue)

        // Soft highlight just below the tip of the blade.
        if let tip = shiftedBlade.first {
            colors.fillRect(x: tip.0 - 3, y: tip.1 + 2, width: 2, height: 3, index: Color.yellowLight.rawValue)
            colors.fillRect(x: tip.0 - 5, y: tip.1 + 6, width: 2, height: 2, index: Color.yellowLight.rawValue)
        }
        compositeOutlined(colors, onto: &canvas)
    }

    private static func drawEar(isLeft: Bool, dx: Int, dy: Int, shiftY: Int, onto canvas: inout PixelCanvas) {
        var colors = PixelCanvas(width: canvasWidth, height: canvasHeight)
        let fill: [(Int, Int)]
        let tip: [(Int, Int)]
        if isLeft {
            fill = [(12, 20), (5 + dx, 9 + dy), (10 + dx, 4 + dy), (17, 16)].map { ($0.0, $0.1 + shiftY) }
            tip = [(10 + dx, 4 + dy), (5 + dx, 9 + dy), (8 + dx, 11 + dy), (11 + dx, 7 + dy)].map { ($0.0, $0.1 + shiftY) }
        } else {
            fill = [(34, 20), (41 + dx, 9 + dy), (36 + dx, 4 + dy), (29, 16)].map { ($0.0, $0.1 + shiftY) }
            tip = [(36 + dx, 4 + dy), (41 + dx, 9 + dy), (38 + dx, 11 + dy), (35 + dx, 7 + dy)].map { ($0.0, $0.1 + shiftY) }
        }
        colors.fillPolygon(fill, index: Color.yellow.rawValue)
        colors.fillPolygon(tip, index: Color.black.rawValue)
        compositeOutlined(colors, onto: &canvas)
    }

    private static func drawBody(bounce: Int, onto canvas: inout PixelCanvas) {
        let cy = 36 + bounce
        canvas.fillEllipse(cx: 23, cy: cy, rx: 10, ry: 9, index: Color.ink.rawValue)
        canvas.fillEllipse(cx: 23, cy: cy, rx: 9, ry: 8, index: Color.yellow.rawValue)
        // Shade the lower-right curve while keeping the upper-left bright.
        canvas.fillEllipse(cx: 24, cy: cy + 1, rx: 8, ry: 7, index: Color.yellowShade.rawValue)
        canvas.fillEllipse(cx: 22, cy: cy, rx: 8, ry: 7, index: Color.yellow.rawValue)
        canvas.fillEllipse(cx: 21, cy: cy + 1, rx: 4, ry: 4, index: Color.yellowLight.rawValue)
        canvas.fillEllipse(cx: 21, cy: cy + 1, rx: 3, ry: 3, index: Color.yellow.rawValue)
        // Brown back stripes peek around the sides.
        canvas.fillRect(x: 15, y: cy - 3, width: 2, height: 4, index: Color.brown.rawValue)
        canvas.fillRect(x: 30, y: cy - 3, width: 2, height: 4, index: Color.brown.rawValue)
    }

    private static func drawFeet(bounce: Int, onto canvas: inout PixelCanvas) {
        let cy = 43 + bounce
        for cx in [17, 29] {
            canvas.fillEllipse(cx: cx, cy: cy, rx: 5, ry: 3, index: Color.ink.rawValue)
            canvas.fillEllipse(cx: cx, cy: cy, rx: 4, ry: 2, index: Color.yellow.rawValue)
            canvas.fillEllipse(cx: cx, cy: cy - 1, rx: 2, ry: 1, index: Color.yellowLight.rawValue)
            canvas[cx - 1, cy + 2] = Color.ink.rawValue
            canvas[cx + 1, cy + 2] = Color.ink.rawValue
        }
    }

    private static func drawHead(pose: Pose, shiftY: Int, onto canvas: inout PixelCanvas) {
        let cy = 24 + shiftY
        canvas.fillEllipse(cx: 23, cy: cy, rx: 13, ry: 11, index: Color.ink.rawValue)
        canvas.fillEllipse(cx: 23, cy: cy, rx: 12, ry: 10, index: Color.yellow.rawValue)
        canvas.fillEllipse(cx: 24, cy: cy + 1, rx: 11, ry: 9, index: Color.yellowShade.rawValue)
        canvas.fillEllipse(cx: 22, cy: cy, rx: 11, ry: 9, index: Color.yellow.rawValue)
        canvas.fillEllipse(cx: 17, cy: cy - 5, rx: 4, ry: 2, index: Color.yellowLight.rawValue)
    }

    private static func drawFace(pose: Pose, shiftY: Int, onto canvas: inout PixelCanvas) {
        let cy = 24 + shiftY
        // Cheeks first so eyes can overlap their upper-inner corners cleanly.
        for cx in [15, 31] {
            canvas.fillEllipse(cx: cx, cy: cy + 4, rx: 2, ry: 2, index: Color.cheek.rawValue)
            canvas[cx - 1, cy + 3] = Color.cheekGlow.rawValue
        }
        if pose.eyes == .determined {
            for cx in [18, 28] {
                canvas.fillEllipse(cx: cx, cy: cy + 4, rx: 3, ry: 2, index: Color.cheek.rawValue)
                canvas[cx - 2, cy + 3] = Color.cheekGlow.rawValue
            }
        }

        switch pose.eyes {
        case .open:
            drawOpenEye(cx: 18, cy: cy, onto: &canvas)
            drawOpenEye(cx: 28, cy: cy, onto: &canvas)
        case .closed:
            drawClosedEye(cx: 18, cy: cy, onto: &canvas)
            drawClosedEye(cx: 28, cy: cy, onto: &canvas)
        case .happy:
            drawHappyEye(cx: 18, cy: cy, onto: &canvas)
            drawHappyEye(cx: 28, cy: cy, onto: &canvas)
        case .wink:
            drawClosedEye(cx: 18, cy: cy, onto: &canvas)
            drawOpenEye(cx: 28, cy: cy, onto: &canvas)
        case .determined:
            drawOpenEye(cx: 18, cy: cy, rx: 2, ry: 2, onto: &canvas)
            drawOpenEye(cx: 28, cy: cy, rx: 2, ry: 2, onto: &canvas)
            for x in 15...18 { canvas[x, cy - 4 + (x >= 17 ? 1 : 0)] = Color.ink.rawValue }
            for x in 28...31 { canvas[x, cy - 4 + (x <= 29 ? 1 : 0)] = Color.ink.rawValue }
        }

        // Nose.
        canvas[23, cy + 3] = Color.ink.rawValue

        switch pose.mouth {
        case .smile:
            for (x, y) in [(21, 6), (22, 7), (23, 6), (24, 7), (25, 6)] {
                canvas[x, cy + y] = Color.ink.rawValue
            }
        case .open:
            canvas.fillRect(x: 22, y: cy + 5, width: 3, height: 1, index: Color.black.rawValue)
            canvas.fillRect(x: 21, y: cy + 6, width: 5, height: 2, index: Color.black.rawValue)
            canvas.fillRect(x: 22, y: cy + 8, width: 3, height: 1, index: Color.black.rawValue)
            canvas.fillRect(x: 22, y: cy + 7, width: 3, height: 1, index: Color.cheekGlow.rawValue)
        case .flat:
            for x in 22...24 {
                canvas[x, cy + 6] = Color.ink.rawValue
            }
        }
    }

    private static func drawOpenEye(cx: Int, cy: Int, rx: Int = 2, ry: Int = 3, onto canvas: inout PixelCanvas) {
        canvas.fillEllipse(cx: cx, cy: cy, rx: rx, ry: ry, index: Color.black.rawValue)
        if ry >= 3 {
            canvas.fillRect(x: cx - 1, y: cy - 2, width: 2, height: 2, index: Color.white.rawValue)
        } else {
            canvas[cx - 1, cy - 1] = Color.white.rawValue
        }
    }

    private static func drawClosedEye(cx: Int, cy: Int, onto canvas: inout PixelCanvas) {
        for (dx, dy) in [(-2, 0), (-1, 1), (0, 1), (1, 1), (2, 0)] {
            canvas[cx + dx, cy + dy] = Color.ink.rawValue
        }
    }

    private static func drawHappyEye(cx: Int, cy: Int, onto canvas: inout PixelCanvas) {
        for (dx, dy) in [(-2, 1), (-1, 0), (0, -1), (1, 0), (2, 1)] {
            canvas[cx + dx, cy + dy] = Color.ink.rawValue
        }
    }

    private static func drawPaws(_ paws: Pose.Paws, bounce: Int, onto canvas: inout PixelCanvas) {
        let bodyY = 36 + bounce
        let leftCenter: (Int, Int)
        let rightCenter: (Int, Int)
        switch paws {
        case .rest:
            leftCenter = (14, bodyY + 1)
            rightCenter = (32, bodyY + 1)
        case .leftUp:
            leftCenter = (11, bodyY - 4)
            rightCenter = (32, bodyY + 1)
        case .rightUp:
            leftCenter = (14, bodyY + 1)
            rightCenter = (35, bodyY - 4)
        case .bothUp:
            leftCenter = (10, bodyY - 5)
            rightCenter = (36, bodyY - 5)
        }
        for (cx, cy) in [leftCenter, rightCenter] {
            canvas.fillEllipse(cx: cx, cy: cy, rx: 3, ry: 3, index: Color.ink.rawValue)
            canvas.fillEllipse(cx: cx, cy: cy, rx: 2, ry: 2, index: Color.yellow.rawValue)
            canvas[cx - 1, cy - 2] = Color.yellowLight.rawValue
        }
    }

    // MARK: - Side-profile run cycle

    /// Draws one frame of the side-view run cycle, facing right. Frame 0 crouches before the
    /// push, frame 1 pushes off with both legs stretched, frame 2 is the stretched airborne leap,
    /// and frame 3 lands with the front paw reaching forward. The renderer mirrors it for leftward travel.
    private static func renderRun(_ index: Int) -> PixelCanvas {
        let frame = ((index % 4) + 4) % 4
        let body: (cx: Int, cy: Int, rx: Int, ry: Int)
        let head: (cx: Int, cy: Int)
        let earBack: Int
        let frontLeg: [(Int, Int)]
        let hindLeg: [(Int, Int)]
        switch frame {
        case 0: // Crouch, gathering to spring.
            body = (21, 31, 10, 8)
            head = (34, 27)
            earBack = 0
            frontLeg = [(31, 32), (31, 38), (32, 41)]
            hindLeg = [(16, 33), (16, 38), (17, 41)]
        case 1: // Push-off, legs spread.
            body = (22, 29, 11, 7)
            head = (35, 25)
            earBack = 1
            frontLeg = [(30, 31), (34, 36), (36, 39)]
            hindLeg = [(15, 31), (12, 36), (10, 39)]
        case 2: // Airborne stretch.
            body = (23, 27, 12, 6)
            head = (36, 25)
            earBack = 2
            frontLeg = [(32, 31), (36, 33), (39, 33)]
            hindLeg = [(13, 30), (9, 34), (6, 36)]
        default: // Landing, front paw reaching forward.
            body = (21, 30, 11, 8)
            head = (35, 27)
            earBack = 1
            frontLeg = [(31, 33), (34, 38), (36, 41)]
            hindLeg = [(16, 33), (13, 38), (11, 41)]
        }

        var colors = PixelCanvas(width: canvasWidth, height: canvasHeight)

        // Tail: a broad lightning blade above a compact zigzag stem, trailing behind the rump.
        colors.stroke([(14, 31), (11, 27)], brush: 5, index: Color.brown.rawValue)
        colors.stroke([(11, 27), (9, 24), (12, 21), (8, 18), (11, 15), (9, 11)],
                      brush: 3, index: Color.yellow.rawValue)
        colors.fillPolygon([(2, 4), (13, 5), (15, 11), (4, 10)], index: Color.yellow.rawValue)
        colors.fillRect(x: 6, y: 6, width: 2, height: 2, index: Color.yellowLight.rawValue)

        // Ears sweep back from the top of the head; the leap flattens them further.
        func swept(_ points: [(Int, Int)]) -> [(Int, Int)] {
            points.map { ($0.0 - earBack, $0.1 + earBack / 2) }
        }
        let farEar = swept([(head.cx - 5, head.cy - 5), (head.cx - 12, head.cy - 10),
                            (head.cx - 15, head.cy - 10), (head.cx - 13, head.cy - 7),
                            (head.cx - 7, head.cy - 2)])
        let farTip = swept([(head.cx - 11, head.cy - 10), (head.cx - 15, head.cy - 10),
                            (head.cx - 13, head.cy - 7), (head.cx - 12, head.cy - 8)])
        let nearEar = swept([(head.cx - 2, head.cy - 6), (head.cx - 8, head.cy - 13),
                             (head.cx - 12, head.cy - 13), (head.cx - 11, head.cy - 10),
                             (head.cx - 5, head.cy - 4)])
        let nearTip = swept([(head.cx - 8, head.cy - 13), (head.cx - 12, head.cy - 13),
                             (head.cx - 11, head.cy - 10), (head.cx - 9, head.cy - 11)])
        colors.fillPolygon(farEar, index: Color.yellow.rawValue)
        colors.fillPolygon(farTip, index: Color.black.rawValue)
        colors.fillPolygon(nearEar, index: Color.yellow.rawValue)
        colors.fillPolygon(nearTip, index: Color.black.rawValue)

        // Legs tuck under the body when drawn; the silhouette is outlined once at the end.
        func drawLeg(_ points: [(Int, Int)]) {
            colors.stroke(points, brush: 4, index: Color.yellow.rawValue)
            if let paw = points.last {
                colors.fillEllipse(cx: paw.0, cy: paw.1, rx: 3, ry: 2, index: Color.yellow.rawValue)
            }
        }
        drawLeg(hindLeg)
        drawLeg(frontLeg)

        // Body with a shaded underside and two brown back stripes.
        colors.fillEllipse(cx: body.cx, cy: body.cy, rx: body.rx, ry: body.ry, index: Color.yellowShade.rawValue)
        colors.fillEllipse(cx: body.cx - 1, cy: body.cy - 1, rx: body.rx - 1, ry: body.ry - 1, index: Color.yellow.rawValue)
        colors.fillEllipse(cx: body.cx - 5, cy: body.cy - 3, rx: 2, ry: 1, index: Color.yellowLight.rawValue)
        let stripeHeight = max(2, body.ry / 2)
        let stripeY = body.cy - body.ry + body.ry / 2
        colors.fillRect(x: body.cx - 7, y: stripeY, width: 2, height: stripeHeight, index: Color.brown.rawValue)
        colors.fillRect(x: body.cx - 3, y: stripeY, width: 2, height: stripeHeight, index: Color.brown.rawValue)

        // Head sits in front of the body and ear roots.
        colors.fillEllipse(cx: head.cx, cy: head.cy, rx: 10, ry: 9, index: Color.yellowShade.rawValue)
        colors.fillEllipse(cx: head.cx - 1, cy: head.cy - 1, rx: 9, ry: 8, index: Color.yellow.rawValue)
        colors.fillEllipse(cx: head.cx - 4, cy: head.cy - 4, rx: 3, ry: 2, index: Color.yellowLight.rawValue)

        var canvas = PixelCanvas(width: canvasWidth, height: canvasHeight)
        compositeOutlined(colors, onto: &canvas)

        // Face details on top of the outlined silhouette.
        canvas.fillEllipse(cx: head.cx + 4, cy: head.cy + 4, rx: 3, ry: 3, index: Color.cheek.rawValue)
        canvas[head.cx + 3, head.cy + 3] = Color.cheekGlow.rawValue
        canvas.fillEllipse(cx: head.cx + 2, cy: head.cy - 2, rx: 1, ry: 2, index: Color.black.rawValue)
        canvas[head.cx + 2, head.cy - 3] = Color.white.rawValue
        canvas[head.cx + 9, head.cy + 1] = Color.ink.rawValue
        canvas[head.cx + 8, head.cy + 5] = Color.black.rawValue
        canvas[head.cx + 9, head.cy + 5] = Color.black.rawValue
        canvas[head.cx + 8, head.cy + 6] = Color.cheekGlow.rawValue
        return canvas
    }

    // MARK: - Effects

    private static func drawEffects(_ effects: [Pose.Effect], onto canvas: inout PixelCanvas) {
        for effect in effects {
            switch effect {
            case .sparkle(let x, let y, let big):
                drawSparkle(x: x, y: y, big: big, onto: &canvas)
            case .heart(let x, let y):
                drawHeart(x: x, y: y, onto: &canvas)
            case .bolt(let x, let y):
                drawBolt(x: x, y: y, onto: &canvas)
            case .z(let x, let y, let size):
                drawZ(x: x, y: y, size: size, onto: &canvas)
            case .sweat(let x, let y):
                drawSweat(x: x, y: y, onto: &canvas)
            }
        }
    }

    private static func drawSparkle(x: Int, y: Int, big: Bool, onto canvas: inout PixelCanvas) {
        let cyan = Color.spark.rawValue
        let white = Color.white.rawValue
        if big {
            // 5×5 four-point star with a bright white core.
            for offset in -2...2 {
                canvas[x + 2 + offset, y + 2] = offset == 0 ? white : cyan
                canvas[x + 2, y + 2 + offset] = offset == 0 ? white : cyan
            }
            for (dx, dy) in [(-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0)] {
                canvas[x + 2 + dx, y + 2 + dy] = white
            }
        } else {
            canvas[x + 1, y] = cyan
            canvas[x, y + 1] = cyan
            canvas[x + 2, y + 1] = cyan
            canvas[x + 1, y + 2] = cyan
            canvas[x + 1, y + 1] = white
        }
    }

    private static func drawHeart(x: Int, y: Int, onto canvas: inout PixelCanvas) {
        let rows = [
            ".RR.RR.",
            "RRRRRRR",
            "RRRRRRR",
            ".RRRRR.",
            "..RRR..",
            "...R...",
        ]
        let red = Color.cheek.rawValue
        let pink = Color.pink.rawValue
        for (rowIndex, row) in rows.enumerated() {
            for (columnIndex, character) in row.enumerated() where character == "R" {
                let isHighlight = (rowIndex == 1 && columnIndex == 1) || (rowIndex == 1 && columnIndex == 2)
                canvas[x + columnIndex, y + rowIndex] = isHighlight ? pink : red
            }
        }
    }

    private static func drawBolt(x: Int, y: Int, onto canvas: inout PixelCanvas) {
        // 4×5 electric zigzag with cyan body and a white leading pixel.
        let pattern = [
            ".CC.",
            "CCC.",
            ".CC.",
            "CCC.",
            ".CC.",
        ]
        for (rowIndex, row) in pattern.enumerated() {
            for (columnIndex, character) in row.enumerated() where character == "C" {
                let isCore = (rowIndex == 1 && columnIndex == 1) || (rowIndex == 3 && columnIndex == 0)
                canvas[x + columnIndex, y + rowIndex] = isCore ? Color.white.rawValue : Color.spark.rawValue
            }
        }
    }

    private static func drawSweat(x: Int, y: Int, onto canvas: inout PixelCanvas) {
        canvas.fillRect(x: x + 1, y: y, width: 2, height: 1, index: Color.spark.rawValue)
        canvas.fillRect(x: x, y: y + 1, width: 4, height: 2, index: Color.spark.rawValue)
        canvas.fillRect(x: x + 1, y: y + 3, width: 2, height: 1, index: Color.spark.rawValue)
        canvas[x + 1, y + 1] = Color.white.rawValue
        canvas[x + 2, y + 2] = Color.white.rawValue
    }

    private static func drawZ(x: Int, y: Int, size: Int, onto canvas: inout PixelCanvas) {
        // White offset shadow keeps the glyph legible on both light and dark menu bars.
        drawZStroke(x: x + 1, y: y + 1, size: size, color: Color.white.rawValue, onto: &canvas)
        drawZStroke(x: x, y: y, size: size, color: Color.ink.rawValue, onto: &canvas)
    }

    private static func drawZStroke(x: Int, y: Int, size: Int, color: UInt8, onto canvas: inout PixelCanvas) {
        guard size >= 2 else { return }
        for offset in 0..<size {
            canvas[x + offset, y] = color
            canvas[x + offset, y + size - 1] = color
            let diagonal = size - 1 - offset
            if diagonal >= 0, diagonal < size {
                canvas[x + diagonal, y + offset] = color
            }
        }
    }

    // MARK: - Mask compositing

    /// Adds a one-pixel ink outline around the non-transparent pixels of `source`, then draws it.
    private static func compositeOutlined(_ source: PixelCanvas, onto canvas: inout PixelCanvas) {
        let mask = source.pixels
        let ink = Color.ink.rawValue
        for y in 0..<source.height {
            for x in 0..<source.width {
                let index = y * source.width + x
                if mask[index] != 0 {
                    canvas[x, y] = mask[index]
                    continue
                }
                let touchesFill =
                    (x > 0 && mask[index - 1] != 0) ||
                    (x + 1 < source.width && mask[index + 1] != 0) ||
                    (y > 0 && mask[index - source.width] != 0) ||
                    (y + 1 < source.height && mask[index + source.width] != 0)
                if touchesFill {
                    canvas[x, y] = ink
                }
            }
        }
    }
}

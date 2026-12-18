#if os(iOS)
import SwiftUI
import SceneKit
import CoreMotion
import UIKit
import StrandDesign

// MARK: - The score dial
//
// A score as an object: one hundred fins around three quarters of a circle, one per point. The fins you
// earned stand up in white; the rest lie low in the stage's own colour. It is real geometry with a real
// light, so the shadows are the fins' own and the dial leans a little as the phone does.
//
// The scene's background is clear and its floor only catches shadow, so SwiftUI paints the stage behind it
// and there is no seam between the two.

struct ScoreDial: UIViewRepresentable {
    let lit: Int
    let target: ClosedRange<Int>?
    let world: DialWorld
    /// Reduce Motion, Low Power Mode, or the in-app quiet setting: no sweep and no lean.
    let still: Bool
    /// Change this to play the sweep again.
    let replay: Int

    /// Length of the whole sweep. The count-up beside it uses the same clock.
    static let sweep: TimeInterval = 0.95

    func makeUIView(context: Context) -> DialSceneView { DialSceneView(frame: .zero, options: nil) }

    func updateUIView(_ view: DialSceneView, context: Context) {
        view.show(lit: lit, target: target, world: world, still: still, replay: replay)
    }

    static func dismantleUIView(_ view: DialSceneView, coordinator: ()) { view.stopLeaning() }
}

final class DialSceneView: SCNView {
    private struct Shown: Equatable {
        let lit: Int
        let target: ClosedRange<Int>?
        let world: DialWorld
        let replay: Int
    }

    private let dial = SCNNode()
    private let eye = SCNNode()
    private let motion = CMMotionManager()
    private var restGravity: (x: Double, y: Double)?
    private var lean = SIMD2<Float>(0, 0)
    private var shown: Shown?
    private var still = true

    override init(frame: CGRect, options: [String: Any]? = nil) {
        super.init(frame: frame, options: options)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    // MARK: Scene

    private func build() {
        let s = SCNScene()
        scene = s
        backgroundColor = .clear
        isOpaque = false
        antialiasingMode = .multisampling4X
        rendersContinuously = false
        isUserInteractionEnabled = false
        isAccessibilityElement = false

        s.lightingEnvironment.contents = Self.softBox()
        s.lightingEnvironment.intensity = 1.0
        s.rootNode.addChildNode(dial)

        // Catches the fins' shadows and is otherwise invisible.
        let floor = SCNPlane(width: 40, height: 40)
        let catcher = SCNMaterial()
        catcher.lightingModel = .shadowOnly
        floor.materials = [catcher]
        let floorNode = SCNNode(geometry: floor)
        floorNode.eulerAngles.x = -.pi / 2
        s.rootNode.addChildNode(floorNode)

        let key = SCNLight()
        key.type = .directional
        key.intensity = 720
        key.color = UIColor(red: 1, green: 0.985, blue: 0.955, alpha: 1)
        key.castsShadow = true
        key.shadowMode = .forward
        key.shadowColor = UIColor(white: 0, alpha: 0.34)
        key.shadowMapSize = CGSize(width: 2048, height: 2048)
        key.shadowSampleCount = 16
        key.shadowRadius = 7
        key.maximumShadowDistance = 40
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.position = SCNVector3(-11, 11.5, -9.5)
        keyNode.look(at: SCNVector3(0, 0, 0))
        s.rootNode.addChildNode(keyNode)

        let camera = SCNCamera()
        camera.projectionDirection = .horizontal
        camera.fieldOfView = 25.4
        camera.zNear = 1
        camera.zFar = 60
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 11.505, 9.289)
        cameraNode.look(at: SCNVector3(0, 0, 0.30))
        // The eye turns about the dial's centre, so leaning moves the view and not the floor.
        eye.addChildNode(cameraNode)
        s.rootNode.addChildNode(eye)
        pointOfView = cameraNode
    }

    /// A plain bright ceiling that darkens toward the floor, for the enamel to reflect.
    private static func softBox() -> UIImage {
        let size = CGSize(width: 64, height: 32)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor(white: 1, alpha: 1).cgColor, UIColor(white: 0.86, alpha: 1).cgColor,
                          UIColor(white: 0.42, alpha: 1).cgColor] as CFArray
            guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1]) else { return }
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
    }

    private static func enamel(_ color: UIColor, roughness: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.metalness.contents = 0.0
        m.roughness.contents = roughness
        return m
    }

    // MARK: Showing a score

    func show(lit: Int, target: ClosedRange<Int>?, world: DialWorld, still: Bool, replay: Int) {
        let next = Shown(lit: lit, target: target, world: world, replay: replay)
        if self.still != still {
            self.still = still
            still ? stopLeaning() : startLeaning()
        }
        guard next != shown else { return }
        let sweep = !still && lit > 0 && (shown?.lit != lit || shown?.replay != replay)
        shown = next
        lay(next, sweep: sweep)
    }

    private func lay(_ s: Shown, sweep: Bool) {
        dial.childNodes.forEach { $0.removeAllActions(); $0.removeFromParentNode() }
        let white = Self.enamel(UIColor(white: 0.955, alpha: 1), roughness: 0.28)
        let low = Self.enamel(s.world.lowFin, roughness: 0.5)
        let mid = Self.enamel(s.world.targetFin, roughness: 0.4)

        for i in 0..<DialLogic.finCount {
            let standing = i < s.lit
            let inTarget = !standing && (s.target?.contains(i) ?? false)
            let h: Double = standing ? DialLogic.finHeight(i, lit: s.lit) : (inTarget ? 0.20 : DialLogic.lowFin)
            let box = SCNBox(width: 0.70, height: CGFloat(h), length: 0.060,
                             chamferRadius: CGFloat(min(0.060, h) * 0.42))
            box.chamferSegmentCount = 3
            box.materials = [standing ? white : (inTarget ? mid : low)]
            let fin = SCNNode(geometry: box)
            fin.position = SCNVector3(0, Float(h / 2), 0)
            fin.castsShadow = true

            let an = (225.0 - 270.0 * (Double(i) + 0.5) / 100.0) * .pi / 180
            let holder = SCNNode()
            holder.position = SCNVector3(Float(2.07 * cos(an)), 0, Float(-2.07 * sin(an)))
            holder.eulerAngles.y = Float(an)
            holder.addChildNode(fin)
            dial.addChildNode(holder)

            guard sweep, standing else { continue }
            let from = DialLogic.lowFin / h
            holder.scale.y = Float(from)
            box.materials = [low]
            let rise = SCNAction.customAction(duration: 0.22) { node, t in
                let u = min(1, max(0, Double(t) / 0.22))
                let k = u * u * (3 - 2 * u)
                node.scale.y = Float(from + (1 - from) * k)
            }
            holder.runAction(.sequence([
                .wait(duration: DialLogic.riseStart(i, lit: s.lit) * ScoreDial.sweep),
                .run { _ in box.materials = [white] },
                rise,
            ]))
        }
    }

    // MARK: Leaning with the phone

    override func didMoveToWindow() {
        super.didMoveToWindow()
        window == nil ? stopLeaning() : startLeaning()
    }

    private func startLeaning() {
        guard !still, window != nil, motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 30
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let g = data?.gravity else { return }
            // However the phone is being held is level; only movement away from that leans the dial.
            let rest = self.restGravity ?? (g.x, g.y)
            self.restGravity = (rest.x + (g.x - rest.x) * 0.02, rest.y + (g.y - rest.y) * 0.02)
            let goal = SIMD2<Float>(Float(max(-0.35, min(0.35, g.x - rest.x))) * 0.34,
                                    Float(max(-0.35, min(0.35, g.y - rest.y))) * 0.26)
            let next = self.lean + (goal - self.lean) * 0.18
            // A phone lying still costs nothing: no change, no new frame.
            guard abs(next.x - self.lean.x) + abs(next.y - self.lean.y) > 0.0006 else { return }
            self.lean = next
            self.eye.eulerAngles = SCNVector3(next.y, next.x, 0)
        }
    }

    func stopLeaning() {
        if motion.isDeviceMotionActive { motion.stopDeviceMotionUpdates() }
        restGravity = nil
        lean = .zero
        eye.eulerAngles = SCNVector3(0, 0, 0)
    }
}
#endif

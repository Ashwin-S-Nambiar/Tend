import SwiftUI

struct TabGlide: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Host { Host() }
    func updateUIViewController(_ host: Host, context: Context) { host.attach() }

    final class Host: UIViewController {
        private let motion = TabMotion()

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            attach()
        }

        func attach() {
            guard let bar = tabBarController, bar.delegate !== motion else { return }
            motion.inner = bar.delegate
            bar.delegate = motion
        }
    }
}

@MainActor
final class TabMotion: NSObject, UITabBarControllerDelegate {
    weak var inner: UITabBarControllerDelegate?

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || inner?.responds(to: selector) == true
    }

    override func forwardingTarget(for selector: Selector!) -> Any? { inner }

    func tabBarController(_ bar: UITabBarController, animationControllerForTransitionFrom from: UIViewController, to: UIViewController) -> (any UIViewControllerAnimatedTransitioning)? {
        guard let a = bar.tabs.firstIndex(where: { $0.viewController === from }), let b = bar.tabs.firstIndex(where: { $0.viewController === to }), a != b else { return nil }
        return Glide(way: b > a ? 1 : -1)
    }
}

private final class Glide: NSObject, UIViewControllerAnimatedTransitioning {
    let way: CGFloat

    init(way: CGFloat) { self.way = way }

    func transitionDuration(using context: (any UIViewControllerContextTransitioning)?) -> TimeInterval { 0.36 }

    func animateTransition(using context: any UIViewControllerContextTransitioning) {
        guard let from = context.view(forKey: .from), let to = context.view(forKey: .to), let next = context.viewController(forKey: .to) else {
            return context.completeTransition(true)
        }
        let still = UIAccessibility.isReduceMotionEnabled
        let shift = still ? 0 : 28 * way
        let ground = context.containerView
        UIView.performWithoutAnimation {
            ground.backgroundColor = UIColor((to.traitCollection.userInterfaceStyle == .dark ? Palette.dark : Palette.light).milk)
            to.frame = context.finalFrame(for: next)
            ground.addSubview(to)
            ground.layoutIfNeeded()
        }
        let live = from.layer.presentation()
        let left = live?.value(forKeyPath: "transform.translation.x") as? CGFloat ?? 0
        play(on: to.layer, slide: (shift, 0), fade: (0, 1), over: 0.2, after: 0.07)
        play(on: from.layer, slide: (left, left - shift), fade: (live?.opacity ?? 1, 0), over: 0.1, after: 0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            context.completeTransition(!context.transitionWasCancelled)
            from.layer.removeAnimation(forKey: Self.key)
        }
    }

    private static let key = "glide"

    private func play(on layer: CALayer, slide: (CGFloat, CGFloat), fade: (Float, Float), over: TimeInterval, after: TimeInterval) {
        let move = CASpringAnimation(perceptualDuration: transitionDuration(using: nil), bounce: 0)
        move.keyPath = "transform.translation.x"
        move.fromValue = slide.0
        move.toValue = slide.1
        move.duration = move.settlingDuration
        let blend = CABasicAnimation(keyPath: "opacity")
        blend.fromValue = fade.0
        blend.toValue = fade.1
        blend.beginTime = after
        blend.duration = over
        blend.timingFunction = CAMediaTimingFunction(name: .linear)
        blend.fillMode = .both
        let group = CAAnimationGroup()
        group.animations = [move, blend]
        group.duration = move.duration
        group.fillMode = .both
        group.isRemovedOnCompletion = slide.1 == 0
        layer.add(group, forKey: Self.key)
    }
}

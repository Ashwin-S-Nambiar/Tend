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
            to.alpha = 0
            to.transform = CGAffineTransform(translationX: shift, y: 0)
        }
        UIView.animate(withDuration: still ? 0.18 : 0.22, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) { to.alpha = 1 }
        UIView.animate(withDuration: 0.1, delay: 0.14, options: [.curveLinear, .allowUserInteraction]) { from.alpha = 0 }
        UIView.animate(springDuration: transitionDuration(using: context), bounce: 0, options: .allowUserInteraction) {
            to.transform = .identity
            from.transform = CGAffineTransform(translationX: -shift, y: 0)
        } completion: { _ in
            from.transform = .identity
            from.alpha = 1
            to.transform = .identity
            to.frame = context.finalFrame(for: next)
            context.completeTransition(!context.transitionWasCancelled)
        }
    }
}

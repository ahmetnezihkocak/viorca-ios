import SwiftUI
import UIKit

/// Native `UIScrollView` wrapper around a SwiftUI content view so vertical scrolling
/// works with full 120 Hz inertia, tap-to-jump and long-press A–B loop never steal drags,
/// and `Oku` auto-scroll / `Nota` active-row tracking drive real `contentOffset.y`.
struct SheetScrollContainer<Content: View>: UIViewRepresentable {
    let contentWidth: CGFloat
    let contentHeight: CGFloat
    let isAutoScrolling: Bool
    let autoScrollSpeed: Double
    let songDurationSec: Double
    let followRowY: CGFloat?
    let resetScrollToken: Int
    let onTapPoint: (CGPoint) -> Void
    let onLongPressPoint: (CGPoint) -> Void
    let onAutoScrollFinished: () -> Void
    let onCannotAutoScroll: () -> Void
    @ViewBuilder let content: () -> Content

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UIScrollView {
        let sv = UIScrollView()
        sv.backgroundColor = .clear
        sv.alwaysBounceVertical = true
        sv.showsVerticalScrollIndicator = true
        sv.showsHorizontalScrollIndicator = false
        sv.contentInsetAdjustmentBehavior = .never
        sv.delegate = context.coordinator

        let host = UIHostingController(rootView: content())
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = true
        host.view.frame = CGRect(x: 0, y: 0, width: max(1, contentWidth), height: max(1, contentHeight))

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = false
        host.view.addGestureRecognizer(tap)

        let lp = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        lp.minimumPressDuration = 0.45
        lp.cancelsTouchesInView = false
        host.view.addGestureRecognizer(lp)

        tap.require(toFail: lp)

        sv.addSubview(host.view)
        sv.contentSize = CGSize(width: max(1, contentWidth), height: max(1, contentHeight))

        context.coordinator.scrollView = sv
        context.coordinator.hosting = host
        return sv
    }

    func updateUIView(_ sv: UIScrollView, context: Context) {
        let coord = context.coordinator
        coord.parent = self

        let w = max(1, contentWidth)
        let h = max(1, contentHeight)
        if let host = coord.hosting {
            host.rootView = content()
            let viewW = max(sv.bounds.width, w)
            let xOff = max(0, (viewW - w) * 0.5)
            if abs(host.view.frame.origin.x - xOff) > 0.5
                || abs(host.view.frame.width - w) > 0.5
                || abs(host.view.frame.height - h) > 0.5 {
                host.view.frame = CGRect(x: xOff, y: 0, width: w, height: h)
            }
            if abs(sv.contentSize.width - viewW) > 0.5 || abs(sv.contentSize.height - (h + 16)) > 0.5 {
                sv.contentSize = CGSize(width: viewW, height: h + 16)
            }
        }

        // Reset to top on `Başa` button
        if resetScrollToken != coord.lastResetToken {
            coord.lastResetToken = resetScrollToken
            coord.accumY = 0
            coord.accumInitialized = false
            coord.lastFollowY = nil
            sv.setContentOffset(.zero, animated: true)
        }

        // Follow active row during `Nota` playback when user isn't dragging
        if let targetY = followRowY, !isAutoScrolling, !sv.isTracking, !sv.isDecelerating {
            if coord.lastFollowY == nil || abs((coord.lastFollowY ?? -999) - targetY) > 8 {
                coord.lastFollowY = targetY
                let maxY = max(0, sv.contentSize.height - sv.bounds.height)
                let clamped = max(0, min(maxY, targetY - 14))
                if abs(sv.contentOffset.y - clamped) > 6 {
                    sv.setContentOffset(CGPoint(x: 0, y: clamped), animated: true)
                }
            }
        } else if followRowY == nil {
            coord.lastFollowY = nil
        }

        // Smooth CADisplayLink auto-scroll for `Oku` mode
        if isAutoScrolling {
            let maxY = sv.contentSize.height - sv.bounds.height
            if sv.bounds.height > 0 && maxY <= 4 {
                coord.stopAutoScroll()
                coord.wasAutoScrolling = false
                coord.accumInitialized = false
                DispatchQueue.main.async { self.onCannotAutoScroll() }
            } else {
                if !coord.wasAutoScrolling {
                    coord.accumY = Double(sv.contentOffset.y)
                    coord.accumInitialized = true
                }
                coord.wasAutoScrolling = true
                coord.startAutoScroll()
            }
        } else {
            coord.wasAutoScrolling = false
            coord.accumInitialized = false
            coord.stopAutoScroll()
        }
    }

    static func dismantleUIView(_ sv: UIScrollView, coordinator: Coordinator) {
        coordinator.stopAutoScroll()
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        var parent: SheetScrollContainer
        weak var scrollView: UIScrollView?
        var hosting: UIHostingController<Content>?
        var lastResetToken: Int
        var lastFollowY: CGFloat?
        var accumY: Double = 0
        var accumInitialized = false
        var wasAutoScrolling = false
        private var displayLink: CADisplayLink?
        private var lastTimestamp: CFTimeInterval = 0

        init(_ parent: SheetScrollContainer) {
            self.parent = parent
            self.lastResetToken = parent.resetScrollToken
        }

        @objc func handleTap(_ gr: UITapGestureRecognizer) {
            guard gr.state == .ended, let v = gr.view else { return }
            parent.onTapPoint(gr.location(in: v))
        }

        @objc func handleLongPress(_ gr: UILongPressGestureRecognizer) {
            guard gr.state == .began, let v = gr.view else { return }
            parent.onLongPressPoint(gr.location(in: v))
        }

        func startAutoScroll() {
            guard displayLink == nil else { return }
            lastTimestamp = 0
            let link = CADisplayLink(target: self, selector: #selector(step(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        func stopAutoScroll() {
            displayLink?.invalidate()
            displayLink = nil
            lastTimestamp = 0
        }

        @objc private func step(_ link: CADisplayLink) {
            guard let sv = scrollView, parent.isAutoScrolling else {
                stopAutoScroll()
                return
            }
            if lastTimestamp == 0 {
                lastTimestamp = link.timestamp
                return
            }
            let dt = min(0.05, max(0, link.timestamp - lastTimestamp))
            lastTimestamp = link.timestamp

            // Let user drag manually without fighting the auto-scroller
            if sv.isTracking || sv.isDecelerating {
                accumInitialized = false
                return
            }

            let maxY = Double(max(0, sv.contentSize.height - sv.bounds.height))
            guard maxY > 4 else {
                stopAutoScroll()
                wasAutoScrolling = false
                accumInitialized = false
                DispatchQueue.main.async { self.parent.onCannotAutoScroll() }
                return
            }

            let curY = Double(sv.contentOffset.y)
            if !accumInitialized || abs(accumY - curY) > 2.5 {
                accumY = curY
                accumInitialized = true
            }

            let dur = max(3.0, parent.songDurationSec)
            let basePxPerSec = max(20.0, min(120.0, maxY / dur))
            accumY = min(maxY, accumY + dt * basePxPerSec * max(0.2, parent.autoScrollSpeed))
            sv.contentOffset = CGPoint(x: 0, y: CGFloat(accumY))
            if accumY >= maxY - 0.5 {
                sv.contentOffset = CGPoint(x: 0, y: CGFloat(maxY))
                stopAutoScroll()
                wasAutoScrolling = false
                accumInitialized = false
                DispatchQueue.main.async { self.parent.onAutoScrollFinished() }
            }
        }
    }
}

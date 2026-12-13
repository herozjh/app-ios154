import SwiftUI
import UIKit
import PhotosUI

// MARK: - Navigation

struct CompatNavigationStack<Content: View>: View {
    @ViewBuilder private var content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                NavigationStack { content() }
            } else {
                NavigationView { content() }
            }
        }
    }
}

// MARK: - Sheet and scroll modifiers

extension View {
    @ViewBuilder
    func compatPresentationDetents(_ detents: Set<CompatSheetDetent>) -> some View {
        if #available(iOS 16.0, *) {
            if detents.contains(.large) {
                presentationDetents([.large])
            } else if detents.contains(.medium) {
                presentationDetents([.medium])
            } else if let height = detents.compactMap({ if case .height(let h) = $0 { return h } else { return nil } }).first {
                presentationDetents([.height(height)])
            } else {
                self
            }
        } else {
            self
        }
    }

    @ViewBuilder
    func compatPresentationDragIndicator(_ visibility: Visibility) -> some View {
        if #available(iOS 16.0, *) {
            presentationDragIndicator(visibility)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatToolbarNavigationBarHidden(_ hidden: Bool) -> some View {
        if #available(iOS 16.0, *) {
            toolbar(hidden ? .hidden : .visible, for: .navigationBar)
        } else {
            navigationBarHidden(hidden)
        }
    }

    @ViewBuilder
    func compatScrollContentBackgroundHidden() -> some View {
        if #available(iOS 16.0, *) {
            scrollContentBackground(.hidden)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatNumericTextTransition<Value>(_ value: Value) -> some View {
        if #available(iOS 16.0, *) {
            contentTransition(.numericText())
        } else {
            self
        }
    }

    @ViewBuilder
    func compatSnappyAnimation<Value: Equatable>(_ value: Value) -> some View {
        if #available(iOS 17.0, *) {
            animation(.snappy, value: value)
        } else {
            animation(.easeOut(duration: 0.28), value: value)
        }
    }

    @ViewBuilder
    func compatScrollIndicatorsHidden() -> some View {
        if #available(iOS 16.0, *) {
            scrollIndicators(.hidden)
        } else {
            self
        }
    }

    @ViewBuilder
    @available(iOS 16.0, *)
    func compatScrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View {
        scrollDismissesKeyboard(mode)
    }
}

enum CompatSheetDetent: Hashable {
    case large
    case medium
    case height(CGFloat)
}

// MARK: - Share and photo picker

struct CompatShareLink<Label: View>: View {
    private let item: URL
    @ViewBuilder private var label: () -> Label

    init(item: URL, @ViewBuilder label: @escaping () -> Label) {
        self.item = item
        self.label = label
    }

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                ShareLink(item: item, label: label)
            } else {
                Button(action: open, label: label)
            }
        }
    }

    private func open() {
        UIApplication.shared.open(item, options: [:], completionHandler: nil)
    }
}

@available(iOS 16.0, *)
struct CompatPhotosPicker<Label: View>: View {
    @Binding var iconData: Data?
    private let onFailure: () -> Void
    @ViewBuilder private var label: () -> Label
    @State private var photoItem: PhotosPickerItem?

    init(
        iconData: Binding<Data?>,
        onFailure: @escaping () -> Void,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self._iconData = iconData
        self.onFailure = onFailure
        self.label = label
    }

    var body: some View {
        PhotosPicker(selection: $photoItem, matching: .images, label: label)
            .onChange(of: photoItem) { newValue in
                guard let newValue else { return }
                Task {
                    let data = try? await newValue.loadTransferable(type: Data.self)
                    await MainActor.run {
                        photoItem = nil
                        guard let data else {
                            onFailure()
                            return
                        }
                        iconData = data
                    }
                }
            }
    }
}

// MARK: - Live Activity facade

@MainActor
enum LiveActivityCompat {
    static func sceneDidBecomeActive() {
        if #available(iOS 16.1, *) {
            AppPresenceActivityManager.shared.sceneDidBecomeActive()
        }
    }

    static func sceneWillResignActive() {
        if #available(iOS 16.1, *) {
            AppPresenceActivityManager.shared.sceneWillResignActive()
        }
    }

    static func startDownload(
        key: String,
        kind: String,
        title: String,
        phase: String,
        detail: String = "",
        progress: Double = 0,
        remaining: String = "",
        status: String = "running",
        curve: IslandCurveSnapshot? = nil,
        progressBarStart: Date? = nil,
        progressBarEnd: Date? = nil,
        iconFile: String? = nil
    ) {
        guard #available(iOS 16.1, *) else { return }
        IslandActivityManager.shared.start(
            key: key,
            kind: kind,
            title: title,
            phase: phase,
            detail: detail,
            progress: progress,
            remaining: remaining,
            status: status,
            curve: curve,
            progressBarStart: progressBarStart,
            progressBarEnd: progressBarEnd,
            iconFile: iconFile
        )
    }

    static func updateDownload(
        key: String,
        phase: String,
        detail: String = "",
        progress: Double,
        remaining: String = "",
        status: String = "running"
    ) {
        guard #available(iOS 16.1, *) else { return }
        IslandActivityManager.shared.update(
            key: key,
            phase: phase,
            detail: detail,
            progress: progress,
            remaining: remaining,
            status: status
        )
    }

    static func finishDownload(key: String, detail: String = "") {
        guard #available(iOS 16.1, *) else { return }
        IslandActivityManager.shared.finish(key: key, detail: detail)
    }

    static func failDownload(key: String, reason: String, cancelled: Bool) {
        guard #available(iOS 16.1, *) else { return }
        IslandActivityManager.shared.fail(key: key, reason: reason, cancelled: cancelled)
    }

    static func endDownload(key: String, removeSnapshot: Bool = false) {
        guard #available(iOS 16.1, *) else { return }
        IslandActivityManager.shared.end(key: key, removeSnapshot: removeSnapshot)
    }

    static func allowRecreateDownload(key: String) {
        guard #available(iOS 16.1, *) else { return }
        IslandActivityManager.shared.allowRecreate(key: key)
    }

    static func endOrphanedDownloads(validKeys: Set<String>) {
        guard #available(iOS 16.1, *) else { return }
        IslandActivityManager.shared.endOrphanedDownloadActivities(validKeys: validKeys)
    }

    static func hasDownloadActivity(key: String) -> Bool {
        guard #available(iOS 16.1, *) else { return false }
        return IslandActivityManager.shared.hasActivity(key: key)
    }

    static func startDecrypt(
        key: String,
        title: String,
        step: String,
        detail: String = ""
    ) {
        guard #available(iOS 16.1, *) else { return }
        DecryptActivityManager.shared.start(
            key: key,
            title: title,
            step: step,
            detail: detail
        )
    }

    static func updateDecrypt(key: String, step: String, detail: String = "") {
        guard #available(iOS 16.1, *) else { return }
        DecryptActivityManager.shared.update(key: key, step: step, detail: detail)
    }

    static func finishDecrypt(key: String, detail: String = "") {
        guard #available(iOS 16.1, *) else { return }
        DecryptActivityManager.shared.finish(key: key, detail: detail)
    }

    static func failDecrypt(key: String, reason: String, cancelled: Bool) {
        guard #available(iOS 16.1, *) else { return }
        DecryptActivityManager.shared.fail(key: key, reason: reason, cancelled: cancelled)
    }

    static func startInstall(
        key: String,
        title: String,
        step: String,
        detail: String = ""
    ) {
        guard #available(iOS 16.1, *) else { return }
        InstallActivityManager.shared.start(
            key: key,
            title: title,
            step: step,
            detail: detail
        )
    }

    static func updateInstall(key: String, step: String, detail: String = "") {
        guard #available(iOS 16.1, *) else { return }
        InstallActivityManager.shared.update(key: key, step: step, detail: detail)
    }

    static func finishInstall(key: String, detail: String = "") {
        guard #available(iOS 16.1, *) else { return }
        InstallActivityManager.shared.finish(key: key, detail: detail)
    }

    static func failInstall(key: String, reason: String) {
        guard #available(iOS 16.1, *) else { return }
        InstallActivityManager.shared.fail(key: key, reason: reason)
    }

    static func finishAll() {
        guard #available(iOS 16.1, *) else { return }
        IslandActivityManager.shared.endAll()
    }
}

// MARK: - Keyboard dismiss modifier (iOS 15 safe)

struct CompatKeyboardDismiss: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollDismissesKeyboard(.immediately)
        } else {
            content
        }
    }
}

// MARK: - Flow layout (iOS 15 fallback)

/// iOS 15-compatible flow layout. On iOS 16+ delegates to the real Layout,
/// on iOS 15 falls back to a horizontally scrolling row so content stays usable.
struct CompatFlowLayout<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder var content: () -> Content

    init(spacing: CGFloat = 10, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            FlowLayout(spacing: spacing) { content() }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing) { content() }
            }
        }
    }
}

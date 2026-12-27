import SwiftUI
import UIKit
import UniformTypeIdentifiers

// iOS 15 compatibility shims.
//
// GarlicTransfer-iOS targets iOS 15.0, but several views were written against
// iOS 16/17 SwiftUI. The types and modifiers below shadow those newer APIs
// with iOS 15-compatible implementations, so the existing call sites compile
// unchanged. Behaviour is preserved where iOS 15 allows it; newer-only
// presentation options are no-ops on iOS 15.

// MARK: - View modifiers

enum ToolbarPlacement { case tabBar, navigationBar, bottomBar, principal }; extension View {
    /// Two-parameter `onChange` (old value, new value), introduced in iOS 17.
    /// iOS 15 only has the one-parameter form, so the old value is captured
    /// from the view body that registered the change handler.
    func onChange<V: Equatable>(of value: V, _ action: @escaping (V, V) -> Void) -> some View {
        self.onChange(of: value) { [oldValue = value] newValue in
            action(oldValue, newValue)
        }
    }

    /// `onChange` with an initial fire, introduced in iOS 17.
    @ViewBuilder
    func onChange<V: Equatable>(of value: V, initial: Bool, _ action: @escaping (V, V) -> Void) -> some View {
        if initial {
            self.onAppear { action(value, value) }
                .onChange(of: value, action)
        } else {
            self.onChange(of: value, action)
        }
    }

    /// `onChange` with an initial fire, one-parameter action.
    @ViewBuilder
    func onChange<V: Equatable>(of value: V, initial: Bool, _ action: @escaping (V) -> Void) -> some View {
        if initial {
            self.onAppear { action(value) }
                .onChange(of: value, perform: action)
        } else {
            self.onChange(of: value, perform: action)
        }
    }

    /// iOS 16 list/scroll background control; lists keep their iOS 15 background.
    func scrollContentBackground(_ visibility: Visibility) -> some View {
        self
    }

    /// iOS 16 scroll indicator control; indicators are left as iOS 15 shows them.
    func scrollIndicators(_ visibility: Visibility, axes: Axis.Set = .vertical) -> some View {
        self
    }

    /// iOS 16 keyboard dismissal mode; no-op on iOS 15.
    func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View {
        self
    }

    /// iOS 16 sheet drag indicator control; no-op on iOS 15.
    func presentationDragIndicator(_ visibility: Visibility) -> some View {
        self
    }

    /// iOS 16 sheet detents; sheets open full-size on iOS 15.
    func presentationDetents(_ detents: Set<PresentationDetent>) -> some View {
        self
    }

    /// iOS 17 list section spacing; no-op on iOS 15.
    func listSectionSpacing(_ spacing: CGFloat) -> some View {
        self
    }

    /// iOS 16 content transition; no-op on iOS 15.
    func contentTransition(_ transition: ContentTransition) -> some View {
        self
    }

    // ToolbarPlacement is declared at the top level of this file; nested types are not allowed in extensions.
    func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        self
    }

    func fileImporter(isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool, onCompletion: @escaping (Result<[URL], Error>) -> Void, onCancellation: @escaping () -> Void) -> some View { self.fileImporter(isPresented: isPresented, allowedContentTypes: allowedContentTypes, allowsMultipleSelection: allowsMultipleSelection) { result in if case .success(let urls) = result { onCompletion(.success(urls)) } else if case .failure(let error) = result { if (error as NSError).code == NSUserCancelledError { onCancellation() } else { onCompletion(.failure(error)) } } } } /// View-level `fontWeight`, introduced in iOS 16 (only `Text.fontWeight`
    /// existed in iOS 15). The weight is dropped on iOS 15; the text keeps
    /// its size and style instead of changing size to force a weight.
    func fontWeight(_ weight: Font.Weight) -> some View {
        self
    }
}

// MARK: - Supporting types for the shims above

/// iOS 16 keyboard dismissal mode (shim; only used as a no-op argument).
enum ScrollDismissesKeyboardMode {
    case automatic
    case immediately
    case interactively
    case never
}

/// iOS 16 sheet detent (shim; only used as a no-op argument).
struct PresentationDetent: Hashable {
    static var large: PresentationDetent { PresentationDetent() }
    static var medium: PresentationDetent { PresentationDetent() }
    static func fraction(_ fraction: CGFloat) -> PresentationDetent { PresentationDetent() }
    static func height(_ height: CGFloat) -> PresentationDetent { PresentationDetent() }
}

/// iOS 16 content transition (shim; only used as a no-op argument).
struct ContentTransition {
    static func numericText() -> ContentTransition { ContentTransition() }
    static func symbolEffect() -> ContentTransition { ContentTransition() }
    static func opacity() -> ContentTransition { ContentTransition() }
    static func identity() -> ContentTransition { ContentTransition() }
}

// MARK: - LabeledContent (iOS 16 in SwiftUI)

/// A labelled row, as `LabeledContent` renders it in a list: label on the
/// leading edge, content on the trailing edge.
struct LabeledContent: View {
    private let label: AnyView
    private let content: AnyView

    init(_ title: String, value: String) {
        self.label = AnyView(Text(title))
        self.content = AnyView(Text(value))
    }

    init<Content: View>(_ title: String, @ViewBuilder content: () -> Content) {
        self.label = AnyView(Text(title))
        self.content = AnyView(content())
    }

    init(_ title: LocalizedStringKey, value: String) {
        self.label = AnyView(Text(title))
        self.content = AnyView(Text(value))
    }

    init<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.label = AnyView(Text(title))
        self.content = AnyView(content())
    }

    init<Content: View, Label: View>(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = AnyView(label())
        self.content = AnyView(content())
    }

    var body: some View {
        HStack {
            label
            Spacer()
            content
        }
    }
}

// MARK: - ContentUnavailableView (iOS 17 in SwiftUI)

/// A centred empty-state view: content, an optional description and actions.
struct ContentUnavailableView: View {
    private let content: AnyView
    private let description: AnyView
    private let actions: AnyView

    init<Content: View, Description: View, Actions: View>(
        @ViewBuilder content: () -> Content,
        @ViewBuilder description: () -> Description,
        @ViewBuilder actions: () -> Actions
    ) {
        self.content = AnyView(content())
        self.description = AnyView(description())
        self.actions = AnyView(actions())
    }

    init<Content: View, Description: View>(
        @ViewBuilder content: () -> Content,
        @ViewBuilder description: () -> Description
    ) {
        self.content = AnyView(content())
        self.description = AnyView(description())
        self.actions = AnyView(EmptyView())
    }

    init<Content: View>(@ViewBuilder content: () -> Content) {
        self.content = AnyView(content())
        self.description = AnyView(EmptyView())
        self.actions = AnyView(EmptyView())
    }

    init(_ title: String, systemImage: String, description: Text? = nil) {
        self.content = AnyView(Label(title, systemImage: systemImage))
        self.description = AnyView(description ?? Text(""))
        self.actions = AnyView(EmptyView())
    }

    var body: some View {
        VStack(spacing: 12) {
            content
            description
            actions
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - ShareLink (iOS 16 in SwiftUI)

/// A share preview title (shim; the title is not shown by the iOS 15 sheet).
struct SharePreview {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    init(_ title: String, image: Image) {
        self.title = title
    }
}

/// Shares through `UIActivityViewController`, the iOS 15 way to share.
/// The item can be a URL, text, a list of URLs or a `DiagnosticTextExport`,
/// which is materialised to a file first, exactly as the iOS 16
/// `Transferable` representation did.
struct ShareLink<Label: View>: View {
    private let items: [Any]
    private let label: Label
    @State private var isPresented = false

    init<Item>(item: Item, subject: Text? = nil, message: Text? = nil, preview: SharePreview? = nil, @ViewBuilder label: () -> Label) {
        self.items = ShareLink.activityItems(for: item)
        self.label = label()
    }

    init(items: [URL], subject: Text? = nil, message: Text? = nil, preview: SharePreview? = nil, @ViewBuilder label: () -> Label) {
        self.items = items
        self.label = label()
    }

    private static func activityItems<Item>(for item: Item) -> [Any] {
        if let url = item as? URL {
            return [url]
        }
        if let text = item as? String {
            return [text]
        }
        if let export = item as? DiagnosticTextExport {
            if let file = try? export.makeFile() {
                return [file]
            }
            return [export.text]
        }
        return [item]
    }

    var body: some View {
        Button(action: { isPresented = true }) {
            label
        }
        .sheet(isPresented: $isPresented) {
            ShareActivityViewController(activityItems: items)
        }
    }
}

private struct ShareActivityViewController: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - ViewThatFits (iOS 16 in SwiftUI)

/// Shows its children in a stack instead of picking the first one that fits.
/// On iOS 15 there is no fitting pass, so horizontal children are laid out
/// in an `HStack` and vertical ones in a `VStack`.
struct ViewThatFits<Content: View>: View {
    private let axis: Axis.Set
    private let content: () -> Content

    init(in axis: Axis.Set = .horizontal, @ViewBuilder content: @escaping () -> Content) {
        self.axis = axis
        self.content = content
    }

    var body: some View {
        if axis.contains(.horizontal) {
            HStack {
                content()
            }
        } else {
            VStack {
                content()
            }
        }
    }
}

// MARK: - AdaptiveStack

/// A stack that is vertical in accessibility sizes and horizontal otherwise,
/// replacing the iOS 16 `AnyLayout(VStackLayout/HStackLayout)` pattern.
struct AdaptiveStack<Content: View>: View {
    private let isVertical: Bool
    private let verticalAlignment: HorizontalAlignment
    private let verticalSpacing: CGFloat?
    private let horizontalSpacing: CGFloat?
    private let content: () -> Content

    init(
        isVertical: Bool,
        verticalAlignment: HorizontalAlignment = .center,
        verticalSpacing: CGFloat? = nil,
        horizontalSpacing: CGFloat? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.isVertical = isVertical
        self.verticalAlignment = verticalAlignment
        self.verticalSpacing = verticalSpacing
        self.horizontalSpacing = horizontalSpacing
        self.content = content
    }

    var body: some View {
        if isVertical {
            VStack(alignment: verticalAlignment, spacing: verticalSpacing) {
                content()
            }
        } else {
            HStack(spacing: horizontalSpacing) {
                content()
            }
        }
    }
}

// MARK: - Duration / ContinuousClock / Task.sleep(for:) (iOS 16 in the stdlib)
//
// `Duration`, `ContinuousClock` and `Task.sleep(for:)` arrived with the
// iOS 16 standard library and are not back-deployed to iOS 15, unlike the
// rest of Swift concurrency. These minimal stand-ins cover exactly the
// surface the app uses (`.seconds`/`.milliseconds`, `clock.now`,
// `advanced(by:)`, `clock.sleep(until:)`, `Task.sleep(for:)`) on top of
// `Task.sleep(nanoseconds:)` and the monotonic system uptime, so call
// sites compile unchanged and cancellation behaviour is identical:
// `Task.sleep(nanoseconds:)` throws `CancellationError` just like the
// iOS 16 form. Negative durations clamp to zero instead of trapping.

/// A length of time, stored as nanoseconds.
struct Duration: Equatable, Comparable {
    let nanoseconds: UInt64

    private init(nanoseconds: UInt64) {
        self.nanoseconds = nanoseconds
    }

    private init(seconds: Double) {
        // Clamp instead of trapping on negative or absurd values; every
        // call site passes a small, non-negative interval.
        let clamped = min(max(seconds, 0), 31_536_000) // at most one year
        self.nanoseconds = UInt64(clamped * 1_000_000_000)
    }

    // Concrete Int/Double overloads (not generics) so integer literals at
    // call sites resolve unambiguously.
    static func seconds(_ value: Int) -> Duration {
        Duration(seconds: Double(value))
    }

    static func seconds(_ value: Double) -> Duration {
        Duration(seconds: value)
    }

    static func milliseconds(_ value: Int) -> Duration {
        Duration(seconds: Double(value) / 1_000)
    }

    static func milliseconds(_ value: Double) -> Duration {
        Duration(seconds: value / 1_000)
    }

    static func microseconds(_ value: Int) -> Duration {
        Duration(seconds: Double(value) / 1_000_000)
    }

    static func nanoseconds(_ value: Int) -> Duration {
        value <= 0 ? Duration(nanoseconds: 0) : Duration(nanoseconds: UInt64(value))
    }

    var timeInterval: TimeInterval {
        TimeInterval(nanoseconds) / 1_000_000_000
    }

    static func < (lhs: Duration, rhs: Duration) -> Bool {
        lhs.nanoseconds < rhs.nanoseconds
    }
}

extension Task where Success == Never, Failure == Never {
    /// iOS 16 `Task.sleep(for:)`, via the iOS 15 nanoseconds form.
    static func sleep(for duration: Duration) async throws {
        try await Task.sleep(nanoseconds: duration.nanoseconds)
    }
}

/// A monotonic clock based on system uptime, which keeps advancing while
/// the device is asleep, matching `ContinuousClock` semantics.
struct ContinuousClock {
    struct Instant: Equatable, Comparable {
        fileprivate let uptime: TimeInterval

        func advanced(by duration: Duration) -> Instant {
            Instant(uptime: uptime + duration.timeInterval)
        }

        static func < (lhs: Instant, rhs: Instant) -> Bool {
            lhs.uptime < rhs.uptime
        }
    }

    var now: Instant {
        Instant(uptime: ProcessInfo.processInfo.systemUptime)
    }

    func sleep(until deadline: Instant) async throws {
        let remaining = deadline.uptime - ProcessInfo.processInfo.systemUptime
        if remaining > 0 {
            try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
        } else {
            // Already past the deadline: still honour cancellation, as
            // the iOS 16 clock sleep does.
            try Task.checkCancellation()
        }
    }
}

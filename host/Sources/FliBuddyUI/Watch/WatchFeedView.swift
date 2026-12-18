import FliBuddyCore
import SwiftUI
#if os(watchOS)
import WatchKit
/// The watch app: one navigation stack, the feed at its root, a row's detail
/// or Settings (behind the connection glyph) on top. A row that starts
/// waiting for a weight opens on its own while the feed shows; a detail pops
/// back a second after its save (`WatchNavigation`). A save plays the
/// success haptic, a failed action the failure one, on any screen.
public struct WatchRootView: View {
    let host: HostModel
    let receiver: WatchSettingsReceiver?
    @ViewState private var navigation: WatchNavigation

    public init(host: HostModel, receiver: WatchSettingsReceiver?) {
        self.host = host
        self.receiver = receiver
        // Rows already waiting do not count as started.
        var navigation = WatchNavigation(host.feed.items)
        // The demo's `-FliBuddyDemoFocus none`: stay on the feed.
        navigation.opensWaitingRows = !host.feed.startsUnfocused && !host.feed.opensNewestWaitingRow
        _navigation = ViewState(initialValue: navigation)
    }

    public var body: some View {
        let feed = host.feed
        NavigationStack(path: $navigation.path) {
            WatchFeedView(
                feed: feed, glyph: host.watchGlyph,
                emptyText: { now in
                    WatchSettingsTexts.emptyFeed(
                        host.feedEmptyState, searchingSince: host.link.searchingSince, now: now
                    )
                }
            ) { navigation.open($0) } onSettings: {
                navigation.openSettings()
            }
            .navigationDestination(for: WatchNavigation.Screen.self) { screen in
                switch screen {
                case .row(let id):
                    WatchRowDetail(feed: feed, id: id) { saved in
                        Task {
                            try? await Task.sleep(for: WatchNavigation.popDelay)
                            navigation.popAfterSave(saved)
                        }
                    }
                case .settings:
                    WatchSettingsView(host: host, receiver: receiver) { navigation.openScan() }
                case .scan:
                    WatchScanView(host: host) { navigation.closeScan() }
                }
            }
        }
        .onChange(of: feed.items) { _, items in navigation.update(items) }
        .task {
            // The demo's `-FliBuddyDemoFocus newest`: once the script has
            // played (it takes well under a second), open the newest row
            // waiting for a weight. Opening each one in turn while it plays
            // is not reliable: the stack does not always swap one detail
            // for another.
            guard feed.opensNewestWaitingRow else { return }
            try? await Task.sleep(for: .seconds(3))
            if let newest = feed.items.first(where: \.isWaiting) { navigation.open(newest.id) }
        }
        .onChange(of: feed.haptic) { _, haptic in
            switch haptic?.kind {
            case .success: WKInterfaceDevice.current().play(.success)
            case .error: WKInterfaceDevice.current().play(.failure)
            case nil: break
            }
        }
    }
}

/// The feed: one platter per scan, newest first, and the connection glyph
/// top leading. In Always-On only the titles and sub lines show, dimmed, and
/// rows take no taps.
struct WatchFeedView: View {
    let feed: FeedViewModel
    let glyph: StatusItem
    /// The empty feed's line at a time (`WatchSettingsTexts.emptyFeed`):
    /// settings, a long search, or hold a tag.
    let emptyText: (Date) -> String
    let onOpen: (FeedRow.ID) -> Void
    let onSettings: () -> Void
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        Group {
            if feed.items.isEmpty {
                // Ticks so a search that grows long changes the line.
                TimelineView(.periodic(from: .now, by: 5)) { context in
                    Text(emptyText(context.date))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                List(feed.items) { item in
                    if isLuminanceReduced {
                        WatchFeedRow(item: item, isBusy: feed.isBusy(item.id), isReduced: true)
                            .listRowBackground(Color.clear)
                    } else {
                        Button { onOpen(item.id) } label: {
                            WatchFeedRow(item: item, isBusy: feed.isBusy(item.id), isReduced: false)
                        }
                        .listRowBackground(WatchPlatter())
                    }
                }
            }
        }
        .navigationTitle("FliBuddy")
        .toolbar {
            if !isLuminanceReduced {
                ToolbarItem(placement: .topBarLeading) {
                    WatchConnectionGlyph(status: glyph, action: onSettings)
                }
            }
        }
    }
}

/// The feed's platter: `#222224`, corner 20.
struct WatchPlatter: View {
    static let fill = Color(red: 0x22 / 255, green: 0x22 / 255, blue: 0x24 / 255)

    var body: some View {
        RoundedRectangle(cornerRadius: 20).fill(Self.fill)
    }
}

/// Swatch 16 · title over the short sub line · status glyph 19 in a 22 pt
/// column (a spinner while the row is busy).
struct WatchFeedRow: View {
    let item: FeedItem
    let isBusy: Bool
    let isReduced: Bool
    /// One line each, two at the accessibility text sizes.
    @Environment(\.dynamicTypeSize) private var typeSize

    private var lines: Int { typeSize.isAccessibilitySize ? 2 : 1 }

    var body: some View {
        HStack(spacing: 8) {
            // The swatch sits on the title's line, not mid-block.
            HStack(alignment: .top, spacing: 8) {
                if !isReduced {
                    SwatchView(swatch: item.swatch, size: 16, firstLine: .headline)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.watchTitle)
                        .font(.headline)
                        .lineLimit(lines)
                        .truncationMode(.tail)
                        .foregroundStyle(isReduced ? AnyShapeStyle(.white.opacity(0.55)) : AnyShapeStyle(.primary))
                    if !item.watchSubText.isEmpty {
                        Text(item.watchSubText)
                            .font(.footnote)
                            .lineLimit(lines)
                            .foregroundStyle(isReduced ? AnyShapeStyle(.white.opacity(0.35)) : AnyShapeStyle(.secondary))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !isReduced {
                statusGlyph
                    .frame(width: 22)
            }
        }
        .padding(.vertical, 9)
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var statusGlyph: some View {
        Group {
            if isBusy || item.statusSymbol == .progress {
                ProgressView().frame(width: 14, height: 14)
            } else if case .symbol(let name) = item.statusSymbol {
                Image(systemName: name)
                    .font(.title3)
                    .foregroundStyle(item.statusTint.watchColor)
            }
        }
        .accessibilityLabel(item.statusText)
    }
}

/// The 30 pt glyph button top leading: one symbol in its tint (a spinner
/// while searching); it opens Settings and reads the phrase.
struct WatchConnectionGlyph: View {
    let status: StatusItem
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(.white.opacity(0.16))
                switch status.symbol {
                case .progress:
                    ProgressView().frame(width: 13, height: 13)
                case .symbol(let name):
                    Image(systemName: name)
                        .font(.body)
                        .foregroundStyle(status.tint.watchColor)
                }
            }
            .frame(width: 30, height: 30)
            // The symbol stays inside its 30 pt circle.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(status.text)
        .accessibilityHint("Opens Settings")
    }
}

extension StatusTint {
    /// The watch page's colours; its secondary glyphs are gray `#8E8E93`.
    var watchColor: Color {
        switch self {
        case .blue: Color(red: 0x0A / 255, green: 0x84 / 255, blue: 0xFF / 255)
        case .green: Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)
        case .orange: Color(red: 0xFF / 255, green: 0x9F / 255, blue: 0x0A / 255)
        case .red: Color(red: 0xFF / 255, green: 0x45 / 255, blue: 0x3A / 255)
        case .secondary, .gray: Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)
        }
    }
}
#endif

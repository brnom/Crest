import SwiftUI

/// The part of a tab row that opens the tab: its favicon, its title, and the
/// whole strip of surface between them and the trailing control.
///
/// Shared with the split-group member lines, which draw the same label at
/// their own insets inside a group's container.
struct BrowserSidebarTabActivationButton: View {
    @Environment(BrowserSidebarInteractionState.self) private var sidebarInteraction
    @Environment(CrestCore.self) private var core: CrestCore?
    let tab: TabStateModel
    let favicons: FaviconAssets
    let profileID: UUID
    let isSelected: Bool
    let isLoaded: Bool
    let metrics: BrowserSidebarTabRowMetrics
    /// The inset the label starts at. Part of the button rather than of the
    /// row, so the strip in front of the favicon opens the tab too. A nested
    /// line leaves it at zero: its container has already placed it.
    var leadingInset: CGFloat = 0
    let restoreSavedLocation: (() -> Void)?
    let iconCustomization: BrowserIconCustomizationPresentation
    let select: () -> Void
    let beginRenaming: () -> Void

    /// Whether the row has shown its icon picker, whose anchor then stays
    /// for as long as the row does, so the picker closes as it opened. A row
    /// that never shows the picker never makes it.
    @State private var keepsIconPicker = false

    var body: some View {
        Button(action: select) {
            BrowserSidebarTabLabel(
                tab: tab, favicons: favicons, profileID: profileID, isSelected: isSelected,
                isLoaded: isLoaded, metrics: metrics, leadingInset: leadingInset,
                restoreSavedLocation: restoreSavedLocation, faviconPrimaryClick: faviconPrimaryClick
            )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, maxHeight: maxHeight)
        .contentShape(.rect)
        #if os(macOS)
            // On the button rather than on the label inside it, where a
            // double-click recogniser makes every single click wait to learn
            // whether a second one follows.
            .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { doubleClick(at: $0.location) })
        #endif
        .overlay(alignment: .leading) {
            if keepsIconPicker || iconCustomization.isPresented.wrappedValue {
                Color.clear
                    .frame(
                        width: metrics.faviconSlot?.width ?? 18,
                        height: metrics.faviconSlot?.glyphSize ?? 18
                    )
                    .padding(.leading, leadingInset)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .browserIconCustomizationPopover(iconCustomization, arrowEdge: iconPickerArrowEdge)
                    .onAppear { keepsIconPicker = true }
            }
        }
        .accessibilityLabel(tab.shownTitle(in: isLoaded ? core?.state : nil))
        .accessibilityValue(BrowserChromeAccessibility.tabValue(isLoaded: isLoaded))
        .browserTabPreviewAccessibility(tab)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(BrowserTabAccessibilityID.row(tab.id))
    }

    #if os(macOS)
        /// Renames the tab, or returns a saved tab to its saved address where
        /// the click lands on its icon.
        private func doubleClick(at location: CGPoint) {
            guard !sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
            if tab.placement == .saved, let restoreSavedLocation, location.x <= iconTrailingEdge {
                restoreSavedLocation()
            } else {
                beginRenaming()
            }
        }

        /// Where the icon ends and the title's side of the row begins.
        private var iconTrailingEdge: CGFloat {
            leadingInset
                + BrowserSidebarTabLabelContent.iconWidth(
                    showsSavedLocation: tab.isAwayFromSavedAddress,
                    textScale: BrowserDeviceAppearanceStore.shared.tabScale)
        }
    #endif

    private var iconPickerArrowEdge: Edge? {
        #if os(macOS)
            .trailing
        #else
            // Let the system use the available space on either side of the
            // sidebar. A forced side arrow can clip the picker at the screen edge.
            nil
        #endif
    }

    private var faviconPrimaryClick: (() -> Void)? {
        #if os(macOS)
            guard BrowserAppPreferenceStore.shared.returnsToSavedURLOnFaviconClick,
                tab.placement == .saved, tab.isAwayFromSavedAddress,
                let restoreSavedLocation
            else { return nil }
            return {
                guard !sidebarInteraction.sidebarReorderState.suppressesActivation else { return }
                restoreSavedLocation()
            }
        #else
            nil
        #endif
    }

    /// A fixed-height row wants its activation area to fill the band; a row
    /// that grows with its label wants no height constraint at all.
    private var maxHeight: CGFloat? {
        metrics.fillsRowHeight ? .infinity : nil
    }
}

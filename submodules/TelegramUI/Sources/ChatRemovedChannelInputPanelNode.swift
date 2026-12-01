import Foundation
import UIKit
import AsyncDisplayKit
import Display
import TelegramCore
import SwiftSignalKit
import ChatPresentationInterfaceState
import ChatInputPanelNode
import GlassBackgroundComponent
import ComponentFlow
import ComponentDisplayAdapters
import MultilineTextComponent

final class ChatRemovedChannelInputPanelNode: ChatInputPanelNode {
    private let backgroundView: GlassBackgroundView
    private let title = ComponentView<Empty>()

    override init() {
        self.backgroundView = GlassBackgroundView()
        self.backgroundView.isUserInteractionEnabled = false

        super.init()

        self.view.isUserInteractionEnabled = false
        self.view.addSubview(self.backgroundView)
    }

    override func updateLayout(width: CGFloat, leftInset: CGFloat, rightInset: CGFloat, bottomInset: CGFloat, additionalSideInsets: UIEdgeInsets, maxHeight: CGFloat, maxOverlayHeight: CGFloat, isSecondary: Bool, transition: ContainedViewLayoutTransition, interfaceState: ChatPresentationInterfaceState, metrics: LayoutMetrics, deviceMetrics: DeviceMetrics, isMediaInputExpanded: Bool) -> CGFloat {
        let titleSize = self.title.update(
            transition: .immediate,
            component: AnyComponent(MultilineTextComponent(
                text: .plain(NSAttributedString(string: "You were removed from this channel (cached history)", font: Font.regular(14.0), textColor: interfaceState.theme.chat.inputPanel.panelControlColor))
            )),
            environment: {},
            containerSize: CGSize(width: width - leftInset - rightInset - 16.0 * 2.0 - 16.0 * 2.0, height: 100.0)
        )

        let panelHeight = defaultHeight(metrics: metrics)

        let pillSize = CGSize(width: width - leftInset - rightInset - 16.0 * 2.0, height: max(40.0, titleSize.height + 12.0))
        let pillFrame = CGRect(origin: CGPoint(x: leftInset + 16.0, y: floor((panelHeight - pillSize.height) * 0.5)), size: pillSize)
        transition.updateFrame(view: self.backgroundView, frame: pillFrame)
        self.backgroundView.update(size: pillFrame.size, cornerRadius: pillFrame.height * 0.5, isDark: interfaceState.theme.overallDarkAppearance, tintColor: .init(kind: .panel), transition: ComponentTransition(transition))

        let titleFrame = CGRect(origin: CGPoint(x: floor((pillFrame.width - titleSize.width) * 0.5), y: floor((pillFrame.height - titleSize.height) * 0.5)), size: titleSize)
        if let titleView = self.title.view {
            if titleView.superview == nil {
                self.backgroundView.contentView.addSubview(titleView)
            }
            titleView.frame = titleFrame
        }

        return panelHeight
    }

    override func minimalHeight(interfaceState: ChatPresentationInterfaceState, metrics: LayoutMetrics) -> CGFloat {
        return defaultHeight(metrics: metrics)
    }
}

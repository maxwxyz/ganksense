import AppKit
import SwiftUI
import CompanionCore

@MainActor final class TFTTools {
    private final class ToolWindow: GamePanel {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }
    }
    private var window:ToolWindow?
    func hide() { window?.orderOut(nil) }
    func raise() { window?.orderFrontRegardless() }
    func place(_ model:AppModel,in area:CGRect) {
        let w = window ?? ToolWindow(contentRect:.zero,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:true)
        if window == nil {
            w.configureGamePanel(interactive:true)
            let host = FirstClickHost(rootView:TFTMenu(model:model))
            host.sizingOptions = []
            host.safeAreaRegions = []
            w.contentView = host
            window = w
        }
        let open = model.tftReference.toolsOpen
        let size = open ? CGSize(width:min(740,area.width),height:min(770,area.height)) : CGSize(width:42,height:42)
        let anchor = model.coordinator.settings.desk.positions["TFT gear"] ?? HUDPlacement(x:0.97,y:0.95)
        let frame = CGRect(origin:anchor.origin(in:area,size:size),size:size)
        if frame != w.frame { w.setFrame(frame,display:true) }
        raise()
    }
}
private struct TFTMenu:View {
    let model:AppModel
    var body:some View {
        let ref = model.tftReference
        VStack(spacing:0) {
            if ref.toolsOpen {
                HStack {
                    Text("TFT · " + (model.coordinator.uiLanguage == "de" ? "Manueller Entwurf" : "Manual plan")).bold()
                    Spacer()
                    ForEach(ref.book.decks.filter { deck in
                        model.coordinator.settings.tftFavorites.contains(String(ref.catalog?.sourceSet ?? 0)+"/"+deck.id)
                    }.prefix(5)) { deck in
                        Button { ref.book.select(deck); ref.enabled = true; ref.book.page = 1 } label: {
                            if let member = deck.core.first { TFTPortrait(unit:member.unit,size:22) }
                            else { Text(String(deck.name.prefix(4))) }
                        }.help(deck.name)
                    }
                    Button { ref.toolsOpen = false } label: { Image(systemName:"xmark.circle.fill").font(.title2) }
                }.buttonStyle(.plain).padding(10)
                TFTWorkspace(model:model)
            } else {
                Button { ref.toolsOpen = true } label: {
                    Image(systemName:"gearshape.fill").font(.title2).frame(width:42,height:42)
                }.buttonStyle(.plain).accessibilityLabel("TFT")
            }
        }.background(Color(red:0.05,green:0.09,blue:0.14).opacity(0.98),in:RoundedRectangle(cornerRadius:12))
            .environment(\.tftArtwork,ref.artwork).environment(\.locale,model.uiLocale).preferredColorScheme(.dark)
    }
}

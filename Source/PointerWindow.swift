import Cocoa

final class PointerWindow: NSObject {
    private var view: NSView!
    private var disable: NSButton!
    private var acceleration: NSSlider!
    private var speed: NSSlider!
    private var accelerationText: NSTextField!
    private var speedText: NSTextField!
    private var scroll: NSPopUpButton!
    private var hover: NSButton!
    private var status: NSTextField!
    private let settings = PointerSettings.shared
    func contentView() -> NSView {
        if view == nil { build() }
        settings.onChange = { [weak self] in self?.refresh() }
        refresh()
        return view
    }
    func activate() { settings.connect(); refresh() }
    private func build() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 620, height: 610))
        func label(_ title: String, _ y: CGFloat, _ height: CGFloat = 24) -> NSTextField {
            let field = NSTextField(wrappingLabelWithString:title)
            field.frame = NSRect(x:24,y:y,width:572,height:height)
            view.addSubview(field); return field
        }
        let heading = label("Pointer · Magic Mouse",560,32); heading.font = .boldSystemFont(ofSize:23)
        disable = NSButton(checkboxWithTitle:"Disable pointer acceleration",target:self,action:#selector(changeDisable))
        disable.frame=NSRect(x:24,y:510,width:500,height:28);view.addSubview(disable)
        _ = label("Pointer acceleration (0–40)",462)
        acceleration = NSSlider(value:0,minValue:0,maxValue:40,target:self,action:#selector(changeAcceleration))
        acceleration.frame=NSRect(x:24,y:427,width:450,height:28);acceleration.isContinuous=false;view.addSubview(acceleration)
        accelerationText = NSTextField(frame:NSRect(x:490,y:427,width:100,height:26));accelerationText.target=self;accelerationText.action=#selector(editAcceleration);view.addSubview(accelerationText)
        _ = label("Mouse speed boost (1–10; 1 = normal)",389)
        speed = NSSlider(value:1,minValue:1,maxValue:10,target:self,action:#selector(changeSpeed))
        speed.frame=NSRect(x:24,y:354,width:450,height:28);speed.isContinuous=false;view.addSubview(speed)
        speedText=NSTextField(frame:NSRect(x:490,y:354,width:100,height:26));speedText.target=self;speedText.action=#selector(editSpeed);view.addSubview(speedText)
        let reset=NSButton(title:"Revert to previous system settings",target:self,action:#selector(reset))
        reset.bezelStyle = .rounded;reset.frame=NSRect(x:20,y:307,width:310,height:32);view.addSubview(reset)
        _ = label("Restores values captured before your first adjustment. Shortcut: ⌃⌥⌘7",280,24)
        _ = label("Convert pointer movement to scrolling",233)
        scroll=NSPopUpButton(frame:NSRect(x:340,y:228,width:250,height:32))
        scroll.addItems(withTitles:["Off","While holding Option","While holding Control","While holding Shift","While holding Command"])
        scroll.target=self;scroll.action=#selector(changeScroll);view.addSubview(scroll)
        _ = label("Hold the selected key and move to scroll horizontally or vertically. Applies only to identified mice; trackpads are excluded. Release the key to move normally.",171,48)
        hover=NSButton(checkboxWithTitle:"Focus windows on hover",target:self,action:#selector(changeHover))
        hover.frame=NSRect(x:24,y:133,width:500,height:28);view.addSubview(hover)
        _ = label("After a short hover, request focus without raising the window. Hold Control to pause. Some apps do not support focus without activation.",77,48)
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.status?.stringValue = RawMagicMouse.shared.status }
        let inputAccess = NSButton(title: "Input Monitoring…", target: self, action: #selector(openInputMonitoring))
        inputAccess.bezelStyle = .rounded
        inputAccess.frame = NSRect(x: 385, y: 305, width: 205, height: 32)
        view.addSubview(inputAccess)
        status=label("",15,52);status.font = .systemFont(ofSize:11);status.textColor = .secondaryLabelColor
    }
    func refresh() {
        guard view != nil else { return }
        disable.state=settings.disabled ? .on:.off
        acceleration.doubleValue=settings.acceleration;accelerationText.stringValue=String(format:"%.4f",settings.acceleration)
        speed.doubleValue=MouseSpeed.shared.multiplier;speedText.stringValue=String(format:"%.2f",MouseSpeed.shared.multiplier)
        acceleration.isEnabled=settings.connected && settings.supportsAcceleration && !(settings.supportsLinear && settings.disabled);accelerationText.isEnabled=acceleration.isEnabled
        speed.isEnabled=true;speedText.isEnabled=speed.isEnabled;disable.isEnabled=settings.connected && settings.supportsLinear
        disable.toolTip = settings.supportsLinear ? nil : "This macOS device does not expose acceleration disabling. Speed and acceleration remain independent."
        scroll.selectItem(at: (0...4).contains(settings.scrollMode) ? settings.scrollMode:0)
        hover.state=settings.hover ? .on:.off;status.stringValue=MouseSpeed.shared.status
    }
    @objc private func openInputMonitoring() {
        if !CGPreflightListenEventAccess() { _ = CGRequestListenEventAccess() }
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }
    @objc private func changeDisable(){settings.disabled=disable.state == .on;settings.apply(.linear);refresh()}
    @objc private func changeAcceleration(){settings.acceleration=acceleration.doubleValue;settings.apply(.acceleration);refresh()}
    @objc private func changeSpeed(){MouseSpeed.shared.multiplier=speed.doubleValue;refresh()}
    @objc private func editAcceleration(){guard let value=Double(accelerationText.stringValue),value.isFinite,(0...40).contains(value) else {NSSound.beep();refresh();return};settings.acceleration=value;settings.apply(.acceleration);refresh()}
    @objc private func editSpeed(){guard let value=Double(speedText.stringValue),value.isFinite,(1...10).contains(value) else {NSSound.beep();refresh();return};MouseSpeed.shared.multiplier=value;refresh()}
    @objc private func changeScroll(){settings.scrollMode=scroll.indexOfSelectedItem}
    @objc private func changeHover(){settings.hover=hover.state == .on}
    @objc private func reset(){settings.restore();refresh()}
}

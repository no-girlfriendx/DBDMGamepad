import WebKit

final class GamepadBridge: ObservableObject {
    weak var webView: WKWebView?
    private var axes: [Double] = [0, 0, 0, 0]
    private var buttons: [Double] = Array(repeating: 0, count: 17)

    static let injectionJS = """
    (() => {
      const pad = {
        id: "DBDM Virtual Controller (STANDARD GAMEPAD)",
        index: 0,
        connected: true,
        mapping: "standard",
        timestamp: performance.now(),
        axes:,
        buttons: Array.from({ length: 17 }, () => ({ pressed: false, touched: false, value: 0 }))
      };
      window.__updateDBDM = (axes, buttons) => {
        pad.axes = axes;
        pad.timestamp = performance.now();
        for (let i = 0; i < buttons.length; i++) {
          const v = buttons[i];
          pad.buttons[i] = { pressed: v > 0.5, touched: v > 0, value: v };
        }
      };
      navigator.getGamepads = () => [pad, null, null, null];
      window.dispatchEvent(new GamepadEvent("gamepadconnected", { gamepad: pad }));
    })();
    """

    func setLeftStick(x: Double, y: Double) {
        axes[0] = max(-1, min(1, x))
        axes[1] = max(-1, min(1, y))
        push()
    }

    func setRightStick(x: Double, y: Double) {
        axes[2] = max(-1, min(1, x))
        axes[3] = max(-1, min(1, y))
        push()
    }

    func setButton(_ index: Int, pressed: Bool) {
        guard buttons.indices.contains(index) else { return }
        buttons[index] = pressed ? 1.0 : 0.0
        push()
    }

    private func push() {
        let js = "window.__updateDBDM && window.__updateDBDM(\(axes), \(buttons));"
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }
}

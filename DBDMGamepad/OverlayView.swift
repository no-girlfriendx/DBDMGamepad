import SwiftUI

struct OverlayView: View {
    @ObservedObject var bridge: GamepadBridge

    @AppStorage("cameraSensitivity") private var cameraSensitivity: Double = 0.04
    @State private var showPad = false
    @State private var showTuner = false

    @State private var stickOrigin: CGPoint?
    @State private var stickOffset: CGSize = .zero
    @State private var isAutoSprinting = false

    @State private var lastCameraPoint: CGPoint?
    @State private var smoothCamX: Double = 0
    @State private var smoothCamY: Double = 0
    @State private var camResetWork: DispatchWorkItem?

    @State private var isCrouching = false

    private let stickRadius: CGFloat = 50
    private let sprintLockThreshold: CGFloat = 60
    private let microJitterPoints: CGFloat = 1.5
    private let deadzoneLift: Double = 0.16
    private let smoothing: Double = 0.45
    private let hudOpacity: Double = 0.65

    var body: some View {
        GeometryReader { geo in
            let defaultStickPos = CGPoint(
                x: max(108, geo.safeAreaInsets.leading + 88),
                y: geo.size.height - 96
            )
            let activeOrigin = stickOrigin ?? defaultStickPos

            ZStack {
                if showPad {
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: geo.size.width * 0.42, height: geo.size.height)
                        .position(x: geo.size.width * 0.21, y: geo.size.height * 0.5)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    if stickOrigin == nil {
                                        stickOrigin = value.startLocation
                                    }
                                    let origin = stickOrigin ?? value.startLocation
                                    let dx = value.location.x - origin.x
                                    let dy = value.location.y - origin.y
                                    let dist = hypot(dx, dy)
                                    let scale = dist > stickRadius ? stickRadius / dist : 1
                                    stickOffset = CGSize(width: dx * scale, height: dy * scale)

                                    let shouldSprint = dist >= sprintLockThreshold
                                    if shouldSprint != isAutoSprinting {
                                        isAutoSprinting = shouldSprint
                                        bridge.setButton(4, pressed: shouldSprint)
                                    }

                                    bridge.setLeftStick(
                                        x: Double(stickOffset.width / stickRadius),
                                        y: Double(stickOffset.height / stickRadius)
                                    )
                                }
                                .onEnded { _ in
                                    stickOrigin = nil
                                    stickOffset = .zero
                                    if isAutoSprinting {
                                        isAutoSprinting = false
                                        bridge.setButton(4, pressed: false)
                                    }
                                    bridge.setLeftStick(x: 0, y: 0)
                                }
                        )

                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: geo.size.width * 0.58, height: geo.size.height)
                        .position(x: geo.size.width * 0.71, y: geo.size.height * 0.5)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    handleCameraDrag(value)
                                }
                                .onEnded { _ in
                                    camResetWork?.cancel()
                                    lastCameraPoint = nil
                                    smoothCamX = 0
                                    smoothCamY = 0
                                    bridge.setRightStick(x: 0, y: 0)
                                }
                        )
                    ZStack {
                        Image(systemName: "figure.run")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(isAutoSprinting ? .red : .white.opacity(hudOpacity))
                            .offset(y: -(stickRadius + 24))

                        Circle()
                            .stroke(
                                isAutoSprinting ? Color.red.opacity(0.85) : Color.white.opacity(hudOpacity),
                                lineWidth: 2
                            )
                            .frame(width: stickRadius * 2, height: stickRadius * 2)

                        Circle()
                            .fill(Color.white.opacity(hudOpacity))
                            .frame(width: 44, height: 44)
                            .offset(stickOffset)
                    }
                    .allowsHitTesting(false)
                    .position(activeOrigin)

                    holdIconButton(systemName: "hand.raised.fill", index: 2, size: 74)
                        .position(x: geo.size.width - 96, y: geo.size.height - 96)

                    holdIconButton(systemName: "arrow.up.forward.square.fill", index: 0, size: 54)
                        .position(x: geo.size.width - 84, y: geo.size.height - 184)

                    holdIconButton(systemName: "flashlight.on.fill", index: 7, size: 54)
                        .position(x: geo.size.width - 178, y: geo.size.height - 160)

                    holdIconButton(systemName: "circle.dotted.circle", index: 4, size: 56)
                        .position(x: geo.size.width - 188, y: geo.size.height - 82)

                    Button {
                        isCrouching.toggle()
                        bridge.setButton(5, pressed: isCrouching)
                    } label: {
                        circleIcon("figure.fall", active: isCrouching, size: 48)
                    }
                    .position(x: geo.size.width - 260, y: geo.size.height - 72)
                }

                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 6) {
                        Button {
                            showPad.toggle()
                            if !showPad {
                                resetAllInputs()
                            }
                        } label: {
                            Image(systemName: showPad ? "gamecontroller.fill" : "gamecontroller")
                                .font(.system(size: 14, weight: .semibold))
                                .frame(width: 34, height: 34)
                                .background(showPad ? Color.red.opacity(0.65) : Color.black.opacity(0.45))
                                .foregroundColor(.white)
                                .clipShape(Circle())
                        }

                        if showPad {
                            Button {
                                showTuner.toggle()
                            } label: {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.system(size: 14, weight: .semibold))
                                    .frame(width: 34, height: 34)
                                    .background(Color.black.opacity(0.45))
                                    .foregroundColor(.white)
                                    .clipShape(Circle())
                            }
                        }
                    }

                    if showPad && showTuner {
                        HStack(spacing: 8) {
                            Text(String(format: "%.3f", cameraSensitivity))
                                .font(.caption2.monospacedDigit())
                                .foregroundColor(.white)
                            Slider(value: $cameraSensitivity, in: 0.02...0.09, step: 0.005)
                                .frame(width: 130)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.65))
                        .cornerRadius(10)
                    }
                }
                .position(x: geo.size.width - (showTuner ? 110 : 58), y: 34)
            }
        }
        .ignoresSafeArea()
    }

    private func resetAllInputs() {
        showTuner = false
        stickOrigin = nil
        stickOffset = .zero
        isAutoSprinting = false
        isCrouching = false
        camResetWork?.cancel()
        lastCameraPoint = nil
        smoothCamX = 0
        smoothCamY = 0
        bridge.setLeftStick(x: 0, y: 0)
        bridge.setRightStick(x: 0, y: 0)
        for index in [0, 2, 4, 5, 7] {
            bridge.setButton(index, pressed: false)
        }
    }

    private func handleCameraDrag(_ value: DragGesture.Value) {
        camResetWork?.cancel()
        if let prev = lastCameraPoint {
            let deltaX = value.location.x - prev.x
            let deltaY = value.location.y - prev.y

            if hypot(deltaX, deltaY) >= microJitterPoints {
                let rawX = Double(deltaX) * cameraSensitivity
                let rawY = Double(deltaY) * cameraSensitivity

                let lift: (Double) -> Double = { v in
                    guard abs(v) > 0.01 else { return 0 }
                    let clamped = max(-1.0, min(1.0, v))
                    return clamped.sign == .plus
                        ? min(1.0, deadzoneLift + clamped * (1.0 - deadzoneLift))
                        : max(-1.0, -deadzoneLift + clamped * (1.0 - deadzoneLift))
                }

                smoothCamX = smoothCamX * (1.0 - smoothing) + lift(rawX) * smoothing
                smoothCamY = smoothCamY * (1.0 - smoothing) + lift(rawY) * smoothing
                bridge.setRightStick(x: smoothCamX, y: smoothCamY)
            }
        }
        lastCameraPoint = value.location

        let reset = DispatchWorkItem {
            smoothCamX = 0
            smoothCamY = 0
            bridge.setRightStick(x: 0, y: 0)
        }
        camResetWork = reset
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.045, execute: reset)
    }

    private func holdIconButton(systemName: String, index: Int, size: CGFloat) -> some View {
        circleIcon(systemName, active: false, size: size)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in bridge.setButton(index, pressed: true) }
                    .onEnded { _ in bridge.setButton(index, pressed: false) }
            )
    }

    private func circleIcon(_ systemName: String, active: Bool, size: CGFloat) -> some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.36, weight: .semibold))
            .frame(width: size, height: size)
            .background(active ? Color.red.opacity(0.6) : Color.black.opacity(0.38))
            .foregroundColor(.white)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.white.opacity(hudOpacity), lineWidth: 1.5))
    }
}

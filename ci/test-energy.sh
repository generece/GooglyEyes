#!/bin/bash
# Test the actual model and pause/timer methods without starting a menu bar app.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
{
echo 'import Cocoa'
sed -n '/^enum Pref {/,/^}/p' main.swift
sed -n '/^final class Eye {/,/^\/\/ MARK: - Uygulama/p' main.swift
cat <<'SWIFT'
final class Harness {
    var pauseReasons = Set<String>()
    var timer: Timer?
    var springClock = SpringClock()
    var watching = false
    func watchMotion(_ enabled: Bool) { watching = enabled }
    var currentFPS = 0.0
    var lastMouse = NSPoint.zero
    var cadence = EyeCadence()
    var lastDrawKey: MenuFrame?
    var ticks = 0
    func tick() { ticks += 1 }
    func stopZzz() {}
    func stopTracking() {}
    func noteActivity(_ now: Double) {}
SWIFT
sed -n '/^    private func setPaused(/,/^    }/p; /^    func setFrameRate(/,/^    }/p' main.swift | sed 's/private func setPaused/func setPaused/'
cat <<'SWIFT'
}
func orders(_ items: [String]) -> [[String]] {
    items.isEmpty ? [[]] : items.flatMap { item in
        orders(items.filter { $0 != item }).map { [item] + $0 }
    }
}
let variants = orders(["lock", "session", "system", "display"])
for a in variants {
    for b in variants {
        let app = Harness()
        app.setFrameRate(8)
        precondition(app.watching)
        let old = app.timer!
        for x in a {
            app.setPaused(true, reason: x)
            app.setPaused(true, reason: x)
            app.setFrameRate(30)
            precondition(!app.watching && !old.isValid && app.timer == nil)
        }
        for x in b.dropLast() {
            app.setPaused(false, reason: x)
            precondition(app.timer == nil)
        }
        for _ in 0..<2 { app.setPaused(false, reason: b.last!) }
        precondition(app.timer!.isValid && app.currentFPS == 30 && app.ticks == 1)
        app.timer?.invalidate()
    }
}
precondition(!Pref.randomBehaviors && Pref.sleepAfter == 45)
let indices = (0..<1000).map { SleepStyle.index(elapsed: Double($0) / 8) }
precondition(Set(indices) == Set(0..<SleepStyle.count))
precondition(SleepStyle.index(elapsed: 0) == SleepStyle.index(elapsed: SleepStyle.cycle))
var cadence = EyeCadence()
precondition(cadence.rate(now: 0, sleeping: false, moving: false) == 5)
precondition(cadence.rate(now: 1, sleeping: false, moving: true) == 30)
precondition(cadence.rate(now: 1.15, sleeping: false, moving: false) == 30)
precondition(cadence.rate(now: 1.19, sleeping: false, moving: false) == 5)
precondition(cadence.rate(now: 2, sleeping: true, moving: true) == 8)
var clock = SpringClock()
let original = Eye(), trial = Eye()
for frame in 0..<300 {
    let target = CGPoint(x: 3 * cos(Double(frame)/8), y: 3 * sin(Double(frame)/8))
    for _ in 0..<2 { original.step(target: target, maxR: 4) }
    for _ in 0..<clock.steps(at: Double(frame)/30, active: true) {
        trial.step(target: target, maxR: 4)
    }
    precondition(original.pos == trial.pos && original.vel == trial.vel)
}
precondition(clock.steps(at: 200, active: false) == 2)
precondition(clock.steps(at: 200.05, active: true) == 3)
precondition(clock.steps(at: 200.1, active: true) == 3)
precondition(clock.steps(at: 900, active: true) == 2)
print("PASS: 300 matched spring frames, jitter, resume and idle")
let eye = Eye()
let openFrame = EyeFrame(eye, closed: false)
eye.blink()
let shut = EyeFrame(eye, closed: eye.isClosed)
precondition(shut != openFrame)
eye.pos.x = 0.02
precondition(EyeFrame(eye, closed: false) == openFrame)
eye.pos.x = 2
precondition(EyeFrame(eye, closed: true) == shut)
precondition(EyeFrame(eye, closed: false) != openFrame)
for i in 0..<360 {
    let a = Double(i) * .pi / 180
    let target = CGPoint(x: 4 * cos(a), y: 4 * sin(a))
    for _ in 0..<90 {
        eye.step(target: target, maxR: 4)
        precondition(hypot(eye.pos.x, eye.pos.y) <= 4.00001)
    }
    precondition(hypot(eye.pos.x - target.x, eye.pos.y - target.y) < 0.001)
}
print("PASS: 576 pause orders, cadence, blink, redraw thresholds, 360 targets")
SWIFT
} > "$tmp/main.swift"
swiftc -module-cache-path "$PWD/build/cache" "$tmp/main.swift" -o "$tmp/test"
"$tmp/test" -randomBehaviors NO -sleepAfter 45

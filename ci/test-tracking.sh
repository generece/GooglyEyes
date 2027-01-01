#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/offline/GooglyEyes.app/Contents/MacOS
cp -R Resources build/offline/GooglyEyes.app/Contents/
cp Info.plist build/offline/GooglyEyes.app/Contents/
sed -n '/^\/\/ MARK: - Başlat$/q;p' main.swift > build/offline/eyes.swift
cat >> build/offline/eyes.swift <<'SWIFT'
extension AppDelegate {
 func checkTracking() {
    let screen = CALayer()
    let host = CALayer()
    screen.addSublayer(host)
    host.bounds = CGRect(x:0,y:0,width:eyesWidth,height:barHeight)
    screen.frame = host.bounds
    host.frame = screen.bounds
    let key = MenuFrame(left:EyeFrame(leftEye,closed:false),right:EyeFrame(rightEye,closed:false),surprise:0,fear:0,droop:0,color:Pref.eyeColor,glasses:Pref.glasses,brows:Pref.brows,tint:0,recordPhase:-1,count:-1)
    for flipped in [true, false] {
    host.isGeometryFlipped = flipped
    for scale:CGFloat in [1,2] {
      precondition(track(on:host,scale:scale,key:key))
      let root = trackingRoot!
      let cached = pupils
      // Check final on-screen directions, including the menu bar's flipped host.
      for offset in [CGPoint.zero, CGPoint(x:0,y:-4), CGPoint(x:0,y:4),
                     CGPoint(x:4,y:0), CGPoint(x:-4,y:0), CGPoint(x:-2,y:-2)] {
        leftEye.pos = offset
        rightEye.pos = offset
        precondition(track(on:host,scale:scale,key:key))
        for pupil in pupils {
            let clip = pupil.superlayer!
            let center = screen.convert(CGPoint(x:clip.bounds.midX,y:clip.bounds.midY), from: clip)
            let point = screen.convert(pupil.position, from: clip)
            let dx = point.x - center.x, dy = point.y - center.y
            precondition(offset.x == 0 ? abs(dx)<0.001 : dx * offset.x > 0, "Horizontal direction")
            if !(offset.y == 0 ? abs(dy)<0.001 : dy * offset.y > 0) {
                print("FAIL host flipped:", flipped, "expected Y", offset.y, "actual Y", dy)
                exit(1)
            }
        }
      }
      let start = CACurrentMediaTime()
      for i in 0..<300 {
        let a = Double(i) * 0.1
        leftEye.pos = CGPoint(x:cos(a)*maxR, y:sin(a)*maxR)
        rightEye.pos = .zero
        precondition(track(on:host,scale:scale,key:key))
        precondition(root === trackingRoot && host.sublayers!.count == 1 && cached == pupils)
        let c = pupils[1].position
        precondition(abs(c.x-c.y)<0.001 && hypot(pupils[0].position.x-c.x,pupils[0].position.y-c.y) <= maxR + 0.001)
        precondition(pupils[0].animationKeys()?.isEmpty != false)
      }
      print("PASS",scale,"300 layer updates ms", (CACurrentMediaTime()-start)*1000)
    }
    }
    setPaused(true,reason:"display")
    precondition(trackingRoot == nil && pupils.isEmpty && host.sublayers?.isEmpty != false)
 }
}
AppDelegate().checkTracking()
SWIFT
exe=build/offline/GooglyEyes.app/Contents/MacOS/GooglyEyes
swiftc -module-cache-path "$PWD/build/cache" -target arm64-apple-macos12.0 build/offline/eyes.swift -o "$exe"
"$exe"
"$exe" -glassesStyle 1 -eyeColor 1 -brows 1

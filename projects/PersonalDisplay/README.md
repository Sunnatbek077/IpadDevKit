# PersonalDisplay 0.1 — experimental prototype
Place this directory inside your existing workspace (next to projects and .theos).
From workspace root:

    THEOS="$PWD/.theos" make -C PersonalDisplay/ipad clean package
    xcrun clang -fobjc-arc -framework Cocoa -framework CoreGraphics -framework ImageIO PersonalDisplay/host/main.m -o PersonalDisplay/host/display-host

Install only the new deb using your existing installation workflow. Open PersonalDisplay on iPad. On trusted private Wi-Fi only:

    PersonalDisplay/host/display-host IPAD_IP 8766 1024 768 15 mirror

Then try extend instead of mirror. For USB, if iproxy is installed and device paired, run in another terminal:

    iproxy 8766 8766

Then use 127.0.0.1 instead of IPAD_IP. Stop with Ctrl-C.

Experimental: no authentication/encryption, use only isolated trusted LAN or USB. No touch input. JPEG over TCP, not H264; not a performance benchmark of hardware decoding. Private virtual display API and deprecated capture API may fail on current macOS. No Apple SDK or device available for build/test here. Mirror captures main display; extend attempts a virtual display. Requested FPS is a ceiling, not measured throughput. Prototype bounds 8192 pixels per axis and 240 FPS are safety guards, not hardware claims. HiDPI and other modes are not implemented yet. If build fails, send complete compiler output. Do not change existing jailbreak or system files.

# Setup and deployment

For the full session-by-session findings, including the linker crash diagnosis, failed experiments, SSH caveats, and next-session checklist, see [EXPERIENCE-LOG.md](EXPERIENCE-LOG.md).

## Host toolchain

Theos and the iOS 8.4.1 SDK are in `.theos/`. The SDK came from `EthanRDoesMC/sdks`; that repository notes that its 8.4.1 SDK is based on the 14.4 SDK and may have issues off macOS.

The Mac stays on Xcode 27.2. Xcode 27's `ld_prime` generated ARM binaries using `__picsymbolstub5` and `__nl_symbol_ptr`; both sample apps then exited with `Illegal instruction` on the iPad. A standalone Apple `ld64` classic linker and TAPI runtime are kept at `.theos/toolchain/ld64-classic/`. The sample Makefiles select this linker and its runtime automatically. It emits `__stub_helper` and lazy symbol pointers compatible with the iPad's older dyld.

Build the signed Debian packages from the workspace root:

```sh
THEOS="$PWD/.theos" make -C projects/hello-ios8 clean package
THEOS="$PWD/.theos" make -C projects/calculator-ios8 clean package
```

Both apps target `armv7s`, minimum iOS 8.0, and are packaged for rootful jailbreak installation. Do not switch to `ld_prime` for these projects.

## Device installation

The iPad is an `iPad3,5` on iOS 8.4.1 with root SSH enabled. Its address changes with the Wi-Fi/hotspot network. Install package files using the current device IP:

```sh
scp path/to/package.deb root@IPAD_IP:/tmp/app.deb
ssh root@IPAD_IP 'dpkg -i /tmp/app.deb && su mobile -c "/usr/bin/uicache"'
```

Hello iOS 8 version 1.1 and Calculator version 1.2 were installed in the earlier SSH session. Calculator 1.9 removes the keypad scroll view and per-key UIView animations, and is built with `FINALPACKAGE=1`/`-Os`; it is built for ARMv7s but not yet installed on the iPad because the current SSH password is unavailable.

## LAN delivery

`deploy/app.tar` contains both `.app` bundles. `deploy/hello-ios8.ipa` and `deploy/calculator-ios8.ipa` are individual Filza-installable packages. Run the IP-restricted server with the Mac and iPad's current addresses:

```sh
python3 tools/serve_ipad.py --bind MAC_IP --ipad-ip IPAD_IP
```

The current hotspot addresses are Mac `172.20.10.2` and iPad `172.20.10.3`. To install both apps from the archive on the iPad, run:

```sh
curl -fsS http://172.20.10.2:8765/install.sh -o /tmp/install.sh && sh /tmp/install.sh http://172.20.10.2:8765
```

Only the configured iPad address can download the allowlisted files. The iPad currently has no `curl` command, so use the two direct IPA URLs in Filza, or install `.deb` packages over SSH. If either hotspot address changes, restart the server with the new pair.

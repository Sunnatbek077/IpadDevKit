# iPad LAN deployment

`tools/serve_ipad.py` serves only the app archive, the Hello and Calculator IPAs, and the installer script. It rejects every client except the iPad IP passed with `--ipad-ip`.

1. `app.tar` contains the Hello iOS 8 and Calculator 1.9 `.app` bundles. `hello-ios8.ipa` and `calculator-ios8.ipa` can be opened from Filza.
2. Start the server using the Mac's IP and the iPad's current IP:

   ```sh
   python3 tools/serve_ipad.py --bind 172.20.10.2 --ipad-ip 172.20.10.3
   ```

3. To install an individual app with Filza, open the corresponding URL on the iPad:

   ```sh
   http://172.20.10.2:8765/hello-ios8.ipa
   http://172.20.10.2:8765/calculator-ios8.ipa
   ```

The iPad currently has no `curl` executable, so `install.sh` cannot download the archive from its terminal yet. For SSH installs, use the `.deb` files under each project's `packages/` directory and run `dpkg -i` remotely. The server stays running for future Filza transfers until stopped with Ctrl-C. Only the configured iPad IP can download the allowlisted files. If either hotspot address changes, restart it with the new addresses.

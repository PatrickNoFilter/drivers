# OU Drivers

Curated driver manifest for **OU Linux** - printers, scanners and Wi-Fi
dongles - so hardware can be set up without hunting for vendor downloads.

## Printers and scanners detected on the development machine

| Device | Connection | Driver |
|---|---|---|
| Epson L1250 Series | USB | `printer-driver-escpr` (ESC/P-R; ET-1810 Series PPD match) |
| Epson L6190 Series | USB | `printer-driver-escpr` (ESC/P-R; L5290 Series PPD match + `usblp`) |
| Epson Scan 2 (scanner) | Flatpak | `net.epson.epsonscan2` |

Debian's `printer-driver-escpr` (1.7.17) does not ship exact PPDs for the
L1250 or L6190. The installer matches them to the tested ESC/P-R sibling
PPDs listed above (ET-1810 Series and L5290 Series).

## Wi-Fi dongles

| Device | Connection | Driver |
|---|---|---|
| AIC8800 (Wi-Fi/Bluetooth) | PCIe / SDIO / USB | `aic8800-*-dkms` + firmware |

The AIC8800 `.deb`s are kept in [debs/](debs/) so the driver can be installed
offline. They need `dkms` and matching kernel headers.

## Usage

```bash
./install.sh --list
./install.sh cups                     # CUPS + printer UI
./install.sh epson-l1250              # ESC/P-R + configure USB queue
./install.sh epson-l6190              # ESC/P-R + USB (usblp) queue
./install.sh escp-utility             # Epson maintenance GUI (nozzle check/cleaning/ink)
./install.sh aic8800                  # AIC8800 firmware + all DKMS variants
```

## Epson maintenance (L1250 / L6190)

`./install.sh escp-utility` (or `./install-escp-utility.sh`) builds and
installs [ESC/P Utility](https://github.com/akhmadqasim/escp-utility), a
desktop app with the Windows-driver-style Maintenance tab:

- **Nozzle Check** (`NC 00`) - prints the check pattern
- **Head Cleaning** (`CH 00`) - cleans the print head
- **Status / ink levels** - read from the USB status channel (`/dev/usb/lpN`)

It installs to `~/.local/bin/escp-utility` with a desktop entry
(**ESC/P Utility**) and a udev rule (`/etc/udev/rules.d/70-escp-utility.rules`)
so the active user can read the printer status. The build needs Rust >= 1.92;
the installer uses rustup if the system `rustc` is older.

Run it with the L1250 queue explicitly selected (two Epson queues exist):

```bash
escp-utility --utility --queue Epson_L1250
```

On the **Maintenance** tab: run Nozzle Check, then if segments are missing run
Head Cleaning (up to ~3 times, checking ink levels). If normal cleaning is not
enough, use Power Cleaning from the printer's LCD menu. The app uses Epson's
generic ESC/P-R profile for the L1250/L6190 (experimental on those models);
the status read and generic cleaning jobs were tested on the L1250.

For Epson entries, `install.sh` also configures the CUPS queue: it finds the
printer's `usb://` URI, applies the compatible ESC/P-R PPD, and (for the
L6190) blacklists the model in `ipp-usb` so `usblp` exposes the USB interface.
The first configured queue becomes the default destination.

Manually:

```bash
sudo apt install cups cups-client cups-filters system-config-printer printer-driver-escpr
sudo systemctl enable --now cups
```

For the L6190, keep `ipp-usb` from claiming the device so CUPS sees `usb://`:

```bash
sudo tee /etc/ipp-usb/quirks/ignore-epson-l6190.conf <<'EOF'
[EPSON L6190 Series]
  blacklist = true
EOF
sudo systemctl restart ipp-usb
/usr/sbin/lpinfo -v | grep 'usb://'
```

Then add the queue with the URI reported by `lpinfo -v`:

```bash
sudo lpadmin -p Epson_L1250 -E \
  -v "usb://EPSON/L1250%20Series?serial=..." \
  -m "escpr:0/cups/model/epson-inkjet-printer-escpr/Epson-ET-1810_Series-epson-escpr-en.ppd"
sudo lpadmin -p Epson_L6190 -E \
  -v "usb://EPSON/L6190%20Series?serial=...&interface=1" \
  -m "escpr:0/cups/model/epson-inkjet-printer-escpr/Epson-L5290_Series-epson-escpr-en.ppd"
```

Scanner:

```bash
flatpak install flathub net.epson.epsonscan2
```

## Manifest

[drivers.toml](drivers.toml) is the machine-readable list. Each entry has a
name, vendor, bus, Debian packages, optional local `.deb`s and/or a Flatpak.
Printer entries may also have `ppd`, `queue`, `usb_match` and
`ippusb_blacklist` so `install.sh` can configure the USB queue; entries with
`script` run a local installer script (used by `escp-utility`).

## Troubleshooting

### Epson prints garbage or unreadable text over USB

Cause: the queue was created with the driverless PWG-Raster PPD
(`-m everywhere` / `-m driverless:...`). Those Epson models accept ESC/P-R
over USB, not raw PWG-Raster, so they print control data as garbage and the
job can stay stuck in "Processing page 1".

Fix: use the ESC/P-R driver with the compatible PPD as shown above (or rerun
`./install.sh epson-l1250` / `./install.sh epson-l6190`). Verify the queue is
using ESC/P-R:

```bash
grep -E '^\*(ModelName|NickName|cupsFilter)' /etc/cups/ppd/Epson_L1250.ppd
# cupsFilter should include: epson-escpr-wrapper
lpstat -p -d
```

For the L6190, also confirm `lpinfo -v` shows `usb://EPSON/L6190...` rather
than an `ipp://...(USB)` URI; if it shows IPP-over-USB, apply the `ipp-usb`
blacklist quirk above and restart `ipp-usb`.

### AIC8800 Wi-Fi dongle missing after a kernel update

Symptom: the dongle is still on the USB bus (`lsusb` shows
`a69c:8800 aicsemi AIC Wlan`) but there is no `wlan0` interface and
NetworkManager shows no Wi-Fi device.

Cause: the kernel was updated and DKMS could not rebuild the AIC8800 module
because the kernel headers for the new kernel were not installed.

Quick fix:

```bash
./fix-aic8800.sh
```

Or run the steps manually:

```bash
sudo apt install linux-headers-$(uname -r)
sudo dkms autoinstall -k $(uname -r)
sudo modprobe aic8800_fdrv
sudo rfkill unblock wifi
nmcli radio wifi on
```

Check the result:

```bash
dkms status                    # aic8800 ... installed for the running kernel
ip -brief link                 # wlan0 should appear
nmcli device status
```

If `dkms status` has no entry for the running kernel, the module was not
rebuilt - check that `linux-headers-$(uname -r)` is installed.

To prevent this on future kernel updates, install the headers meta package:

```bash
sudo apt install linux-headers-amd64
```

## Notes

- Most modern network printers work with **driverless IPP** (AirPrint) and
  need no vendor driver; CUPS finds them automatically. Prefer USB + ESC/P-R
  for the Epson L1250/L6190 models above.
- USB printers usually need a vendor PPD package: `printer-driver-escpr`
  (Epson), `hplip` (HP), `printer-driver-brlaser` (Brother), …
- The printer/Wi-Fi stack is intentionally **not** in the base ISO; it installs
  on demand (CUPS + Epson driver ≈ 15-20 MB, AIC8800 ≈ 30-45 MB compressed).

## License

MIT

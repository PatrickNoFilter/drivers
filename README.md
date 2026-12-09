# OU Drivers

Curated driver manifest for **OU Linux** - printers, scanners and Wi-Fi
dongles - so hardware can be set up without hunting for vendor downloads.

## Printers and scanners detected on the development machine

| Device | Connection | Driver |
|---|---|---|
| Epson L1250 Series | USB | `printer-driver-escpr` |
| Epson L6190 Series | network / USB IPP | `printer-driver-escpr` or driverless IPP |
| Epson Scan 2 (scanner) | Flatpak | `net.epson.epsonscan2` |

## Wi-Fi dongles

| Device | Connection | Driver |
|---|---|---|
| AIC8800 (Wi-Fi/Bluetooth) | PCIe / SDIO / USB | `aic8800-*-dkms` + firmware |

The AIC8800 `.deb`s are kept in [debs/](debs/) so the driver can be installed
offline. They need `dkms` and matching kernel headers.

## Usage

```bash
./install.sh --list
./install.sh cups                       # CUPS + printer UI + Epson ESC/P-R
./install.sh epson-l1250                # one printer
./install.sh aic8800                   # AIC8800 firmware + all DKMS variants
```

Manually:

```bash
sudo apt install cups printer-driver-escpr system-config-printer
sudo systemctl enable --now cups
system-config-printer
```

Scanner:

```bash
flatpak install flathub net.epson.epsonscan2
```

## Manifest

[drivers.toml](drivers.toml) is the machine-readable list. Each entry has a
name, vendor, bus, Debian packages, optional local `.deb`s and/or a Flatpak.
Add new hardware there - no script changes needed.

## Troubleshooting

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
  need no vendor driver; CUPS finds them automatically.
- USB printers usually need a vendor PPD package: `printer-driver-escpr`
  (Epson), `hplip` (HP), `printer-driver-brlaser` (Brother), …
- The printer/Wi-Fi stack is intentionally **not** in the base ISO; it installs
  on demand (CUPS + Epson driver ≈ 15-20 MB, AIC8800 ≈ 30-45 MB compressed).

## License

MIT

# OU Printer Drivers

Curated printer/scanner driver manifest for **OU Linux**, so printers can be
set up without hunting for vendors' download pages.

Detected on the development machine:

| Printer | Connection | Driver |
|---|---|---|
| Epson L1250 Series | USB | `printer-driver-escpr` |
| Epson L6190 Series | network / USB IPP | `printer-driver-escpr` or driverless IPP |
| Epson Scan 2 (scanner) | Flatpak | `net.epson.epsonscan2` |

## Quick install

```bash
./install.sh cups                 # CUPS + printer config UI + Epson ESC/P-R
./install.sh epson-l1250          # one printer
./install.sh epson-l6190
./install.sh --list               # everything in drivers.toml
```

or manually:

```bash
sudo apt install cups printer-driver-escpr system-config-printer
sudo systemctl enable --now cups
system-config-printer             # add the printer
```

Scanning with the Epson flatpak:

```bash
flatpak install flathub net.epson.epsonscan2
```

## Manifest

[drivers.toml](drivers.toml) is the machine-readable list. Each entry has the
vendor, connection, distro packages, optional Flatpak and notes. Add new
printers there - no script changes needed.

## Notes

- Most modern network printers work with **driverless IPP** (AirPrint) and
  need no vendor driver at all; CUPS finds them automatically.
- USB models usually need the vendor PPD package (`printer-driver-escpr` for
  Epson, `hplip` for HP, `printer-driver-brlaser` for Brother, …).
- The printer stack is intentionally **not** in the base ISO; it installs on
  demand (CUPS + drivers is roughly 15-20 MB).

## License

MIT

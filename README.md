# Ubuntu Touch 24.04 for the Lenovo Tab M10 FHD Plus (TB-X606F)

A port of [Ubuntu Touch](https://ubuntu-touch.io) 24.04 (Halium 9) to the
**Wi-Fi model TB-X606F**. It runs on the tablet's **stock Android 10
bootloader**, so there's no firmware downgrade. It **replaces Android**.

Every push to `main` builds the images on GitHub Actions and publishes them under
[Releases](../../releases). The newest 10 builds are kept.

> ⚠️ **Installing erases everything on the tablet** (Android and all your
> data). You need an unlocked bootloader. You do this at your own risk.

## Status

Tested on one TB-X606F:

| Works | Not tested yet | Known issues |
|---|---|---|
| Display, GPU (PowerVR), touch | Front camera, video recording | Bluetooth uses a placeholder address |
| Wi-Fi | GPS, light/proximity sensors | Deepest SoC sleep states (SODI3) not seen yet (tested only on USB power) |
| Sound (speakers; volume in software) | Headphone jack | Over-the-air updates are not set up |
| Accelerometer (screen rotation) | Battery life in suspend | |
| Rear camera (preview, photo) | | |
| Restart | | |
| Waydroid (Android 13 apps) | | |

## What you need

1. A **TB-X606F** (the Wi-Fi model; the LTE model TB-X606X is untested).
2. An **unlocked bootloader** (see [Unlocking](#unlocking-the-bootloader)).
3. `fastboot` from the Android
   [SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools).
4. Lenovo's **Android 9 firmware** for the TB-X606F, version `S100015_191127`.
   Ubuntu Touch uses its `vendor` partition (graphics and camera drivers that
   match the kernel). The file is
   `Lenovo_Tab_M10_TB-X606F_MT6765_S100015_191127.zip` (1.84 GB, SHA-256
   `3100bc65d518e64eea1d43b224e10b721af4ac2f22feec630a3f3783bec15e07`). It is
   Lenovo's, so this repository can't distribute it. Check the SHA-256 of
   whatever copy you find. Only two files from it are used, `vendor.img` and
   `vbmeta.img`; the Android 10 bootloader stays.
5. From the [latest release](../../releases/latest): `halium-boot.img` and
   `ubuntu-userdata.img.xz`.

## Install

1. **Unpack the downloads.**
   - Firmware zip: extract `Firmware/vendor.img` and `Firmware/vbmeta.img`.
   - `ubuntu-userdata.img.xz`: decompress it to `ubuntu-userdata.img`, about
     3 GB (Windows: [7-Zip](https://www.7-zip.org); Linux:
     `xz -d ubuntu-userdata.img.xz`).
   - Check it against `SHA256SUMS` from the release.
2. **Put the tablet in fastboot mode.**
   - From Android with USB debugging on: `adb reboot bootloader`.
   - Check with `fastboot devices`.
3. **Flash**, from the folder with the files:
   ```
   fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
   fastboot flash vendor vendor.img
   fastboot flash boot halium-boot.img
   fastboot flash userdata ubuntu-userdata.img
   fastboot reboot
   ```
   `userdata` takes about 4 minutes.
4. **First start** takes about a minute: the data partition is grown to its
   full size (about 53 GB). Then the welcome wizard asks for language, Wi-Fi and
   a passcode.

The `recovery` partition is not touched.

## Android apps (Waydroid)

Waydroid is preinstalled. Set it up once, with Wi-Fi on (it downloads about
1 GB):

```
sudo waydroid init
```

Then tap **Waydroid** in the app drawer (or run `waydroid show-full-ui` in the
terminal). After each restart of the tablet, Android needs about **20–30
seconds** to start, and the screen shows nothing meanwhile, so tap once and
wait. Android apps you install (`waydroid app install file.apk`, or through an
app store such as [F-Droid](https://f-droid.org)) open inside that window.

Fixes for this port are applied automatically: the Codec2 buffer allocator
(see `rootfs-overlay/usr/libexec/tbx606/waydroid-fix`) and Android's time zone,
which follows Ubuntu's.

**OpenStore apps built for Ubuntu Touch 20.04** that bring their own native
code may not start on 24.04, because they link against 20.04 library versions
(for example *Tux Racer* needs `libtiff.so.5`, `libwebp.so.6`,
`libfluidsynth.so.2` and `libFLAC.so.8`). That affects every 24.04 device, not
just this port. The app's author has to rebuild it for 24.04.

## Updating

Flash `boot` and `userdata` from a newer release, as in step 3. **`userdata`
resets the tablet**, so back up what you need first (for example to a microSD
card). If a release changes only the kernel, flashing `boot` alone keeps your
data.

## Going back to Android

**Not tested with this port.** The install leaves the `system` partition (stock
Android 10) alone, so two ways should work:

- Lenovo's Rescue and Smart Assistant (LMSA) "Rescue" reflashes the complete
  stock firmware.
- Flash `boot.img`, `vendor.img` and `vbmeta.img` from the stock Android 10
  firmware with `fastboot`, then wipe data with `fastboot -w`.

## Unlocking the bootloader

This is the standard MediaTek/Lenovo procedure (not repeated on the test tablet,
which was already unlocked). It **erases the tablet**:

1. In Android: *Settings → About tablet*, tap *Build number* 7 times; then
   *Developer options → OEM unlocking* on, *USB debugging* on.
2. `adb reboot bootloader`, then `fastboot flashing unlock`, and confirm on
   the tablet with **Volume Up**.

## Building

The images build on Ubuntu 22.04 (that's what CI uses). The rootfs and userdata
steps need root, for loop mounts.

```
sudo apt install bc bison flex libssl-dev libtinfo5 device-tree-compiler mkbootimg \
    cpio android-sdk-libsparse-utils e2fsprogs xz-utils python3 curl
scripts/fetch-inputs.sh            # pinned inputs, verified by SHA-256
scripts/build-kernel.sh            # kernel + device tree
scripts/build-boot.sh              # build/out/halium-boot.img
sudo scripts/build-rootfs.sh       # build/rootfs.img
sudo scripts/build-userdata.sh     # build/out/ubuntu-userdata.img
```

Set `WORK=/path` for a different build directory (about 20 GB).

**Inputs.** All inputs (kernel source, port overlay, UBports rootfs, Halium
system image, initrd, toolchain) are pinned in
[`scripts/inputs.lock`](scripts/inputs.lock). They are mirrored in the
[`inputs-v1`](../../releases/tag/inputs-v1) release, because the upstream links
point at "latest" builds.

**Debug images.** `DEBUG=1 sudo -E scripts/build-rootfs.sh` and
`SSH_PUBKEY=key.pub sudo -E scripts/build-userdata.sh` add SSH with your key,
passwordless sudo and open adb. Use them only on your own bench.

[`docs/porting-notes.md`](docs/porting-notes.md) explains the kernel config, the
device tree change and the root filesystem fixes.

## Repository layout

| Path | Content |
|---|---|
| `kernel/` | Config fragment and patches on top of the X606 Halium kernel |
| `dtb/` | Stock Android 10 device tree and the Android 9 tree it borrows from |
| `ramdisk-overlay/` | Added to the Halium initrd (USB debug shell on boot failure) |
| `rootfs-overlay/` | Added to the Ubuntu Touch root filesystem |
| `scripts/` | Build scripts, pinned inputs |
| `tools/` | Bench helpers for debug images ([tools/README.md](tools/README.md)) |
| `.github/workflows/build.yml` | CI: build on every push, release on `main` |

## Credits

- The [lenovo-x606](https://gitlab.com/yassinrezai71/lenovo-x606) UBports port
  and [kernel](https://gitlab.com/yassinrezai71/kernel-lenovo-x606) by
  yassinrezai71. This port's device overlay and kernel come from there.
- [UBports](https://ubports.com) for Ubuntu Touch, and
  [Halium](https://halium.org) for the initrd and system image.
- Lenovo for the kernel source release.

## License

Scripts and patches: GPL-2.0 (see [LICENSE](LICENSE)), like the kernel.
Upstream components keep their own licenses.

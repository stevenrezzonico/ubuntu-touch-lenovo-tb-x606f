# Porting notes

Why this port looks the way it does. Read this before changing the kernel, the
device tree or the boot image.

## Starting point

- **Device:** Lenovo Tab M10 FHD Plus, Wi-Fi model TB-X606F, MediaTek Helio P22
  (MT6765), 4 GB RAM, eMMC, no A/B slots, no dynamic partitions.
- **Firmware:** the tablet runs Lenovo's **Android 10** firmware: preloader, LK,
  ATF, TEE, SSPM and SCP. Lenovo's kernel source and the existing UBports port
  ([lenovo-x606](https://gitlab.com/yassinrezai71/lenovo-x606), Halium 9) are
  **Android 9**. The usual community advice is to downgrade the firmware first,
  which has bricked some units. This port keeps the Android 10 bootloader chain
  and makes the Android 9 kernel run on it.
- **Userspace:** Ubuntu Touch 24.04 (UBports rootfs), Halium 9 system image,
  and Lenovo's Android 9 `vendor` partition. The PowerVR GPU driver in `vendor`
  must match the kernel's DDK: A9 vendor = DDK 1.10@5130912 like the kernel;
  the A10 vendor ships 1.11, which does not work with this kernel.

## Kernel on the Android 10 firmware

Source: `yassinrezai71/kernel-lenovo-x606` (Lenovo A9 tree 4.9.117 with the
Halium/AppArmor changes), branch `focal-update`, pinned in `scripts/inputs.lock`.
Config: `achilles6_row_wifi_defconfig` plus `kernel/ut.fragment`:

| Change | Why |
|---|---|
| Microtrust TEE, TEE-GP, secure memory off | A10 runs TEE 300, the A9 driver speaks 280. Nothing in Ubuntu Touch needs it. |
| RAM console as the A10 kernel (DRAM 0x47C80000, no SRAM, MRDUMP off) | Otherwise an SError in `mrdump_mini_init` / a NULL dereference in `aee_rr_rec_fiq_cache_step_pa` early in boot. |
| FPSGO, dynamic FPS off | Crash at boot on the A10 firmware. |
| BT CVSD off | Crash at boot. |
| CPU idle: kernel patch 0002, `tbx606-mcdi.service` | MediaTek's idle code wrote a RAM-console "footprint" through a NULL pointer (this firmware has no footprint area), so bring-up used `cpuidle.off=1`. Patch 0002 guards the writes and boots with MCDI off; the service turns it on after boot. |
| `SCHEDSTATS`, `DEBUG_INFO` off | Android's `atrace.rc` switched scheduler statistics on at every boot; debug info only slowed the build. |

Toolchain: AOSP clang-4691093 (clang 6.0.2) and aarch64 gcc 4.9, tag
`android-9.0.0_r1`. These are byte-identical to the binaries in Lenovo's
kernel source release.

## Device tree

The kernel gets the **stock Android 10 DTB** (`dtb/stock-a10.dtb`, from the
stock `boot` image) with one change, made by `scripts/make-dtb.py`:

- **GCE mailboxes:** the A10 tree routes CMDQ threads 8–10 through the secure
  mailbox (`gce_mbox_svp`), which the A9 kernel cannot serve. The camera's MDP
  post-processing then fails with `mbox client not ready for thread:8`: green
  preview, and the camera app crashes on capture. The `mboxes` property is taken
  from the Android 9 tree (`dtb/a9-base.dts`).

LK applies the `dtbo` partition (A10 overlay) on top as usual.

## Boot image

`halium-boot.img` uses header v2, base 0x40000000, kernel offset 0x80000,
ramdisk offset 0x11b00000, tags/dtb offset 0x07880000. The kernel is `Image.gz`
with the DTB appended, and the same DTB also goes in the dtb section. The
ramdisk is the Halium initrd plus `ramdisk-overlay/`: a panic handler that brings
up USB networking as 1D6B:0104 (Windows binds 18D1:D001 to an ADB driver
instead of RNDIS) and opens a telnet shell on 192.168.2.15.

**userdata mount options:** the Halium initrd mounts userdata
`discard,data=journal` (`scripts/halium`, a 2014 workaround for LP #1387214), so
every write went to the eMMC twice. `build-boot.sh` patches that line to
`noatime` (ext4's default `data=ordered`) and drops online discard;
`fstrim.timer` (enabled in the rootfs) trims weekly. Sequential writes went from
~80 to ~230 MB/s. The I/O scheduler stays `cfq`: `deadline` was no faster for
single writers and slower for reads during a large write.

`fastboot boot` does not work on this LK: it passes a garbage ramdisk address.
Test kernels have to be flashed **with `fastboot flash boot`**. After a normal
boot, LK leaves the eMMC's `boot` area write-protected. A `dd` from the running
system then "succeeds" but writes nothing: the kernel log shows `msdc0 ... write
protection violation`, and a read-back gives the old image. In recovery mode the
partition is writable.

## Sensors (SCP)

All sensors (accelerometer, light, proximity) sit behind the SCP sensor hub,
which LK loads. In **recovery** boot mode LK does not load it. During bring-up
this port booted from the `recovery` partition, so kernel patch 0001 loads the
SCP firmware itself in that case: it powers up the SCP SRAM, places loader and
firmware at 0x9f900000 and sets EMI MPU region 26. In a normal boot the patch
does nothing. To boot from `recovery` again, build the DTB with
`make-dtb.py --recovery`. That variant reserves the SCP block, and the firmware
has to go into the ramdisk: `tools/scp-extract.py` takes it from a dump of the
`scp1` partition.

**Pitfall:** do not reserve 0x9f900000 in the DT for a normal boot. LK reserves
it itself, finds the conflict in `reserved_memory_conflict_check` and halts in
`while (1)`. The watchdog then resets the tablet, which gives a boot loop
without any kernel log; LK's own log in the `expdb` partition shows it.

## Performance

Measured on the tablet (2026-11-27):

- **CPU deep idle (MCDI):** per-core and per-cluster power-down work. The kernel
  boots with MCDI off (kernel patch 0002) and `tbx606-mcdi.service` enables it
  once the system is up, so a problem can't stop the tablet from booting
  (`sudo systemctl mask tbx606-mcdi.service` keeps it off). 10 minutes of bursty
  load on all cores plus Waydroid: stable. Idle CPU temperature with the screen
  off: 28.2 → 26.8 °C. The system-wide states (SODI, SODI3, deep idle) stayed
  blocked (`BY_SSR`) while USB was connected; not tested on battery yet.
- **Storage:** see "userdata mount options" above (~3× faster writes).
- **Idle load with the screen off:** about 0.2 % CPU; sensors, the display HAL
  and the display interrupts stop.
- **Services:** `nfcd` (no NFC chip) and the MMS service `nuntium` (no modem) are
  masked. `ofono` stays, Lomiri's indicators use it.
- **Not changed, measured:** the I/O scheduler (`cfq` beat `deadline` for reads
  under write load); the MediaTek USB CPU boost (`cpu_ctrl` kicker 6), which only
  runs while USB data moves; the bootloader's 7.6 s, the same as stock Android.
- **CI:** `ccache` for the kernel, no `DEBUG_INFO`, and `xz -3` for the userdata
  image (2.2× faster than `-6`, ~12 % bigger).

## Root filesystem fixes (`rootfs-overlay/`, `scripts/build-rootfs.sh`)

- **`UC_SHAPE_MIPMAPS=1`** (`/etc/profile.d/devicehacks.sh`): without it, a thin
  vertical line runs through icons and sliders (PowerVR).
- **Software volume:** PulseAudio `module-droid-card ... hw_volume=false`. The
  MTK audio HAL ignores the stream volume, so everything played at full volume.
- **Audio policy:** `audio_policy_configuration.xml` with includes that exist in
  the A9 vendor partition. Without it PulseAudio aborts in `pa_atoi` (20.04) or
  with "Failed to parse any configuration" (24.04).
- **MediaTek PQ service disabled,** as in the Redmi 9C port. With it running,
  camera post-processing fails.
- **Microtrust TEE services disabled** (`halium-overlay/vendor/etc/init/microtrust.rc`
  and `android.hardware.keymaster@3.0-service.rc`). The kernel has no TEE
  driver, so `teei_daemon` retried opening `/dev/tz_vfs` in a busy loop: one
  core at 100 %, ~38000 log lines/s keeping `logd` at 50 %, and the keymaster
  HAL in a restart loop. The overrides replace the vendor files with
  `disabled` stubs.
- **Stock `vndservicemanager`:** the lenovo-x606 port overlay ships its own
  `/vendor/bin/vndservicemanager` (via `halium-overlay`). It is linked against a
  newer libbinder (`BnServiceManager::onTransact`) than UBports' Halium 9 system
  image, so it failed to link and restarted every 5 s. `build-rootfs.sh` leaves
  it out; the A9 vendor's own binary works.
- **`channel.ini` with `build_number`:** otherwise `apparmor.service` fails its
  pre-start check and no AppArmor profile is loaded.

## Debugging

- **Boot loops with no kernel log:** read LK's and ATF's log from the `expdb`
  partition. ATF prints the watchdog PC, and an address in 0x48xxxxxx is inside
  LK.
- **Kernel crashes:** `/proc/last_kmsg` after a warm reset. A forced power-off
  (long press) clears it.
- **Initrd failures:** the panic handler gives a telnet shell over USB
  networking (`tools/tn.sh`).
- **Debug images** (`DEBUG=1 scripts/build-rootfs.sh`, `SSH_PUBKEY=... scripts/build-userdata.sh`)
  enable SSH with a key, passwordless sudo and adb without authorisation.
  Use them only on your own bench.

## Waydroid

- **Kernel** (`kernel/ut.fragment`): three more binder devices
  (`anbox-binder`, `anbox-hwbinder`, `anbox-vndbinder`; the Halium container
  uses the stock three), `CONFIG_VETH`, and the iptables `CHECKSUM` target. Without
  the last one, `waydroid-net.sh` fails ("Extension CHECKSUM revision 0 not
  supported") and the session never starts.
- **Codec2 allocator:** with Waydroid's LineageOS 20 image, `system_server` and
  SystemUI crash in `MediaCodec::queueCSDInputBuffer` (memcpy) as soon as the UI
  sounds are decoded (`c2.android.vorbis.decoder`, input pool allocator 16 = ION).
  The legacy MediaTek ION of this 4.9 kernel doesn't work for it, so Android
  restarts forever with a black window. Setting `debug.stagefright.c2-poolmask =
  983040` (0xF0000, adds BLOB) in `waydroid.cfg` makes the linear pool use
  ashmem. `tbx606-waydroid-fix.path` applies it automatically after
  `waydroid init`.
- **Time zone:** Android in Waydroid ran on GMT. `waydroid-fix` puts
  `persist.sys.timezone` (from `/etc/localtime`) into `waydroid.cfg` for the
  first boot. After that Android's own persisted value wins, so
  `tbx606-waydroid-tz.service` (wanted by `waydroid-container.service`) waits
  for `sys.boot_completed` and runs `cmd alarm set-timezone`.

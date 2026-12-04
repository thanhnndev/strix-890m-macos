# Install, check, undo and build the 890M stack

This guide covers the Radeon 890M stack that runs on the ASUS ROG Zephyrus G14 **GA403WM** with macOS 26 Tahoe
(Darwin 25.6, build `25G332`). The [README](../README.md#the-stack) lists the pieces and the versions that run today.

State of this guide, 2026-12-04: the steps below are the ones that built the working machine, in order, with the
scripts that did each step. **A complete install from zero on a second machine has not been done.** The last
fresh-install trial was on 2026-11-07, before several pieces below existed. Read
[What a stranger hits today](#what-a-stranger-hits-today) before you start.

- [What a stranger hits today](#what-a-stranger-hits-today)
- [Other GPUs](#other-gpus)
- [Prerequisites](#prerequisites)
- [Install on macOS](#install-on-macos)
- [NVIDIA 3.1 under the 890M stack](#nvidia-31-under-the-890m-stack)
- [The Linux fallback](#the-linux-fallback)
- [Check that it works](#check-that-it-works)
- [Undo](#undo)
- [Build from source](#build-from-source)
- [Known issues](#known-issues)
- [Where to ask](#where-to-ask)

## What a stranger hits today

These are true for anyone who is not on the GA403WM that the scripts were written on:

1. **There is no installer and no ready-made kext here.** The driver binaries (`NMXGPU`, `NMXAccel`, `NMXAGDC`, the Metal
   plugin and the translator) are under NullMoth's PolyForm Noncommercial licence and are **not attached** to the
   releases of this repository yet. You build them from the fork (see [Build from source](#build-from-source)).
2. **The scripts expect the GA403WM's NVIDIA driver.** `macos-install-step130.sh`, `macos-install-nmxaccel-gate.sh`
   and `auxguard.sh` relink the kernel collection with a fixed list that includes `NVRM`, `NVAccel`, `NVRMFB`,
   `NVRMAGDC` and `StrixS0ix`. On a machine without an RTX those kexts are missing and the relink check fails. You
   have to edit the kext list (`KX=` in `auxguard.sh`, the lists in the two install scripts) first.
3. **The scripts expect a NullMoth install underneath.** They add to `/Library/NullMoth` and `/Library/GPUBundles`
   from NullMoth's package (the NVIDIA package on the GA403WM: 2.7.1 first, 3.1 since 2026-12-04). They do not create
   that layout from nothing.
4. **The VBIOS is per machine.** `StrixVFCT` carries your own laptop's ACPI `VFCT` table. Never use someone else's.
5. **Some steps only exist as Linux scripts.** `NMXAGDC` has no macOS install script; it was installed from Linux
   with `linux-install-nmxagdc.sh`.
6. **The plugin and translator build scripts use a fixed build folder** on the owner's machine. You will need to
   adjust the paths.
7. **One macOS build.** Everything was tested on `25G332`. Kernel symbol checks are written for Darwin 25.x, but no
   other build has run this stack.

If any of these stops you, use NullMoth's own AMD build instead (next section), and open an issue with what you hit.

## Other GPUs

NullMoth publishes its own AMD/Intel build as a signed binary test build (2.7.2 at the time of writing) at
[nullmothsystems.com](https://nullmothsystems.com). It is made for more than one machine. **Start there if your laptop
is not a GA403WM.**

What would differ if you tried this stack on another AMD laptop:

| GPU | Chip | What differs |
|---|---|---|
| Radeon 890M on another laptop | Strix Point, gfx1150 | Same GPU. Your own `VFCT` (VBIOS), your own OpenCore EFI, ACPI and display panel. No `StrixS0ix` (it is written for the GA403WM's ACPI). |
| Radeon 880M | Strix Point, gfx1150 | Same die with fewer compute units. Same firmware. Untested. |
| Radeon 860M / 840M / 820M (Ryzen AI 7 350, Ryzen AI 5 340 and others) | Krackan Point, gfx1152 | Different firmware set (GC 11.5.2, PSP 14.0.4, SDMA 6.1.2, VCN 4.0.6), which is not in `/Library/NullMoth/firmware/amdgpu` here. The amdgpu source knows the chip, but `NMXAccel`'s display timing uses fixed DCN 3.5 offsets checked only on the 890M. Untested. |
| Radeon 8060S / 8050S | Strix Halo, gfx1151 | Different firmware and a much larger GPU. Untested. |

`NMXGPU` attaches to any AMD display-class PCI device when the boot-arg `nmxamd=1` is set, so a wrong firmware set
shows up as a failed GPU init at boot, not as a refusal to load.

## Prerequisites

- An ASUS ROG Zephyrus G14 GA403WM (see above for others).
- macOS 26 Tahoe on OpenCore 1.0.9, from the hub's EFI: AMD kernel patches, the Zen 5 FSB patch, and
  `Kernel/Block` for `com.apple.iokit.IONDRVSupport`. The hub's [install guide](https://github.com/thanhnndev/ga403wm-hackintosh/blob/main/docs/INSTALL.md)
  builds the EFI.
- In `config.plist`:
  - `csr-active-config` = `0x0A43` (SIP partly off, including unauthenticated root), and authenticated root disabled
    (`csrutil authenticated-root disable` from Recovery).
  - `boot-args` contain `nmxamd=1 amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0`. The hardware
    colour pipeline and the hardware cursor use `nmxhwcolor=1 nmxhwcur=1` (optional).
  - No `DeviceProperties` entry that hides the 890M (`class-code` = `FFFFFFFF` or `disable-gpu`). Older EFIs from this
    project had one; it must go.
- A NullMoth install (see [What a stranger hits today](#what-a-stranger-hits-today), item 3).
- The Xcode Command Line Tools, for the builds and for `kccheck`.
- A second way to boot: a USB stick with a known-good EFI, and a Linux install that can write the macOS data volume
  (see [The Linux fallback](#the-linux-fallback)).
- Your own VBIOS: from Linux, `sudo cat /sys/firmware/acpi/tables/VFCT > VFCT.bin`. Keep it private.

## Install on macOS

The scripts are in the hub, [thanhnndev/ga403wm-hackintosh](https://github.com/thanhnndev/ga403wm-hackintosh), under
`scripts/` unless another path is given. Every one of them runs as root, prints what it does, makes a backup, and has
`--undo`. Read a script before you run it. `<esp>` is the mount point of the EFI partition that OpenCore boots from.

Do the steps in this order. Reboot only where it says so.

1. **Firmware and the first NMXGPU boot.**
   `sudo scripts/macos-nmxgpu-890m-test.sh <firmware-dir> <esp>`.
   `<firmware-dir>` holds `amdgpu/*.bin` and `LICENSES/LICENSE.amdgpu` from linux-firmware `afabaf773c4c`, checked
   against NullMoth's manifest. The files go to `/Library/NullMoth/firmware/amdgpu` (16 files for the 890M:
   `gc_11_5_0_*`, `psp_14_0_0_*`, `sdma_6_1_0`, `dcn_3_5*_dmcub`, `vcn_4_0_5`, `vpe_6_1_0`, `isp_4_1_1`,
   `umsch_mm_4_0_0`). The script also sets the boot-args, installs the kexts it is given and relinks the auxiliary
   kernel collection (AuxKC).
2. **Your VBIOS.** `scripts/macos-strixvfct-install.sh VFCT.bin <esp>` builds a codeless `StrixVFCT.kext` from your
   dump and adds it to OpenCore. Without it, amdgpu stops with "Unable to locate a BIOS ROM". The kext is built under
   `build/` and must never be committed or shared.
3. **NMXGPU (the kernel driver).** Build it (see [Build from source](#build-from-source)), then
   `sudo scripts/macos-install-step130.sh <out>/NMXGPU.kext`. It installs the kext, removes two NullMoth NVIDIA-display
   helper daemons that do nothing for the 890M, and relinks and checks the AuxKC.
4. **NMXAccel (the display pipe for WindowServer).** `sudo scripts/macos-install-nmxaccel-gate.sh <NMXAccel.kext>`.
5. **NMXAGDC.** No macOS script yet. Copy the kext to `/Library/Extensions` (root:wheel, 755) and relink the AuxKC the
   way the scripts above do, or install it from Linux with `scripts/linux-install-nmxagdc.sh`.
6. **The Metal plugin, the translator, RADV and libdrm.**
   - `sudo scripts/macos-nvmtl-plugin-install.sh <NVMTLDriver>`
   - `sudo scripts/macos-nvmtl-translator-install.sh <libnvmtl_translate.dylib>`
   - `sudo scripts/macos-nvmtl-radv-install.sh <libvulkan_radeon.dylib>` (built from Mesa with the patches in
     `scripts/radv`)
   - `sudo scripts/macos-nvmtl-libdrm-minor-patch.sh`
7. **The allow list.** Copy `scripts/nvmtl-allow.txt` to `/Library/GPUBundles/nvmtl-allow.txt`. A line `*` gives Metal
   to every process; one process name per line gives it to that process only. Without a readable list, no app gets the
   890M.
8. **Boot helpers.**
   - `scripts/fresh-install/auxguard`: a boot-time LaunchDaemon that checks the AuxKC with `kccheck` and relinks it
     if macOS rebuilt it without the NMX kexts. Edit the kext list first on a machine without an RTX.
   - `scripts/ws-sandbox/ws-sandbox-dri.sh`: one-shot, adds a `/dev/dri` rule to WindowServer's sandbox on the
     system volume and blesses a new boot snapshot (as OpenCore Legacy Patcher does). Without it WindowServer cannot
     open the GPU and logs "Failed to create MetalDevice". It reboots once.
   - `scripts/nmx-flip/boot`: a LaunchDaemon that sets `NMXAccel`'s page-flip mode at boot.
9. **Safari WebGL (optional).** `scripts/macos-install-strixsbxmap.sh` builds `StrixSbxMap`, pins the code hashes of
   the installed plugin and RADV files, and stages it in OpenCore. Run `--refresh` after every plugin or RADV rebuild.
10. **Hardware video decode (optional).** `tools/890m/vcndec`: `build.sh`, then `sudo ./install.sh --system` (puts
    `VCNDec.bundle` on the system volume and blesses a snapshot; active from the next boot). Kill switch without
    reinstalling: `touch /Library/NullMoth/vcndec-off`.
11. **Reboot.** Then [check](#check-that-it-works).

`StrixS0ix` (sleep, and the FACP table that `NMXGPU` reads) is GA403WM-specific; on the GA403WM it is part of the
hub's EFI.

## NVIDIA 3.1 under the 890M stack

Only for laptops with an RTX, and today only for the GA403WM. NullMoth's NVIDIA driver 3.1 (NVIDIA RM `620.70.06`) runs
the RTX next to the 890M stack. NullMoth's own installer does not know about the 890M stack: it would put an old
RADV over ours and add kexts we do not use. The hub's `scripts/macos-install-nvidia-3.1.sh` therefore runs NullMoth's
installer and then puts the 890M pieces back.

**Never run NullMoth's `uninstall.sh`** on a machine with the 890M stack. It deletes our RADV, and the 890M then has
no Vulkan driver (no Metal, WindowServer on the CPU). To go back, use the script's `--undo`.

What the script does:

1. Checks the starting point: macOS 26, NullMoth 2.7.1 installed, `NMXGPU` out-58 and `NMXAccel` at their UUIDs, the
   plugin and translator it was written against, and the NullMoth 3.1 release tarball by SHA-256. On another layering
   these checks stop it; read them before you override any.
2. Runs NullMoth's preflight (`CHECK=1`), then saves everything it will touch to `/Library/NullMoth/nv31-<time>`.
3. Runs NullMoth's 3.1 installer.
4. Puts our layer back: the NVRM with the 890M wait (if given), the Metal plugin, translator, RADV, libdrm, Vulkan
   loader and `air-opt`, our `nvrm610.conf` lines and the allow list. Any kext that was not there before (such as
   `NMXAudio`) is moved out.
5. Relinks the auxiliary kernel collection itself, checks every kext in it by UUID, and checks again after 45 seconds.
   If any step fails, it restores the saved layering on its own.

Run it:

- First a dry run, as your user: `scripts/macos-install-nvidia-3.1.sh --dry-run --nvrm <NVRM.kext> --nvidia-run <file>`.
- `--nvrm <NVRM.kext>`: our 3.1 `NVRM` with the 890M wait, built from fork tag
  [`ga403wm-nvrm31-890m-wait-f3ab5c29`](https://github.com/thanhnndev/nvidia-macos-driver/tree/ga403wm-nvrm31-890m-wait-f3ab5c29).
  It waits for the 890M display driver before the RTX turns on its interrupts (on the GA403WM it waited 938 ms).
  The other choice is `--settle`: NullMoth's own `NVRM` with a timer (boot-arg `nvrmsettle=5000` or more) instead of
  the wait.
- `--nvidia-run <NVIDIA-Linux-x86_64-620.70.06.run>`: the NVIDIA GPU firmware comes out of this file, which you
  download from NVIDIA yourself; the script checks it against NullMoth's pin. Or pass `--allow-fw-download` to let
  NullMoth's installer download it (about 550 MB).
- Then the real run with the same options: `sudo scripts/macos-install-nvidia-3.1.sh ...`.
- Before the reboot, as your user: `scripts/macos-install-strixsbxmap.sh --refresh` (the plugin's code hashes are
  pinned).
- **Reboot with the GPU mode on Standard** (not Eco). In Eco the RTX is off, so the 3.1 driver never starts, yet
  NullMoth's boot guard counts that boot as good.

Undo: `sudo scripts/macos-install-nvidia-3.1.sh --undo` puts back the saved 2.7.1 layering from the newest
`/Library/NullMoth/nv31-*` folder (or name the folder), relinks and checks it. Reboot afterwards.

**Which GPU an app uses.** Every app runs on the 890M by default. To run one process on the RTX, start it with
`NVMTL_GPU=nvidia` in its environment, for example `open -n --env NVMTL_GPU=nvidia -a <App>` (`open` does not pass
your shell's variables on) or, for a command-line program, `NVMTL_GPU=nvidia ./program`. A process uses one GPU; it cannot see both. System Information lists both GPUs with
Metal.

## The Linux fallback

If macOS does not boot after a step, undo it from Linux. You need a Linux install that can write the macOS data
volume (an APFS driver with write support, run as root); `scripts/setup-linux-access.sh` in the hub sets up the
read-only mount. The hub's Linux scripts then put files back:

- `scripts/linux-install-nmxgpu.sh`, `linux-install-nmxaccel.sh`, `linux-install-nmxagdc.sh`, `linux-install-nvmtl.sh`,
  `linux-install-ws-sandbox.sh`, `linux-nvmtl-allowlist.sh`: install or restore a piece from Linux.
- OpenCore changes: every macOS script saves `config.plist` next to the original before it changes it (for example
  `EFI/OC/config.plist.pre-nmxgpu-890m`). Copy that file back over `EFI/OC/config.plist` from Linux.
- A kernel collection that will not boot: remove the new kext from `/Library/Extensions` and boot; macOS rebuilds the
  AuxKC without it.

Keep a USB stick with an EFI that does not set `nmxamd=1`; booting it skips the 890M driver entirely.

## Check that it works

`scripts/verify-igpu.sh` in this repository is read-only and needs no root. It prints:

- which NMX kexts are loaded, with their UUIDs (compare with [the stack table](../README.md#the-stack));
- `debug.nmxaccel_armed` (1 = NMXAccel drives the display) and the fence-table counters;
- the GPU that `system_profiler` reports (expect "AMD Radeon 890M" and Metal 3);
- the NVIDIA kexts and the NullMoth driver version, when they are installed;
- the firmware files present;
- WindowServer "Failed to create MetalDevice" lines in the last boot's log (expect none).

On the GA403WM, the hub also has `tools/890m/out31-verify.sh`, `scripts/macos-install-strixsbxmap.sh --status` and
`kccheck` (in `scripts/fresh-install/kccheck`).

## Undo

Each install script takes `--undo` and puts back the newest backup it made:

| Step | Undo |
|---|---|
| Firmware + first boot | `macos-nmxgpu-890m-test.sh --undo <esp>` |
| StrixVFCT | `macos-strixvfct-install.sh --undo <esp>` |
| NMXGPU | `macos-install-step130.sh --undo` |
| NMXAccel | `macos-install-nmxaccel-gate.sh --undo` |
| Plugin, translator, RADV, libdrm | each script's `--undo` |
| WindowServer sandbox rule | `scripts/ws-sandbox/ws-sandbox-dri-undo.sh` (boots the last sealed snapshot again) |
| StrixSbxMap | `macos-install-strixsbxmap.sh --undo` |
| NVIDIA 3.1 | `macos-install-nvidia-3.1.sh --undo` (back to 2.7.1). Never NullMoth's `uninstall.sh` |
| VCNDec | `touch /Library/NullMoth/vcndec-off` (off now), or `install.sh --undo` (read the script for the `--system` case) |

To turn the whole 890M driver off for one boot, remove `nmxamd=1` from the boot-args.

## Build from source

### NMXGPU

`NMXGPU` is the Linux amdgpu driver from FreeBSD's drm-kmod, built with NullMoth's LinuxKPI port for the macOS
kernel. The build takes about 2 to 4 minutes on the GA403WM.

Sources, pinned to what built out-58:

| Source | Where | Commit |
|---|---|---|
| The port (`xkpi`) | [thanhnndev/nvidia-macos-driver](https://github.com/thanhnndev/nvidia-macos-driver), tag [`ga403wm-890m-out58`](https://github.com/thanhnndev/nvidia-macos-driver/tree/ga403wm-890m-out58) (branch `claude/integ-out58`), folder `gpu-port/xkpi` | `f9dd05b6` |
| drm-kmod | [freebsd/drm-kmod](https://github.com/freebsd/drm-kmod) | `c16de0f9fa` |
| freebsd-src (LinuxKPI) | [freebsd/freebsd-src](https://github.com/freebsd/freebsd-src) | `9d82546ac2` |

Folder layout the build expects (`GPU_SRC` is any folder you choose):

```text
$GPU_SRC/xkpi              -> <fork clone>/gpu-port/xkpi   (symlink)
$GPU_SRC/drm-kmod          drm-kmod clone at c16de0f9fa
$GPU_SRC/kpi/drm-kmod      -> ../drm-kmod                  (symlink)
$GPU_SRC/kpi/freebsd-src   -> <freebsd-src clone at 9d82546ac2>
```

The build, as a script (the patch series changes the drm-kmod clone, so each build starts from its HEAD):

```bash
#!/bin/bash
# build.sh <out>: full NMXGPU build
set -uo pipefail
export GPU_SRC=${GPU_SRC:?set GPU_SRC} AMD_ONLY=1
cd "$GPU_SRC/xkpi" || exit 1
git -C "$GPU_SRC/drm-kmod" checkout -q -- . || exit 1
./all.sh 30 || { echo "all.sh FAILED"; exit 1; }      # patch series + 900 drm-kmod sources (GPL-only files excluded)
./rt.sh || { echo "rt.sh FAILED"; exit 1; }           # LinuxKPI runtime
./kext/build.sh "$1" || { echo "link FAILED"; exit 1; }  # link NMXGPU.kext into <out>
```

`AMD_ONLY=1` leaves the NVIDIA parts out. The result is `<out>/NMXGPU.kext`. Expect a different UUID from the one in the
table; compare behaviour, not the UUID.

### NMXAccel, NMXAGDC, the plugin and the translator

These are in the same fork, on the branches listed in [the stack table](../README.md#the-stack). Their build scripts
are in the fork next to the sources. The plugin and translator scripts use a fixed build folder; change it to yours.

### RADV

Mesa `bffd919` with NullMoth's macOS patch, then the patches in the hub's `scripts/radv`. `macos-nvmtl-radv-install.sh`
describes the patch order and the install names it sets.

### The BSD pieces

`StrixSbxMap`, `StrixS0ix`, `VCNDec`, `kccheck` and the scripts are in the hub, each with a `build.sh` or built by its
install script.

## Known issues

As of 2026-12-04 on the GA403WM:

- **System sleep** was last tested on 2026-11-07 (S0 idle, lid and power button wake passed). It has not been re-tested
  with the source-built driver. Display sleep works.
- **HDMI** is wired to the RTX 5060. It works only while the RTX is on; the 890M drives only the internal panel.
- **WindowServer CPU** is higher than on a real Mac under video load; work on it is ongoing in the plugin.
- **HDR, hardware video encode and GPU compute** (for example llama.cpp on Metal) are not verified. GPU compute gave
  wrong results in October.
- **Not every app is happy with the translated Metal.** If one crashes in the plugin or translator, remove it from the
  allow list and report it.
- **macOS updates** replace the sealed system and drop the WindowServer sandbox rule and `VCNDec`. Rerun those steps
  after an update, and do not update past the build this was tested on without a way back.

## Where to ask

Open an issue in [thanhnndev/strix-890m-macos](https://github.com/thanhnndev/strix-890m-macos/issues) with your laptop
model and GPU, `sw_vers` output, the output of `scripts/verify-igpu.sh`, and which step failed. Remove serial
numbers, MAC addresses and other personal data from logs before you post them.

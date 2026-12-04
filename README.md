# strix-890m-macos

[Tiếng Việt](README.vi.md)

**Start here for the AMD Radeon 890M (Strix Point iGPU) on macOS.** This repository is the front door to the iGPU
work of the [GA403WM Hackintosh](https://github.com/thanhnndev/ga403wm-hackintosh) project. It tells you which
driver runs, where each piece is built from, and how to install, check, undo and rebuild it.

> **Read this first.**
> - The stack runs on **one laptop**: ASUS ROG Zephyrus G14 **GA403WM** (Ryzen AI 9 HX 370, Radeon 890M `1002:150e`,
>   gfx1150), macOS 26 Tahoe (Darwin 25.6, build 25G332). No other GPU or laptop has been tested.
> - It is **not a drop-in kext.** It is a kernel driver (Linux amdgpu running in the macOS kernel), a Metal driver
>   that translates to Vulkan, a Vulkan driver, firmware, and a set of system changes. The install takes several
>   root steps and reboots, and today it assumes things only the GA403WM has (see
>   [What a stranger hits today](docs/INSTALL.md#what-a-stranger-hits-today)).
> - Almost all of the code was written by an AI (Claude) and tested by the owner on that laptop. A bug is a kernel
>   panic, a black screen or a hung login. Keep a way to boot without it.
> - It is built on [NullMoth Systems'](https://nullmothsystems.com) driver, under the PolyForm Noncommercial licence.
>   It is not affiliated with or reviewed by NullMoth, AMD or Apple.

## Which repository holds what

| You want | Go to |
|---|---|
| The install / check / undo / build guide | [docs/INSTALL.md](docs/INSTALL.md) (this repository) |
| The kernel driver source (`NMXGPU`, `NMXAccel`, `NMXAGDC`), the Metal plugin and the translator | [thanhnndev/nvidia-macos-driver](https://github.com/thanhnndev/nvidia-macos-driver), a fork of NullMoth's driver. The branches are listed in [the stack table](#the-stack) |
| The OpenCore EFI, the install scripts, `StrixSbxMap`, `StrixS0ix`, `VCNDec` and the rest of the machine | [thanhnndev/ga403wm-hackintosh](https://github.com/thanhnndev/ga403wm-hackintosh) |
| NullMoth's own AMD build (a signed binary test build) | [nullmothsystems.com](https://nullmothsystems.com) |
| History of the research (Step01 to Step72, the boot-display kexts) | [docs/](docs/) and [kexts/](kexts/) in this repository. This is the old research line. `StrixGOP`, `StrixAccel` and `StrixMetalGate` still load on the GA403WM but are switched off by boot-args (`-strixgopoff -strixaccoff -strixmetalgateoff`); none of them is needed by the stack |

**If your laptop is not a GA403WM** (another 890M or 880M laptop, or Krackan: 860M / 840M / 820M, Ryzen AI 5 340 / 7 350),
start with NullMoth's own AMD build. It is made for more than one machine; this stack is tuned for one. Read
[Other GPUs](docs/INSTALL.md#other-gpus) for what would differ.

## The stack

Live on the GA403WM since the boot of 2026-12-04 15:32 (release [`igpu-out58-nv31`](https://github.com/thanhnndev/strix-890m-macos/releases/tag/igpu-out58-nv31)):

| Piece | What it does | Built from | Build on the machine |
|---|---|---|---|
| `NMXGPU.kext` | Linux amdgpu (DCN 3.5 display, SMU 14, VCN 4.0.5) on FreeBSD's LinuxKPI, inside the macOS kernel: display, brightness, `/dev/dri`, video engine | fork tag [`ga403wm-890m-out58`](https://github.com/thanhnndev/nvidia-macos-driver/tree/ga403wm-890m-out58) (branch `claude/integ-out58`, `f9dd05b6`) | out-58, UUID `03C5CA1F` |
| `NMXAccel.kext` | IOAccelerator under WindowServer: display pipe, page flips, fence table | fork tag [`ga403wm-890m-nmxaccel-e836fbeb`](https://github.com/thanhnndev/nvidia-macos-driver/tree/ga403wm-890m-nmxaccel-e836fbeb) (branch `claude/nmx-fence-table`) | UUID `724E18BD` |
| `NMXAGDC.kext` | AGDC service so macOS sees an AMD display pipe (hardware colour answers) | fork branch `claude/integ-out51` at `8c3ad77f` | UUID `9182A055` |
| Metal plugin (`NVMTLDriver`) | Metal driver for WindowServer and apps, on top of Vulkan | fork tag [`ga403wm-890m-plugin-a5995a03`](https://github.com/thanhnndev/nvidia-macos-driver/tree/ga403wm-890m-plugin-a5995a03) (branch `claude/xlate-cap`) | UUID `501D526A` |
| Translator (`libnvmtl_translate.dylib`) | Metal shaders (AIR) to SPIR-V | fork tag [`ga403wm-890m-translator-82626a1f`](https://github.com/thanhnndev/nvidia-macos-driver/tree/ga403wm-890m-translator-82626a1f) (branch `claude/xlate-stack`: ours `1bf24f36` + NullMoth `a8b69635`, `ce9fe2a8`, `2460aaa7`) | UUID `75591F95` |
| RADV (`libvulkan_radeon.dylib`) | Mesa's Vulkan driver for gfx1150, with video decode | Mesa `bffd919` + NullMoth's macOS patch + patches in the hub's `scripts/radv` | |
| amdgpu firmware | GC 11.5.0, PSP 14.0.0, SDMA 6.1.0, DCN 3.5, VCN 4.0.5 and others | linux-firmware `afabaf773c4c` | read from `/Library/NullMoth/firmware/amdgpu` |
| `StrixSbxMap.kext` | lets Safari's WebKit GPU process map the driver files (WebGL in Safari) | hub `kexts/StrixSbxMap` | rebuilt on each machine (`--refresh`) |
| `StrixS0ix.kext` | Modern Standby sleep; publishes the FACP table NMXGPU reads | hub `kexts/StrixS0ix` | GA403-specific |
| `VCNDec.bundle` | VideoToolbox hardware decoder (H.264, HEVC, VP9, AV1) on the video engine | hub `tools/890m/vcndec` | optional |
| auxguard, `kccheck`, flip daemon, WindowServer sandbox rule, allow list | keep the kernel collection linked, set the flip mode at boot, let WindowServer open `/dev/dri`, choose which apps get Metal | hub `scripts/fresh-install`, `scripts/ws-sandbox`, `scripts/nvmtl-allow.txt` | |

### NVIDIA RTX (only on laptops that have one)

The GA403WM's RTX 5060 runs NullMoth's NVIDIA driver **3.1** (NVIDIA RM `620.70.06`), installed under the 890M stack
with the hub's `scripts/macos-install-nvidia-3.1.sh` (see [the guide](docs/INSTALL.md#nvidia-31-under-the-890m-stack)).
Apps run on the 890M by default; `NVMTL_GPU=nvidia` sends one process to the RTX.

| Piece | Built from | UUID |
|---|---|---|
| `NVRM.kext` | NullMoth 3.1 with the 890M wait ported (waits for the 890M display driver before the RTX enables its interrupts): fork tag [`ga403wm-nvrm31-890m-wait-f3ab5c29`](https://github.com/thanhnndev/nvidia-macos-driver/tree/ga403wm-nvrm31-890m-wait-f3ab5c29) (branch `ga403/nvrm31-nmxwait`) | `C91ADF1F` |
| `NVRMFB.kext`, `NVAccel.kext`, `NVRMAGDC.kext` | NullMoth 3.1 release, unchanged | `2D432038`, `AC425E13`, `24AFEA31` |
| NVK (`libvulkan_nouveau.dylib`), NVIDIA GPU firmware | NullMoth 3.1 release / NVIDIA `620.70.06` | |

The iGPU does not need the NVIDIA driver, but today's 890M install scripts check for it (see the guide).

## What works (GA403WM, 2026-12-04, boot 15:32)

| Area | State |
|---|---|
| Internal OLED, 2880x1800 at 120 Hz, on the 890M | works, daily use since 2026-11-04 |
| WindowServer composited on the 890M, Metal for all apps | works (Metal 3 reported, through Vulkan) |
| WebGL | works in Chrome; Safari through `StrixSbxMap` |
| Hardware video decode (H.264, HEVC, VP9, AV1) | works through `VCNDec` (58 of 59 test streams on 0.2.0) |
| Brightness, display sleep | works |
| Hardware colour pipeline, hardware cursor | works since out-51 |
| System sleep | S0 idle passed on 2026-11-07, **not re-tested** since the source-built driver |
| RTX 5060 on NullMoth 3.1 next to the 890M | works: both GPUs listed with Metal, a compute test passes on both; one GPU per process (`NVMTL_GPU=nvidia` for the RTX) |
| Shader translation (first launch of an app) | about 2x faster with translator `82626a1f` than with the earlier build |
| HDMI | wired to the RTX, so it works only when the RTX is on |
| HDR, hardware encode, LLM inference on the GPU | not verified |

Known issues are listed in [docs/INSTALL.md](docs/INSTALL.md#known-issues).

## Where to ask

Open an issue in [this repository](https://github.com/thanhnndev/strix-890m-macos/issues). Say which laptop and GPU
you have, the macOS build (`sw_vers`), and what the [verify script](scripts/verify-igpu.sh) printed. Check your logs for
serial numbers and other personal data before you post them.

## License

The code written in this repository is under the [Clear BSD License](LICENSE). The driver pieces in the fork are under
the **PolyForm Noncommercial License 1.0.0** (`Required Notice: Copyright (c) 2026 NullMoth Systems (https://nullmothsystems.com)`).
Mesa is MIT, amdgpu firmware is under AMD's firmware licence. See [NOTICE.md](NOTICE.md).

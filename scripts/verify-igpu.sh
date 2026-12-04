#!/bin/bash
# SPDX-License-Identifier: BSD-3-Clause-Clear
# Copyright (c) 2026 thanhnndev and contributors
#
# verify-igpu.sh: read-only check of the Radeon 890M stack (NMXGPU / NMXAccel / NMXAGDC + Metal plugin).
# No root, writes nothing. The output holds no serial numbers or addresses, but read it before you post it.
#
#   scripts/verify-igpu.sh
#
# Exit 0 = the driver is loaded, NMXAccel is armed and macOS reports a Metal device on the AMD GPU.
set -u
PATH=/usr/bin:/bin:/usr/sbin:/sbin
FAIL=0
ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=1; }
info() { printf '  info  %s\n' "$*"; }

echo "== system"
info "macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), Darwin $(uname -r)"
BA=$(sysctl -n kern.bootargs 2>/dev/null)
case " $BA " in *" nmxamd=1 "*) ok "boot-arg nmxamd=1" ;; *) bad "boot-arg nmxamd=1 is not set" ;; esac
for a in nmxhwcolor=1 nmxhwcur=1; do
    case " $BA " in *" $a "*) info "boot-arg $a" ;; esac
done

echo "== kexts"
KS=$(kmutil showloaded --list-only 2>/dev/null || kextstat 2>/dev/null)
for k in NMXGPU NMXAccel NMXAGDC StrixSbxMap StrixS0ix; do
    line=$(printf '%s\n' "$KS" | grep -iE "\.$k \(" | head -1)
    if [ -n "$line" ]; then
        uuid=$(printf '%s\n' "$line" | grep -oE '[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}' | head -1)
        ok "$k loaded ${uuid:+UUID ${uuid%%-*}}"
    else
        case $k in
            NMXGPU|NMXAccel) bad "$k not loaded" ;;
            *) info "$k not loaded" ;;
        esac
    fi
done

echo "== NMXAccel"
ARMED=$(sysctl -n debug.nmxaccel_armed 2>/dev/null)
if [ "$ARMED" = 1 ]; then ok "debug.nmxaccel_armed = 1"; else bad "debug.nmxaccel_armed = ${ARMED:-missing}"; fi
FLIP=$(sysctl -n debug.nmxaccel_flip 2>/dev/null) && info "debug.nmxaccel_flip = $FLIP"
sysctl debug 2>/dev/null | grep -E '^debug\.nmxaccel_fence_table' | sed 's/^/  info  /'

echo "== GPU as macOS sees it"
SP=$(system_profiler SPDisplaysDataType 2>/dev/null)
printf '%s\n' "$SP" | grep -E 'Chipset Model|Metal Support|Metal Family|Vendor|Resolution' | sed 's/^ */  info  /'
if printf '%s\n' "$SP" | grep -qE 'Chipset Model: .*(AMD|Radeon)'; then
    if printf '%s\n' "$SP" | grep -A12 -E 'Chipset Model: .*(AMD|Radeon)' | grep -q 'Metal'; then
        ok "AMD GPU with Metal support"
    else
        bad "AMD GPU listed without Metal support"
    fi
else
    bad "no AMD GPU in system_profiler"
fi

echo "== NVIDIA (only on machines with an RTX)"
if [ -r /Library/NullMoth/driver-version ]; then info "NullMoth driver-version $(cat /Library/NullMoth/driver-version)"; fi
for k in NVRM NVRMFB NVAccel NVRMAGDC; do
    line=$(printf '%s\n' "$KS" | grep -iE "\.$k \(" | head -1)
    if [ -n "$line" ]; then
        uuid=$(printf '%s\n' "$line" | grep -oE '[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}' | head -1)
        ver=$(printf '%s\n' "$line" | grep -oE '\([^)]*\)' | head -1)
        info "$k loaded $ver ${uuid:+UUID ${uuid%%-*}}"
    elif [ -d "/Library/Extensions/$k.kext" ]; then
        info "$k installed, not loaded (RTX off, GPU mode Eco?)"
    fi
done

echo "== firmware and Metal plugin"
FW=/Library/NullMoth/firmware/amdgpu
if [ -d "$FW" ]; then
    info "$(ls "$FW" | wc -l | tr -d ' ') files in $FW"
    for f in gc_11_5_0_pfp.bin psp_14_0_0_toc.bin dcn_3_5_dmcub.bin vcn_4_0_5.bin; do
        [ -f "$FW/$f" ] && ok "$f" || bad "$f missing"
    done
else
    bad "$FW missing"
fi
for f in /Library/GPUBundles/nvmtl-allow.txt /Library/Extensions/nvmtl-allow.txt; do
    [ -r "$f" ] && { info "allow list $f ($(grep -cvE '^\s*(#|$)' "$f") entries)"; break; }
done
[ -d /System/Library/Video/Plug-Ins/VCNDec.bundle ] && info "VCNDec.bundle installed"
[ -e /Library/NullMoth/vcndec-off ] && info "VCNDec switched off (vcndec-off present)"

echo "== this boot's log (WindowServer / CoreDisplay)"
N=$(log show --last boot --style compact --predicate 'process != "log" AND eventMessage CONTAINS "Failed to create MetalDevice"' 2>/dev/null | grep -c 'Failed to create MetalDevice')
if [ "${N:-0}" -eq 0 ]; then ok 'no "Failed to create MetalDevice"'; else bad "\"Failed to create MetalDevice\" x$N"; fi

echo
if [ $FAIL -eq 0 ]; then echo "result: OK"; else echo "result: FAIL (see the lines above)"; fi
exit $FAIL

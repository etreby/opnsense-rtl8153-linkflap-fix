#!/bin/sh

set -eu

EXPECTED_OSRELDATE=1501000
EXPECTED_PATCH_SHA=3e038e8e13514bea3b415c1c4d2a910464d905363bc74393c531c1fd3fadd283
LIVE_MODULE=/boot/kernel/if_ure.ko
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PATCH_MODULE="$SCRIPT_DIR/if_ure.ko"

usage() {
    echo "Usage: $0 --check | --install | --rollback BACKUP_FILE"
}

module_sha() {
    sha256 -q "$1"
}

check_platform() {
    current_osreldate=$(sysctl -n kern.osreldate)
    if [ "$current_osreldate" != "$EXPECTED_OSRELDATE" ]; then
        echo "Refusing: kernel osreldate is $current_osreldate, expected $EXPECTED_OSRELDATE." >&2
        echo "Rebuild the module against the exact installed OPNsense source." >&2
        exit 2
    fi

    if [ ! -f "$PATCH_MODULE" ]; then
        echo "Missing bundled module: $PATCH_MODULE" >&2
        exit 2
    fi

    actual_patch_sha=$(module_sha "$PATCH_MODULE")
    if [ "$actual_patch_sha" != "$EXPECTED_PATCH_SHA" ]; then
        echo "Refusing: bundled module checksum mismatch." >&2
        exit 2
    fi

    if ! strings "$PATCH_MODULE" | grep -q 'spurious link down (PHY link up), overriding'; then
        echo "Refusing: bundled module does not contain the expected patch marker." >&2
        exit 2
    fi
}

show_status() {
    check_platform
    echo "Kernel osreldate: $(sysctl -n kern.osreldate)"
    echo "Bundled patched SHA-256: $(module_sha "$PATCH_MODULE")"
    if [ -f "$LIVE_MODULE" ]; then
        echo "Installed module SHA-256: $(module_sha "$LIVE_MODULE")"
    else
        echo "Installed module: missing"
    fi
    if kldstat | grep -q 'if_ure.ko'; then
        echo "Runtime module: loaded (a reboot is required after an on-disk replacement)"
    else
        echo "Runtime module: not loaded"
    fi
}

install_patch() {
    check_platform
    if [ "$(id -u)" -ne 0 ]; then
        echo "Run as root." >&2
        exit 2
    fi

    if [ -f "$LIVE_MODULE" ] && [ "$(module_sha "$LIVE_MODULE")" = "$EXPECTED_PATCH_SHA" ]; then
        echo "The patched module is already installed."
        exit 0
    fi

    stamp=$(date +%Y%m%d-%H%M%S)
    backup="${LIVE_MODULE}.before-rtl8153-linkflap-fix-${stamp}"
    cp -p "$LIVE_MODULE" "$backup"
    install -o root -g wheel -m 0444 "$PATCH_MODULE" "$LIVE_MODULE"

    if [ "$(module_sha "$LIVE_MODULE")" != "$EXPECTED_PATCH_SHA" ]; then
        cp -p "$backup" "$LIVE_MODULE"
        echo "Verification failed; the original module was restored." >&2
        exit 1
    fi

    echo "Patched module installed successfully."
    echo "Backup: $backup"
    echo "Reboot OPNsense, then verify link speed, DHCP, router ping, and dmesg."
}

rollback_patch() {
    check_platform
    if [ "$(id -u)" -ne 0 ]; then
        echo "Run as root." >&2
        exit 2
    fi
    if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
        echo "Provide the exact existing backup file to restore." >&2
        exit 2
    fi

    candidate="$1"
    case "$candidate" in
        /boot/kernel/if_ure.ko.before-*) ;;
        *)
            echo "Refusing rollback from outside /boot/kernel/if_ure.ko.before-*" >&2
            exit 2
            ;;
    esac

    stamp=$(date +%Y%m%d-%H%M%S)
    cp -p "$LIVE_MODULE" "${LIVE_MODULE}.before-rollback-${stamp}"
    install -o root -g wheel -m 0444 "$candidate" "$LIVE_MODULE"
    echo "Restored: $candidate"
    echo "Reboot OPNsense to load the restored module."
}

case "${1:-}" in
    --check)
        [ "$#" -eq 1 ] || { usage; exit 2; }
        show_status
        ;;
    --install)
        [ "$#" -eq 1 ] || { usage; exit 2; }
        install_patch
        ;;
    --rollback)
        [ "$#" -eq 2 ] || { usage; exit 2; }
        rollback_patch "$2"
        ;;
    *)
        usage
        exit 2
        ;;
esac

# OPNsense 26.7 RTL8153 link-flap fix

This bundle quickly reinstalls the tested patched FreeBSD `if_ure` module after
an OPNsense 26.7 update overwrites it. It is specific to FreeBSD kernel
`kern.osreldate=1501000` and refuses to install on another kernel ABI date.

It contains no router password, firewall configuration, SSH key, or other
credential.

## Files

- `if_ure.ko`: tested patched kernel module
- `install.sh`: platform/checksum validation, backup, installation, and rollback
- `SHA256SUMS`: bundle integrity manifest
- `BUILD.md`: exact source revision and build provenance
- `LICENSE`: upstream FreeBSD driver license

## Copy and check

Copy the extracted directory to OPNsense, then run:

```sh
chmod 0755 install.sh
./install.sh --check
```

## Install

```sh
./install.sh --install
reboot
```

The installer creates a timestamped backup under
`/boot/kernel/if_ure.ko.before-rtl8153-linkflap-fix-*` before changing the
installed module. It does not perform a live unload or disturb USB interfaces.
The reboot loads the replacement safely.

After reboot, verify:

```sh
sha256 -q /boot/kernel/if_ure.ko
ifconfig ue0
dmesg | grep -E 'ue[0-9]: link|spurious link'
ping -S 172.16.0.56 -c 100 172.16.0.1
curl --interface ue0 --connect-timeout 10 --max-time 20 https://api.ipify.org
```

Expected module SHA-256:
`3e038e8e13514bea3b415c1c4d2a910464d905363bc74393c531c1fd3fadd283`.

The USB interface number can change after re-enumeration. If it is no longer
`ue0`, update OPNsense `opt1/MOBINIL`, regenerate the vnStat template, and rename
the vnStat database interface so quota history follows the new physical name.

## Rollback

List the available exact backups and choose one deliberately:

```sh
ls -l /boot/kernel/if_ure.ko.before-*
./install.sh --rollback /boot/kernel/if_ure.ko.before-rtl8153-linkflap-fix-TIMESTAMP
reboot
```

## Important upgrade rule

Do not bypass the kernel-revision check. If a later OPNsense version changes the
kernel revision, determine whether it already includes FreeBSD commit
`33e0568d30a687b3bbd3f00fd9b323ff031e39a2`. If not, rebuild the patch against
that exact release instead of reusing this binary.

The tested system completed 240/240 direct-router pings at 1 Gbit/s, two primary
observation intervals produced no new kernel link transitions, DHCP remained
assigned, and a forced-interface HTTPS request succeeded. This is a narrowly
versioned binary workaround, not a substitute for the fix shipping upstream.

OPNsense inclusion request: <https://github.com/opnsense/src/issues/318>

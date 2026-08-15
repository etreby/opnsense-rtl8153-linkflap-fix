# Build provenance

The bundled `if_ure.ko` was built for OPNsense 26.7 / FreeBSD 15.1 from the
OPNsense `stable/26.7` source revision:

```text
af063949dfa034a43faccf21095a97fc0d24e204
```

The following upstream FreeBSD change was applied:

```text
33e0568d30a687b3bbd3f00fd9b323ff031e39a2
ure(4): Fix spurious link flaps from MII
```

Review and patch source: <https://reviews.freebsd.org/D55682>

The module was built on the matching OPNsense appliance with:

```sh
env SRCTOP=/path/to/patched/source \
  make -C /path/to/patched/source/sys/modules/usb/ure clean all
```

Resulting module SHA-256:

```text
3e038e8e13514bea3b415c1c4d2a910464d905363bc74393c531c1fd3fadd283
```

Do not reuse the binary when `kern.osreldate` differs from `1501000`. Fetch the
exact source for the installed OPNsense release, determine whether the change is
already present, and rebuild against that source when necessary.


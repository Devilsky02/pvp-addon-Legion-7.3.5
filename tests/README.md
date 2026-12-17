# Legion 7.3.5 checks

Run from the repository root with Python 3.9+ and Lua 5.1.5:

```sh
python3 tools/check_addons.py
lua5.1 tests/integration.lua .
```

The static checker compiles Lua and XML script fragments, parses XML, validates
TOC interface metadata and file references, and checks declared dependency
cycles. It reports Lua/XML files not reachable from TOC or automatically
loaded Bindings.xml as review candidates, without deleting them. The integration test executes selected real addon functions with
explicit mocks, including 24 private LibStub initialization orders and
ATT/FrameSort, BigDebuffs/FrameSort and BigDebuffs/sArena contracts.

These checks are not full addon loading, a complete Legion API audit, spell
database verification, or native secure execution/taint testing. The broader
local regression suites that require the supplied client FrameXML are not
included in public CI. Client data and proprietary client code must not be
added to this repository. No release is published by the workflow.

For local packaging, the checker accepts `--package <directory>`. The output
must be outside the addon folders. Each ZIP contains only its corresponding
addon folder and is reopened to verify its member list, TOC and CRC integrity.
CI builds these packages in a temporary directory without publishing them.
Respect the original addons' distribution permissions.

## Release candidate build

From a clean checkout, run:

```sh
python3 tools/check_addons.py --package /tmp/legion-addons --source-revision "$(git rev-parse HEAD)"
(cd /tmp/legion-addons && sha256sum -c SHA256SUMS)
```

The output includes five separate ZIP files, `SHA256SUMS`, and
`manifest.json` with the checked-out revision, existing addon TOC versions,
file counts, sizes and hashes. Omit `--source-revision` for source without
Git metadata; its manifest then records null. The caller is responsible for
supplying the actual clean source revision. ZIP entry timestamps and modes
are normalized; reproducibility is checked in CI with the same build environment.
CI does not upload or publish the packages. A public release requires review of
the original distribution terms and any required license notices.

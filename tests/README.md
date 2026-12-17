# Legion 7.3.5 checks

Run from the repository root with Python 3.9+ and Lua 5.1.5:

```sh
python3 tools/check_addons.py
lua5.1 tests/integration.lua .
```

The static checker compiles Lua and XML script fragments, parses XML, validates
TOC interface metadata and file references, and checks declared dependency
cycles. The integration test executes selected real addon functions with
explicit mocks, including 24 private LibStub initialization orders and
ATT/FrameSort, BigDebuffs/FrameSort and BigDebuffs/sArena contracts.

These checks are not full addon loading, a complete Legion API audit, spell
database verification, or native secure execution/taint testing. The broader
local regression suites that require the supplied client FrameXML are not
included in public CI. Client data and proprietary client code must not be
added to this repository. No release is published by the workflow.

For local packaging only, the checker accepts `--package <directory>`.
Respect the original addons' distribution permissions.

# C64-Standards

Shared KickAssembler includes for every project in this repository.

| File | Contents |
|---|---|
| `include/c64_constants.asm` | VIC-II, SID, CIA, KERNAL and colour constants |
| `include/zeropage.asm` | zero-page allocation map |

Import relative to the source file, e.g. from a project folder:

```
#import "../C64-Standards/include/c64_constants.asm"
#import "../C64-Standards/include/zeropage.asm"
```

These two files are kept byte-identical to the templates in
[c64-agent-kit](https://github.com/todddube/c64-agent-kit)
(`skills/c64-demo-framework/templates/`). Change them in the kit first, then copy here:

```
cp ~/Github/c64-agent-kit/skills/c64-demo-framework/templates/{c64_constants,zeropage}.asm C64-Standards/include/
```

Reference documentation (memory map, VIC-II, SID/CIA, 6502, KickAssembler, review
checklist) lives in the kit's skills, not here; see `CLAUDE.md`.

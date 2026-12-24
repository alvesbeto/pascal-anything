# Security policy

## Supported versions

Security fixes go into the latest release. Rebuild from `main` or install the latest binary before reporting, in case it is already fixed.

| Version | Supported |
| --- | --- |
| Latest release (0.3.x) | Yes |
| Older lines | No |

## Reporting a vulnerability

Please report privately, not in a public issue: use GitHub **Security advisories** on
[alvesbeto/pascal-anything](https://github.com/alvesbeto/pascal-anything/security/advisories/new).

Include what you found, how to reproduce it, which version and platform you used, and what an
attacker could do with it. If you want credit in the release notes, say how you want to be named.

## What counts

`pascal-anything` runs your code on purpose. `record`, `diff`, `shadow`, `fuzz` and `gate` execute
the original application and the Pascal harness to compare them, so running them on an untrusted
repository is like running that repository yourself. That alone is not a vulnerability.

A passing `gate` means no difference was found on the inputs that were tried. The harness runs in
the same process as the check, so anti-cheating rules catch shortcuts; they are not a sandbox.

The MCP server refuses `force`, `accept_*` and `allow_large_tolerance` unless it was started with
`pascal-anything mcp --allow-loosening`. Those guards slow down a mistaken or overeager agent; they
are not isolation.

These are in scope:

- Generated Pascal or harness code with memory-unsafe behavior the port did not ask for.
- Reading or writing files outside the project, the bridge crate and the system temp folder.
- A crafted `cases.jsonl` or manifest that makes the toolkit run commands it was not told to run.
- The MCP server doing more than the tool call asked for.
- Published binaries or packages not matching the tagged source.

## Disclosure

Once a fix is released, the advisory is published with credit to the reporter unless they prefer
otherwise.
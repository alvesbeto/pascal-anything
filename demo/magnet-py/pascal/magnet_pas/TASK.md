# TASK — port `magnet.py` → Free Pascal

- End state: `replace`

## Golden magnet strings (must pass harness)

1. 40-char hex: `magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567&dn=Example&tr=udp%3A%2F%2Ftracker.example%3A1337%2Fannounce`
2. 40-char hex uppercase hash body.
3. Invalid link → `magnet_valid` false.

**Anti-pattern:** do not shrink `Result` inside the hex loop (`Copy(Result, 1, I)`). Build on a separate `HashPart`. See [docs/ui-event-fidelity.md](../../../docs/ui-event-fidelity.md).

1. Implement `src/port.pas`.
2. `pascal-anything record` / `build` / `gate`.
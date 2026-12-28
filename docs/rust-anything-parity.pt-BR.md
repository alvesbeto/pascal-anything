# Paridade rust-anything (pascal-anything)

**Português (Brasil)** · [English](rust-anything-parity.md)

Mapa do que o [rust-anything](https://github.com/erkamyaman/rust-anything) oferece e o que o **pascal-anything** implementa. Atualize com:

```bash
python3 scripts/rust_anything_parity_audit.py
```

## Loop principal

Já implementado: `analyze`, `bridge`, `record`, `build`, `diff`, `gate`, `shadow`, `bench`, `fuzz`, `go`, `enable`/`disable`, `report`, `log`, `rules`, `doctor`, `setup`, `mcp`, `skill-eval`.

**v0.3.37:** `cases`, `next`, e `--sandbox` em `diff` / `shadow` / `fuzz` (Linux, bubblewrap).

## Não portar

Bridges napi/PyO3, obligations, app replay completo, profile/worth-it, mutate/equiv, site Pro, pacotes npm/PyPI, gate JUnit/`--base` (DEFER).

## Só Pascal

Lazarus/LCL, FortesReport CE, ACBr, Horse, auditorias `dfm_lfm_*`, pitfalls Lazarus.

Detalhes completos na versão em inglês.
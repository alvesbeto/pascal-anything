# Showcase (verified ports)

Evidence table for ports claimed in this repository. Inspired by the checkable-claims style of [awesome-reverse-engineer-anything](https://github.com/AIshihzong/awesome-reverse-engineer-anything).

| Case | Source | Tag | Evidence | Notes |
| --- | --- | --- | --- | --- |
| slug-py → Pascal | [`demo/slug-py`](../demo/slug-py) | `Gate` `Recorded` `Rebuild` | `pascal-anything gate demo/slug-py/pascal/slug_pas` (4/4 cases); also exercised in CI | Python `slugify` recorded via `scripts/record_python.py` |
| slug-delphi → Pascal | [`demo/slug-delphi`](../demo/slug-delphi) | `Gate` `Recorded` `Rebuild` | `pascal-anything gate demo/slug-delphi/pascal/slug_pas` (4/4 cases); also exercised in CI | Delphi `slugify` characterized with `fpc -Mdelphi` via `scripts/record_delphi.py`. `welcome.pas` is a VCL form and is not executed |

Add a row when a new demo passes gate. Prefer a command or CI link over an undated number.

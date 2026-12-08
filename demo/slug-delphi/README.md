# Demo: Delphi slug → Lazarus / Free Pascal

A non-visual Delphi unit (`slug.pas`) plus a VCL form (`welcome.pas` / `welcome.dfm`) so detection, ordering and record can be seen on a real project file (`slug.dproj`).

`record` compiles `slug.pas` with `fpc -Mdelphi` and stores what `slugify` returns. The form is not executed. Its layout lives at `lazarus/welcome.lfm`, and `gate` audits `welcome.dfm` because that form sits beside `slug.pas`.

```sh
pascal-anything analyze .
pascal-anything bridge . slug.pas
pascal-anything record pascal/slug_pas --inputs inputs.jsonl
# implement port + harness dispatch
pascal-anything build pascal/slug_pas
pascal-anything gate pascal/slug_pas
```

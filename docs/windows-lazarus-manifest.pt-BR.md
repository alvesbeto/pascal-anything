# Manifesto de aplicação Windows (`.res` no Lazarus)

**Português (Brasil)** · [English](windows-lazarus-manifest.md) · [Padrões GUI Lazarus](lazarus-gui-patterns.pt-BR.md)

No **Windows**, um `.exe` Lazarus LCL muitas vezes compila, mas os controles aparecem no **estilo clássico** (sem Common Controls 6): toolbars chapadas, listas “Win98”, owner-draw inconsistente. Em geral **não** falta DLL de tema — o **manifesto de aplicação** não foi **linkado** no binário.

## Não confundir com o manifest do crate pascal-anything

| Assunto | Arquivo / mecanismo |
| --- | --- |
| **Este doc** — visual styles no Windows | `.res` + `{$R *.res}` no programa (`.lpr`) |
| **Manifesto do bridge** | `pascal-anything.json` em cada crate |

## Causa

O Lazarus **gera** um `.res` do projeto com dependência do Common Controls 6, mas o linker só embute o recurso se o **programa** tiver:

```pascal
{$R *.res}
```

Sem essa diretiva, o `.res` pode existir na pasta e **não** entrar no `.exe`.

## Correção (whole-app GUI)

1. Use o template [`templates/lazarus/app.lpr`](../templates/lazarus/app.lpr) (`{$R *.res}` com `{$IFDEF MSWINDOWS}`).
2. Confira em **Projeto → Opções do projeto → Aplicativo** manifest / informações de versão.
3. Recompile com `lazbuild` e teste no Windows real.

## Programa recomendado

No `app.lpr` (antes de `Application.Run`):

- `Application.MainFormOnTaskBar := True`
- `Application.Scaled := False` quando o layout fixo vier de outro toolkit.
- Opcional: `InitNativeApp` em [`templates/lazarus/unative.pas`](../templates/lazarus/unative.pas) (fonte sistema / Segoe UI, ajuste quando `Screen.PixelsPerInch <> 96`).

## Validação

```bash
python3 scripts/validate_lazarus_lpr.py caminho/para/lazarus-ou-raiz
```

O `gate` pode registrar gap `windows_res_linked` se existir `.lpi` e o `.lpr` principal não tiver `{$R *.res}`.

## Referências

- [Lazarus Wiki — Windows manifest](https://wiki.lazarus.freepascal.org/Windows_Portal#Manifest)
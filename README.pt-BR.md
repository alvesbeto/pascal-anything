<p align="center">
  <img src="docs/assets/logo.svg" width="140" height="140" alt="Pascal Anything">
</p>

<h1 align="center">Pascal Anything</h1>

<p align="center">
<a href="https://github.com/alvesbeto/pascal-anything/stargazers"><img src="https://img.shields.io/github/stars/alvesbeto/pascal-anything?style=flat&colorA=111111&colorB=005A9C&label=stars" alt="GitHub stars"></a>
<a href="#licença"><img src="https://img.shields.io/badge/license-MIT%20OR%20Apache--2.0-111111?style=flat&colorA=111111&colorB=005A9C" alt="MIT or Apache-2.0 license"></a>
<a href="https://www.freepascal.org/"><img src="https://img.shields.io/badge/Free%20Pascal-3.2%2B-111111?style=flat&colorA=111111&colorB=005A9C" alt="Free Pascal 3.2+"></a>
<a href="https://www.lazarus-ide.org/"><img src="https://img.shields.io/badge/Lazarus-opcional-111111?style=flat&colorA=111111&colorB=005A9C" alt="Lazarus opcional"></a>
</p>

<p align="center">
Reescreva seu app em Free Pascal / Lazarus e prove que o comportamento continua o mesmo.
</p>

<p align="center">
<b>Docs:</b> <a href="docs/how-it-works.md">como funciona</a> · <a href="docs/stack.pt-BR.md">stack</a> · <a href="docs/faq.pt-BR.md">FAQ</a> · <a href="docs/showcase.md">showcase</a> · <a href="docs/SDD.md">SDD</a> · <a href="llms.txt">llms.txt</a> · <a href="CONTRIBUTING.md">contribuindo</a>

</p>


<p align="center"><a href="docs/translations.md">🌐 Outros idiomas</a> · <a href="README.md">English</a></p>

<p align="center"><sub>Esta tradução pode ficar atrás do <a href="README.md">README em inglês</a>. Contraparte conceitual do <a href="https://github.com/erkamyaman/rust-anything">rust-anything</a> — mesmo loop verificado, alvo Pascal/Lazarus. Sem afiliação oficial.</sub></p>

> [!IMPORTANT]
> **Sem token de cripto.** Este projeto não tem moeda nem token, e nunca terá. Qualquer token que use o nome ou a marca Pascal Anything não vem deste repositório: não foi criado aqui, não é endossado e este projeto não recebe dinheiro disso. Não compre.

## Início rápido

Cole isto no seu agente de código:

```text
Install Pascal Anything: build with fpc under src/, put bin/pascalanything on PATH as pascal-anything, then run pascal-anything setup. Run pascal-anything go -- <slow command of this app> and finish the port until pascal-anything gate passes.
```

Ou instale você mesmo:

**Linux / macOS**

```sh
./scripts/build.sh
pascal-anything doctor
pascal-anything setup           # skill + snippet MCP para Claude Code, Cursor, OpenCode, AtomCode, …
```

**Windows (PowerShell)**

```powershell
.\scripts\build.ps1
pascal-anything doctor
pascal-anything setup
```

Precisa do Free Pascal no `PATH`. Detalhes: [`docs/platforms.md`](docs/platforms.md).

> [!TIP]
> **Agentes:** leiam [`llms.txt`](llms.txt) para instalação, todos os comandos e o fluxo de port.

## O loop

```
analyze → bridge → record → port.pas → build → diff → gate → report → enable
```

> [!WARNING]
> A gravação (`record`) executa o código real do projeto original. Trabalhe em uma cópia e aponte servidores para bancos de teste.
> `record --sandbox` executa sem rede, com o repositório em modo somente leitura e limites de recursos
> (bubblewrap no Linux, sandbox-exec no macOS; `doctor` verifica sua disponibilidade).

| Comando | Função |
| --- | --- |
| `analyze` | Mapa do repositório. Cada unidade fica `candidate`, `bridged` ou `gated` (`gate` passou, sem lacuna aberta) |
| `bridge` | Pacote FPC com `src/port.pas`, `harness.lpr` e `--end-state` |
| `record` | Gera `cases.jsonl` a partir do original: Python, TypeScript/JavaScript, Go e Delphi não visual (`--sandbox` isola rede e arquivos; `--twice` guarda em `gaps.jsonl` o que mudou entre duas capturas) |
| `build` / `diff` | Compila o harness e compara os casos (respeita `known-diffs.jsonl`; ignora o campo que `record --twice` marcou como instável) |
| `shadow` | Roda o original de novo ao lado do harness; diferenças vão para `gaps.jsonl` |
| `bench` | Mede o original e o port (`--rounds`, padrão 3) e grava `bench.json` |
| `fuzz` | Entradas novas a partir de `--seed` nos dois lados; diferenças vão para `gaps.jsonl` |
| `gate` | Critério de pronto de uma unidade (comportamento, `gaps.jsonl` aberto, exports sem gravação, nome gravado que o original não exporta mais e o audit de layout `.dfm`/`.lfm` de cada form ao lado da unidade) |
| `report` | Relatório de revisão em `report/REPORT.md` (end-state, métricas, diffs aceitos, lacunas abertas) |
| `log` | Lê o log de auditoria de switches, gates e commits de `pascal/audit.jsonl` |
| `go` | Próxima unidade que não está `gated`. Um crate `bridged` continua; `port.pas` e `cases.jsonl` ficam |
| `setup` / `doctor` | Skill nos agentes + checagem de ferramentas (FPC, lazbuild, sandbox). `setup` grava a skill em `~/.agents/skills` e `~/.cursor/skills` e este servidor em `~/.cursor/mcp.json` sem mexer nos demais. `doctor --json` traz um veredito `ok` com cada checagem |
| `skill-eval` | Confere se a skill e `pascal-anything --help` citam os mesmos comandos |
| `mcp` | Ferramentas MCP stdio dos mesmos passos |

Mais detalhe: [`docs/how-it-works.md`](docs/how-it-works.md).

## Linguagens

| Linguagem | Status | Verificado em |
| --- | --- | --- |
| Python | Verificado | `colorsys` compatível com CPython, demo `slug-py` |
| TypeScript/JavaScript | Verificado | `demo/slug-js` gravado com node e aprovado no gate |
| Go | Verificado | `demo/slug-go` gravado com `go test` e aprovado no gate |
| Ruby | Testado | análise de `shellwords` e mapeamento de harness |
| Java | Testado | análise de classes JDK 21 e mapeamento de harness |
| C | Testado | análise de libavutil e mapeamento de harness |
| C# | Testado | análise de Protobuf e mapeamento de harness |
| PHP | Testado | análise de XML_Util e mapeamento de harness |
| Kotlin | Testado | fixtures Android e mapeamento de harness |
| PowerShell | Testado | scripts PowerShell e mapeamento de harness |
| Swift | Testado | análise de Package.swift e mapeamento de harness |
| Delphi | Verificado | gate de `demo/slug-delphi`; unidades não visuais caracterizadas com `fpc -Mdelphi` |

**Verificado** significa portado ponta a ponta com código real; **Testado** significa coberto por análise e suítes de testes de harness.

Portes de GUI desktop (qualquer linguagem) devem seguir [docs/stack.pt-BR.md](docs/stack.pt-BR.md) e [docs/lazarus-gui-patterns.pt-BR.md](docs/lazarus-gui-patterns.pt-BR.md) — LCL primeiro, `pa_png_imagelist.pas` no app, FortesReport CE opcional para impressão.

## Requisitos

- **SO:** Windows, Linux ou macOS
- **Free Pascal 3.2+** no `PATH` (veja [`docs/platforms.md`](docs/platforms.md))
- **Lazarus / lazbuild** (opcional para GUI)
- Runtimes do app original (`node`, `python3` / `python`, …) ao gravar comportamento

O CI compila nos três sistemas via GitHub Actions.

## Demo

```sh
pascal-anything analyze demo/slug-py
pascal-anything bridge demo/slug-py slug.py
pascal-anything record demo/slug-py/pascal/slug_pas --inputs demo/slug-py/inputs.jsonl
# implemente src/port.pas e o despacho do harness, depois:
pascal-anything build demo/slug-py/pascal/slug_pas
pascal-anything gate  demo/slug-py/pascal/slug_pas
```

## Licença

Licenciado sob [MIT](./LICENSE-MIT) ou [Apache-2.0](./LICENSE-APACHE), à sua escolha. Ports e código gerado no seu repositório são seus.

Salvo declaração explícita em contrário, qualquer contribuição que você envie de propósito para inclusão no pascal-anything, conforme a licença Apache-2.0, fica sob a dual license acima, sem termos adicionais.

Inspirado em [rust-anything](https://github.com/erkamyaman/rust-anything) © [Erkam Yaman](https://github.com/erkamyaman). Cultura de verificação e checagens bilíngues também se inspiram em [awesome-reverse-engineer-anything](https://github.com/AIshihzong/awesome-reverse-engineer-anything) (citação; este projeto é reescrita verificada por comportamento a partir de fonte, não REA). Sem afiliação oficial com nenhum dos dois.


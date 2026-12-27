# Stack Pascal / Lazarus preferida

**Português (Brasil)** · [English](stack.md) · [Voltar ao README](../README.pt-BR.md)

Ao portar com o Pascal Anything, **prefira o ecossistema oficial Lazarus / Free Pascal** antes de inventar UI própria ou reinventar bibliotecas.

## Open source e free primeiro

**Padrão em toda decisão de componente ou biblioteca:**

1. **Código aberto** (fontes disponíveis, licença compatível — RTL/FCL/LCL, pacotes CCR LGPL/LGPL com exceção de linking, MIT/BSD/Apache quando couber).
2. Se não houver OSS equivalente, aceite pacotes **gratuitos** (sem custo) mantidos no ecossistema FPC/Lazarus, com as mesmas regras abaixo.
3. **Não** exija stacks **comerciais / proprietárias** do Delphi (TMS `Adv*`, DevExpress `cx*`/`dx*`, skins pagos, ribbons com runtime pago) salvo o usuário **fornecer licença** e pedir explicitamente esse produto.
4. **Não** substitua um controle proprietário por LCL genérico quando existir **equivalente OSS gratuito** (ex.: `TAdvToolBarPager` → **SpkToolbar** no CCR, não `TPageControl` com abas).
5. Documente `.lpk` versionados, licenças e `known-diffs.jsonl` visual quando o substituto free não for idêntico ao original.

## Ordem de preferência

1. **RTL / FCL** — runtime e free-component library do Free Pascal (`Classes`, `SysUtils`, `Generics.*`, `fpjson`, `fphttpclient`, `sqldb`, …).
2. **LCL oficial do Lazarus** — forms, frames e controles padrão/comum do Lazarus. Use `lazbuild` quando a unidade precisar de LCL.
3. **Lazarus CCR / pacotes mantidos** — componentes do [Lazarus CCR](https://wiki.lazarus.freepascal.org/Lazarus_CCR) ou outros pacotes Lazarus/FPC conhecidos e mantidos quando o LCL sozinho não basta.
4. **Frameworks de domínio relevantes** — frameworks FPC/Lazarus estabelecidos (banco, REST, etc.), com licença clara e manutenção ativa. **Relatórios:** sempre [FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce) (`frce`); nunca LazReport/QuickReport como stack final — [fortesreport-ce-reference.pt-BR.md](fortesreport-ce-reference.pt-BR.md).
   - **APIs HTTP/REST e microserviços:** [HashLoad Horse](https://github.com/HashLoad/horse) — [horse-backend.pt-BR.md](horse-backend.pt-BR.md), skill `backend-horse.md`, catálogo `horse-ecosystem.json` quando `analyze` indicar `pascal-horse-backend`.
   - **Fiscal/banco/TEF/PIX/SPED (Brasil):** [Projeto ACBr](https://projetoacbr.com.br/) trunk2 — [acbr-components.pt-BR.md](acbr-components.pt-BR.md), skill `acbr-reuse.md`, catálogo `acbr-ecosystem.json` quando `acbr.recommended`.
5. **FFI fino / processo externo** — só quando a dependência não puder ser substituída de forma razoável; mantenha a fronteira pequena e coberta pelo `gate`.

## TCP/UDP bloqueante (Synapse e afins)

Ports de download managers costumam usar `blcksock` / `ssockets` (Synapse). O Lazarus não deduz isso só pelo `uses` — inclua caminhos ou pacotes no `.lpi`. Verificação heurística: `python3 scripts/validate_lazarus_lpi.py lazarus/` (avisos).

## Regras para agentes

- Ports CLI / biblioteca: fique em **FPC + FCL**; não puxe LCL sem UI.
- Ports GUI: use **componentes LCL** (e pacotes oficiais) em vez de widgets desenhados à mão ou toolkits estrangeiros.
- Não introduza Electron, bindings Qt fora do LCL ou frameworks de UI ad hoc, salvo pedido explícito do usuário.
- Lógica de negócio em unidades não visuais para o `harness` / `gate` continuarem utilizáveis.
- Documente qualquer `.lpk` de terceiros no `TASK.md` do crate e no plano de migração.

## A partir de Delphi (VCL / FireMonkey)

Código Delphi é origem, não o port. Reescreva-o nesta stack:

- Unidades da RTL perdem o prefixo `System.` (`System.SysUtils` → `SysUtils`).
- `Winapi.Windows` / `Windows` → `LCLIntf`, `LCLType`, `LMessages`. `Winapi.Messages` / `Messages` → `LMessages`. Essas unidades facilitam o port; não emulam Win32.
- Forms e controles `Vcl.*` → unidades LCL com o mesmo nome curto (`Forms`, `StdCtrls`, `ComCtrls`, …), expressos em `.lfm` em vez de `.dfm`.
- FireMonkey (`FMX.*`, `.fmx`) não tem equivalente na LCL. Reconstrua a UI com controles LCL.
- Lógica de negócio fica em unidades não visuais para o `record` caracterizar com `fpc -Mdelphi` e o `gate` repetir os casos.

Siga as diretrizes canônicas de LCL abaixo para menus, ações e barra de status. **Fichas por componente (quando/como, propriedades, eventos, GTK):** [lcl-components-reference.pt-BR.md](lcl-components-reference.pt-BR.md). Contexto: [notas de pesquisa](research.md).

## De qualquer linguagem (GUI desktop)

Delphi é uma origem comum, não a única. Com Java, C#, Python, Rust, PHP etc., **grave o comportamento** e **reescreva a UI na LCL** com a mesma ordem de preferência acima. Use [lazarus-gui-patterns.pt-BR.md](lazarus-gui-patterns.pt-BR.md) para assets (`pa_png_imagelist.pas`, opcional `app_assets.pas`), relatórios (FortesReport CE) e auditorias de layout. Helpers só Delphi (`extract_dfm_*.py`) quando existir `.dfm`; outros stacks exportam PNG/ICO para `lazarus/assets/` do seu jeito.

## Diretrizes canônicas de GUI LCL

Ao portar ou gerar interfaces gráficas com o Lazarus LCL:

1. **Vincular `TMainMenu` nativo no formulário**:
   Sempre que um formulário contiver um menu principal, atribua `TForm.Menu := MainMenu` no `.lfm` e na declaração do formulário. Isso assegura integração com a barra de menus nativa do sistema operacional (barra global no macOS, menus nativos no Windows, GTK/Qt no Linux).
2. **Preservação de hierarquias completas e submenus em cascata**:
   Nunca achatar árvores de menus em um único nível. Preserve rigorosamente a estrutura de submenus aninhados (ex.: `Query -> Explain -> Visual Explain`, `View -> Panels`, `Database -> Engineering -> Reverse Engineer`), gerando os `TMenuItem` filhos com seus devidos separadores (`Caption = '-'`). Evite menus vazios (como menu `Edit` sem ações filhas) ou menus truncados apenas no primeiro nível.
3. **Uso prioritário de `TActionList` (`TAction`)**:
   Para comandos compartilhados entre menus principais, submenus em cascata, menus de contexto (`TPopupMenu`), barras de ferramentas (`TToolBar`) e atalhos de teclado (`ShortCut`), instancie ações em um `TActionList`. Vincule cada item de menu ou botão de ferramenta diretamente via `Action := act...`, sincronizando automaticamente legendas, atalhos e estados (Enabled/Checked). Evite código de cola manual entre cliques e eventos de menu.
4. **Barra de status nativa (`TStatusBar`)**:
   Use `TStatusBar` com `TStatusPanels` dedicados para rodapés de janelas em vez de painéis avulsos (`TPanel`) ou rótulos soltos.
5. **Menus de contexto nativos (`TPopupMenu`)**:
   Associe instâncias de `TPopupMenu` diretamente à propriedade `PopupMenu` de controles interativos (`TTreeView`, `TPageControl`, `TStringGrid` etc.), mantendo toda a hierarquia de submenus de contexto.
6. **Componentes canônicos consolidados**:
   Priorize componentes oficiais da LCL/FCL (`TSynEdit`, `TSplitter`, `TPageControl`, `TCheckListBox`, `FPCUnit`) antes de criar estruturas ad-hoc.

# Reuso de componentes ACBr (trunk2)

**Português (Brasil)** · [English](acbr-components.md) · [Voltar ao README](../README.md)

O [Pascal Anything](../README.md) usa o [Projeto ACBr](https://projetoacbr.com.br/) como camada padrão para automação brasileira: documentos fiscais eletrônicos, arquivos bancários, TEF, PIX, SPED, SAT e hardware — **sem** reescrever XML da SEFAZ ou regras CNAB no `port.pas`.

## Árvore oficial

- **SVN:** `https://svn.code.sf.net/p/acbr/code/trunk2`
- **Pacotes Lazarus:** `Pacotes/Lazarus/`
- **Ordem de instalação:** `Doctos/Bem_Vindo_ao_Trunk2.pdf`

Atualize o catálogo do agente:

`python3 scripts/sync_acbr_ecosystem.py /caminho/para/trunk2`

Arquivo no repo: [`acbr-ecosystem.json`](acbr-ecosystem.json).

## O que o `analyze` faz

Bloco `acbr` com `recommended`, `suggestedPackages`, URL do SVN e skill `acbr-reuse.md`.

## Famílias principais

| Área | Pacotes exemplo | Evite reinventar |
| --- | --- | --- |
| DFe | `ACBr_NFe`, `ACBr_CTe`, `ACBr_NFSe` | XML, webservice, eventos |
| Pagamentos | `ACBr_Boleto`, `ACBr_PIXCD`, `ACBr_TEFD` | CNAB, PIX, TEF |
| SPED/texto | `ACBr_SPED`, `ACBr_Sintegra` | Layouts Receita |
| SAT | `ACBr_SAT` | Equipamento SAT |

Detalhes de cada `.lpk`: campo `reuse` em `acbr-ecosystem.json`.

## Regras

1. Só instale os `.lpk` necessários, na ordem de dependência.
2. API HTTP: **Horse** na borda; **ACBr** nos serviços.
3. Serviço headless: considere **ACBrLib** + FFI fino.

Veja [`docs/stack.pt-BR.md`](stack.pt-BR.md) e a skill [`acbr-reuse.md`](../skills/pascal-anything/acbr-reuse.md).
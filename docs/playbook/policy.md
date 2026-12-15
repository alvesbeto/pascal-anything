---
type: Policy
title: "Pascal / Lazarus agent policy"
description: "Rules loaded on every port. The catalog stays on demand. A gated unit is not ported again."
tags:
  - policy
disposition: "Always"
generated:
  by: process:cursor-agent
  at: 2026-12-11T16:45:00Z
sources:
  - id: guru-patterns
    title: "The Catalog of Design Patterns"
    url: https://refactoring.guru/design-patterns/catalog
  - id: guru-refactoring
    title: "Catalog of Refactoring"
    url: https://refactoring.guru/refactoring/catalog
---

# Pascal / Lazarus agent policy

Load these rules on every port. Open [the index](index.md) only when a rule is not enough.

1. Read the request and the recorded signature. Search this crate and RTL/FCL/LCL before writing.
2. Public routines go in the unit `interface`. Everything else stays in the `implementation`.
3. Logic stays off the form. The form binds `TActionList`, nested `TMenuItem`s, `TPopupMenu`, and `TStatusBar`, then calls the logic unit.
4. Prefer a `record`, an enumeration, a `case`, a guard `Exit`, and `const` parameters. Add a class when the value owns memory. Add an interface or a base class only when this request contains a second implementation.
5. Leave unused: singleton, abstract factory, prototype, flyweight, visitor, and any hierarchy built for a hypothetical variant.
6. Do not change a recorded name or arity. Do not paste cases into source. Run `gate` before any cleanup that touches behavior, then run `gate` again.
7. Open `docs/playbook/index.md` only when a trigger in this policy fires and the short rule is not enough.
8. A unit `analyze` marks `gated` stays as it is. Do not bridge it again because this policy would write `port.pas` differently.

Maps: [patterns](patterns/index.md), [smells](smells/index.md), [techniques](techniques/index.md).

The catalogs are [Design Patterns](https://refactoring.guru/design-patterns/catalog) and [Refactoring](https://refactoring.guru/refactoring/catalog). Pages here are original. Spec: [Agent Playbook V1](../../spec/SPEC-agent-playbook.md).

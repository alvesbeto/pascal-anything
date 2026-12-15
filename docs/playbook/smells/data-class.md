---
type: Code Smell
title: "Data Class"
description: "A `record` plus functions in the same unit is the preferred shape. Move behavior onto a class only when the value has a lifetime."
tags:
  - recognize
  - dispensables
disposition: "Prevent"
resource: https://refactoring.guru/smells/data-class
generated:
  by: process:cursor-agent
  at: 2026-12-11T16:45:00Z
sources:
  - id: guru-data-class
    title: "Data Class"
    url: https://refactoring.guru/smells/data-class
---

# Data Class

**Agent:** A `record` plus functions in the same unit is the preferred shape. Move behavior onto a class only when the value has a lifetime.

Group: Dispensables.

Catalog: [Data Class](https://refactoring.guru/smells/data-class). This page is Pascal / Lazarus guidance for this repository. It links the catalog and does not reproduce it.

Policy: [policy](../policy.md). Spec: [Agent Playbook V1](../../../spec/SPEC-agent-playbook.md).

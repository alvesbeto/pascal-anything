---
type: Refactoring Technique
title: "Preserve Whole Object"
description: "Pass the `record` when the callee uses several of its fields. Do not pass a `TForm` into logic."
tags:
  - trigger
  - simplifying-method-calls
disposition: "Trigger"
resource: https://refactoring.guru/preserve-whole-object
generated:
  by: process:cursor-agent
  at: 2026-12-11T16:45:00Z
sources:
  - id: guru-preserve-whole-object
    title: "Preserve Whole Object"
    url: https://refactoring.guru/preserve-whole-object
---

# Preserve Whole Object

**Disposition:** Trigger

Pass the `record` when the callee uses several of its fields. Do not pass a `TForm` into logic.

Group: Simplifying method calls.

Catalog: [Preserve Whole Object](https://refactoring.guru/preserve-whole-object). This page is Pascal / Lazarus guidance for this repository. It links the catalog and does not reproduce it.

Policy: [policy](../policy.md). Spec: [Agent Playbook V1](../../../spec/SPEC-agent-playbook.md).

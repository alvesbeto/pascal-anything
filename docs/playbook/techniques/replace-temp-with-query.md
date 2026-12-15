---
type: Refactoring Technique
title: "Replace Temp with Query"
description: "A local is cheaper than a method the next reader must open. Extract a function only when two callers need the same query."
tags:
  - skip
  - composing-methods
disposition: "Skip"
resource: https://refactoring.guru/replace-temp-with-query
generated:
  by: process:cursor-agent
  at: 2026-12-11T16:45:00Z
sources:
  - id: guru-replace-temp-with-query
    title: "Replace Temp with Query"
    url: https://refactoring.guru/replace-temp-with-query
---

# Replace Temp with Query

**Disposition:** Skip

A local is cheaper than a method the next reader must open. Extract a function only when two callers need the same query.

Group: Composing methods.

Catalog: [Replace Temp with Query](https://refactoring.guru/replace-temp-with-query). This page is Pascal / Lazarus guidance for this repository. It links the catalog and does not reproduce it.

Policy: [policy](../policy.md). Spec: [Agent Playbook V1](../../../spec/SPEC-agent-playbook.md).

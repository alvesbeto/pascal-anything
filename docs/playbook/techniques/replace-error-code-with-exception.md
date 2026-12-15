---
type: Refactoring Technique
title: "Replace Error Code with Exception"
description: "Inside a unit, a failure the caller cannot continue from may be an exception. The CLI and MCP boundary keeps structured results. Do not turn those into exceptions."
tags:
  - trigger
  - simplifying-method-calls
disposition: "Trigger"
resource: https://refactoring.guru/replace-error-code-with-exception
generated:
  by: process:cursor-agent
  at: 2026-12-11T16:45:00Z
sources:
  - id: guru-replace-error-code-with-exception
    title: "Replace Error Code with Exception"
    url: https://refactoring.guru/replace-error-code-with-exception
---

# Replace Error Code with Exception

**Disposition:** Trigger

Inside a unit, a failure the caller cannot continue from may be an exception. The CLI and MCP boundary keeps structured results. Do not turn those into exceptions.

Group: Simplifying method calls.

Catalog: [Replace Error Code with Exception](https://refactoring.guru/replace-error-code-with-exception). This page is Pascal / Lazarus guidance for this repository. It links the catalog and does not reproduce it.

Policy: [policy](../policy.md). Spec: [Agent Playbook V1](../../../spec/SPEC-agent-playbook.md).

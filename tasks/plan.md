# Plan: Agent Playbook V1

Spec: [spec/SPEC-agent-playbook.md](../spec/SPEC-agent-playbook.md). Approved 2026-12-11 with storage `docs/playbook/` plus the seven rules in the skill.

## Order

1. Short policy the agent always loads (`skills/pascal-anything/SKILL.md` and `docs/playbook/policy.md`).
2. OKF indexes that point at one concept at a time.
3. One concept per catalog name, with the disposition already chosen in the spec.
4. Decision row D26 in `docs/SDD.md`. No CLI change, no README parity edit, no rewrite of `src/`.

## Risks

- A long skill section would spend the tokens the playbook exists to save. Mitigation: seven rules in the skill; detail behind `docs/playbook/index.md`.
- Copying Refactoring Guru pages would violate the spec. Mitigation: original Pascal notes and a link.
- Relative spec links from nested concepts were one directory short on the first write. Mitigation: link check after generation.

## Done when

- 22 pattern, 23 smell, and 66 technique files exist, internal links resolve, and `python3 scripts/validate_project.py` still passes.

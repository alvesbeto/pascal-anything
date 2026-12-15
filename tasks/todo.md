# Tasks: Agent Playbook V1

- [x] Task: Write the seven-rule policy into the skill and `docs/playbook/policy.md`
  - Acceptance: The skill section is the seven rules and a link to `docs/playbook/index.md`
  - Verify: `skills/pascal-anything/SKILL.md` still names every command `skill-eval` checks
  - Files: `skills/pascal-anything/SKILL.md`, `docs/playbook/policy.md`
- [x] Task: Publish one OKF concept per catalog name
  - Acceptance: 22 patterns, 23 smells, 66 techniques, each with the spec disposition
  - Verify: Relative links under `docs/playbook/` resolve; root `index.md` declares `okf_version: "0.2"`
  - Files: `docs/playbook/**`
- [x] Task: Record D26 without a CLI version bump
  - Acceptance: `docs/SDD.md` has D26; `AppVersion` in `src/pa_util.pas` stays 0.3.29
  - Verify: `python3 scripts/validate_project.py`
  - Files: `docs/SDD.md`, `spec/SPEC-agent-playbook.md`

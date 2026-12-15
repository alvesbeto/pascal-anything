# Spec: Agent Playbook for Pascal/Lazarus — V1

Status: approved

Sources read on 2026-12-11 (public pages only; no premium course):

- https://refactoring.guru/design-patterns
- https://refactoring.guru/design-patterns/catalog
- https://refactoring.guru/design-patterns/classification
- https://refactoring.guru/refactoring
- https://refactoring.guru/refactoring/catalog
- https://refactoring.guru/refactoring/techniques/organizing-data
- https://refactoring.guru/refactoring/techniques/simplifying-conditional-expressions
- https://refactoring.guru/refactoring/techniques/simplifying-method-calls
- https://refactoring.guru/refactoring/techniques/dealing-with-generalization

The course blurb on the refactoring home page says "21 code smells, 66 refactorings". The public catalog pages list 23 smell names and 66 technique names. This spec follows the public lists. Names are cited; explanations on those sites are not copied.

## Objective

Give coding agents in this repository a small, Pascal-shaped design policy so a requested Free Pascal / Lazarus change is right on the first build. The policy cuts the usual token waste: a second rewrite of a large unit, a class hierarchy with one implementation, duplicated logic, and a form that owns business rules.

The user is the agent (and the human reviewing its diff). Success is a port or a change that matches the request, matches `pascal-anything gate` when behavior is in scope, and stays inside RTL/FCL/LCL conventions already recorded in `docs/stack.md` and `docs/lazarus-gui-patterns.md`.

This version does not add patterns to the CLI. It decides which catalog entries agents may use, which Pascal idiom replaces them, and which entries they leave unused.

### Assumptions

1. One capability, one consumer: agents writing or porting Free Pascal / Lazarus in this repo. Phase 0 (capability map) does not apply.
2. The playbook is for generation and for a later, gated cleanup. It is not a new framework and not a refactor of `src/*.pas`.
3. `pascal-anything gate` is the test suite Fowler's process expects between refactoring steps. A behavior change waits until the current gate is green, then lands as its own change. Bugs in the original stay until that later change.
4. Project language stays English for the playbook. A Portuguese index is deferred.
5. Specs for this repository live under `spec/` in this repo. They do not go under the Laravel/Next template spec folder, and they do not need a Linear ticket.
6. After approval, the long catalog is an OKF v0.2 bundle agents open on demand. The always-loaded skill gets a short policy only. That split is the token saving; pasting this file into `AGENTS.md` would spend the tokens the playbook exists to save.
7. Refactoring Guru text, diagrams, and samples stay on their site. Our pages are original and Pascal-specific, with links.

## Tech Stack

- Language: Object Pascal, `{$mode objfpc}{$H+}`, Free Pascal 3.2.x
- GUI: Lazarus LCL, as in `docs/stack.md` (RTL/FCL, then LCL, then CCR / maintained packages, then a thin FFI)
- Style reference already in tree: `src/pa_util.pas` (toolkit units), `templates/lazarus/umain.pas` (forms)
- Knowledge format after approval: OKF v0.2 (Markdown, YAML frontmatter, `index.md` / `log.md`)
- No new compiler dependency, package, or widget set in V1

## Commands

Existing checks, unchanged by this spec:

```
./scripts/build.sh
pascal-anything doctor
python3 scripts/validate_project.py
pascal-anything skill-eval
```

V1 adds no CLI command. A docs-only follow-up re-runs `validate_project.py` when it touches README parity, and `skill-eval` when it touches `skills/pascal-anything/SKILL.md`.

## Project Structure

What exists today and stays:

```
src/                         CLI units (pa_*.pas)
skills/pascal-anything/      agent loop (SKILL.md, whole-app.md)
docs/stack.md                RTL/FCL/LCL order
docs/lazarus-gui-patterns.md forms, actions, assets
docs/SDD.md                  decision log (D1–D25)
pascal/<unit>_pas/src/port.pas   gate surface for a port
lazarus/                     forms and .lfm, when the app has a GUI
```

Landed after approval:

```
docs/playbook/index.md           OKF root index (okf_version: "0.2")
docs/playbook/log.md             newest-first decisions
docs/playbook/policy.md          the short always-on policy
docs/playbook/patterns/<id>.md   one concept per adopted or adapted pattern
docs/playbook/smells/<id>.md     one concept per smell the agent must recognize
docs/playbook/techniques/<id>.md one concept per technique the agent may apply
spec/SPEC-agent-playbook.md      this file
```

A concept page is loaded only when the task hits its trigger. The skill links to `docs/playbook/policy.md` and does not inline the catalog.

Port layout the policy enforces (already the project loop):

- Recorded behavior lives in a non-visual unit (`port.pas` or a sibling unit in the same crate).
- The harness calls that surface by the recorded name.
- A form binds `TAction`, menus, and controls, then calls the non-visual unit.
- One form or frame per unit. Menu trees stay nested.

## Code Style

Match the unit you are editing. Toolkit code follows `pa_util`: minimal `interface`, `const` parameters, `A` argument prefix, typed constants, functions for queries, procedures for commands. Form units follow the Lazarus templates: published controls, `TActionList`, `Menu` assigned on the form.

```pascal
unit slug;

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

type
  TSlugInput = record
    Text: string;
    MaxLen: Integer;
  end;

function Slugify(const AInput: TSlugInput): string;

implementation

function Slugify(const AInput: TSlugInput): string;
begin
  if AInput.Text = '' then
    Exit('');
  Result := LowerCase(Trim(AInput.Text));
  if (AInput.MaxLen > 0) and (Length(Result) > AInput.MaxLen) then
    SetLength(Result, AInput.MaxLen);
end;

end.
```

Conventions the playbook treats as house style:

- The `interface` section is the only API another unit may use. Helpers stay in the `implementation`.
- Closed sets are enumerations plus `case`, not a class per value.
- A `record` is the parameter object and the value object. Promote it to a `class` only when it has a lifetime you must free.
- Class fields use an `F` prefix and are reached directly inside the class. External callers use a property. A record exposes its fields.
- Interfaces (`I` prefix) appear when a second implementation is part of the current request.
- Own every `Create` with `try`/`finally` and `.Free` in the routine that owns the instance.
- Do not write `with`. Do not write `goto`. Do not comment a line that a name can carry.
- Strings in Lazarus UI code are UTF-8 (`{$H+}`).
- Lists of a known type use `Generics.Collections` when a list is actually required.

## Testing Strategy

V1 is a design spec. Its check is review against the success criteria below.

When the playbook is later written into `docs/playbook/` and the skill:

- Every pattern, smell, and technique name in this spec appears in exactly one concept, with the same disposition.
- `pascal-anything skill-eval` still passes.
- A sample port is not required to demonstrate a pattern. The slug demos stay behavior fixtures, not pattern galleries.
- Any edit to a gated crate re-runs `pascal-anything gate` on that crate. A docs-only change does not.

There is no coverage percentage. The safety net for Pascal behavior remains the recorded cases.

## Boundaries

- Always: search the crate, RTL, FCL, and LCL before writing a routine; keep the recorded signature stable; keep logic out of forms; bind shared GUI commands with `TActionList`; preserve nested menus; prefer an idiom from this spec over a new abstraction; cite the guru URL instead of copying the page.
- Ask first: a new base class or interface, a new `.lpk`, a change to CLI or MCP behavior, a bilingual README section, applying the playbook backwards across `src/*.pas`.
- Never: paste `cases.jsonl` into source; edit recordings to pass; change behavior before the current gate is green; hide business state in a singleton; add an abstract factory, visitor, or prototype "for flexibility"; flatten menus; pull in TMS, DevExpress, or another paid UI kit; copy Refactoring Guru prose or samples into the repo; load the full catalog into `AGENTS.md` or the skill body.

## How agents should use the two catalogs

Refactoring Guru splits patterns by intent (creational, structural, behavioral) and, on the classification page, by scale: idioms, then design patterns, then architectural patterns. The public design-pattern book covers the first two scales in three intent groups. It lists 22 patterns. The GoF Interpreter pattern is not in that catalog; this project does not add it.

The refactoring home page defines the process we keep: improve structure without a new feature, in small steps, with a test after each step. Code smells are triggers, not a score. Each technique has a cost, so it needs a motive in the current diff.

For an agent, the expensive failure is regenerating a file. The playbook therefore pushes composition into the first draft, and holds structural moves until `gate` is green.

Generation order for a requested change:

1. Read the request, `TASK.md`, and the recorded signature when the crate has one.
2. Search for an existing routine or an RTL/FCL/LCL type that already does the job.
3. Put the public surface in the unit `interface`. Match recorded names when the harness calls them.
4. Implement with guard clauses, records for parameter clumps, enumerations, and `case`.
5. Wire GUI only through actions and a call into that unit.
6. `build`, then `diff`, then `gate` when behavior is recorded.
7. Refactor after that gate, one smell at a time, and run `gate` again. Skip this step when the first draft is already the requested shape.

## Pattern dispositions

Disposition meanings:

- **Idiom** — express it with FPC/LCL as written here. Do not add a second implementation of the idea.
- **Trigger** — allowed only when the condition in the table is true in the current request.
- **Leave unused** — generating it spends tokens and creates a later deletion.

### Creational

| Pattern | Disposition | Pascal / Lazarus form |
| --- | --- | --- |
| Factory Method | Idiom | A function, or a `class function`, when construction branches. Callers see one name. |
| Abstract Factory | Leave unused | LCL already builds the widget family. A pair of product hierarchies duplicates controls. |
| Builder | Trigger | A filled `record` or a constructor is enough for one construction site. A builder type is allowed when several optional parts are assembled in more than one place in this request. |
| Prototype | Leave unused | Copy a `record` by assignment. Clone a component graph only when the request asks for a duplicate of an existing control tree. |
| Singleton | Leave unused | Pass a context record, or call a unit function. Process-wide constants (`AppName`) are constants, not a singleton object. Business state that the harness must replay stays in the arguments. |

### Structural

| Pattern | Disposition | Pascal / Lazarus form |
| --- | --- | --- |
| Adapter | Idiom | One unit at the boundary you were given: VCL name to LCL name, or a foreign value to the recorded Pascal value. The adapter does not grow features. |
| Bridge | Trigger | A second implementation must be required by this request (two backends both in scope). A hypothetical future backend is not a trigger. Widget-set differences stay inside LCL. |
| Composite | Idiom | `TMenuItem` trees and `TWinControl` parent/child. Keep cascaded submenus and `Caption = '-'`. |
| Decorator | Trigger | One extra behavior that must be stacked on an interface the request already has. Otherwise add a procedure. |
| Facade | Idiom | The unit `interface` is the facade. Forms call it. The next edit reads the interface, not the implementation. |
| Flyweight | Leave unused | Share images through `TImageList` (see `docs/png-imagelist.md`). Do not intern strings or widgets without a measured cost the user asked to fix. |
| Proxy | Trigger | A stand-in the request needs: lazy open of a dataset, or a harness wrapper that delegates to the port. Do not wrap a class that callers can use directly. |

### Behavioral

| Pattern | Disposition | Pascal / Lazarus form |
| --- | --- | --- |
| Chain of Responsibility | Trigger | An ordered list of procedures (validation, filters) when the request has a pipeline. One procedure per check, not a handler class per check. |
| Command | Idiom | `TAction` in a `TActionList`, shared by menu, toolbar, popup, and shortcut. A command object beyond `TAction` only when the request asks for a queue or undo. |
| Iterator | Idiom | `for..in`. A custom enumerator only when it hides a structure the caller should not walk. |
| Mediator | Trigger | The form or a data module already mediates controls. Add a separate mediator type only when two non-visual units must collaborate and neither should reference the other. |
| Memento | Trigger | An undo stack the request names. Do not snapshot objects "in case". |
| Observer | Idiom | LCL event properties (`OnClick`, `OnChange`, dataset events). Do not write a publish/subscribe bus. |
| State | Trigger | An enumeration and `case` while the set is closed. State objects only when the request asks to add transitions without editing a central `case`. |
| Strategy | Trigger | The same rule as State. A second real algorithm in this request can be an interface. One algorithm is a function. |
| Template Method | Trigger | A shared routine with procedural parameters, or a base form, only when two callers already share the same steps in the same order. |
| Visitor | Leave unused | Walk a menu or a node list with a procedure. A visitor pays for itself only on a stable heterogeneous tree that will gain operations; that tree is not the default port. |

Architectural patterns are named as a scale on the classification page and are not catalogued there. They stay out of V1.

## Smell dispositions

An agent treats a smell as a reason to choose a smaller shape while writing, or as a reason to stop and split a change. It does not open a refactoring tour on a file that already matches the request.

| Smell | Group | What the agent does |
| --- | --- | --- |
| Long Method | Bloaters | Write another procedure when the routine does a second job. Keep the recorded entry point thin. |
| Large Class | Bloaters | One type per job. A form that calculates, loads, and draws is three units: logic, data, form. |
| Primitive Obsession | Bloaters | Replace a naked code with an enumeration or a record when the value has a closed meaning. |
| Long Parameter List | Bloaters | Group a repeated clump in a `record`. Keep the recorded entry signature if the harness passes those arguments. |
| Data Clumps | Bloaters | The same record as above, shared by the routines that always take those values together. |
| Alternative Classes with Different Interfaces | OO abusers | Give the two operations the same signature before adding an adapter. |
| Refused Bequest | OO abusers | Do not subclass a form or a domain type to reuse one method. Call a unit function. |
| Switch Statements | OO abusers | One `case` on an enumeration is the preferred Pascal form. The smell is the same type test copied in several routines. |
| Temporary Field | OO abusers | Use locals. A field that is valid only during one call does not belong on the object. |
| Divergent Change | Change preventers | The unit that would change for two unrelated requests gets split along those requests. |
| Parallel Inheritance Hierarchies | Change preventers | A sign the draft grew an abstract factory. Collapse to one type plus data. |
| Shotgun Surgery | Change preventers | One concept, one unit, so a requested change edits one interface. |
| Comments | Dispensables | Rename the routine. A comment is allowed for a non-obvious invariant the name cannot hold, in English, one line. |
| Duplicate Code | Dispensables | Search first. The second copy becomes a call. |
| Data Class | Dispensables | A `record` plus functions in the same unit is the preferred shape, not an empty class. Move behavior onto a class only when the value has a lifetime. |
| Dead Code | Dispensables | Do not generate a routine the request does not call. Delete an unused routine you just added. |
| Lazy Class | Dispensables | Inline a type that only forwards to one other type. |
| Speculative Generality | Dispensables | No base class, interface, parameter, or factory whose only client is the current caller. |
| Feature Envy | Couplers | Put the routine next to the data it reads. A function in the data's unit beats a method that pulls six fields out. |
| Inappropriate Intimacy | Couplers | A form does not read another form's controls. It calls the non-visual unit. |
| Incomplete Library Class | Couplers | Prefer the FCL/LCL/CCR type. A missing helper is a unit function. A descendant class waits until you already needed that descendant for LCL reasons. |
| Message Chains | Couplers | The caller asks the owner. It does not walk `A.B.C.D` through objects it does not own. |
| Middle Man | Couplers | A unit that only forwards is inlined. The facade is the interface of the unit that does the work. |

## Technique dispositions

Agent action:

- **Write** — do this in the first draft. A later refactoring pass should not be needed for it.
- **After gate** — behavior-preserving move, one technique, then `gate` again. Allowed only on code this change owns.
- **Skip** — the Pascal idiom is smaller, or the project boundary forbids it.

Recorded entry points are a hard constraint: `Rename Method`, `Add Parameter`, and `Remove Parameter` do not apply to a name the harness calls until the recording is redone on purpose. Internal helpers may change freely.

### Composing methods

| Technique | Action | Pascal note |
| --- | --- | --- |
| Extract Method | Write | The main token saver. Name the step; leave the entry point as the sequence. |
| Inline Method | After gate | Remove a one-line wrapper the draft should not have added. |
| Extract Variable | Write | Name a boolean or a boundary check the next `if` would hide. |
| Inline Temp | Write | Drop a temporary that only holds a name you are about to return. |
| Replace Temp with Query | Skip | A local is cheaper than a method the next reader must open. Extract a function only when two callers need the same query. |
| Split Temporary Variable | Write | One temporary, one meaning. |
| Remove Assignments to Parameters | Write | Mark inputs `const` so the body cannot assign them. |
| Replace Method with Method Object | Skip | Extract Method first. A method object is a new type for a routine that should have been split. |
| Substitute Algorithm | After gate | Replacing the body can change behavior. Run `gate` after it. Do not use it to "clean" a red diff. |

### Moving features between objects

| Technique | Action | Pascal note |
| --- | --- | --- |
| Move Method | Write | Place the routine in the unit that owns the data before the first compile, not after review. |
| Move Field | After gate | Moving stored state on a class that already gates needs a fresh gate. |
| Extract Class | Write | The form/logic split. Do it before the form accumulates rules. |
| Inline Class | After gate | Delete a type that the smells Lazy Class or Middle Man already forbade. |
| Hide Delegate | Skip | Hiding a chain by adding forwarders creates Middle Man. Call the owner. |
| Remove Middle Man | Write | Call the unit that does the work. |
| Introduce Foreign Method | Trigger | One helper beside a library type you do not own, when FCL/LCL has no equivalent. |
| Introduce Local Extension | Skip | A descendant whose only purpose is a helper method. Use a unit function. |

### Organizing data

| Technique | Action | Pascal note |
| --- | --- | --- |
| Self Encapsulate Field | Skip | Inside the class, read `FName`. Properties are for callers outside the unit. |
| Replace Data Value with Object | Trigger | A field that grew its own invariants becomes a `record` (or a class if it owns memory). |
| Change Value to Reference | Trigger | Many identical mutable objects that must change together. Records stay values until that is true. |
| Change Reference to Value | Write | A small immutable clump is a `record`, returned by value. |
| Replace Array with Object | Write | A array of mixed meanings becomes a `record` with named fields. |
| Duplicate Observed Data | Write | Domain data lives in the non-visual unit. The form shows it. This is the existing layering rule. |
| Change Unidirectional Association to Bidirectional | Skip | A back-pointer couples two units. Add it only when a concrete call cannot be written the other way, and ask first. |
| Change Bidirectional Association to Unidirectional | After gate | Drop the unused back-pointer once gate is green. |
| Replace Magic Number with Symbolic Constant | Write | A typed `const` next to the routine. |
| Encapsulate Field | Write | Public class fields become private fields plus a property. Record fields stay visible. |
| Encapsulate Collection | Write | Callers add and delete through procedures. A getter does not hand out a mutable `TStringList` for the caller to free or reshuffle. |
| Replace Type Code with Class | Skip | A Pascal enumeration already names the code without a class per value. |
| Replace Type Code with Subclasses | Trigger | Same trigger as Strategy: the same `case` is duplicated and the request adds a variant. |
| Replace Type Code with State/Strategy | Trigger | Same as State / Strategy in the pattern table. |
| Replace Subclass with Fields | Write | Subclasses that only return a different constant become one type plus an enumeration or a field. |

### Simplifying conditional expressions

| Technique | Action | Pascal note |
| --- | --- | --- |
| Decompose Conditional | Write | Name the condition and each branch with a function when the boolean is not obvious. |
| Consolidate Conditional Expression | Write | Several tests with the same result become one boolean. |
| Consolidate Duplicate Conditional Fragments | Write | Code that runs on every branch moves before or after the `case`. |
| Remove Control Flag | Write | `Exit`, `Break`, and `Continue` replace a boolean that only steers the loop. |
| Replace Nested Conditional with Guard Clauses | Write | Fail and `Exit` first. The rest of the routine is the main path. |
| Replace Conditional with Polymorphism | Trigger | Only for a repeated type test, under the Strategy trigger. A single `case` stays. |
| Introduce Null Object | Trigger | `Assigned` guards repeated three or more times on the same type in this request. Otherwise keep the guard. |
| Introduce Assertion | Write | `Assert` for an internal invariant. User input and recorded arguments use a guard, not an assertion. |

### Simplifying method calls

| Technique | Action | Pascal note |
| --- | --- | --- |
| Rename Method | Write | Intention-revealing, unique in the unit. Not on a recorded entry point. |
| Add Parameter | After gate | A new argument on a recorded entry requires a new recording. Internal helpers may take what they need. |
| Remove Parameter | Write | Drop an unused parameter on a helper immediately. A recorded entry keeps its arity. |
| Separate Query from Modifier | Write | A function returns a value and does not mutate. A procedure mutates and does not pretend to be a query. The harness can call queries twice (`record --twice`). |
| Parameterize Method | Write | Two routines that differ by a value become one routine with that value. |
| Replace Parameter with Explicit Methods | Write | A parameter that selects which algorithm runs becomes two named routines. A `case` inside one routine is the weaker form when the names would help the next edit find the branch. |
| Preserve Whole Object | Trigger | Pass the `record` when the callee uses several of its fields. Do not pass a `TForm` into logic. |
| Replace Parameter with Method Call | Skip | Recorded and harness-facing routines keep their inputs visible. Hiding an input inside the callee makes the case list lie. |
| Introduce Parameter Object | Write | The record from Long Parameter List. |
| Remove Setting Method | Write | A value fixed at creation is a constructor argument or a read-only property. |
| Hide Method | Write | Implementation-only routines stay out of the `interface`. |
| Replace Constructor with Factory Method | Trigger | The constructor does more than assign fields, and callers would otherwise copy that setup. |
| Replace Error Code with Exception | Trigger | Inside a unit, a failure the caller cannot continue from may be an exception. The CLI and MCP boundary keeps structured results (`docs/SDD.md` D15). Do not turn those into exceptions. |
| Replace Exception with Test | Write | An expected empty input or a missing file check is a guard. Reserve exceptions for failures you do not branch on at every call. |

### Dealing with generalization

These wait until a second copy exists. Doing them in anticipation is Speculative Generality.

| Technique | Action | Pascal note |
| --- | --- | --- |
| Pull Up Field | After gate | Two types already share the field. |
| Pull Up Method | After gate | Two types already share the routine, and a superclass already exists for a real LCL reason. Otherwise share a unit function. |
| Pull Up Constructor Body | After gate | Same parent must already exist. |
| Push Down Method | After gate | A base routine with one caller moves to that caller. |
| Push Down Field | After gate | A base field with one reader moves with it. |
| Extract Subclass | Trigger | A subset of behavior the request must vary, and State/Strategy's trigger is met. |
| Extract Superclass | Trigger | Two concrete types already share behavior and a parent is the smallest share. A unit function still wins when there is no type identity to preserve. |
| Extract Interface | Trigger | A second implementation is in this request, or two callers depend on the same slice. One implementation does not get an interface. |
| Collapse Hierarchy | After gate | A subclass that adds nothing merges into its parent. |
| Form Template Method | Trigger | Two routines already run the same steps in the same order. |
| Replace Inheritance with Delegation | Write | The draft inherits a type it does not want whole. Hold an instance, or call a unit function, instead. |
| Replace Delegation with Inheritance | Skip | Inheriting to avoid a few forwarders recreates Refused Bequest. Keep the short delegation, or inline it. |

## Always-on policy (draft)

The later skill section should stay this short. Detail stays in the OKF pages.

1. Read the request and the recorded signature. Search this crate and RTL/FCL/LCL before writing.
2. Public routines go in the unit `interface`. Everything else stays in the `implementation`.
3. Logic stays off the form. The form binds `TActionList`, nested `TMenuItem`s, `TPopupMenu`, and `TStatusBar`, then calls the logic unit.
4. Prefer a `record`, an enumeration, a `case`, a guard `Exit`, and `const` parameters. Add a class when the value owns memory. Add an interface or a base class only when this request contains a second implementation.
5. Leave unused: singleton, abstract factory, prototype, flyweight, visitor, and any hierarchy built for a hypothetical variant.
6. Do not change a recorded name or arity. Do not paste cases into source. Run `gate` before any cleanup that touches behavior, then run `gate` again.
7. Open `docs/playbook/index.md` only when a trigger in this policy fires and the short rule is not enough.
8. A unit `analyze` marks `gated` stays as it is. Do not bridge it again because this policy would write `port.pas` differently.

## Testing the policy against this repo

These existing decisions stay in force and already match the dispositions above:

- D8 / `docs/stack.md` — RTL then LCL then CCR. That is the Incomplete Library Class rule.
- D9 and `docs/lazarus-gui-patterns.md` — Command, Composite, and Observer in LCL form.
- D15 — structured errors at the CLI boundary, so Replace Error Code with Exception stops there.
- The one-unit loop and "done = gate" — the refactoring process's test step.
- Comments rare, English only — the Comments smell, resolved by names.

V1 does not retune those documents beyond a link from the skill once the playbook exists.

## Success Criteria

- The 22 catalog patterns each have one disposition in this spec: Idiom, Trigger, or Leave unused.
- The 23 public smell names each have one agent action.
- The 66 public technique names each have one action: Write, After gate, Trigger, or Skip. Trigger counts as conditional Write.
- The always-on draft is under 40 lines and does not restate the tables.
- No disposition tells an agent to flatten a menu, to put business rules on a form, to introduce a commercial widget, to edit `cases.jsonl`, or to replace CLI error JSON with exceptions.
- A reviewer can reject a future port that adds a pattern marked Leave unused without a written exception in the crate `TASK.md`.
- The OKF bundle and the skill link are in the tree. `docs/playbook/index.md` is the entry. The skill section stays the seven rules.

## Out of Scope (Deferred)

- OKF pages and the skill edit — they implement this spec after approval.
- Rewriting `src/*.pas` or the slug demos to showcase patterns.
- A tool that rewrites Pascal automatically from smell names.
- GoF Interpreter, and architectural patterns the classification page does not list.
- The paid Java/C#/PHP course samples.
- A Portuguese translation of the playbook.
- Applying the policy as a bulk refactor of existing crates.
- New CLI flags, new gate checks, or new dependencies.

## Resolved

Approved 2026-12-11.

1. The dispositions in this spec are the V1 contract.
2. The long form lives in `docs/playbook/` (OKF v0.2). The seven rules live in `skills/pascal-anything/SKILL.md`.
3. `docs/SDD.md` records D26 with the bundle. The CLI version was not bumped.

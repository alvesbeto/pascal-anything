# Techniques

Sixty-six public techniques. Write means do it in the first draft. After gate means one behavior-preserving edit, then gate again.

## Composing methods

- [Extract Method](extract-method.md) — Write
- [Inline Method](inline-method.md) — After gate
- [Extract Variable](extract-variable.md) — Write
- [Inline Temp](inline-temp.md) — Write
- [Replace Temp with Query](replace-temp-with-query.md) — Skip
- [Split Temporary Variable](split-temporary-variable.md) — Write
- [Remove Assignments to Parameters](remove-assignments-to-parameters.md) — Write
- [Replace Method with Method Object](replace-method-with-method-object.md) — Skip
- [Substitute Algorithm](substitute-algorithm.md) — After gate

## Moving features between objects

- [Move Method](move-method.md) — Write
- [Move Field](move-field.md) — After gate
- [Extract Class](extract-class.md) — Write
- [Inline Class](inline-class.md) — After gate
- [Hide Delegate](hide-delegate.md) — Skip
- [Remove Middle Man](remove-middle-man.md) — Write
- [Introduce Foreign Method](introduce-foreign-method.md) — Trigger
- [Introduce Local Extension](introduce-local-extension.md) — Skip

## Organizing data

- [Self Encapsulate Field](self-encapsulate-field.md) — Skip
- [Replace Data Value with Object](replace-data-value-with-object.md) — Trigger
- [Change Value to Reference](change-value-to-reference.md) — Trigger
- [Change Reference to Value](change-reference-to-value.md) — Write
- [Replace Array with Object](replace-array-with-object.md) — Write
- [Duplicate Observed Data](duplicate-observed-data.md) — Write
- [Change Unidirectional Association to Bidirectional](change-unidirectional-association-to-bidirectional.md) — Skip
- [Change Bidirectional Association to Unidirectional](change-bidirectional-association-to-unidirectional.md) — After gate
- [Replace Magic Number with Symbolic Constant](replace-magic-number-with-symbolic-constant.md) — Write
- [Encapsulate Field](encapsulate-field.md) — Write
- [Encapsulate Collection](encapsulate-collection.md) — Write
- [Replace Type Code with Class](replace-type-code-with-class.md) — Skip
- [Replace Type Code with Subclasses](replace-type-code-with-subclasses.md) — Trigger
- [Replace Type Code with State/Strategy](replace-type-code-with-state-strategy.md) — Trigger
- [Replace Subclass with Fields](replace-subclass-with-fields.md) — Write

## Simplifying conditional expressions

- [Decompose Conditional](decompose-conditional.md) — Write
- [Consolidate Conditional Expression](consolidate-conditional-expression.md) — Write
- [Consolidate Duplicate Conditional Fragments](consolidate-duplicate-conditional-fragments.md) — Write
- [Remove Control Flag](remove-control-flag.md) — Write
- [Replace Nested Conditional with Guard Clauses](replace-nested-conditional-with-guard-clauses.md) — Write
- [Replace Conditional with Polymorphism](replace-conditional-with-polymorphism.md) — Trigger
- [Introduce Null Object](introduce-null-object.md) — Trigger
- [Introduce Assertion](introduce-assertion.md) — Write

## Simplifying method calls

- [Rename Method](rename-method.md) — Write
- [Add Parameter](add-parameter.md) — After gate
- [Remove Parameter](remove-parameter.md) — Write
- [Separate Query from Modifier](separate-query-from-modifier.md) — Write
- [Parameterize Method](parameterize-method.md) — Write
- [Replace Parameter with Explicit Methods](replace-parameter-with-explicit-methods.md) — Write
- [Preserve Whole Object](preserve-whole-object.md) — Trigger
- [Replace Parameter with Method Call](replace-parameter-with-method-call.md) — Skip
- [Introduce Parameter Object](introduce-parameter-object.md) — Write
- [Remove Setting Method](remove-setting-method.md) — Write
- [Hide Method](hide-method.md) — Write
- [Replace Constructor with Factory Method](replace-constructor-with-factory-method.md) — Trigger
- [Replace Error Code with Exception](replace-error-code-with-exception.md) — Trigger
- [Replace Exception with Test](replace-exception-with-test.md) — Write

## Dealing with generalization

- [Pull Up Field](pull-up-field.md) — After gate
- [Pull Up Method](pull-up-method.md) — After gate
- [Pull Up Constructor Body](pull-up-constructor-body.md) — After gate
- [Push Down Method](push-down-method.md) — After gate
- [Push Down Field](push-down-field.md) — After gate
- [Extract Subclass](extract-subclass.md) — Trigger
- [Extract Superclass](extract-superclass.md) — Trigger
- [Extract Interface](extract-interface.md) — Trigger
- [Collapse Hierarchy](collapse-hierarchy.md) — After gate
- [Form Template Method](form-template-method.md) — Trigger
- [Replace Inheritance with Delegation](replace-inheritance-with-delegation.md) — Write
- [Replace Delegation with Inheritance](replace-delegation-with-inheritance.md) — Skip

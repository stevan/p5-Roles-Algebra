# Role Algebra Conformance Test Suite — Design Specification

## 1. Purpose

This test suite determines two things:

1. **Is the algebra reflective of existing practice?** If established
   CPAN role implementations pass the composition algebra tests, the
   algebra in ROLE_ALGEBRA.md accurately models what the Perl
   ecosystem already does. If they diverge, the algebra may need
   adjustment.

2. **What are the conformance levels of CPAN role modules?** Each
   module is measured on two dimensions: coverage (what percentage
   of the algebra it attempts) and correctness (of what it attempts,
   what percentage matches the algebra).

Once this data is gathered and any algebra adjustments are made, the
test suite can also be used to generate a conformance test suite for
Perl 5 core's `feature 'class'` role implementation.

---

## 2. Scope

### Target Modules

| Module | Role System | Field System | Class System |
|--------|------------|--------------|--------------|
| Moose / Moose::Role | Full | `has` (attributes) | Full |
| Moo / Moo::Role | Full | `has` (attributes) | Full |
| Role::Tiny | Roles only | None | None (plain packages) |
| Object::Pad | Full | `field` keyword | Full |

### Source Documents

- **ROLE_ALGEBRA.md** — The algebra specification being tested
- **SLOTS-TEST.md** — Conformance tests for the content-hash algebra
  (SLOTS.md), used as inspiration but rewritten for origin-based
  identity

### Key Adaptation: Content-Hash vs Origin-Based Identity

SLOTS-TEST.md tests a content-hash algebra where two methods with
identical bodies compose idempotently regardless of origin.
ROLE_ALGEBRA.md uses origin-based identity where two methods conflict
if and only if they originate from different stashes, regardless of
body content. This changes the meaning of several test categories:

- "Same value, different origin" → conflict (not idempotent)
- "Different value, same origin" → impossible (same stash = same method)
- Diamond dedup is by origin, not by hash
- Conflict sets are flat (origin sets), not binary trees

---

## 3. Test Structure

### Directory Layout

```
t/
  moose/
    01-method-identity.t
    02-method-conflict.t
    03-method-conflict-absorption.t
    04-method-requirements.t
    05-field-identity.t
    06-field-conflict.t
    07-algebraic-properties.t
    08-diamond-composition.t
    09-resolution-basic.t
    10-resolution-inherited.t
    11-resolution-accessors.t
    12-resolution-errors.t
    13-aliases-excludes.t
    14-does-DOES.t
  moo/
    (same filenames)
  role-tiny/
    (same filenames)
  object-pad/
    (same filenames)
```

### Principles

- **Self-contained.** Every test file defines its own roles and
  classes inline (in BEGIN blocks where needed). No shared test
  libraries.
- **Independently runnable.** Each test file can be run in isolation
  with `prove`.
- **Plain TAP.** All tests use `Test::More` and produce standard TAP
  output.
- **Duplicated fixtures.** Role/class definitions are duplicated
  across files rather than shared. Each test stands alone.
- **Identical naming.** The same filenames appear in every module
  directory, making cross-module comparison trivial.

### Coverage per Module

| File | Moose | Moo | Role::Tiny | Object::Pad |
|------|-------|-----|------------|-------------|
| 01-method-identity | Y | Y | Y | Y |
| 02-method-conflict | Y | Y | Y | Y |
| 03-method-conflict-absorption | Y | Y | Y | Y |
| 04-method-requirements | Y | Y | Y | Y |
| 05-field-identity | Y | N/A | N/A | Y |
| 06-field-conflict | Y | N/A | N/A | Y |
| 07-algebraic-properties | Y | Y | Y | Y |
| 08-diamond-composition | Y | Y | Y | Y |
| 09-resolution-basic | Y | Y | Y | Y |
| 10-resolution-inherited | Y | Y | N/A | Y |
| 11-resolution-accessors | Y | Y | N/A | Y |
| 12-resolution-errors | Y | Y | Y | Y |
| 13-aliases-excludes | Y | N/A | N/A | N/A |
| 14-does-DOES | Y | Y | Y | Y |

Files marked N/A contain `plan skip_all => 'reason'` and produce
no test output for that module.

---

## 4. Test Cases

### 4.1 `01-method-identity.t` — Required is identity; same-origin is idempotent

Tests ROLE_ALGEBRA.md section 4.2-4.4.

**M-ID-1: Required + Required -> Required**
Two roles both require the same method. Composed result still
requires it.
```
role RReqA { method foo; }
role RReqB { method foo; }
class C :does(RReqA) :does(RReqB) { }
# -> error: foo still required (not satisfied)
```

**M-ID-2: Required + Defined -> Defined**
One role requires, another provides. Requirement satisfied.
```
role RReq { method foo; }
role RDef { method foo { "RDef" } }
class C :does(RReq) :does(RDef) { }
# -> C->new->foo eq "RDef"
```

**M-ID-3: Defined + Required -> Defined (reverse order)**
Same as M-ID-2 but composed in opposite order. Result identical.
```
class C :does(RDef) :does(RReq) { }
# -> C->new->foo eq "RDef"
```

**M-ID-4: Same-origin Defined + Defined -> idempotent (diamond)**
Two roles that both consumed a common base role. The shared method
has the same origin and composes without conflict.
```
role RBase { method foo { "RBase" } }
role RLeft :does(RBase) { method left { "left" } }
role RRight :does(RBase) { method right { "right" } }
class C :does(RLeft) :does(RRight) { }
# -> C->new->foo eq "RBase", no conflict
```

**M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged)**
A Required method composed with an already-Conflicted slot leaves
the conflict intact — Required is identity.
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role RReq { method foo; }
class C :does(RA) :does(RB) :does(RReq) { }
# -> foo is still conflicted (RA vs RB), not satisfied by Req
```

**M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged)**
Reverse of M-ID-5. Same result.

---

### 4.2 `02-method-conflict.t` — Different origins produce conflicts

Tests ROLE_ALGEBRA.md section 4.3.

**M-CON-1: Simple two-role conflict**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
class C :does(RA) :does(RB) { }
# -> error: method foo conflicts between RA and RB
```

**M-CON-2: Conflict with disjoint methods preserved**
```
role RA { method foo { "RA" } method bar { "RA" } }
role RB { method foo { "RB" } method baz { "RB" } }
class C :does(RA) :does(RB) { method foo { "C" } }
# -> foo resolved by C, bar from RA, baz from RB
```

**M-CON-3: Two independent conflicts in one composition**
```
role RA { method foo { "RA" } method bar { "RA" } }
role RB { method foo { "RB" } method bar { "RB" } }
class C :does(RA) :does(RB) { }
# -> error: both foo and bar conflict
```

**M-CON-4: Three roles, conflict only where origins differ**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role RC { method bar { "RC" } }
class C :does(RA) :does(RB) :does(RC) { method foo { "C" } }
# -> foo resolved, bar from RC, no conflict on bar
```

**M-CON-5: Disjoint roles — no conflict**
```
role RA { method foo { "RA" } }
role RB { method bar { "RB" } }
class C :does(RA) :does(RB) { }
# -> C->new->foo eq "RA", C->new->bar eq "RB"
```

---

### 4.3 `03-method-conflict-absorption.t` — Conflicted absorbs further composition

Tests ROLE_ALGEBRA.md section 4.4 (Conflicted absorbs).

**M-ABS-1: Third provider compounds, doesn't resolve**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role RC { method foo { "RC" } }
class C :does(RA) :does(RB) :does(RC) { }
# -> error: foo conflicts between RA, RB, and RC (three origins)
```

**M-ABS-2: Conflicted + Defined from new origin -> larger conflict**
Same as M-ABS-1 but verifying that the third role's method doesn't
accidentally "win."

**M-ABS-3: Conflicted composed with empty role -> conflict persists**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role REmpty { }
class C :does(RA) :does(RB) :does(REmpty) { }
# -> foo still conflicted between RA and RB
```

**M-ABS-4: Four roles all providing same method -> four-origin conflict**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role RC { method foo { "RC" } }
role RD { method foo { "RD" } }
class C :does(RA) :does(RB) :does(RC) :does(RD) { }
# -> foo conflicts between all four origins
```

---

### 4.4 `04-method-requirements.t` — Required propagation and satisfaction

Tests ROLE_ALGEBRA.md section 4.4-4.5.

**M-REQ-1: Single requirement satisfied by another role**
```
role RReq { method foo; method uses_foo { $self->foo } }
role RProv { method foo { "provided" } }
class C :does(RReq) :does(RProv) { }
# -> C->new->foo eq "provided", C->new->uses_foo eq "provided"
```

**M-REQ-2: Requirement unsatisfied -> error**
```
role RReq { method foo; }
class C :does(RReq) { }
# -> error: foo required but not provided
```

**M-REQ-3: Requirement satisfied by class method**
```
role RReq { method foo; }
class C :does(RReq) { method foo { "C" } }
# -> OK, C->new->foo eq "C"
```

**M-REQ-4: Multiple requirements, all satisfied**
```
role RReq { method foo; method bar; }
role RProv { method foo { "f" } method bar { "b" } }
class C :does(RReq) :does(RProv) { }
# -> both satisfied
```

**M-REQ-5: Multiple requirements, some unsatisfied**
```
role RReq { method foo; method bar; }
role RProv { method foo { "f" } }
class C :does(RReq) :does(RProv) { }
# -> error: bar required but not provided
```

**M-REQ-6: Mutual satisfaction (circular requirements)**
```
role RA { method foo; method bar { "RA::bar" } }
role RB { method bar; method foo { "RB::foo" } }
class C :does(RA) :does(RB) { }
# -> foo from RB, bar from RA, no requirements left
```

**M-REQ-7: Requirement meets a conflict (NOT satisfied)**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role RReq { method foo; }
class C :does(RA) :does(RB) :does(RReq) { }
# -> foo is Conflicted, Req doesn't help. Still an error.
```

**M-REQ-8: Requirement propagates through role-into-role**
```
role RReq { method foo; }
role RMiddle :does(RReq) { method bar { "middle" } }
# RMiddle still requires foo
class C :does(RMiddle) { }
# -> error: foo required but not provided
```

**M-REQ-9: Conflicted implies requirement — resolved by consumer**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
class C :does(RA) :does(RB) { method foo { "C" } }
# -> OK, conflict resolved by C's explicit foo
```

---

### 4.5 `05-field-identity.t` — Same-origin field is idempotent

Tests ROLE_ALGEBRA.md section 5.2-5.3. Moose and Object::Pad only;
skip for Moo and Role::Tiny.

**F-ID-1: Diamond — same field through two paths**
```
role RBase { field $x; }
role RLeft :does(RBase) { }
role RRight :does(RBase) { }
class C :does(RLeft) :does(RRight) { }
# -> $x exists once, no conflict
```

**F-ID-2: Diamond with additional fields per branch**
```
role RBase { field $shared; }
role RLeft :does(RBase) { field $left_only; }
role RRight :does(RBase) { field $right_only; }
class C :does(RLeft) :does(RRight) { }
# -> $shared once, $left_only once, $right_only once
```

---

### 4.6 `06-field-conflict.t` — Different-origin fields always conflict

Tests ROLE_ALGEBRA.md section 5.2-5.5. Moose and Object::Pad only;
skip for Moo and Role::Tiny.

**F-CON-1: Two roles declare same-named field**
```
role RA { field $x; }
role RB { field $x; }
class C :does(RA) :does(RB) { }
# -> error: field $x conflicts between RA and RB
```

**F-CON-2: Field conflict is unresolvable by class**
```
role RA { field $x; }
role RB { field $x; }
class C :does(RA) :does(RB) { field $x; }
# -> still error (class's $x is a third origin, doesn't resolve)
```

**F-CON-3: Field conflict + method conflict reported together**
```
role RA { field $x; method foo { "RA" } }
role RB { field $x; method foo { "RB" } }
class C :does(RA) :does(RB) { }
# -> errors for both $x and foo
```

**F-CON-4: Field conflict but methods compose fine**
```
role RA { field $x; method foo { "RA" } }
role RB { field $x; method bar { "RB" } }
class C :does(RA) :does(RB) { }
# -> error on $x only, methods are fine
```

---

### 4.7 `07-algebraic-properties.t` — Associativity, commutativity, idempotency

Tests ROLE_ALGEBRA.md section 6 and 13.

**ALG-1: Commutativity — composition order doesn't affect conflict detection**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
# compose(RA, RB) and compose(RB, RA) both produce conflict on foo
# Neither order silently "wins"
```

**ALG-2: Associativity — grouping doesn't matter**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role RC { method foo { "RC" } }
# (RA+RB)+RC and RA+(RB+RC) both produce same conflict set {RA, RB, RC}
```
Tested via composite roles to control grouping.

**ALG-3: Idempotency — composing a role with itself**
```
role RA { method foo { "RA" } }
class C :does(RA) :does(RA) { }
# -> no conflict, foo from RA
```
Some modules may reject duplicate :does; document behavior.

**ALG-4: Empty role is identity**
```
role REmpty { }
role RA { method foo { "RA" } }
class C :does(RA) :does(REmpty) { }
# -> C->new->foo eq "RA", no change
```

**ALG-5: Commutativity of requirement satisfaction**
```
role RReq { method foo; }
role RProv { method foo { "prov" } }
# :does(RReq, RProv) and :does(RProv, RReq) both satisfy foo
```

---

### 4.8 `08-diamond-composition.t` — Diamond through multiple paths

Tests ROLE_ALGEBRA.md section 6.3.

**DIA-1: Classic diamond — no conflict**
```
role RBase { method m { "base" } }
role RLeft :does(RBase) { method left { "L" } }
role RRight :does(RBase) { method right { "R" } }
class C :does(RLeft) :does(RRight) { }
# -> m from RBase (idempotent), left, right all present
```

**DIA-2: Diamond — one branch overrides**
```
role RBase { method m { "base" } }
role RLeft :does(RBase) { method m { "left" } }
role RRight :does(RBase) { }
class C :does(RLeft) :does(RRight) { }
# -> m conflicts: RLeft origin vs RBase origin (through RRight)
```

**DIA-3: Diamond — both branches override, different implementations**
```
role RBase { method m { "base" } }
role RLeft :does(RBase) { method m { "left" } }
role RRight :does(RBase) { method m { "right" } }
class C :does(RLeft) :does(RRight) { }
# -> m conflicts: RLeft vs RRight
```

**DIA-4: Diamond — neither branch overrides**
```
role RBase { method m { "base" } }
role RLeft :does(RBase) { }
role RRight :does(RBase) { }
class C :does(RLeft) :does(RRight) { }
# -> m from RBase, no conflict (same origin)
```

**DIA-5: Deep diamond — three levels**
```
role RBase { method m { "base" } }
role RMid :does(RBase) { }
role RLeft :does(RMid) { }
role RRight :does(RMid) { }
class C :does(RLeft) :does(RRight) { }
# -> m from RBase, no conflict through any depth
```

**DIA-6: Diamond with fields (Moose, Object::Pad only)**
```
role RBase { field $x; method m { "base" } }
role RLeft :does(RBase) { }
role RRight :does(RBase) { }
class C :does(RLeft) :does(RRight) { }
# -> $x once, m once, no conflicts
```

---

### 4.9 `09-resolution-basic.t` — Class explicit method resolves

Tests ROLE_ALGEBRA.md section 8.1-8.3.

**RES-1: Class method resolves conflict**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
class C :does(RA) :does(RB) { method foo { "C" } }
# -> C->new->foo eq "C"
```

**RES-2: Class method satisfies requirement**
```
role RReq { method foo; }
class C :does(RReq) { method foo { "C" } }
# -> C->new->foo eq "C"
```

**RES-3: Class method overrides role method (precedence, not conflict resolution)**
```
role RA { method foo { "RA" } }
class C :does(RA) { method foo { "C" } }
# -> C->new->foo eq "C"
```

**RES-4: Partial resolution — one conflict resolved, another left**
```
role RA { method foo { "RA" } method bar { "RA" } }
role RB { method foo { "RB" } method bar { "RB" } }
class C :does(RA) :does(RB) { method foo { "C" } }
# -> foo resolved, bar still conflicts -> error
```

**RES-5: Role resolves sub-role conflict**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role RC :does(RA) :does(RB) { method foo { "RC" } }
class C :does(RC) { }
# -> C->new->foo eq "RC", no conflict
```

---

### 4.10 `10-resolution-inherited.t` — Inherited method behavior

Tests ROLE_ALGEBRA.md section 8.3.1. Skip for Role::Tiny (no
class system).

**RES-INH-1: Inherited method satisfies Required**
```
role RReq { method foo; }
class Base { method foo { "Base" } }
class C :isa(Base) :does(RReq) { }
# -> OK, foo requirement satisfied by inheritance
```

**RES-INH-2: Inherited method does NOT resolve Conflicted**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
class Base { method foo { "Base" } }
class C :isa(Base) :does(RA) :does(RB) { }
# -> error: foo conflicts, inherited method doesn't resolve
```

**RES-INH-3: Role method takes precedence over inherited**
```
role RA { method foo { "RA" } }
class Base { method foo { "Base" } }
class C :isa(Base) :does(RA) { }
# -> C->new->foo eq "RA" (flattening property)
```

---

### 4.11 `11-resolution-accessors.t` — Generated accessors and resolution

Tests ROLE_ALGEBRA.md section 8.1 and 3.2. Moose and Object::Pad
have full tests. Moo has partial. Skip for Role::Tiny.

**RES-ACC-1: Generated accessor does NOT resolve conflict**
```
role RA { method x { "RA" } }
role RB { method x { "RB" } }
class C :does(RA) :does(RB) { field $x :reader; }
# -> :reader generates method x, but it's not explicit -> error
```

**RES-ACC-2: Explicit method resolves where accessor wouldn't**
```
role RA { method x { "RA" } }
role RB { method x { "RB" } }
class C :does(RA) :does(RB) { method x { "C" } }
# -> OK, explicit method resolves
```

**RES-ACC-3: Two fields generating same accessor name -> construction-time conflict**
```
class C {
    field $x :reader;
    field @x :reader;
}
# -> error: method x conflicts between two generated accessors
```

---

### 4.12 `12-resolution-errors.t` — Multiple errors reported together

Tests ROLE_ALGEBRA.md section 8.4-8.5.

**RES-ERR-1: Multiple unresolved conflicts reported at once**
```
role RA { method foo { "RA" } method bar { "RA" } }
role RB { method foo { "RB" } method bar { "RB" } }
class C :does(RA) :does(RB) { }
# -> error message mentions BOTH foo and bar (not just the first)
```

**RES-ERR-2: Mixed errors — conflict + unsatisfied requirement**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
role RReq { method bar; }
class C :does(RA) :does(RB) :does(RReq) { }
# -> errors for foo (conflict) AND bar (unsatisfied)
```

**RES-ERR-3: Field + method errors together (Moose, Object::Pad)**
```
role RA { field $x; method foo { "RA" } }
role RB { field $x; method foo { "RB" } }
class C :does(RA) :does(RB) { }
# -> errors for both $x and foo
```

---

### 4.13 `13-aliases-excludes.t` — Pre-composition transforms

Tests ROLE_ALGEBRA.md section 12. Moose only for now.

Note: Moose uses `-alias` and `-excludes` inside `with`, not
separate class attributes. The semantics are the same.

**AE-1: Exclude turns Defined into Required**
```
role RA { method foo { "RA" } method bar { "RA" } }
class C :does(RA) :excludes(RA::foo) { method foo { "C" } }
# -> foo from C (satisfies the new requirement), bar from RA
```

**AE-2: Alias adds method under new name**
```
role RA { method foo { "RA" } }
class C :does(RA) :aliases(RA::foo => ra_foo) { }
# -> C->new->foo eq "RA", C->new->ra_foo eq "RA"
```

**AE-3: Alias + exclude combo**
```
role RA { method foo { "RA" } }
role RB { method foo { "RB" } }
class C :does(RA) :does(RB)
        :aliases(RA::foo => ra_foo) :excludes(RA::foo) {
    method foo { "C" }
}
# -> foo from C (resolves), ra_foo from RA's original
```

**AE-4: Exclude without providing replacement -> error**
```
role RA { method foo { "RA" } }
class C :does(RA) :excludes(RA::foo) { }
# -> error: foo is now Required but not provided
```

---

### 4.14 `14-does-DOES.t` — Nominal vs structural checks

Tests ROLE_ALGEBRA.md section 11.

**DD-1: `->does` returns true for directly composed role**
```
role RA { method foo { "RA" } }
class C :does(RA) { }
# -> C->new->does('RA') is true
```

**DD-2: `->does` returns true transitively**
```
role RBase { method foo { "base" } }
role RMid :does(RBase) { }
class C :does(RMid) { }
# -> C->new->does('RMid') is true
# -> C->new->does('RBase') is true
```

**DD-3: `->DOES` returns true when contract intact**
```
role RA { method foo { "RA" } }
class C :does(RA) { }
# -> C->new->DOES('RA') is true (foo dispatches to RA's impl)
```

**DD-4: `->DOES` returns false when method overridden**
```
role RA { method foo { "RA" } }
class C :does(RA) { method foo { "C" } }
# -> C->new->does('RA') is true (nominal)
# -> C->new->DOES('RA') is false (foo's origin is now C, not RA)
```

**DD-5: `->DOES` returns false when subclass overrides**
```
role RA { method foo { "RA" } }
class Base :does(RA) { }
class Child :isa(Base) { method foo { "Child" } }
# -> Child->new->does('RA') is true (inherited declaration)
# -> Child->new->DOES('RA') is false (foo overridden)
```

**DD-6: `->DOES` with Required — any impl satisfies**
```
role RReq { method foo; }
class C :does(RReq) { method foo { "C" } }
# -> C->new->DOES('RReq') is true (Required only needs *some* impl)
```

---

## 5. Module-Specific Adaptation Notes

### 5.1 Moose (`t/moose/`)

Most complete coverage — all 14 test files apply.

- Roles: `package RoleName { use Moose::Role; ... }`
- Classes: `package ClassName { use Moose; ... }`
- Required methods: `requires 'foo'`
- Fields: `has 'x' => (is => 'ro')`
- Composition: `with 'RoleName'`
- Inheritance: `extends 'BaseClass'`
- Aliases/excludes: Inside `with` statement:
  ```perl
  with 'RA' => { -alias => { foo => 'ra_foo' }, -excludes => ['foo'] };
  ```
- `->does` and `->DOES` both available

Known expected divergences:
- Croaks on first conflict (12-resolution-errors will show non-conformance)
- No explicit/accessor distinction for resolution power (11-resolution-accessors will diverge)
- Moose attributes (`has`) are not true fields — field conflict detection (06) may be absent

### 5.2 Moo (`t/moo/`)

Files 01-04, 07-12, 14 apply. Fields (05, 06) skipped — Moo's
`has` is an attribute system without field-level conflict detection.
No aliases/excludes (13 skipped).

- Roles: `package RoleName { use Moo::Role; ... }`
- Classes: `package ClassName { use Moo; ... }`
- Required methods: `requires 'foo'`
- Fields: `has x => (is => 'ro')`
- Composition: `with 'RoleName'`
- Inheritance: `extends 'BaseClass'`
- Delegates role composition to Role::Tiny under the hood

Known expected divergences:
- Field conflict detection may be absent
- Error reporting likely croak-on-first

### 5.3 Role::Tiny (`t/role-tiny/`)

Files 01-04, 07, 08, 09, 12, 14 apply. No fields (05, 06 skipped).
No inheritance (10 skipped). No accessors (11 skipped). No
aliases/excludes (13 skipped).

- Roles: `package RoleName { use Role::Tiny; ... }`
- Application: `package ClassName { use Role::Tiny::With; with 'RoleName'; ... }`
- Required methods: `requires 'foo'`
- No field system
- No built-in class system — tests use plain Perl packages

Known expected divergences:
- No field support
- Diamond dedup mechanism may differ
- Error reporting style

### 5.4 Object::Pad (`t/object-pad/`)

Files 01-10, 12, 14 apply. No aliases/excludes (13 skipped).
Accessor tests (11) apply.

- Roles: `role RoleName { ... }`
- Classes: `class ClassName { ... }`
- Required methods: `method foo;` (bodyless stub)
- Fields: `field $x`; accessors via `:reader`, `:writer`
- Composition: `:does(RoleName)`
- Inheritance: `:isa(BaseClass)`
- Closest to Perl 5 core syntax

Known expected divergences:
- Object::Pad is actively evolving
- Diamond field dedup may or may not work
- `->DOES` structural semantics may differ from spec

---

## 6. Conformance Reporting

### 6.1 Coverage Dimension

What percentage of the 14 test files a module attempts (non-skipped).

| Module | Applicable Files | Coverage |
|--------|-----------------|----------|
| Moose | 14/14 | 100% |
| Moo | ~10/14 | ~71% |
| Role::Tiny | ~9/14 | ~64% |
| Object::Pad | ~12/14 | ~86% |

### 6.2 Correctness Dimension

Of the applicable files, what percentage of individual test cases
pass. Reported per-file for granular comparison.

### 6.3 Conformance Tiers

Results are categorized into three tiers:

1. **Core algebra** (files 01-08) — The composition algebra itself.
   This is what must match if we claim the algebra reflects practice.

2. **Resolution** (files 09-12) — Policy layer. Divergence here is
   expected and informative but doesn't invalidate the algebra.

3. **Extended features** (files 13-14) — Module-specific
   capabilities. Informative for completeness.

This allows statements like "Role::Tiny is 100% conformant on core
algebra but doesn't cover resolution or fields."

### 6.4 Analysis Approach

For now, analysis is done by hand: run `prove t/<module>/` for each
module, compare TAP output across directories using the consistent
file naming. A TAP-parsing report generator may be added later if
results are not clear enough.

---

## 7. Expected Outcomes

| Question | How the tests answer it |
|----------|------------------------|
| Is the algebra reflective of existing practice? | If Moose passes the core algebra tests (01-08), the algebra accurately models established behavior |
| Where do modules diverge from each other? | Identical test files across directories — diff the TAP output |
| Where does the algebra go beyond current practice? | Tests that all modules fail (e.g., all-at-once error reporting) indicate spec features that are new |
| What's the conformance baseline for Perl 5 core? | Object::Pad results preview what core will need to implement or change |

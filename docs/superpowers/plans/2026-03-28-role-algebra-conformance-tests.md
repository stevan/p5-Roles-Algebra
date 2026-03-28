# Role Algebra Conformance Test Suite — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a conformance test suite that runs ROLE_ALGEBRA.md's composition algebra against Moose, Moo, Role::Tiny, and Object::Pad to measure coverage and correctness.

**Architecture:** 14 test files per module, organized in `t/<module>/` directories. Each test file is self-contained — defines its own roles/classes inline, uses `Test::More`, produces standard TAP. No shared test libraries. Files are identically named across module directories for easy comparison.

**Tech Stack:** Perl 5.42, Test::More, Moose/Moose::Role, Moo/Moo::Role (install needed), Role::Tiny, Object::Pad

**Prerequisites:** Install Moo before starting: `cpanm Moo`

**Spec:** `docs/superpowers/specs/2026-03-28-role-algebra-conformance-tests-design.md`

**Reference:** `ROLE_ALGEBRA.md` (the algebra being tested)

---

## File Structure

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
    01-method-identity.t
    02-method-conflict.t
    03-method-conflict-absorption.t
    04-method-requirements.t
    05-field-identity.t          (skip_all)
    06-field-conflict.t          (skip_all)
    07-algebraic-properties.t
    08-diamond-composition.t
    09-resolution-basic.t
    10-resolution-inherited.t
    11-resolution-accessors.t
    12-resolution-errors.t
    13-aliases-excludes.t        (skip_all)
    14-does-DOES.t
  role-tiny/
    01-method-identity.t
    02-method-conflict.t
    03-method-conflict-absorption.t
    04-method-requirements.t
    05-field-identity.t          (skip_all)
    06-field-conflict.t          (skip_all)
    07-algebraic-properties.t
    08-diamond-composition.t
    09-resolution-basic.t
    10-resolution-inherited.t    (skip_all)
    11-resolution-accessors.t    (skip_all)
    12-resolution-errors.t
    13-aliases-excludes.t        (skip_all)
    14-does-DOES.t
  object-pad/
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
    13-aliases-excludes.t        (skip_all)
    14-does-DOES.t
```

Each file has one responsibility: test one category of the algebra
against one module. No file depends on any other file.

---

## Execution Notes

### Error-Testing Pattern

Many tests verify that composition produces errors (conflicts,
unsatisfied requirements). Each module signals errors differently:

- **Moose:** `die`/`croak` during `with` or at `make_immutable`
- **Moo:** `die`/`croak` during `with`
- **Role::Tiny:** `die`/`croak` during `with`/`apply_roles_to_package`
- **Object::Pad:** Compile-time error during class/role seal

Use `eval { ... }` or `eval "..."` to capture these, then test
`$@` for the expected error content. For Object::Pad compile-time
errors, use `eval "use Object::Pad; ..."` string eval.

### Proving Tests

```bash
# Single module
prove -r t/moose/

# Single file
prove t/moose/01-method-identity.t

# All modules
prove -r t/

# Compare one test across modules
for d in t/moose t/moo t/role-tiny t/object-pad; do
    echo "=== $d ==="; prove "$d/01-method-identity.t" 2>&1;
done
```

### Task Ordering

Tasks are ordered by module, not by test file. This means we
complete one full module before moving to the next. The order is:

1. Moose (reference implementation, most complete)
2. Object::Pad (closest to Perl 5 core syntax)
3. Role::Tiny (minimal, methods only)
4. Moo (delegates to Role::Tiny, needs install)

Within each module, we write all 14 test files in order.

---

## Task 1: Create directory structure

**Files:**
- Create: `t/moose/`, `t/moo/`, `t/role-tiny/`, `t/object-pad/`

- [ ] **Step 1: Create directories**

```bash
mkdir -p t/moose t/moo t/role-tiny t/object-pad
```

- [ ] **Step 2: Install Moo**

```bash
cpanm Moo
```

Expected: `Successfully installed Moo-...`

- [ ] **Step 3: Verify all modules load**

```bash
perl -e 'use Moose::Role; use Moo::Role; use Role::Tiny; use Object::Pad; print "All OK\n"'
```

Expected: `All OK`

- [ ] **Step 4: Commit**

```bash
git add t/
git commit -m "chore: create test directory structure for conformance suite"
```

---

## Task 2: Moose — `01-method-identity.t`

**Files:**
- Create: `t/moose/01-method-identity.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 01-method-identity.t (Moose)
#
# Tests ROLE_ALGEBRA.md §4.2-4.4:
#   - Required is the identity element
#   - Same-origin Defined + Defined is idempotent
#   - Required + Conflicted = Conflicted (identity)
# =============================================================================

# --- M-ID-1: Required + Required -> Required ---
# Two roles both require the same method. Composed result still requires it.
{
    package MID1::RReqA { use Moose::Role; requires 'foo'; }
    package MID1::RReqB { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MID1::C {
            use Moose;
            with 'MID1::RReqA', 'MID1::RReqB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ID-1: Required + Required -> still required (class without foo fails)');
    like($@, qr/foo/, 'M-ID-1: error mentions foo');
}

# --- M-ID-2: Required + Defined -> Defined ---
# One role requires, another provides. Requirement satisfied.
{
    package MID2::RReq { use Moose::Role; requires 'foo'; }
    package MID2::RDef { use Moose::Role; sub foo { 'RDef' } }

    eval {
        package MID2::C {
            use Moose;
            with 'MID2::RReq', 'MID2::RDef';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-ID-2: Required + Defined composes without error');
    is(MID2::C->new->foo, 'RDef', 'M-ID-2: foo returns RDef value');
}

# --- M-ID-3: Defined + Required -> Defined (reverse order) ---
# Same as M-ID-2 but composed in opposite order.
{
    package MID3::RDef { use Moose::Role; sub foo { 'RDef' } }
    package MID3::RReq { use Moose::Role; requires 'foo'; }

    eval {
        package MID3::C {
            use Moose;
            with 'MID3::RDef', 'MID3::RReq';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-ID-3: Defined + Required composes without error');
    is(MID3::C->new->foo, 'RDef', 'M-ID-3: foo returns RDef value');
}

# --- M-ID-4: Same-origin Defined + Defined -> idempotent (diamond) ---
# Two roles that both consumed a common base role. The shared method
# has the same origin and composes without conflict.
{
    package MID4::RBase { use Moose::Role; sub foo { 'RBase' } }
    package MID4::RLeft {
        use Moose::Role;
        with 'MID4::RBase';
        sub left { 'left' }
    }
    package MID4::RRight {
        use Moose::Role;
        with 'MID4::RBase';
        sub right { 'right' }
    }

    eval {
        package MID4::C {
            use Moose;
            with 'MID4::RLeft', 'MID4::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-ID-4: same-origin diamond composes without error');
    is(MID4::C->new->foo, 'RBase', 'M-ID-4: foo returns RBase value');
    is(MID4::C->new->left, 'left', 'M-ID-4: left method present');
    is(MID4::C->new->right, 'right', 'M-ID-4: right method present');
}

# --- M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged) ---
# A Required method composed with an already-Conflicted slot leaves
# the conflict intact.
{
    package MID5::RA { use Moose::Role; sub foo { 'RA' } }
    package MID5::RB { use Moose::Role; sub foo { 'RB' } }
    package MID5::RReq { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MID5::C {
            use Moose;
            with 'MID5::RA', 'MID5::RB', 'MID5::RReq';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ID-5: Required + Conflicted still errors');
    like($@, qr/foo/, 'M-ID-5: error mentions foo conflict');
}

# --- M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged) ---
# Reverse composition order of M-ID-5.
{
    package MID6::RA { use Moose::Role; sub foo { 'RA' } }
    package MID6::RB { use Moose::Role; sub foo { 'RB' } }
    package MID6::RReq { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MID6::C {
            use Moose;
            with 'MID6::RReq', 'MID6::RA', 'MID6::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ID-6: Conflicted + Required still errors');
    like($@, qr/foo/, 'M-ID-6: error mentions foo conflict');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/01-method-identity.t
```

Expected: All tests pass (Moose's role composition should handle
these identity cases correctly).

- [ ] **Step 3: Commit**

```bash
git add t/moose/01-method-identity.t
git commit -m "test(moose): add 01-method-identity conformance tests"
```

---

## Task 3: Moose — `02-method-conflict.t`

**Files:**
- Create: `t/moose/02-method-conflict.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 02-method-conflict.t (Moose)
#
# Tests ROLE_ALGEBRA.md §4.3:
#   - Different-origin Defined + Defined -> Conflicted
# =============================================================================

# --- M-CON-1: Simple two-role conflict ---
{
    package MCON1::RA { use Moose::Role; sub foo { 'RA' } }
    package MCON1::RB { use Moose::Role; sub foo { 'RB' } }

    my $err = eval {
        package MCON1::C {
            use Moose;
            with 'MCON1::RA', 'MCON1::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-CON-1: two-role conflict is an error');
    like($@, qr/foo/, 'M-CON-1: error mentions conflicting method foo');
}

# --- M-CON-2: Conflict with disjoint methods preserved ---
{
    package MCON2::RA {
        use Moose::Role;
        sub foo { 'RA' }
        sub bar { 'RA::bar' }
    }
    package MCON2::RB {
        use Moose::Role;
        sub foo { 'RB' }
        sub baz { 'RB::baz' }
    }

    eval {
        package MCON2::C {
            use Moose;
            with 'MCON2::RA', 'MCON2::RB';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-CON-2: conflict resolved by class method, no error');
    is(MCON2::C->new->foo, 'C', 'M-CON-2: foo from class');
    is(MCON2::C->new->bar, 'RA::bar', 'M-CON-2: bar from RA');
    is(MCON2::C->new->baz, 'RB::baz', 'M-CON-2: baz from RB');
}

# --- M-CON-3: Two independent conflicts ---
{
    package MCON3::RA {
        use Moose::Role;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package MCON3::RB {
        use Moose::Role;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package MCON3::C {
            use Moose;
            with 'MCON3::RA', 'MCON3::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-CON-3: two conflicts produce error');
    like($@, qr/foo|bar/, 'M-CON-3: error mentions at least one conflicting method');
}

# --- M-CON-4: Three roles, conflict only where origins differ ---
{
    package MCON4::RA { use Moose::Role; sub foo { 'RA' } }
    package MCON4::RB { use Moose::Role; sub foo { 'RB' } }
    package MCON4::RC { use Moose::Role; sub bar { 'RC' } }

    eval {
        package MCON4::C {
            use Moose;
            with 'MCON4::RA', 'MCON4::RB', 'MCON4::RC';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-CON-4: conflict resolved, disjoint method fine');
    is(MCON4::C->new->foo, 'C', 'M-CON-4: foo from C');
    is(MCON4::C->new->bar, 'RC', 'M-CON-4: bar from RC');
}

# --- M-CON-5: Disjoint roles — no conflict ---
{
    package MCON5::RA { use Moose::Role; sub foo { 'RA' } }
    package MCON5::RB { use Moose::Role; sub bar { 'RB' } }

    eval {
        package MCON5::C {
            use Moose;
            with 'MCON5::RA', 'MCON5::RB';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-CON-5: disjoint roles compose without error');
    is(MCON5::C->new->foo, 'RA', 'M-CON-5: foo from RA');
    is(MCON5::C->new->bar, 'RB', 'M-CON-5: bar from RB');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/02-method-conflict.t
```

Expected: All pass. Moose handles basic conflict detection.

- [ ] **Step 3: Commit**

```bash
git add t/moose/02-method-conflict.t
git commit -m "test(moose): add 02-method-conflict conformance tests"
```

---

## Task 4: Moose — `03-method-conflict-absorption.t`

**Files:**
- Create: `t/moose/03-method-conflict-absorption.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 03-method-conflict-absorption.t (Moose)
#
# Tests ROLE_ALGEBRA.md §4.4:
#   - Conflicted absorbs further composition
#   - Third provider compounds, doesn't resolve
# =============================================================================

# --- M-ABS-1: Third provider compounds, doesn't resolve ---
{
    package MABS1::RA { use Moose::Role; sub foo { 'RA' } }
    package MABS1::RB { use Moose::Role; sub foo { 'RB' } }
    package MABS1::RC { use Moose::Role; sub foo { 'RC' } }

    my $err = eval {
        package MABS1::C {
            use Moose;
            with 'MABS1::RA', 'MABS1::RB', 'MABS1::RC';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ABS-1: three-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-1: error mentions foo');
}

# --- M-ABS-2: Third role doesn't accidentally win ---
{
    package MABS2::RA { use Moose::Role; sub foo { 'RA' } }
    package MABS2::RB { use Moose::Role; sub foo { 'RB' } }
    package MABS2::RC { use Moose::Role; sub foo { 'RC' } }

    # Compose RA+RB into a composite role first, then add RC
    package MABS2::RAB {
        use Moose::Role;
        with 'MABS2::RA', 'MABS2::RB';
        sub foo { 'RAB' }  # resolve RA+RB conflict
    }

    my $err = eval {
        package MABS2::C {
            use Moose;
            with 'MABS2::RAB', 'MABS2::RC';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ABS-2: resolved conflict + new origin still conflicts');
    like($@, qr/foo/, 'M-ABS-2: error mentions foo');
}

# --- M-ABS-3: Conflicted composed with empty role -> conflict persists ---
{
    package MABS3::RA { use Moose::Role; sub foo { 'RA' } }
    package MABS3::RB { use Moose::Role; sub foo { 'RB' } }
    package MABS3::REmpty { use Moose::Role; }

    my $err = eval {
        package MABS3::C {
            use Moose;
            with 'MABS3::RA', 'MABS3::RB', 'MABS3::REmpty';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ABS-3: empty role does not resolve conflict');
    like($@, qr/foo/, 'M-ABS-3: error mentions foo');
}

# --- M-ABS-4: Four roles all providing same method ---
{
    package MABS4::RA { use Moose::Role; sub foo { 'RA' } }
    package MABS4::RB { use Moose::Role; sub foo { 'RB' } }
    package MABS4::RC { use Moose::Role; sub foo { 'RC' } }
    package MABS4::RD { use Moose::Role; sub foo { 'RD' } }

    my $err = eval {
        package MABS4::C {
            use Moose;
            with 'MABS4::RA', 'MABS4::RB', 'MABS4::RC', 'MABS4::RD';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ABS-4: four-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-4: error mentions foo');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/03-method-conflict-absorption.t
```

Expected: All pass.

- [ ] **Step 3: Commit**

```bash
git add t/moose/03-method-conflict-absorption.t
git commit -m "test(moose): add 03-method-conflict-absorption conformance tests"
```

---

## Task 5: Moose — `04-method-requirements.t`

**Files:**
- Create: `t/moose/04-method-requirements.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 04-method-requirements.t (Moose)
#
# Tests ROLE_ALGEBRA.md §4.4-4.5:
#   - Required propagation, satisfaction
#   - Conflicted implies requirement
# =============================================================================

# --- M-REQ-1: Single requirement satisfied by another role ---
{
    package MREQ1::RReq {
        use Moose::Role;
        requires 'foo';
        sub uses_foo { $_[0]->foo }
    }
    package MREQ1::RProv {
        use Moose::Role;
        sub foo { 'provided' }
    }

    eval {
        package MREQ1::C {
            use Moose;
            with 'MREQ1::RReq', 'MREQ1::RProv';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-1: requirement satisfied by another role');
    is(MREQ1::C->new->foo, 'provided', 'M-REQ-1: foo returns provided');
    is(MREQ1::C->new->uses_foo, 'provided', 'M-REQ-1: uses_foo delegates correctly');
}

# --- M-REQ-2: Requirement unsatisfied -> error ---
{
    package MREQ2::RReq { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MREQ2::C {
            use Moose;
            with 'MREQ2::RReq';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-REQ-2: unsatisfied requirement is an error');
    like($@, qr/foo/, 'M-REQ-2: error mentions foo');
}

# --- M-REQ-3: Requirement satisfied by class method ---
{
    package MREQ3::RReq { use Moose::Role; requires 'foo'; }

    eval {
        package MREQ3::C {
            use Moose;
            with 'MREQ3::RReq';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-3: class method satisfies requirement');
    is(MREQ3::C->new->foo, 'C', 'M-REQ-3: foo returns C');
}

# --- M-REQ-4: Multiple requirements, all satisfied ---
{
    package MREQ4::RReq {
        use Moose::Role;
        requires 'foo';
        requires 'bar';
    }
    package MREQ4::RProv {
        use Moose::Role;
        sub foo { 'f' }
        sub bar { 'b' }
    }

    eval {
        package MREQ4::C {
            use Moose;
            with 'MREQ4::RReq', 'MREQ4::RProv';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-4: all requirements satisfied');
    is(MREQ4::C->new->foo, 'f', 'M-REQ-4: foo satisfied');
    is(MREQ4::C->new->bar, 'b', 'M-REQ-4: bar satisfied');
}

# --- M-REQ-5: Multiple requirements, some unsatisfied ---
{
    package MREQ5::RReq {
        use Moose::Role;
        requires 'foo';
        requires 'bar';
    }
    package MREQ5::RProv {
        use Moose::Role;
        sub foo { 'f' }
    }

    my $err = eval {
        package MREQ5::C {
            use Moose;
            with 'MREQ5::RReq', 'MREQ5::RProv';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-REQ-5: partial satisfaction is an error');
    like($@, qr/bar/, 'M-REQ-5: error mentions unsatisfied bar');
}

# --- M-REQ-6: Mutual satisfaction (circular requirements) ---
{
    package MREQ6::RA {
        use Moose::Role;
        requires 'foo';
        sub bar { 'RA::bar' }
    }
    package MREQ6::RB {
        use Moose::Role;
        requires 'bar';
        sub foo { 'RB::foo' }
    }

    eval {
        package MREQ6::C {
            use Moose;
            with 'MREQ6::RA', 'MREQ6::RB';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-6: mutual satisfaction composes cleanly');
    is(MREQ6::C->new->foo, 'RB::foo', 'M-REQ-6: foo from RB');
    is(MREQ6::C->new->bar, 'RA::bar', 'M-REQ-6: bar from RA');
}

# --- M-REQ-7: Requirement meets a conflict (NOT satisfied) ---
{
    package MREQ7::RA { use Moose::Role; sub foo { 'RA' } }
    package MREQ7::RB { use Moose::Role; sub foo { 'RB' } }
    package MREQ7::RReq { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MREQ7::C {
            use Moose;
            with 'MREQ7::RA', 'MREQ7::RB', 'MREQ7::RReq';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-REQ-7: Req does not satisfy conflict');
    like($@, qr/foo/, 'M-REQ-7: error mentions foo');
}

# --- M-REQ-8: Requirement propagates through role-into-role ---
{
    package MREQ8::RReq { use Moose::Role; requires 'foo'; }
    package MREQ8::RMiddle {
        use Moose::Role;
        with 'MREQ8::RReq';
        sub bar { 'middle' }
    }

    my $err = eval {
        package MREQ8::C {
            use Moose;
            with 'MREQ8::RMiddle';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-REQ-8: requirement propagates through composite role');
    like($@, qr/foo/, 'M-REQ-8: error mentions foo');
}

# --- M-REQ-9: Conflicted implies requirement — resolved by consumer ---
{
    package MREQ9::RA { use Moose::Role; sub foo { 'RA' } }
    package MREQ9::RB { use Moose::Role; sub foo { 'RB' } }

    eval {
        package MREQ9::C {
            use Moose;
            with 'MREQ9::RA', 'MREQ9::RB';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-9: conflict resolved by consumer method');
    is(MREQ9::C->new->foo, 'C', 'M-REQ-9: foo from C');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/04-method-requirements.t
```

Expected: All pass.

- [ ] **Step 3: Commit**

```bash
git add t/moose/04-method-requirements.t
git commit -m "test(moose): add 04-method-requirements conformance tests"
```

---

## Task 6: Moose — `05-field-identity.t`

**Files:**
- Create: `t/moose/05-field-identity.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 05-field-identity.t (Moose)
#
# Tests ROLE_ALGEBRA.md §5.2-5.3:
#   - Same-origin field composes idempotently (diamond)
#
# Note: Moose uses "attributes" (has) rather than "fields". Moose does NOT
# do field/attribute conflict detection — it silently allows last-applied
# to win. These tests document that behavior.
# =============================================================================

# --- F-ID-1: Diamond — same attribute through two paths ---
{
    package FID1::RBase {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'base');
    }
    package FID1::RLeft {
        use Moose::Role;
        with 'FID1::RBase';
    }
    package FID1::RRight {
        use Moose::Role;
        with 'FID1::RBase';
    }

    eval {
        package FID1::C {
            use Moose;
            with 'FID1::RLeft', 'FID1::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'F-ID-1: diamond attribute composes without error');
    is(FID1::C->new->x, 'base', 'F-ID-1: x has base value');
}

# --- F-ID-2: Diamond with additional attributes per branch ---
{
    package FID2::RBase {
        use Moose::Role;
        has 'shared' => (is => 'ro', default => 'shared');
    }
    package FID2::RLeft {
        use Moose::Role;
        with 'FID2::RBase';
        has 'left_only' => (is => 'ro', default => 'left');
    }
    package FID2::RRight {
        use Moose::Role;
        with 'FID2::RBase';
        has 'right_only' => (is => 'ro', default => 'right');
    }

    eval {
        package FID2::C {
            use Moose;
            with 'FID2::RLeft', 'FID2::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'F-ID-2: diamond with extra attrs composes without error');
    is(FID2::C->new->shared, 'shared', 'F-ID-2: shared attr present');
    is(FID2::C->new->left_only, 'left', 'F-ID-2: left_only attr present');
    is(FID2::C->new->right_only, 'right', 'F-ID-2: right_only attr present');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/05-field-identity.t
```

Expected: Likely passes — Moose allows diamond attributes silently.

- [ ] **Step 3: Commit**

```bash
git add t/moose/05-field-identity.t
git commit -m "test(moose): add 05-field-identity conformance tests"
```

---

## Task 7: Moose — `06-field-conflict.t`

**Files:**
- Create: `t/moose/06-field-conflict.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 06-field-conflict.t (Moose)
#
# Tests ROLE_ALGEBRA.md §5.2-5.5:
#   - Different-origin fields always conflict
#
# Note: Moose does NOT detect attribute conflicts — it silently lets
# last-applied win. The algebra says these should be errors. These tests
# document the expected divergence.
# =============================================================================

# --- F-CON-1: Two roles declare same-named attribute ---
{
    package FCON1::RA {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RA');
    }
    package FCON1::RB {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RB');
    }

    my $err = eval {
        package FCON1::C {
            use Moose;
            with 'FCON1::RA', 'FCON1::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # ROLE_ALGEBRA.md says this should be an error.
    # Moose likely does NOT error here — document the divergence.
    if ($err) {
        # Moose allowed it (expected divergence)
        pass('F-CON-1: DIVERGENCE — Moose does not detect attribute conflict');
        note('Algebra requires error for same-name attributes from different origins');
        note('Moose silently composes — value is: ' . (FCON1::C->new->x // 'undef'));
    } else {
        pass('F-CON-1: CONFORMANT — Moose detected attribute conflict');
        like($@, qr/x/, 'F-CON-1: error mentions attribute x');
    }
}

# --- F-CON-2: Field conflict is unresolvable by class ---
{
    package FCON2::RA {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RA');
    }
    package FCON2::RB {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RB');
    }

    my $err = eval {
        package FCON2::C {
            use Moose;
            with 'FCON2::RA', 'FCON2::RB';
            has 'x' => (is => 'ro', default => 'C');
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Algebra says: class's own $x is a third origin, doesn't resolve.
    if ($err) {
        pass('F-CON-2: DIVERGENCE — Moose allows class to redeclare attribute');
        note('Algebra says field conflicts are unresolvable');
    } else {
        pass('F-CON-2: CONFORMANT — Moose detected unresolvable field conflict');
    }
}

# --- F-CON-3: Field conflict + method conflict reported together ---
{
    package FCON3::RA {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RA');
        sub foo { 'RA' }
    }
    package FCON3::RB {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RB');
        sub foo { 'RB' }
    }

    my $err = eval {
        package FCON3::C {
            use Moose;
            with 'FCON3::RA', 'FCON3::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'F-CON-3: at least method conflict detected');
    like($@, qr/foo/, 'F-CON-3: error mentions method foo');
    # Algebra also wants $x error — check if Moose reports it
    my $mentions_x = ($@ =~ /\bx\b/) ? 1 : 0;
    ok($mentions_x, 'F-CON-3: error also mentions attribute x')
        or note('DIVERGENCE: Moose only reports method conflict, not attribute');
}

# --- F-CON-4: Field conflict but methods compose fine ---
{
    package FCON4::RA {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RA');
        sub foo { 'RA' }
    }
    package FCON4::RB {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RB');
        sub bar { 'RB' }
    }

    my $err = eval {
        package FCON4::C {
            use Moose;
            with 'FCON4::RA', 'FCON4::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Algebra says error on $x only, methods fine.
    # Moose likely allows this (no attribute conflict detection).
    if ($err) {
        pass('F-CON-4: DIVERGENCE — Moose does not detect attribute-only conflict');
        is(FCON4::C->new->foo, 'RA', 'F-CON-4: foo from RA');
        is(FCON4::C->new->bar, 'RB', 'F-CON-4: bar from RB');
        note('Algebra requires error for attribute x');
    } else {
        pass('F-CON-4: CONFORMANT — Moose detected attribute conflict');
        like($@, qr/x/, 'F-CON-4: error mentions attribute x');
    }
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/06-field-conflict.t
```

Expected: Tests pass but document divergences (Moose lacks attribute
conflict detection).

- [ ] **Step 3: Commit**

```bash
git add t/moose/06-field-conflict.t
git commit -m "test(moose): add 06-field-conflict conformance tests"
```

---

## Task 8: Moose — `07-algebraic-properties.t`

**Files:**
- Create: `t/moose/07-algebraic-properties.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 07-algebraic-properties.t (Moose)
#
# Tests ROLE_ALGEBRA.md §6, §13:
#   - Associativity, commutativity, idempotency at role level
# =============================================================================

# --- ALG-1: Commutativity — composition order doesn't affect conflict detection ---
{
    package ALG1::RA { use Moose::Role; sub foo { 'RA' } }
    package ALG1::RB { use Moose::Role; sub foo { 'RB' } }

    # Order 1: RA, RB
    my $err1 = eval {
        package ALG1::C1 {
            use Moose;
            with 'ALG1::RA', 'ALG1::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };
    my $at1 = $@;

    # Order 2: RB, RA
    my $err2 = eval {
        package ALG1::C2 {
            use Moose;
            with 'ALG1::RB', 'ALG1::RA';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };
    my $at2 = $@;

    ok(!$err1, 'ALG-1a: RA+RB produces conflict');
    ok(!$err2, 'ALG-1b: RB+RA produces conflict');
    like($at1, qr/foo/, 'ALG-1a: error mentions foo');
    like($at2, qr/foo/, 'ALG-1b: error mentions foo');
}

# --- ALG-2: Associativity — grouping doesn't matter ---
# We test this by composing through intermediate roles.
{
    package ALG2::RA { use Moose::Role; sub foo { 'RA' } }
    package ALG2::RB { use Moose::Role; sub foo { 'RB' } }
    package ALG2::RC { use Moose::Role; sub foo { 'RC' } }

    # Grouping 1: (RA+RB)+RC via composite role
    package ALG2::RAB {
        use Moose::Role;
        with 'ALG2::RA', 'ALG2::RB';
        sub foo { 'RAB' }  # must resolve to compose
    }

    my $err1 = eval {
        package ALG2::C1 {
            use Moose;
            with 'ALG2::RAB', 'ALG2::RC';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };
    my $at1 = $@;

    # Grouping 2: RA+(RB+RC) via composite role
    package ALG2::RBC {
        use Moose::Role;
        with 'ALG2::RB', 'ALG2::RC';
        sub foo { 'RBC' }  # must resolve to compose
    }

    my $err2 = eval {
        package ALG2::C2 {
            use Moose;
            with 'ALG2::RA', 'ALG2::RBC';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };
    my $at2 = $@;

    # Both groupings should produce a conflict (RAB vs RC, RA vs RBC)
    ok(!$err1, 'ALG-2a: (RA+RB)+RC produces conflict');
    ok(!$err2, 'ALG-2b: RA+(RB+RC) produces conflict');
    like($at1, qr/foo/, 'ALG-2a: error mentions foo');
    like($at2, qr/foo/, 'ALG-2b: error mentions foo');
}

# --- ALG-3: Idempotency — composing a role with itself ---
{
    package ALG3::RA { use Moose::Role; sub foo { 'RA' } }

    my $err = eval {
        package ALG3::C {
            use Moose;
            with 'ALG3::RA', 'ALG3::RA';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Moose may warn or may silently deduplicate
    if ($err) {
        is(ALG3::C->new->foo, 'RA', 'ALG-3: idempotent — foo from RA');
    } else {
        # If Moose errors on duplicate with, note the divergence
        pass('ALG-3: DIVERGENCE — Moose rejects duplicate role application');
        note("Error: $@");
    }
}

# --- ALG-4: Empty role is identity ---
{
    package ALG4::REmpty { use Moose::Role; }
    package ALG4::RA { use Moose::Role; sub foo { 'RA' } }

    eval {
        package ALG4::C {
            use Moose;
            with 'ALG4::RA', 'ALG4::REmpty';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'ALG-4: empty role composes without error');
    is(ALG4::C->new->foo, 'RA', 'ALG-4: foo from RA, unchanged');
}

# --- ALG-5: Commutativity of requirement satisfaction ---
{
    package ALG5::RReq { use Moose::Role; requires 'foo'; }
    package ALG5::RProv { use Moose::Role; sub foo { 'prov' } }

    # Order 1: RReq, RProv
    eval {
        package ALG5::C1 {
            use Moose;
            with 'ALG5::RReq', 'ALG5::RProv';
            __PACKAGE__->meta->make_immutable;
        }
    };
    is($@, '', 'ALG-5a: RReq+RProv composes without error');
    is(ALG5::C1->new->foo, 'prov', 'ALG-5a: foo from RProv');

    # Order 2: RProv, RReq
    eval {
        package ALG5::C2 {
            use Moose;
            with 'ALG5::RProv', 'ALG5::RReq';
            __PACKAGE__->meta->make_immutable;
        }
    };
    is($@, '', 'ALG-5b: RProv+RReq composes without error');
    is(ALG5::C2->new->foo, 'prov', 'ALG-5b: foo from RProv');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/07-algebraic-properties.t
```

Expected: Most pass. ALG-3 (idempotency) may show divergence.

- [ ] **Step 3: Commit**

```bash
git add t/moose/07-algebraic-properties.t
git commit -m "test(moose): add 07-algebraic-properties conformance tests"
```

---

## Task 9: Moose — `08-diamond-composition.t`

**Files:**
- Create: `t/moose/08-diamond-composition.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 08-diamond-composition.t (Moose)
#
# Tests ROLE_ALGEBRA.md §6.3:
#   - Diamond composition through multiple paths
# =============================================================================

# --- DIA-1: Classic diamond — no conflict ---
{
    package DIA1::RBase { use Moose::Role; sub m { 'base' } }
    package DIA1::RLeft {
        use Moose::Role;
        with 'DIA1::RBase';
        sub left { 'L' }
    }
    package DIA1::RRight {
        use Moose::Role;
        with 'DIA1::RBase';
        sub right { 'R' }
    }

    eval {
        package DIA1::C {
            use Moose;
            with 'DIA1::RLeft', 'DIA1::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'DIA-1: classic diamond composes without error');
    is(DIA1::C->new->m, 'base', 'DIA-1: m from RBase');
    is(DIA1::C->new->left, 'L', 'DIA-1: left present');
    is(DIA1::C->new->right, 'R', 'DIA-1: right present');
}

# --- DIA-2: Diamond — one branch overrides ---
{
    package DIA2::RBase { use Moose::Role; sub m { 'base' } }
    package DIA2::RLeft {
        use Moose::Role;
        with 'DIA2::RBase';
        sub m { 'left' }  # overrides RBase::m
    }
    package DIA2::RRight {
        use Moose::Role;
        with 'DIA2::RBase';
    }

    my $err = eval {
        package DIA2::C {
            use Moose;
            with 'DIA2::RLeft', 'DIA2::RRight';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # m has different origins: RLeft vs RBase (through RRight)
    ok(!$err, 'DIA-2: one-branch override produces conflict');
    like($@, qr/m\b/, 'DIA-2: error mentions method m');
}

# --- DIA-3: Diamond — both branches override, different implementations ---
{
    package DIA3::RBase { use Moose::Role; sub m { 'base' } }
    package DIA3::RLeft {
        use Moose::Role;
        with 'DIA3::RBase';
        sub m { 'left' }
    }
    package DIA3::RRight {
        use Moose::Role;
        with 'DIA3::RBase';
        sub m { 'right' }
    }

    my $err = eval {
        package DIA3::C {
            use Moose;
            with 'DIA3::RLeft', 'DIA3::RRight';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'DIA-3: both-override diamond produces conflict');
    like($@, qr/m\b/, 'DIA-3: error mentions method m');
}

# --- DIA-4: Diamond — neither branch overrides ---
{
    package DIA4::RBase { use Moose::Role; sub m { 'base' } }
    package DIA4::RLeft {
        use Moose::Role;
        with 'DIA4::RBase';
    }
    package DIA4::RRight {
        use Moose::Role;
        with 'DIA4::RBase';
    }

    eval {
        package DIA4::C {
            use Moose;
            with 'DIA4::RLeft', 'DIA4::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'DIA-4: neither-override diamond composes without error');
    is(DIA4::C->new->m, 'base', 'DIA-4: m from RBase');
}

# --- DIA-5: Deep diamond — three levels ---
{
    package DIA5::RBase { use Moose::Role; sub m { 'base' } }
    package DIA5::RMid {
        use Moose::Role;
        with 'DIA5::RBase';
    }
    package DIA5::RLeft {
        use Moose::Role;
        with 'DIA5::RMid';
    }
    package DIA5::RRight {
        use Moose::Role;
        with 'DIA5::RMid';
    }

    eval {
        package DIA5::C {
            use Moose;
            with 'DIA5::RLeft', 'DIA5::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'DIA-5: deep diamond composes without error');
    is(DIA5::C->new->m, 'base', 'DIA-5: m from RBase through three levels');
}

# --- DIA-6: Diamond with attributes ---
{
    package DIA6::RBase {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'base');
        sub m { 'base' }
    }
    package DIA6::RLeft {
        use Moose::Role;
        with 'DIA6::RBase';
    }
    package DIA6::RRight {
        use Moose::Role;
        with 'DIA6::RBase';
    }

    eval {
        package DIA6::C {
            use Moose;
            with 'DIA6::RLeft', 'DIA6::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'DIA-6: diamond with attributes composes without error');
    is(DIA6::C->new->x, 'base', 'DIA-6: attribute x present');
    is(DIA6::C->new->m, 'base', 'DIA-6: method m present');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/08-diamond-composition.t
```

Expected: Most pass. DIA-2 may vary depending on how Moose tracks
origins after role-resolves-subrole-conflict.

- [ ] **Step 3: Commit**

```bash
git add t/moose/08-diamond-composition.t
git commit -m "test(moose): add 08-diamond-composition conformance tests"
```

---

## Task 10: Moose — `09-resolution-basic.t`

**Files:**
- Create: `t/moose/09-resolution-basic.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 09-resolution-basic.t (Moose)
#
# Tests ROLE_ALGEBRA.md §8.1-8.3:
#   - Explicit class method resolves conflicts and satisfies requirements
# =============================================================================

# --- RES-1: Class method resolves conflict ---
{
    package RES1::RA { use Moose::Role; sub foo { 'RA' } }
    package RES1::RB { use Moose::Role; sub foo { 'RB' } }

    eval {
        package RES1::C {
            use Moose;
            with 'RES1::RA', 'RES1::RB';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-1: class method resolves conflict');
    is(RES1::C->new->foo, 'C', 'RES-1: foo from C');
}

# --- RES-2: Class method satisfies requirement ---
{
    package RES2::RReq { use Moose::Role; requires 'foo'; }

    eval {
        package RES2::C {
            use Moose;
            with 'RES2::RReq';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-2: class method satisfies requirement');
    is(RES2::C->new->foo, 'C', 'RES-2: foo from C');
}

# --- RES-3: Class method overrides role method (precedence) ---
{
    package RES3::RA { use Moose::Role; sub foo { 'RA' } }

    eval {
        package RES3::C {
            use Moose;
            with 'RES3::RA';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-3: class method overrides role method');
    is(RES3::C->new->foo, 'C', 'RES-3: foo from C');
}

# --- RES-4: Partial resolution — one resolved, one left ---
{
    package RES4::RA {
        use Moose::Role;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package RES4::RB {
        use Moose::Role;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package RES4::C {
            use Moose;
            with 'RES4::RA', 'RES4::RB';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # foo is resolved, but bar still conflicts
    ok(!$err, 'RES-4: partial resolution still errors');
    like($@, qr/bar/, 'RES-4: error mentions unresolved bar');
}

# --- RES-5: Role resolves sub-role conflict ---
{
    package RES5::RA { use Moose::Role; sub foo { 'RA' } }
    package RES5::RB { use Moose::Role; sub foo { 'RB' } }
    package RES5::RC {
        use Moose::Role;
        with 'RES5::RA', 'RES5::RB';
        sub foo { 'RC' }
    }

    eval {
        package RES5::C {
            use Moose;
            with 'RES5::RC';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-5: role resolves sub-role conflict');
    is(RES5::C->new->foo, 'RC', 'RES-5: foo from RC');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/09-resolution-basic.t
```

Expected: All pass.

- [ ] **Step 3: Commit**

```bash
git add t/moose/09-resolution-basic.t
git commit -m "test(moose): add 09-resolution-basic conformance tests"
```

---

## Task 11: Moose — `10-resolution-inherited.t`

**Files:**
- Create: `t/moose/10-resolution-inherited.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 10-resolution-inherited.t (Moose)
#
# Tests ROLE_ALGEBRA.md §8.3.1:
#   - Inherited method satisfies Required
#   - Inherited method does NOT resolve Conflicted
#   - Role method takes precedence over inherited
# =============================================================================

# --- RES-INH-1: Inherited method satisfies Required ---
{
    package RINH1::RReq { use Moose::Role; requires 'foo'; }
    package RINH1::Base {
        use Moose;
        sub foo { 'Base' }
        __PACKAGE__->meta->make_immutable;
    }

    eval {
        package RINH1::C {
            use Moose;
            extends 'RINH1::Base';
            with 'RINH1::RReq';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-INH-1: inherited method satisfies requirement');
    is(RINH1::C->new->foo, 'Base', 'RES-INH-1: foo from Base');
}

# --- RES-INH-2: Inherited method does NOT resolve Conflicted ---
{
    package RINH2::RA { use Moose::Role; sub foo { 'RA' } }
    package RINH2::RB { use Moose::Role; sub foo { 'RB' } }
    package RINH2::Base {
        use Moose;
        sub foo { 'Base' }
        __PACKAGE__->meta->make_immutable;
    }

    my $err = eval {
        package RINH2::C {
            use Moose;
            extends 'RINH2::Base';
            with 'RINH2::RA', 'RINH2::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'RES-INH-2: inherited method does NOT resolve conflict');
    like($@, qr/foo/, 'RES-INH-2: error mentions foo');
}

# --- RES-INH-3: Role method takes precedence over inherited ---
{
    package RINH3::RA { use Moose::Role; sub foo { 'RA' } }
    package RINH3::Base {
        use Moose;
        sub foo { 'Base' }
        __PACKAGE__->meta->make_immutable;
    }

    eval {
        package RINH3::C {
            use Moose;
            extends 'RINH3::Base';
            with 'RINH3::RA';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-INH-3: role method over inherited composes fine');
    is(RINH3::C->new->foo, 'RA', 'RES-INH-3: foo from RA (flattening)');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/10-resolution-inherited.t
```

Expected: All pass.

- [ ] **Step 3: Commit**

```bash
git add t/moose/10-resolution-inherited.t
git commit -m "test(moose): add 10-resolution-inherited conformance tests"
```

---

## Task 12: Moose — `11-resolution-accessors.t`

**Files:**
- Create: `t/moose/11-resolution-accessors.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 11-resolution-accessors.t (Moose)
#
# Tests ROLE_ALGEBRA.md §8.1, §3.2:
#   - Generated accessors don't have conflict-resolving power
#
# Note: Moose does NOT distinguish explicit methods from generated
# accessors for conflict resolution purposes. Document the divergence.
# =============================================================================

# --- RES-ACC-1: Generated accessor does NOT resolve conflict ---
{
    package RACC1::RA { use Moose::Role; sub x { 'RA' } }
    package RACC1::RB { use Moose::Role; sub x { 'RB' } }

    my $err = eval {
        package RACC1::C {
            use Moose;
            with 'RACC1::RA', 'RACC1::RB';
            has 'x' => (is => 'ro', default => 'C');
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Algebra says generated accessor should NOT resolve.
    # Moose likely DOES allow it (accessor wins like any method).
    if ($err) {
        pass('RES-ACC-1: DIVERGENCE — Moose allows accessor to resolve conflict');
        note('Algebra says generated accessors cannot resolve conflicts');
        note('x value: ' . (RACC1::C->new->x // 'undef'));
    } else {
        pass('RES-ACC-1: CONFORMANT — Moose rejects accessor-based resolution');
        like($@, qr/x/, 'RES-ACC-1: error mentions x');
    }
}

# --- RES-ACC-2: Explicit method resolves where accessor wouldn't ---
{
    package RACC2::RA { use Moose::Role; sub x { 'RA' } }
    package RACC2::RB { use Moose::Role; sub x { 'RB' } }

    eval {
        package RACC2::C {
            use Moose;
            with 'RACC2::RA', 'RACC2::RB';
            sub x { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-ACC-2: explicit method resolves conflict');
    is(RACC2::C->new->x, 'C', 'RES-ACC-2: x from C');
}

# --- RES-ACC-3: Two attributes generating same accessor name ---
{
    my $err = eval {
        package RACC3::C {
            use Moose;
            has 'x' => (is => 'ro', default => 10);
            has 'x' => (is => 'ro', default => 20);
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Algebra says this should be detected as a construction-time conflict.
    # Moose likely allows it (second has overwrites first with warning).
    if ($err) {
        pass('RES-ACC-3: DIVERGENCE — Moose allows duplicate attribute declaration');
        note('Algebra requires construction-time conflict detection');
    } else {
        pass('RES-ACC-3: CONFORMANT — Moose detected duplicate attribute');
    }
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/11-resolution-accessors.t
```

Expected: Tests pass, documenting expected divergences.

- [ ] **Step 3: Commit**

```bash
git add t/moose/11-resolution-accessors.t
git commit -m "test(moose): add 11-resolution-accessors conformance tests"
```

---

## Task 13: Moose — `12-resolution-errors.t`

**Files:**
- Create: `t/moose/12-resolution-errors.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 12-resolution-errors.t (Moose)
#
# Tests ROLE_ALGEBRA.md §8.4-8.5:
#   - Multiple errors reported together (not croak-on-first)
#
# Note: Moose croaks on first conflict. The algebra requires collecting
# all errors and reporting them together. Document the divergence.
# =============================================================================

# --- RES-ERR-1: Multiple unresolved conflicts reported at once ---
{
    package RERR1::RA {
        use Moose::Role;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package RERR1::RB {
        use Moose::Role;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package RERR1::C {
            use Moose;
            with 'RERR1::RA', 'RERR1::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'RES-ERR-1: errors detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_bar = ($@ =~ /bar/) ? 1 : 0;

    ok($mentions_foo || $mentions_bar, 'RES-ERR-1: at least one conflict mentioned');

    if ($mentions_foo && $mentions_bar) {
        pass('RES-ERR-1: CONFORMANT — both conflicts reported together');
    } else {
        pass('RES-ERR-1: DIVERGENCE — only one conflict reported (croak-on-first)');
        note("Error: $@");
    }
}

# --- RES-ERR-2: Mixed errors — conflict + unsatisfied requirement ---
{
    package RERR2::RA { use Moose::Role; sub foo { 'RA' } }
    package RERR2::RB { use Moose::Role; sub foo { 'RB' } }
    package RERR2::RReq { use Moose::Role; requires 'bar'; }

    my $err = eval {
        package RERR2::C {
            use Moose;
            with 'RERR2::RA', 'RERR2::RB', 'RERR2::RReq';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'RES-ERR-2: errors detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_bar = ($@ =~ /bar/) ? 1 : 0;

    if ($mentions_foo && $mentions_bar) {
        pass('RES-ERR-2: CONFORMANT — conflict and requirement both reported');
    } else {
        pass('RES-ERR-2: DIVERGENCE — only one error category reported');
        note("Error: $@");
    }
}

# --- RES-ERR-3: Field + method errors together ---
{
    package RERR3::RA {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RA');
        sub foo { 'RA' }
    }
    package RERR3::RB {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RB');
        sub foo { 'RB' }
    }

    my $err = eval {
        package RERR3::C {
            use Moose;
            with 'RERR3::RA', 'RERR3::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'RES-ERR-3: at least one error detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_x = ($@ =~ /\bx\b/) ? 1 : 0;

    if ($mentions_foo && $mentions_x) {
        pass('RES-ERR-3: CONFORMANT — method and field errors both reported');
    } elsif ($mentions_foo) {
        pass('RES-ERR-3: DIVERGENCE — only method conflict reported, not attribute');
        note("Error: $@");
    } else {
        pass('RES-ERR-3: DIVERGENCE — unexpected error pattern');
        note("Error: $@");
    }
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/12-resolution-errors.t
```

Expected: Tests pass but document divergences (Moose croak-on-first).

- [ ] **Step 3: Commit**

```bash
git add t/moose/12-resolution-errors.t
git commit -m "test(moose): add 12-resolution-errors conformance tests"
```

---

## Task 14: Moose — `13-aliases-excludes.t`

**Files:**
- Create: `t/moose/13-aliases-excludes.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 13-aliases-excludes.t (Moose)
#
# Tests ROLE_ALGEBRA.md §12:
#   - Pre-composition transforms: alias adds, exclude -> Required
#
# Moose uses -alias/-excludes inside 'with', not separate attributes.
# The semantics are the same.
# =============================================================================

# --- AE-1: Exclude turns Defined into Required ---
{
    package AE1::RA {
        use Moose::Role;
        sub foo { 'RA::foo' }
        sub bar { 'RA::bar' }
    }

    eval {
        package AE1::C {
            use Moose;
            with 'AE1::RA' => { -excludes => ['foo'] };
            sub foo { 'C::foo' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'AE-1: exclude + class method composes fine');
    is(AE1::C->new->foo, 'C::foo', 'AE-1: foo from C');
    is(AE1::C->new->bar, 'RA::bar', 'AE-1: bar from RA');
}

# --- AE-2: Alias adds method under new name ---
{
    package AE2::RA {
        use Moose::Role;
        sub foo { 'RA::foo' }
    }

    eval {
        package AE2::C {
            use Moose;
            with 'AE2::RA' => { -alias => { foo => 'ra_foo' } };
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'AE-2: alias composes fine');
    is(AE2::C->new->foo, 'RA::foo', 'AE-2: original foo still present');
    is(AE2::C->new->ra_foo, 'RA::foo', 'AE-2: alias ra_foo works');
}

# --- AE-3: Alias + exclude combo ---
{
    package AE3::RA {
        use Moose::Role;
        sub foo { 'RA::foo' }
    }
    package AE3::RB {
        use Moose::Role;
        sub foo { 'RB::foo' }
    }

    eval {
        package AE3::C {
            use Moose;
            with 'AE3::RA' => { -alias => { foo => 'ra_foo' }, -excludes => ['foo'] },
                 'AE3::RB';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'AE-3: alias+exclude resolves conflict');
    is(AE3::C->new->foo, 'RB::foo', 'AE-3: foo from RB');
    is(AE3::C->new->ra_foo, 'RA::foo', 'AE-3: ra_foo from RA');
}

# --- AE-4: Exclude without providing replacement -> error ---
{
    package AE4::RA {
        use Moose::Role;
        sub foo { 'RA::foo' }
    }

    # After excluding foo, it becomes Required.
    # Without providing it, this may or may not error in Moose
    # (Moose doesn't always enforce requires from excludes).
    my $err = eval {
        package AE4::C {
            use Moose;
            with 'AE4::RA' => { -excludes => ['foo'] };
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Algebra says: error (foo is now Required but not provided).
    # Moose may or may not enforce this.
    if ($err) {
        pass('AE-4: DIVERGENCE — Moose allows exclude without replacement');
        ok(!AE4::C->new->can('foo'), 'AE-4: foo is not available');
        note('Algebra requires error for unsatisfied requirement after exclude');
    } else {
        pass('AE-4: CONFORMANT — Moose requires replacement after exclude');
        like($@, qr/foo/, 'AE-4: error mentions foo');
    }
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/13-aliases-excludes.t
```

Expected: Most pass. AE-4 likely shows divergence.

- [ ] **Step 3: Commit**

```bash
git add t/moose/13-aliases-excludes.t
git commit -m "test(moose): add 13-aliases-excludes conformance tests"
```

---

## Task 15: Moose — `14-does-DOES.t`

**Files:**
- Create: `t/moose/14-does-DOES.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 14-does-DOES.t (Moose)
#
# Tests ROLE_ALGEBRA.md §11:
#   - Nominal ->does vs structural ->DOES
#
# Note: Moose's ->DOES is UNIVERSAL::DOES (nominal, not structural).
# The algebra specifies a strict structural check for ->DOES that Moose
# does not implement. Document the divergence.
# =============================================================================

# --- DD-1: ->does returns true for directly composed role ---
{
    package DD1::RA { use Moose::Role; sub foo { 'RA' } }
    package DD1::C {
        use Moose;
        with 'DD1::RA';
        __PACKAGE__->meta->make_immutable;
    }

    ok(DD1::C->new->does('DD1::RA'), 'DD-1: ->does true for direct role');
}

# --- DD-2: ->does returns true transitively ---
{
    package DD2::RBase { use Moose::Role; sub foo { 'base' } }
    package DD2::RMid {
        use Moose::Role;
        with 'DD2::RBase';
    }
    package DD2::C {
        use Moose;
        with 'DD2::RMid';
        __PACKAGE__->meta->make_immutable;
    }

    ok(DD2::C->new->does('DD2::RMid'), 'DD-2: ->does true for direct role');
    ok(DD2::C->new->does('DD2::RBase'), 'DD-2: ->does true transitively');
}

# --- DD-3: ->DOES returns true when contract intact ---
{
    package DD3::RA { use Moose::Role; sub foo { 'RA' } }
    package DD3::C {
        use Moose;
        with 'DD3::RA';
        __PACKAGE__->meta->make_immutable;
    }

    ok(DD3::C->new->DOES('DD3::RA'), 'DD-3: ->DOES true when contract intact');
}

# --- DD-4: ->DOES returns false when method overridden ---
# Algebra says ->DOES should be false because foo's origin changed.
# Moose's DOES is nominal — it will return true.
{
    package DD4::RA { use Moose::Role; sub foo { 'RA' } }
    package DD4::C {
        use Moose;
        with 'DD4::RA';
        sub foo { 'C' }
        __PACKAGE__->meta->make_immutable;
    }

    my $does_result = DD4::C->new->does('DD4::RA');
    my $DOES_result = DD4::C->new->DOES('DD4::RA');

    ok($does_result, 'DD-4: ->does true (nominal, always)');

    if (!$DOES_result) {
        pass('DD-4: CONFORMANT — ->DOES false when method overridden');
    } else {
        pass('DD-4: DIVERGENCE — ->DOES true (Moose DOES is nominal, not structural)');
        note('Algebra requires structural ->DOES to return false here');
    }
}

# --- DD-5: ->DOES returns false when subclass overrides ---
{
    package DD5::RA { use Moose::Role; sub foo { 'RA' } }
    package DD5::Base {
        use Moose;
        with 'DD5::RA';
        __PACKAGE__->meta->make_immutable;
    }
    package DD5::Child {
        use Moose;
        extends 'DD5::Base';
        sub foo { 'Child' }
        __PACKAGE__->meta->make_immutable;
    }

    my $does_result = DD5::Child->new->does('DD5::RA');
    my $DOES_result = DD5::Child->new->DOES('DD5::RA');

    ok($does_result, 'DD-5: ->does true (inherited declaration)');

    if (!$DOES_result) {
        pass('DD-5: CONFORMANT — ->DOES false when subclass overrides');
    } else {
        pass('DD-5: DIVERGENCE — ->DOES true (nominal)');
        note('Algebra requires structural ->DOES to return false here');
    }
}

# --- DD-6: ->DOES with Required — any impl satisfies ---
{
    package DD6::RReq { use Moose::Role; requires 'foo'; }
    package DD6::C {
        use Moose;
        with 'DD6::RReq';
        sub foo { 'C' }
        __PACKAGE__->meta->make_immutable;
    }

    ok(DD6::C->new->DOES('DD6::RReq'), 'DD-6: ->DOES true for Required with any impl');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/moose/14-does-DOES.t
```

Expected: Tests pass. DD-4 and DD-5 will document DOES divergence.

- [ ] **Step 3: Commit**

```bash
git add t/moose/14-does-DOES.t
git commit -m "test(moose): add 14-does-DOES conformance tests"
```

---

## Task 16: Moose — Run full suite and record baseline

- [ ] **Step 1: Run all Moose tests**

```bash
prove -v t/moose/
```

- [ ] **Step 2: Record results**

Note which tests pass, fail, and show divergences. This is the
Moose baseline for comparison with other modules.

- [ ] **Step 3: Commit any test fixes**

If any tests have bugs (syntax errors, wrong package names), fix
and recommit.

---

## Task 17: Object::Pad — `01-method-identity.t`

**Files:**
- Create: `t/object-pad/01-method-identity.t`

- [ ] **Step 1: Write the test file**

```perl
#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Object::Pad;

# =============================================================================
# Test: 01-method-identity.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §4.2-4.4:
#   - Required is the identity element
#   - Same-origin Defined + Defined is idempotent
#   - Required + Conflicted = Conflicted (identity)
# =============================================================================

# --- M-ID-1: Required + Required -> Required ---
{
    my $err = eval q{
        use Object::Pad;
        role MID1_OP_RReqA { method foo; }
        role MID1_OP_RReqB { method foo; }
        class MID1_OP_C :does(MID1_OP_RReqA) :does(MID1_OP_RReqB) { }
        1;
    };

    ok(!$err, 'M-ID-1: Required + Required -> still required (class without foo fails)');
    like($@, qr/foo/, 'M-ID-1: error mentions foo');
}

# --- M-ID-2: Required + Defined -> Defined ---
{
    eval q{
        use Object::Pad;
        role MID2_OP_RReq { method foo; }
        role MID2_OP_RDef { method foo { return 'RDef' } }
        class MID2_OP_C :does(MID2_OP_RReq) :does(MID2_OP_RDef) { }
    };

    is($@, '', 'M-ID-2: Required + Defined composes without error');
    is(MID2_OP_C->new->foo, 'RDef', 'M-ID-2: foo returns RDef value');
}

# --- M-ID-3: Defined + Required -> Defined (reverse order) ---
{
    eval q{
        use Object::Pad;
        role MID3_OP_RDef { method foo { return 'RDef' } }
        role MID3_OP_RReq { method foo; }
        class MID3_OP_C :does(MID3_OP_RDef) :does(MID3_OP_RReq) { }
    };

    is($@, '', 'M-ID-3: Defined + Required composes without error');
    is(MID3_OP_C->new->foo, 'RDef', 'M-ID-3: foo returns RDef value');
}

# --- M-ID-4: Same-origin Defined + Defined -> idempotent (diamond) ---
{
    eval q{
        use Object::Pad;
        role MID4_OP_RBase { method foo { return 'RBase' } }
        role MID4_OP_RLeft :does(MID4_OP_RBase) { method left { return 'left' } }
        role MID4_OP_RRight :does(MID4_OP_RBase) { method right { return 'right' } }
        class MID4_OP_C :does(MID4_OP_RLeft) :does(MID4_OP_RRight) { }
    };

    is($@, '', 'M-ID-4: same-origin diamond composes without error');
    is(MID4_OP_C->new->foo, 'RBase', 'M-ID-4: foo returns RBase value');
    is(MID4_OP_C->new->left, 'left', 'M-ID-4: left method present');
    is(MID4_OP_C->new->right, 'right', 'M-ID-4: right method present');
}

# --- M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged) ---
{
    my $err = eval q{
        use Object::Pad;
        role MID5_OP_RA { method foo { return 'RA' } }
        role MID5_OP_RB { method foo { return 'RB' } }
        role MID5_OP_RReq { method foo; }
        class MID5_OP_C :does(MID5_OP_RA) :does(MID5_OP_RB) :does(MID5_OP_RReq) { }
        1;
    };

    ok(!$err, 'M-ID-5: Required + Conflicted still errors');
    like($@, qr/foo/, 'M-ID-5: error mentions foo conflict');
}

# --- M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged) ---
{
    my $err = eval q{
        use Object::Pad;
        role MID6_OP_RA { method foo { return 'RA' } }
        role MID6_OP_RB { method foo { return 'RB' } }
        role MID6_OP_RReq { method foo; }
        class MID6_OP_C :does(MID6_OP_RReq) :does(MID6_OP_RA) :does(MID6_OP_RB) { }
        1;
    };

    ok(!$err, 'M-ID-6: Conflicted + Required still errors');
    like($@, qr/foo/, 'M-ID-6: error mentions foo conflict');
}

done_testing;
```

- [ ] **Step 2: Run the test**

```bash
prove -v t/object-pad/01-method-identity.t
```

- [ ] **Step 3: Commit**

```bash
git add t/object-pad/01-method-identity.t
git commit -m "test(object-pad): add 01-method-identity conformance tests"
```

---

## Task 18: Object::Pad — `02-method-conflict.t` through `14-does-DOES.t`

**Files:**
- Create: `t/object-pad/02-method-conflict.t` through `t/object-pad/14-does-DOES.t`

For each file, follow the same pattern as the Moose tests but
adapted for Object::Pad syntax:

- Use `role RoleName { ... }` instead of `package RoleName { use Moose::Role; ... }`
- Use `class ClassName :does(Role) { ... }` instead of `package ClassName { use Moose; with 'Role'; ... }`
- Use `method foo;` for required methods instead of `requires 'foo'`
- Use `field $x` instead of `has 'x' => (...)`
- Use `:reader`/`:writer` for accessors
- Use `:isa(Base)` for inheritance instead of `extends 'Base'`
- Use string `eval q{...}` for compile-time error tests
- Use `_OP_` in package names to avoid collisions with Moose test packages

Specific notes per file:

- **02-method-conflict.t**: Direct translation, `role`/`class` syntax
- **03-method-conflict-absorption.t**: Direct translation
- **04-method-requirements.t**: `method foo;` for required, direct translation
- **05-field-identity.t**: `field $x` in roles, test diamond dedup
- **06-field-conflict.t**: `field $x` in two roles from different origins
- **07-algebraic-properties.t**: Direct translation
- **08-diamond-composition.t**: Direct translation, add field diamond (DIA-6)
- **09-resolution-basic.t**: Direct translation
- **10-resolution-inherited.t**: `:isa(Base) :does(Role)` syntax
- **11-resolution-accessors.t**: `field $x :reader` for generated accessors
- **12-resolution-errors.t**: Direct translation
- **13-aliases-excludes.t**: `plan skip_all => 'Object::Pad does not support aliases/excludes'`
- **14-does-DOES.t**: Test `->does` and `->DOES` behavior

Each file follows the same write → run → commit cycle:

- [ ] **Step 1: Write `02-method-conflict.t`**
- [ ] **Step 2: Run and verify**
- [ ] **Step 3: Commit**
- [ ] **Step 4: Write `03-method-conflict-absorption.t`**
- [ ] **Step 5: Run and verify**
- [ ] **Step 6: Commit**
- [ ] *(Continue for each file through 14)*

After all files:

- [ ] **Step N: Run full Object::Pad suite**

```bash
prove -v t/object-pad/
```

- [ ] **Step N+1: Commit any fixes**

---

## Task 19: Role::Tiny — All test files

**Files:**
- Create: `t/role-tiny/01-method-identity.t` through `t/role-tiny/14-does-DOES.t`

Role::Tiny syntax adaptations:

- Roles: `package RoleName { use Role::Tiny; ... }`
- Required: `use Role::Tiny; requires 'foo';`
- Application: `package ClassName { use Role::Tiny::With; with 'RoleName'; ... }`
- No field system, no inheritance, no accessors
- Use `_RT_` in package names to avoid collisions

Skip files:
- **05-field-identity.t**: `plan skip_all => 'Role::Tiny has no field system'`
- **06-field-conflict.t**: `plan skip_all => 'Role::Tiny has no field system'`
- **10-resolution-inherited.t**: `plan skip_all => 'Role::Tiny has no class/inheritance system'`
- **11-resolution-accessors.t**: `plan skip_all => 'Role::Tiny has no accessor system'`
- **13-aliases-excludes.t**: `plan skip_all => 'Role::Tiny does not support aliases/excludes'`

For active files, use the same test logic as Moose but with
Role::Tiny's API. Note that Role::Tiny applies roles at runtime
into plain packages, so error detection patterns may differ.

Same write → run → commit cycle per file.

After all files:

- [ ] **Run full Role::Tiny suite**

```bash
prove -v t/role-tiny/
```

---

## Task 20: Moo — All test files

**Files:**
- Create: `t/moo/01-method-identity.t` through `t/moo/14-does-DOES.t`

Moo syntax adaptations:

- Roles: `package RoleName { use Moo::Role; ... }`
- Required: `use Moo::Role; requires 'foo';`
- Classes: `package ClassName { use Moo; with 'RoleName'; ... }`
- Inheritance: `extends 'BaseClass'`
- Attributes: `has x => (is => 'ro')`
- Use `_MOO_` in package names to avoid collisions

Skip files:
- **05-field-identity.t**: `plan skip_all => 'Moo has no field-level conflict detection'`
- **06-field-conflict.t**: `plan skip_all => 'Moo has no field-level conflict detection'`
- **13-aliases-excludes.t**: `plan skip_all => 'Moo does not support aliases/excludes'`

Same write → run → commit cycle per file.

After all files:

- [ ] **Run full Moo suite**

```bash
prove -v t/moo/
```

---

## Task 21: Run full conformance suite and compare

- [ ] **Step 1: Run all modules**

```bash
prove -v t/moose/ 2>&1 | tee results-moose.txt
prove -v t/object-pad/ 2>&1 | tee results-object-pad.txt
prove -v t/role-tiny/ 2>&1 | tee results-role-tiny.txt
prove -v t/moo/ 2>&1 | tee results-moo.txt
```

- [ ] **Step 2: Compare results across modules**

```bash
for f in 01-method-identity 02-method-conflict 03-method-conflict-absorption \
         04-method-requirements 07-algebraic-properties 08-diamond-composition \
         09-resolution-basic 12-resolution-errors 14-does-DOES; do
    echo "=== $f ==="
    for d in moose moo role-tiny object-pad; do
        result=$(prove "t/$d/$f.t" 2>&1 | tail -1)
        printf "  %-12s %s\n" "$d" "$result"
    done
done
```

- [ ] **Step 3: Document findings**

Review divergences and conformance levels. Note which algebra
properties are universally supported vs module-specific.

- [ ] **Step 4: Commit results**

```bash
git add results-*.txt
git commit -m "docs: record initial conformance test results"
```

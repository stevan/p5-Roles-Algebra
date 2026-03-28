#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 09-resolution-basic.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §8.1-8.3:
#   - Explicit class method resolves conflicts and satisfies requirements
#
# MAJOR DIVERGENCE: Object::Pad does NOT allow class methods to resolve
# role method conflicts. Any method name clash (even `method foo` in a class
# that also :does a role providing foo) is a fatal compile-time error.
# RES-1, RES-3, RES-4, and RES-9 are affected by this.
# RES-5 is also affected: a role that resolves sub-role conflicts cannot
# pass that resolution through to a consuming class.
# =============================================================================

use Object::Pad;

# --- RES-1: Class method resolves conflict ---
# DIVERGENCE: Object::Pad does NOT allow this. The conflict is unresolvable.
{
    role OP09_RES1_RA { method foo { 'RA' } }
    role OP09_RES1_RB { method foo { 'RB' } }

    my $err = eval q{
        use Object::Pad;
        class OP09_RES1_C :does(OP09_RES1_RA) :does(OP09_RES1_RB) {
            method foo { 'C' }
        }
        1;
    };

    # Object::Pad: conflict is unresolvable by class method.
    ok(!$err, 'RES-1: DIVERGENCE — Object::Pad cannot resolve conflict via class method');
    like($@, qr/foo/, 'RES-1: error mentions foo');
    note('Moose allows class method to resolve; Object::Pad does not');
}

# --- RES-2: Class method satisfies requirement ---
# Object::Pad: a plain `sub` in the class CAN satisfy a requirement.
{
    role OP09_RES2_RReq { method foo; }

    my $err = eval q{
        use Object::Pad;
        class OP09_RES2_C :does(OP09_RES2_RReq) {
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'RES-2: class sub satisfies requirement');
    is(OP09_RES2_C->new->foo, 'C', 'RES-2: foo from C');
}

# --- RES-3: Class method overrides role method (precedence) ---
# DIVERGENCE: Object::Pad does NOT allow class methods to override role methods.
# A `method foo` in the class clashes with the role's foo.
# A `sub foo` works but generates a warning.
{
    role OP09_RES3_RA { method foo { 'RA' } }

    my $err = eval q{
        use Object::Pad;
        class OP09_RES3_C :does(OP09_RES3_RA) {
            method foo { 'C' }
        }
        1;
    };

    ok(!$err, 'RES-3: DIVERGENCE — Object::Pad class method clashes with role method');
    like($@, qr/foo/, 'RES-3: error mentions foo');
    note('Moose allows class method to override role method; Object::Pad does not');
}

# --- RES-4: Partial resolution — one resolved, one left ---
# DIVERGENCE: Object::Pad cannot resolve either conflict via class methods.
{
    role OP09_RES4_RA {
        method foo { 'RA' }
        method bar { 'RA' }
    }
    role OP09_RES4_RB {
        method foo { 'RB' }
        method bar { 'RB' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP09_RES4_C :does(OP09_RES4_RA) :does(OP09_RES4_RB) {
            method foo { 'C' }
        }
        1;
    };

    # Both foo and bar conflict; Object::Pad reports at least one.
    ok(!$err, 'RES-4: conflicts detected (partial resolution impossible in Object::Pad)');
    like($@, qr/foo|bar/, 'RES-4: error mentions at least one conflicting method');
}

# --- RES-5: Role resolves sub-role conflict ---
# DIVERGENCE: Object::Pad does NOT allow a role's method to override sub-role
# methods when the composite role is flattened into a class.
{
    role OP09_RES5_RA { method foo { 'RA' } }
    role OP09_RES5_RB { method foo { 'RB' } }
    role OP09_RES5_RC :does(OP09_RES5_RA) :does(OP09_RES5_RB) {
        method foo { 'RC' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP09_RES5_C :does(OP09_RES5_RC) { }
        1;
    };

    # Object::Pad: when RC is applied to C, the sub-role methods (RA::foo, RB::foo)
    # still clash with RC::foo.
    ok(!$err, 'RES-5: DIVERGENCE — role resolution does not survive flattening into class');
    like($@, qr/foo/, 'RES-5: error mentions foo');
    note('Moose allows role-level resolution; Object::Pad re-exposes sub-role conflicts');
}

done_testing;

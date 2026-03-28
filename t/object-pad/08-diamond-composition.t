#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 08-diamond-composition.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §6.3:
#   - Diamond composition through multiple paths
#
# Object::Pad correctly handles diamond composition for same-origin methods
# and fields, deduplicating them.
# =============================================================================

use Object::Pad;

# --- DIA-1: Classic diamond — no conflict ---
{
    role OP08_DIA1_RBase { method m { 'base' } }
    role OP08_DIA1_RLeft :does(OP08_DIA1_RBase) {
        method left { 'L' }
    }
    role OP08_DIA1_RRight :does(OP08_DIA1_RBase) {
        method right { 'R' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP08_DIA1_C :does(OP08_DIA1_RLeft) :does(OP08_DIA1_RRight) { }
        1;
    };

    is($@, '', 'DIA-1: classic diamond composes without error');
    is(OP08_DIA1_C->new->m, 'base', 'DIA-1: m from RBase');
    is(OP08_DIA1_C->new->left, 'L', 'DIA-1: left present');
    is(OP08_DIA1_C->new->right, 'R', 'DIA-1: right present');
}

# --- DIA-2: Diamond — one branch overrides ---
# DIVERGENCE: Object::Pad doesn't allow a consuming role to override a
# sub-role's method. The role declaration itself succeeds at role-level,
# but when the class applies both branches, the method from RBase (through
# RRight) clashes with RLeft's override.
{
    role OP08_DIA2_RBase { method m { 'base' } }
    role OP08_DIA2_RLeft :does(OP08_DIA2_RBase) {
        method m { 'left' }  # overrides RBase::m at role level
    }
    role OP08_DIA2_RRight :does(OP08_DIA2_RBase) { }

    my $err = eval q{
        use Object::Pad;
        class OP08_DIA2_C :does(OP08_DIA2_RLeft) :does(OP08_DIA2_RRight) { }
        1;
    };

    # m has different origins: RLeft vs RBase (through RRight)
    ok(!$err, 'DIA-2: one-branch override produces conflict');
    like($@, qr/m\b/, 'DIA-2: error mentions method m');
}

# --- DIA-3: Diamond — both branches override, different implementations ---
{
    role OP08_DIA3_RBase { method m { 'base' } }
    role OP08_DIA3_RLeft :does(OP08_DIA3_RBase) {
        method m { 'left' }
    }
    role OP08_DIA3_RRight :does(OP08_DIA3_RBase) {
        method m { 'right' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP08_DIA3_C :does(OP08_DIA3_RLeft) :does(OP08_DIA3_RRight) { }
        1;
    };

    ok(!$err, 'DIA-3: both-override diamond produces conflict');
    like($@, qr/m\b/, 'DIA-3: error mentions method m');
}

# --- DIA-4: Diamond — neither branch overrides ---
{
    role OP08_DIA4_RBase { method m { 'base' } }
    role OP08_DIA4_RLeft :does(OP08_DIA4_RBase) { }
    role OP08_DIA4_RRight :does(OP08_DIA4_RBase) { }

    my $err = eval q{
        use Object::Pad;
        class OP08_DIA4_C :does(OP08_DIA4_RLeft) :does(OP08_DIA4_RRight) { }
        1;
    };

    is($@, '', 'DIA-4: neither-override diamond composes without error');
    is(OP08_DIA4_C->new->m, 'base', 'DIA-4: m from RBase');
}

# --- DIA-5: Deep diamond — three levels ---
{
    role OP08_DIA5_RBase { method m { 'base' } }
    role OP08_DIA5_RMid :does(OP08_DIA5_RBase) { }
    role OP08_DIA5_RLeft :does(OP08_DIA5_RMid) { }
    role OP08_DIA5_RRight :does(OP08_DIA5_RMid) { }

    my $err = eval q{
        use Object::Pad;
        class OP08_DIA5_C :does(OP08_DIA5_RLeft) :does(OP08_DIA5_RRight) { }
        1;
    };

    is($@, '', 'DIA-5: deep diamond composes without error');
    is(OP08_DIA5_C->new->m, 'base', 'DIA-5: m from RBase through three levels');
}

# --- DIA-6: Diamond with fields ---
{
    role OP08_DIA6_RBase {
        field $x :reader = 'base';
        method m { 'base' }
    }
    role OP08_DIA6_RLeft :does(OP08_DIA6_RBase) { }
    role OP08_DIA6_RRight :does(OP08_DIA6_RBase) { }

    my $err = eval q{
        use Object::Pad;
        class OP08_DIA6_C :does(OP08_DIA6_RLeft) :does(OP08_DIA6_RRight) { }
        1;
    };

    is($@, '', 'DIA-6: diamond with fields composes without error');
    is(OP08_DIA6_C->new->x, 'base', 'DIA-6: field x present');
    is(OP08_DIA6_C->new->m, 'base', 'DIA-6: method m present');
}

done_testing;

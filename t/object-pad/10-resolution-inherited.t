#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 10-resolution-inherited.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §8.3.1:
#   - Inherited method satisfies Required
#   - Inherited method does NOT resolve Conflicted
#   - Role method takes precedence over inherited
# =============================================================================

use Object::Pad;

# --- RES-INH-1: Inherited method satisfies Required ---
{
    role OP10_RINH1_RReq { method foo; }
    class OP10_RINH1_Base {
        method foo { 'Base' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP10_RINH1_C :isa(OP10_RINH1_Base) :does(OP10_RINH1_RReq) { }
        1;
    };

    is($@, '', 'RES-INH-1: inherited method satisfies requirement');
    is(OP10_RINH1_C->new->foo, 'Base', 'RES-INH-1: foo from Base');
}

# --- RES-INH-2: Inherited method does NOT resolve Conflicted ---
{
    role OP10_RINH2_RA { method foo { 'RA' } }
    role OP10_RINH2_RB { method foo { 'RB' } }
    class OP10_RINH2_Base {
        method foo { 'Base' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP10_RINH2_C :isa(OP10_RINH2_Base) :does(OP10_RINH2_RA) :does(OP10_RINH2_RB) { }
        1;
    };

    # Algebra says inherited should NOT resolve conflict.
    # Object::Pad also does NOT resolve — CONFORMANT.
    ok(!$err, 'RES-INH-2: CONFORMANT — inherited method does NOT resolve conflict');
    like($@, qr/foo/, 'RES-INH-2: error mentions foo');
}

# --- RES-INH-3: Role method takes precedence over inherited ---
{
    role OP10_RINH3_RA { method foo { 'RA' } }
    class OP10_RINH3_Base {
        method foo { 'Base' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP10_RINH3_C :isa(OP10_RINH3_Base) :does(OP10_RINH3_RA) { }
        1;
    };

    is($@, '', 'RES-INH-3: role method over inherited composes fine');
    is(OP10_RINH3_C->new->foo, 'RA', 'RES-INH-3: foo from RA (flattening)');
}

done_testing;

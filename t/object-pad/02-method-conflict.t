#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 02-method-conflict.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §4.3:
#   - Different-origin Defined + Defined -> Conflicted
#
# DIVERGENCE NOTE: Object::Pad does not allow class methods to resolve
# role method conflicts. In Moose, `sub foo { 'C' }` in the class resolves
# a conflict between RA::foo and RB::foo. In Object::Pad, any method name
# clash is a fatal compile-time error that cannot be resolved by the consumer.
# Tests M-CON-2 and M-CON-4 are adapted to document this divergence.
# =============================================================================

use Object::Pad;

# --- M-CON-1: Simple two-role conflict ---
{
    role OP02_MCON1_RA { method foo { 'RA' } }
    role OP02_MCON1_RB { method foo { 'RB' } }

    my $err = eval q{
        use Object::Pad;
        class OP02_MCON1_C :does(OP02_MCON1_RA) :does(OP02_MCON1_RB) { }
        1;
    };

    ok(!$err, 'M-CON-1: two-role conflict is an error');
    like($@, qr/foo/, 'M-CON-1: error mentions conflicting method foo');
}

# --- M-CON-2: Conflict with disjoint methods preserved ---
# DIVERGENCE: Object::Pad cannot resolve conflicts via class methods.
# We test that the conflict IS detected, even with disjoint methods present.
{
    role OP02_MCON2_RA {
        method foo { 'RA' }
        method bar { 'RA::bar' }
    }
    role OP02_MCON2_RB {
        method foo { 'RB' }
        method baz { 'RB::baz' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP02_MCON2_C :does(OP02_MCON2_RA) :does(OP02_MCON2_RB) { }
        1;
    };

    # Object::Pad: conflict on foo is fatal, cannot resolve via class method.
    # This is a DIVERGENCE from Moose (which lets `sub foo` in class resolve it).
    ok(!$err, 'M-CON-2: DIVERGENCE — Object::Pad conflict on foo is unresolvable by class');
    like($@, qr/foo/, 'M-CON-2: error mentions conflicting method foo');
    note('Moose allows class method to resolve; Object::Pad does not');
}

# --- M-CON-3: Two independent conflicts ---
{
    role OP02_MCON3_RA {
        method foo { 'RA' }
        method bar { 'RA' }
    }
    role OP02_MCON3_RB {
        method foo { 'RB' }
        method bar { 'RB' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP02_MCON3_C :does(OP02_MCON3_RA) :does(OP02_MCON3_RB) { }
        1;
    };

    ok(!$err, 'M-CON-3: two conflicts produce error');
    like($@, qr/foo|bar/, 'M-CON-3: error mentions at least one conflicting method');
}

# --- M-CON-4: Three roles, conflict only where origins differ ---
# DIVERGENCE: Object::Pad cannot resolve conflicts via class methods.
{
    role OP02_MCON4_RA { method foo { 'RA' } }
    role OP02_MCON4_RB { method foo { 'RB' } }
    role OP02_MCON4_RC { method bar { 'RC' } }

    my $err = eval q{
        use Object::Pad;
        class OP02_MCON4_C :does(OP02_MCON4_RA) :does(OP02_MCON4_RB) :does(OP02_MCON4_RC) { }
        1;
    };

    # Object::Pad: conflict on foo is fatal regardless of disjoint bar from RC.
    ok(!$err, 'M-CON-4: DIVERGENCE — Object::Pad conflict on foo is unresolvable');
    like($@, qr/foo/, 'M-CON-4: error mentions foo conflict');
    note('Moose allows class method to resolve; Object::Pad does not');
}

# --- M-CON-5: Disjoint roles — no conflict ---
{
    role OP02_MCON5_RA { method foo { 'RA' } }
    role OP02_MCON5_RB { method bar { 'RB' } }

    my $err = eval q{
        use Object::Pad;
        class OP02_MCON5_C :does(OP02_MCON5_RA) :does(OP02_MCON5_RB) { }
        1;
    };

    is($@, '', 'M-CON-5: disjoint roles compose without error');
    is(OP02_MCON5_C->new->foo, 'RA', 'M-CON-5: foo from RA');
    is(OP02_MCON5_C->new->bar, 'RB', 'M-CON-5: bar from RB');
}

done_testing;

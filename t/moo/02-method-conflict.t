#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 02-method-conflict.t (Moo)
#
# Tests ROLE_ALGEBRA.md §4.3:
#   - Different-origin Defined + Defined -> Conflicted
# =============================================================================

# --- M-CON-1: Simple two-role conflict ---
{
    package MOO_MCON1::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MCON1::RB { use Moo::Role; sub foo { 'RB' } }

    my $err = eval {
        package MOO_MCON1::C {
            use Moo;
            with 'MOO_MCON1::RA', 'MOO_MCON1::RB';
        }
        1;
    };

    ok(!$err, 'M-CON-1: two-role conflict is an error');
    like($@, qr/foo/, 'M-CON-1: error mentions conflicting method foo');
}

# --- M-CON-2: Conflict with disjoint methods preserved ---
{
    package MOO_MCON2::RA {
        use Moo::Role;
        sub foo { 'RA' }
        sub bar { 'RA::bar' }
    }
    package MOO_MCON2::RB {
        use Moo::Role;
        sub foo { 'RB' }
        sub baz { 'RB::baz' }
    }

    eval {
        package MOO_MCON2::C {
            use Moo;
            sub foo { 'C' }
            with 'MOO_MCON2::RA', 'MOO_MCON2::RB';
        }
    };

    is($@, '', 'M-CON-2: conflict resolved by class method, no error');
    is(MOO_MCON2::C->new->foo, 'C', 'M-CON-2: foo from class');
    is(MOO_MCON2::C->new->bar, 'RA::bar', 'M-CON-2: bar from RA');
    is(MOO_MCON2::C->new->baz, 'RB::baz', 'M-CON-2: baz from RB');
}

# --- M-CON-3: Two independent conflicts ---
{
    package MOO_MCON3::RA {
        use Moo::Role;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package MOO_MCON3::RB {
        use Moo::Role;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package MOO_MCON3::C {
            use Moo;
            with 'MOO_MCON3::RA', 'MOO_MCON3::RB';
        }
        1;
    };

    ok(!$err, 'M-CON-3: two conflicts produce error');
    like($@, qr/foo|bar/, 'M-CON-3: error mentions at least one conflicting method');
}

# --- M-CON-4: Three roles, conflict only where origins differ ---
{
    package MOO_MCON4::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MCON4::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_MCON4::RC { use Moo::Role; sub bar { 'RC' } }

    eval {
        package MOO_MCON4::C {
            use Moo;
            sub foo { 'C' }
            with 'MOO_MCON4::RA', 'MOO_MCON4::RB', 'MOO_MCON4::RC';
        }
    };

    is($@, '', 'M-CON-4: conflict resolved, disjoint method fine');
    is(MOO_MCON4::C->new->foo, 'C', 'M-CON-4: foo from C');
    is(MOO_MCON4::C->new->bar, 'RC', 'M-CON-4: bar from RC');
}

# --- M-CON-5: Disjoint roles — no conflict ---
{
    package MOO_MCON5::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MCON5::RB { use Moo::Role; sub bar { 'RB' } }

    eval {
        package MOO_MCON5::C {
            use Moo;
            with 'MOO_MCON5::RA', 'MOO_MCON5::RB';
        }
    };

    is($@, '', 'M-CON-5: disjoint roles compose without error');
    is(MOO_MCON5::C->new->foo, 'RA', 'M-CON-5: foo from RA');
    is(MOO_MCON5::C->new->bar, 'RB', 'M-CON-5: bar from RB');
}

done_testing;

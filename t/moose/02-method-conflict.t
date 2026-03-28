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

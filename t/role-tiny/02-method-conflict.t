#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 02-method-conflict.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §4.3:
#   - Different-origin Defined + Defined -> Conflicted
# =============================================================================

# --- M-CON-1: Simple two-role conflict ---
{
    package RT_MCON1::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MCON1::RB { use Role::Tiny; sub foo { 'RB' } }

    my $err = eval {
        package RT_MCON1::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MCON1::RA', 'RT_MCON1::RB';
        }
        1;
    };

    ok(!$err, 'M-CON-1: two-role conflict is an error');
    like($@, qr/foo/, 'M-CON-1: error mentions conflicting method foo');
}

# --- M-CON-2: Conflict with disjoint methods preserved ---
{
    package RT_MCON2::RA {
        use Role::Tiny;
        sub foo { 'RA' }
        sub bar { 'RA::bar' }
    }
    package RT_MCON2::RB {
        use Role::Tiny;
        sub foo { 'RB' }
        sub baz { 'RB::baz' }
    }

    eval {
        package RT_MCON2::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            sub foo { 'C' }
            with 'RT_MCON2::RA', 'RT_MCON2::RB';
        }
    };

    is($@, '', 'M-CON-2: conflict resolved by class method, no error');
    is(RT_MCON2::C->new->foo, 'C', 'M-CON-2: foo from class');
    is(RT_MCON2::C->new->bar, 'RA::bar', 'M-CON-2: bar from RA');
    is(RT_MCON2::C->new->baz, 'RB::baz', 'M-CON-2: baz from RB');
}

# --- M-CON-3: Two independent conflicts ---
{
    package RT_MCON3::RA {
        use Role::Tiny;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package RT_MCON3::RB {
        use Role::Tiny;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package RT_MCON3::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MCON3::RA', 'RT_MCON3::RB';
        }
        1;
    };

    ok(!$err, 'M-CON-3: two conflicts produce error');
    like($@, qr/foo|bar/, 'M-CON-3: error mentions at least one conflicting method');
}

# --- M-CON-4: Three roles, conflict only where origins differ ---
{
    package RT_MCON4::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MCON4::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_MCON4::RC { use Role::Tiny; sub bar { 'RC' } }

    eval {
        package RT_MCON4::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            sub foo { 'C' }
            with 'RT_MCON4::RA', 'RT_MCON4::RB', 'RT_MCON4::RC';
        }
    };

    is($@, '', 'M-CON-4: conflict resolved, disjoint method fine');
    is(RT_MCON4::C->new->foo, 'C', 'M-CON-4: foo from C');
    is(RT_MCON4::C->new->bar, 'RC', 'M-CON-4: bar from RC');
}

# --- M-CON-5: Disjoint roles — no conflict ---
{
    package RT_MCON5::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MCON5::RB { use Role::Tiny; sub bar { 'RB' } }

    eval {
        package RT_MCON5::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MCON5::RA', 'RT_MCON5::RB';
        }
    };

    is($@, '', 'M-CON-5: disjoint roles compose without error');
    is(RT_MCON5::C->new->foo, 'RA', 'M-CON-5: foo from RA');
    is(RT_MCON5::C->new->bar, 'RB', 'M-CON-5: bar from RB');
}

done_testing;

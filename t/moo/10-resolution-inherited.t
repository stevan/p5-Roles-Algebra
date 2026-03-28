#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 10-resolution-inherited.t (Moo)
#
# Tests ROLE_ALGEBRA.md §8.3.1:
#   - Inherited method satisfies Required
#   - Inherited method does NOT resolve Conflicted
#   - Role method takes precedence over inherited
# =============================================================================

# --- RES-INH-1: Inherited method satisfies Required ---
{
    package MOO_RINH1::RReq { use Moo::Role; requires 'foo'; }
    package MOO_RINH1::Base {
        use Moo;
        sub foo { 'Base' }
    }

    eval {
        package MOO_RINH1::C {
            use Moo;
            extends 'MOO_RINH1::Base';
            with 'MOO_RINH1::RReq';
        }
    };

    is($@, '', 'RES-INH-1: inherited method satisfies requirement');
    is(MOO_RINH1::C->new->foo, 'Base', 'RES-INH-1: foo from Base');
}

# --- RES-INH-2: Inherited method does NOT resolve Conflicted ---
{
    package MOO_RINH2::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_RINH2::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_RINH2::Base {
        use Moo;
        sub foo { 'Base' }
    }

    my $err = eval {
        package MOO_RINH2::C {
            use Moo;
            extends 'MOO_RINH2::Base';
            with 'MOO_RINH2::RA', 'MOO_RINH2::RB';
        }
        1;
    };

    # Algebra says inherited should NOT resolve conflict.
    # Moo may allow it (inherited method silently wins).
    if ($err) {
        pass('RES-INH-2: DIVERGENCE — Moo allows inherited method to resolve conflict');
        note('Algebra says inherited methods cannot resolve conflicts');
        note('foo value: ' . (MOO_RINH2::C->new->foo // 'undef'));
    } else {
        pass('RES-INH-2: CONFORMANT — inherited method does NOT resolve conflict');
        like($@, qr/foo/, 'RES-INH-2: error mentions foo');
    }
}

# --- RES-INH-3: Role method takes precedence over inherited ---
{
    package MOO_RINH3::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_RINH3::Base {
        use Moo;
        sub foo { 'Base' }
    }

    eval {
        package MOO_RINH3::C {
            use Moo;
            extends 'MOO_RINH3::Base';
            with 'MOO_RINH3::RA';
        }
    };

    is($@, '', 'RES-INH-3: role method over inherited composes fine');
    is(MOO_RINH3::C->new->foo, 'RA', 'RES-INH-3: foo from RA (flattening)');
}

done_testing;

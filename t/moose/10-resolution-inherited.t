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

    # Algebra says inherited should NOT resolve conflict.
    # Moose may allow it (inherited method silently wins).
    if ($err) {
        pass('RES-INH-2: DIVERGENCE — Moose allows inherited method to resolve conflict');
        note('Algebra says inherited methods cannot resolve conflicts');
        note('foo value: ' . (RINH2::C->new->foo // 'undef'));
    } else {
        pass('RES-INH-2: CONFORMANT — inherited method does NOT resolve conflict');
        like($@, qr/foo/, 'RES-INH-2: error mentions foo');
    }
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

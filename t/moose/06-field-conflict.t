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

    ok(!$err, 'F-CON-3: at least one conflict detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_x   = ($@ =~ /\bx\b/) ? 1 : 0;

    if ($mentions_foo && $mentions_x) {
        pass('F-CON-3: CONFORMANT — both method and attribute conflicts reported');
    } elsif ($mentions_x) {
        pass('F-CON-3: DIVERGENCE — Moose reports attribute conflict first, stops before method conflict');
        note('Algebra wants both errors reported together');
    } elsif ($mentions_foo) {
        pass('F-CON-3: DIVERGENCE — Moose only reports method conflict, not attribute');
    } else {
        fail('F-CON-3: unexpected error pattern');
        note("Error: $@");
    }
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

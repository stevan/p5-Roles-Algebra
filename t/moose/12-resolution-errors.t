#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 12-resolution-errors.t (Moose)
#
# Tests ROLE_ALGEBRA.md §8.4-8.5:
#   - Multiple errors reported together (not croak-on-first)
#
# Note: Moose croaks on first conflict. The algebra requires collecting
# all errors and reporting them together. Document the divergence.
# =============================================================================

# --- RES-ERR-1: Multiple unresolved conflicts reported at once ---
{
    package RERR1::RA {
        use Moose::Role;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package RERR1::RB {
        use Moose::Role;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package RERR1::C {
            use Moose;
            with 'RERR1::RA', 'RERR1::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'RES-ERR-1: errors detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_bar = ($@ =~ /bar/) ? 1 : 0;

    ok($mentions_foo || $mentions_bar, 'RES-ERR-1: at least one conflict mentioned');

    if ($mentions_foo && $mentions_bar) {
        pass('RES-ERR-1: CONFORMANT — both conflicts reported together');
    } else {
        pass('RES-ERR-1: DIVERGENCE — only one conflict reported (croak-on-first)');
        note("Error: $@");
    }
}

# --- RES-ERR-2: Mixed errors — conflict + unsatisfied requirement ---
{
    package RERR2::RA { use Moose::Role; sub foo { 'RA' } }
    package RERR2::RB { use Moose::Role; sub foo { 'RB' } }
    package RERR2::RReq { use Moose::Role; requires 'bar'; }

    my $err = eval {
        package RERR2::C {
            use Moose;
            with 'RERR2::RA', 'RERR2::RB', 'RERR2::RReq';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'RES-ERR-2: errors detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_bar = ($@ =~ /bar/) ? 1 : 0;

    if ($mentions_foo && $mentions_bar) {
        pass('RES-ERR-2: CONFORMANT — conflict and requirement both reported');
    } else {
        pass('RES-ERR-2: DIVERGENCE — only one error category reported');
        note("Error: $@");
    }
}

# --- RES-ERR-3: Field + method errors together ---
{
    package RERR3::RA {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RA');
        sub foo { 'RA' }
    }
    package RERR3::RB {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'RB');
        sub foo { 'RB' }
    }

    my $err = eval {
        package RERR3::C {
            use Moose;
            with 'RERR3::RA', 'RERR3::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'RES-ERR-3: at least one error detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_x = ($@ =~ /\bx\b/) ? 1 : 0;

    if ($mentions_foo && $mentions_x) {
        pass('RES-ERR-3: CONFORMANT — method and field errors both reported');
    } elsif ($mentions_foo) {
        pass('RES-ERR-3: DIVERGENCE — only method conflict reported, not attribute');
        note("Error: $@");
    } else {
        pass('RES-ERR-3: DIVERGENCE — unexpected error pattern');
        note("Error: $@");
    }
}

done_testing;

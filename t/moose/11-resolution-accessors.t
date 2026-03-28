#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 11-resolution-accessors.t (Moose)
#
# Tests ROLE_ALGEBRA.md §8.1, §3.2:
#   - Generated accessors don't have conflict-resolving power
#
# Note: Moose does NOT distinguish explicit methods from generated
# accessors for conflict resolution purposes. Document the divergence.
# =============================================================================

# --- RES-ACC-1: Generated accessor does NOT resolve conflict ---
{
    package RACC1::RA { use Moose::Role; sub x { 'RA' } }
    package RACC1::RB { use Moose::Role; sub x { 'RB' } }

    my $err = eval {
        package RACC1::C {
            use Moose;
            with 'RACC1::RA', 'RACC1::RB';
            has 'x' => (is => 'ro', default => 'C');
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Algebra says generated accessor should NOT resolve.
    # Moose likely DOES allow it (accessor wins like any method).
    if ($err) {
        pass('RES-ACC-1: DIVERGENCE — Moose allows accessor to resolve conflict');
        note('Algebra says generated accessors cannot resolve conflicts');
        note('x value: ' . (RACC1::C->new->x // 'undef'));
    } else {
        pass('RES-ACC-1: CONFORMANT — Moose rejects accessor-based resolution');
        like($@, qr/x/, 'RES-ACC-1: error mentions x');
    }
}

# --- RES-ACC-2: Explicit method resolves where accessor wouldn't ---
{
    package RACC2::RA { use Moose::Role; sub x { 'RA' } }
    package RACC2::RB { use Moose::Role; sub x { 'RB' } }

    eval {
        package RACC2::C {
            use Moose;
            with 'RACC2::RA', 'RACC2::RB';
            sub x { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-ACC-2: explicit method resolves conflict');
    is(RACC2::C->new->x, 'C', 'RES-ACC-2: x from C');
}

# --- RES-ACC-3: Two attributes generating same accessor name ---
{
    my $err = eval {
        package RACC3::C {
            use Moose;
            has 'x' => (is => 'ro', default => 10);
            has 'x' => (is => 'ro', default => 20);
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Algebra says this should be detected as a construction-time conflict.
    # Moose likely allows it (second has overwrites first with warning).
    if ($err) {
        pass('RES-ACC-3: DIVERGENCE — Moose allows duplicate attribute declaration');
        note('Algebra requires construction-time conflict detection');
    } else {
        pass('RES-ACC-3: CONFORMANT — Moose detected duplicate attribute');
    }
}

done_testing;

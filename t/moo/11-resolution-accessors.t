#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 11-resolution-accessors.t (Moo)
#
# Tests ROLE_ALGEBRA.md §8.1, §3.2:
#   - Generated accessors don't have conflict-resolving power
#
# Note: Moo does NOT distinguish explicit methods from generated
# accessors for conflict resolution purposes. Document the divergence.
# =============================================================================

# --- RES-ACC-1: Generated accessor does NOT resolve conflict ---
{
    package MOO_RACC1::RA { use Moo::Role; sub x { 'RA' } }
    package MOO_RACC1::RB { use Moo::Role; sub x { 'RB' } }

    my $err = eval {
        package MOO_RACC1::C {
            use Moo;
            has 'x' => (is => 'ro', default => sub { 'C' });
            with 'MOO_RACC1::RA', 'MOO_RACC1::RB';
        }
        1;
    };

    # Algebra says generated accessor should NOT resolve.
    # Moo likely DOES allow it (accessor wins like any method).
    if ($err) {
        pass('RES-ACC-1: DIVERGENCE — Moo allows accessor to resolve conflict');
        note('Algebra says generated accessors cannot resolve conflicts');
        note('x value: ' . (MOO_RACC1::C->new->x // 'undef'));
    } else {
        pass('RES-ACC-1: CONFORMANT — Moo rejects accessor-based resolution');
        like($@, qr/x/, 'RES-ACC-1: error mentions x');
    }
}

# --- RES-ACC-2: Explicit method resolves where accessor wouldn't ---
{
    package MOO_RACC2::RA { use Moo::Role; sub x { 'RA' } }
    package MOO_RACC2::RB { use Moo::Role; sub x { 'RB' } }

    eval {
        package MOO_RACC2::C {
            use Moo;
            sub x { 'C' }
            with 'MOO_RACC2::RA', 'MOO_RACC2::RB';
        }
    };

    is($@, '', 'RES-ACC-2: explicit method resolves conflict');
    is(MOO_RACC2::C->new->x, 'C', 'RES-ACC-2: x from C');
}

# --- RES-ACC-3: Two attributes generating same accessor name ---
{
    my $err = eval {
        package MOO_RACC3::C {
            use Moo;
            has 'x' => (is => 'ro', default => sub { 10 });
            has 'x' => (is => 'ro', default => sub { 20 });
        }
        1;
    };

    # Algebra says this should be detected as a construction-time conflict.
    # Moo likely allows it (second has overwrites first with warning).
    if ($err) {
        pass('RES-ACC-3: DIVERGENCE — Moo allows duplicate attribute declaration');
        note('Algebra requires construction-time conflict detection');
    } else {
        pass('RES-ACC-3: CONFORMANT — Moo detected duplicate attribute');
    }
}

done_testing;

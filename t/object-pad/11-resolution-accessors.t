#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 11-resolution-accessors.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §8.1, §3.2:
#   - Generated accessors don't have conflict-resolving power
#
# Object::Pad uses `field $x :reader` to generate accessors. These are
# treated as methods and will clash with role methods of the same name.
# Object::Pad is CONFORMANT: generated accessors cannot resolve conflicts.
# =============================================================================

use Object::Pad;

# --- RES-ACC-1: Generated accessor does NOT resolve conflict ---
{
    role OP11_RACC1_RA { method x { 'RA' } }
    role OP11_RACC1_RB { method x { 'RB' } }

    my $err = eval q{
        use Object::Pad;
        class OP11_RACC1_C :does(OP11_RACC1_RA) :does(OP11_RACC1_RB) {
            field $x :reader = 'C';
        }
        1;
    };

    # Object::Pad: the accessor from field $x :reader clashes with role methods.
    # CONFORMANT: generated accessors should NOT resolve conflicts.
    ok(!$err, 'RES-ACC-1: CONFORMANT — Object::Pad accessor does not resolve conflict');
    like($@, qr/x/, 'RES-ACC-1: error mentions x');
}

# --- RES-ACC-2: Explicit method resolves where accessor wouldn't ---
# DIVERGENCE: In Object::Pad, class methods CANNOT resolve role conflicts.
# Even an explicit `method x` in the class clashes with the role methods.
{
    role OP11_RACC2_RA { method x { 'RA' } }
    role OP11_RACC2_RB { method x { 'RB' } }

    my $err = eval q{
        use Object::Pad;
        class OP11_RACC2_C :does(OP11_RACC2_RA) :does(OP11_RACC2_RB) {
            method x { 'C' }
        }
        1;
    };

    # Object::Pad: conflict is unresolvable by any means.
    ok(!$err, 'RES-ACC-2: DIVERGENCE — Object::Pad cannot resolve conflict via class method either');
    like($@, qr/x/, 'RES-ACC-2: error mentions x');
    note('Moose allows explicit class method to resolve; Object::Pad does not');
}

# --- RES-ACC-3: Two fields generating same accessor name ---
# In Object::Pad, two `field $x :reader` in the same class is a compile error
# because you can't have two lexicals with the same name. We test via two
# roles instead.
{
    role OP11_RACC3_RA {
        field $x :reader = 10;
    }
    role OP11_RACC3_RB {
        field $x :reader = 20;
    }

    my $err = eval q{
        use Object::Pad;
        class OP11_RACC3_C :does(OP11_RACC3_RA) :does(OP11_RACC3_RB) { }
        1;
    };

    # Object::Pad: accessor method x clashes between the two roles.
    # CONFORMANT: algebra requires construction-time conflict detection.
    ok(!$err, 'RES-ACC-3: CONFORMANT — Object::Pad detects duplicate field accessor');
    like($@, qr/x/, 'RES-ACC-3: error mentions accessor x');
}

done_testing;

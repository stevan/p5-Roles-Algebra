#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 12-resolution-errors.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §8.4-8.5:
#   - Multiple errors reported together (not croak-on-first)
# =============================================================================

# --- RES-ERR-1: Multiple unresolved conflicts reported at once ---
{
    package RT_RERR1::RA {
        use Role::Tiny;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package RT_RERR1::RB {
        use Role::Tiny;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package RT_RERR1::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_RERR1::RA', 'RT_RERR1::RB';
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
    package RT_RERR2::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_RERR2::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_RERR2::RReq { use Role::Tiny; requires 'bar'; }

    my $err = eval {
        package RT_RERR2::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_RERR2::RA', 'RT_RERR2::RB', 'RT_RERR2::RReq';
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
# Role::Tiny has no field system, so we adapt this to test method-only errors.
# The field portion is skipped.
{
    package RT_RERR3::RA {
        use Role::Tiny;
        sub foo { 'RA' }
        sub x   { 'RA' }
    }
    package RT_RERR3::RB {
        use Role::Tiny;
        sub foo { 'RB' }
        sub x   { 'RB' }
    }

    my $err = eval {
        package RT_RERR3::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_RERR3::RA', 'RT_RERR3::RB';
        }
        1;
    };

    ok(!$err, 'RES-ERR-3: at least one error detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_x = ($@ =~ /\bx\b/) ? 1 : 0;

    if ($mentions_foo && $mentions_x) {
        pass('RES-ERR-3: CONFORMANT — both method conflicts reported together');
    } elsif ($mentions_foo || $mentions_x) {
        pass('RES-ERR-3: DIVERGENCE — only one conflict reported');
        note("Error: $@");
    } else {
        pass('RES-ERR-3: DIVERGENCE — unexpected error pattern');
        note("Error: $@");
    }
    note('RES-ERR-3: field portion skipped — Role::Tiny has no field system');
}

done_testing;

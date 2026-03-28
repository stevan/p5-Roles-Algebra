#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 12-resolution-errors.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §8.4-8.5:
#   - Multiple errors reported together (not croak-on-first)
#
# Object::Pad appears to croak on the first clash encountered, not
# collecting all errors. Document the behavior.
# =============================================================================

use Object::Pad;

# --- RES-ERR-1: Multiple unresolved conflicts reported at once ---
{
    role OP12_RERR1_RA {
        method foo { 'RA' }
        method bar { 'RA' }
    }
    role OP12_RERR1_RB {
        method foo { 'RB' }
        method bar { 'RB' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP12_RERR1_C :does(OP12_RERR1_RA) :does(OP12_RERR1_RB) { }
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
    role OP12_RERR2_RA { method foo { 'RA' } }
    role OP12_RERR2_RB { method foo { 'RB' } }
    role OP12_RERR2_RReq { method bar; }

    my $err = eval q{
        use Object::Pad;
        class OP12_RERR2_C :does(OP12_RERR2_RA) :does(OP12_RERR2_RB) :does(OP12_RERR2_RReq) { }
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
    role OP12_RERR3_RA {
        field $x :reader = 'RA';
        method foo { 'RA' }
    }
    role OP12_RERR3_RB {
        field $x :reader = 'RB';
        method foo { 'RB' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP12_RERR3_C :does(OP12_RERR3_RA) :does(OP12_RERR3_RB) { }
        1;
    };

    ok(!$err, 'RES-ERR-3: at least one error detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_x = ($@ =~ /\bx\b/) ? 1 : 0;

    if ($mentions_foo && $mentions_x) {
        pass('RES-ERR-3: CONFORMANT — method and field errors both reported');
    } elsif ($mentions_x) {
        pass('RES-ERR-3: DIVERGENCE — only accessor conflict reported, not method');
        note("Error: $@");
    } elsif ($mentions_foo) {
        pass('RES-ERR-3: DIVERGENCE — only method conflict reported, not field accessor');
        note("Error: $@");
    } else {
        fail('RES-ERR-3: unexpected error pattern');
        note("Error: $@");
    }
}

done_testing;

#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 01-method-identity.t (Moose)
#
# Tests ROLE_ALGEBRA.md §4.2-4.4:
#   - Required is the identity element
#   - Same-origin Defined + Defined is idempotent
#   - Required + Conflicted = Conflicted (identity)
# =============================================================================

# --- M-ID-1: Required + Required -> Required ---
# Two roles both require the same method. Composed result still requires it.
{
    package MID1::RReqA { use Moose::Role; requires 'foo'; }
    package MID1::RReqB { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MID1::C {
            use Moose;
            with 'MID1::RReqA', 'MID1::RReqB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ID-1: Required + Required -> still required (class without foo fails)');
    like($@, qr/foo/, 'M-ID-1: error mentions foo');
}

# --- M-ID-2: Required + Defined -> Defined ---
# One role requires, another provides. Requirement satisfied.
{
    package MID2::RReq { use Moose::Role; requires 'foo'; }
    package MID2::RDef { use Moose::Role; sub foo { 'RDef' } }

    eval {
        package MID2::C {
            use Moose;
            with 'MID2::RReq', 'MID2::RDef';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-ID-2: Required + Defined composes without error');
    is(MID2::C->new->foo, 'RDef', 'M-ID-2: foo returns RDef value');
}

# --- M-ID-3: Defined + Required -> Defined (reverse order) ---
# Same as M-ID-2 but composed in opposite order.
{
    package MID3::RDef { use Moose::Role; sub foo { 'RDef' } }
    package MID3::RReq { use Moose::Role; requires 'foo'; }

    eval {
        package MID3::C {
            use Moose;
            with 'MID3::RDef', 'MID3::RReq';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-ID-3: Defined + Required composes without error');
    is(MID3::C->new->foo, 'RDef', 'M-ID-3: foo returns RDef value');
}

# --- M-ID-4: Same-origin Defined + Defined -> idempotent (diamond) ---
# Two roles that both consumed a common base role. The shared method
# has the same origin and composes without conflict.
{
    package MID4::RBase { use Moose::Role; sub foo { 'RBase' } }
    package MID4::RLeft {
        use Moose::Role;
        with 'MID4::RBase';
        sub left { 'left' }
    }
    package MID4::RRight {
        use Moose::Role;
        with 'MID4::RBase';
        sub right { 'right' }
    }

    eval {
        package MID4::C {
            use Moose;
            with 'MID4::RLeft', 'MID4::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-ID-4: same-origin diamond composes without error');
    is(MID4::C->new->foo, 'RBase', 'M-ID-4: foo returns RBase value');
    is(MID4::C->new->left, 'left', 'M-ID-4: left method present');
    is(MID4::C->new->right, 'right', 'M-ID-4: right method present');
}

# --- M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged) ---
# A Required method composed with an already-Conflicted slot leaves
# the conflict intact.
{
    package MID5::RA { use Moose::Role; sub foo { 'RA' } }
    package MID5::RB { use Moose::Role; sub foo { 'RB' } }
    package MID5::RReq { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MID5::C {
            use Moose;
            with 'MID5::RA', 'MID5::RB', 'MID5::RReq';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ID-5: Required + Conflicted still errors');
    like($@, qr/foo/, 'M-ID-5: error mentions foo conflict');
}

# --- M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged) ---
# Reverse composition order of M-ID-5.
{
    package MID6::RA { use Moose::Role; sub foo { 'RA' } }
    package MID6::RB { use Moose::Role; sub foo { 'RB' } }
    package MID6::RReq { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MID6::C {
            use Moose;
            with 'MID6::RReq', 'MID6::RA', 'MID6::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ID-6: Conflicted + Required still errors');
    like($@, qr/foo/, 'M-ID-6: error mentions foo conflict');
}

done_testing;

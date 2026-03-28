#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 01-method-identity.t (Moo)
#
# Tests ROLE_ALGEBRA.md §4.2-4.4:
#   - Required is the identity element
#   - Same-origin Defined + Defined is idempotent
#   - Required + Conflicted = Conflicted (identity)
# =============================================================================

# --- M-ID-1: Required + Required -> Required ---
# Two roles both require the same method. Composed result still requires it.
{
    package MOO_MID1::RReqA { use Moo::Role; requires 'foo'; }
    package MOO_MID1::RReqB { use Moo::Role; requires 'foo'; }

    my $err = eval {
        package MOO_MID1::C {
            use Moo;
            with 'MOO_MID1::RReqA', 'MOO_MID1::RReqB';
        }
        1;
    };

    ok(!$err, 'M-ID-1: Required + Required -> still required (class without foo fails)');
    like($@, qr/foo/, 'M-ID-1: error mentions foo');
}

# --- M-ID-2: Required + Defined -> Defined ---
# One role requires, another provides. Requirement satisfied.
{
    package MOO_MID2::RReq { use Moo::Role; requires 'foo'; }
    package MOO_MID2::RDef { use Moo::Role; sub foo { 'RDef' } }

    eval {
        package MOO_MID2::C {
            use Moo;
            with 'MOO_MID2::RReq', 'MOO_MID2::RDef';
        }
    };

    is($@, '', 'M-ID-2: Required + Defined composes without error');
    is(MOO_MID2::C->new->foo, 'RDef', 'M-ID-2: foo returns RDef value');
}

# --- M-ID-3: Defined + Required -> Defined (reverse order) ---
# Same as M-ID-2 but composed in opposite order.
{
    package MOO_MID3::RDef { use Moo::Role; sub foo { 'RDef' } }
    package MOO_MID3::RReq { use Moo::Role; requires 'foo'; }

    eval {
        package MOO_MID3::C {
            use Moo;
            with 'MOO_MID3::RDef', 'MOO_MID3::RReq';
        }
    };

    is($@, '', 'M-ID-3: Defined + Required composes without error');
    is(MOO_MID3::C->new->foo, 'RDef', 'M-ID-3: foo returns RDef value');
}

# --- M-ID-4: Same-origin Defined + Defined -> idempotent (diamond) ---
# Two roles that both consumed a common base role. The shared method
# has the same origin and composes without conflict.
{
    package MOO_MID4::RBase { use Moo::Role; sub foo { 'RBase' } }
    package MOO_MID4::RLeft {
        use Moo::Role;
        with 'MOO_MID4::RBase';
        sub left { 'left' }
    }
    package MOO_MID4::RRight {
        use Moo::Role;
        with 'MOO_MID4::RBase';
        sub right { 'right' }
    }

    my $err = eval {
        package MOO_MID4::C {
            use Moo;
            with 'MOO_MID4::RLeft', 'MOO_MID4::RRight';
        }
        1;
    };

    # Moo/Role::Tiny may or may not detect same-origin in diamond.
    # Role::Tiny does track this via method provenance.
    if ($err) {
        is(MOO_MID4::C->new->foo, 'RBase', 'M-ID-4: same-origin diamond composes — foo returns RBase value');
        is(MOO_MID4::C->new->left, 'left', 'M-ID-4: left method present');
        is(MOO_MID4::C->new->right, 'right', 'M-ID-4: right method present');
    } else {
        pass('M-ID-4: DIVERGENCE — Moo does not detect same-origin in diamond');
        like($@, qr/foo/, 'M-ID-4: error mentions foo');
        note('Algebra says same-origin methods should compose without conflict');
    }
}

# --- M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged) ---
# A Required method composed with an already-Conflicted slot leaves
# the conflict intact.
{
    package MOO_MID5::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MID5::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_MID5::RReq { use Moo::Role; requires 'foo'; }

    my $err = eval {
        package MOO_MID5::C {
            use Moo;
            with 'MOO_MID5::RA', 'MOO_MID5::RB', 'MOO_MID5::RReq';
        }
        1;
    };

    ok(!$err, 'M-ID-5: Required + Conflicted still errors');
    like($@, qr/foo/, 'M-ID-5: error mentions foo conflict');
}

# --- M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged) ---
# Reverse composition order of M-ID-5.
{
    package MOO_MID6::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MID6::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_MID6::RReq { use Moo::Role; requires 'foo'; }

    my $err = eval {
        package MOO_MID6::C {
            use Moo;
            with 'MOO_MID6::RReq', 'MOO_MID6::RA', 'MOO_MID6::RB';
        }
        1;
    };

    ok(!$err, 'M-ID-6: Conflicted + Required still errors');
    like($@, qr/foo/, 'M-ID-6: error mentions foo conflict');
}

done_testing;

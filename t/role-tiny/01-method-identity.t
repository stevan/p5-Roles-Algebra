#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 01-method-identity.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §4.2-4.4:
#   - Required is the identity element
#   - Same-origin Defined + Defined is idempotent
#   - Required + Conflicted = Conflicted (identity)
# =============================================================================

# --- M-ID-1: Required + Required -> Required ---
# Two roles both require the same method. Composed result still requires it.
{
    package RT_MID1::RReqA { use Role::Tiny; requires 'foo'; }
    package RT_MID1::RReqB { use Role::Tiny; requires 'foo'; }

    my $err = eval {
        package RT_MID1::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MID1::RReqA', 'RT_MID1::RReqB';
        }
        1;
    };

    ok(!$err, 'M-ID-1: Required + Required -> still required (class without foo fails)');
    like($@, qr/foo/, 'M-ID-1: error mentions foo');
}

# --- M-ID-2: Required + Defined -> Defined ---
# One role requires, another provides. Requirement satisfied.
{
    package RT_MID2::RReq { use Role::Tiny; requires 'foo'; }
    package RT_MID2::RDef { use Role::Tiny; sub foo { 'RDef' } }

    eval {
        package RT_MID2::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MID2::RReq', 'RT_MID2::RDef';
        }
    };

    is($@, '', 'M-ID-2: Required + Defined composes without error');
    is(RT_MID2::C->new->foo, 'RDef', 'M-ID-2: foo returns RDef value');
}

# --- M-ID-3: Defined + Required -> Defined (reverse order) ---
# Same as M-ID-2 but composed in opposite order.
{
    package RT_MID3::RDef { use Role::Tiny; sub foo { 'RDef' } }
    package RT_MID3::RReq { use Role::Tiny; requires 'foo'; }

    eval {
        package RT_MID3::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MID3::RDef', 'RT_MID3::RReq';
        }
    };

    is($@, '', 'M-ID-3: Defined + Required composes without error');
    is(RT_MID3::C->new->foo, 'RDef', 'M-ID-3: foo returns RDef value');
}

# --- M-ID-4: Same-origin Defined + Defined -> idempotent (diamond) ---
# Two roles that both consumed a common base role. The shared method
# has the same origin and composes without conflict.
{
    package RT_MID4::RBase { use Role::Tiny; sub foo { 'RBase' } }
    package RT_MID4::RLeft {
        use Role::Tiny;
        with 'RT_MID4::RBase';
        sub left { 'left' }
    }
    package RT_MID4::RRight {
        use Role::Tiny;
        with 'RT_MID4::RBase';
        sub right { 'right' }
    }

    eval {
        package RT_MID4::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MID4::RLeft', 'RT_MID4::RRight';
        }
    };

    is($@, '', 'M-ID-4: same-origin diamond composes without error');
    is(RT_MID4::C->new->foo, 'RBase', 'M-ID-4: foo returns RBase value');
    is(RT_MID4::C->new->left, 'left', 'M-ID-4: left method present');
    is(RT_MID4::C->new->right, 'right', 'M-ID-4: right method present');
}

# --- M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged) ---
# A Required method composed with an already-Conflicted slot leaves
# the conflict intact.
{
    package RT_MID5::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MID5::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_MID5::RReq { use Role::Tiny; requires 'foo'; }

    my $err = eval {
        package RT_MID5::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MID5::RA', 'RT_MID5::RB', 'RT_MID5::RReq';
        }
        1;
    };

    ok(!$err, 'M-ID-5: Required + Conflicted still errors');
    like($@, qr/foo/, 'M-ID-5: error mentions foo conflict');
}

# --- M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged) ---
# Reverse composition order of M-ID-5.
{
    package RT_MID6::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MID6::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_MID6::RReq { use Role::Tiny; requires 'foo'; }

    my $err = eval {
        package RT_MID6::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MID6::RReq', 'RT_MID6::RA', 'RT_MID6::RB';
        }
        1;
    };

    ok(!$err, 'M-ID-6: Conflicted + Required still errors');
    like($@, qr/foo/, 'M-ID-6: error mentions foo conflict');
}

done_testing;

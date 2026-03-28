#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 01-method-identity.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §4.2-4.4:
#   - Required is the identity element
#   - Same-origin Defined + Defined is idempotent
#   - Required + Conflicted = Conflicted (identity)
# =============================================================================

use Object::Pad;

# --- M-ID-1: Required + Required -> Required ---
# Two roles both require the same method. Composed result still requires it.
{
    role OP01_MID1_RReqA { method foo; }
    role OP01_MID1_RReqB { method foo; }

    my $err = eval q{
        use Object::Pad;
        class OP01_MID1_C :does(OP01_MID1_RReqA) :does(OP01_MID1_RReqB) { }
        1;
    };

    ok(!$err, 'M-ID-1: Required + Required -> still required (class without foo fails)');
    like($@, qr/foo/, 'M-ID-1: error mentions foo');
}

# --- M-ID-2: Required + Defined -> Defined ---
# One role requires, another provides. Requirement satisfied.
{
    role OP01_MID2_RReq { method foo; }
    role OP01_MID2_RDef { method foo { 'RDef' } }

    my $err = eval q{
        use Object::Pad;
        class OP01_MID2_C :does(OP01_MID2_RReq) :does(OP01_MID2_RDef) { }
        1;
    };

    is($@, '', 'M-ID-2: Required + Defined composes without error');
    is(OP01_MID2_C->new->foo, 'RDef', 'M-ID-2: foo returns RDef value');
}

# --- M-ID-3: Defined + Required -> Defined (reverse order) ---
# Same as M-ID-2 but composed in opposite order.
{
    role OP01_MID3_RDef { method foo { 'RDef' } }
    role OP01_MID3_RReq { method foo; }

    my $err = eval q{
        use Object::Pad;
        class OP01_MID3_C :does(OP01_MID3_RDef) :does(OP01_MID3_RReq) { }
        1;
    };

    is($@, '', 'M-ID-3: Defined + Required composes without error');
    is(OP01_MID3_C->new->foo, 'RDef', 'M-ID-3: foo returns RDef value');
}

# --- M-ID-4: Same-origin Defined + Defined -> idempotent (diamond) ---
# Two roles that both consumed a common base role. The shared method
# has the same origin and composes without conflict.
{
    role OP01_MID4_RBase { method foo { 'RBase' } }
    role OP01_MID4_RLeft :does(OP01_MID4_RBase) {
        method left { 'left' }
    }
    role OP01_MID4_RRight :does(OP01_MID4_RBase) {
        method right { 'right' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP01_MID4_C :does(OP01_MID4_RLeft) :does(OP01_MID4_RRight) { }
        1;
    };

    is($@, '', 'M-ID-4: same-origin diamond composes without error');
    is(OP01_MID4_C->new->foo, 'RBase', 'M-ID-4: foo returns RBase value');
    is(OP01_MID4_C->new->left, 'left', 'M-ID-4: left method present');
    is(OP01_MID4_C->new->right, 'right', 'M-ID-4: right method present');
}

# --- M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged) ---
# A Required method composed with an already-Conflicted slot leaves
# the conflict intact.
{
    role OP01_MID5_RA { method foo { 'RA' } }
    role OP01_MID5_RB { method foo { 'RB' } }
    role OP01_MID5_RReq { method foo; }

    my $err = eval q{
        use Object::Pad;
        class OP01_MID5_C :does(OP01_MID5_RA) :does(OP01_MID5_RB) :does(OP01_MID5_RReq) { }
        1;
    };

    ok(!$err, 'M-ID-5: Required + Conflicted still errors');
    like($@, qr/foo/, 'M-ID-5: error mentions foo conflict');
}

# --- M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged) ---
# Reverse composition order of M-ID-5.
{
    role OP01_MID6_RA { method foo { 'RA' } }
    role OP01_MID6_RB { method foo { 'RB' } }
    role OP01_MID6_RReq { method foo; }

    my $err = eval q{
        use Object::Pad;
        class OP01_MID6_C :does(OP01_MID6_RReq) :does(OP01_MID6_RA) :does(OP01_MID6_RB) { }
        1;
    };

    ok(!$err, 'M-ID-6: Conflicted + Required still errors');
    like($@, qr/foo/, 'M-ID-6: error mentions foo conflict');
}

done_testing;

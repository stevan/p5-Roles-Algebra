#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 03-method-conflict-absorption.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §4.4:
#   - Conflicted absorbs further composition
#   - Third provider compounds, doesn't resolve
#
# DIVERGENCE NOTE: Object::Pad does not allow role methods to override
# sub-role methods when flattened into a class. M-ABS-2 is adapted
# because the intermediate role's resolution doesn't survive flattening.
# =============================================================================

use Object::Pad;

# --- M-ABS-1: Third provider compounds, doesn't resolve ---
{
    role OP03_MABS1_RA { method foo { 'RA' } }
    role OP03_MABS1_RB { method foo { 'RB' } }
    role OP03_MABS1_RC { method foo { 'RC' } }

    my $err = eval q{
        use Object::Pad;
        class OP03_MABS1_C :does(OP03_MABS1_RA) :does(OP03_MABS1_RB) :does(OP03_MABS1_RC) { }
        1;
    };

    ok(!$err, 'M-ABS-1: three-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-1: error mentions foo');
}

# --- M-ABS-2: Third role doesn't accidentally win ---
# DIVERGENCE: In Object::Pad, a role that composes two conflicting roles
# and provides its own method can define internally, but when that composite
# role is applied to a class, the sub-role methods still clash.
# We test this differently: the composite role RAB + RC still conflicts.
{
    role OP03_MABS2_RA { method foo { 'RA' } }
    role OP03_MABS2_RB { method foo { 'RB' } }
    role OP03_MABS2_RC { method foo { 'RC' } }

    # Compose RA+RB into a composite role first
    # Object::Pad allows a role to define foo alongside composed RA+RB
    role OP03_MABS2_RAB :does(OP03_MABS2_RA) :does(OP03_MABS2_RB) {
        method foo { 'RAB' }  # resolves at role level
    }

    my $err = eval q{
        use Object::Pad;
        class OP03_MABS2_C :does(OP03_MABS2_RAB) :does(OP03_MABS2_RC) { }
        1;
    };

    # Object::Pad: RAB's sub-role methods (RA::foo, RB::foo) plus RAB::foo plus RC::foo
    # all clash when flattened into the class.
    ok(!$err, 'M-ABS-2: resolved conflict + new origin still conflicts');
    like($@, qr/foo/, 'M-ABS-2: error mentions foo');
}

# --- M-ABS-3: Conflicted composed with empty role -> conflict persists ---
{
    role OP03_MABS3_RA { method foo { 'RA' } }
    role OP03_MABS3_RB { method foo { 'RB' } }
    role OP03_MABS3_REmpty { }

    my $err = eval q{
        use Object::Pad;
        class OP03_MABS3_C :does(OP03_MABS3_RA) :does(OP03_MABS3_RB) :does(OP03_MABS3_REmpty) { }
        1;
    };

    ok(!$err, 'M-ABS-3: empty role does not resolve conflict');
    like($@, qr/foo/, 'M-ABS-3: error mentions foo');
}

# --- M-ABS-4: Four roles all providing same method ---
{
    role OP03_MABS4_RA { method foo { 'RA' } }
    role OP03_MABS4_RB { method foo { 'RB' } }
    role OP03_MABS4_RC { method foo { 'RC' } }
    role OP03_MABS4_RD { method foo { 'RD' } }

    my $err = eval q{
        use Object::Pad;
        class OP03_MABS4_C
            :does(OP03_MABS4_RA) :does(OP03_MABS4_RB)
            :does(OP03_MABS4_RC) :does(OP03_MABS4_RD)
        { }
        1;
    };

    ok(!$err, 'M-ABS-4: four-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-4: error mentions foo');
}

done_testing;

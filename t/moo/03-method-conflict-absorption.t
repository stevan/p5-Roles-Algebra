#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 03-method-conflict-absorption.t (Moo)
#
# Tests ROLE_ALGEBRA.md §4.4:
#   - Conflicted absorbs further composition
#   - Third provider compounds, doesn't resolve
# =============================================================================

# --- M-ABS-1: Third provider compounds, doesn't resolve ---
{
    package MOO_MABS1::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MABS1::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_MABS1::RC { use Moo::Role; sub foo { 'RC' } }

    my $err = eval {
        package MOO_MABS1::C {
            use Moo;
            with 'MOO_MABS1::RA', 'MOO_MABS1::RB', 'MOO_MABS1::RC';
        }
        1;
    };

    ok(!$err, 'M-ABS-1: three-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-1: error mentions foo');
}

# --- M-ABS-2: Third role doesn't accidentally win ---
{
    package MOO_MABS2::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MABS2::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_MABS2::RC { use Moo::Role; sub foo { 'RC' } }

    # Compose RA+RB into a composite role first, then add RC
    package MOO_MABS2::RAB {
        use Moo::Role;
        sub foo { 'RAB' }  # resolve RA+RB conflict
        with 'MOO_MABS2::RA', 'MOO_MABS2::RB';
    }

    my $err = eval {
        package MOO_MABS2::C {
            use Moo;
            with 'MOO_MABS2::RAB', 'MOO_MABS2::RC';
        }
        1;
    };

    ok(!$err, 'M-ABS-2: resolved conflict + new origin still conflicts');
    like($@, qr/foo/, 'M-ABS-2: error mentions foo');
}

# --- M-ABS-3: Conflicted composed with empty role -> conflict persists ---
{
    package MOO_MABS3::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MABS3::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_MABS3::REmpty { use Moo::Role; }

    my $err = eval {
        package MOO_MABS3::C {
            use Moo;
            with 'MOO_MABS3::RA', 'MOO_MABS3::RB', 'MOO_MABS3::REmpty';
        }
        1;
    };

    ok(!$err, 'M-ABS-3: empty role does not resolve conflict');
    like($@, qr/foo/, 'M-ABS-3: error mentions foo');
}

# --- M-ABS-4: Four roles all providing same method ---
{
    package MOO_MABS4::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MABS4::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_MABS4::RC { use Moo::Role; sub foo { 'RC' } }
    package MOO_MABS4::RD { use Moo::Role; sub foo { 'RD' } }

    my $err = eval {
        package MOO_MABS4::C {
            use Moo;
            with 'MOO_MABS4::RA', 'MOO_MABS4::RB', 'MOO_MABS4::RC', 'MOO_MABS4::RD';
        }
        1;
    };

    ok(!$err, 'M-ABS-4: four-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-4: error mentions foo');
}

done_testing;

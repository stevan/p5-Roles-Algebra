#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 03-method-conflict-absorption.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §4.4:
#   - Conflicted absorbs further composition
#   - Third provider compounds, doesn't resolve
# =============================================================================

# --- M-ABS-1: Third provider compounds, doesn't resolve ---
{
    package RT_MABS1::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MABS1::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_MABS1::RC { use Role::Tiny; sub foo { 'RC' } }

    my $err = eval {
        package RT_MABS1::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MABS1::RA', 'RT_MABS1::RB', 'RT_MABS1::RC';
        }
        1;
    };

    ok(!$err, 'M-ABS-1: three-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-1: error mentions foo');
}

# --- M-ABS-2: Third role doesn't accidentally win ---
{
    package RT_MABS2::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MABS2::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_MABS2::RC { use Role::Tiny; sub foo { 'RC' } }

    # Compose RA+RB into a composite role first, then add RC
    package RT_MABS2::RAB {
        use Role::Tiny;
        with 'RT_MABS2::RA', 'RT_MABS2::RB';
        sub foo { 'RAB' }  # resolve RA+RB conflict
    }

    my $err = eval {
        package RT_MABS2::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MABS2::RAB', 'RT_MABS2::RC';
        }
        1;
    };

    ok(!$err, 'M-ABS-2: resolved conflict + new origin still conflicts');
    like($@, qr/foo/, 'M-ABS-2: error mentions foo');
}

# --- M-ABS-3: Conflicted composed with empty role -> conflict persists ---
{
    package RT_MABS3::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MABS3::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_MABS3::REmpty { use Role::Tiny; }

    my $err = eval {
        package RT_MABS3::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MABS3::RA', 'RT_MABS3::RB', 'RT_MABS3::REmpty';
        }
        1;
    };

    ok(!$err, 'M-ABS-3: empty role does not resolve conflict');
    like($@, qr/foo/, 'M-ABS-3: error mentions foo');
}

# --- M-ABS-4: Four roles all providing same method ---
{
    package RT_MABS4::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MABS4::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_MABS4::RC { use Role::Tiny; sub foo { 'RC' } }
    package RT_MABS4::RD { use Role::Tiny; sub foo { 'RD' } }

    my $err = eval {
        package RT_MABS4::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MABS4::RA', 'RT_MABS4::RB', 'RT_MABS4::RC', 'RT_MABS4::RD';
        }
        1;
    };

    ok(!$err, 'M-ABS-4: four-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-4: error mentions foo');
}

done_testing;

#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 03-method-conflict-absorption.t (Moose)
#
# Tests ROLE_ALGEBRA.md §4.4:
#   - Conflicted absorbs further composition
#   - Third provider compounds, doesn't resolve
# =============================================================================

# --- M-ABS-1: Third provider compounds, doesn't resolve ---
{
    package MABS1::RA { use Moose::Role; sub foo { 'RA' } }
    package MABS1::RB { use Moose::Role; sub foo { 'RB' } }
    package MABS1::RC { use Moose::Role; sub foo { 'RC' } }

    my $err = eval {
        package MABS1::C {
            use Moose;
            with 'MABS1::RA', 'MABS1::RB', 'MABS1::RC';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ABS-1: three-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-1: error mentions foo');
}

# --- M-ABS-2: Third role doesn't accidentally win ---
{
    package MABS2::RA { use Moose::Role; sub foo { 'RA' } }
    package MABS2::RB { use Moose::Role; sub foo { 'RB' } }
    package MABS2::RC { use Moose::Role; sub foo { 'RC' } }

    # Compose RA+RB into a composite role first, then add RC
    package MABS2::RAB {
        use Moose::Role;
        with 'MABS2::RA', 'MABS2::RB';
        sub foo { 'RAB' }  # resolve RA+RB conflict
    }

    my $err = eval {
        package MABS2::C {
            use Moose;
            with 'MABS2::RAB', 'MABS2::RC';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ABS-2: resolved conflict + new origin still conflicts');
    like($@, qr/foo/, 'M-ABS-2: error mentions foo');
}

# --- M-ABS-3: Conflicted composed with empty role -> conflict persists ---
{
    package MABS3::RA { use Moose::Role; sub foo { 'RA' } }
    package MABS3::RB { use Moose::Role; sub foo { 'RB' } }
    package MABS3::REmpty { use Moose::Role; }

    my $err = eval {
        package MABS3::C {
            use Moose;
            with 'MABS3::RA', 'MABS3::RB', 'MABS3::REmpty';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ABS-3: empty role does not resolve conflict');
    like($@, qr/foo/, 'M-ABS-3: error mentions foo');
}

# --- M-ABS-4: Four roles all providing same method ---
{
    package MABS4::RA { use Moose::Role; sub foo { 'RA' } }
    package MABS4::RB { use Moose::Role; sub foo { 'RB' } }
    package MABS4::RC { use Moose::Role; sub foo { 'RC' } }
    package MABS4::RD { use Moose::Role; sub foo { 'RD' } }

    my $err = eval {
        package MABS4::C {
            use Moose;
            with 'MABS4::RA', 'MABS4::RB', 'MABS4::RC', 'MABS4::RD';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-ABS-4: four-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-4: error mentions foo');
}

done_testing;

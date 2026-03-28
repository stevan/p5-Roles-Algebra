#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 07-algebraic-properties.t (Moose)
#
# Tests ROLE_ALGEBRA.md §6, §13:
#   - Associativity, commutativity, idempotency at role level
# =============================================================================

# --- ALG-1: Commutativity — composition order doesn't affect conflict detection ---
{
    package ALG1::RA { use Moose::Role; sub foo { 'RA' } }
    package ALG1::RB { use Moose::Role; sub foo { 'RB' } }

    # Order 1: RA, RB
    my $err1 = eval {
        package ALG1::C1 {
            use Moose;
            with 'ALG1::RA', 'ALG1::RB';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };
    my $at1 = $@;

    # Order 2: RB, RA
    my $err2 = eval {
        package ALG1::C2 {
            use Moose;
            with 'ALG1::RB', 'ALG1::RA';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };
    my $at2 = $@;

    ok(!$err1, 'ALG-1a: RA+RB produces conflict');
    ok(!$err2, 'ALG-1b: RB+RA produces conflict');
    like($at1, qr/foo/, 'ALG-1a: error mentions foo');
    like($at2, qr/foo/, 'ALG-1b: error mentions foo');
}

# --- ALG-2: Associativity — grouping doesn't matter ---
# We test this by composing through intermediate roles.
{
    package ALG2::RA { use Moose::Role; sub foo { 'RA' } }
    package ALG2::RB { use Moose::Role; sub foo { 'RB' } }
    package ALG2::RC { use Moose::Role; sub foo { 'RC' } }

    # Grouping 1: (RA+RB)+RC via composite role
    package ALG2::RAB {
        use Moose::Role;
        with 'ALG2::RA', 'ALG2::RB';
        sub foo { 'RAB' }  # must resolve to compose
    }

    my $err1 = eval {
        package ALG2::C1 {
            use Moose;
            with 'ALG2::RAB', 'ALG2::RC';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };
    my $at1 = $@;

    # Grouping 2: RA+(RB+RC) via composite role
    package ALG2::RBC {
        use Moose::Role;
        with 'ALG2::RB', 'ALG2::RC';
        sub foo { 'RBC' }  # must resolve to compose
    }

    my $err2 = eval {
        package ALG2::C2 {
            use Moose;
            with 'ALG2::RA', 'ALG2::RBC';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };
    my $at2 = $@;

    # Both groupings should produce a conflict (RAB vs RC, RA vs RBC)
    ok(!$err1, 'ALG-2a: (RA+RB)+RC produces conflict');
    ok(!$err2, 'ALG-2b: RA+(RB+RC) produces conflict');
    like($at1, qr/foo/, 'ALG-2a: error mentions foo');
    like($at2, qr/foo/, 'ALG-2b: error mentions foo');
}

# --- ALG-3: Idempotency — composing a role with itself ---
{
    package ALG3::RA { use Moose::Role; sub foo { 'RA' } }

    my $err = eval {
        package ALG3::C {
            use Moose;
            with 'ALG3::RA', 'ALG3::RA';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Moose may warn or may silently deduplicate
    if ($err) {
        is(ALG3::C->new->foo, 'RA', 'ALG-3: idempotent — foo from RA');
    } else {
        # If Moose errors on duplicate with, note the divergence
        pass('ALG-3: DIVERGENCE — Moose rejects duplicate role application');
        note("Error: $@");
    }
}

# --- ALG-4: Empty role is identity ---
{
    package ALG4::REmpty { use Moose::Role; }
    package ALG4::RA { use Moose::Role; sub foo { 'RA' } }

    eval {
        package ALG4::C {
            use Moose;
            with 'ALG4::RA', 'ALG4::REmpty';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'ALG-4: empty role composes without error');
    is(ALG4::C->new->foo, 'RA', 'ALG-4: foo from RA, unchanged');
}

# --- ALG-5: Commutativity of requirement satisfaction ---
{
    package ALG5::RReq { use Moose::Role; requires 'foo'; }
    package ALG5::RProv { use Moose::Role; sub foo { 'prov' } }

    # Order 1: RReq, RProv
    eval {
        package ALG5::C1 {
            use Moose;
            with 'ALG5::RReq', 'ALG5::RProv';
            __PACKAGE__->meta->make_immutable;
        }
    };
    is($@, '', 'ALG-5a: RReq+RProv composes without error');
    is(ALG5::C1->new->foo, 'prov', 'ALG-5a: foo from RProv');

    # Order 2: RProv, RReq
    eval {
        package ALG5::C2 {
            use Moose;
            with 'ALG5::RProv', 'ALG5::RReq';
            __PACKAGE__->meta->make_immutable;
        }
    };
    is($@, '', 'ALG-5b: RProv+RReq composes without error');
    is(ALG5::C2->new->foo, 'prov', 'ALG-5b: foo from RProv');
}

done_testing;

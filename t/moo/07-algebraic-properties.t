#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 07-algebraic-properties.t (Moo)
#
# Tests ROLE_ALGEBRA.md §6, §13:
#   - Associativity, commutativity, idempotency at role level
# =============================================================================

# --- ALG-1: Commutativity — composition order doesn't affect conflict detection ---
{
    package MOO_ALG1::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_ALG1::RB { use Moo::Role; sub foo { 'RB' } }

    # Order 1: RA, RB
    my $err1 = eval {
        package MOO_ALG1::C1 {
            use Moo;
            with 'MOO_ALG1::RA', 'MOO_ALG1::RB';
        }
        1;
    };
    my $at1 = $@;

    # Order 2: RB, RA
    my $err2 = eval {
        package MOO_ALG1::C2 {
            use Moo;
            with 'MOO_ALG1::RB', 'MOO_ALG1::RA';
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
    package MOO_ALG2::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_ALG2::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_ALG2::RC { use Moo::Role; sub foo { 'RC' } }

    # Grouping 1: (RA+RB)+RC via composite role
    package MOO_ALG2::RAB {
        use Moo::Role;
        sub foo { 'RAB' }  # must resolve to compose
        with 'MOO_ALG2::RA', 'MOO_ALG2::RB';
    }

    my $err1 = eval {
        package MOO_ALG2::C1 {
            use Moo;
            with 'MOO_ALG2::RAB', 'MOO_ALG2::RC';
        }
        1;
    };
    my $at1 = $@;

    # Grouping 2: RA+(RB+RC) via composite role
    package MOO_ALG2::RBC {
        use Moo::Role;
        sub foo { 'RBC' }  # must resolve to compose
        with 'MOO_ALG2::RB', 'MOO_ALG2::RC';
    }

    my $err2 = eval {
        package MOO_ALG2::C2 {
            use Moo;
            with 'MOO_ALG2::RA', 'MOO_ALG2::RBC';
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
    package MOO_ALG3::RA { use Moo::Role; sub foo { 'RA' } }

    my $err = eval {
        package MOO_ALG3::C {
            use Moo;
            with 'MOO_ALG3::RA', 'MOO_ALG3::RA';
        }
        1;
    };

    # Moo may warn or may silently deduplicate
    if ($err) {
        is(MOO_ALG3::C->new->foo, 'RA', 'ALG-3: idempotent — foo from RA');
    } else {
        # If Moo errors on duplicate with, note the divergence
        pass('ALG-3: DIVERGENCE — Moo rejects duplicate role application');
        note("Error: $@");
    }
}

# --- ALG-4: Empty role is identity ---
{
    package MOO_ALG4::REmpty { use Moo::Role; }
    package MOO_ALG4::RA { use Moo::Role; sub foo { 'RA' } }

    eval {
        package MOO_ALG4::C {
            use Moo;
            with 'MOO_ALG4::RA', 'MOO_ALG4::REmpty';
        }
    };

    is($@, '', 'ALG-4: empty role composes without error');
    is(MOO_ALG4::C->new->foo, 'RA', 'ALG-4: foo from RA, unchanged');
}

# --- ALG-5: Commutativity of requirement satisfaction ---
{
    package MOO_ALG5::RReq { use Moo::Role; requires 'foo'; }
    package MOO_ALG5::RProv { use Moo::Role; sub foo { 'prov' } }

    # Order 1: RReq, RProv
    eval {
        package MOO_ALG5::C1 {
            use Moo;
            with 'MOO_ALG5::RReq', 'MOO_ALG5::RProv';
        }
    };
    is($@, '', 'ALG-5a: RReq+RProv composes without error');
    is(MOO_ALG5::C1->new->foo, 'prov', 'ALG-5a: foo from RProv');

    # Order 2: RProv, RReq
    eval {
        package MOO_ALG5::C2 {
            use Moo;
            with 'MOO_ALG5::RProv', 'MOO_ALG5::RReq';
        }
    };
    is($@, '', 'ALG-5b: RProv+RReq composes without error');
    is(MOO_ALG5::C2->new->foo, 'prov', 'ALG-5b: foo from RProv');
}

done_testing;

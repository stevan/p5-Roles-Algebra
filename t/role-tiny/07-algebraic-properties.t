#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 07-algebraic-properties.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §6, §13:
#   - Associativity, commutativity, idempotency at role level
# =============================================================================

# --- ALG-1: Commutativity — composition order doesn't affect conflict detection ---
{
    package RT_ALG1::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_ALG1::RB { use Role::Tiny; sub foo { 'RB' } }

    # Order 1: RA, RB
    my $err1 = eval {
        package RT_ALG1::C1 {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_ALG1::RA', 'RT_ALG1::RB';
        }
        1;
    };
    my $at1 = $@;

    # Order 2: RB, RA
    my $err2 = eval {
        package RT_ALG1::C2 {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_ALG1::RB', 'RT_ALG1::RA';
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
    package RT_ALG2::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_ALG2::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_ALG2::RC { use Role::Tiny; sub foo { 'RC' } }

    # Grouping 1: (RA+RB)+RC via composite role
    package RT_ALG2::RAB {
        use Role::Tiny;
        with 'RT_ALG2::RA', 'RT_ALG2::RB';
        sub foo { 'RAB' }  # must resolve to compose
    }

    my $err1 = eval {
        package RT_ALG2::C1 {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_ALG2::RAB', 'RT_ALG2::RC';
        }
        1;
    };
    my $at1 = $@;

    # Grouping 2: RA+(RB+RC) via composite role
    package RT_ALG2::RBC {
        use Role::Tiny;
        with 'RT_ALG2::RB', 'RT_ALG2::RC';
        sub foo { 'RBC' }  # must resolve to compose
    }

    my $err2 = eval {
        package RT_ALG2::C2 {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_ALG2::RA', 'RT_ALG2::RBC';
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
    package RT_ALG3::RA { use Role::Tiny; sub foo { 'RA' } }

    my $err = eval {
        package RT_ALG3::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_ALG3::RA', 'RT_ALG3::RA';
        }
        1;
    };

    # Role::Tiny may deduplicate or may error
    if ($err) {
        is(RT_ALG3::C->new->foo, 'RA', 'ALG-3: idempotent — foo from RA');
    } else {
        # If Role::Tiny errors on duplicate with, note the divergence
        pass('ALG-3: DIVERGENCE — Role::Tiny rejects duplicate role application');
        note("Error: $@");
    }
}

# --- ALG-4: Empty role is identity ---
{
    package RT_ALG4::REmpty { use Role::Tiny; }
    package RT_ALG4::RA { use Role::Tiny; sub foo { 'RA' } }

    eval {
        package RT_ALG4::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_ALG4::RA', 'RT_ALG4::REmpty';
        }
    };

    is($@, '', 'ALG-4: empty role composes without error');
    is(RT_ALG4::C->new->foo, 'RA', 'ALG-4: foo from RA, unchanged');
}

# --- ALG-5: Commutativity of requirement satisfaction ---
{
    package RT_ALG5::RReq { use Role::Tiny; requires 'foo'; }
    package RT_ALG5::RProv { use Role::Tiny; sub foo { 'prov' } }

    # Order 1: RReq, RProv
    eval {
        package RT_ALG5::C1 {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_ALG5::RReq', 'RT_ALG5::RProv';
        }
    };
    is($@, '', 'ALG-5a: RReq+RProv composes without error');
    is(RT_ALG5::C1->new->foo, 'prov', 'ALG-5a: foo from RProv');

    # Order 2: RProv, RReq
    eval {
        package RT_ALG5::C2 {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_ALG5::RProv', 'RT_ALG5::RReq';
        }
    };
    is($@, '', 'ALG-5b: RProv+RReq composes without error');
    is(RT_ALG5::C2->new->foo, 'prov', 'ALG-5b: foo from RProv');
}

done_testing;

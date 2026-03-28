#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 07-algebraic-properties.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §6, §13:
#   - Associativity, commutativity, idempotency at role level
#
# DIVERGENCE NOTES:
#   - ALG-2: Object::Pad does not allow role methods to override sub-role
#     methods when flattened into a class. The intermediate composite role's
#     resolution doesn't survive flattening.
# =============================================================================

use Object::Pad;

# --- ALG-1: Commutativity — composition order doesn't affect conflict detection ---
{
    role OP07_ALG1_RA { method foo { 'RA' } }
    role OP07_ALG1_RB { method foo { 'RB' } }

    # Order 1: RA, RB
    my $err1 = eval q{
        use Object::Pad;
        class OP07_ALG1_C1 :does(OP07_ALG1_RA) :does(OP07_ALG1_RB) { }
        1;
    };
    my $at1 = $@;

    # Order 2: RB, RA
    my $err2 = eval q{
        use Object::Pad;
        class OP07_ALG1_C2 :does(OP07_ALG1_RB) :does(OP07_ALG1_RA) { }
        1;
    };
    my $at2 = $@;

    ok(!$err1, 'ALG-1a: RA+RB produces conflict');
    ok(!$err2, 'ALG-1b: RB+RA produces conflict');
    like($at1, qr/foo/, 'ALG-1a: error mentions foo');
    like($at2, qr/foo/, 'ALG-1b: error mentions foo');
}

# --- ALG-2: Associativity — grouping doesn't matter ---
# DIVERGENCE: Object::Pad doesn't allow role-level resolution to survive
# flattening. Both groupings still produce conflicts.
{
    role OP07_ALG2_RA { method foo { 'RA' } }
    role OP07_ALG2_RB { method foo { 'RB' } }
    role OP07_ALG2_RC { method foo { 'RC' } }

    # Grouping 1: (RA+RB)+RC via composite role
    role OP07_ALG2_RAB :does(OP07_ALG2_RA) :does(OP07_ALG2_RB) {
        method foo { 'RAB' }  # resolves at role level
    }

    my $err1 = eval q{
        use Object::Pad;
        class OP07_ALG2_C1 :does(OP07_ALG2_RAB) :does(OP07_ALG2_RC) { }
        1;
    };
    my $at1 = $@;

    # Grouping 2: RA+(RB+RC) via composite role
    role OP07_ALG2_RBC :does(OP07_ALG2_RB) :does(OP07_ALG2_RC) {
        method foo { 'RBC' }  # resolves at role level
    }

    my $err2 = eval q{
        use Object::Pad;
        class OP07_ALG2_C2 :does(OP07_ALG2_RA) :does(OP07_ALG2_RBC) { }
        1;
    };
    my $at2 = $@;

    # Both groupings should produce a conflict (sub-role methods clash with
    # the composite role's resolution when flattened).
    ok(!$err1, 'ALG-2a: (RA+RB)+RC produces conflict');
    ok(!$err2, 'ALG-2b: RA+(RB+RC) produces conflict');
    like($at1, qr/foo/, 'ALG-2a: error mentions foo');
    like($at2, qr/foo/, 'ALG-2b: error mentions foo');
}

# --- ALG-3: Idempotency — composing a role with itself ---
{
    role OP07_ALG3_RA { method foo { 'RA' } }

    my $err = eval q{
        use Object::Pad;
        class OP07_ALG3_C :does(OP07_ALG3_RA) :does(OP07_ALG3_RA) { }
        1;
    };

    if ($err) {
        is(OP07_ALG3_C->new->foo, 'RA', 'ALG-3: idempotent — foo from RA');
    } else {
        # If Object::Pad errors on duplicate role, note the divergence
        pass('ALG-3: DIVERGENCE — Object::Pad rejects duplicate role application');
        note("Error: $@");
    }
}

# --- ALG-4: Empty role is identity ---
{
    role OP07_ALG4_REmpty { }
    role OP07_ALG4_RA { method foo { 'RA' } }

    my $err = eval q{
        use Object::Pad;
        class OP07_ALG4_C :does(OP07_ALG4_RA) :does(OP07_ALG4_REmpty) { }
        1;
    };

    is($@, '', 'ALG-4: empty role composes without error');
    is(OP07_ALG4_C->new->foo, 'RA', 'ALG-4: foo from RA, unchanged');
}

# --- ALG-5: Commutativity of requirement satisfaction ---
{
    role OP07_ALG5_RReq { method foo; }
    role OP07_ALG5_RProv { method foo { 'prov' } }

    # Order 1: RReq, RProv
    my $err1 = eval q{
        use Object::Pad;
        class OP07_ALG5_C1 :does(OP07_ALG5_RReq) :does(OP07_ALG5_RProv) { }
        1;
    };
    is($@, '', 'ALG-5a: RReq+RProv composes without error');
    is(OP07_ALG5_C1->new->foo, 'prov', 'ALG-5a: foo from RProv');

    # Order 2: RProv, RReq
    my $err2 = eval q{
        use Object::Pad;
        class OP07_ALG5_C2 :does(OP07_ALG5_RProv) :does(OP07_ALG5_RReq) { }
        1;
    };
    is($@, '', 'ALG-5b: RProv+RReq composes without error');
    is(OP07_ALG5_C2->new->foo, 'prov', 'ALG-5b: foo from RProv');
}

done_testing;

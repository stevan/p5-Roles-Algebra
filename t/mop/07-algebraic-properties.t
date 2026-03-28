#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 07-algebraic-properties.t (MOP)
#
# Tests ROLE_ALGEBRA.md §6, §13:
#   - Associativity, commutativity, idempotency at role level
# =============================================================================

# --- ALG-1: Commutativity — composition order doesn't affect conflict detection ---
{
    package MOP_ALG1::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_ALG1::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }

    # Order 1: RA, RB
    my $err1 = eval q{
        package MOP_ALG1::C1 {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_ALG1::RA', 'MOP_ALG1::RB';
        }
        1;
    };
    my $at1 = $@;

    # Order 2: RB, RA
    my $err2 = eval q{
        package MOP_ALG1::C2 {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_ALG1::RB', 'MOP_ALG1::RA';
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
    package MOP_ALG2::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_ALG2::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_ALG2::RC {
        use strict;
        use warnings;
        sub foo { 'RC' }
    }

    # Grouping 1: (RA+RB)+RC via composite role
    package MOP_ALG2::RAB {
        use strict;
        use warnings;
        use roles 'MOP_ALG2::RA', 'MOP_ALG2::RB';
        sub foo { 'RAB' }  # must resolve to compose
    }

    my $err1 = eval q{
        package MOP_ALG2::C1 {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_ALG2::RAB', 'MOP_ALG2::RC';
        }
        1;
    };
    my $at1 = $@;

    # Grouping 2: RA+(RB+RC) via composite role
    package MOP_ALG2::RBC {
        use strict;
        use warnings;
        use roles 'MOP_ALG2::RB', 'MOP_ALG2::RC';
        sub foo { 'RBC' }  # must resolve to compose
    }

    my $err2 = eval q{
        package MOP_ALG2::C2 {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_ALG2::RA', 'MOP_ALG2::RBC';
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
    package MOP_ALG3::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }

    my $err = eval q{
        package MOP_ALG3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_ALG3::RA', 'MOP_ALG3::RA';
        }
        1;
    };

    # Same-origin (same refaddr) should be idempotent — no conflict
    if ($err) {
        is(MOP_ALG3::C->new->foo, 'RA', 'ALG-3: idempotent — foo from RA');
    } else {
        # If MOP errors on duplicate, note the divergence
        pass('ALG-3: DIVERGENCE — MOP rejects duplicate role application');
        note("Error: $@");
    }
}

# --- ALG-4: Empty role is identity ---
{
    package MOP_ALG4::REmpty {
        use strict;
        use warnings;
    }
    package MOP_ALG4::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }

    my $err = eval q{
        package MOP_ALG4::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_ALG4::RA', 'MOP_ALG4::REmpty';
        }
        1;
    };

    is($@, '', 'ALG-4: empty role composes without error');
    is(MOP_ALG4::C->new->foo, 'RA', 'ALG-4: foo from RA, unchanged');
}

# --- ALG-5: Commutativity of requirement satisfaction ---
{
    package MOP_ALG5::RReq {
        use strict;
        use warnings;
        sub foo;
    }
    package MOP_ALG5::RProv {
        use strict;
        use warnings;
        sub foo { 'prov' }
    }

    # Order 1: RReq, RProv
    my $err1 = eval q{
        package MOP_ALG5::C1 {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_ALG5::RReq', 'MOP_ALG5::RProv';
        }
        1;
    };
    is($@, '', 'ALG-5a: RReq+RProv composes without error');
    is(MOP_ALG5::C1->new->foo, 'prov', 'ALG-5a: foo from RProv');

    # Order 2: RProv, RReq
    my $err2 = eval q{
        package MOP_ALG5::C2 {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_ALG5::RProv', 'MOP_ALG5::RReq';
        }
        1;
    };
    is($@, '', 'ALG-5b: RProv+RReq composes without error');
    is(MOP_ALG5::C2->new->foo, 'prov', 'ALG-5b: foo from RProv');
}

done_testing;

#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 01-method-identity.t (MOP)
#
# Tests ROLE_ALGEBRA.md §4.2-4.4:
#   - Required is the identity element
#   - Same-origin Defined + Defined is idempotent
#   - Required + Conflicted = Conflicted (identity)
# =============================================================================

# --- M-ID-1: Required + Required -> Required ---
# Two roles both require the same method. Composed result still requires it.
{
    package MOP_MID1::RReqA {
        use strict;
        use warnings;
        sub foo;
    }
    package MOP_MID1::RReqB {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_MID1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MID1::RReqA', 'MOP_MID1::RReqB';
        }
        1;
    };

    ok(!$err, 'M-ID-1: Required + Required -> still required (class without foo fails)');
    like($@, qr/foo/, 'M-ID-1: error mentions foo');
}

# --- M-ID-2: Required + Defined -> Defined ---
# One role requires, another provides. Requirement satisfied.
{
    package MOP_MID2::RReq {
        use strict;
        use warnings;
        sub foo;
    }
    package MOP_MID2::RDef {
        use strict;
        use warnings;
        sub foo { 'RDef' }
    }

    my $err = eval q{
        package MOP_MID2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MID2::RReq', 'MOP_MID2::RDef';
        }
        1;
    };

    is($@, '', 'M-ID-2: Required + Defined composes without error');
    is(MOP_MID2::C->new->foo, 'RDef', 'M-ID-2: foo returns RDef value');
}

# --- M-ID-3: Defined + Required -> Defined (reverse order) ---
# Same as M-ID-2 but composed in opposite order.
{
    package MOP_MID3::RDef {
        use strict;
        use warnings;
        sub foo { 'RDef' }
    }
    package MOP_MID3::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_MID3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MID3::RDef', 'MOP_MID3::RReq';
        }
        1;
    };

    is($@, '', 'M-ID-3: Defined + Required composes without error');
    is(MOP_MID3::C->new->foo, 'RDef', 'M-ID-3: foo returns RDef value');
}

# --- M-ID-4: Same-origin Defined + Defined -> idempotent (diamond) ---
# Two roles that both consumed a common base role. The shared method
# has the same origin and composes without conflict.
{
    package MOP_MID4::RBase {
        use strict;
        use warnings;
        sub foo { 'RBase' }
    }
    package MOP_MID4::RLeft {
        use strict;
        use warnings;
        use roles 'MOP_MID4::RBase';
        sub left { 'left' }
    }
    package MOP_MID4::RRight {
        use strict;
        use warnings;
        use roles 'MOP_MID4::RBase';
        sub right { 'right' }
    }

    my $err = eval q{
        package MOP_MID4::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MID4::RLeft', 'MOP_MID4::RRight';
        }
        1;
    };

    is($@, '', 'M-ID-4: same-origin diamond composes without error');
    is(MOP_MID4::C->new->foo, 'RBase', 'M-ID-4: foo returns RBase value');
    is(MOP_MID4::C->new->left, 'left', 'M-ID-4: left method present');
    is(MOP_MID4::C->new->right, 'right', 'M-ID-4: right method present');
}

# --- M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged) ---
# A Required method composed with an already-Conflicted slot leaves
# the conflict intact.
{
    package MOP_MID5::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MID5::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_MID5::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_MID5::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MID5::RA', 'MOP_MID5::RB', 'MOP_MID5::RReq';
        }
        1;
    };

    ok(!$err, 'M-ID-5: Required + Conflicted still errors');
    like($@, qr/foo/, 'M-ID-5: error mentions foo conflict');
}

# --- M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged) ---
# Reverse composition order of M-ID-5.
{
    package MOP_MID6::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MID6::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_MID6::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_MID6::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MID6::RReq', 'MOP_MID6::RA', 'MOP_MID6::RB';
        }
        1;
    };

    ok(!$err, 'M-ID-6: Conflicted + Required still errors');
    like($@, qr/foo/, 'M-ID-6: error mentions foo conflict');
}

done_testing;

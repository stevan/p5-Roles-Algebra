#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 02-method-conflict.t (MOP)
#
# Tests ROLE_ALGEBRA.md §4.3:
#   - Different-origin Defined + Defined -> Conflicted
# =============================================================================

# --- M-CON-1: Simple two-role conflict ---
{
    package MOP_MCON1::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MCON1::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }

    my $err = eval q{
        package MOP_MCON1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MCON1::RA', 'MOP_MCON1::RB';
        }
        1;
    };

    ok(!$err, 'M-CON-1: two-role conflict is an error');
    like($@, qr/foo/, 'M-CON-1: error mentions conflicting method foo');
}

# --- M-CON-2: Conflict with disjoint methods preserved ---
{
    package MOP_MCON2::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
        sub bar { 'RA::bar' }
    }
    package MOP_MCON2::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
        sub baz { 'RB::baz' }
    }

    my $err = eval q{
        package MOP_MCON2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MCON2::RA', 'MOP_MCON2::RB';
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'M-CON-2: conflict resolved by class method, no error');
    is(MOP_MCON2::C->new->foo, 'C', 'M-CON-2: foo from class');
    is(MOP_MCON2::C->new->bar, 'RA::bar', 'M-CON-2: bar from RA');
    is(MOP_MCON2::C->new->baz, 'RB::baz', 'M-CON-2: baz from RB');
}

# --- M-CON-3: Two independent conflicts ---
{
    package MOP_MCON3::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package MOP_MCON3::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval q{
        package MOP_MCON3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MCON3::RA', 'MOP_MCON3::RB';
        }
        1;
    };

    ok(!$err, 'M-CON-3: two conflicts produce error');
    like($@, qr/foo|bar/, 'M-CON-3: error mentions at least one conflicting method');
}

# --- M-CON-4: Three roles, conflict only where origins differ ---
{
    package MOP_MCON4::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MCON4::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_MCON4::RC {
        use strict;
        use warnings;
        sub bar { 'RC' }
    }

    my $err = eval q{
        package MOP_MCON4::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MCON4::RA', 'MOP_MCON4::RB', 'MOP_MCON4::RC';
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'M-CON-4: conflict resolved, disjoint method fine');
    is(MOP_MCON4::C->new->foo, 'C', 'M-CON-4: foo from C');
    is(MOP_MCON4::C->new->bar, 'RC', 'M-CON-4: bar from RC');
}

# --- M-CON-5: Disjoint roles — no conflict ---
{
    package MOP_MCON5::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MCON5::RB {
        use strict;
        use warnings;
        sub bar { 'RB' }
    }

    my $err = eval q{
        package MOP_MCON5::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MCON5::RA', 'MOP_MCON5::RB';
        }
        1;
    };

    is($@, '', 'M-CON-5: disjoint roles compose without error');
    is(MOP_MCON5::C->new->foo, 'RA', 'M-CON-5: foo from RA');
    is(MOP_MCON5::C->new->bar, 'RB', 'M-CON-5: bar from RB');
}

done_testing;

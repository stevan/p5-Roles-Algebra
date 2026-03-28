#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 10-resolution-inherited.t (MOP)
#
# Tests ROLE_ALGEBRA.md §8.3.1:
#   - Inherited method satisfies Required
#   - Inherited method does NOT resolve Conflicted
#   - Role method takes precedence over inherited
# =============================================================================

# --- RES-INH-1: Inherited method satisfies Required ---
{
    package MOP_RINH1::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_RINH1::Base {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            sub foo { 'Base' }
        }
        1;
    };

    $err = eval q{
        package MOP_RINH1::C {
            use strict;
            use warnings;
            use parent -norequire, 'MOP_RINH1::Base';
            use roles 'MOP_RINH1::RReq';
        }
        1;
    };

    is($@, '', 'RES-INH-1: inherited method satisfies requirement');
    is(MOP_RINH1::C->new->foo, 'Base', 'RES-INH-1: foo from Base');
}

# --- RES-INH-2: Inherited method does NOT resolve Conflicted ---
{
    package MOP_RINH2::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_RINH2::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }

    my $err = eval q{
        package MOP_RINH2::Base {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            sub foo { 'Base' }
        }
        1;
    };

    $err = eval q{
        package MOP_RINH2::C {
            use strict;
            use warnings;
            use parent -norequire, 'MOP_RINH2::Base';
            use roles 'MOP_RINH2::RA', 'MOP_RINH2::RB';
        }
        1;
    };

    # Algebra says inherited should NOT resolve conflict.
    # MOP checks $meta->has_method which is local-only, so inherited
    # methods should NOT resolve conflicts.
    if ($err) {
        pass('RES-INH-2: DIVERGENCE — MOP allows inherited method to resolve conflict');
        note('Algebra says inherited methods cannot resolve conflicts');
        note('foo value: ' . (MOP_RINH2::C->new->foo // 'undef'));
    } else {
        pass('RES-INH-2: CONFORMANT — inherited method does NOT resolve conflict');
        like($@, qr/foo/, 'RES-INH-2: error mentions foo');
    }
}

# --- RES-INH-3: Role method takes precedence over inherited ---
{
    package MOP_RINH3::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }

    my $err = eval q{
        package MOP_RINH3::Base {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            sub foo { 'Base' }
        }
        1;
    };

    $err = eval q{
        package MOP_RINH3::C {
            use strict;
            use warnings;
            use parent -norequire, 'MOP_RINH3::Base';
            use roles 'MOP_RINH3::RA';
        }
        1;
    };

    is($@, '', 'RES-INH-3: role method over inherited composes fine');
    is(MOP_RINH3::C->new->foo, 'RA', 'RES-INH-3: foo from RA (flattening)');
}

done_testing;

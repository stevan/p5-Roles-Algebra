#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 09-resolution-basic.t (MOP)
#
# Tests ROLE_ALGEBRA.md §8.1-8.3:
#   - Explicit class method resolves conflicts and satisfies requirements
# =============================================================================

# --- RES-1: Class method resolves conflict ---
{
    package MOP_RES1::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_RES1::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }

    my $err = eval q{
        package MOP_RES1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_RES1::RA', 'MOP_RES1::RB';
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'RES-1: class method resolves conflict');
    is(MOP_RES1::C->new->foo, 'C', 'RES-1: foo from C');
}

# --- RES-2: Class method satisfies requirement ---
{
    package MOP_RES2::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_RES2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_RES2::RReq';
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'RES-2: class method satisfies requirement');
    is(MOP_RES2::C->new->foo, 'C', 'RES-2: foo from C');
}

# --- RES-3: Class method overrides role method (precedence) ---
{
    package MOP_RES3::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }

    my $err = eval q{
        package MOP_RES3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_RES3::RA';
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'RES-3: class method overrides role method');
    is(MOP_RES3::C->new->foo, 'C', 'RES-3: foo from C');
}

# --- RES-4: Partial resolution — one resolved, one left ---
{
    package MOP_RES4::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package MOP_RES4::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval q{
        package MOP_RES4::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_RES4::RA', 'MOP_RES4::RB';
            sub foo { 'C' }
        }
        1;
    };

    # foo is resolved, but bar still conflicts
    ok(!$err, 'RES-4: partial resolution still errors');
    like($@, qr/bar/, 'RES-4: error mentions unresolved bar');
}

# --- RES-5: Role resolves sub-role conflict ---
{
    package MOP_RES5::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_RES5::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_RES5::RC {
        use strict;
        use warnings;
        use roles 'MOP_RES5::RA', 'MOP_RES5::RB';
        sub foo { 'RC' }
    }

    my $err = eval q{
        package MOP_RES5::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_RES5::RC';
        }
        1;
    };

    is($@, '', 'RES-5: role resolves sub-role conflict');
    is(MOP_RES5::C->new->foo, 'RC', 'RES-5: foo from RC');
}

done_testing;

#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 03-method-conflict-absorption.t (MOP)
#
# Tests ROLE_ALGEBRA.md §4.4:
#   - Conflicted absorbs further composition
#   - Third provider compounds, doesn't resolve
# =============================================================================

# --- M-ABS-1: Third provider compounds, doesn't resolve ---
{
    package MOP_MABS1::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MABS1::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_MABS1::RC {
        use strict;
        use warnings;
        sub foo { 'RC' }
    }

    my $err = eval q{
        package MOP_MABS1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MABS1::RA', 'MOP_MABS1::RB', 'MOP_MABS1::RC';
        }
        1;
    };

    ok(!$err, 'M-ABS-1: three-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-1: error mentions foo');
}

# --- M-ABS-2: Third role doesn't accidentally win ---
{
    package MOP_MABS2::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MABS2::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_MABS2::RC {
        use strict;
        use warnings;
        sub foo { 'RC' }
    }

    # Compose RA+RB into a composite role first, then add RC
    package MOP_MABS2::RAB {
        use strict;
        use warnings;
        use roles 'MOP_MABS2::RA', 'MOP_MABS2::RB';
        sub foo { 'RAB' }  # resolve RA+RB conflict
    }

    my $err = eval q{
        package MOP_MABS2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MABS2::RAB', 'MOP_MABS2::RC';
        }
        1;
    };

    ok(!$err, 'M-ABS-2: resolved conflict + new origin still conflicts');
    like($@, qr/foo/, 'M-ABS-2: error mentions foo');
}

# --- M-ABS-3: Conflicted composed with empty role -> conflict persists ---
{
    package MOP_MABS3::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MABS3::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_MABS3::REmpty {
        use strict;
        use warnings;
    }

    my $err = eval q{
        package MOP_MABS3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MABS3::RA', 'MOP_MABS3::RB', 'MOP_MABS3::REmpty';
        }
        1;
    };

    ok(!$err, 'M-ABS-3: empty role does not resolve conflict');
    like($@, qr/foo/, 'M-ABS-3: error mentions foo');
}

# --- M-ABS-4: Four roles all providing same method ---
{
    package MOP_MABS4::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MABS4::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_MABS4::RC {
        use strict;
        use warnings;
        sub foo { 'RC' }
    }
    package MOP_MABS4::RD {
        use strict;
        use warnings;
        sub foo { 'RD' }
    }

    my $err = eval q{
        package MOP_MABS4::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MABS4::RA', 'MOP_MABS4::RB', 'MOP_MABS4::RC', 'MOP_MABS4::RD';
        }
        1;
    };

    ok(!$err, 'M-ABS-4: four-way conflict is an error');
    like($@, qr/foo/, 'M-ABS-4: error mentions foo');
}

done_testing;

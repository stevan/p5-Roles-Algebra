#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 06-field-conflict.t (MOP)
#
# Tests ROLE_ALGEBRA.md §5.2-5.5:
#   - Different-origin fields always conflict
#
# MOP detects slot conflicts by initializer refaddr — different subs with
# the same slot name from different roles produce a conflict error.
# This is CONFORMANT with the algebra.
# =============================================================================

# --- F-CON-1: Two roles declare same-named slot ---
{
    package MOP_FCON1::RA {
        use strict;
        use warnings;
        use slots (x => sub { 'RA' });
    }
    package MOP_FCON1::RB {
        use strict;
        use warnings;
        use slots (x => sub { 'RB' });
    }

    my $err = eval q{
        package MOP_FCON1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_FCON1::RA', 'MOP_FCON1::RB';
            use slots ();
        }
        1;
    };

    ok(!$err, 'F-CON-1: CONFORMANT — MOP detects slot conflict');
    like($@, qr/CONFLICT/, 'F-CON-1: error mentions CONFLICT');
}

# --- F-CON-2: Field conflict is unresolvable by class ---
{
    package MOP_FCON2::RA {
        use strict;
        use warnings;
        use slots (x => sub { 'RA' });
    }
    package MOP_FCON2::RB {
        use strict;
        use warnings;
        use slots (x => sub { 'RB' });
    }

    my $err = eval q{
        package MOP_FCON2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_FCON2::RA', 'MOP_FCON2::RB';
            use slots (x => sub { 'C' });
        }
        1;
    };

    # Algebra says: class's own $x is a third origin, doesn't resolve.
    # MOP should detect the conflict between RA and RB slots regardless.
    ok(!$err, 'F-CON-2: CONFORMANT — MOP detects unresolvable field conflict');
    like($@, qr/CONFLICT/, 'F-CON-2: error mentions CONFLICT');
}

# --- F-CON-3: Field conflict + method conflict reported together ---
{
    package MOP_FCON3::RA {
        use strict;
        use warnings;
        use slots (x => sub { 'RA' });
        sub foo { 'RA' }
    }
    package MOP_FCON3::RB {
        use strict;
        use warnings;
        use slots (x => sub { 'RB' });
        sub foo { 'RB' }
    }

    my $err = eval q{
        package MOP_FCON3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_FCON3::RA', 'MOP_FCON3::RB';
            use slots ();
        }
        1;
    };

    ok(!$err, 'F-CON-3: at least one conflict detected');
    # MOP checks slots first, then methods — slot conflict stops early
    like($@, qr/CONFLICT/, 'F-CON-3: error mentions CONFLICT');
}

# --- F-CON-4: Field conflict but methods compose fine ---
{
    package MOP_FCON4::RA {
        use strict;
        use warnings;
        use slots (x => sub { 'RA' });
        sub foo { 'RA' }
    }
    package MOP_FCON4::RB {
        use strict;
        use warnings;
        use slots (x => sub { 'RB' });
        sub bar { 'RB' }
    }

    my $err = eval q{
        package MOP_FCON4::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_FCON4::RA', 'MOP_FCON4::RB';
            use slots ();
        }
        1;
    };

    # Algebra says error on slot x only, methods fine.
    # MOP should detect the slot conflict.
    ok(!$err, 'F-CON-4: CONFORMANT — MOP detects slot-only conflict');
    like($@, qr/CONFLICT/, 'F-CON-4: error mentions CONFLICT');
}

done_testing;

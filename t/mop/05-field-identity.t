#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 05-field-identity.t (MOP)
#
# Tests ROLE_ALGEBRA.md §5.2-5.3:
#   - Same-origin field composes idempotently (diamond)
#
# MOP detects field conflicts by initializer refaddr. Same-origin slots
# (from diamond composition) share the same initializer ref and compose
# without conflict.
# =============================================================================

# --- F-ID-1: Diamond — same slot through two paths ---
{
    package MOP_FID1::RBase {
        use strict;
        use warnings;
        use slots (x => sub { 'base' });
        sub x { $_[0]->{x} }
    }
    package MOP_FID1::RLeft {
        use strict;
        use warnings;
        use roles 'MOP_FID1::RBase';
    }
    package MOP_FID1::RRight {
        use strict;
        use warnings;
        use roles 'MOP_FID1::RBase';
    }

    my $err = eval q{
        package MOP_FID1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_FID1::RLeft', 'MOP_FID1::RRight';
            use slots ();
        }
        1;
    };

    is($@, '', 'F-ID-1: diamond slot composes without error');
    is(MOP_FID1::C->new->x, 'base', 'F-ID-1: x has base value');
}

# --- F-ID-2: Diamond with additional slots per branch ---
{
    package MOP_FID2::RBase {
        use strict;
        use warnings;
        use slots (shared => sub { 'shared' });
        sub shared { $_[0]->{shared} }
    }
    package MOP_FID2::RLeft {
        use strict;
        use warnings;
        use roles 'MOP_FID2::RBase';
        use slots (left_only => sub { 'left' });
        sub left_only { $_[0]->{left_only} }
    }
    package MOP_FID2::RRight {
        use strict;
        use warnings;
        use roles 'MOP_FID2::RBase';
        use slots (right_only => sub { 'right' });
        sub right_only { $_[0]->{right_only} }
    }

    my $err = eval q{
        package MOP_FID2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_FID2::RLeft', 'MOP_FID2::RRight';
            use slots ();
        }
        1;
    };

    is($@, '', 'F-ID-2: diamond with extra slots composes without error');
    is(MOP_FID2::C->new->shared, 'shared', 'F-ID-2: shared slot present');
    is(MOP_FID2::C->new->left_only, 'left', 'F-ID-2: left_only slot present');
    is(MOP_FID2::C->new->right_only, 'right', 'F-ID-2: right_only slot present');
}

done_testing;

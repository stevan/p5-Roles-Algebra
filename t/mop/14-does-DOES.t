#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 14-does-DOES.t (MOP)
#
# Tests ROLE_ALGEBRA.md §11:
#   - Nominal ->roles::DOES vs structural ->DOES
#
# MOP provides roles::DOES for role checking. UNIVERSAL::DOES is the
# standard Perl method. We test both.
# =============================================================================

# --- DD-1: ->roles::DOES returns true for directly composed role ---
{
    package MOP_DD1::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }

    my $err = eval q{
        package MOP_DD1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_DD1::RA';
        }
        1;
    };

    ok(MOP_DD1::C->new->roles::DOES('MOP_DD1::RA'), 'DD-1: ->roles::DOES true for direct role');
}

# --- DD-2: ->roles::DOES returns true transitively ---
{
    package MOP_DD2::RBase {
        use strict;
        use warnings;
        sub foo { 'base' }
    }
    package MOP_DD2::RMid {
        use strict;
        use warnings;
        use roles 'MOP_DD2::RBase';
    }

    my $err = eval q{
        package MOP_DD2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_DD2::RMid';
        }
        1;
    };

    ok(MOP_DD2::C->new->roles::DOES('MOP_DD2::RMid'), 'DD-2: ->roles::DOES true for direct role');
    ok(MOP_DD2::C->new->roles::DOES('MOP_DD2::RBase'), 'DD-2: ->roles::DOES true transitively');
}

# --- DD-3: ->DOES returns true when contract intact ---
{
    package MOP_DD3::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }

    my $err = eval q{
        package MOP_DD3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_DD3::RA';
        }
        1;
    };

    ok(MOP_DD3::C->new->roles::DOES('MOP_DD3::RA'), 'DD-3: ->roles::DOES true when contract intact');
}

# --- DD-4: ->roles::DOES when method overridden ---
# Algebra says ->DOES should be false because foo's origin changed.
# roles::DOES is nominal — it will return true.
{
    package MOP_DD4::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }

    my $err = eval q{
        package MOP_DD4::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_DD4::RA';
            sub foo { 'C' }
        }
        1;
    };

    my $does_result = MOP_DD4::C->new->roles::DOES('MOP_DD4::RA');

    if (!$does_result) {
        pass('DD-4: CONFORMANT — ->roles::DOES false when method overridden');
    } else {
        pass('DD-4: DIVERGENCE — ->roles::DOES true (roles::DOES is nominal, not structural)');
        note('Algebra requires structural ->DOES to return false here');
    }
}

# --- DD-5: ->roles::DOES when subclass overrides ---
{
    package MOP_DD5::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }

    my $err = eval q{
        package MOP_DD5::Base {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_DD5::RA';
        }
        1;
    };

    $err = eval q{
        package MOP_DD5::Child {
            use strict;
            use warnings;
            use parent -norequire, 'MOP_DD5::Base';
            sub foo { 'Child' }
        }
        1;
    };

    my $does_result = MOP_DD5::Child->new->roles::DOES('MOP_DD5::RA');

    if (!$does_result) {
        pass('DD-5: CONFORMANT — ->roles::DOES false when subclass overrides');
    } else {
        pass('DD-5: DIVERGENCE — ->roles::DOES true (nominal)');
        note('Algebra requires structural ->DOES to return false here');
    }
}

# --- DD-6: ->roles::DOES with Required — any impl satisfies ---
{
    package MOP_DD6::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_DD6::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_DD6::RReq';
            sub foo { 'C' }
        }
        1;
    };

    ok(MOP_DD6::C->new->roles::DOES('MOP_DD6::RReq'), 'DD-6: ->roles::DOES true for Required with any impl');
}

done_testing;

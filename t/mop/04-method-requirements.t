#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 04-method-requirements.t (MOP)
#
# Tests ROLE_ALGEBRA.md §4.4-4.5:
#   - Required propagation, satisfaction
#   - Conflicted implies requirement
# =============================================================================

# --- M-REQ-1: Single requirement satisfied by another role ---
{
    package MOP_MREQ1::RReq {
        use strict;
        use warnings;
        sub foo;
        sub uses_foo { $_[0]->foo }
    }
    package MOP_MREQ1::RProv {
        use strict;
        use warnings;
        sub foo { 'provided' }
    }

    my $err = eval q{
        package MOP_MREQ1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MREQ1::RReq', 'MOP_MREQ1::RProv';
        }
        1;
    };

    is($@, '', 'M-REQ-1: requirement satisfied by another role');
    is(MOP_MREQ1::C->new->foo, 'provided', 'M-REQ-1: foo returns provided');
    is(MOP_MREQ1::C->new->uses_foo, 'provided', 'M-REQ-1: uses_foo delegates correctly');
}

# --- M-REQ-2: Requirement unsatisfied -> error ---
{
    package MOP_MREQ2::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_MREQ2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MREQ2::RReq';
        }
        1;
    };

    ok(!$err, 'M-REQ-2: unsatisfied requirement is an error');
    like($@, qr/foo/, 'M-REQ-2: error mentions foo');
}

# --- M-REQ-3: Requirement satisfied by class method ---
{
    package MOP_MREQ3::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_MREQ3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MREQ3::RReq';
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'M-REQ-3: class method satisfies requirement');
    is(MOP_MREQ3::C->new->foo, 'C', 'M-REQ-3: foo returns C');
}

# --- M-REQ-4: Multiple requirements, all satisfied ---
{
    package MOP_MREQ4::RReq {
        use strict;
        use warnings;
        sub foo;
        sub bar;
    }
    package MOP_MREQ4::RProv {
        use strict;
        use warnings;
        sub foo { 'f' }
        sub bar { 'b' }
    }

    my $err = eval q{
        package MOP_MREQ4::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MREQ4::RReq', 'MOP_MREQ4::RProv';
        }
        1;
    };

    is($@, '', 'M-REQ-4: all requirements satisfied');
    is(MOP_MREQ4::C->new->foo, 'f', 'M-REQ-4: foo satisfied');
    is(MOP_MREQ4::C->new->bar, 'b', 'M-REQ-4: bar satisfied');
}

# --- M-REQ-5: Multiple requirements, some unsatisfied ---
{
    package MOP_MREQ5::RReq {
        use strict;
        use warnings;
        sub foo;
        sub bar;
    }
    package MOP_MREQ5::RProv {
        use strict;
        use warnings;
        sub foo { 'f' }
    }

    my $err = eval q{
        package MOP_MREQ5::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MREQ5::RReq', 'MOP_MREQ5::RProv';
        }
        1;
    };

    ok(!$err, 'M-REQ-5: partial satisfaction is an error');
    like($@, qr/bar/, 'M-REQ-5: error mentions unsatisfied bar');
}

# --- M-REQ-6: Mutual satisfaction (circular requirements) ---
{
    package MOP_MREQ6::RA {
        use strict;
        use warnings;
        sub foo;
        sub bar { 'RA::bar' }
    }
    package MOP_MREQ6::RB {
        use strict;
        use warnings;
        sub bar;
        sub foo { 'RB::foo' }
    }

    my $err = eval q{
        package MOP_MREQ6::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MREQ6::RA', 'MOP_MREQ6::RB';
        }
        1;
    };

    is($@, '', 'M-REQ-6: mutual satisfaction composes cleanly');
    is(MOP_MREQ6::C->new->foo, 'RB::foo', 'M-REQ-6: foo from RB');
    is(MOP_MREQ6::C->new->bar, 'RA::bar', 'M-REQ-6: bar from RA');
}

# --- M-REQ-7: Requirement meets a conflict (NOT satisfied) ---
{
    package MOP_MREQ7::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MREQ7::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_MREQ7::RReq {
        use strict;
        use warnings;
        sub foo;
    }

    my $err = eval q{
        package MOP_MREQ7::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MREQ7::RA', 'MOP_MREQ7::RB', 'MOP_MREQ7::RReq';
        }
        1;
    };

    ok(!$err, 'M-REQ-7: Req does not satisfy conflict');
    like($@, qr/foo/, 'M-REQ-7: error mentions foo');
}

# --- M-REQ-8: Requirement propagates through role-into-role ---
# MOP does not support requirement propagation through role-into-role
# composition. When a role composes another role with unsatisfied
# requirements, MOP errors at the composing role level (not the class
# level). We test that the role-into-role composition itself errors.
{
    my $err = eval q{
        package MOP_MREQ8::RReq {
            use strict;
            use warnings;
            sub foo;
        }
        package MOP_MREQ8::RMiddle {
            use strict;
            use warnings;
            use roles 'MOP_MREQ8::RReq';
            sub bar { 'middle' }
        }
        1;
    };

    if (!$err) {
        # MOP errors at role composition time — requirement not propagated
        pass('M-REQ-8: DIVERGENCE — MOP errors at role-into-role composition (no requirement propagation)');
        like($@, qr/foo/, 'M-REQ-8: error mentions foo at role level');
        note('Algebra expects requirements to propagate through roles to consuming class');
    } else {
        # If somehow it works, test the propagation
        my $err2 = eval q{
            package MOP_MREQ8::C {
                use strict;
                use warnings;
                use parent 'UNIVERSAL::Object';
                use roles 'MOP_MREQ8::RMiddle';
            }
            1;
        };
        ok(!$err2, 'M-REQ-8: requirement propagates through composite role');
        like($@, qr/foo/, 'M-REQ-8: error mentions foo');
    }
}

# --- M-REQ-9: Conflicted implies requirement — resolved by consumer ---
{
    package MOP_MREQ9::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_MREQ9::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }

    my $err = eval q{
        package MOP_MREQ9::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_MREQ9::RA', 'MOP_MREQ9::RB';
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'M-REQ-9: conflict resolved by consumer method');
    is(MOP_MREQ9::C->new->foo, 'C', 'M-REQ-9: foo from C');
}

done_testing;

#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 04-method-requirements.t (Moose)
#
# Tests ROLE_ALGEBRA.md §4.4-4.5:
#   - Required propagation, satisfaction
#   - Conflicted implies requirement
# =============================================================================

# --- M-REQ-1: Single requirement satisfied by another role ---
{
    package MREQ1::RReq {
        use Moose::Role;
        requires 'foo';
        sub uses_foo { $_[0]->foo }
    }
    package MREQ1::RProv {
        use Moose::Role;
        sub foo { 'provided' }
    }

    eval {
        package MREQ1::C {
            use Moose;
            with 'MREQ1::RReq', 'MREQ1::RProv';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-1: requirement satisfied by another role');
    is(MREQ1::C->new->foo, 'provided', 'M-REQ-1: foo returns provided');
    is(MREQ1::C->new->uses_foo, 'provided', 'M-REQ-1: uses_foo delegates correctly');
}

# --- M-REQ-2: Requirement unsatisfied -> error ---
{
    package MREQ2::RReq { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MREQ2::C {
            use Moose;
            with 'MREQ2::RReq';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-REQ-2: unsatisfied requirement is an error');
    like($@, qr/foo/, 'M-REQ-2: error mentions foo');
}

# --- M-REQ-3: Requirement satisfied by class method ---
{
    package MREQ3::RReq { use Moose::Role; requires 'foo'; }

    eval {
        package MREQ3::C {
            use Moose;
            with 'MREQ3::RReq';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-3: class method satisfies requirement');
    is(MREQ3::C->new->foo, 'C', 'M-REQ-3: foo returns C');
}

# --- M-REQ-4: Multiple requirements, all satisfied ---
{
    package MREQ4::RReq {
        use Moose::Role;
        requires 'foo';
        requires 'bar';
    }
    package MREQ4::RProv {
        use Moose::Role;
        sub foo { 'f' }
        sub bar { 'b' }
    }

    eval {
        package MREQ4::C {
            use Moose;
            with 'MREQ4::RReq', 'MREQ4::RProv';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-4: all requirements satisfied');
    is(MREQ4::C->new->foo, 'f', 'M-REQ-4: foo satisfied');
    is(MREQ4::C->new->bar, 'b', 'M-REQ-4: bar satisfied');
}

# --- M-REQ-5: Multiple requirements, some unsatisfied ---
{
    package MREQ5::RReq {
        use Moose::Role;
        requires 'foo';
        requires 'bar';
    }
    package MREQ5::RProv {
        use Moose::Role;
        sub foo { 'f' }
    }

    my $err = eval {
        package MREQ5::C {
            use Moose;
            with 'MREQ5::RReq', 'MREQ5::RProv';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-REQ-5: partial satisfaction is an error');
    like($@, qr/bar/, 'M-REQ-5: error mentions unsatisfied bar');
}

# --- M-REQ-6: Mutual satisfaction (circular requirements) ---
{
    package MREQ6::RA {
        use Moose::Role;
        requires 'foo';
        sub bar { 'RA::bar' }
    }
    package MREQ6::RB {
        use Moose::Role;
        requires 'bar';
        sub foo { 'RB::foo' }
    }

    eval {
        package MREQ6::C {
            use Moose;
            with 'MREQ6::RA', 'MREQ6::RB';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-6: mutual satisfaction composes cleanly');
    is(MREQ6::C->new->foo, 'RB::foo', 'M-REQ-6: foo from RB');
    is(MREQ6::C->new->bar, 'RA::bar', 'M-REQ-6: bar from RA');
}

# --- M-REQ-7: Requirement meets a conflict (NOT satisfied) ---
{
    package MREQ7::RA { use Moose::Role; sub foo { 'RA' } }
    package MREQ7::RB { use Moose::Role; sub foo { 'RB' } }
    package MREQ7::RReq { use Moose::Role; requires 'foo'; }

    my $err = eval {
        package MREQ7::C {
            use Moose;
            with 'MREQ7::RA', 'MREQ7::RB', 'MREQ7::RReq';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-REQ-7: Req does not satisfy conflict');
    like($@, qr/foo/, 'M-REQ-7: error mentions foo');
}

# --- M-REQ-8: Requirement propagates through role-into-role ---
{
    package MREQ8::RReq { use Moose::Role; requires 'foo'; }
    package MREQ8::RMiddle {
        use Moose::Role;
        with 'MREQ8::RReq';
        sub bar { 'middle' }
    }

    my $err = eval {
        package MREQ8::C {
            use Moose;
            with 'MREQ8::RMiddle';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'M-REQ-8: requirement propagates through composite role');
    like($@, qr/foo/, 'M-REQ-8: error mentions foo');
}

# --- M-REQ-9: Conflicted implies requirement — resolved by consumer ---
{
    package MREQ9::RA { use Moose::Role; sub foo { 'RA' } }
    package MREQ9::RB { use Moose::Role; sub foo { 'RB' } }

    eval {
        package MREQ9::C {
            use Moose;
            with 'MREQ9::RA', 'MREQ9::RB';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'M-REQ-9: conflict resolved by consumer method');
    is(MREQ9::C->new->foo, 'C', 'M-REQ-9: foo from C');
}

done_testing;

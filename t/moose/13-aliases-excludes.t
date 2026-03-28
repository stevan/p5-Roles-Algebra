#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 13-aliases-excludes.t (Moose)
#
# Tests ROLE_ALGEBRA.md §12:
#   - Pre-composition transforms: alias adds, exclude -> Required
#
# Moose uses -alias/-excludes inside 'with', not separate attributes.
# The semantics are the same.
# =============================================================================

# --- AE-1: Exclude turns Defined into Required ---
{
    package AE1::RA {
        use Moose::Role;
        sub foo { 'RA::foo' }
        sub bar { 'RA::bar' }
    }

    eval {
        package AE1::C {
            use Moose;
            with 'AE1::RA' => { -excludes => ['foo'] };
            sub foo { 'C::foo' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'AE-1: exclude + class method composes fine');
    is(AE1::C->new->foo, 'C::foo', 'AE-1: foo from C');
    is(AE1::C->new->bar, 'RA::bar', 'AE-1: bar from RA');
}

# --- AE-2: Alias adds method under new name ---
{
    package AE2::RA {
        use Moose::Role;
        sub foo { 'RA::foo' }
    }

    eval {
        package AE2::C {
            use Moose;
            with 'AE2::RA' => { -alias => { foo => 'ra_foo' } };
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'AE-2: alias composes fine');
    is(AE2::C->new->foo, 'RA::foo', 'AE-2: original foo still present');
    is(AE2::C->new->ra_foo, 'RA::foo', 'AE-2: alias ra_foo works');
}

# --- AE-3: Alias + exclude combo ---
{
    package AE3::RA {
        use Moose::Role;
        sub foo { 'RA::foo' }
    }
    package AE3::RB {
        use Moose::Role;
        sub foo { 'RB::foo' }
    }

    eval {
        package AE3::C {
            use Moose;
            with 'AE3::RA' => { -alias => { foo => 'ra_foo' }, -excludes => ['foo'] },
                 'AE3::RB';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'AE-3: alias+exclude resolves conflict');
    is(AE3::C->new->foo, 'RB::foo', 'AE-3: foo from RB');
    is(AE3::C->new->ra_foo, 'RA::foo', 'AE-3: ra_foo from RA');
}

# --- AE-4: Exclude without providing replacement -> error ---
{
    package AE4::RA {
        use Moose::Role;
        sub foo { 'RA::foo' }
    }

    # After excluding foo, it becomes Required.
    # Without providing it, this may or may not error in Moose
    # (Moose doesn't always enforce requires from excludes).
    my $err = eval {
        package AE4::C {
            use Moose;
            with 'AE4::RA' => { -excludes => ['foo'] };
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # Algebra says: error (foo is now Required but not provided).
    # Moose may or may not enforce this.
    if ($err) {
        pass('AE-4: DIVERGENCE — Moose allows exclude without replacement');
        ok(!AE4::C->new->can('foo'), 'AE-4: foo is not available');
        note('Algebra requires error for unsatisfied requirement after exclude');
    } else {
        pass('AE-4: CONFORMANT — Moose requires replacement after exclude');
        like($@, qr/foo/, 'AE-4: error mentions foo');
    }
}

done_testing;

#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 13-aliases-excludes.t (Object::Pad)
#
# Object::Pad does not support aliases or excludes for role composition.
# These are Moose-specific features (-alias, -excludes).
# =============================================================================

plan skip_all => 'Object::Pad does not support aliases/excludes';

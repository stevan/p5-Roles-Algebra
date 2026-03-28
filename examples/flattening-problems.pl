#!/usr/bin/env perl
use v5.38;

# ============================================================
# Object::Pad Flattening: Real-World Problems
#
# These examples show how Object::Pad's transitive role
# flattening causes surprising breakage in realistic
# composition scenarios. Each example works in Moose but
# fails in Object::Pad.
# ============================================================

say "=" x 60;
say "EXAMPLE 1: The Framework Author's Dilemma";
say "=" x 60;
say "";

# A framework author builds a Request class from composable
# roles. Each role handles one concern (cookies, headers,
# query params). They all need validation, so they each
# compose a Validatable role and customize it.
#
# The framework author builds a composite role "HasHTTPInput"
# that resolves the conflicts, so that application developers
# can just write:
#
#   class MyRequest :does(HasHTTPInput) { ... }
#
# This is the whole point of composite roles in a framework:
# the framework author does the hard composition work once,
# and the end user gets a clean interface.

say "--- Moose ---";
{
    package Ex1_M::HasCookies {
        use Moose::Role;
        has 'cookie_string' => (is => 'ro', default => '');
        sub cookies {
            my $self = shift;
            return { map { split /=/, $_, 2 } split /;\s*/, $self->cookie_string };
        }
        sub validate { exists $_[0]->cookies->{session} }
    }

    package Ex1_M::HasHeaders {
        use Moose::Role;
        has 'header_string' => (is => 'ro', default => '');
        sub headers {
            my $self = shift;
            return { map { split /:\s*/, $_, 2 } split /\n/, $self->header_string };
        }
        sub validate { defined $_[0]->headers->{'Content-Type'} }
    }

    # The framework author composes both and resolves the
    # conflict on 'validate' with a method that checks both.
    package Ex1_M::HasHTTPInput {
        use Moose::Role;
        with 'Ex1_M::HasCookies', 'Ex1_M::HasHeaders';

        # Resolve the 'validate' conflict: check both
        sub validate {
            my $self = shift;
            return $self->cookies->{session}
                && $self->headers->{'Content-Type'};
        }
    }

    # The application developer just uses the composite role.
    # They don't know or care about the internal conflict.
    package Ex1_M::Request {
        use Moose;
        with 'Ex1_M::HasHTTPInput';
        __PACKAGE__->meta->make_immutable;
    }

    my $req = Ex1_M::Request->new(
        cookie_string => 'session=abc123; theme=dark',
        header_string => "Content-Type: text/html\nHost: example.com",
    );
    say "  Request created: OK";
    say "  cookies work: " . ($req->cookies->{session} eq 'abc123' ? 'YES' : 'NO');
    say "  headers work: " . ($req->headers->{Host} eq 'example.com' ? 'YES' : 'NO');
    say "  validate (combined): " . ($req->validate ? 'PASS' : 'FAIL');
}
say "";

say "--- Object::Pad ---";
{
    use Object::Pad;

    role Ex1_OP_HasCookies {
        field $cookie_string :param :reader = '';
        method cookies {
            return { map { split /=/, $_, 2 } split /;\s*/, $cookie_string };
        }
        method validate { exists $self->cookies->{session} }
    }

    role Ex1_OP_HasHeaders {
        field $header_string :param :reader = '';
        method headers {
            return { map { split /:\s*/, $_, 2 } split /\n/, $header_string };
        }
        method validate { defined $self->headers->{'Content-Type'} }
    }

    # Framework author resolves the conflict, just like in Moose.
    # This works — the role seals fine.
    role Ex1_OP_HasHTTPInput :does(Ex1_OP_HasCookies) :does(Ex1_OP_HasHeaders) {
        method validate {
            return $self->cookies->{session}
                && $self->headers->{'Content-Type'};
        }
    }

    # But the application developer hits a wall:
    my $ok = eval q{
        use Object::Pad;
        class Ex1_OP_Request :does(Ex1_OP_HasHTTPInput) { }
        1;
    };

    if ($ok) {
        say "  Request created: OK";
    } else {
        say "  Request FAILED: $@";
        say "  The framework author resolved the conflict in HasHTTPInput,";
        say "  but Object::Pad flattened the sub-roles into the class";
        say "  and re-discovered the conflict. The end user has no way";
        say "  to fix this — they can't even see the internal roles.";
    }
}

say "";
say "=" x 60;
say "EXAMPLE 2: Specialization Breaks Composition";
say "=" x 60;
say "";

# The simplest surprising case: a role that specializes
# another role's behavior. This is completely normal OO
# design — Comparable extends Equatable, FancyRenderer
# extends BasicRenderer, etc.
#
# In Moose, the specialized role is a self-contained unit.
# A class that composes it gets the specialized behavior.
#
# In Object::Pad, the specialization is torn apart by
# flattening — the class sees both the original and the
# override, and they clash.

say "--- Moose ---";
{
    package Ex2_M::BasicRenderer {
        use Moose::Role;
        requires 'content';
        sub render { '<div>' . $_[0]->content . '</div>' }
    }

    # FancyRenderer is a specialization of BasicRenderer.
    # It overrides render with a fancier version.
    # This is a perfectly normal composition.
    package Ex2_M::FancyRenderer {
        use Moose::Role;
        with 'Ex2_M::BasicRenderer';
        sub render { '<article class="fancy">' . $_[0]->content . '</article>' }
    }

    # A widget uses FancyRenderer. It doesn't even know
    # BasicRenderer exists — that's an implementation detail.
    package Ex2_M::Widget {
        use Moose;
        with 'Ex2_M::FancyRenderer';
        sub content { 'Hello World' }
        __PACKAGE__->meta->make_immutable;
    }

    my $w = Ex2_M::Widget->new;
    say "  Widget created: OK";
    say "  render: " . $w->render;
    say "  (Widget only knows about FancyRenderer)";
}
say "";

say "--- Object::Pad ---";
{
    use Object::Pad;

    role Ex2_OP_BasicRenderer {
        method content;
        method render { '<div>' . $self->content . '</div>' }
    }

    role Ex2_OP_FancyRenderer :does(Ex2_OP_BasicRenderer) {
        method render { '<article class="fancy">' . $self->content . '</article>' }
    }

    my $ok = eval q{
        use Object::Pad;
        class Ex2_OP_Widget :does(Ex2_OP_FancyRenderer) {
            method content { 'Hello World' }
        }
        1;
    };

    if ($ok) {
        say "  Widget created: OK";
    } else {
        say "  Widget FAILED: $@";
        say "  FancyRenderer overrides BasicRenderer's render method.";
        say "  This is a sealed role — the override is resolved.";
        say "  But Object::Pad flattens: it composes BasicRenderer";
        say "  into the class FIRST, then FancyRenderer's render";
        say "  clashes with BasicRenderer's render already in the stash.";
        say "  The class author didn't even use BasicRenderer directly!";
    }
}

say "";
say "=" x 60;
say "EXAMPLE 3: Private Methods That Aren't Private";
say "=" x 60;
say "";

# Two independently-authored roles that both use a private
# helper method. The roles have no public API overlap — they
# do completely different things. But their private helpers
# happen to share a name.
#
# In a well-designed role system, this should never be a
# problem — private methods are implementation details.

say "--- Moose ---";
{
    package Ex3_M::HasCache {
        use Moose::Role;
        has '_cache' => (is => 'ro', default => sub { {} });
        sub cache_get {
            my ($self, $key) = @_;
            return $self->_cache->{$key};
        }
        sub cache_set {
            my ($self, $key, $val) = @_;
            $self->_validate($key);
            $self->_cache->{$key} = $val;
        }
        sub _validate {
            my ($self, $key) = @_;
            die "Cache key cannot be empty" unless length($key);
        }
    }

    package Ex3_M::HasConfig {
        use Moose::Role;
        has '_config' => (is => 'ro', default => sub { {} });
        sub config_get {
            my ($self, $key) = @_;
            return $self->_config->{$key};
        }
        sub config_set {
            my ($self, $key, $val) = @_;
            $self->_validate($key);
            $self->_config->{$key} = $val;
        }
        sub _validate {
            my ($self, $key) = @_;
            die "Config key must be alphanumeric" unless $key =~ /^\w+$/;
        }
    }

    # In Moose: conflict on _validate is detected.
    # Class author resolves it.
    package Ex3_M::App {
        use Moose;
        with 'Ex3_M::HasCache', 'Ex3_M::HasConfig';
        sub _validate {
            my ($self, $key) = @_;
            die "Key cannot be empty" unless length($key);
            die "Key must be alphanumeric" unless $key =~ /^\w+$/;
        }
        __PACKAGE__->meta->make_immutable;
    }

    my $app = Ex3_M::App->new;
    $app->cache_set('theme', 'dark');
    $app->config_set('debug', '1');
    say "  App created: OK";
    say "  cache works: " . ($app->cache_get('theme') eq 'dark' ? 'YES' : 'NO');
    say "  config works: " . ($app->config_get('debug') eq '1' ? 'YES' : 'NO');
    say "  (class author resolved _validate conflict explicitly)";
}
say "";

say "--- Object::Pad ---";
{
    use Object::Pad;

    role Ex3_OP_HasCache {
        field %cache;
        method cache_get ($key) { return $cache{$key} }
        method cache_set ($key, $val) {
            $self->_validate($key);
            $cache{$key} = $val;
        }
        method _validate ($key) {
            die "Cache key cannot be empty" unless length($key);
        }
    }

    role Ex3_OP_HasConfig {
        field %config;
        method config_get ($key) { return $config{$key} }
        method config_set ($key, $val) {
            $self->_validate($key);
            $config{$key} = $val;
        }
        method _validate ($key) {
            die "Config key must be alphanumeric" unless $key =~ /^\w+$/;
        }
    }

    my $ok = eval q{
        use Object::Pad;
        class Ex3_OP_App :does(Ex3_OP_HasCache) :does(Ex3_OP_HasConfig) {
            method _validate ($key) {
                die "Key cannot be empty" unless length($key);
                die "Key must be alphanumeric" unless $key =~ /^\w+$/;
            }
        }
        1;
    };

    if ($ok) {
        say "  App created: OK";
    } else {
        say "  App FAILED: $@";
        say "  Both roles use _validate internally. The class author";
        say "  tried to resolve it, but Object::Pad won't let them.";
        say "  In Moose, this is a routine conflict resolution.";
        say "  In Object::Pad, the only workaround is to rename the";
        say "  private methods in the roles — which means the roles";
        say "  can't be independently authored or third-party.";
    }
}

say "";
say "=" x 60;
say "EXAMPLE 4: The Escalating Problem";
say "=" x 60;
say "";

# The worst case: a library author publishes two roles that
# work fine independently. Users compose them together and
# discover a conflict. With Moose, the user resolves it in
# their class. With Object::Pad, there is NO fix available
# to the user — they must either:
#   (a) stop using one of the roles
#   (b) file a bug against the library and wait
#   (c) fork the library
#
# None of these are acceptable for production code.

say "--- Moose ---";
{
    # Two CPAN modules by different authors
    package CPAN::Role::Loggable {
        use Moose::Role;
        has 'log_level' => (is => 'rw', default => 'info');
        sub log {
            my ($self, $msg) = @_;
            say "  [" . uc($self->log_level) . "] $msg" if $self->_should_log;
        }
        sub _should_log { 1 }
    }

    package CPAN::Role::Auditable {
        use Moose::Role;
        has 'audit_trail' => (is => 'ro', default => sub { [] });
        sub log {
            my ($self, $msg) = @_;
            push @{$self->audit_trail}, { time => time(), msg => $msg };
        }
        sub audit_entries { @{$_[0]->audit_trail} }
    }

    # User's code: composes both, resolves the conflict
    package MyService {
        use Moose;
        with 'CPAN::Role::Loggable', 'CPAN::Role::Auditable';

        # "I want logging AND auditing"
        sub log {
            my ($self, $msg) = @_;
            # Log to console
            say "  [" . uc($self->log_level) . "] $msg";
            # AND record in audit trail
            push @{$self->audit_trail}, { time => time(), msg => $msg };
        }
        __PACKAGE__->meta->make_immutable;
    }

    my $svc = MyService->new;
    $svc->log("user signed in");
    say "  MyService created: OK";
    say "  audit entries: " . scalar($svc->audit_entries);
    say "  (user resolved conflict in their own class — no library changes needed)";
}
say "";

say "--- Object::Pad ---";
{
    use Object::Pad;

    role OP_CPAN_Loggable {
        field $log_level :param :reader :writer = 'info';
        method log ($msg) {
            say "  [" . uc($log_level) . "] $msg" if $self->_should_log;
        }
        method _should_log { 1 }
    }

    role OP_CPAN_Auditable {
        field @audit_trail;
        method log ($msg) {
            push @audit_trail, { time => time(), msg => $msg };
        }
        method audit_entries { @audit_trail }
    }

    my $ok = eval q{
        use Object::Pad;
        class OP_MyService :does(OP_CPAN_Loggable) :does(OP_CPAN_Auditable) {
            method log ($msg) {
                say "  [" . uc($self->log_level) . "] $msg";
                push @{$self->audit_trail}, { time => time(), msg => $msg };
            }
        }
        1;
    };

    if ($ok) {
        say "  MyService created: OK";
    } else {
        say "  MyService FAILED: $@";
        say "  Two third-party CPAN roles both provide 'log'.";
        say "  The user has NO way to resolve this conflict.";
        say "  Their options:";
        say "    - Stop using one of the roles";
        say "    - File a bug and wait for a rename";
        say "    - Fork one of the libraries";
        say "  In Moose, this is a 3-line fix in user code.";
    }
}

say "";
say "=" x 60;
say "SUMMARY";
say "=" x 60;
say "";
say "Object::Pad's transitive flattening means:";
say "";
say "1. Framework authors cannot build composite roles that";
say "   hide internal conflicts from end users (Example 1)";
say "";
say "2. The diamond pattern breaks when any branch overrides";
say "   a base method — a common specialization pattern (Example 2)";
say "";
say "3. Private methods in independently-authored roles become";
say "   a composition hazard with no user-side fix (Example 3)";
say "";
say "4. Users of third-party roles have no recourse when";
say "   method names collide (Example 4)";
say "";
say "These are not exotic edge cases. They are the standard";
say "patterns that role composition was designed to handle.";

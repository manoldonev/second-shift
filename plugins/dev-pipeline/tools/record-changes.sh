#!/usr/bin/env bash
# record-changes.sh — refuses a decision row that was changed, added or deleted after the record's first
# commit when it does not say why, or credits the operator without the operator's words.
#
# Usage: record-changes.sh [--answers-only | --operator-rows] <record-at-first> <record-at-head>
#
# It reads the two files it is handed (a process substitution works) and nothing else.
#
# A row is an unindented `| D-n |` line. Rows match by id, and the first copy of an id counts. A row is
# changed when its line differs after all spaces are removed. A row that did not change passes, whatever
# it holds. The provenance at the head picks the rule for a changed or added row:
#   user-answered   its Resolution, or its first `- D-n:` bullet in the Decision Ledger section, holds a
#                   pointer that the row and its bullet did not hold at the first commit:
#                   Operator: "<exact words>" (straight or curly quotes) or an https:// link
#   ticket-sourced  skipped: ledger-lint.sh asks for its link
#   any other       its Resolution holds a sentence `Changed …: <reason>` or `Added …: <reason>`, with no
#                   period, colon or pipe before that colon, that the row did not hold at the first commit
# A row that the head lacks is refused.
#
# The check reads the form. It cannot tell whether the quoted words are real.
#
# --answers-only: only the user-answered rule. A launch uses it, because a build can write a missing
# reason, and only the operator has the words.
#
# --operator-rows: no check. It prints the id of each row of Kind `intent` that is the operator's own decision, one per
# line: a user-answered or ticket-sourced row that did not change, or a user-answered row that was changed or added and
# holds an Operator: "<exact words>" that is new. A link does not count, because a build can link any comment.
# verdict-join.sh asks it which rows may end a finding about an outsider.
#
# stdout: one `record-changes: RED: D-n …` line per refused row, then one summary line.
# Exit: 0 pass · 1 red · 2 a usage error, or a file that is empty or cannot be read
set -uo pipefail

usage() { echo "usage: record-changes.sh [--answers-only | --operator-rows] <record-at-first> <record-at-head>" >&2; exit 2; }
ANSWERS_ONLY=0 OPERATOR_ROWS=0
case "${1-}" in
  --answers-only) ANSWERS_ONLY=1; shift ;;
  --operator-rows) OPERATOR_ROWS=1; shift ;;
esac
[ $# -eq 2 ] || usage
case "$1$2" in -*) usage ;; esac

perl - "$ANSWERS_ONLY" "$1" "$2" "$OPERATOR_ROWS" <<'PL'
use strict; use warnings; use utf8; use Encode ();
# perl's own exit code for a die can be 1, which here means a red
$SIG{__DIE__} = sub { print STDERR "record-changes: $_[0]"; exit 2 };
binmode STDOUT, ':encoding(UTF-8)';
my ($answers_only, $first_file, $head_file, $operator_rows) = @ARGV;

sub rows { # the record's rows and first bullets, by id
  my ($file) = @_;
  open(my $fh, '<:raw', $file) or die "cannot read the record: $file ($!)\n";
  my $text = do { local $/; <$fh> };
  die "the record is empty: $file\n" unless defined $text && $text =~ /\S/;
  my (%row, %bullet, @ids, $in_ledger);
  for my $line (split /\r?\n/, Encode::decode('UTF-8', $text)) {
    if ($line =~ /^(?:#+\s+|\*\*)\s*decision ledger/i) { $in_ledger = 1 }
    elsif ($line =~ /^#+\s/) { $in_ledger = 0 }
    if ($line =~ /^\|[ \t]*(D-[0-9]+)[ \t]*\|/) {
      next if $row{$1};
      my $id = $1;
      my @cells = split /(?<!\\)\|/, $line;
      s/^\s+|\s+$//g for @cells;
      (my $key = $line) =~ s/\s+//g;
      $row{$id} = { line => $line, key => $key, resolution => $cells[3] // '', provenance => $cells[4] // '', kind => $cells[5] // '' };
      push @ids, $id;
    }
    elsif ($in_ledger && $line =~ /^- (D-[0-9]+):/) { $bullet{$1} //= $line }
  }
  return (\%row, \%bullet, \@ids);
}

# both return the text with its spaces removed, so a re-wrapped quote or sentence is the same one
sub pointers {
  my ($text) = @_;
  my @found;
  while ($text =~ /(?<![\w-])Operator:\s*["\x{201C}\x{201D}]([^"\x{201C}\x{201D}]*)["\x{201C}\x{201D}]/g) {
    my $words = $1;
    push @found, "quote:$words" if $words =~ /[\p{L}\p{N}]/;
  }
  while ($text =~ m{(https://[^\s|<>()\[\]"'`\x{201C}\x{201D}]+)}g) {
    (my $link = $1) =~ s/[.,;:!?*_]+$//;
    push @found, $link if $link =~ m{^https://.*[\p{L}\p{N}]};
  }
  s/\s+//g for @found;
  return @found;
}
sub reasons {
  my ($cell) = @_;
  my $closers = qr/[)\]"'`*_\x{201D}\x{2019}]*/;
  my @found;
  while ($cell =~ /(?:^|[.!?]$closers\s+)(?=((?:Changed|Added)\b[^.:|]*:(.*?))(?:[.!?]$closers(?:\s|$)|$))/g) {
    my ($sentence, $reason) = ($1, $2);
    push @found, $sentence if $reason =~ /[\p{L}\p{N}]/;
  }
  s/\s+//g for @found;
  return @found;
}
sub has_new { # has_new <found at the head> <found at the first commit>
  my ($head, $first) = @_;
  my %old = map { $_ => 1 } @$first;
  return scalar grep { !$old{$_} } @$head;
}

my ($first_row, $first_bullet, $first_ids) = rows($first_file);
my ($head_row, $head_bullet, $head_ids) = rows($head_file);
if ($operator_rows) {
  for my $id (@$head_ids) {
    my ($was, $is) = ($first_row->{$id}, $head_row->{$id});
    next if $is->{kind} ne 'intent';
    if ($was && $was->{key} eq $is->{key}) { next if $is->{provenance} !~ /^(?:user-answered|ticket-sourced)$/ }
    else {
      my @words = grep { /^quote:/ } pointers($is->{resolution}), pointers($head_bullet->{$id} // '');
      next if $is->{provenance} ne 'user-answered'
        || !has_new(\@words, [pointers($was ? $was->{line} : ''), pointers($first_bullet->{$id} // '')]);
    }
    print "$id\n";
  }
  exit 0;
}
my ($changed, @red) = (0);
for my $id (@$head_ids) {
  my ($was, $is) = ($first_row->{$id}, $head_row->{$id});
  next if $was && $was->{key} eq $is->{key};
  $changed++;
  my $verb = $was ? 'Changed' : 'Added';
  my $done = lc($verb) . " after the record's first commit";
  if ($is->{provenance} eq 'user-answered') {
    next if has_new([pointers($is->{resolution}), pointers($head_bullet->{$id} // '')],
                    [pointers($was ? $was->{line} : ''), pointers($first_bullet->{$id} // '')]);
    my $undo = $was ? "put back the first commit's row" : 'remove the row';
    # run.sh hands the next build only the first 400 characters of a line, so this one stays below that
    push @red, "$id was " . lc($verb) . " with no new pointer to the operator's words. "
      . "Add Operator: \"<exact words>\" or the comment's https:// link to its Resolution or bullet. "
      . "For an answer that lets an outsider do something, a link alone does not count. "
      . "Never invent words: with none, set user-delegated and end the Resolution with '$verb in build: <reason>', or $undo.";
  } elsif (!$answers_only && $is->{provenance} ne 'ticket-sourced') {
    next if has_new([reasons($is->{resolution})], [reasons($was ? $was->{resolution} : '')]);
    push @red, "$id was $done and gives no new reason. End its Resolution with one sentence: '$verb in build: <reason>'.";
  }
}
unless ($answers_only) {
  for my $id (@$first_ids) {
    push @red, "$id was deleted after the record's first commit. Put the row back and change it in place, with a reason." unless $head_row->{$id};
  }
}
print "record-changes: RED: $_\n" for @red;
print 'record-changes: ', (@red ? 'RED — ' . @red . ' row(s) refused' : 'pass'), ", $changed row(s) changed or added since the first commit\n";
exit(@red ? 1 : 0);
PL

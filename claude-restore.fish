#!/usr/bin/env fish
#
# claude-restore restores Claude Code conversations, settings and the
# desktop app's Code tab session list from a tarball made on the old Mac.
#
# Claude Code keeps all of this on the local disk only, nothing syncs it.
# Make the tarball on the old Mac with ./claude-backup.fish.
#
# Then, on the new Mac, quit the Claude app and run:
#
#   ./claude-restore.fish [path/to/claude-migration.tgz]
#
# Anything already at those paths is moved aside with a .pre-restore-<time>
# suffix, never overwritten. Sign in to Claude again afterwards: the login
# lives in the keychain, not in these files.
#
# Old sessions only resume when the username and the repo checkout paths
# match the old Mac, because Claude names each project after its full path.

set default_archive $HOME/Library/CloudStorage/OneDrive-APrioriInvestmentManagementLLC/claude-migration.tgz
set targets .claude .claude.json "Library/Application Support/Claude/claude-code-sessions"

function info
	echo [(set_color --bold) ' .. ' (set_color normal)] $argv
end

function success
	echo [(set_color --bold green) ' OK ' (set_color normal)] $argv
end

function warn
	echo [(set_color --bold yellow) WARN (set_color normal)] $argv
end

function abort
	echo [(set_color --bold red) ABRT (set_color normal)] $argv >&2
	exit 1
end

argparse h/help f/force -- $argv
	or abort 'usage: claude-restore.fish [--force] [archive.tgz]'

if set -q _flag_help
	echo 'usage: claude-restore.fish [--force] [archive.tgz]'
	echo
	echo "Restores Claude Code data from archive.tgz (default: $default_archive)."
	echo '--force skips the check that Claude is not running.'
	exit 0
end

set archive $default_archive
test (count $argv) -gt 0
	and set archive $argv[1]

# --- 1. Preconditions -------------------------------------------------------

test -f $archive
	or abort "no archive at $archive (has OneDrive finished syncing?)"

# A running Claude app or CLI rewrites these files and would clobber the restore.
if not set -q _flag_force
	pgrep -xq Claude
		and abort 'quit the Claude desktop app first (or pass --force)'
	pgrep -xq claude
		and abort 'exit every running claude CLI session first (or pass --force)'
end

info "checking $archive"
set members (tar -tzf $archive)
	or abort "could not read $archive"

for target in $targets
	contains -- $target $members; or contains -- $target/ $members; or contains -- ./$target $members; or contains -- ./$target/ $members
		or abort "$archive has no $target, was it made with -C \$HOME?"
end
success 'archive looks complete'

# --- 2. Move existing data aside -------------------------------------------

set stamp (date +%Y%m%d-%H%M%S)
for target in $targets
	set path $HOME/$target
	if test -e $path; or test -L $path
		mv $path $path.pre-restore-$stamp
			and info "moved existing $path to $path.pre-restore-$stamp"
			or abort "could not move $path aside"
	end
end

# --- 3. Extract --------------------------------------------------------------

mkdir -p "$HOME/Library/Application Support/Claude"
tar -xzf $archive -C $HOME $targets
	or abort "extracting $archive failed; the previous data is in *.pre-restore-$stamp"
success "restored $targets"

# --- 4. Check the paths still line up ---------------------------------------

# Claude names project folders after the absolute path with every
# non-alphanumeric character replaced by '-', e.g. /Users/a.b/x -> -Users-a-b-x.
set prefix (string replace -ra '[^A-Za-z0-9]' - $HOME)
set projects $HOME/.claude/projects/*
if test (count $projects) -gt 0
	set ours (string match -- "$HOME/.claude/projects/$prefix*" $projects)
	if test (count $ours) -eq 0
		warn "no restored project matches this home ($HOME)."
		warn 'Sessions will not resume unless the username is the same as on the old Mac.'
	else
		success (count $ours)' of '(count $projects)' projects belong to this home'
	end
end

success 'done. Sign in to Claude, check out your repos at the same paths, then try `claude --resume`.'

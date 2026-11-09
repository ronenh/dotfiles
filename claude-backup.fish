#!/usr/bin/env fish
#
# claude-backup saves Claude Code conversations, settings and the desktop
# app's Code tab session list to a tarball in OneDrive, for
# claude-restore.fish to unpack on the next Mac.
#
# Claude Code keeps all of this on the local disk only, nothing syncs it.
# Quit the Claude app and every claude CLI session, then run:
#
#   ./claude-backup.fish [path/to/claude-migration.tgz]
#
# The archive is built in a temporary directory and moved into place only
# once it is complete, so OneDrive never uploads a half-written file. An
# existing archive at the destination is renamed with a .<time> suffix.
#
# Wait for OneDrive to show the file as synced before handing the Mac back.

set onedrive $HOME/Library/CloudStorage/OneDrive-APrioriInvestmentManagementLLC
set default_archive $onedrive/claude-migration.tgz
set targets .claude .claude.json "Library/Application Support/Claude/claude-code-sessions"

function info
	echo [(set_color --bold) ' .. ' (set_color normal)] $argv
end

function success
	echo [(set_color --bold green) ' OK ' (set_color normal)] $argv
end

function abort
	echo [(set_color --bold red) ABRT (set_color normal)] $argv >&2
	exit 1
end

argparse h/help f/force -- $argv
	or abort 'usage: claude-backup.fish [--force] [archive.tgz]'

if set -q _flag_help
	echo 'usage: claude-backup.fish [--force] [archive.tgz]'
	echo
	echo "Saves Claude Code data to archive.tgz (default: $default_archive)."
	echo '--force skips the check that Claude is not running.'
	exit 0
end

set archive $default_archive
test (count $argv) -gt 0
	and set archive $argv[1]

# --- 1. Preconditions -------------------------------------------------------

test -d (dirname $archive)
	or abort (dirname $archive)' does not exist (is OneDrive set up?)'

# A running Claude app or CLI is still writing these files.
if not set -q _flag_force
	pgrep -xq Claude
		and abort 'quit the Claude desktop app first (or pass --force)'
	pgrep -xq claude
		and abort 'exit every running claude CLI session first (or pass --force)'
end

for target in $targets
	test -e $HOME/$target
		or abort "$HOME/$target does not exist, nothing to back up?"
end

# --- 2. Build the archive somewhere OneDrive cannot see ---------------------

set tmpdir (mktemp -d)
	or abort 'could not create a temporary directory'
set tmp $tmpdir/(basename $archive)

info "archiving $targets"
tar -czf $tmp -C $HOME $targets
	or begin
		rm -rf $tmpdir
		abort 'tar failed'
	end

tar -tzf $tmp >/dev/null
	or begin
		rm -rf $tmpdir
		abort 'the new archive does not read back'
	end

# --- 3. Move it into place ---------------------------------------------------

if test -e $archive
	set old (string replace -r '\.tgz$' '' $archive).(date +%Y%m%d-%H%M%S).tgz
	mv $archive $old
		and info "renamed the previous archive to $old"
		or abort "could not move the previous archive aside"
end

mv $tmp $archive
	or abort "could not move the archive to $archive (it is still at $tmp)"
rm -rf $tmpdir

set size (du -h $archive | string split -f1 \t)
success "saved $size to $archive"
success 'done. Wait for OneDrive to show it as synced, then run ./claude-restore.fish on the new Mac.'

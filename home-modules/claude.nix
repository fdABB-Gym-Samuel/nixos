{ lib, ... }:

{
  # The claude-code sandbox only binds ~/.claude.json with --bind-try, which is
  # skipped when the file is missing. Claude then writes it inside the sandbox
  # and it is lost on exit, so make sure it exists on the host.
  home.activation.ensureClaudeJson = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "$HOME/.claude.json" ]; then
      run sh -c 'echo "{}" > "$HOME/.claude.json" && chmod 600 "$HOME/.claude.json"'
    fi
  '';
}

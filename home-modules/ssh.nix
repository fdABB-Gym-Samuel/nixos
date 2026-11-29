{ inputs, config, ... }:

{
  services.ssh-agent.enable = true;
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*".AddKeysToAgent = "yes";
      "git.cenitly.com" = {
        HostName = "git.cenitly.com";
        Port = 18088;
        User = "forgejo";
        IdentityFile = "~/.ssh/id_ed25519";
        IdentitiesOnly = true;
      };
    };
  };
}

{ ... }:
{
  nix.settings = {
    max-substitution-jobs = 32;
    http-connections = 50;
    connect-timeout = 5;
    stalled-download-timeout = 10;
    tarball-ttl = 604800;
  };
}

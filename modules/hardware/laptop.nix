{
  hosts = [ "laptop" ];

  config = {
    # required for noctalia's battery module
    services.upower.enable = true;
  };
}

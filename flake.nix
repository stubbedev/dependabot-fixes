{
  description = "Regenerates the files Dependabot leaves stale on its pull requests";

  outputs = {self}: {
    apps = builtins.listToAttrs (map (system: {
        name = system;
        value = rec {
          vendor-hash = {
            type = "app";
            program = "${self}/vendor-hash";
          };
          default = vendor-hash;
        };
      })
      ["x86_64-linux" "aarch64-linux" "aarch64-darwin"]);
  };
}

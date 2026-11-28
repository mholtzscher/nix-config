# smolvm dev machines on Wanda: Debian microVMs that join the tailnet as tag:dev.
#
#   smolvm-dev create dev1   # create, start, auto-start on boot; then `ssh michael@dev1`
#   smolvm-dev rm dev1       # log out of Tailscale, stop auto-start, delete the machine
#                            # (then remove the expired node in the Tailscale console)
#
# Secrets never enter a box. They live outside Nix in ~/.config/smolvm/secrets/
# (dir 700, files 600) and smolvm re-reads them per launch or per request:
#   ts-oauth-id, ts-oauth-secret  Tailscale OAuth client (auth_keys, tag:dev); each
#                                 create mints a single-use key, spent at first login
#   github-basic, github-bearer   fine-grained PAT as "Basic base64(x-access-token:PAT)"
#                                 and "Bearer PAT"; smolvm sets the Authorization
#                                 header on HTTPS requests to github.com and
#                                 api.github.com, so the guest only sees placeholders
# Rotate the GitHub token by rewriting both files; no restart needed.
# Machines and their disks are imperative smolvm state.
{
  config,
  inputs,
  pkgs,
  ...
}:
let
  smolvm = inputs.smolvm.packages.${pkgs.stdenv.hostPlatform.system}.default;
  smolfile = "${config.xdg.configHome}/smolvm/dev.smolfile";
  secretsDir = "${config.xdg.configHome}/smolvm/secrets";
  # Per-machine state: the minted (then spent) Tailscale key smolvm re-reads per launch.
  machinesDir = "${config.xdg.configHome}/smolvm/machines";
  wantsDir = "${config.xdg.configHome}/systemd/user/default.target.wants";

  # Tailscale claims 100.64.0.0/10, which contains smolvm's default guest link
  # (100.96.0.0/30); without moving it the guest loses its gateway and DNS.
  guestSubnet = "10.200.0.0/30";

  smolvmDev = pkgs.writeShellApplication {
    name = "smolvm-dev";
    runtimeInputs = [
      smolvm
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      usage() {
        echo "usage: smolvm-dev create|rm NAME" >&2
        exit 2
      }
      [ $# -eq 2 ] || usage
      name=$2
      unit="smolvm-machine@$name.service"
      machine_dir="${machinesDir}/$name"

      case $1 in
        create)
          for f in ts-oauth-id ts-oauth-secret github-basic github-bearer; do
            if [ ! -r "${secretsDir}/$f" ]; then
              echo "missing secret: ${secretsDir}/$f" >&2
              exit 1
            fi
          done
          # Mint a single-use, preauthorized tag:dev key; the box spends it at its
          # first login, so a copy read inside the box later is useless. Secrets go
          # through files and stdin, never command-line arguments.
          access=$(curl -fsS https://api.tailscale.com/api/v2/oauth/token \
            --data-urlencode "client_id@${secretsDir}/ts-oauth-id" \
            --data-urlencode "client_secret@${secretsDir}/ts-oauth-secret" | jq -er .access_token)
          umask 077
          mkdir -p "$machine_dir"
          request=$(jq -cn --arg d "smolvm $name" '{
            capabilities: {devices: {create: {reusable: false, ephemeral: false, preauthorized: true, tags: ["tag:dev"]}}},
            expirySeconds: 3600, description: $d}')
          printf 'Authorization: Bearer %s\n' "$access" |
            curl -fsS -H @- -H 'Content-Type: application/json' -d "$request" \
              https://api.tailscale.com/api/v2/tailnet/-/keys |
            jq -jer .key > "$machine_dir/ts-authkey"
          smolvm machine create --smolfile "${smolfile}" --name "$name" \
            --guest-subnet ${guestSubnet} --env "TS_HOSTNAME=$name" \
            --secret-file "TS_AUTHKEY=$machine_dir/ts-authkey"
          # A relative wants link follows the home-manager template across
          # generations; `systemctl enable`/`add-wants` would pin a store path.
          mkdir -p "${wantsDir}"
          ln -sfn ../smolvm-machine@.service "${wantsDir}/$unit"
          systemctl --user daemon-reload
          # The first start runs init (apt, Tailscale, user), then joins the tailnet.
          systemctl --user start "$unit"
          echo "Started $name. Connect with: ssh michael@$name"
          ;;
        rm)
          # Logging out expires the node's key; the console still lists it until removed.
          smolvm machine exec --name "$name" -- tailscale logout || true
          systemctl --user stop "$unit" || true
          rm -f "${wantsDir}/$unit"
          systemctl --user daemon-reload
          smolvm machine delete --name "$name" --force
          rm -rf "$machine_dir"
          echo "Deleted $name. Remove it from the tailnet: https://login.tailscale.com/admin/machines"
          ;;
        *) usage ;;
      esac
    '';
  };
in
{
  home.packages = [
    smolvm
    smolvmDev
  ];

  # init runs once, as root, on a machine's first start; cmd runs on every boot.
  # `user` stays unset: it would also run the workload, and tailscaled needs root.
  xdg.configFile."smolvm/dev.smolfile".text = ''
    image = "debian:trixie"
    net = true
    net_backend = "virtio-net"
    cpus = 4
    memory = 8192
    storage = 64
    overlay = 32

    init = [
      "sh -euxc 'apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates curl git sudo less procps iproute2 iptables openssh-client xz-utils unzip'",
      "sh -euxc 'curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg -o /usr/share/keyrings/tailscale-archive-keyring.gpg && curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.tailscale-keyring.list -o /etc/apt/sources.list.d/tailscale.list && apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y tailscale'",
      "sh -euxc 'useradd -m -s /bin/bash -G sudo michael && echo \"michael ALL=(ALL) NOPASSWD:ALL\" > /etc/sudoers.d/michael && chmod 0440 /etc/sudoers.d/michael'",
    ]

    # Every boot: trust smolvm's credential CA system-wide. smolvm only points
    # SSL_CERT_FILE etc. at it for processes it starts; SSH sessions (shells,
    # agents, `mise bootstrap remote`) use the system store, so git/curl/gh to
    # github.com would reject the intercepting certificate. Node additionally
    # needs NODE_EXTRA_CA_CERTS (set by the mise devbox module).
    # The guest kernel lacks CONNMARK, so Tailscale's netfilter rules are off.
    cmd = ["sh", "-c", """
    if [ -r /run/smol/credentials/ca.pem ]; then
      cp /run/smol/credentials/ca.pem /usr/local/share/ca-certificates/smolvm-credentials.crt
      update-ca-certificates >/dev/null 2>&1 || echo "update-ca-certificates failed" >&2
    fi
    mkdir -p /var/lib/tailscale /run/tailscale
    tailscaled --state=/var/lib/tailscale/tailscaled.state --socket=/run/tailscale/tailscaled.sock &
    for _ in $(seq 50); do [ -S /run/tailscale/tailscaled.sock ] && break; sleep 0.2; done
    tailscale up --ssh --hostname="$TS_HOSTNAME" --advertise-tags=tag:dev --netfilter-mode=off --auth-key="$TS_AUTHKEY"
    wait
    """]

    # Boxes keep full LAN and tailnet access, but not Wanda's own loopback
    # services (reachable through the guest gateway by default).
    [network]
    deny_cidrs = ["127.0.0.0/8"]

    # GitHub: smolvm sets the whole Authorization header on HTTPS requests to
    # these hosts. A [secrets] entry named like a binding's variable feeds the
    # substitution instead of reaching the guest, which only sees a placeholder.
    # (TS_AUTHKEY is per machine: `smolvm-dev create` passes --secret-file.)
    [secrets]
    GITHUB_BASIC = { from_file = "${secretsDir}/github-basic" }
    GITHUB_BEARER = { from_file = "${secretsDir}/github-bearer" }

    [[network.credentials]]
    name = "github-git"
    environment_variable = "GITHUB_BASIC"
    allowed_hosts = ["github.com"]
    set_header = "authorization"

    [[network.credentials]]
    name = "github-api"
    environment_variable = "GITHUB_BEARER"
    allowed_hosts = ["api.github.com"]
    set_header = "authorization"
  '';

  # Enabled per machine by `smolvm-dev create`; linger starts them at boot.
  # No [Install]: home-manager would link the bare template into
  # default.target.wants and its activation fails trying to start it.
  systemd.user.services."smolvm-machine@" = {
    Unit = {
      Description = "smolvm machine %i";
      # Upgrading smolvm through home-manager must not bounce running machines.
      X-RestartIfChanged = false;
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${smolvm}/bin/smolvm machine start --name %i";
      ExecStop = "${smolvm}/bin/smolvm machine stop --name %i";
      TimeoutStartSec = "10min";
    };
  };
}

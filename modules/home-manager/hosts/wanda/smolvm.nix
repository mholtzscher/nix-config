# smolvm dev machines on Wanda: Debian microVMs that join the tailnet as tag:dev.
#
#   smolvm-dev create dev1   # create, start, auto-start on boot; then `ssh michael@dev1`
#   smolvm-dev rm dev1       # log out of Tailscale, stop auto-start, delete the machine
#                            # (then remove the expired node in the Tailscale console)
#
# The Tailscale auth key (reusable, tag:dev) lives outside Nix in
# ~/.config/smolvm/ts-authkey (mode 600); smolvm re-reads it at each launch and
# stores only the path. Machines and their disks are imperative smolvm state.
{
  config,
  inputs,
  pkgs,
  ...
}:
let
  smolvm = inputs.smolvm.packages.${pkgs.stdenv.hostPlatform.system}.default;
  smolfile = "${config.xdg.configHome}/smolvm/dev.smolfile";
  authKeyFile = "${config.xdg.configHome}/smolvm/ts-authkey";
  wantsDir = "${config.xdg.configHome}/systemd/user/default.target.wants";

  # Tailscale claims 100.64.0.0/10, which contains smolvm's default guest link
  # (100.96.0.0/30); without moving it the guest loses its gateway and DNS.
  guestSubnet = "10.200.0.0/30";

  smolvmDev = pkgs.writeShellApplication {
    name = "smolvm-dev";
    runtimeInputs = [ smolvm ];
    text = ''
      usage() {
        echo "usage: smolvm-dev create|rm NAME" >&2
        exit 2
      }
      [ $# -eq 2 ] || usage
      name=$2
      unit="smolvm-machine@$name.service"

      case $1 in
        create)
          if [ ! -r "${authKeyFile}" ]; then
            echo "missing Tailscale auth key: ${authKeyFile}" >&2
            exit 1
          fi
          smolvm machine create --smolfile "${smolfile}" --name "$name" \
            --guest-subnet ${guestSubnet} --env "TS_HOSTNAME=$name"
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

    # The guest kernel lacks CONNMARK, so Tailscale's netfilter rules are off.
    cmd = ["sh", "-c", """
    mkdir -p /var/lib/tailscale /run/tailscale
    tailscaled --state=/var/lib/tailscale/tailscaled.state --socket=/run/tailscale/tailscaled.sock &
    for _ in $(seq 50); do [ -S /run/tailscale/tailscaled.sock ] && break; sleep 0.2; done
    tailscale up --ssh --hostname="$TS_HOSTNAME" --advertise-tags=tag:dev --netfilter-mode=off --auth-key="$TS_AUTHKEY"
    wait
    """]

    [secrets]
    TS_AUTHKEY = { from_file = "${authKeyFile}" }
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

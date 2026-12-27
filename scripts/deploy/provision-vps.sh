#!/usr/bin/env bash
# One-time hardening and Docker installation for an Ubuntu 22.04/24.04 VPS. Run as root:
#   sudo bash scripts/deploy/provision-vps.sh --user deploy --app-dir /opt/eduplatform
#   sudo bash scripts/deploy/provision-vps.sh --oracle   # Oracle Cloud Ubuntu images
#
# Installs Docker Engine + Compose plugin from Docker's apt repository, creates a non-root
# deploy user, enables the firewall (22/80/443 only), unattended security updates,
# fail2ban, a swap file, and the nightly backup + weekly restore-test cron jobs.
set -euo pipefail

deploy_user=deploy
app_dir=/opt/eduplatform
backup_dir=/var/backups/eduplatform
swap_size=4G
oracle=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --user) deploy_user="$2"; shift 2 ;;
    --app-dir) app_dir="$2"; shift 2 ;;
    --backup-dir) backup_dir="$2"; shift 2 ;;
    --swap) swap_size="$2"; shift 2 ;;
    --oracle) oracle=true; shift ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

[[ $EUID -eq 0 ]] || { echo "Run as root (sudo)." >&2; exit 1; }
. /etc/os-release
[[ "$ID" == "ubuntu" ]] || { echo "This script targets Ubuntu; found $ID." >&2; exit 1; }

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get -y upgrade
apt-get install -y ca-certificates curl git gnupg fail2ban unattended-upgrades rclone

if $oracle; then
  # Oracle Cloud Ubuntu images filter traffic with iptables (rules.v4) and end the INPUT chain
  # with a REJECT rule; UFW is absent or ineffective there. Open 80/443 before that REJECT and
  # persist the rules now, before Docker adds its own chains (which must not be saved).
  echo "== Oracle Cloud host firewall (iptables)"
  apt-get install -y iptables-persistent netfilter-persistent
  for tool in iptables ip6tables; do
    command -v "$tool" >/dev/null || continue
    for port in 443 80; do
      "$tool" -C INPUT -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT 2>/dev/null && continue
      reject_line="$("$tool" -L INPUT --line-numbers -n | awk '$2 == "REJECT" {print $1; exit}')"
      if [[ -n "$reject_line" ]]; then
        "$tool" -I INPUT "$reject_line" -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT
      else
        "$tool" -A INPUT -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT
      fi
    done
  done
  netfilter-persistent save
else
  apt-get install -y ufw
fi

echo "== Docker Engine"
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
  > /etc/apt/sources.list.d/docker.list
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker

# Rotate container logs so a chatty service cannot fill the disk.
cat > /etc/docker/daemon.json <<'JSON'
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "20m", "max-file": "5" }
}
JSON
systemctl restart docker

echo "== Deploy user '$deploy_user'"
if ! id "$deploy_user" >/dev/null 2>&1; then
  adduser --disabled-password --gecos "" "$deploy_user"
fi
usermod -aG docker "$deploy_user"
# Prefer the keys of the account that ran sudo (e.g. `ubuntu` on Oracle Cloud, where root's
# authorized_keys only contains a "Please login as ubuntu" forced command).
source_keys=/root/.ssh/authorized_keys
if [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != root ]]; then
  sudo_home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
  [[ -s "$sudo_home/.ssh/authorized_keys" ]] && source_keys="$sudo_home/.ssh/authorized_keys"
fi
if [[ -s "$source_keys" && ! -f "/home/$deploy_user/.ssh/authorized_keys" ]]; then
  install -d -m 700 -o "$deploy_user" -g "$deploy_user" "/home/$deploy_user/.ssh"
  install -m 600 -o "$deploy_user" -g "$deploy_user" "$source_keys" "/home/$deploy_user/.ssh/authorized_keys"
fi
install -d -o "$deploy_user" -g "$deploy_user" "$app_dir" "$backup_dir"

echo "== SSH: keys only"
if [[ -s "/home/$deploy_user/.ssh/authorized_keys" ]]; then
  cat > /etc/ssh/sshd_config.d/60-eduplatform.conf <<'CONF'
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
CONF
  systemctl reload ssh || systemctl reload sshd
else
  echo "WARNING: $deploy_user has no SSH key; password login and root login left unchanged." >&2
fi

if ! $oracle; then
  echo "== Firewall"
  ufw default deny incoming
  ufw default allow outgoing
  ufw allow OpenSSH
  ufw allow 80/tcp
  ufw allow 443/tcp
  ufw --force enable
fi

echo "== Automatic security updates and fail2ban"
dpkg-reconfigure -f noninteractive unattended-upgrades
systemctl enable --now fail2ban

if [[ -z "$(swapon --show)" ]]; then
  echo "== Swap ($swap_size)"
  fallocate -l "$swap_size" /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
  sysctl -w vm.swappiness=10
  echo 'vm.swappiness=10' > /etc/sysctl.d/60-eduplatform.conf
fi

echo "== Backup schedule"
cat > /etc/cron.d/eduplatform <<CRON
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
# Nightly backup at 02:30 and a non-destructive restore test every Sunday at 04:00.
30 2 * * * $deploy_user cd $app_dir && bash scripts/ops/backup.sh --env-file .env.production --output $backup_dir >> /var/log/eduplatform-backup.log 2>&1
0 4 * * 0 $deploy_user cd $app_dir && bash scripts/ops/restore-test.sh "\$(ls -d $backup_dir/eduplatform-* | tail -n1)" >> /var/log/eduplatform-backup.log 2>&1
CRON
touch /var/log/eduplatform-backup.log
chown "$deploy_user" /var/log/eduplatform-backup.log

echo
echo "Provisioning done. Next, as '$deploy_user':"
echo "  git clone <repository> $app_dir && cd $app_dir"
echo "  cp .env.production.example .env.production && chmod 600 .env.production  # fill the secrets"
echo "  bash scripts/deploy/init-letsencrypt.sh    # or --self-signed until the domain exists"
echo "  bash scripts/deploy/deploy.sh"

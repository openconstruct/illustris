# Checks run inside the live session over the serial console (one shell line each).
# Each prints "PASS name" or "FAIL name: detail". Lines starting with # are skipped.
c() { if ( eval "$2" ) >/dev/null 2>&1; then echo "PASS $1"; else echo "FAIL $1: $3"; fi; }
c wait-session 'for n in $(seq 60); do pgrep -x luxepanel && exit 0; sleep 2; done; exit 1' "desktop session did not start within 120s"
c failed-units '[ -z "$(systemctl --failed --no-legend --plain)" ]' "$(systemctl --failed --no-legend --plain | awk '{print $1}' | tr '\n' ' ')"
c page-cluster '[ "$(cat /proc/sys/vm/page-cluster)" = 0 ]' "vm.page-cluster=$(cat /proc/sys/vm/page-cluster)"
c zram-swap 'grep -q zram0 /proc/swaps' "no zram swap"
c mglru 'grep -q y /sys/kernel/mm/lru_gen/enabled || [ "$(cat /sys/kernel/mm/lru_gen/enabled)" != 0x0000 ]' "lru_gen=$(cat /sys/kernel/mm/lru_gen/enabled)"
c ipv6-off '[ ! -d /proc/sys/net/ipv6 ] && grep -qw ipv6.disable=1 /proc/cmdline' "IPv6 stack present ($(grep -o 'ipv6[^ ]*' /proc/cmdline))"
c no-ipv6-addr '[ -z "$(ip -6 -o addr 2>/dev/null)" ]' "IPv6 addresses: $(ip -6 -o addr 2>/dev/null | awk '{print $4}' | tr '\n' ' ')"
c network-online 'nmcli -t -f STATE general | grep -q "^connected"' "NM: $(nmcli -t -f STATE general)"
c wpasupplicant 'command -v wpa_supplicant' "missing"
c timesyncd 'systemctl is-active systemd-timesyncd' "$(systemctl is-active systemd-timesyncd)"
c keyring 'command -v gnome-keyring-daemon && grep -q pam_gnome_keyring /etc/pam.d/luxedm' "gnome-keyring or its LuxeDM PAM lines missing"
c luxedm-active 'systemctl is-active luxedm' "$(systemctl is-active luxedm)"
c autologin 'grep -q "^auto_login *yes" /etc/luxedm.conf' "$(grep ^auto_login /etc/luxedm.conf)"
c session-running 'pgrep -u illustris -x luxepanel' "luxepanel not running for the live user"
c nm-applet 'pgrep -u illustris -x nm-applet' "nm-applet not running"
c gtk4-bridge '[ -f ~/.config/gtk-4.0/luxe-colors.css ] && grep -q luxe-colors ~/.config/gtk-4.0/gtk.css' "GTK4 color bridge missing"
c color-scheme 'grep -q "prefer-dark" /usr/share/glib-2.0/schemas/60-illustris.gschema.override' "no dark default override"
c installer-entry '[ -f /usr/share/applications/illustris-install.desktop ]' "Install entry missing"
c kexec-not-default '! grep -q "^LOAD_KEXEC=true" /etc/default/kexec 2>/dev/null' "kexec handles reboots"
c perms-etc '[ -z "$(find /etc/apt /etc/xdg /etc/sysctl.d /etc/NetworkManager /usr/share/illustris /usr/share/keyrings -xdev ! -perm -o=r ! -name "*.key" 2>/dev/null | head -1)" ]' "unreadable: $(find /etc/apt /etc/xdg /etc/sysctl.d /usr/share/illustris -xdev ! -perm -o=r 2>/dev/null | head -3 | tr '\n' ' ')"
c no-qt '! dpkg -l | grep -q "^ii  libqt"' "Qt installed"
c thirdparty-disabled '! grep -l "^Enabled: yes" /etc/apt/sources.list.d/*.sources | grep -v debian.sources' "enabled third-party repo"
echo "== RAM (MiB) after boot"; free -m | awk 'NR==2{print "used " $3 ", total " $2}'
echo "== boot time"; systemd-analyze 2>/dev/null | head -1

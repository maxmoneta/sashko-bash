#!/usr/bin/env bash
# The welcome screen (installed by sashko-bash): which machine this is, what it has, and what needs doing.
# Runs in bash 3.2 and later, on Linux and macOS. The shell shows it when you log in over SSH.
#
#   welcome                 show it now
#   welcome on              show it at each SSH login (the default)
#   welcome always          show it in every new terminal, also on this machine
#   welcome off             don't show it by itself
#   welcome role <role>     production, staging, development, test, or auto (read from the host name)
#   welcome note [text]     a line of your own under the name; without text, removes it
#
# Checks that take time (updates, Oh My Zsh, the cloud's machine type) run in the background,
# and their answers are kept in ~/.cache/sashko-bash for the next time.

KIT_DIR="${SHELL_KIT:-$HOME/.config/shell}"
STATE="$KIT_DIR/state"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/sashko-bash"
OS=$(uname)
LC_ALL=C
export LC_ALL

state() { if [ -s "$STATE/$1" ]; then head -n 1 "$STATE/$1"; else printf '%s\n' "$2"; fi; }
save() { mkdir -p "$STATE" && if [ -n "$2" ]; then printf '%s\n' "$2" >"$STATE/$1"; else rm -f "$STATE/$1"; fi; }
have() { command -v "$1" >/dev/null 2>&1; }
# The age of a file in seconds, or a large number when it is missing.
age() {
  local t
  if [ "$OS" = Darwin ]; then t=$(stat -f %m "$1" 2>/dev/null); else t=$(stat -c %Y "$1" 2>/dev/null); fi
  [ -n "$t" ] && echo $(($(date +%s) - t)) || echo 999999999
}

# Whether the saved update count is older than the last change to the installed packages or to the
# package lists: an upgrade or an apt update since then makes the count wrong.
updates_stale() {
  local f saved
  [ -f /var/lib/update-notifier/updates-available ] && return 1 # Ubuntu keeps its own count then
  saved=$(age "$CACHE/updates")
  for f in /var/lib/dpkg/status /var/lib/apt/lists /var/lib/rpm /lib/apk/db/installed; do
    [ -e "$f" ] && [ "$(age "$f")" -lt "$saved" ] && return 0
  done
  return 1
}
# 3 min, 5 h, 12 days
ago() {
  local s=$1
  if [ "$s" -lt 60 ]; then echo "under a minute"
  elif [ "$s" -lt 3600 ]; then echo "$((s / 60)) min"
  elif [ "$s" -lt 172800 ]; then echo "$((s / 3600)) h"
  else echo "$((s / 86400)) days"; fi
}

# ~/.hushlogin hides the system's own login message, which this screen replaces.
# Only a ~/.hushlogin the kit made is ever removed.
hush() { # hush on|off
  if [ "$1" = on ]; then
    [ -e "$HOME/.hushlogin" ] && return
    : >"$HOME/.hushlogin" && save hushlogin made
  elif [ "$(state hushlogin '')" = made ]; then
    rm -f "$HOME/.hushlogin"
    save hushlogin ''
  fi
}

case ${1:-} in
  on | always | off)
    save welcome "$1"
    if [ "$1" = off ] || { [ "$1" = on ] && [ "$OS" = Darwin ]; }; then hush off; else hush on; fi
    case $1 in
      on) echo "The welcome screen shows when you log in over SSH." ;;
      always) echo "The welcome screen shows in every new terminal." ;;
      off) echo "The welcome screen no longer shows by itself; type welcome to see it." ;;
    esac
    exit 0 ;;
  role)
    case ${2:-} in
      production | staging | development | test) save role "$2"; echo "This machine is marked $2." ;;
      auto | "") save role ''; echo "The role now comes from the host name." ;;
      *) echo "welcome role: production, staging, development, test or auto" >&2; exit 2 ;;
    esac
    exit 0 ;;
  note)
    shift
    save note "$*"
    if [ -n "$*" ]; then echo "Note saved."; else echo "Note removed."; fi
    exit 0 ;;
  -h | --help | help)
    sed -n '4,10s/^# \{0,1\}//p' "$0"
    exit 0 ;;
  --refresh | --login | "") ;;
  *) echo "welcome: unknown option $1 (see welcome --help)" >&2; exit 2 ;;
esac

# ---------------------------------------------------------------- what the machine is

in_container() {
  if [ -f /.dockerenv ]; then echo Docker
  elif [ -f /run/.containerenv ]; then echo Podman
  elif [ -n "${KUBERNETES_SERVICE_HOST:-}" ]; then echo Kubernetes
  elif have systemd-detect-virt; then
    case $(systemd-detect-virt -c 2>/dev/null) in
      docker) echo Docker ;; podman) echo Podman ;; lxc | lxc-libvirt) echo LXC ;;
      systemd-nspawn) echo nspawn ;; openvz) echo OpenVZ ;; *) return 1 ;;
    esac
  else return 1; fi
}

dmi() { cat "/sys/class/dmi/id/$1" 2>/dev/null | tr -d '\n'; }

# Where the machine (or the machine under the container) runs: a cloud, a hypervisor or hardware.
host_kind() {
  local vendor product bios asset all
  vendor=$(dmi sys_vendor) product=$(dmi product_name) bios=$(dmi bios_vendor) asset=$(dmi chassis_asset_tag)
  all="$vendor $product $bios $asset"
  case $all in
    *Google*) echo "Google Cloud" ;;
    *Amazon*) echo "AWS" ;;
    *Hetzner*) echo "Hetzner Cloud" ;;
    *DigitalOcean*) echo "DigitalOcean" ;;
    *7783-7084-3265-9085-8269-3286-77*) echo "Azure" ;;
    *VirtualBox*) echo "a VirtualBox VM" ;;
    *OracleCloud*) echo "Oracle Cloud" ;;
    *Linode* | *Akamai*) echo "Akamai (Linode)" ;;
    *Vultr*) echo "Vultr" ;;
    *Scaleway*) echo "Scaleway" ;;
    *OVH*) echo "OVHcloud" ;;
    *Alibaba*) echo "Alibaba Cloud" ;;
    *UpCloud*) echo "UpCloud" ;;
    *OpenStack*) echo "OpenStack" ;;
    *VMware*) echo "a VMware VM" ;;
    *Microsoft*) echo "a Hyper-V VM" ;;
    *Parallels*) echo "a Parallels VM" ;;
    *QEMU* | *KVM* | *Bochs*) echo "a KVM VM" ;;
    *Xen*) echo "a Xen VM" ;;
    *)
      if [ -r /proc/device-tree/model ]; then tr -d '\0' </proc/device-tree/model
      elif grep -q '^flags.* hypervisor' /proc/cpuinfo 2>/dev/null; then echo "a VM"
      else
        vendor=${vendor%% COMPUTER*}; vendor=${vendor%%,*}; vendor=${vendor% Inc.}; vendor=${vendor% Corporation}
        case $vendor in
          "") ;; # a container that cannot see its host
          *"To Be Filled"* | *"System manufacturer"* | *Default*) echo "hardware" ;;
          *) echo "$vendor hardware" ;;
        esac
      fi ;;
  esac
}

machine() {
  local c h model
  if [ "$OS" = Darwin ]; then
    model=$(cat "$CACHE/model" 2>/dev/null)
    if [ -z "$model" ]; then
      model=$(system_profiler SPHardwareDataType 2>/dev/null | sed -n 's/^ *Model Name: //p')
      [ -n "$model" ] && mkdir -p "$CACHE" && printf '%s\n' "$model" >"$CACHE/model"
    fi
    [ "$(sysctl -n kern.hv_vmm_present 2>/dev/null)" = 1 ] && model="macOS VM"
    echo "${model:-Mac}"
    return
  fi
  if grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then echo "WSL on Windows"; return; fi
  h=$(host_kind)
  if c=$(in_container); then
    case $h in "") echo "$c container" ;; "a "*) echo "$c container in ${h#a }" ;; *) echo "$c container on $h" ;; esac
  else
    case $h in
      "") echo "Linux machine" ;;
      "a "* | hardware | *" hardware" | Raspberry*) h=${h#a }; echo "$(printf '%s' "${h%"${h#?}"}" | tr '[:lower:]' '[:upper:]')${h#?}" ;;
      *) echo "VM on $h" ;;
    esac
  fi
}

os_name() {
  if [ "$OS" = Darwin ]; then echo "macOS $(sw_vers -productVersion 2>/dev/null)"; return; fi
  local name
  name=$(sed -n 's/^PRETTY_NAME="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' /etc/os-release 2>/dev/null)
  echo "${name:-Linux} · Linux $(uname -r)"
}

role() {
  local r
  r=$(state role '')
  [ -n "$r" ] && { echo "$r"; return; }
  case $(printf '%s' "$HOST" | tr '[:upper:]' '[:lower:]') in
    *prod* | *prd* | *live*) echo production ;;
    *stag* | *stg* | *preprod*) echo staging ;;
    *dev* | *sandbox*) echo development ;;
    *test* | *qa* | *uat*) echo test ;;
  esac
}

# ---------------------------------------------------------------- background checks

boot_id() { cat /proc/sys/kernel/random/boot_id 2>/dev/null || sysctl -n kern.boottime 2>/dev/null | sed 's/^{ sec = \([0-9]*\),.*/\1/'; }

# The cloud's name for the machine and where it is. Asked once per boot; answers come from
# the cloud's own address inside the machine, and nothing about the machine is sent out.
cloud_details() {
  local t
  case $1 in
    "Google Cloud")
      t=$(curl -fsm 1 -H 'Metadata-Flavor: Google' http://metadata.google.internal/computeMetadata/v1/instance/machine-type) &&
        echo "${t##*/} in $(curl -fsm 1 -H 'Metadata-Flavor: Google' http://metadata.google.internal/computeMetadata/v1/instance/zone | sed 's#.*/##')" ;;
    AWS)
      t=$(curl -fsm 1 -X PUT -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' http://169.254.169.254/latest/api/token) &&
        echo "$(curl -fsm 1 -H "X-aws-ec2-metadata-token: $t" http://169.254.169.254/latest/meta-data/instance-type) in $(curl -fsm 1 -H "X-aws-ec2-metadata-token: $t" http://169.254.169.254/latest/meta-data/placement/availability-zone)" ;;
    "Hetzner Cloud")
      curl -fsm 1 http://169.254.169.254/hetzner/v1/metadata | sed -n 's/^region: */in /p' ;;
    DigitalOcean)
      t=$(curl -fsm 1 http://169.254.169.254/metadata/v1/region) && echo "in $t" ;;
  esac
}

# Counts updates without installing or downloading anything: "<count> <security> <command>",
# or "old <days>" when the package lists are too old to tell.
count_updates() {
  if have apt-get; then
    local lists
    lists=$(ls -t /var/lib/apt/lists/*_Packages* 2>/dev/null | head -n 1)
    [ -z "$lists" ] && { echo "nolists"; return; }
    [ "$(age "$lists")" -gt 1209600 ] && { echo "old $(($(age "$lists") / 86400))"; return; }
    apt-get -s -o Debug::NoLocking=1 dist-upgrade 2>/dev/null |
      awk '/^Inst /{n++; if (/-security/) s++} END{printf "%d %d sudo apt upgrade\n", n, s}'
  elif have dnf; then
    dnf -q --cacheonly check-update 2>/dev/null | awk 'NF==3{n++} END{printf "%d 0 sudo dnf upgrade\n", n}'
  elif have apk; then
    apk -u list 2>/dev/null | awk 'END{printf "%d 0 sudo apk upgrade\n", NR}'
  elif [ "$OS" = Darwin ] && have brew; then
    HOMEBREW_NO_AUTO_UPDATE=1 brew outdated --quiet 2>/dev/null | awk 'END{printf "%d 0 brew upgrade\n", NR}'
  fi
}

OMZ="${ZSH:-$HOME/.oh-my-zsh}"

# "behind <commit>" when Oh My Zsh is 13 days or more behind its branch, as its own reminder counts;
# the commit is the one checked, so an update made since then hides the line.
check_omz() {
  local head branch remote url
  head=$(git -C "$OMZ" rev-parse HEAD 2>/dev/null) || return
  branch=$(git -C "$OMZ" rev-parse --abbrev-ref HEAD 2>/dev/null)
  [ "$branch" = HEAD ] && branch=master
  url=$(git -C "$OMZ" config remote.origin.url) || return
  remote=$(git ls-remote "$url" "refs/heads/$branch" 2>/dev/null | cut -f1)
  [ -n "$remote" ] || return
  if [ "$remote" != "$head" ] && [ $(($(date +%s) - $(git -C "$OMZ" log -1 --format=%ct HEAD))) -ge 1123200 ]; then
    echo "behind $head"
  else
    echo "current $head"
  fi
}

# The kit itself, from the copy it was installed from: "behind <commit>" when its branch on GitHub has
# commits that copy does not have. A copy that is ahead, with commits of its own, is current.
SRC=$(state source "$HOME/sashko-bash")
check_kit() {
  local head branch remote url
  head=$(git -C "$SRC" rev-parse HEAD 2>/dev/null) || return
  branch=$(git -C "$SRC" rev-parse --abbrev-ref HEAD 2>/dev/null)
  [ "$branch" = HEAD ] && branch=main
  url=$(git -C "$SRC" config remote.origin.url) || return
  remote=$(git ls-remote "$url" "refs/heads/$branch" 2>/dev/null | cut -f1)
  [ -n "$remote" ] || return
  if [ "$remote" = "$head" ] || git -C "$SRC" merge-base --is-ancestor "$remote" HEAD 2>/dev/null; then
    echo "current $head"
  else
    echo "behind $head"
  fi
}

refresh() {
  mkdir -p "$CACHE" || return
  # One refresh at a time; a lock left by a refresh that died is ignored after 10 minutes.
  if ! mkdir "$CACHE/lock" 2>/dev/null; then
    [ "$(age "$CACHE/lock")" -gt 600 ] || return
  fi
  local kind
  if [ ! -f /var/lib/update-notifier/updates-available ]; then
    count_updates >"$CACHE/updates.new" && mv "$CACHE/updates.new" "$CACHE/updates"
  fi
  if [ -d "$OMZ/.git" ] && [ "$(age "$CACHE/omz")" -gt 86400 ]; then
    check_omz >"$CACHE/omz.new" && [ -s "$CACHE/omz.new" ] && mv "$CACHE/omz.new" "$CACHE/omz"
  fi
  if [ -d "$SRC/.git" ] && [ "$(age "$CACHE/kit")" -gt 86400 ]; then
    check_kit >"$CACHE/kit.new" && [ -s "$CACHE/kit.new" ] && mv "$CACHE/kit.new" "$CACHE/kit"
  fi
  if [ "$OS" = Darwin ]; then
    softwareupdate -l 2>/dev/null | grep -c '^\* Label:' >"$CACHE/macos.new" && mv "$CACHE/macos.new" "$CACHE/macos"
  fi
  if [ "$(sed -n 1p "$CACHE/cloud" 2>/dev/null)" != "$(boot_id)" ]; then
    kind=$(host_kind)
    { boot_id; cloud_details "$kind"; } >"$CACHE/cloud.new" 2>/dev/null && mv "$CACHE/cloud.new" "$CACHE/cloud"
  fi
  rmdir "$CACHE/lock" 2>/dev/null
}

if [ "${1:-}" = --refresh ]; then
  refresh
  exit 0
fi

# ---------------------------------------------------------------- colours and layout

COLS=${KIT_COLUMNS:-80}
case $COLS in '' | *[!0-9]*) COLS=80 ;; esac
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-}" != dumb ]; then
  KIT_PALETTE=""
  theme=$(state theme gruvbox)
  [ -f "$KIT_DIR/themes/$theme.sh" ] && . "$KIT_DIR/themes/$theme.sh"
  [ -n "$KIT_PALETTE" ] || KIT_PALETTE='muted:#928374 info:#83a598 green:#98971a orange:#d65d0e red:#cc241d yellow:#d79921 purple:#b16286 blue:#458588'
  color() {
    local rest=" $KIT_PALETTE " hex
    case $rest in *" $1:"*) hex=${rest#*" $1:"}; hex=${hex%% *} ;; *) return ;; esac
    printf '\033[38;2;%d;%d;%dm' "0x${hex:1:2}" "0x${hex:3:2}" "0x${hex:5:2}"
  }
  B=$'\033[1m' N=$'\033[0m'
  M=$(color muted) A=$(color info) G=$(color green) Y=$(color yellow) O=$(color orange) R=$(color red) P=$(color purple)
  FULL='━' EMPTY='━'
else
  B="" N="" M="" A="" G="" Y="" O="" R="" P=""
  FULL='#' EMPTY='-'
fi

level() { # level <percent>: the colour for how full something is
  if [ "$1" -ge 90 ]; then printf '%s' "$R"; elif [ "$1" -ge 75 ]; then printf '%s' "$Y"; else printf '%s' "$G"; fi
}
bar() { # bar <percent>: twelve cells
  local p=$1 n i out=""
  [ "$COLS" -lt 64 ] && return
  n=$(((p * 12 + 50) / 100))
  [ "$n" -gt 12 ] && n=12
  [ "$p" -gt 0 ] && [ "$n" -eq 0 ] && n=1
  out=$(level "$p")
  for ((i = 0; i < 12; i++)); do
    [ "$i" -eq "$n" ] && out="$out$N$M"
    out="$out$([ "$i" -lt "$n" ] && printf '%s' "$FULL" || printf '%s' "$EMPTY")"
  done
  printf '%s%s ' "$out" "$N"
}
row() { printf '  %s%-8s%s %s\n' "$M" "$1" "$N" "$2"; }
pct() { printf '%s%3d%%%s' "$(level "$1")" "$1" "$N"; }
gb() { awk -v k="$1" 'BEGIN{ g=k/1048576; if (g>=100) printf "%.0f GB", g; else if (g>=1) printf "%.1f GB", g; else printf "%.0f MB", k/1024 }'; }
# In the Sashko app (it sends LC_TERMINAL=Sashko over SSH) a command on this screen is a link:
# clicking it types the command into the same tab and presses Return (Sashko asks first for one
# that needs sudo or can lose data). Each link carries the key Sashko gave this host
# (LC_SASHKO_LINKS), so links in other output do nothing.
LINKS=""
if [ "${LC_TERMINAL:-}" = Sashko ] && [ -t 1 ] && [ -n "$N" ]; then
  case ${LC_SASHKO_LINKS:-} in "" | *[!0-9a-f]*) ;; *) LINKS=$LC_SASHKO_LINKS ;; esac
fi
cmd() { # cmd <command>: the command, a link in Sashko
  [ -n "$LINKS" ] || { printf '%s' "$1"; return; }
  local s=$1 out="" c i
  for ((i = 0; i < ${#s}; i++)); do
    c=${s:i:1}
    case $c in [A-Za-z0-9._~/-]) out+=$c ;; *) printf -v c '%%%02X' "'$c"; out+=$c ;; esac
  done
  printf '\033]8;key=%s;x-sashko-run:%s\033\\%s\033]8;;\033\\' "$LINKS" "$out" "$1"
}
ATTN=""
attention() { ATTN="$ATTN$1
"; }

# ---------------------------------------------------------------- the screen

HOST=$(hostname -s 2>/dev/null || hostname)
HOST=${HOST%%.*}

# Start the slow checks for next time, without waiting for them.
if [ "$(age "$CACHE/updates")" -gt 21600 ] || updates_stale ||
  [ "$(sed -n 1p "$CACHE/cloud" 2>/dev/null)" != "$(boot_id)" ] ||
  { [ "$OS" = Darwin ] && [ "$(age "$CACHE/macos")" -gt 86400 ]; } ||
  { [ -d "$OMZ/.git" ] && [ "$(age "$CACHE/omz")" -gt 86400 ]; } ||
  { [ -d "$SRC/.git" ] && [ "$(age "$CACHE/kit")" -gt 86400 ]; }; then
  (nohup bash "$0" --refresh </dev/null >/dev/null 2>&1 &)
fi

ROLE=$(role)
case $ROLE in production) RC=$R ;; staging) RC=$O ;; development) RC=$G ;; test) RC=$A ;; *) RC=$P ;; esac
echo
if [ -n "$ROLE" ]; then
  printf '  %s%s%s%s  %s● %s%s\n' "$B" "$RC" "$HOST" "$N" "$RC" "$ROLE" "$N"
else
  printf '  %s%s%s%s\n' "$B" "$A" "$HOST" "$N"
fi
WHAT=$(machine)
DETAILS=$(sed -n 2p "$CACHE/cloud" 2>/dev/null)
printf '  %s%s\n' "$WHAT" "${DETAILS:+ · $DETAILS}"
printf '  %s%s%s\n' "$M" "$(os_name)" "$N"
NOTE=$(state note '')
[ -n "$NOTE" ] && printf '  %s%s%s\n' "$A" "$NOTE" "$N"
echo

# Uptime: a container's own, and its host's.
if [ "$OS" = Darwin ]; then
  boot=$(sysctl -n kern.boottime 2>/dev/null | sed 's/^{ sec = \([0-9]*\),.*/\1/')
  up=$(ago $(($(date +%s) - ${boot:-$(date +%s)})))
else
  up=$(ago "$(cut -d. -f1 /proc/uptime)")
  if in_container >/dev/null; then
    own=$(ps -o etimes= -p 1 2>/dev/null | tr -d ' ')
    [ -n "$own" ] && [ "$(ago "$own")" != "$up" ] && up="$(ago "$own"), host $up"
  fi
fi

# CPU: cores (or the container's share), load, model.
if [ "$OS" = Darwin ]; then
  cores=$(sysctl -n hw.ncpu)
  read -r l1 l5 l15 <<EOF
$(sysctl -n vm.loadavg | tr -d '{}')
EOF
  model=$(sysctl -n machdep.cpu.brand_string 2>/dev/null)
else
  cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null || nproc)
  if [ -r /sys/fs/cgroup/cpu.max ] && read -r quota period </sys/fs/cgroup/cpu.max && [ "$quota" != max ]; then
    q=$(((quota + period - 1) / period))
    [ "$q" -lt "$cores" ] && cores=$q
  fi
  read -r l1 l5 l15 _ </proc/loadavg
  model=$(sed -n 's/^model name[[:space:]]*: //p' /proc/cpuinfo | head -n 1)
fi
model=$(printf '%s' "$model" | sed -e 's/([^)]*)//g' -e 's/ CPU//; s/ @.*//; s/ with .*//; s/ [0-9]*-Core Processor//; s/ Processor//' -e 's/  */ /g; s/ *$//')
load_pct=$(awk -v l="$l1" -v c="$cores" 'BEGIN{ printf "%d", (l / c) * 100 + 0.5 }')
row Uptime "$up"
row CPU "$(bar "$load_pct")$(pct "$load_pct")  $M$cores cores · load $l1 $l5 $l15${model:+ · $model}$N"
[ "$load_pct" -ge 100 ] && attention "${Y}!${N} Load is above the number of cores"

# Memory: in a container with a memory limit, against that limit.
if [ "$OS" = Darwin ]; then
  total=$(($(sysctl -n hw.memsize) / 1024))
  used=$(vm_stat | awk -v t="$total" '/page size of/{ps=$8} /Pages active/{a=$3} /Pages wired/{w=$4} /occupied by compressor/{c=$5}
    END{ printf "%d", (a + w + c) * ps / 1024 }')
  swap=$(sysctl -n vm.swapusage 2>/dev/null | awk '{ for (i=1;i<=NF;i++) if ($i=="used") { v=$(i+2); sub("M","",v); printf "%d", v*1024 } }')
else
  read -r total used swap <<EOF
$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} /^SwapTotal:/{st=$2} /^SwapFree:/{sf=$2} END{ printf "%d %d %d", t, t-a, st-sf }' /proc/meminfo)
EOF
  if limit=$(cat /sys/fs/cgroup/memory.max 2>/dev/null) && [ "$limit" != max ] && [ $((limit / 1024)) -lt "$total" ]; then
    total=$((limit / 1024))
    used=$(awk -v cur="$(cat /sys/fs/cgroup/memory.current)" '/^inactive_file /{i=$2} END{ printf "%d", (cur - i) / 1024 }' /sys/fs/cgroup/memory.stat 2>/dev/null)
    mem_note=" (container's limit)"
    swap=0 # the host's, not the container's
  fi
fi
mem_pct=$((used * 100 / (total > 0 ? total : 1)))
swap_text=""
[ "${swap:-0}" -gt 102400 ] && swap_text=" · swap $(gb "$swap")"
row Memory "$(bar "$mem_pct")$(pct "$mem_pct")  $M$(gb "$used") of $(gb "$total")${mem_note:-}$swap_text$N"
[ "$mem_pct" -ge 90 ] && attention "${R}!${N} Memory is ${mem_pct}% used"

# Disks: / and other real ones, each disk once.
if [ "$OS" = Darwin ]; then
  disks=$(df -P -k /System/Volumes/Data 2>/dev/null | awk 'NR==2{ print $2, $2-$4, "Disk" }')
else
  disks=$(df -P -k -T 2>/dev/null | awk '
    NR==1 { next }
    $2 !~ /^(ext[234]|xfs|btrfs|zfs|f2fs|bcachefs|overlay|fuseblk|vfat|exfat|ntfs3?)$/ { next }
    $2 == "overlay" && $7 != "/" { next }
    $7 ~ "^/(boot|snap|proc|sys|dev|run|var/lib/docker|var/snap)" { next }
    $7 != "/" && $3 < 2097152 { next }
    { key = $3 " " $4; if (seen[key]++) next; print $3, $4, $7; if (++n == 3) exit }')
fi
while read -r size dused mount; do
  [ -n "$size" ] || continue
  p=$((dused * 100 / (size > 0 ? size : 1)))
  label=$mount
  [ "$label" = / ] && label="Disk /"
  [ ${#label} -gt 8 ] && label="…${label: -7}"
  row "$label" "$(bar "$p")$(pct "$p")  $M$(gb "$dused") of $(gb "$size")$N"
  [ "$p" -ge 90 ] && attention "${R}!${N} $mount is ${p}% full"
done <<EOF
$disks
EOF

# Network: this machine's address, its Tailscale address, and where you came from.
if [ "$OS" = Darwin ]; then
  addrs=$(ifconfig 2>/dev/null | awk '/inet /{print $2}')
  iface=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
  main=$(ipconfig getifaddr "${iface:-en0}" 2>/dev/null)
else
  addrs=$(ip -4 -o addr 2>/dev/null | awk '{ sub("/.*", "", $4); print $4 }')
  main=$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p')
  [ -n "$main" ] || main=$(hostname -I 2>/dev/null | awk '{print $1}')
fi
ts=$(printf '%s\n' "$addrs" | awk -F. '$1==100 && $2>=64 && $2<128 { print; exit }')
net="${main:-no address}"
[ -n "$ts" ] && [ "$ts" != "$main" ] && net="$net · Tailscale $ts"
[ -n "${SSH_CONNECTION:-}" ] && net="$net · you from ${SSH_CONNECTION%% *}"
row Network "$net"

# Docker: what runs, and what is unwell.
if have docker && { [ -n "${DOCKER_HOST:-}" ] || [ -w /var/run/docker.sock ] || [ -S "$HOME/.docker/run/docker.sock" ]; }; then
  if have timeout; then t="timeout 3"; else t=""; fi
  if list=$($t docker ps -a --format '{{.State}}	{{.Status}}	{{.Names}}' 2>/dev/null); then
    summary=$(printf '%s\n' "$list" | awk -F'\t' -v R="$R" -v Y="$Y" -v N="$N" '
      NF < 3 { next }
      $1 == "running" { run++ }
      $2 ~ /unhealthy/ { bad++; names = names " " $3 }
      $1 == "restarting" { rs++; names = names " " $3 }
      $1 == "exited" && $2 !~ /^Exited \(0\)/ { err++ }
      END {
        s = (run + 0) " running"
        if (bad) s = s " · " R bad " unhealthy" N
        if (rs) s = s " · " Y rs " restarting" N
        if (err) s = s " · " err " stopped with an error"
        print s; print names }')
    row Docker "$(printf '%s\n' "$summary" | sed -n 1p)"
    names=$(printf '%s\n' "$summary" | sed -n 2p | awk '{ for (i=1;i<=NF && i<=4;i++) printf "%s%s", (i>1?", ":""), $i; if (NF>4) printf " and %d more", NF-4 }')
    [ -n "$names" ] && attention "${R}!${N} Containers need a look: $names   ${M}$(cmd "docker ps -a")${N}"
  fi
fi

# The Sashko app, on a Mac: is it here, and where to get it. The address changes to its App Store page
# once it is there.
if [ "$OS" = Darwin ]; then
  SASHKO_URL=${KIT_SASHKO_URL:-https://sashko.strtp.org}
  app=""
  for a in /Applications/Sashko.app "$HOME/Applications/Sashko.app"; do
    [ "$(defaults read "$a/Contents/Info" CFBundleIdentifier 2>/dev/null)" = org.strtp.sashko ] && app=$a && break
  done
  [ -n "$app" ] || app=$(mdfind "kMDItemCFBundleIdentifier == 'org.strtp.sashko'" 2>/dev/null | head -n 1)
  if [ -n "$app" ]; then
    version=$(defaults read "$app/Contents/Info" CFBundleShortVersionString 2>/dev/null)
    row Sashko "${G}installed${N}${version:+, version $version}   ${M}$(cmd "open -a Sashko")${N}"
  else
    # A link the terminal can open, where it knows how; the address shows either way.
    if [ -n "$N" ]; then link=$'\033]8;;'"$SASHKO_URL"$'\033\\'"$A$SASHKO_URL$N"$'\033]8;;\033\\'; else link=$SASHKO_URL; fi
    row Sashko "${R}not installed${N}   $link"
  fi
  printf '           %sa terminal app with Docker, Cloudflare, Tailscale and Dokploy support%s\n' "$M" "$N"
fi

# ---------------------------------------------------------------- what needs doing

# Updates: Ubuntu's own count where it keeps one, otherwise the kit's.
if [ -f /var/lib/update-notifier/updates-available ]; then
  read -r n s <<EOF
$(awk '/updates can be applied immediately/{n=$1} /standard security update/{s=$1} END{ print n+0, s+0 }' /var/lib/update-notifier/updates-available)
EOF
  how="sudo apt upgrade"
elif [ -s "$CACHE/updates" ] && ! updates_stale; then
  read -r n s how <"$CACHE/updates"
else
  n=checking
fi
case $n in
  checking) attention "${M}· Checking for updates; the count shows at the next login${N}" ;;
  nolists) ;;
  old) attention "${Y}!${N} Package lists are $s days old, so updates are unknown   ${M}$(cmd "sudo apt update")${N}" ;;
  0) attention "${G}✓${N} No updates waiting" ;;
  *)
    if [ "${s:-0}" -gt 0 ]; then
      attention "${Y}!${N} $n updates, ${R}$s for security${N}   ${M}$(cmd "$how")${N}"
    else
      attention "${Y}!${N} $n updates   ${M}$(cmd "$how")${N}"
    fi ;;
esac
if [ "$OS" = Darwin ] && [ "$(cat "$CACHE/macos" 2>/dev/null)" -gt 0 ] 2>/dev/null; then
  attention "${Y}!${N} macOS has an update   ${M}$(cmd "softwareupdate -l")${N}"
fi

if [ -r "$CACHE/omz" ] && read -r omz_state omz_head <"$CACHE/omz" && [ "$omz_state" = behind ] &&
  [ "$(git -C "$OMZ" rev-parse HEAD 2>/dev/null)" = "$omz_head" ]; then
  attention "${A}·${N} Oh My Zsh has an update   ${M}$(cmd "omz update")${N}"
fi
# The kit: GitHub has a newer one, or the copy was updated but not installed yet.
if [ -d "$SRC/.git" ] && kit_head=$(git -C "$SRC" rev-parse HEAD 2>/dev/null); then
  if { [ -r "$CACHE/kit" ] && read -r kit_state kit_checked <"$CACHE/kit" && [ "$kit_state" = behind ] &&
    [ "$kit_checked" = "$kit_head" ]; } || { [ -s "$STATE/commit" ] && [ "$(state commit "")" != "$kit_head" ]; }; then
    attention "${A}·${N} sashko-bash has an update   ${M}$(cmd "sashko update")${N}"
  fi
fi
if [ -f /var/run/reboot-required ]; then
  # "a new kernel and 2 more", or the first package's name
  what=$(awk '!seen[$1]++' /var/run/reboot-required.pkgs 2>/dev/null | awk '
    /^linux-(image|modules)/ { k = 1 } { n++; if (!first) first = $1 }
    END { if (!n) exit; w = k ? "a new kernel" : first; if (n > 1) w = w " and " n - 1 " more"; print w }')
  attention "${Y}!${N} Restart needed for ${what:-updates}, for $(ago "$(age /var/run/reboot-required)")   ${M}$(cmd "sudo reboot")${N}"
fi
if [ -s /var/lib/ubuntu-release-upgrader/release-upgrade-available ]; then
  rel=$(sed -n "s/^New release '\([^']*\)' available.*/\1/p" /var/lib/ubuntu-release-upgrader/release-upgrade-available | head -n 1)
  [ -n "$rel" ] && attention "${A}·${N} Ubuntu $rel is out   ${M}$(cmd "sudo do-release-upgrade")${N}"
fi
if [ -d /run/systemd/system ] && have systemctl; then
  failed=$(systemctl --failed --no-legend --plain 2>/dev/null | awk '{ if (NR<=3) printf "%s%s", (NR>1?", ":""), $1 } END{ if (NR>3) printf " and %d more", NR-3 }')
  if [ -n "$failed" ]; then
    attention "${R}!${N} Failed: $failed   ${M}$(cmd "systemctl --failed")${N}"
  fi
fi

echo
printf '%s' "$ATTN" | sed 's/^/  /'

# The last login, as this screen saw it.
if [ "${1:-}" = --login ]; then
  if [ -s "$CACHE/last-login" ]; then
    IFS='|' read -r when text from <"$CACHE/last-login"
    printf '  %sLast login %s%s, %s ago%s\n' "$M" "$text" "${from:+ from $from}" "$(ago $(($(date +%s) - when)))" "$N"
  fi
  mkdir -p "$CACHE" &&
    printf '%s|%s|%s\n' "$(date +%s)" "$(date '+%a %e %b %H:%M' | sed 's/  */ /g')" "${SSH_CONNECTION%% *}" >"$CACHE/last-login"
fi
printf '  %s%s%s %sall commands · %s%s%s %shides this screen%s\n' "$A" "$(cmd sashko)" "$N" "$M" "$A" "$(cmd "welcome off")" "$N" "$M" "$N"
echo

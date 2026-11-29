# Terminal presentation for Bash 3.2. Installation phases report completion here.
ui_enabled=0
ui_animate=0
ui_unicode=0
ui_columns=80
ui_width=80
ui_indent=0
ui_label=
ui_pid=
ui_done=0
ui_total=6
ui_palette=0
ui_accent=
ui_title=
ui_muted=
ui_good=
ui_bad=
ui_reset=

ui_init() {
    [[ $1 == plain ]] && return 0
    if [[ -t 1 && -t 2 ]]; then
        ui_enabled=1
        local size term=${TERM:-dumb}
        size=$(/bin/stty size <&2 2>/dev/null) || size=
        size=${COLUMNS:-${size##* }}
        if [[ $size =~ ^[1-9][0-9]{0,3}$ ]]; then ui_columns=$size; fi
        if [[ $term != dumb ]]; then
            ui_animate=1
            case "$(/usr/bin/locale charmap 2>/dev/null || :)" in
                UTF-8|UTF8) [[ ${SPATIAL_AUDIO_ASCII:-0} == 1 ]] || ui_unicode=1 ;;
            esac
            if [[ ! ${NO_COLOR+x} ]]; then
                ui_palette=8
                case "${COLORTERM:-}:$term:${TERM_PROGRAM:-}" in
                    truecolor:*|24bit:*|*:iTerm.app) ui_palette=24 ;;
                    *256color*) ui_palette=256 ;;
                esac
                ui_accent=$'\033[36m'
                ui_title=$'\033[1m'
                ui_muted=$'\033[90m'
                ui_good=$'\033[32m'
                ui_bad=$'\033[31m'
                ui_reset=$'\033[0m'
            fi
        fi
    elif [[ $1 == demo ]]; then
        ui_enabled=1
    fi
    (( ui_columns >= 80 )) || ui_width=$ui_columns
    ui_indent=$(((ui_columns - ui_width) / 2))
    return 0
}

ui_center() {
    local text=$1 width=$2 color=$3 padding=$ui_indent
    if (( ui_width > width )); then padding=$((padding + (ui_width - width) / 2)); fi
    printf '%*s%s%s%s\n' "$padding" '' "$color" "$text" "$ui_reset" >&2
}

ui_art_color() {
    local row=$1
    local palette=(99 99 105 105 111 111 111 117 117 81 81 81 75 75 45 45 51 51 51)
    case $ui_palette in
        24) printf '\033[38;2;%d;%d;%dm' "$((174 - 139 * row / 18))" "$((102 + 119 * row / 18))" "$((242 + 4 * row / 18))" ;;
        256) printf '\033[38;5;%sm' "${palette[row]}" ;;
        8) if (( row < 9 )); then printf '\033[35m'; else printf '\033[36m'; fi ;;
    esac
}

print_banner() {
    (( ui_enabled )) || return 0
    local line row=0 width=64
    printf '\n' >&2
    if (( ui_unicode && ui_width >= width )); then
        while IFS= read -r line; do
            ui_center "$line" "$width" "$(ui_art_color "$row")"
            row=$((row + 1))
        done <<'PLANET'
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠖⠃⠀⠀⠀⡁⠀⠀⠀⠀⠀⠐⠆⠀⠀⠀⠀⠀⠀⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡠⢔⡤⠊⠁
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠁⠀⠀⠀⠁⠀⠀⠘⠁⢀⠀⠀⠀⠀⢈⠓⠂⠠⡄⠀⠈⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣠⣶⠿⠞⠋⠁
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠒⠁⠀⠠⡚⠁⢀⣙⣀⣈⡩⠬⢁⠀⢑⠶⠤⡆⠤⡀⠀⠀⠀⠀⠀⠀⢀⠴⢲⣋⣽⣷⠟⠃
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠁⠀⢠⠀⠀⣶⠃⠗⣡⣶⣮⣿⡿⠿⠿⢿⣿⣷⣶⣤⣤⠤⠴⠦⠬⣤⣤⠄⣉⠉⠝⢲⣿⡷⠻⠂
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠀⠀⠀⠀⠁⡀⡸⠁⣰⣿⡿⠛⠋⣁⡀⠤⠤⢄⡀⠈⠛⢯⣿⣟⣾⣶⣶⣮⣭⣵⣾⣿⣟⠿⠉⢨⠖⠃
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⠀⢠⠳⡧⣻⡿⠋⢀⠒⠉⠀⠀⠀⠀⠀⠀⠉⠢⠀⠀⠙⠛⣻⣿⣿⣿⢿⣿⣿⠟⡱⠖⠊⠁
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠁⢠⣧⠓⣾⣿⠁⠀⠃⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠉⢦⣠⣾⣿⠿⣿⣿⣿⡿⣫⠏⠁
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡀⠀⠂⢃⣸⣿⠇⢠⠃⠀⠀⠀⠀⠀⠀⠀⢀⣠⣴⣿⠟⢿⠁⠸⡿⣿⣯⡶⠃
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠁⢘⡄⠘⣿⣿⠀⠸⡀⠀⠀⠀⠀⠀⢀⣀⣴⣾⣿⡿⡟⡋⠐⡇⠀⢸⣿⣿⠃⠀⠁
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢡⠘⢰⣿⡿⡆⠀⣇⠀⣀⣠⣤⣶⣿⢷⢟⠻⠀⠈⠀⠀⠀⡇⠀⣼⣿⣿⠂⠀⡀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⠔⢀⡴⢯⣾⠟⡏⢀⣠⣿⣿⣿⣟⢟⡋⠅⠘⠉⠀⠀⠀⠀⢀⠀⠁⢠⣿⣟⠃⠀⠁
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⠞⣻⣷⡿⢙⣩⣶⡿⠿⠛⠉⠑⢡⡁⠀⠀⠀⠀⠀⠀⢀⠔⠁⠀⣰⣿⣿⡟
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣡⣾⣥⣾⢫⡦⠾⠛⠙⠉⠀⠀⢀⣀⠀⠈⠙⠓⠦⠤⠤⠀⠘⠁⢀⡤⣾⡿⠏⠁
⠀⠀⠀⠀⠀⠀⠀⠀⠔⣴⣾⣿⣿⢟⢝⠢⠃⢀⣤⢴⣾⣮⣷⣶⢿⣶⡤⣐⡀⠀⣠⣤⢶⣪⣿⣿⡿⠟
⠀⠀⠀⠀⠀⠀⡀⣦⣾⡿⡛⠵⠺⢈⡠⠶⠿⠥⠥⡭⠉⠉⢱⡛⠻⠿⣿⣿⣿⣿⣿⠿⠿⠿⠟⠭⠛⠂
⠀⠀⠀⢀⢴⠕⣋⠝⠕⠐⠀⠔⠉⠀⠀⠀⠀⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠉⠁⠉⠁⠁⠁⠈⠀⠁
⢀⣠⠁⠈
PLANET
    elif (( ui_width >= 30 )); then
        ui_center '      .      *      .' 21 "$ui_accent"
        ui_center '         .-"""-.       *' 24 "$ui_accent"
        ui_center '     _.-(   o   )-._' 20 "$ui_accent"
        ui_center "    (____        ui_center -...-        ui_center ____)" 21 "$ui_accent"
        ui_center '        *       .' 17 "$ui_accent"
    fi
    if (( ui_width >= 71 )); then
        while IFS= read -r line; do
            ui_center "$line" 71 "$ui_title"
        done <<'TITLE'
 __  _   _  ___ ___  _         _       _  ___  _    ___     ___  __
|_  |_) |_|  |   |  |_| |     |_| | | | \  |  | |    |  |\|  |  |_  |
__| |   | |  |  _|_ | | |__   | | |_| |_/ _|_ |_|   _|_ | |  |  |__ |__
TITLE
    else
        ui_caption 'SPATIAL AUDIO INTEL' "$ui_title"
    fi
    printf '\n' >&2
    ui_caption 'Sound beyond architecture.' "$ui_accent"
    ui_caption 'by leonardonxt' "$ui_muted"
    ui_caption "Version $ui_version" "$ui_muted"
    printf '\n' >&2
}

ui_caption() {
    local text=$1 color=$2
    if (( ${#text} <= ui_width )); then
        ui_center "$text" "${#text}" "$color"
    else
        ui_line '' "$color" "$text"
    fi
}

# Wrap on word boundaries when possible, with a hard wrap for long paths.
ui_line() {
    local mark=$1 color=$2 text=$3 prefix=0 width=$ui_width
    if [[ -n $mark ]]; then
        if [[ $mark == '✓' || $mark == '✗' ]]; then prefix=2; else prefix=$((${#mark} + 1)); fi
    fi
    if (( width - prefix < 8 )); then mark=; prefix=0; fi
    if [[ -n $mark ]]; then
        printf '%*s%s%s%s ' "$ui_indent" '' "$color" "$mark" "$ui_reset" >&2
    else
        printf '%*s' "$ui_indent" '' >&2
    fi
    width=$((width - prefix))
    local chunk
    while (( ${#text} > width )); do
        chunk=${text:0:width}
        if [[ $chunk == *' '* && $chunk != ' '* ]]; then chunk=${chunk% *}; fi
        printf '%s\n%*s' "$chunk" "$((ui_indent + prefix))" '' >&2
        text=${text:${#chunk}}
        text=${text# }
    done
    printf '%s\n' "$text" >&2
}

ui_message() {
    if (( ui_enabled )); then ui_line '' '' "$1"; else printf '%s\n' "$1"; fi
}

ui_progress() {
    local done=$ui_done total=$ui_total width=$1 bar='' count
    count="$done/$total"
    if (( width < 8 )); then printf '%s' "${count:0:width}"; return 0; fi
    local fill=$((width * done / total)) i
    for ((i=0; i<width; i++)); do
        if (( i < fill )); then bar+='#'; else bar+=-; fi
    done
    printf '[%s] %s' "$bar" "$count"
}

ui_frame() {
    local frame=$1 meter= text=$ui_label room=$((ui_width - 5))
    if (( ui_width >= 38 )); then
        meter=$(ui_progress 10)
        room=$((room - ${#meter} - 2))
    fi
    if (( room < 1 )); then return 0; fi
    if [[ -n $meter ]]; then
        printf '\r%*s%s%s%s %-*s  %s' "$ui_indent" '' "$ui_accent" "$frame" "$ui_reset" "$room" "${text:0:room}" "$meter" >&2
    else
        printf '\r%*s%s%s%s %s' "$ui_indent" '' "$ui_accent" "$frame" "$ui_reset" "${text:0:room}" >&2
    fi
}

start_spinner() {
    (( ui_enabled )) || return 0
    ui_label=$1
    if (( ui_animate && ui_width >= 12 )); then
        local frames=('*...' '.*..' '..*.' '...*')
        if (( ui_unicode )); then frames=('✦···' '·✦··' '··✦·' '···✦'); fi
        ui_frame "${frames[0]}"
        (
            local i=1
            while :; do
                /bin/sleep 0.10
                ui_frame "${frames[i]}"
                i=$(((i + 1) % 4))
            done
        ) &
        ui_pid=$!
    fi
}

stop_spinner() {
    if [[ -n $ui_pid ]]; then
        kill "$ui_pid" 2>/dev/null || :
        wait "$ui_pid" 2>/dev/null || :
        ui_pid=
        printf '\r\033[K' >&2
    fi
}

print_success() {
    (( ui_enabled )) || return 0
    local mark='[OK]'
    if (( ui_unicode )); then mark='✓'; fi
    ui_line "$mark" "$ui_good" "$1"
}

print_error() {
    local mark='[X]'
    if (( ui_unicode )); then mark='✗'; fi
    ui_line "$mark" "$ui_bad" "$1"
}

finish_step() {
    [[ -n $ui_label ]] || return 0
    stop_spinner
    ui_done=$((ui_done + 1))
    print_success "$ui_label"
    ui_label=
}

ui_complete() {
    (( ui_enabled )) || return 0
    local width=24
    if (( ui_width < 32 )); then
        width=$((ui_width - 7))
        if (( width < 1 )); then width=1; fi
    fi
    # Shorter installer paths end at their actual number of completed steps.
    ui_total=$ui_done
    ui_message "$(ui_progress "$width")"
    print_success "$1"
}

ui_exit() {
    local status=$1
    if [[ -n $ui_label ]]; then
        stop_spinner
        if (( status )); then print_error "$ui_label"; fi
        ui_label=
    fi
}

run_demo() {
    local step
    print_banner
    ui_message 'Demo mode. No files will be changed.'
    for step in 'Checking environment and macOS' 'Checking permissions and writable paths' \
        'Checking the existing plist' 'Preparing the override and rollback backup' \
        'Validating the prepared plist and backup' 'Applying and validating the feature flag'; do
        start_spinner "$step"
        if (( ui_animate )); then /bin/sleep 0.55; fi
        finish_step
    done
    if (( ui_enabled )); then
        ui_complete 'Demo complete. Installation simulated successfully.'
        ui_message 'After a real installation, restart macOS to apply the override.'
    else
        printf '%s\n' 'Demo complete. Installation simulated successfully.'
    fi
}

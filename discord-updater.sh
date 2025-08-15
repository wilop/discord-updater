#!/bin/bash

#############################################################################################
# discord-updater.sh
#
# Updater for Discord client on Linux (tar.gz).
#
# Detects Discord installation path automatically.
# Updates `build_info.json` with the latest Discord version.
# Optionally launches Discord after updating.
# Adds/removes `SKIP_HOST_UPDATE` in Discord settings.
# Provides graphical and terminal prompts for confirmation.
# **Install mode:** Installs the updater script, a desktop launcher and a symlink in your user session (`--install`).
# **Uninstall mode:** Removes the updater script, symlink and launcher (`--uninstall`).


# Author: wilop
# License: MIT
#############################################################################################

# --- Initial configuration ---
SCRIPT_NAME="discord-updater.sh"
INSTALL_DIR="$HOME/.local/share/discord-updater"
DESKTOP_DIR="$HOME/.local/share/applications"
LAUNCHER_NAME="discord-updater.desktop"
ICON_PATH="/usr/share/pixmaps/discord.png" # Adjust if your system uses another path
SETTINGS_FILE="$HOME/.config/discord/settings.json"
BUILD_INFO_FILE="resources/build_info.json"
URL="https://discord.com/api/download?platform=linux&format=tar.gz"

TITLE="New Discord Update"
MESSAGE="Hey! A new Discord update just dropped. Do you want to install it (y/n)?"

# --- HELPER FICTIONS ---

# --- Print a error message and exit.
error_exit() {
    echo -e "\n[Error]: $1"
    exit "$2"
}

# --- Check if a command is installed ---
check_command() {
    command -v "$1" >/dev/null 2>&1 || error_exit "Required command '$1' is not installed." 127
}

# --- Check a given path ---
check_path(){
    if [[ -n "$1" ]] ; then
        if [[ -d $1 ]] ; then
            dpath="$1"
        else
            error_exit "PATH is not a valid directory." 1
        fi
    else
        return 1
    fi
}

# --- Show help info and usage ---
show_help(){
    echo "Udate the Discord client for Linux (tar.gz)."
    echo "Usage: discord-updater [OPTION]... [PATH]"
    echo "Options:"
    echo "  -h               Print this help."
    echo "  -u               Update 'build_info'."
    echo "  -e               Update 'build_info' and run Discord"
    echo "                   (show dialogs if a new version exists)."
    echo "  -S               Add 'SKIP_HOST_UPDATE'"
    echo "                   (disable Discord client updates)."
    echo "  -s               Remove 'SKIP_HOST_UPDATE'"
    echo "                   (enable Discord client updates again)."
    echo "  --install        Install updater script, desktop launcher"
    echo "                   and symlink for your session."
    echo "  --uninstall      Remove updater script, desktop launcher"
    echo "                   and symlink for your session."
    echo ""
    echo "If Discord installation path detection fails; use [PATH] argument."
    echo "Example: ./discord-updater.sh -u /usr/share/discord"
    echo "Online help: <https://github.com/wilop/discord-updater>"
    exit 0
}

# --- Add or remove 'SKIP_HOST_UPDATE' to or from settings file ---
skip_updates(){
    if [[ -e "$SETTINGS_FILE" ]]; then
        if [[ "$1" == "r" ]] ; then
            sed -i '/"SKIP_HOST_UPDATE": true,/d' "$SETTINGS_FILE"
            echo "'SKIP_HOST_UPDATE: true,' removed from:"
        else
            sed -i '/"SKIP_HOST_UPDATE": true,/d' "$SETTINGS_FILE"
            sed -i '2i\  "SKIP_HOST_UPDATE": true,' "$SETTINGS_FILE"
            echo "'SKIP_HOST_UPDATE: true,' added to:"
        fi
        echo "$SETTINGS_FILE"
    else
    error_exit "File not found ($SETTINGS_FILE)." 1
    fi
    exit 0
}

# -- Install scrip updater, desktop launcher and symlink ---
install_updater() {
    mkdir -p "$INSTALL_DIR"
    mkdir -p "$DESKTOP_DIR"

    # Copy the script to user directory
    cp "$0" "$INSTALL_DIR/$SCRIPT_NAME"
    chmod +x "$INSTALL_DIR/$SCRIPT_NAME"

    # Create the .desktop launcher
    cat > "$DESKTOP_DIR/$LAUNCHER_NAME" <<EOF
[Desktop Entry]
Type=Application
Name=Discord Updater
Comment=Update Discord client for Linux
Exec=$INSTALL_DIR/$SCRIPT_NAME -e $dpath
Icon=$ICON_PATH
Terminal=false
Categories=Network;
EOF

    echo "Installed:"
    echo "  - Script: $INSTALL_DIR/$SCRIPT_NAME"
    echo "  - Desktop launcher: $DESKTOP_DIR/$LAUNCHER_NAME"

    # Try to create symbolic link in /usr/bin (requires root)
    echo "Attempting to create symlink in /usr/bin (requires root)..."
    if sudo -k ln -srf "$INSTALL_DIR/$SCRIPT_NAME" /usr/bin/discord-updater; then
        echo "Symlink created: /usr/bin/discord-updater"
    else
        echo "Failed to create symlink. You may need to run:"
        echo "  sudo ln -sr $INSTALL_DIR/$SCRIPT_NAME /usr/bin/discord-updater"
    fi

    echo "You can run 'discord-updater' from anywhere, or find it in your application menu."
    exit 0
}

# -- Uninstall scrip updater, desktop launcher and symlink ---
uninstall_updater() {
    rm -f "$INSTALL_DIR/$SCRIPT_NAME"
    rm -f "$DESKTOP_DIR/$LAUNCHER_NAME"

    echo "Removed:"
    echo "  - Script: $INSTALL_DIR/$SCRIPT_NAME"
    echo "  - Desktop launcher: $DESKTOP_DIR/$LAUNCHER_NAME"

    # Remove symlink from /usr/bin
    if [ -L /usr/bin/discord-updater ]; then
        echo "Removing symlink in /usr/bin (requires root)..."
        if sudo -k rm /usr/bin/discord-updater; then
            echo "Removed:"
            echo "  - Symlink /usr/bin/discord-updater"
        else
            echo "Failed to remove symlink. You may need to run:"
            echo "  sudo rm /usr/bin/discord-updater"
        fi
    fi

    exit 0
}

# --- Get Discord installation path ---
get_discord_path(){
    if [[ -z "$dpath" ]]; then
        dlink=$(which discord 2>/dev/null)
        if [[ -L "$dlink" ]]; then
            dpath=$(dirname "$(readlink -f "$dlink")")
            if check_path "$dpath" ; then
                echo -e "Detected Discord installation path.......:\t$dpath"
                return 0
            fi
        fi
        error_exit "Discord installation path not found." 1
    fi
}

# --- Get current version ---
get_current_version(){
        if [[ -f "$dpath/$BUILD_INFO_FILE" ]]; then
            current_version=$(cat "$dpath/$BUILD_INFO_FILE" 2>/dev/null | grep -oP '[0-9]+\.[0-9]+\.[0-9]+')
            if [[ -n "$current_version" ]]; then
                echo -e "Detected current Discord version.........:\t$current_version"
                return 0
            fi
            error_exit "Current Discord version not found." 1
        fi
            error_exit "File not found ($dpath/$BUILD_INFO_FILE)." 1
}

# --- Get newest version ---
get_newest_version(){
        newest_version=$(curl -s "$URL" 2>/dev/null | grep -oP '[0-9]+\.[0-9]+\.[0-9]+' | head -n1)
        if [[ -n "$newest_version" ]]; then
            echo -e "Detected newest Discord version..........:\t$newest_version"
            return 0
        fi
        error_exit "Newest Discord version not found." 1
}

# --- Display a question dialog (yes/no)
# for different graphic environments or terminal ---
show_msg(){
    local title="$1"
    local message="$2"
    local height=10
    local width=50

    if [[ $graphics -eq 0 ]] ; then
        if command -v kdialog >/dev/null && [[ -x "$(which kdialog)" ]]; then
            kdialog --title "$title" --yesno "$message"
            return $?
        fi
        if command -v zenity >/dev/null && [[ -x "$(which zenity)" ]]; then
            zenity --question --title "$title" --text "$message"
            return $?
        fi
    fi

    echo -e "\n$title"
    read -en 1 -p "$message" res
    res=$(echo "$res" | tr '[:upper:]' '[:lower:]')
    if [[ "$res" ==  "y" ]]; then
        return 0
    else
        return 1
    fi
}

# --- Show a dialog and run a command as root
# for different graphic environments or terminal ---
run_as_root(){
    local command_="$*"
    if [[ $graphics -eq 0 ]] ; then
        if command -v kdesu >/dev/null && [[ -x "$(which kdesu)" ]]; then
            kdesu -n -c "$command_"
            return $?
        fi
        if command -v pkexec >/dev/null && [[ -x "$(which pkexec)" ]]; then
            pkexec --keep-cwd $command_
            return $?
        fi
    fi
    echo "Attempting to update build_info (requires root)..."
    sudo -k $command_
    return $?
}

# -- Update build_info ---
# Compares the current and the newest versions.
# Show a message to user if a newest version is available.
# Stop Discord, update the build_info and run Discord again.
update_build_info(){
    get_discord_path
    get_current_version
    get_newest_version
    local newest_=$(echo "$newest_version" | tr -d [:punct:])
    local current_=$(echo "$current_version" | tr -d [:punct:])

    if [[ $((10#$newest_)) -gt $((10#$current_)) ]]; then

        if show_msg "$TITLE" "$MESSAGE" ; then
            killall Discord 2>/dev/null
            cmd="sed -i s/${current_version}/${newest_version}/ $dpath/$BUILD_INFO_FILE"

            if run_as_root $cmd ; then
                echo "Discord build_info updated to version: $newest_version"
                return 0
            else
                error_exit "Could not update build_info.json" 1
            fi
        fi
    fi
    echo "Anything to do here!!!"
    return 0
}

# --- Run Discord if needed ---
update_run_discord(){
    graphics=0
    update_build_info
    if check_path "$dpath" ; then
        exec $dpath/Discord >& /dev/null &
    else
        exec discord >& /dev/null &
    fi
   # exit 0
}

# --- Check essential commands ---
for cmd in cat sed tr sudo curl grep dirname readlink killall; do
    check_command "$cmd"
done

dpath=""
graphics=1
current_version=""
newest_version=""

# --- Option processing ---
check_path "$2"
case "$1" in
    "-h") show_help ;;
    "-u") update_build_info ;;
    "-e") update_run_discord ;;
    "-S") skip_updates ;;
    "-s") skip_updates "r" ;;
    "--install") install_updater ;;
    "--uninstall") uninstall_updater ;;
    *) show_help ;;
esac

# End of script

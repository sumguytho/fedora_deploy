#!/bin/bash

# downloads an archive / package / repository and saves
# it to $TMP_DIR for later use
assert_cached(){
	basenm=`basename $1`
	if [ -e $TMP_DIR/$basenm ]; then
		return
	fi
	# https://stackoverflow.com/questions/965053/extract-filename-and-extension-in-bash
	# empty extension defaults to git
	ext=$([[ "$basenm" = *.* ]] && echo ".${basenm##*.}" || echo '.git')
	if echo "$1" | grep :// >/dev/null; then
		if [ $ext = ".git" ]; then
			git clone $1 $TMP_DIR/$basenm/
			return
		fi
		wget $1 -P $TMP_DIR/
	else
		cp $1 $TMP_DIR/
	fi
	mkdir $TMP_DIR/tmp_arch
	case $ext in
		.tar)
		tar -xf $TMP_DIR/$basenm -C $TMP_DIR/tmp_arch/
		;;
		.gz)
		tar -zxf $TMP_DIR/$basenm -C $TMP_DIR/tmp_arch/
		;;
		.zip)
		unzip $TMP_DIR/$basenm -d $TMP_DIR/tmp_arch/ >/dev/null
		;;
		*)
		rmdir $TMP_DIR/tmp_arch
		return
		;;
	esac
	rm $TMP_DIR/$basenm
	mv $TMP_DIR/tmp_arch $TMP_DIR/$basenm
}

# creates a backup of specified file
conf_backup(){
	[ ! -e $1 ] && return
	num=0
	while : ; do
		baknm="${1}_${num}.bak"
		[ ! -e $baknm ] && break
		(( ++num ))
	done
	cp $1 $baknm
}

# https://superuser.com/questions/1111219/can-i-get-all-functions-in-a-script-file-using-bash
list_funcs(){
	echo "Available functions:"
	for func in `declare -F | cut -d ' ' -f3`; do
		echo "  $func"
	done
}

repos(){
	# double commander is available on apt without extra steps
	# tor browser is available without extra steps
	succ_echo "adding telegram repository..."
	sudo add-apt-repository ppa:atareao/telegram -y

	succ_echo "adding vs-codium repository..."
	wget -qO - https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/raw/master/pub.gpg \
    	| gpg --dearmor \
    	| sudo dd of=/usr/share/keyrings/vscodium-archive-keyring.gpg
	echo 'deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/vscodium-archive-keyring.gpg] https://download.vscodium.com/debs vscodium main' \
    	| sudo tee /etc/apt/sources.list.d/vscodium.list
	
	succ_echo "adding xtradeb repository..."
	sudo add-apt-repository ppa:xtradeb/apps -y

	sudo apt update -y
}

debloat_ubuntu() {
	disable_unattended_upgrades
	disable_ubuntu_telemetry
	remove_snaps
}

disable_unattended_upgrades() {
	succ_echo "disabling unattended upgrades..."
	sudo apt remove -y unattended-upgrades
	sudo apt-mark hold unattended-upgrades
}

# snaps are bad
remove_snaps() {
	succ_echo "removing snaps..."
	clear_error_handlers
	i=0
	wc_prev=0
	while true; do
		list=$(LANG=C snap list)
		wc_cur=$(echo "$list" | wc -l)
		if [ "$wc_prev" = "$wc_cur" ]; then
			succ_echo "nothing has been removed since previous attempt..."
			break
		fi
		wc_prev=$wc_cur
		succ_echo -e "\t attempt $i at removing snaps..."
		echo "$list" | while read snapname ver rev trk pub notes; do
			if [ "$ver" = "Version" ] || [ "$ver" = "" ] || [ "$ver" = "snaps" ]; then continue; fi
			sudo snap remove "$snapname"
		done
		((++i))
	done
	setup_error_handlers
	succ_echo "removing snapd..."
	# it seems it tries to also downgrade firefox at the same time (snap stub to normal deb)
	sudo apt autoremove -y --purge --allow-downgrades snapd gnome-software-plugin-snap
	# may have to reinstall ubuntu store with sudo apt install gnome-software
	sudo apt-mark hold snapd
	succ_echo "removing leftover snap directories..."
	rm -rf ~/snap
	sudo rm -rf /snap
	sudo rm -rf /var/snap
	sudo rm -rf /var/lib/snapd
}

# https://gist.github.com/CodeSigils/974abb61becf435c857b55e925f12780
disable_ubuntu_telemetry() {
	tag="# disable-telemetry"
	if ! has_tag /etc/hosts "$tag"; then
		succ_echo "rerouting telemetry requests..."
		echo $tag | sudo tee -a /etc/hosts
		echo 127.0.0.1 www.metrics.ubuntu.com | sudo tee -a /etc/hosts
		echo 127.0.0.1 metrics.ubuntu.com | sudo tee -a /etc/hosts
		echo 127.0.0.1 www.popcon.ubuntu.com | sudo tee -a /etc/hosts
		echo 127.0.0.1 popcon.ubuntu.com | sudo tee -a /etc/hosts
	fi
}

main_packages(){
	succ_echo "installing main apps..."
	# batcat is just bat in package list
	# qdbusviewer comes from qttools5-dev-tools
	# fastfetch isn't available in apt, hyfetch is

	# TODO:
	# no gperftools, python3-tools in ubuntu
	# how to install kvm and virtual manager
	MAIN_PACKAGES="\
inotify-tools xmlstarlet xterm tmux lynx bat \
toilet cmatrix sl vim-common neovim \
firefox chromium steam gimp krita \
vlc kate hyfetch openjdk-17-jdk \
openjdk-11-jdk openjdk-21-jdk \
ddd graphviz filelight \
python3-pip pipx npm \
qtcreator fish inxi cpu-x sqlitebrowser \
okteta rubygems strace keepassxc \
audacity clementine ffmpegthumbnailer \
valgrind hotspot \
kchmviewer xdotool xautomation obs-studio \
device-tree-compiler u-boot-tools \
tldr sshpass nnn \
linux-tools-common linux-tools-generic \
tor obfs4proxy \
rar unrar autokey-qt \
qttools5-dev-tools iperf3 wireshark yt-dlp \
"
	# possibly requires additional repos depending on distro
	REPO_PACKAGES="\
telegram codium doublecmd-qt torbrowser-launcher \
"
	# TODO: figure out discord

	succ_echo "installing main packages..."
	sudo DEBIAN_FRONTEND=noninteractive apt install $MAIN_PACKAGES -y

	succ_echo "installing packages behind thirdparty repos..."
	sudo DEBIAN_FRONTEND=noninteractive apt install $REPO_PACKAGES -y

	succ_echo "installing npm packages..."
	sudo npm install -g http-proxy-to-socks

	succ_echo "installing virtualenv..."
	sudo apt install -y python3-virtualenv

	succ_echo "installing tmuxinator ruby gem..."
	sudo gem install tmuxinator
}

# upgrades all system packages and repositories
full_upgrade() {
	sudo apt update -y
	sudo apt upgrade -y
}

layouts(){
	succ_echo "adding keyboard layouts..."
	kwriteconfig5 --file kxkbrc --group Layout --key Use --type bool 1
	kwriteconfig5 --file kxkbrc --group Layout --key ResetOldOptions --type bool 1
	kwriteconfig5 --file kxkbrc --group Layout --key DisplayNames 'ENG,RUS'
	kwriteconfig5 --file kxkbrc --group Layout --key VariantList ','
	kwriteconfig5 --file kxkbrc --group Layout --key LayoutList 'us,ru'
	kwriteconfig5 --file kxkbrc --group Layout --key Options 'grp:lalt_lshift_toggle'
}

change_wallpaper(){
	wallpaper_target_dir="$SYSTEM_PICS_PATH"
	succ_echo "changing wallpaper..."
	mkdir -p "$HOME/Pictures/wallpapers/"
	i=0
	wallpapers_array_json_string=""
	for f in "${WALLPAPER_ARRAY[@]}"; do
		wallpaper_basename=$(basename "$f")
		wallpaper_target_path="$wallpaper_target_dir/$wallpaper_basename"
		sudo cp "$f" "$wallpaper_target_path"
		sudo chmod 777 "$wallpaper_target_path"
		wallpaper_home_path="$HOME/Pictures/wallpapers/$wallpaper_basename"
		ln -sf "$wallpaper_target_path" "$wallpaper_home_path"
		if [ $i = 0 ]; then
			wallpapers_array_json_string="'$wallpaper_home_path'"
		else
			wallpapers_array_json_string="$wallpapers_array_json_string, '$wallpaper_home_path'"
		fi
		((++i))
	done
	wallpapers_array_json_string=$(echo "\[$wallpapers_array_json_string\]" | sed "s|'|\"|g")
	script_contents=$(cat wallpaper-script.js | sed "s|@WALLPAPER_ARRAY@|$wallpapers_array_json_string|g")
	$QDBUS_BIN org.kde.plasmashell /PlasmaShell evaluateScript "$script_contents"
}

kickoff_to_kicker(){
	succ_echo "replacing kickoff widget with kicker..."
	$QDBUS_BIN org.kde.plasmashell /PlasmaShell evaluateScript "$(<kicker-script.js)"
}

splash_theme(){
	succ_echo "installing splash theme..."
	assert_cached $SPLASH_THEME_GZ
	SPLASH_BASE_GZ=$(basename $SPLASH_THEME_GZ)
	SPLASH_BASE=$(ls $TMP_DIR/$SPLASH_BASE_GZ)
	if [ -e ~/.local/share/plasma/look-and-feel/$SPLASH_BASE ]; then
		succ_echo "splash theme is already installed, skipping..."
	fi

	mkdir -p ~/.local/share/plasma/look-and-feel/
	cp -r $TMP_DIR/$SPLASH_BASE_GZ/$SPLASH_BASE ~/.local/share/plasma/look-and-feel/
	kwriteconfig5 --file ksplashrc --group KSplash --key Theme "${SPLASH_BASE}"
}

# https://fedoraproject.org/wiki/GRUB_2
grub_theme(){
	succ_echo 'installing grub theme...'
	assert_cached $GRUB_THEME_REPO
	pushd $PWD
	grub_dir_name=$(basename $GRUB_THEME_REPO)
	cd $TMP_DIR/$grub_dir_name/Sleek\ theme-dark
	echo -e "\nn\n" | sudo ./install.sh
	popd
}

sddm_bg(){
	succ_echo "setting sddm background..."
	sudo cp $LOCK_SCREEN_PIC $LOCK_SCREEN_PIC_TARGET_PATH
	sudo chmod 777 $LOCK_SCREEN_PIC_TARGET_PATH
	rm -f ~/Pictures/wallpapers/$LOCK_SCREEN_PIC_NAME
	ln -sf $LOCK_SCREEN_PIC_TARGET_PATH ~/Pictures/wallpapers/
	sudo sed -i "s/^background=.*/background=$LOCK_SCREEN_PIC_TARGET_PATH_ESCAPED/g" /usr/share/sddm/themes/breeze/theme.conf
	succ_echo "changing sddm theme to breeze..."
	sudo touch /etc/sddm.conf.d/kde_settings.conf
	sudo sudo kwriteconfig5 --file /etc/sddm.conf.d/kde_settings.conf --group Theme --key Current "breeze"
}

sddm_cursor(){
	succ_echo "changing sddm cursor pack..."
	sudo kwriteconfig5 --file /etc/sddm.conf --group Theme --key CursorTheme "Breeze_Snow"
}

sddm_tm_fmt(){
	succ_echo "changing sddm time format to also show seconds..."
	sudo sed -i "s/Qt.formatTime(timeSource.data\[\"Local\"\]\[\"DateTime\"\])/Qt.formatTime(timeSource.data\[\"Local\"\]\[\"DateTime\"\], \"hh:mm:ss\")/g" /usr/share/sddm/themes/breeze/components/Clock.qml
}

sddm_tweaks(){
	sddm_bg
	sddm_cursor
	sddm_tm_fmt
}

lock_bg(){
	succ_echo "changing lock screen background..."
	kwriteconfig5 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "$LOCK_SCREEN_PIC_TARGET_PATH"
}

konsole_theme(){
	succ_echo "adding konsole theme..."
	mkdir -p ~/.local/share/konsole
	cp $KONSOLE_THEME ~/.local/share/konsole/
	cp $KONSOLE_PROFILE ~/.local/share/konsole/
	kwriteconfig5 --file konsolerc --group 'Desktop Entry' --key DefaultProfile "$(basename $KONSOLE_PROFILE)"
}

konsole_tweaks(){
	konsole_theme
	# in kubuntu no toolbars are shown by default
}

clock_tweak(){
	succ_echo "changing digital clock datetime format..."
	$QDBUS_BIN org.kde.plasmashell /PlasmaShell evaluateScript "$(cat date-format-script.js)"
}

locale_tweak(){
	succ_echo "changing measurements and date locale and format..."
	kwriteconfig5 --file plasma-localerc --group 'Formats' --key LC_MEASUREMENT 'C'
	kwriteconfig5 --file plasma-localerc --group 'Formats' --key LC_TIME 'C'
}

cursor_tweak(){
	succ_echo "changing cursor pack..."
	plasma-apply-cursortheme Breeze_Snow
}

gtk_theme_tweak(){
	succ_echo "changing gtk theme..."
	$QDBUS_BIN org.kde.GtkConfig /GtkConfig setGtkTheme 'Breeze'
}

showdesktop_tweak(){
	succ_echo "changing show desktop to minimize..."
	$QDBUS_BIN org.kde.plasmashell /PlasmaShell evaluateScript "$(cat minimize-scipt.js)"
}

panel_reorder_tweak(){
	succ_echo "changing panel applets order..."
	$QDBUS_BIN org.kde.plasmashell /PlasmaShell evaluateScript "$(cat reorder-script.js)"
}

preview_delay_tweak(){
	succ_echo "changing tooltip delay..."
	# I guess that's the closest I can get to tooltip on click
	kwriteconfig5 --file ~/.config/plasmarc --group PlasmaToolTips --key Delay 250
}

user_avatar_tweak(){
	succ_echo "changing user profile picture..."
	sudo mkdir -p /var/lib/AccountsService/icons/
	sudo cp $PROFILE_PIC /var/lib/AccountsService/icons/$USER
	sudo chmod 644 /var/lib/AccountsService/icons/$USER
}

kdewallet_tweak(){
	succ_echo "disabling kdewallet subsystem..."

	kwriteconfig5 --file kwalletrc --group Wallet --key Enabled --type bool 0
	kwriteconfig5 --file kwalletrc --group Wallet --key "Launch Manager" --type bool 0
	kwriteconfig5 --file kwalletrc --group Wallet --key "Leave Manager Open" --type bool 0
	kwriteconfig5 --file kwalletrc --group Wallet --key "Prompt on Open" --type bool 0
	kwriteconfig5 --file kwalletrc --group Wallet --key "First Use" --type bool 0
}

shell_prompt_format(){
	targ_file="$HOME/.bashrc.d/ps1"
	mkdir -p $(dirname $targ_file)
	if [ ! -e "$targ_file" ]; then
		succ_echo "changing shell prompt format..."
		TextReset="\e[0m"
		Gray="\e[00;37m"
		BoldCyan="\e[01;36m"
		White="\e[01;37m"
		BoldBlue="\e[01;34m"
		BoldGreen="\e[01;32m"
		PS1="\n\[${BoldGreen}\]\u\[${TextReset}\]\[${Gray}\]@\[${TextReset}\]\[${BoldBlue}\]\h\[${TextReset}\]\[${Gray}\] \t \[${TextReset}\]\[${BoldCyan}\]\w\[${TextReset}\]\[${White}\] \[${TextReset}\]\n$ "
		echo "export PS1=\"$PS1\"" > $targ_file
		chmod +x $targ_file
	fi
}

screensaving_tweaks(){
	succ_echo "changing screensaving and screen locking behaviour..."
	# disable autolock when sleeping and on timeout
	kwriteconfig5 --file kscreenlockerrc --group Daemon --key Autolock --type bool 0
	kwriteconfig5 --file kscreenlockerrc --group Daemon --key LockOnResume --type bool 0
	# shutdown on powerbtn press
	kwriteconfig5 --file powermanagementprofilesrc --group AC --group HandleButtonEvents --key powerButtonAction "8"
	# dim screen after 10 mins
	kwriteconfig5 --file powermanagementprofilesrc --group AC --group DPMSControl --key idleTime "600"
	# would you look at that, it's in seconds now
	# suspend session after 3 hours
	kwriteconfig5 --file powermanagementprofilesrc --group AC --group SuspendSession --key idleTime "10800000"
	kwriteconfig5 --file powermanagementprofilesrc --group AC --group SuspendSession --key suspendThenHibernate --type bool 0
	kwriteconfig5 --file powermanagementprofilesrc --group AC --group SuspendSession --key suspendType "1"
}

session_tweaks(){
	succ_echo "changing session to start empty..."
	kwriteconfig5 --file ksmserverrc --group General --key loginMode "emptySession"
	succ_echo "disabling logout confirmations..."
	kwriteconfig5 --file ksmserverrc --group General --key confirmLogout --type bool 0
}

visual(){
	layouts
	locale_tweak
	change_wallpaper
	clock_tweak
	kickoff_to_kicker
	showdesktop_tweak
	panel_reorder_tweak
	gtk_theme_tweak
	sddm_tweaks
	splash_theme
	grub_theme
	screensaving_tweaks
	lock_bg
	cursor_tweak
	konsole_tweaks
	preview_delay_tweak
	user_avatar_tweak
	session_tweaks
}

rar_unrar(){
	succ_echo "installing rar..."
	if which rar >/dev/null 2>&1; then
		succ_echo "rar is already installed, skipping..."
		return
	fi
	assert_cached $RAR_GZ
	RAR_B=$(basename $RAR_GZ)
	subdir=`ls $TMP_DIR/$RAR_B`
	
	pushd $PWD
	cd $TMP_DIR/$RAR_B/$subdir
	sudo make install
	popd
}

# https://github.com/autokey/autokey
autokey(){
	succ_echo "Installing autokey..."
	# http://stackoverflow.com/questions/61285415/ddg#62510708
	sudo apt install build-essential libdbus-glib-1-dev libgirepository1.0-dev
	if pipx list | grep autokey >/dev/null; then
		succ_echo "autokey is already installed, skipping..."
		return
	fi
	pipx install autokey
	pipx inject autokey qscintilla pyqt5
	pipx inject autokey dbus-python pyasyncore
	sudo apt install wmctrl -y
}

ghidra(){
	succ_echo "installing ghidra..."
	assert_cached $GHIDRA_ZIP
	GHIDRA_ZIP_BASENAME=$(basename $GHIDRA_ZIP)
	GHIDRA_BASENAME=$(ls $TMP_DIR/$GHIDRA_ZIP_BASENAME)
	LEN=$(expr length $GHIDRA_ZIP_BASENAME)
	# timestamp + extension
	CULL_SZ=13
	NEWLEN=$(expr $LEN - 13)
	GHIDRA_BASENAME=$(expr substr $GHIDRA_BASENAME 1 $NEWLEN)
	if [ -e ~/Apps/$GHIDRA_BASENAME ]; then
		succ_echo "ghidra is already installed, skipping..."
		return
	fi
	export GHIDRA_PATH=$HOME/Apps/$GHIDRA_BASENAME
	mkdir -p ~/.local/share/applications
	cat $GHIDRA_TEMPL | envsubst > ~/.local/share/applications/$(basename $GHIDRA_TEMPL)
	cp -r $TMP_DIR/$GHIDRA_ZIP_BASENAME/$GHIDRA_BASENAME ~/Apps/
}

umlet(){
	succ_echo "installing umlet..."
	assert_cached $UMLET_ZIP
	UMLET_ZIP_BASE=$(basename $UMLET_ZIP)
	UMLET_BASE=$(ls $TMP_DIR/$UMLET_ZIP_BASE)
	if [ -e ~/Apps/$UMLET_BASE ]; then
		succ_echo "umlet is already installed, skipping..."
		return
	fi
	cp -r $TMP_DIR/$UMLET_ZIP_BASE/$UMLET_BASE ~/Apps/
	
	EXECP=$(echo $HOME/Apps/$UMLET_BASE/umlet.sh | sed 's|/|\\/|g')
	sed -i "s/^Exec=.*/Exec=$EXECP/g" $HOME/Apps/$UMLET_BASE/umlet.desktop
	
	IMGP=$(echo $HOME/Apps/$UMLET_BASE/img/umlet_logo.png | sed 's|/|\\/|g')
	sed -i "s/^Icon=.*/Icon=$IMGP/g" $HOME/Apps/$UMLET_BASE/umlet.desktop
	
	mkdir -p ~/.local/share/applications
	cp ~/Apps/$UMLET_BASE/umlet.desktop ~/.local/share/applications/
	chmod +x ~/Apps/$UMLET_BASE/umlet.sh
}

eclipse_jdt(){
	succ_echo "installing eclipse..."
	assert_cached $ECLIPSE_GZ
	ECLIPSE_GZ_BASE=$(basename $ECLIPSE_GZ)
	ECLIPSE_BASE=$(ls $TMP_DIR/$ECLIPSE_GZ_BASE)
	if [ -e ~/Apps/$ECLIPSE_BASE ]; then
		succ_echo "eclipse jdt is already installed, skipping..."
		return
	fi
	cp -r $TMP_DIR/$ECLIPSE_GZ_BASE/$ECLIPSE_BASE ~/Apps/
	
	export ECLIPSE_EXEC=$HOME/Apps/$ECLIPSE_BASE/eclipse
	export ECLIPSE_ICON=$HOME/Apps/$ECLIPSE_BASE/icon.xpm
	chmod +x $ECLIPSE_EXEC
	mkdir -p ~/.local/share/applications
	cat $ECLIPSE_TEMPL | envsubst > ~/.local/share/applications/$(basename $ECLIPSE_TEMPL)
}

# stuff that can't just be installed using package manager
app_packages(){
	mkdir -p ~/Apps
	# rar and unrar are in apt # rar_unrar
	# autokey in in apt for ubuntu # autokey
	ghidra
	umlet
	eclipse_jdt
}

brief_launch(){
	# no idea how long it would take an app to initialize
	# using sysvinit approach
	BRIEF_SLEEP=10
	$@ &
	BRIEF_PID=$!
	sleep ${BRIEF_SLEEP}s
	# firefox gives errors when finalized with SIGTERM
	# TODO: a better workaround
	clear_error_handlers
	kill $BRIEF_PID > /dev/null
	wait $BRIEF_PID
	setup_error_handlers
}

# might be unfinished
file_associations_tweak(){
	succ_echo "replacing mimeapps..."
	conf_backup ~/.config/mimeapps.list
	cp $DEFAULT_APPS ~/.config/
	succ_echo "updating system cache..."
	kbuildsycoca5
	# otherwise preferred://browser is undefined until manually selected in default applications
	xdg-settings set default-web-browser firefox.desktop
}

icontasks_tweak(){
	succ_echo "changing pinned apps in taskbar..."
	$QDBUS_BIN org.kde.plasmashell /PlasmaShell evaluateScript "$(<icontasks-script.js)"
}

screen_edge_tweaks() {
	succ_echo "disabling screen edge actions..."
	# should be unset but setting to empty seems to do the trick
	kwriteconfig5 --file kwinrc --group ElectricBorders --key TopLeft ''
	succ_echo "disabling screen edge barrier..."
	kwriteconfig5 --file kwinrc --group EdgeBarrier --key CornerBarrier --type bool 0
	kwriteconfig5 --file kwinrc --group EdgeBarrier --key EdgeBarrier --type int 0
}

postinstall_cleanup(){
	UNNECESSARY_ARR=(\
		applications:org.kde.dolphin.desktop \
		applications:org.kde.konsole.desktop \
		applications:org.kde.kontact.desktop \
		preferred://browser \
		applications:org.kde.kate.desktop \
		org.kde.kwrite.desktop \
	)
	succ_echo "unlinking unnecessary resources from favourites:"
	for res in ${UNNECESSARY_ARR[*]}
	do
		succ_echo -e "\t $res"
		$QDBUS_BIN org.kde.ActivityManager /ActivityManager/Resources/Linking UnlinkResourceFromActivity \
			"org.kde.plasma.favorites.applications" "$res" ":any"
	done
	succ_echo "adding system monitor to favorites..."
	$QDBUS_BIN org.kde.ActivityManager /ActivityManager/Resources/Linking LinkResourceToActivity \
		"org.kde.plasma.favorites.applications" "applications:org.kde.plasma-systemmonitor" ":any"
	succ_echo "removing gambas3 desktop file..."
	sudo rm -f /usr/share/applications/gambas3.desktop
	succ_echo "removing autokey-gtk desktop file..."
	sudo rm -f ~/.local/share/applications/autokey-gtk.desktop
}

autologin_tweak(){
	succ_echo "enabling autologin for user..."
	sudo touch /etc/sddm.conf.d/kde_settings.conf
	sudo kwriteconfig5 --file /etc/sddm.conf.d/kde_settings.conf --group Autologin --key Relogin "false"
	sudo kwriteconfig5 --file /etc/sddm.conf.d/kde_settings.conf --group Autologin --key Session "plasma"
	sudo kwriteconfig5 --file /etc/sddm.conf.d/kde_settings.conf --group Autologin --key User "$USER"
}

# enable configuration fragments for bash
bash_confs() {
	if ! has_tag ~/.bashrc has-bashrcd; then
		cat >> ~/.bashrc << EOF
# has-bashrcd
if [ -d ~/.bashrc.d ]; then
    for rc in ~/.bashrc.d/*; do
        if [ -f "\$rc" ]; then
            . "\$rc"
        fi
    done
fi
unset rc
EOF
	fi
}

doublecmd_confs(){
	succ_echo 'changing doublecmd configs...'
	DCMD_CONF=$HOME/.config/doublecmd/doublecmd.xml
	while ! ls $DCMD_CONF &>/dev/null; do
		succ_echo "doublecmd didn't yet generate config file, launching it..."
		brief_launch doublecmd
	done
	if ! has_tag "$DCMD_CONF" "konsole"; then
		succ_echo "updating $DCMD_CONF..."
		conf_backup $DCMD_CONF
		xmlstarlet ed --inplace \
			-u '/doublecmd/Behaviours/ShowSystemFiles' -v 'True' \
			-u '/doublecmd/Behaviours/DateTimeFormat' -v 'dd/mm/yyyy hh:nn:ss' \
			-u '/doublecmd/Behaviours/JustRunTerminal' -v 'konsole' $DCMD_CONF
	fi
		
	SUBNODE="/doublecmd/Hotkeys/Form[@Name='Main']"
	DCMD_SCF=$HOME/.config/doublecmd/shortcuts.scf
	if ! has_tag "$DCMD_SCF" "cm_PanelsSplitterPerPos"; then
		succ_echo "updating $DCMD_SCF..."
		# https://stackoverflow.com/questions/11618715/xmlstarlet-to-insert-tags
		# https://stackoverflow.com/questions/5954168/how-to-insert-a-new-element-under-another-with-xmlstarlet
		conf_backup $DCMD_SCF
		xmlstarlet ed -L -s $SUBNODE -t elem -n HotkeyTMP -v "" \
			-s //HotkeyTMP -t elem -n 'Shortcut' -v 'Ctrl+Shift+1' \
			-s //HotkeyTMP -t elem -n 'Command' -v 'cm_PanelsSplitterPerPos' \
			-s //HotkeyTMP -t elem -n 'Param' -v 'splitpct=100' \
			-r //HotkeyTMP -v Hotkey $DCMD_SCF
			
		xmlstarlet ed -L -s $SUBNODE -t elem -n HotkeyTMP -v "" \
			-s //HotkeyTMP -t elem -n 'Shortcut' -v 'Ctrl+Shift+2' \
			-s //HotkeyTMP -t elem -n 'Command' -v 'cm_PanelsSplitterPerPos' \
			-s //HotkeyTMP -t elem -n 'Param' -v 'splitpct=50' \
			-r //HotkeyTMP -v Hotkey $DCMD_SCF
			
		xmlstarlet ed -L -s $SUBNODE -t elem -n HotkeyTMP -v "" \
			-s //HotkeyTMP -t elem -n 'Shortcut' -v 'Ctrl+Shift+3' \
			-s //HotkeyTMP -t elem -n 'Command' -v 'cm_PanelsSplitterPerPos' \
			-s //HotkeyTMP -t elem -n 'Param' -v 'splitpct=0' \
			-r //HotkeyTMP -v Hotkey $DCMD_SCF
	fi
}

# https://vscodium.com/#install
codium_confs(){
	succ_echo "installing vs-codium extensions..."
	codium --install-extension ms-vscode.hexeditor
	codium --install-extension llvm-vs-code-extensions.vscode-clangd
	codium --install-extension ms-python.python
	codium --install-extension yocto-project.yocto-bitbake

	succ_echo "changing vs-codium user settings..."
	CODIUM_CONF=~/.config/VSCodium/User/settings.json
	mkdir -p `dirname $CODIUM_CONF`
	conf_backup $CODIUM_CONF
	cp $CODIUM_SETTINGS $CODIUM_CONF
}

desktop_icons() {
	# doublecmd doesn't have trash link, nor is it possible
	# to add said link with little effort
	succ_echo "populating desktop with links..."
	cp -n $TRASH_DESKTOP ~/Desktop/
	rm -f ~/Desktop/{$USER,root}
	ln -sf $HOME ~/Desktop/$USER
	ln -sf / ~/Desktop/root
	ATTEMPTS=5
	DESKTOP_ID=$($QDBUS_BIN org.kde.plasmashell /PlasmaShell evaluateScript "print(desktops()[0].id)")
	while [ $ATTEMPTS -gt 0 ]; do
		$QDBUS_BIN org.kde.plasmashell /PlasmaShell evaluateScript "$(cat deskpos-script.js)"
		# the config isn't adjusted fast enough after creating links
		# after it ajdusts it can overwrite changes made by plasma script
		sleep 2
		
		POSITIONS=$(kreadconfig5 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$DESKTOP_ID" --group General --key positions)
		POSITIONS=$(echo "'$POSITIONS'" | tr -d "\"\\\\")
		if echo "$POSITIONS" | grep -q "trash\.desktop,0,0"; then
			break
		fi
		((ATTEMPTS--))
	done
}

firefox_confs() {
	# TODO: when reinstalling os preserving /home firefox creates another
	# profile that ends with .default-release-1
	succ_echo "applying firefox profile config..."
	while [ ! -d ~/.mozilla/firefox/ ]; do
		succ_echo "firefox didn't yet generate config files, launching it..."
		brief_launch firefox
	done
	def_prof=`echo ~/.mozilla/firefox/*.default-release`
	if [ ${#def_prof[@]} -ne 1 ]; then
		succ_echo "more then one firefox profile found, skipping..."
		return
	fi
	conf_backup $def_prof/`basename $FIREFOX_SETTINGS`
	cp $FIREFOX_SETTINGS $def_prof/
}

has_tag() {
	file=$1
	tag=$2
	tag_contents=$(grep "$tag" < $file)
	if [ -z "$tag_contents" ]; then
		return 1
	fi
	return 0
}

tmux_confs() {
	succ_echo "Adding tmux autolaunch..."
	targ_file="$HOME/.bashrc.d/bash-tmux-tweak"
	mkdir -p $(dirname $targ_file)
	if [ ! -e "$targ_file" ]; then
		# https://unix.stackexchange.com/questions/43601/how-can-i-set-my-default-shell-to-start-up-tmux
		cat >> $targ_file << EOF
# bash-tmux-tweak
if command -v tmux &> /dev/null && [ -n "\$PS1" ] && [[ ! "\$TERM" =~ screen ]] && [[ ! "\$TERM" =~ tmux ]] && [ -z "\$TMUX" ]; then
  tmux
fi
EOF
		chmod +x $targ_file
	fi
	succ_echo "Adding extra tmux configuration..."
	targ_file="$HOME/.tmux.conf"
	tmux_tag="#tmux-tweak"
	if [ ! -e "$targ_file" ] || ! has_tag $targ_file $tmux_tag; then
		cat >> ~/.tmux.conf << EOF
$tmux_tag
set -g display-panes-time 3000
EOF
	fi
}

# also handles stuff that depends on certain things being installed
main_configs(){
	file_associations_tweak
	icontasks_tweak
	postinstall_cleanup
	autologin_tweak
	kdewallet_tweak
	screen_edge_tweaks

	bash_confs
	doublecmd_confs
	desktop_icons
	codium_confs
	firefox_confs
	tmux_confs
	shell_prompt_format
	
	succ_echo "adding user to wireshark group..."
	echo "y" | sudo dpkg-reconfigure -f readline wireshark-common
	sudo usermod -aG wireshark $USER

	succ_echo "reconfiguring iperf3..."
	echo "n" | sudo dpkg-reconfigure -f readline iperf3
}

extra_pip_pkgs() {
	PIP_PKGS="\
spotdl \
"
	succ_echo "installing extra pip packages..."
	pipx install ${PIP_PKGS}
}

succ_echo(){
	BoldBlackFont='\033[1;30m'
	IntenseGreenBackground='\033[0;102m'
	TextReset='\033[0m'
	echo -en "${IntenseGreenBackground}"
	echo -en "${BoldBlackFont}"
	echo -n $@
	echo -e "${TextReset}"
}

# https://unix.stackexchange.com/questions/625645/how-to-make-sudo-not-expire-while-script-is-running
setup_sudo_persist() {
	if [ "x$SUDO_PERSIST_PID" = "x" ]; then
		export SUDO_PERSIST_PID="0"
	elif [ "x$SUDO_PERSIST_PID" != "x0" ]; then
		succ_echo "sudo persist process was already started..."
		return 0
	fi

	succ_echo "creating sudo persist process..."
	sudo -v
	while sleep 60; do sudo -v; done &
	export SUDO_PERSIST_PID=$!
}

clear_sudo_persist(){
	if [ "x$SUDO_PERSIST_PID" != "x0" ]; then
		succ_echo "cleaning up sudo persist process..."
		kill $SUDO_PERSIST_PID
		export SUDO_PERSIST_PID="0"
	fi
}

clear_sudo_persist_onerr(){
	succ_echo "an error occurred..."
	clear_sudo_persist
}

# https://stackoverflow.com/questions/64786/error-handling-in-bash
setup_error_handlers() {
	set -eE -o pipefail
	trap clear_sudo_persist_onerr ERR
}

clear_error_handlers() {
	set +e
	trap - ERR
}

############################################################
############################################################

source ./commons.env
# lock screen
export SYSTEM_PICS_PATH="/usr/share/wallpapers"
export LOCK_SCREEN_PIC_NAME=$(basename $LOCK_SCREEN_PIC)
export LOCK_SCREEN_PIC_TARGET_PATH="$SYSTEM_PICS_PATH/$LOCK_SCREEN_PIC_NAME"
# escaped
export LOCK_SCREEN_PIC_TARGET_PATH_ESCAPED=$(echo $LOCK_SCREEN_PIC_TARGET_PATH | sed 's|/|\\/|g')


source ./packages.env

# different from distro to distro
export QDBUS_BIN="qdbus"
export DEBIAN_FRONTEND="noninteractive"

export _KUBUVER="24.04"
echo "This script is meant for Kubuntu ${_KUBUVER}, using it on any other distro isn't guaranteed to work."
echo "This script assumes a fresh install and will override certain configs."

if [ $# -le 0 ]; then
	echo "Available options: --all, --all-packages, --visual, --repos, --packages"
	echo ""
	echo "--rm-cache (should be the first argument)"
	echo ""
	echo "--packages-main, --packages-app"
else
	setup_sudo_persist
	setup_error_handlers
	EXEC_FL=0
	
	if ! command -v git >/dev/null 2>&1; then
		succ_echo "git isn't installed, installing it..."
		sudo apt install git -y
	fi
	if [ -z $COMMON_GIT_DIR_NAME ]; then
		GIT_BASE=$(basename $COMMON_GIT_REPO)
		GIT_BASE=${GIT_BASE%.*}
		export COMMON_GIT_DIR_NAME=$GIT_BASE
		succ_echo "no git clone dir provided, assuming '${GIT_BASE}'..."
	fi
	if [ ! -d $COMMON_GIT_DIR_NAME ]; then
		succ_echo "directory '$COMMON_GIT_DIR_NAME' doesn't exist, cloning it..."
		git clone $COMMON_GIT_REPO $COMMON_GIT_DIR_NAME
	fi

	mkdir -p $TMP_DIR
	
	for i in "$@"; do
	  case $i in
	  	--base)
		  full_upgrade
		  repos
		  debloat_ubuntu
		  main_packages
		;;
		--all)
		  full_upgrade
		  repos
		  debloat_ubuntu
		  main_packages
		  app_packages
		  extra_pip_pkgs
		  main_configs
		  visual
		  succ_echo "a reboot is required for some changes to take effect..."
		  ;;
		--all-packages)
		  full_upgrade
		  repos
		  debloat_ubuntu
		  main_packages
		  app_packages
		  extra_pip_pkgs
		  ;;
		--rm-cache)
		  rm -rf $TMP_DIR
		  mkdir -p $TMP_DIR
		  ;;
		--visual)
		  visual
		  ;;
		--configs)
		  main_configs
		  ;;
		--repos)
		  repos
		  ;;
		--packages)
		  debloat_ubuntu
		  main_packages
		  app_packages
		  ;;
		--packages-main)
		  main_packages
		  ;;
		--packages-app)
		  app_packages
		  ;;
		--func)
		  EXEC_FL=1
		  ;;
		*)
		  if [ $EXEC_FL -eq 1 ]; then
			EXEC_FL=0
			$i
		  else
			echo "Unknown option $i"
		  fi
		  ;;
	  esac
	done

	if [ $EXEC_FL -eq 1 ]; then
		list_funcs
	fi

	clear_sudo_persist
fi

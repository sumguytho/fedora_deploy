# Description

A script that installs some applications, themes and changes some system settings on a fresh Kubuntu 24.04 installation.

This script relies on a private repo for configs and themes that I can't distribute. This means you can't just git clone and run it as is. This isn't purpose of it anyway. This is just a showcase of how to automate certain tasks when setting up KDE.

# Quickstart

Before installing clone project to home directory:
```
git clone https://github.com/sumguytho/fedora_deploy.git $HOME/os_deploy
```

Then cd into project folder, setup common directory and execute:
```
./os-deploy.sh --all
```
It installs a bunch of packages, updates configuration of some apps, changes system configuration and appearance. More options are available, see source code.

`Also, this script isn't to be used after initial system setup has been done. It replaces some configs and may override user data if used again after interacting with the system or applications.`

`Plasma shell scripts intentionally use {'} quotes instead of {"} to avoid escaping collapse.`

# List of configuration changes
 - wallpaper is changed
 - sddm background is changed
 - sddm cursor pack is changed
 - sddm time format is changed

# Motivation

I recall reading some tech magazine when those were still a thing when I saw an article about some enthusiast who made a script that deploys an entire OS for him. I don't remember the details such as OS, what exactly was automated and what the use case for that even was. As I got into Linux I realized that this no longer seems as impossible to as it did at the time so I decided to see just how far I can go into customizing an OS with no user input. It turns out, one can go pretty far. Even more so for KDE which exposes applets and containments through javascript. The documentation isn't too generous but it's good enough and the source code is at our disposal so it can be figured out. Besides, there is some guy who has figured out a lot of stuff automation wise for KDE and posted a repo on github, though unfortunately I didn't save it.

## TODO
 - get rid of envsubst
 - how to setup git report with private data before installation (separate script?)
 - discord, Klogg, LosslessCut, usbimager
 - maybe remove snaps before upgrading the system
 - remove ubuntu pro ads from apt (this is the point at which consequences of hopping to ubuntu begin to settle in)
 - make sure js scripts don't contain {"}
 - add nvchad like copy to tmux with y"+
 - change tilde to $HOME

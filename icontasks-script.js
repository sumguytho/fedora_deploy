// Sets applications of choice to be pinned on taskbar

let icons = [
'applications:torbrowser.desktop',
'applications:telegram.desktop',
'applications:codium.desktop',
'preferred://filemanager',
'preferred://browser',
'applications:discord.desktop',
'applications:steam.desktop'
];
panels()[0].widgets().forEach(widg => {
    if(widg.type == 'org.kde.plasma.icontasks'){
        widg.currentConfigGroup = Array('General');
        widg.writeConfig('launchers', icons.join(','));
    }
});

// Changes desktop wallpapers to ones specified in wallpapers_array
// arrays should match in size (extraneous desktops and wallpapers are ignored)

let desktop_array = desktops();
let wallpapers_array = JSON.parse(`@WALLPAPER_ARRAY@`);
let wallpapers_used = Math.min(desktop_array.length, wallpapers_array.length);

for (let i = 0; i < wallpapers_used; ++i) {
    let desktop = desktop_array[i];
    let wallpaper_file = wallpapers_array[i];

    desktop.wallpaperPlugin = 'org.kde.image';
    desktop.currentConfigGroup = Array('Wallpaper', 'org.kde.image', 'General');
    desktop.writeConfig('Image', 'file://' + wallpaper_file);
}
print(`Updated ${wallpapers_used} desktop wallpapers.`);

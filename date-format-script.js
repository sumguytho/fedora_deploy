// Changes date format and adds seconds to time format. Americans are weird.

panels()[0].widgets().forEach(widg => {
    if (widg.type == 'org.kde.plasma.digitalclock'){
        widg.currentConfigGroup = Array('Configuration', 'Appearance');
        widg.writeConfig('customDateFormat', 'ddd, dd.MM.yyyy');
        widg.writeConfig('dateFormat', 'custom');
        widg.writeConfig('showSeconds', 2);
    }
});
// https://github.com/KDE/plasma-workspace/blob/ffe832ee603a40312afb853a839a8242716f8fe2/applets/digital-clock/DigitalClock.qml
// for the origin of 2 in showSeconds
// I want to insert some derogatory words here

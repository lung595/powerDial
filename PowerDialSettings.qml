import QtQuick
import qs.Modules.Plugins

// Power Dial has one setting of its own. The actions, their order, the hold and its length
// are the shell's: Settings, Power & Sleep.
PluginSettings {
    pluginId: "powerDial"

    ToggleSetting {
        settingKey: "dryRun"
        label: "Dry run"
        description: "Actions are logged and not run: try the menu without locking, logging out or powering off. The menu says so while this is on."
        defaultValue: false
    }
}

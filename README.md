# CFC Powerups
Randomly spawning powerups

## Requirements

 - [CFC Logger](https://github.com/CFC-Servers/cfc_logger)
 - (optional) [CFC ULX Commands](https://github.com/CFC-Servers/cfc_ulx_commands) for the Curse powerup

## Using
You can download the latest release from our [Releases](https://github.com/CFC-Servers/cfc_powerups/releases) tab, or you can clone this repository (or our [`lua` branch](https://github.com/CFC-Servers/cfc_powerups/tree/lua)) and use it to stay up-to-date.


## Adding a new powerup
 - Copy `lua/powerups/server/_template.lua` to `lua/powerups/server/your_powerup.lua`
 - Modify your new powerup file to your liking
 - Copy the `lua/entities/_powerup_template` directory to `lua/entities/powerup_your_name`
 - Modify the new entity files (self explanatory once you're in there)
 - Modify `lua/powerups/loaders/sv_powerups_init.lua` to `include` your powerup and `AddCSLuaFile` any clientside files you made (if applicable)
 - If needed, modify `lua/powerups/loaders/cl_powerups_init.lua` to include your clientside files (if you made any)

Powerup classes are built with `lua/powerups/shared/class.lua`, a small helper that mirrors the class model this addon
originally used (it was previously written in MoonScript). See the comment at the top of that file for details.

And that's it! Assuming your code runs, your new powerup should work!

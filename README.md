# CFC Powerups
Randomly spawning powerups

## Requirements

 - [CFC Logger](https://github.com/CFC-Servers/cfc_logger)
 - (optional) [CFC ULX Commands](https://github.com/CFC-Servers/cfc_ulx_commands) for the Curse powerup

## Using
Clone this repository into your `addons` directory and pull to stay up-to-date.


## Adding a new powerup
 - Copy `lua/powerups/server/_template.lua` to `lua/powerups/server/your_powerup.lua`
 - Modify your new powerup file to your liking
 - Copy the `lua/entities/_powerup_template` directory to `lua/entities/powerup_your_name`
 - Modify the new entity files (self explanatory once you're in there)
 - Modify `lua/powerups/loaders/sv_powerups_init.lua` to `include` your powerup and `AddCSLuaFile` any clientside files you made (if applicable)
 - If needed, modify `lua/powerups/loaders/cl_powerups_init.lua` to include your clientside files (if you made any)

Powerups are plain definition tables registered with `CFCPowerups.RegisterPowerup( definition )`. See `lua/utils/server/sv_powerups_manager.lua` and `lua/powerups/server/_template.lua` for the lifecycle hooks (`Init`, `ApplyEffect`, `Refresh`, `Remove`).

And that's it! Assuming your code runs, your new powerup should work!

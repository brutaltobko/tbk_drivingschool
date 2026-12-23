# tbk_drivingschool

NPC driving school for ESX. Talk to the instructor, pass the theory test and then the practical test for a car, motorcycle or truck.

![preview](.github/preview.png)

1. Needs `es_extended`, `ox_lib`, `ox_target`, `oxmysql` and OneSync.
2. Put the folder in `resources` and add `ensure tbk_drivingschool` to `server.cfg`.
3. Set schools, prices, routes and language in `config.lua` (`en` or `cs`).
4. Optional Discord log: put your webhook in `sv_config.lua`.

Licences are saved to `user_licenses`, the same table `esx_license` and `ox_inventory` use. The seatbelt check reads ped config flag 32, which most seatbelt scripts toggle.

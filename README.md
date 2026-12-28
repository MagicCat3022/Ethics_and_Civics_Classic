# Ethics and Civics Classic, MagicCat fixes build

Branch `magiccat-play` of `MagicCat3022/Ethics_and_Civics_Classic`. It is Ethics and Civics Classic
(upstream `Ethics-and-Civics-Classic/Ethics_and_Civics_Classic`, `main`) plus fixes for our
multiplayer games. [docs/magiccat-play-changes.md](docs/magiccat-play-changes.md) explains each fix
and how we found it.

## Install

Every player in a game needs the same commit. Close Stellaris and the Paradox launcher first.

Press Win+R, paste this line and press Enter. The window stays open and shows the installed commit or the error; close it when done.

```
powershell -NoExit -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/MagicCat3022/Ethics_and_Civics_Classic/magiccat-play/install.ps1 | iex"
```

The installer:

- installs this branch as the local mod `mod/eac_magiccat` and puts it in place of the Workshop
  Ethics and Civics Classic in the active launcher playset;
- installs the local mod "MagicCat MP fix: Genetic Perfection" (`mod/eac_magiccat_purity`) at the
  end of the load order;
- backs up the launcher database to `launcher-v2.sqlite.eac-magiccat-<time>.bak` in the Stellaris
  user folder;
- prints the installed commit and writes it into the mod's version, which the launcher shows.

Options (PowerShell):

```
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/MagicCat3022/Ethics_and_Civics_Classic/magiccat-play/install.ps1))) -Uninstall
```

- `-Uninstall` removes both local mods and puts the Workshop mod back.
- `-Ref <branch, tag or commit>` installs another version.
- `-NoPlayset` installs the files only.
- `-UserDir <folder>` sets the Stellaris user folder.

A downloaded copy of the branch also installs with a double-click on `install.cmd`.

## After an update

1. Every player reruns the install command.
2. Everyone closes Stellaris completely. Exit to the main menu keeps the game's old state in memory.
3. The host loads the newest save from the main menu. The others join in the lobby.

## When a desync happens

The OOS tools live on branch `stellaris-oos-tools`, in `tools/stellaris_oos/` (see its README).

1. Each player presses Win+R, pastes this line and presses Enter. It uploads their newest desync
   dumps and copies a link to paste in Discord:

   ```
   powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://files.catbox.moe/ryy1cx.ps1)))"
   ```

2. The host downloads the links and compares the dumps with the same hash:

   ```
   python tools/stellaris_oos/oos.py fetch <link> [<link> ...]
   python tools/stellaris_oos/oos.py list
   python tools/stellaris_oos/oos.py compare "<host dump folder>" "<player dump folder>"
   ```

## Changes from upstream

| Change | Files |
|---|---|
| Bio-Trophy Processing ranks below the bio_trophy job for bio-trophy pops; other pops still convert. | `common/pop_jobs/ethic_rebuild_jobs.txt` |
| Genetic Perfection counts the species' traits for its bonus, so every machine computes the same value. Its augment_appreciation workforce branch is dropped. | `magiccat_extras/purity_fix/common/inline_scripts/pop_categories/social_classes_triggered_modifiers.txt` |
| Evolutionary Predators counts the species' traits for its empire size reduction, so every machine computes the same value. | `magiccat_extras/purity_fix/common/inline_scripts/pop_categories/social_classes_triggered_modifiers.txt`, `common/inline_scripts/pop_categories/social_classes_triggered_modifiers_no_happiness.txt` |
| Ideologies of the green, industrial, socialism and capitalism ethics have flag emblems. Creating one crashed the game. | `flags/ideologies/ethic_*/` |
| Those ideologies have name formats, and ecocentric and industrial load with their ethic and faction. | `common/random_names/ecc_ideology_names.txt`, `localisation/english/ecc_ideology_names_l_english.yml`, `common/ideologies/ecc_ideology_types.txt` |
| Both Synthetic oligarchy authorities show their +10% ruler output per Enforcer. | `common/governments/authorities/EaC_authorities.txt` |
| Megacity Architects and Megacity Industries can take Arcology Project as their second ascension perk, with or without the Megacorp DLC. | `common/ascension_perks/ethic_rebuild_ascension_perks.txt` |
| The Machine Cult tooltips of machine empires show readable text and a working Latent Machine Spirit link. | `localisation/` |
| Settled empires can pick the Belligerent diplomatic stance. | `common/policies/ethic_rebuild_policies.txt` |
| Factions of the green, industrial, socialism and capitalism ethics can become fanatic. | `common/scripted_triggers/ethic_10_scripted_triggers_forceofwill.txt` |
| Assembly Patterns and Construction Templates each give Tankbound empires +10% automated workforce efficiency. | `common/technology/PrimPlayers_00_eng_tech.txt` |
| The Ecocentrist, Industrialist, Cooperative and Competitive ethics have ideology tenets, Culture Worker bonuses, ideological building attraction and ideological reach from jobs. Every ethic can get Voice Abroad. | `common/ideologies/tenets/ecc_tenets.txt`, `common/pop_jobs/02_specialist_jobs_EaC.txt`, `common/inline_scripts/`, `localisation/` |
| Every ethic is more attractive when its ideology is strong. | `common/ethics/` |
| The Willpower versions of eight council agendas have icons and grant their own rewards. | `interface/icons/ecc_icons.gfx`, `common/council_agendas/ethic_rebuild_council_agendas_ethics.txt`, `common/static_modifiers/ethic_rebuild_forceofwill.txt` |
| Windows installer for this build. | `install.ps1`, `install.cmd` |

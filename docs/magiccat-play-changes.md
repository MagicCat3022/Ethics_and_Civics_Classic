# MagicCat fixes build: changes and how we found them

This file covers the changes we made on `magiccat-play`. The branch contains upstream `main` up to
`ab376dd4` (2026-12-31). Sections 2, 3 and 4 to 9 are also in upstream `main`, and each names its
pull request. The game version is Stellaris 4.6.2. Our mod set: Ethics and Civics Classic (EaC),
Gigastructural Engineering, Tech Tiers Revealed, UI Overhaul Dynamic with its EaC and Giga
patches, and Cybrxkhan's namelists.

## 1. Genetic Perfection desync

Commits `e6846a57`, `54e3ff2e`.
File: `magiccat_extras/purity_fix/common/inline_scripts/pop_categories/social_classes_triggered_modifiers.txt`,
installed as the local mod "MagicCat MP fix: Genetic Perfection".

### Change

- Both "Species Genetic Perfection" bonuses (`key = concept_genetic_purity`) take their multiplier
  from vanilla's script value `species_traits_purity_count_value`, which counts the species'
  traits. Vanilla reads the species variable `species_traits_purity_count` instead.
- Both bonuses still require that the species has that variable, as vanilla's workforce bonus
  does.
- The workforce bonus has no `augment_appreciation` branch.
- The mod loads last, so its copy of the file replaces EaC's and Gigastructures' copies.

### Why

With the vanilla multiplier, a machine that loads a save computes 0 for the happiness bonus on
worker and specialist pop groups. A game that keeps running computes the full bonus. Rulers and
civilians get the full bonus either way. In-game Resync and hotjoin make the clients load the
host's save, so the clients and the host disagree for any empire with Genetic Perfection.

The happiness gap changes colony stability, stability changes the "High Stability" bonus to job
output, and job output changes the empire's stockpiles. The game compares stockpiles on the
monthly update, so the game desynced on the 1st or 2nd of every month (check 75,
COUNTRY_RESOURCES). In the earlier Goth Mommy game the same bonus moved pops between jobs, which
showed up as checks 18 (NUM_POP_GROUPS) and 81 (ECONOMY).

### How we found it

1. Campaign BIG BELLAY 5 desynced on 2299.01.01, 2299.02.02 and 2299.03.02. Each time the
   players used Resync, and the next month desynced again.
2. We read the names of the desync checks from a table in `stellaris.exe`. Every dump failed
   only check 75, COUNTRY_RESOURCES. Check 81 (ECONOMY) passed.
3. drewbogo and DaysAWeek sent their dumps of the same three desyncs with the `send_oos.ps1`
   command. `oos.py compare` showed that only one AI empire differed: country 69, Connisthian
   Accord. Every resource in its stockpile was a few units apart.
4. After each Resync both clients had identical numbers and the host differed. The first desync,
   after both players hotjoined, gave three different results.
5. Six agents tested causes in parallel. Pop groups and jobs, ideology state, Gigastructures cost
   values and storage caps were identical or did not explain the gap. The economy logs showed one
   difference: the "High Stability" job bonus on three colonies (+30% on the host, +28.31% on
   the clients). The colonies' stability differed (100 against 97.19), and so did pop group
   happiness, by 0.15 to 0.25.
6. The modifier logs gave the source: "Species Genetic Perfection: +15%" on the empire's 52
   worker and specialist pop groups on the host, and on none of them on the clients. All inputs of
   the bonus (authority, flags, species traits, variables) were identical in both saves.
7. The sandbox lab loaded the 2299.01.01 save and logged `modifier:pop_happiness` for every pop
   group of the empire:

   | Version of the file | Workers and specialists after a load | Robot pop groups |
   |---|---|---|
   | Previous patch (vanilla multiplier) | no bonus, same as the clients | no bonus |
   | Previous patch plus a variable check in the happiness bonus | no bonus, no change | no bonus |
   | Script value, no variable check | the host's values | +0.075, a bonus the game never gave |
   | Script value with the variable check (shipped) | the host's values | no bonus |

### Earlier step (`e6846a57`)

The Goth Mommy game desynced because the host alone gave the workforce bonus to one AI empire.
That empire qualified only through the timed modifier `augment_appreciation`. Dropping that branch
removed that case. It did not touch the happiness bonus or the multiplier, which caused the
BIG BELLAY 5 desync.

## 2. Ideology crash

Commits `74f82048`, `e80e849a`, `b4c9e9b7`. In upstream as PR #143.

### Change

- `flags/ideologies/ethic_green`, `ethic_industrial`, `ethic_socialism` and `ethic_capitalism`
  hold ideology flag emblems: 128 px emblems, 24 px copies in `small/`, and a `usage.txt` with
  `empire = no` and `ideology = yes`. They are copies of vanilla art:

  | Ethic | Emblems copied from |
  |---|---|
  | Green | plantoid empire emblems |
  | Industrial | materialist ideology emblems |
  | Socialism | egalitarian ideology emblems |
  | Capitalism | corporate empire emblems |

- `common/random_names/ecc_ideology_names.txt` adds name lists and `ideology_name_format`
  entries for the four ethics, with English text in
  `localisation/english/ecc_ideology_names_l_english.yml`.
- `common/ideologies/ecc_ideology_types.txt`: ecocentric and industrial use
  `ideologies/ideology_ethic_data` with the environmentalists and manufacturers factions. The
  `nomad_faction_data` inline script is gone.
- `install.ps1` copies the `flags` folder.

### Why

Upstream commit `98e390f4` added ideologies for EaC's four ethics. Creating any of them crashed
the game with a stack overflow. The game picks an ideology's flag emblem from
`flags/ideologies/ethic_<ethic>/`. When that folder has no emblem left, the game clears its list
of used emblems and tries again. With no folder at all it retries until the stack runs out.

The name formats give these ideologies a name; without them the game logs "Failed to find name
format for ideology". The game drops a definition block with `if`/`else`, so ecocentric and
industrial loaded with no ethic and no faction.

### How we found it

1. Every crash dump was an `EXCEPTION_STACK_OVERFLOW` with one function calling itself about 1000
   times. The last `error.log` line was "Failed to find name format for ideology".
2. The lab created each ideology from the console. Name formats alone did not stop the crash. The
   crash stayed with a vanilla faction, with no inline scripts, with a vanilla ethic category, with
   added tenets and with faction name formats.
3. Disassembly of the recursive function in `stellaris.exe` showed a random pick from a pool that
   clears its used list and calls itself when nothing is left.
4. The game folder has `flags/ideologies/ethic_<ethic>/` only for the eight vanilla ethics. With
   the four new folders the lab created all five test ideologies (militarist, ecocentric,
   industrial, cooperative, competitive) with no crash.

## 3. Bio-Trophy Processing loop

Commits `f361e79a`, `1e0d9245`. File: `common/pop_jobs/ethic_rebuild_jobs.txt`. In upstream as PR #145.

### Change

- Bio-Trophy Processing has no `first_come_first_served`.
- Its weight is 0.005 for bio_trophy and bio_trophy_unemployment pops, which puts it between the
  civilian job (0) and the bio_trophy job (0.01). For other pops it is 100, so they still take
  the job and convert.

### Why

EaC's Bio-Trophy Processing excluded pops that were already bio-trophies, so converted pops left
the job, became civilians, and took the job again. Each round created new pop groups. In a save,
load and save test the patch cut new pop groups from +63 to +46 and stopped the bio-trophy
recreation. Host and client dumps of the Goth Mommy desync showed identical flips on both
machines, so this loop was not that desync's cause.

## 3a. Evolutionary Predators multiplier

Commit `be036153`. Files: `magiccat_extras/purity_fix/common/inline_scripts/pop_categories/social_classes_triggered_modifiers.txt`
and `common/inline_scripts/pop_categories/social_classes_triggered_modifiers_no_happiness.txt`.

### Change

- The three Evolutionary Predators blocks (`key = origin_evolutionary_predators`,
  `species_empire_size_mult = -0.01` per trait) take their multiplier from vanilla's script value
  `species_traits_evopred_count_value`. Vanilla reads the species variable
  `species_traits_evopred_count`.
- The blocks still require that the species has that variable.
- Vanilla's corporate capital block (`commercial_pact_mult` in
  `inline_scripts/buildings/on_all_capital_buildings.txt`) keeps the variable.

### Why

These blocks use the same variable multiplier as Genetic Perfection. None of our 4.6.2 games had
an Evolutionary Predators empire. Vanilla refreshes the variable every month (`bio.5118`) and after
each genetic modification, so the script value gives the same number in normal play.

### How we tested it

1. The lab loaded the BIG BELLAY 5 save of 2299.01.01. A test mod gave four AI empires the
   origin and mutation authority on 2299.02.01: a corporate empire, a hive mind and two regular
   empires. It logged `species_empire_size_mult` for every pop group on 2299.03.01. The lab saved
   on 2299.03.03, loaded that save, and logged the same values from the console.
2. With the vanilla multiplier, the hive mind's specialists had one Evolutionary Predators term
   in the running game (-0.26) and two after the load (-0.34). With the script value they had
   three in both (-0.42).
3. All other groups matched between the running game and the load in both builds, apart from
   subspecies that got the variable after the 2299.03.01 log, and pops that changed jobs between
   the log and the save.
4. The corporate capital modifier was 0.2 in the running game and after the load, in both
   builds. The corporate empire's founder species has no variable, so the block adds 0.

## 4. Synthetic oligarchy tooltip

Commit `3d53587f`. File: `common/governments/authorities/EaC_authorities.txt`. In upstream as PR #146.

Both Synthetic oligarchy authorities use the tooltip key `auth_synth_oligarch_ruler_enforcers_tt`,
which shows "Ruler Resource Output per Enforcer: +10%". The key `auth_cyber_oligarch_ruler_enforcers_tt`
has no text in the game or the mod. Only the description changes.

## 5. Arcology Project with Megacity Architects

Commit `614142dd`. File: `common/ascension_perks/ethic_rebuild_ascension_perks.txt`. In upstream as PR #141.

### Change

Empires with Megacity Architects or Megacity Industries need one other ascension perk for Arcology
Project, and they do not need the Megacorp DLC. Other empires need two other perks and the DLC. EaC's
list of civics that block the perk is unchanged.

### Why

EaC replaces the vanilla perk, and its copy lacked vanilla's exception for these two civics. The
civics' vanilla tooltip promises the perk after one other perk, but EaC always required two.

## 6. Machine Cult tooltips

Commits `d058b63c`, `583f81b6`. Files: `localisation/`, in every language that has the text. In
upstream as PR #142.

### Change

- The Latent Machine Spirit link in the machine version of the civic opens
  `trait_robot_latent_psionic`.
- The Forever Cruise version (Cult of the Servitor) has no stray `$` at the start, and its
  passenger rules start on their own line.

### Why

The link pointed at `trait_latent_psionic_machine`, which is not a trait, so its popup showed only
`_desc`. The game paired the stray `$` with the next one, so most of the Effects section showed raw
key names. Only the text changes.

## 7. Belligerent stance

Commit `5f88364c`. File: `common/policies/ethic_rebuild_policies.txt`. In upstream as PR #144.

### Change

Settled empires can pick the Belligerent diplomatic stance. Inward Perfection, homicidal empires and
the AI-only origin "Your Ladder To The Sky" (`origin_slavers`) cannot.

### Why

A doubled `NOT` around the origin check reversed it, so only `origin_slavers` empires could pick the
stance. The check is hidden, so the tooltip did not show what blocked the stance.

## 8. Fanatic factions of the EaC ethics

Commit `f2f8a9fe`. File: `common/scripted_triggers/ethic_10_scripted_triggers_forceofwill.txt`. In
upstream as PR #147.

### Change

- `has_matching_ethic_with_faction` and `owner_follows_faction_ethic_fanatic` include the green,
  industrial, socialism and capitalism ethics. Factions of these ethics can become fanatic.
- The same triggers decide who can receive leaked intel, which fanatic factions react when an empire
  embraces another faction, and which Fallen Empires stay out of the Force of Will war. We read these
  three effects from the scripts and did not test them in the game.

### Why

The vanilla triggers list only the eight vanilla ethics and return false for any other ethic.

## 9. Automated workforce of Tankbound empires

Commit `39479b1d`. File: `common/technology/PrimPlayers_00_eng_tech.txt`. In upstream as PR #148.

### Change

Assembly Patterns and Construction Templates each give Tankbound empires +10% automated workforce
efficiency, as in the base game. We read this from the scripts and did not test it in the game.

### Why

EaC's versions of both technologies had only a text line for the bonus, without the modifier. The
text read its number from `@civic_tankbound_efficiency_mult_halved`, which game version 4.6.2 does
not define, so the tooltip showed no number.

## 10. Ideology tenets of the EaC ethics

Branch `feature/custom-ethic-ideologies`, merged here.

### Change

- Ecocentrist, Industrialist, Cooperative and Competitive each have four tenets of their own, plus
  Propagandism and Strategism. Every ethic can get Voice Abroad.
- Culture Workers give a bonus for each of the four ethics.
- Ideological buildings raise attraction to the four ethics.
- Farmers, Miners, Medical Workers and Traders add ideological reach for the Ecocentrist,
  Industrialist, Cooperative and Competitive ideologies.
- Every ethic gains attraction from the followers of its ideology, as in vanilla.
- The `_forceofwill` versions of the four ethics' agendas have icons and grant their
  `_forceofwill_finish` modifiers, which add -10% ideology upkeep and +10% ideological reach.
  Upstream has the same icons and rewards in `693f1583`.

### Limits

- Seventeen tenets use vanilla icons.
- Languages other than English show English text for the tenets.
- Nobody has checked the bonus amounts in play.

## 11. Subspace Drive weight

Commit `b2967d5c`. File: `common/technology/ethic_rebuild_phys_tech.txt`.

### Change

`tech_subspace_drive` is defined only in `common/technology/PrimPlayers_00_phys_tech.txt`.

### Why

Upstream commit `693f1583` added a second definition to `ethic_rebuild_phys_tech.txt`, and the game
uses that one. Its weight is `@tier0weight3`, which that file does not define, so the game uses its
default weight of 10. The tech is open to empires that hold the Lost Colony specimen.

### How we tested it

In a new game with the specimen, the console command `techweights phy` shows Subspace Drive at 10
with both definitions and at 200 with one. Without the specimen the tech is not in the list.

## 12. Installer

Commits `5301459e`, `ac6640ac`, `33acbf2f`, `e6846a57`, `b4c9e9b7`.

- `install.ps1` downloads the chosen commit as a zip from GitHub, installs it as the local mod
  `eac_magiccat` and swaps it for the Workshop mod in the active launcher playset (the launcher's
  SQLite database) and in `dlc_load.json`.
- The mod's name stays "Ethics and Civics Classic", because patch mods and saves refer to mods by
  name. Its version shows the installed commit.
- It also installs `magiccat_extras/purity_fix` as "MagicCat MP fix: Genetic Perfection" at the end
  of the load order. That mod also holds one of the Evolutionary Predators blocks of section 3a.
- It extracts with .NET `ZipFile`, because `Expand-Archive` fails in Windows PowerShell when
  `PSModulePath` also lists PowerShell 7's modules.
- `install.cmd` runs `install.ps1` from a downloaded copy.

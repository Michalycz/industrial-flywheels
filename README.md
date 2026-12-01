# Industrial Flywheels

An energy reserve is only useful if it can deliver power fast enough. **Industrial Flywheels** is built around that distinction, introducing expensive, compact energy storage machinery for factories where limited space and sudden power demand become part of the engineering challenge.

![Industrial Flywheels](media/flywheels-overview-web.gif)

## Flywheel progression

Each successive tier uses the previous flywheel as a crafting component, ensuring that your early investment becomes part of the next generation of energy storage.

The first two tiers are available in the base game, while **Space Age** unlocks two additional tiers.

## Cryogenic flywheel

The cryogenic flywheel features three selectable operating modes:

- **Capacity:** a large energy reserve for sustained power shortages.
- **Balanced:** a compromise between storage capacity and discharge power.
- **Speed:** a smaller energy reserve at exceptionally high discharge power.

Charging power remains **150 MW** in all three modes. Switching to a lower-capacity mode is only possible when the stored energy does not exceed the new capacity.

## Capacitor blocks

Expand your energy storage facilities with dedicated 2×2 capacitor blocks. Each block stores **50 MJ** at normal quality and charges at up to **4 MW**. Linked flywheels can draw from this reserve when connected to the same electrical network.

Each capacitor block within a flywheel's linking range:

- Increases its storage capacity by 25% of the tier's nominal capacity.
- Reduces its maximum discharge power by 50%.
- Leaves its charging power unchanged.

The capacity bonus is calculated from the tier's base capacity, before cryogenic operating mode multipliers are applied. Each block therefore adds **750 MJ** to a cryogenic flywheel, regardless of its selected mode.

Adding multiple capacitor blocks trades discharge power for increased storage capacity.

**Linking range beyond the flywheel's footprint:**

- Mechanical flywheel: **2 tiles**
- Vacuum flywheel: **4 tiles**
- Tier 3 flywheel: **5 tiles**
- Cryogenic flywheel: **5 tiles**

## Rotor animation, quality and circuit network

Each flywheel tier has its own rotor speed, which gradually decreases as stored energy is depleted. Charged flywheels continue spinning between demand spikes, while completely discharged flywheels come to a stop.

Native accumulator circuit network output reports the current charge level, allowing automatic control of backup generators and other power management systems.

Higher-quality flywheels benefit from increased storage capacity through the game's native accumulator mechanics, as well as improved energy retention when self-discharge is enabled.

Rotor animations can be disabled through the mod settings.

## Optional self-discharge

Self-discharge is **disabled by default** and can be enabled through the mod settings for a more demanding energy storage experience.

When enabled, maintaining a charged reserve requires a continuous supply of electricity.

A fully charged, isolated flywheel of normal quality takes the following amount of time to discharge completely:

- **Tier 1:** 4 minutes
- **Tier 2:** 6 minutes
- **Tier 3:** 10 minutes
- **Tier 4:** 20 minutes

Higher-quality flywheels retain their stored energy for longer.

Energy losses continue even while connected to a powered electrical network.

The self-discharge system also applies to:

- Capacitor blocks.
- Vanilla accumulators, with an adjustable default discharge time of 8 minutes.
- Selected modded accumulators through optional compatibility support.

## Mechanical failure and chain reactions

Industrial flywheels store considerable amounts of energy, making their destruction a potential hazard.

Destroying a flywheel containing at least **10% of its maximum charge** causes a violent rotor burst. The resulting damage and affected area depend on the flywheel's tier and stored energy.

Nearby charged flywheels may also be destroyed, triggering a chain reaction throughout the storage facility.

![Flywheel destruction and chain reaction](media/flywheels-chain-reaction-web.gif)

Reserve layout and equipment protection matter just as much as storage capacity.

## Important: Mod settings

Flywheel animation and self-discharge settings must be changed directly within a loaded save via **Settings → Mod settings**.

Changing these options from the main menu does not affect existing saves. No game restart is required.

## Download

- [Factorio Mod Portal](https://mods.factorio.com/mod/industrial-flywheels)
- [GitHub Releases](https://github.com/Michalycz/industrial-flywheels/releases)

## Bug reports

Please use the Issues section of this repository to report bugs or suggest improvements.

## License

Distributed under the MIT License. See [LICENSE](LICENSE) for details.

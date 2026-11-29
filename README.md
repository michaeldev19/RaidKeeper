# RaidKeeper Addon

**RaidKeeper** is an essential quality-of-life addon for World of Warcraft raid leaders and officers. It streamlines pre-pull preparation, communication, and raid management tasks, ensuring your group is synchronized, buffed, and aware of crucial tactics before engaging a boss. Spend less time typing and more time raiding!

## Features

### Automated Communication

* **Rule Broadcasting:** Instantly send predefined rule sets and fight tactics to the raid chat for every instance and difficulty.
* **Custom Messaging:** Send single-line messages or multi-line message blocks to the raid chat (Raid Warning when you are Leader/Assistant).
* **Free Message:** Write any one-line message (recruitment, sales, player search...) and announce it through the guild or the channels you choose.
* **Automatic Announcements:** Repeat a message in the selected channels with a configurable interval and duration.

### Player Search

* **Message Builder:** Compose a "looking for players" message by ticking the roles and classes you need (Tank, DPS, Healer), with optional middle and final text.
* **Special Tanks for The Ruby Sanctum:** When The Ruby Sanctum is the selected instance, the Tank section also offers **Twilight Tank** and **Physical Tank**. They are not classes, so any class that can tank can fill them.
* **Class Aliases:** Shorten long class names (and the special tanks) with your own aliases to keep the message short.
* **Message Options:** Uppercase mode, raid member count (e.g. `12/25`), character limit preview, and a copy button.

### Raid Setup

* **Instance and Difficulty:** Select the instance and its level (10/25, Normal/Heroic) and change the raid difficulty from the add-on.
* **Convert to Raid:** Turn your party into a raid with one click.
* **Automatic Assistants:** Keep a list of characters that are promoted to assistant automatically when they join your raid. Names are autocompleted from your guild, friends and raid, and validated.

### Buff and Cooldown Management

* **Tank Assignment:** Choose the Main Tank and Off Tank, announce them to the raid and mark them automatically.
* **Buff Assignment:** Assign Paladin blessings, Warrior shouts and Mage Focus Magic, then broadcast the assignments to the raid chat.

### Quick Management Tools

Access frequently used commands without navigating the standard UI:

* **Ready Check:** Start a Ready Check and, when it ends, warn by Raid Warning who did not answer or is not ready.
* **Pull Timer:** Send a synchronized pull countdown with quick buttons (20 to 70 seconds). Requires Deadly Boss Mods.
* **Break Timer:** Start a break countdown in minutes. Requires Deadly Boss Mods.
* **Loot Method Change:** Quickly switch between Free for all, Group Loot and Master Looter, set the loot type automatically when a boss fight starts, and return to Group Loot after the boss loot has been given.

### Pull Detection

* **Who Pulled:** Detect who starts the fight against a boss: by hit, by proximity or with a pet.
* **Announcements:** Show the pull only in your chat or in the raid chat (only the leader and assistants announce it, so it is not repeated).
* **Early Pull Warning:** Warn when the fight starts before the pull countdown ends (RaidKeeper or DBM `/pull`).
* **History:** Save who pulled each attempt, including wipes.

### Raid History

* **Automatic Saving:** Every boss killed is saved with its participants, duration, attempts and wipes.
* **Raid History Window:** Browse the saved raids, with the list of players, roles, guild, attendance and notes. Edit roles and notes, and export the data.
* **Player History:** Search a character to see every saved raid they took part in, with their role, attendance and note.
* **Diagnostic Log:** Optionally save the last 300 history notices. Open them in a read-only window where the text can be selected and copied (Ctrl+A / Ctrl+C) but not changed.
* **Reload Prompt:** Optionally ask to reload the interface after a boss, so the history is written to disk.
* **History Limit:** Choose how many raids are kept; the oldest ones are deleted automatically.

## Commands

| Command | Shortcut | Description |
| :--- | :--- | :--- |
| `/raidkeeper config` | `/rk config` | Open the configuration |
| `/raidkeeper historyband` | `/rk hb` | Open the raid history |
| `/raidkeeper historyplayer [name]` | `/rk hp [name]` | Open the player history (searches the name written after it, or your target) |
| `/raidkeeper historydiagnostic` | `/rk hd` | Open the diagnostic log of the history |
| `/raidkeeper stats` | `/rk stats` | Show history statistics |

## Usage

To start using RaidKeeper, follow these simple steps:

1.  Download the addon files.
2.  Place the `RaidKeeper` folder directly into your World of Warcraft `Interface/AddOns/` directory.
3.  Restart the WoW client or use the command `/reload` in-game to load the interface.
4.  Type `/rk` in-game to see the available commands.

## Compatibility

| Attribute | Details |
| :--- | :--- |
| **Addon Version** | 2.1 |
| **Supported WoW Version** | **Wrath of the Lich King (3.3.5a)** |
| **Interface Version** | **30300** |
| **Optional Dependency** | **Deadly Boss Mods (DBM)** for pull and break timers |

## Credits

The original version and foundational code for this addon were created by: **fyrye** - Original Author

## Contributions

Issues and suggestions are welcome! Feel free to open an issue or submit a pull request.

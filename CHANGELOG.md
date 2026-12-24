# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

### Fixed
- The pointing hand no longer asks itself in circles until the stack overflows when the labs lack the power to research solar power
- Loading a game saved during an alignment no longer counts it again and gives another surge
- A game saved between two settlements goes on exactly as the original: the last moments of a surge and the power of reactors are kept
- When a seed ship trades one of its goods for another, what was already aboard goes back to the home store instead of vanishing

## [0.2.0-alpha.3] - 2026-12-22

### Added
- A second ending: when the last constellation closes, every star sends its light into the sphere
- Asking for help while there is nothing to order shows what is being waited for
- Seed ships after the ending: each takes three kinds of goods from the home store, waits to be launched and lights another star, which adds 2 % to all output; twenty-six stars make four constellations
- Coming back counts the faces, rings and technologies finished in the meantime, not only goods
- Every blueprint in the tray can be given up, ships and new worlds too: a cross appears when the mouse is near
- Holding the upgrade button goes on upgrading while it can be paid for; U upgrades the machine under the mouse
- Worlds away from home list what lies there and how it changes; the strip on top says it counts the home world
- A launch and every blueprint show what they still lack; machines at the level cap name the technology that lifts it
- Sixteen goals between the fourth world and the sphere, for ships, levels, fuel, panels and doctrines
- Orbits and dark shapes of worlds nobody has reached yet
- Two more doctrine choices, at the fourth and the twelfth panel of the sphere; chosen doctrines are listed in the star chart
- A countdown to the next alignment with a dotted line where it will be; boosted worlds show how much and for how long
- The sphere's button tells when the open panel will close and what the launchers wait for
- Starting over puts the old system on a shelf on the title screen, from where it can be taken back
- Launchers go on after the ending: sails lay rings round the closed sphere, and every ring adds 3 % to all output
- Pointing at a stock shows on which worlds the rest of it lies; holding the button on a vein keeps digging

### Changed
- The macOS build is signed with a Developer ID and notarised by Apple (release asset replaced the same day, game data unchanged)
- A new lane orders its first ship when none lies idle
- Late in the game goods the store is full of step back in the strip on top; the pack research waits for has a red ring
- The hand reaches in from the side instead of covering names, and does not change its mind while the player follows it
- Pointing at the countdowns of the alignment and the sphere tells what they are
- The sphere turns the panel being built towards the player, and a closed one drops into its frame
- Choosing a world for a surge marks the ones that can take it; one that is still running refuses and the choice stays open
- What is not paid for has a blue rim; menus on small worlds are larger; upgrades hop and flash
- Lane numbers keep clear of surge labels and of the buttons at the edges; meteors carry a turning target instead of a ring
- Machines on the night side keep their colours; far-off countdowns are rounded to minutes
- Buttons that cannot be paid for yet look like a blueprint filling up, not like something switched off: clicking always works
- Power from the sphere that a world does not need drives its machines harder, up to 10 % per 100 units; the name plate shows it
- Home also ships what it hoards to worlds that need it and cannot make it
- The first plate pays the ore for the second furnace
- The time left for a panel follows the average pace of the launchers and stands still while paused
- The sphere's button shows the system from further away, clear of the buttons
- Endless research opens with the launcher and costs half as much; idle labs no longer hoard packs
- The hand weighs price against gain: no upgrade or ship that takes minutes to pay for, no clearing of a machine others lean on, and it gives up a blueprint that would take ages
- Light presses through the seams of the sphere as it closes; a closed panel, a ring or a chosen doctrine sends a wave through the system
- Worlds nobody has reached are dark planets instead of flat discs; from afar only surges carry a label
- Doctrines and panels have pictures of their own
- The beams of the ending leave the shell, and its clock stands still
- Surge and alignment buttons moved to the right edge, off the planets; price tags fill up with what is in stock
- The hand stays with one hint until the player acts; output shown in a machine's menu is averaged over a few seconds
- Small planets are drawn smoothly; the comet has a proper head and tails; removing a grown machine asks first
- The running research shows its name, blueprint costs are larger, settings say what they are set to
- The hand never runs dry: it works around a full research queue, the level cap, starving machines and empty lanes
- Recipes and buildings keep their place in the ring; a full research queue refuses instead of dropping the last entry
- Machines on the home world keep about a third of any material a blueprint waits for, so building no longer stalls the factory
- Deep space, star sails and the launcher need fewer packs
- The hand suggests faster labs, and moving a ship from an idle lane before buying one
- Hot grid doctrine is stronger; music layers come and go
- The star chart is laid out in rows and grouped by pack, with names under every technology and what it gives beside the cursor
- Building menu, lane card, settings and finale show names, larger text and pictures of what they are about
- Doctrine cards picture a small world living that way
- Only the machine or lane that is worst off raises an alarm; the others nod
- Pausing dims the sky and says so; buttons show their names when pointed at
- The finale clears the sky of instruments and frames the star with every settled world

### Fixed
- Giving up a blueprint in the tray while the menu of its place was open broke that menu; it now offers what else could stand there
- The countdown of the first panel started far too high
- The late game drew every world, seen or not, and a dotted line far beyond the screen before each alignment: frames near a planet take half as long, those before an alignment less than half
- The hand asks for ships on the lane the missing goods travel, not on the busiest one anywhere
- With a full tray the hand only shows what can be done; it no longer orders ships whose parts nobody makes, it moves one from another lane
- Holding the upgrade button orders a blueprint when it cannot be paid for; Escape right after a menu closed by itself no longer opens the settings
- Queued endless technologies no longer show their place where their level was; flares are felt through the closed sphere
- The name plate counts what the rings add; after the ending the title shows the player's own sphere
- The lane card holds still under the mouse; a loaded game lists goods that are out of stock
- The card in the star chart and the pointing hand no longer cover the names of technologies
- Recipes no longer cover each other on the faces of small worlds
- Someone who fills every slot early, or who only follows the hand, can no longer get stuck short of the ending
- Two quick clicks on "New system" no longer put a finished game out of reach
- Goods left on a world that no longer makes or uses them are shipped to where they are wanted
- The label of a boosted world no longer covers what its machines are short of; the time-lapse after time away stays quiet
- Banners from the title screen's demo system no longer show up in a new game
- The settings panel no longer grows to twice its height when opened again; Escape closes the lane card first
- Removing a machine or cancelling a blueprint gives everything back even when the store is full
- Loading a save continues exactly as the original would have, with blueprints half paid and ships under way
- Doctrine cards are centred every time; long stock numbers are no longer cut off late in the game
- Leaving a game frees its memory, and quitting leaves nothing behind
- Lane buttons step aside where lanes run together, so none covers another; the pointing hand no longer leaves the screen

## [0.2.0-alpha.2] - 2026-12-21

### Added
- The pointing hand traces the current goal back to whatever holds it up and shows the next order, including drags
- Lanes carry a button with ship count and load; goals for the first lane, motors and circuits
- Tests that give every order through real mouse and key events

### Fixed
- Clicking a bare vein now also opens the build menu; in alpha.1 the first miner could not be placed
- Saving a game without machines no longer reports an error

## [0.2.0-alpha.1] - 2026-12-21

### Added
- Playable from the first tap to the finished Dyson sphere, with a finale and endless research afterwards
- Orrery front end: semantic zoom, planet-face dial menus, star-chart tech tree, doctrine cards, lanes drawn by dragging
- Eight worlds, nine buildings, 22 items, 12 doctrines, comets, meteors, flares, alignments and surges
- Vector art, shaders, sound effects and five-layer music, all generated by scripts in `tools/`
- Chinese and English text; settings for volume, language, full screen and reduced motion
- Saves with checksum, rotation and fallback; time away is simulated on screen as a time-lapse
- Headless bots (novice, normal, expert), an off-screen capture tool and a new GdUnit4 suite
- Export presets for macOS, Windows and Linux

### Changed
- Every world has its own stockpile; goods move only along lanes
- Native economy solver is a deterministic fixed-step flow network that also plans freight
- Planets follow analytic orbits; the N-body solver drives the asteroid belt

### Removed
- Global resource pool, fuel stranding, wear and repair, 1–500× speed, station upkeep, ship log database, ECS add-on

# Rules for every screen

One page. A new screen follows it; a screen that doesn't is a bug. Helpers are in `src/ui/survival/run_ui.gd` (`RunUi`), prompts in `src/core/input/glyphs.gd`.

**Moving around**

- **A** does the lit thing. **B** goes back exactly one level: a dialog closes, a tab returns to the first tab, a screen returns to the one that opened it. B on the outermost screen leaves it the safe way (Pause resumes, the results screen goes to the main menu, the Field Terminal starts the next wave, but asks for a second press while the free card is still there).
- **Start** leaves everything at once: Pause and Tuning go back to the fight, the Terminal deploys.
- **LB / RB** change tabs or pages and wrap round. **X** and **Y** are extras, always named on the bottom row. Up and down move, left and right change a value.
- Something is always lit, and every lit thing can be left with the D-pad. A button that can't be used says why instead of vanishing.
- Anything that ends a run or throws something away asks first, with the safe answer lit.
- Menus use fixed buttons (`Glyphs.menu`, `Glyphs.hint`, `InputBindings.menu_pressed`). Fight prompts show the player's own (`Glyphs.play`, `Glyphs.say`). Never write a button's name straight on the screen.

**Sounds**

| When | Call |
|---|---|
| The cursor moves, a slider is scrubbed | `RunUi.tick()` |
| A value, tab or page changes | `RunUi.click()` |
| A does something | `Sfx.play_menu(&"menu_accept")` |
| B goes back, something is taken off | `Sfx.play_menu(&"menu_back")` |

**One name each**

| Say | Not |
|---|---|
| Health | HP, vitals |
| Capacity | cap, slots |
| Creds, always in full: 130 CREDS (`RunUi.creds`) | c, credits, salvage (salvage is only the reason you got them) |
| Active part, active | augment, ability, power |
| Passive | mod, perk |
| Mark, Mk I to III | level, tier |
| Track | doctrine, class |
| Field Terminal | shop, supply drop |
| Clinch, Snatch, Knife, Dropkick | grab, steal, strike, melee attack |
| Chinatown docks, Golden Dragon hotel, Red Teak camp, Test range | Range 7, docks, jungle |
| The enemy's name from his config ("Bruiser") | the file's name |

**Units.** Metres (m), kilograms (kg), watts (W), seconds (s), m/s. A space before the unit. Factors are ×1.20, changes are `was → now`, a gain has + and a loss has −. Times over a minute are 3:07.

**Reading it on the phone.** The canvas is 720 lines high on a 6.7-inch screen: 16 is the smallest size for anything a player needs, 20 and up for what they choose between. Two sizes of heading at most. Orange is lit, green is good or yours, amber-red is a warning, gold is rare; a plus, a minus or a word always says the same thing, so colour is never the only cue. Keep to `RunUi.SafeArea`, which holds the camera cutout and the player's own margin.

**Cost.** A screen changes its text when the thing behind it changes, never every frame. No timers or `_process` on a hidden screen. One full-screen wash at most. HUD parts call `queue_redraw()` only when their value moved.

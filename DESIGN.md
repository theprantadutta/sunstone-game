# Sunstone — design system

**Carry the sun through Xibalba.** In Maya myth the sun descends into the
underworld each night and must cross it to rise again. The explorer carries
the Sunstone — that sun — down a winding causeway through the Houses of
Xibalba: Gloom, Knives, Cold, Jaguars, Bats, Fire. A run is a chain of nights;
each night ends at dawn. Three lanes and a resting thumb: swipe to change
lane, jump and slide; tap to flare the stone — light thrown far down the road,
jaguars frozen — at a cost in light, which is both your sight and what keeps
the pack behind you at bay.

The UI has three jobs: get you running instantly, keep the light and the way to
dawn readable at a glance, and make the end of a run land.

## The world — the codex comes alive where there is light

The road keeps its warm pigment as the sun goes down.

- A soft sight haze builds with distance as the stone drains. Its reach
  stays between 8 and 30 metres, with opacity capped at 0.86.
- Warm sunlight, cool shadows and a narrow rim define the runner. A soft
  contact shadow shrinks during jumps. The materials use no shadow maps.
- A gradient sky, scattered stars and layered silhouettes of distant
  temples give the horizon depth. The title sun and clouds sit behind the plaza.
- A tiled sun marks the starting position. Palms and scarlet flowers
  frame the road. Dappled light moves over the ground at dusk. The daytime
  shade fades as the stone takes over and cool light rises above the ridges.
- Flames, sun-drops, the Sunstone, eyes and lava remain bright in the dark.
- Each House has its own paving, road marks, curbs, scenery and drifting
  motes. A light paper grain on scenery stays fixed to the screen.

## Identity — the Codex

Menus take their shapes from Maya codices, the folding books scribes painted
on lime-stucco-coated bark paper, in black ink and red, divided into registers by
red rules, their words written in squared glyph blocks.

## Palette — codex pigments

| Name | Hex | Role |
|---|---|---|
| Stucco | `#E3D5BA` | the page (always with the bark-paper texture) |
| Ivory | `#F2E6D0` | title lettering, score and button labels |
| Light ochre | `#EBCB93` | HUD accents and sun hub highlight |
| Ink | `#1B1410` | linework, text on paper, the stamp edge under buttons |
| Cinnabar | `#B8322A` | register rules, page frames, danger |
| Ochre | `#E3A82F` | sun glyph and sun-drops |
| Gold | `#E8B65B` | meter marks and the way to dawn |
| Plum | `#201637` | score backdrops, callouts and outlines |
| Jade | `#6DC9BC` | wings on the title |
| Coral | `#EA8656` to `#BF4440` | primary buttons |
| Maya blue | `#3FA7B5` | painted temple bands in the world |
| Dusk | `#25204A` to `#C4605C` | title and icon sky, purple to rose |
| Night | `#0B0E24` | the dim behind an open page |

The launcher emblem uses the wordmark's cream sun, four inked ochre petals,
plum halo and 20 gold ticks. The teal, gold and teal wings are 45% shorter
to fit the square. The splash keeps the sun alone until the wings unfold.

## Type

- **Dela Gothic One** — headings, button words, big numbers. Heavy, carved.
- **Nunito** (variable, 900) — notes and row labels on paper.
- Sentence case. Plain verbs: "Run again", "Resume", "Home".
- Distances are also written in **Maya bar-and-dot numerals** (base 20, highest
  place on top) beside our own — on the best-distance slip and the results page.

## Shapes

- **Page** — stucco paper with a hand-cut edge and a double cinnabar frame.
  Opens like the screenfold: three leaves unfolding from the middle, creases
  fading as it lies flat.
- **Glyph block** — the squared, puffy cartouche glyphs are written in: rounded
  corners, gently bulging sides, thick ink outline, inner rule, dotted affixes.
  Every button is one. It stands on its own ink edge and stamps down into it.
  Primary buttons have coral enamel and ivory lettering. Secondary buttons keep paper and ink.
- **Rule** — a freehand cinnabar line between registers of a page.
- **k'in** — the Maya sun/day sign, a four-petalled flower in a round cartouche.
  The brand mark, the light meter, the sun-drop, the settings "on" state.
- Lines waver like a scribe's hand, but steadily (seeded) — never boiling.

## Layout

The live 3D world is always the background.

- **Title** pairs a winged sun and raised lettering with the explorer on
  the temple plaza. The coral Run button sits above the best score and
  the six menu glyphs. The balance and settings sit in the top corners.
- **HUD** groups the night, House and metres on the left, with sun-drops
  and pause on the right. The central sun meter has twenty gold marks.
  Low light triggers a red pulse and the pack's eyes open as it closes in.
  A gold track shows progress to dawn. House names appear below the track
  and fade before the next stretch of road.
- **Results:** a page unfolds: the night and House it ended in, what ended the
  run, the distance in both numeral systems, sun-drops gathered, best, then Run
  again / Home.

## Motion

The splash sun settles into the title as jade wings unfold. The camera sweeps
around the runner at launch, looks into curves and follows part of a jump.
Sun-drop counts pop on collection. The results page unfolds before the
distance is counted out. Buttons press into their rims.

The knees and scarf bend on a weighted skeleton. A collected sun-drop
scatters stars and sends a glint to the counter. The score updates at contact.
Battery saver disables both pickup effects.

## Copy

Death causes are specific: "Ran into a stela", "Tripped over a low wall",
"Hit a stone lintel", "Fell into a pit", "Caught by a jaguar in the dark",
"The light went out, and the pack caught him". Hints name the move at the
moment it's needed: "Swipe up to jump", "Swipe down to slide under", "Tap to
flare: the light reaches far ahead, but it costs light".

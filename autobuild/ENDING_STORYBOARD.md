# Ending storyboard (PT17-5, REVIEW)

The match end sequence, as built in `godot/game/match/end_sequence.gd` (`SHOTS`, `plan`), `end_set.gd`
(the two sets, roles by slot) and `end_flow.gd` (casting, props held in the hands). One frame per shot,
for both families winning at 2v2, 3v3 and 4v4: `autobuild/slice/ending_board.png` (the frames are in
`autobuild/frames/pt17_5/final/`).

Slots: 0 dad, 1 mom, 2 daughter, 3 son. The gag belongs to the slot, not the body: with Kid Swap on
(`ArtTheme.member_for`, PT15-2) the body in slot 2 or 3 changes and the gag stays.

Every position is a pure function of the scene time (D2, PT13-5). Each shot is a hard cut to a fixed
camera (in its set's frame) with a slow push-in. No captions over the shots; the words are on the front page.

| # | Time (full family) | Set | Who (slot) | Gag in one line | Props | Camera |
|---|---|---|---|---|---|---|
| L-A | 0-3 s | losers' kerb | dad (0), mom (1) | Dad sits on a moving box, head bowed, sobbing into both hands held 3.6-5 cm in front of his face, fingers up (PT19-5: never in it), two quick heaves of the shoulders and a pause, pale-blue tears dripping from under his hands; his noodle cup on the pavement beside his box (PT19-5); a "DAD - OFFERS" sign hangs on a string round his neck, over his forearms (PT18-3, PT19-5); mom runs a yard sale behind a table, presenting it with one arm | folding table, microwave ("10" tag) and toaster ("2" tag) on it, floor lamp beside it ("5" tag), a box under it and a pile of boxes behind (PT19-2), "YARD SALE" card, noodle cups, neck sign, tears, SOLD sign, hydrant, mailbox | eye at kerb height in front of both, 2.7 m back, pushes in 0.3 m |
| L-B | 3-6 s | losers' kerb | daughter (2), son (3) | Son holds one noodle on a stick over the burning bin; daughter holds an upside-down piggy bank out in front of her chest by its flanks, head bowed to it, shaking it (PT18-3: was over her head, where it went into her crown); PT19-5: five gold coins drop out of the slot one after another from 0.75 s, 0.35 s apart, each tumbling as it falls, bouncing twice on the pavement with a clink at its first landing, and coming to rest flat, spread out in front of her | bin fire (animated flames and smoke, PT15-15), stick and noodle, piggy bank (the Sketchfab model, upside down, a slot added on its back, sized to her palms' gap), five shiny gold coins (Sketchfab model, metallic) | in front of both, 2.7 m back |
| W-A | 6-9 s | winners' yard | dad (0), mom (1) | Dad lies on his back on the cash pile sweeping arms and legs (a money angel), chin a little down and his head turned toward the camera (PT18-5), in his bling: two gold chains on his chest (one with a medallion; lower on his chest while he lies), big sunglasses with a gold brow bar, a gold watch on his left wrist (PT18-4, on him in the photo too); mom fans herself with a fan of notes and sways side to side, smug | the bundle pile, fan of five notes, gold chains, gold watch | high, 3 m from the pile, looking down onto it |
| W-B | 9-12 s | winners' yard | daughter (2), son (3) | Daughter sits on a throne of stacked cash bundles (PT19-6, replacing the gold tub): legs crossed (right knee over the left thigh, the shins making a V), sunglasses on, her left hand on the crossed knee, fanning her face with a fan of notes in her right hand; son stands facing the camera and makes it rain: a fat bundle across his left palm, its note face tipped toward the camera (PT18-5), his right hand picking a single note off its top and flicking it out to his right, steadily, twice every 0.6 s; each note pops up a little, then spins, sways and rocks down on its own path (its randomness from the match seed, the same on every machine and replay) and lies where it lands, a pile growing round his feet on his right, notes overlapping and lying on each other (PT19-6) | the cash throne (the gameplay bundle stacked: a 3-bundle seat block, an arm either side, a back of five layers with a stepped crest), sunglasses, fan of notes, held bundle, single notes | from the yard, high and further back, both in the middle of the frame |
| PHOTO | 12-13 s | winners' yard | every winner in the roster | The family in a row in front of their house, sunglasses on, each in its own swagger pose (PT18-4): dad hands on hips (chains and watch on show), mom her fan of notes held high and her other hand on her hip, daughter arms crossed, son his fan at his chest and his left hand out, palm up, presenting a 4-3-2-1 pyramid of bundles standing beside him (the yard's other piles hidden while the row is up, PT18-5); a white flash and a shutter sound at 12.5 s | fans of notes (mom, son), sunglasses, the cash pyramid, small bundle stacks, potted plants | straight on, chest height, 1.7 m back |
| page | 13-16 s | — | — | The front page (PT17-6 rebuilds it); its photo is the frame grabbed at the flash | — | — |

Space (or a pad's A) skips after 3 s; on the page Enter does too; a held page goes on by itself 30 s
after it opens (PT17-1).

## On the suburban map (PT30-3)

The same gags, clips and timing in the map's own places and cameras (`godot/game/match/end_stage.gd`): L-A and L-B out on
the road before the losers' shut gates, W-A on the winners' front lawn, W-B on their front path before the door, PHOTO in a
row before the house itself (no brick wall). The table above is the house's.

## Drop rule (smaller families)

- The ending shows each family's match roster: the members for seats 0 .. team_size-1. 2v2 = dad, mom;
  3v3 = dad, mom, daughter; 4v4 = all four.
- Shot A of each family holds its two adults' gags, shot B its two kids'. A member not in the roster drops
  out with their gag; the camera slides so the one left is in the middle (`plan`, the shot's `focus`).
- A shot with nobody left is dropped and the others keep 3 s each: the page opens earlier (`page_at`,
  derived from the shot list). So 2v2 plays L-A, W-A, PHOTO and opens the page at 7 s; 3v3 and 4v4 play
  all five and open it at 13 s.
- The photo always shows the winners' whole roster, centred.

## What is not in it any more

The cash cannon (and PT17-5's leaf blower, PT18-4), victory laps, skimming, slump, sulk, the pool throw and the cash rain are gone (PT17-5). The gold tub is gone (PT19-6: the daughter's cash throne).
Nobody walks or runs in this ending; if a later shot adds a walker it takes `FigureAnimator.rate_for`, the
same playback rule as a match.

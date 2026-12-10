# PRO-8000: user manual

For PRO-8000 0.10.5, an alternative firmware for the Behringer PRO-800, flashed through the synth's own bootloader.
It's an independent project, not affiliated with Behringer or Music Tribe. It exists because Music Tribe, Behringer's
parent company, published [PRO800-Firmware-Packer](https://github.com/MusicTribeOpenSource/PRO800-Firmware-Packer):
the main-board
[schematic](https://github.com/MusicTribeOpenSource/PRO800-Firmware-Packer/blob/main/Schematics/PRO800_Main_Schematics.pdf),
the chip's memory layout, and the packer that turns a firmware image into an update the bootloader accepts.

> [!WARNING]
> **Wildly experimental.** A hobby project, built and tested on a single synth. It replaces the PRO-800's firmware,
> drives its analog circuits directly and rewrites its patch memory. Use it entirely at your own risk: it comes as
> is, without warranty of any kind (see [LICENSE](LICENSE)), and the authors accept no liability if it harms your
> synth, your patches or anything connected to it. Flashing unofficial firmware may also void the synth's warranty.
> Back up your patches first, and know the way back:
> [Updating, recovery and going back to stock](#updating-recovery-and-going-back-to-stock).

PRO-8000 replaces the stock PRO-800 firmware. Same front panel, different engine:

- two layers (split, stack or by MIDI channel);
- two LFOs per layer with nine shapes (a programmable step pattern and noise among them), clock sync and per-voice
  retrigger;
- four envelopes per voice (ADSR, DAHDSR or cycling for a count of cycles, from key down or key up, timed in seconds
  or note values, three curves);
- a 16-route mod matrix per layer;
- a step sequence per patch, played from a key and transposed by it, with up to four automation lanes;
- autotune that keeps every oscillator within about a cent;
- a browser editor.

The stock sequencer and arpeggiator are gone; their buttons do other jobs now.

## The panel at a glance

| Control | What it does now |
|---|---|
| Knobs | As printed, with a few changes. LFO FREQ / LFO AMOUNT edit LFO 1 or LFO 2. With Shift (Sync Source) held, the filter ADSR knobs edit Env 3, the amp ADSR knobs Env 4, and the other knobs secondary values (see Shift). |
| FREQ A / FREQ B | Their tuning mode is per oscillator and layer; hold Seq 1 or Seq 2 while turning a FREQ knob, and the knob's quarter picks its mode, bottom to top: `SEnI` semitones, `OCt` octave, `FrEE` free, `FIHd` fixed. |
| Waveform, Sync, PMOD and LFO routing buttons | As printed. Each press shows what the button now does for a second: an oscillator's three waves in fixed places, saw, tri, square (`A.St_` is A's saw and tri, `b.__q` B's square alone, `A.oFF` none); the others `SY` sync, `PA` / `PF` poly-mod to Freq A / Filter, `Fr` / `FL` / `PU` LFO routing, with `.on` or `.oF`. It shows what sounds: a loaded patch's setting until that button is pressed. Not over a menu, a save or MOD ASSIGN. |
| FINE | Oscillator B, ±100 cents, centre = in tune; the display shows cents. |
| Keyboard-tracking switch | Keyboard tracking, as printed: off, half, full. A loaded patch's setting holds until you move the switch. |
| Sync Source | **Shift**: hold it, or press it twice quickly to latch it (LED on; twice again to release). |
| Sync Clock | The clock: tap the tempo (its LED blinks on the beat of whichever clock is in use, unless turned off in the system menu), hold it to restart the bar, Shift + press to cycle the clock source. Right after a tap, while `tAP` or the tempo shows, VALUE sets the tempo a BPM at a time (Shift: ten). |
| LFO Shape button | Steps to the next shape at every press: `trI`, `PULS`, `SA.UP`, `SA.dn`, `SInE`, `S-H`, `drFt`, `StEP`, `nOIS`. |
| VALUE knob | Changes the setting on the display: patch number, menu value, mod depth, the shape just after pressing LFO Shape, the tempo just after a tap on Sync Clock, or a knob's value while it shows (a tenth at a time, see Fine adjustment). |
| Seq 1 / Seq 2 | Choose the layer the knobs edit (LED); hold one while turning FREQ A or B to change that oscillator's tuning mode. |
| Arp Up-Dn | Choose LFO 1 or LFO 2 for the LFO knobs, the shape button and the LFO routing buttons (LED lit = LFO 2). |
| Arp Assign | MOD ASSIGN: the mod matrix (LED blinks while assigning: slowly while it waits for a source, fast once it has one). |
| Preset | Preset mode (a patch loaded) ↔ manual mode (the panel is live). |
| Rec | Save (blinks, choose the slot, Rec again). Hold Rec and press Seq 1: record sequence steps from MIDI (`rSEq`, see Sequencer). |
| Perf | Hold it (0.6 s) to load the init sound: one sawtooth, filter open, velocity on the volume and the cutoff, or your own init patch (see Settings menu → System menu). A tap only shows `HoLd`. |
| Settings | Opens the settings menu (keys 0-9). Held (0.6 s), or Shift + Settings: the system menu (`SYS`, the LED blinking). |
| Tune | Autotune (about 25 s, silent). |

The display shows a knob's value while you turn it, in real units where it has one:

| Knob | Shows | Range and curve |
|---|---|---|
| FREQ A / B | depends on tuning mode | semitones: ±36 in steps; octave: ±3 octaves; free: continuous ±36 semitones, shown in tenths; fixed: C1-C8 |
| FINE | cents | ±100 |
| M TUNE | Macro 1, signed (`-45`, `  12`) | −99..99, 0 in the middle |
| CUTOFF | Hz; with a point from 1 kHz on, kHz (` 737`, ` 1.24`, ` 16.7`) | 16 Hz-16.7 kHz, exponential |
| FIL ENV AMT | semitones, signed (`-4.5`, `  18`) | ±72, squared: fine near the centre (25 % from the centre = 4.5, half = 18) |
| PMOD FIL ENV | semitones (` 3.00`, ` 12.0`) | 0-48, squared (a quarter = 3, half = 12) |
| LFO FREQ | Hz (` 1.60`), or the clock division when synced | 0.05-51 Hz, exponential |
| GLIDE | time constant (` 150` ms, ` 1.25` s), `OFF` at the bottom | 2 ms-2 s |
| Envelope times | ms / s (see Envelopes) | |
| PW A / B | 0-99 | the pulse is high for 5-95 % of the cycle, 50 a square; LFO → PW and routes can push it past 95 % to silence (at the bottom it stays a thin pulse: the oscillator's narrowest) |
| everything else | 0-99 | |

Each layer stores a separate mode for FREQ A and FREQ B. The modes are **Semitones** (the original ±36-semitone
range in one-semitone steps), **Octave** (−3 to +3 octaves in octave steps), **Free** (continuous ±36 semitones; the
display shows tenths, ` 12.3`, and follows the knob while it shows),
and **Fixed** (continuous C1-C8, independent of played notes). Fixed mode still responds to pitch bend and pitch
modulation. Its display shows the equivalent frequency in Hz or kHz. Mode changes are saved with the patch.

A digit display can't show a plus sign, so positive values have none. A dot after the value means the knob hasn't
**picked up** the stored value yet. Turn it past the stored value (or onto it) and it takes over. A knob that isn't
turned never takes over, however close it rests, so a value set finer than the knob (with VALUE, from the web page or a
controller) stays until you touch it; one resting on its value takes over at the first turn. This happens:

- after loading a patch;
- after switching layer, LFO or envelope;
- after editing from the web page.

**Pickup off** (Shift + PMOD FIL ENV, `P.UP` → `OFF`; or the web page's System tab, or `pro800 set pickup off`): a
knob waiting like this takes over as soon as you move it, and the value jumps to where the knob is, as on the stock
firmware. The dot still shows until you move it. It's a system setting that survives power-off (stored about a second after the last change, see Settings menu); pickup
is the default.
Either way, a knob that was busy with something else (under Shift, in MOD ASSIGN, on the envelope page, during Seq +
FREQ) waits from where it is when that ends, so letting go moves nothing; move it after and it takes over.

**Fine adjustment:** while a knob's value is on the display (1.5 s after the last touch, or as long as the system menu's
key 9 keeps it), turn VALUE: each click cycle moves that value a tenth (` 53.4`), and the value stays on the display
while you turn. A knob in Free tuning moves a tenth of a semitone; a stepped one (FREQ in Semitones or Octave, a synced
LFO FREQ, an envelope time in note values) a step; a value in other units (Hz, times, semitones) the same tenth of a
0-99 unit (1/990 of the knob's travel), so its text may not change at every click. It works on the value the display
shows, the stored one if the knob is waiting with a dot, and on the edit layer. The knob then waits until you turn it. A
save keeps the tenth. In preset mode this takes VALUE from the patches while the value shows; holding Shift + VALUE
still steps ten patches. A latched Shift leaves VALUE to the value: latch it while a value shows and keep adjusting
that, or latch it and adjust Env 3 / 4 from the ADSR knobs. Not in a menu, a save or MOD ASSIGN, and not for M VOL (it
isn't stored). The display goes back to whole numbers when you next touch the knob.

## Playing

Play over USB MIDI or the 5-pin MIDI IN socket, on any channel, or on one: Shift + NOISE (`CHnL`) sets the MIDI
channel, `ALL` (the default) or 1-16, also on the web page (Sound tab, by CC A / B) and with `pro800 set midi-channel`.
It's a system setting, kept when you load patches and stored about a second after the last change (see Settings menu). In the layer modes that play by channel it's the first of their
channels: channel mode plays layer 1 on it and layer 2 on the next, `8CH` voices 1-8 on it and the seven after,
`nPE` takes it as the lower zone's master and the channels after it as the members (set 1, these are the channels in Layers below).
Notes, controllers, bend, pressure and program changes on other channels are ignored; clock and SysEx aren't. Pitch bend is ±2 semitones by default (Settings key 7, per patch). The mod wheel adds LFO 1 depth and is also a mod
source. Aftertouch is a mod source too, and it's per voice: poly pressure (the Move's pads send it) moves only the
voice playing that note; channel pressure moves them all. In channel mode (`CHAn`) each channel's bend, mod wheel,
pressure and sustain pedal reach only the layer it plays; in `8CH` each channel's bend, pressure and CC 74 reach
only its voice, and in MPE each note's reach only that note (see [MPE](#mpe)). The firmware follows MIDI clock
(Start, Stop, Continue, Song Position and Clock) for LFO sync.

The 5-pin MIDI IN socket (from 0.7.6) takes the same notes, controllers, pressure, bend, program changes and clock,
so a keyboard with a MIDI out plays the synth without a computer. SysEx (the web page, the tool, updates) needs USB.
A burst of MIDI over USB is never lost: while the synth is busy, the computer waits. During Tune incoming notes are
discarded, and the clock keeps running.
The USB socket is a device port, so a USB-only keyboard needs a computer or a USB MIDI host box in between (or the
web page's MIDI router).

- **Sustain pedal** (CC 64): keys let go while it's down keep sounding (and keep a sequence running) until it's
  released.
- **Program change** 0-127 picks patch 1-128 (an empty one: the init sound). Bank select is ignored. During a save it's
  ignored, so the sound you're storing stays.
- **Controllers** set knobs on the layer the channel plays (layer 2 for channel 2 in channel mode), else the layer
  you're editing (from 0.10.0 a knob layer 2 takes from layer 1, as linked, sets layer 1's, as its knob does); the
  knob then picks up as after loading a patch. This is the default **CC map**; from 0.10.0 you can make your own
  (below):

| CC | Knob | CC | Knob | CC | Knob |
|---|---|---|---|---|---|
| 5 | Glide | 21 | Noise | 29 | PMOD filter env |
| 14 | FREQ A | 22 | Filter env amount | 30 | PMOD osc B |
| 15 | FREQ B | 23-26 | Filter A / D / S / R | 31 | M TUNE (Macro 1) |
| 16 | FINE | 27 / 28 | LFO 2 rate / amount | 70 / 72 / 73 / 75 | Amp S / R / A / D |
| 17 / 18 | PW A / B | 71 | Resonance | 76 / 77 | LFO 1 rate / amount |
| 19 / 20 | Level A / B | 74 | Cutoff | 85-88, 89-90 + 102-103 | Env 3, Env 4 A / D / S / R |

The display shows a controller's value as it shows its knob's, except while Settings, a save or MOD ASSIGN is using it.
CC 74 also feeds the `Timbre` mod source, for routes. In the `8CH` and `nPE` modes it's Timbre only, per voice (in MPE per note), and leaves the Cutoff knob alone: an MPE keyboard sends it for each note. Up to 0.9.3 CC 74 never reached cutoff, though this table said it did. If CC A or B is set to 74, it's that source and Timbre, and not the knob.

**NRPN** (0.10.0) reaches every parameter in the table below, the buttons and settings included: CC 99 (the NRPN's
MSB) says which layer, CC 98 (its LSB) which parameter, then CC 6 sends the value (and CC 38 its fine part). The layer:
0 the layer the channel plays in channel mode, else the one you're editing; 1 layer 1, 2 layer 2, 3 both. A
parameter of the patch or both layers ignores it, and one layer 2 takes from layer 1 (linked) sets layer 1's, as its
knob does. A knob takes CC 6 as a share of its travel (0-127, the top its end) and CC 6 with CC 38 as 14 bits (0-16383);
a macro offset is centred at 64 (8192); the rest take CC 6 as their number, as listed, kept to their range, and ignore
CC 38. CC 96 / 97 step the value up / down. An RPN (CC 101 / 100) deselects the NRPN; from 0.10.6 two RPNs are read,
for MPE: the bend range and the zones (see [MPE](#mpe)), and the others change nothing. The CCs these use (6, 38, 96-101) are NRPN's even
if CC A or B is set to one of them. The display shows a knob's value as the knob would, and the others' name for half
a second, then their value (on / OFF for a button). The numbers are fixed from 0.10.0 on; `pro800 nrpn list` prints
them, and `pro800 nrpn cutoff 8000 --layer 2` sends one. System-wide settings (MIDI channel, clock, CC A / B, pickup,
the init patch) aren't reachable: they'd cut the controller off or write the memory on every message.

**Your own CC map** (0.10.0): any CC can set any parameter in the table below, on the edit layer (in channel mode the
channel's), layer 1, layer 2 or both: the web page's System tab (Controllers), `pro800 cc-map set 20 "shape 2" --layer
1`, or a file. A knob takes the CC as a share of its travel, a macro offset centred at 64, a button is on from 64, and
a setting with a list of values spreads them over the CC's range (layer mode: 0-21 off, 22-42 split...). A CC marked
fine sets the low 7 of the parameter's 14 bits and keeps the rest as they are (a knob or a macro offset), as stock's
80 + i: after the coarse CC it's that CC's fine part, and alone it nudges the value. CC 0 1 6 32 38 64 96-101 120-127 keep their meaning and can't be mapped; CC A and B take their CCs first. The
map is system-wide (a format leaves it), stored a second after a change; `pro800 cc-map reset --yes` or the page's
Default map brings the table above back. A map travels as JSON: Export and Import on the page, `pro800 cc-map export
<file>` and `import <file> --yes` (an import replaces the whole map; a file with any mistake is refused whole). The
page's **Stock map** loads the stock PRO-800's numbers (a parameter on CC 8 + i, its fine part on 80 + i, the buttons
from 48), for controller templates made for it; set CC A off 11 to have its Freq B there. Parameter list (or
`pro800 nrpn list --csv`) gives every NRPN number for a controller editor.

<!-- BEGIN PARAMS (tools/gen_params.py) -->

| Id | Name | What | Values | Display |
|---|---|---|---|---|
| 0 | `amp-rel` | Amp release (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 1 | `amp-sus` | Amp sustain (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 2 | `amp-dec` | Amp decay (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 3 | `amp-att` | Amp attack (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 4 | `fil-rel` | Filter release (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 5 | `fil-sus` | Filter sustain (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 6 | `fil-dec` | Filter decay (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 7 | `fil-att` | Filter attack (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 8 | `resonance` | Resonance (both layers) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 9 | `fil-env-amt` | Filter env amount (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 10 | `freq-a` | Freq A (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 11 | `freq-b` | Freq B (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 12 | `fine` | Fine (B) (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 13 | `a-pw` | PW A (both layers) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 14 | `b-pw` | PW B (both layers) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 15 | `a-level` | Level A (both layers) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 16 | `glide` | Glide (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 17 | `lfo-freq` | LFO 1 rate (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 18 | `lfo-amount` | LFO 1 amount (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 19 | `macro1` | Macro 1 (M TUNE) (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 21 | `b-level` | Level B (both layers) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 22 | `pmod-osc-b` | Poly-mod osc B (both layers) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 23 | `pmod-fil-env` | Poly-mod filter env (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 24 | `cutoff` | Cutoff (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 25 | `noise` | Noise (both layers) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 26 | `env3-att` | Env 3 attack (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 27 | `env3-dec` | Env 3 decay (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 28 | `env3-sus` | Env 3 sustain (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 29 | `env3-rel` | Env 3 release (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 30 | `env4-att` | Env 4 attack (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 31 | `env4-dec` | Env 4 decay (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 32 | `env4-sus` | Env 4 sustain (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 33 | `env4-rel` | Env 4 release (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 34 | `lfo2-rate` | LFO 2 rate (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 35 | `lfo2-amount` | LFO 2 amount (per layer) | 0-16383 (CC 6 alone: 0-127) | as its knob |
| 36 | `button a-saw` | Osc A saw (both layers) | 0 off, 1 on | `A.SA` |
| 37 | `button a-tri` | Osc A triangle (both layers) | 0 off, 1 on | `A.tr` |
| 38 | `button a-square` | Osc A square (both layers) | 0 off, 1 on | `A.SQ` |
| 39 | `button b-saw` | Osc B saw (both layers) | 0 off, 1 on | `b.SA` |
| 40 | `button b-tri` | Osc B triangle (both layers) | 0 off, 1 on | `b.tr` |
| 41 | `button b-square` | Osc B square (both layers) | 0 off, 1 on | `b.SQ` |
| 42 | `button lfo-pw` | LFO 1 to PW (both layers) | 0 off, 1 on | `L.PU` |
| 43 | `button lfo-freq` | LFO 1 to pitch (both layers) | 0 off, 1 on | `L.Fr` |
| 44 | `button pmod-freq-a` | Poly-mod to freq A (both layers) | 0 off, 1 on | `P.FA` |
| 46 | `button lfo-filter` | LFO 1 to filter (both layers) | 0 off, 1 on | `L.FL` |
| 47 | `button pmod-filter` | Poly-mod to filter (both layers) | 0 off, 1 on | `P.FL` |
| 48 | `button unison` | Unison (both layers) | 0 off, 1 on | `UnI` |
| 51 | `button sync` | Sync (both layers) | 0 off, 1 on | `SYnC` |
| 52 | `layers` | Layer mode (the patch) | 0 off, 1 split, 2 stack, 3 channel, 4 8ch, 5 mpe | `LAYr` |
| 53 | `split` | Split note (the patch) | 0 to 127 | `SPLt` |
| 54 | `layer-voices` | Layer 1's voices (the patch) | 0 to 7 | `Lr.Uo` |
| 55 | `keytrack` | Filter keytracking (the patch) | 0 off, 1 half, 2 full | `trAC` |
| 56 | `lfo-sync` | LFO 1 sync (the patch) | 0 free, 1 clock | `L1.SY` |
| 57 | `lfo-trigger` | LFO 1 retrigger (the patch) | 0 free, 1 first, 2 every, 3 voice, 4 one-shot, 5 one-shot-voice | `L1.tr` |
| 58 | `lfo-delay 1` | LFO 1 delay (the patch) | 0 to 99 | `L1.dL` |
| 59 | `lfo-fade 1` | LFO 1 fade (the patch) | 0 to 99 | `L1.FA` |
| 60 | `lfo-cycles` | LFO 1 one shot's cycles (the patch) | 1 to 99 | `L1.Cn` |
| 61 | `lfo2-sync` | LFO 2 sync (the patch) | 0 free, 1 clock | `L2.SY` |
| 62 | `lfo2-trigger` | LFO 2 retrigger (the patch) | 0 free, 1 first, 2 every, 3 voice, 4 one-shot, 5 one-shot-voice | `L2.tr` |
| 63 | `lfo-delay 2` | LFO 2 delay (the patch) | 0 to 99 | `L2.dL` |
| 64 | `lfo-fade 2` | LFO 2 fade (the patch) | 0 to 99 | `L2.FA` |
| 65 | `lfo2-cycles` | LFO 2 one shot's cycles (the patch) | 1 to 99 | `L2.Cn` |
| 66 | `lfo-restart` | A sequence's LFO restarts (the patch) | 0 steps, 1 keys | `L.rS` |
| 67 | `bend` | Bend range (the patch) | 1 to 12 | `bEnd` |
| 68 | `detune` | Unison detune (the patch) | 0 to 100 | `dEtU` |
| 69 | `unison-voices` | Unison voices (the patch) | 2 to 8 | `Un.Uo` |
| 70 | `drift` | Drift (the patch) | 0 to 99 | `drFt` |
| 71 | `scale` | Scale (the patch) | 0 off, 1 major, 2 minor, 3 dorian, 4 phrygian, 5 lydian, 6 mixolydian, 7 harmonic-minor, 8 pentatonic-major, 9 pentatonic-minor, 10 blues, 11 whole-tone, 12 chromatic | `SCAL` |
| 72 | `root` | Scale root (the patch) | 0 C, 1 C#, 2 D, 3 D#, 4 E, 5 F, 6 F#, 7 G, 8 G#, 9 A, 10 A#, 11 B | `root` |
| 73 | `link amp-env` | Layer 2 takes the amp envelope from layer 1 (the patch) | 0 off, 1 on | `Ln.EA` |
| 74 | `link filter-env` | Layer 2 takes the filter envelope from layer 1 (the patch) | 0 off, 1 on | `Ln.EF` |
| 75 | `link env3` | Layer 2 takes Env 3 from layer 1 (the patch) | 0 off, 1 on | `Ln.E3` |
| 76 | `link env4` | Layer 2 takes Env 4 from layer 1 (the patch) | 0 off, 1 on | `Ln.E4` |
| 77 | `link lfo1` | Layer 2 takes LFO 1 from layer 1 (the patch) | 0 off, 1 on | `Ln.L1` |
| 78 | `link lfo2` | Layer 2 takes LFO 2 from layer 1 (the patch) | 0 off, 1 on | `Ln.L2` |
| 79 | `link filter` | Layer 2 takes the filter from layer 1 (the patch) | 0 off, 1 on | `Ln.FL` |
| 80 | `arp-range` | Arp range (octaves above) (the patch) | 0 1, 1 2, 2 3 | `Ar.rA` |
| 81 | `arp-extend` | Arp added notes (the patch) | 0 none, 1 octave, 2 fifth, 3 seventh, 4 ninth | `Ar.Ad` |
| 82 | `arp-chaos` | Arp Chaos (the patch) | 0 to 99 | `CHAo` |
| 83 | `shape 1` | LFO 1 shape (per layer) | 0 tri, 1 square, 2 ramp-up, 3 ramp-down, 4 sine, 5 sh, 6 drift, 7 steps, 8 noise | `SH.L1` |
| 84 | `shape 2` | LFO 2 shape (per layer) | 0 tri, 1 square, 2 ramp-up, 3 ramp-down, 4 sine, 5 sh, 6 drift, 7 steps, 8 noise | `SH.L2` |
| 85 | `lfo2-dests pitch` | LFO 2 to pitch (per layer) | 0 off, 1 on | `L2.Fr` |
| 86 | `lfo2-dests filter` | LFO 2 to filter (per layer) | 0 off, 1 on | `L2.FL` |
| 87 | `lfo2-dests pw` | LFO 2 to PW (per layer) | 0 off, 1 on | `L2.PU` |
| 88 | `voice` | Voice mode (per layer) | 0 poly, 1 mono, 2 legato | `UOIC` |
| 89 | `priority` | Note priority (per layer) | 0 last, 1 low, 2 high | `PrIO` |
| 90 | `macro 1` | Macro 1 offset (per layer) | -99 to 99 | `nAC1` |
| 91 | `macro 2` | Macro 2 offset (per layer) | -99 to 99 | `nAC2` |
| 92 | `osc-tune a` | Freq A's tuning (per layer) | 0 semitones, 1 octave, 2 free, 3 fixed | `tU.A` |
| 93 | `osc-tune b` | Freq B's tuning (per layer) | 0 semitones, 1 octave, 2 free, 3 fixed | `tU.b` |
| 94 | `env-mode amp` | Amp envelope mode (per layer) | 0 adsr, 1 dahdsr, 2 cycle, 3 cycle 8bar, 4 cycle 4bar, 5 cycle 2bar, 6 cycle 1bar, 7 cycle 1/2, 8 cycle 1/4., 9 cycle 1/4, 10 cycle 1/4T, 11 cycle 1/8., 12 cycle 1/8, 13 cycle 1/8T, 14 cycle 1/16., 15 cycle 1/16, 16 cycle 1/16T, 17 cycle 1/32 | `En.A` |
| 95 | `env-up amp` | Amp envelope key-up trigger (per layer) | 0 off, 1 on | `tr.A` |
| 96 | `env-tempo amp` | Amp envelope times in note values (per layer) | 0 off, 1 on | `tI.A` |
| 97 | `env-curve amp` | Amp envelope curve (per layer) | 0 analog, 1 linear, 2 swell | `CU.A` |
| 98 | `env-count amp` | Amp envelope cycles (0 endless) (per layer) | 0 to 99 | `Cn.A` |
| 99 | `env-delay amp` | Amp envelope delay (per layer) | 0 to 99 | `dL.A` |
| 100 | `env-hold amp` | Amp envelope hold (per layer) | 0 to 99 | `Ho.A` |
| 101 | `env-mode filter` | Filter envelope mode (per layer) | 0 adsr, 1 dahdsr, 2 cycle, 3 cycle 8bar, 4 cycle 4bar, 5 cycle 2bar, 6 cycle 1bar, 7 cycle 1/2, 8 cycle 1/4., 9 cycle 1/4, 10 cycle 1/4T, 11 cycle 1/8., 12 cycle 1/8, 13 cycle 1/8T, 14 cycle 1/16., 15 cycle 1/16, 16 cycle 1/16T, 17 cycle 1/32 | `En.F` |
| 102 | `env-up filter` | Filter envelope key-up trigger (per layer) | 0 off, 1 on | `tr.F` |
| 103 | `env-tempo filter` | Filter envelope times in note values (per layer) | 0 off, 1 on | `tI.F` |
| 104 | `env-curve filter` | Filter envelope curve (per layer) | 0 analog, 1 linear, 2 swell | `CU.F` |
| 105 | `env-count filter` | Filter envelope cycles (0 endless) (per layer) | 0 to 99 | `Cn.F` |
| 106 | `env-delay filter` | Filter envelope delay (per layer) | 0 to 99 | `dL.F` |
| 107 | `env-hold filter` | Filter envelope hold (per layer) | 0 to 99 | `Ho.F` |
| 108 | `env-mode env3` | Env 3 mode (per layer) | 0 adsr, 1 dahdsr, 2 cycle, 3 cycle 8bar, 4 cycle 4bar, 5 cycle 2bar, 6 cycle 1bar, 7 cycle 1/2, 8 cycle 1/4., 9 cycle 1/4, 10 cycle 1/4T, 11 cycle 1/8., 12 cycle 1/8, 13 cycle 1/8T, 14 cycle 1/16., 15 cycle 1/16, 16 cycle 1/16T, 17 cycle 1/32 | `En.3` |
| 109 | `env-up env3` | Env 3 key-up trigger (per layer) | 0 off, 1 on | `tr.3` |
| 110 | `env-tempo env3` | Env 3 times in note values (per layer) | 0 off, 1 on | `tI.3` |
| 111 | `env-curve env3` | Env 3 curve (per layer) | 0 analog, 1 linear, 2 swell | `CU.3` |
| 112 | `env-count env3` | Env 3 cycles (0 endless) (per layer) | 0 to 99 | `Cn.3` |
| 113 | `env-delay env3` | Env 3 delay (per layer) | 0 to 99 | `dL.3` |
| 114 | `env-hold env3` | Env 3 hold (per layer) | 0 to 99 | `Ho.3` |
| 115 | `env-mode env4` | Env 4 mode (per layer) | 0 adsr, 1 dahdsr, 2 cycle, 3 cycle 8bar, 4 cycle 4bar, 5 cycle 2bar, 6 cycle 1bar, 7 cycle 1/2, 8 cycle 1/4., 9 cycle 1/4, 10 cycle 1/4T, 11 cycle 1/8., 12 cycle 1/8, 13 cycle 1/8T, 14 cycle 1/16., 15 cycle 1/16, 16 cycle 1/16T, 17 cycle 1/32 | `En.4` |
| 116 | `env-up env4` | Env 4 key-up trigger (per layer) | 0 off, 1 on | `tr.4` |
| 117 | `env-tempo env4` | Env 4 times in note values (per layer) | 0 off, 1 on | `tI.4` |
| 118 | `env-curve env4` | Env 4 curve (per layer) | 0 analog, 1 linear, 2 swell | `CU.4` |
| 119 | `env-count env4` | Env 4 cycles (0 endless) (per layer) | 0 to 99 | `Cn.4` |
| 120 | `env-delay env4` | Env 4 delay (per layer) | 0 to 99 | `dL.4` |
| 121 | `env-hold env4` | Env 4 hold (per layer) | 0 to 99 | `Ho.4` |
| 122 | `edit-layer` | The layer the panel edits (the panel) | 0 1, 1 2 | `Ed.Lr` |
| 123 | `lfo-select` | The LFO the panel edits (the panel) | 0 1, 1 2 | `L.SEL` |

<!-- END PARAMS -->

### MIDI out (0.10.0)

The synth sends MIDI on USB and, when you ask, on the rear THRU socket. Everything is off by default, and the THRU
socket passes the IN socket through as before. These are system-wide settings (stored a second after a change): the
system menu's key 8 (Arp Up-Dn steps through its six pages), the web page's System tab (MIDI out), or `pro800 set`.

| Page | Setting | Values | `pro800 set` |
|---|---|---|---|
| `dIn` | the THRU socket | `tHru` (the IN socket's messages, the default), `Out` (the synth's own), `nErG` (both merged) | `midi-socket thru\|out\|merge` |
| `nOtE` | notes out | `OFF`, `In` (the keys as they come in), `PLAY` (what the voices play) | `notes-out off\|keys\|played` |
| `CH.ou` | the out channel | `FoL` (follow the MIDI channel; 1 with `ALL`), 1-16 | `out-channel follow\|1-16` |
| `CL.ou` | clock out | `OFF`, `on` | `clock-out on\|off` |
| `Pt.CC` | knob moves out | `OFF`, `on` | `knob-cc on\|off` |
| `PC.ou` | program changes out | `OFF`, `on` | `pc-out on\|off` |

- **The THRU socket**: in `Out` the socket sends only the synth's messages; in `nErG` (merge) it passes on what comes in
  at IN, whole messages at a time, with the synth's own between them (a SysEx going through keeps the synth's waiting
  until its end; one IN leaves unfinished, a cable pulled mid-dump, is given up after 50 ms with nothing more).
  `Out` and `nErG` switch the hardware's own copy of IN off. Going back to `tHru`, the notes the socket sent get
  their offs first.
- **Notes out**: `In` sends the notes that come in (after the channel filter) on the out channel, never back to the
  port they came from: a keyboard on the IN socket goes to USB, a DAW's notes to the socket. `PLAY` sends what the voices
  play: the sequence's steps, the arp and chords, each note once however many voices play it (unison sends one). In
  channel mode layer 2 goes one channel higher; in the `8CH` and `nPE` modes each voice on its own channel, from the
  out channel. In `PLAY` a note out ends with the voices that play it (a patch load silences them); the panic
  (Shift + 0), CC 120 / 123, Tune, an update, a change of these settings, of the MIDI channel the out channel follows
  and of the layer mode end every note that went out, the keys' too, on the channel it went out on.
- **Clock out**: with the clock on Internal or SYNC IN, the synth's clock goes out, 24 a quarter note, with Start as
  clock out turns on and as a held Sync Clock restarts the bar, and Stop when the clock goes back to MIDI or clock out
  turns off. From SYNC IN each pulse is exactly 12 clocks as the tempo moves (a pulse that comes early sends the half
  beat's rest at once; with no pulse for a second the clock runs on at the last tempo). Following MIDI clock, it passes the clock (Start, Stop, Continue) on to the other port: USB's to the socket
  (`Out` or `nErG`), the socket's to USB. In `nErG` with the synth as the clock, the IN socket's clock is left out, so
  the receivers don't get two.
- **Knob moves out**: a knob that holds its value sends its CC from the CC map (its first, on the out channel;
  layer 2's one higher in channel mode) as it moves. A knob in pickup sends nothing until it takes over, so a DAW
  records only real moves. While a knob is moving (it sent in the last 0.3 s), a CC for its parameter coming in is its
  echo (a DAW's MIDI thru, its own values or late ones) and changes nothing: the knob keeps it and stays live. After
  that a CC sets the parameter as ever.
- **Program changes out**: a patch load sends its program change on the out channel; one a program change in loaded
  doesn't go back out.
- **CC A out / CC B out** are mod destinations (`CCo.A`, `CCo.b` in MOD ASSIGN): the sum of their routes, 0-127, goes
  out as a CC (12 and 13 by default; `pro800 set cc-out-a 20`, or the web page) when it changes, at most every 5 ms, and
  again on a new number. A CC with its own meaning (1, 6, 32, 38, 64, 96-101, 120-127) can't be one; the page warns
  when the number is in the CC map or is CC A / B's, as the synth would take it back in if a DAW echoes it. A free LFO
  streams from power-up with no note played (a layer with no note works out its routes for CC A / B out alone); an
  envelope moves with the most recent note. Use them to send the synth's LFOs, envelopes or the mod wheel to another
  synth.

A USB host that stops reading (Windows with no program on the port) doesn't hold anything up: after 100 ms the waiting
messages are dropped, and when it reads again the note offs it still owes go first, then everything as before. Nothing
sent while no host listened (the Start at power-up among it) is sent later: hold Sync Clock to start the receivers.

### Voice modes, drift, scale, morph

- **Voice mode** (per layer; Settings key 9 `UOIC`, or the web page): `POLY`, mono (`nono`: one voice, every new
  note retriggers the envelopes) or legato (`LEG`: one voice, retriggers only after all keys are up). In mono, Env 3
  and Env 4 start again from 0 on every new note, so a high sustain still sweeps (from 0.9.5; a route from them to the
  VCA can step there). The amp and filter envelopes do that with an attack of 30 ms or more, after a short fade so
  they don't click (see Envelopes). Note
  priority (web page): last, low or high note; it also applies to unison when it plays one line. In the two-layer modes,
  a layer in mono or legato (without unison) takes one voice and the other layer gets the other seven (from 0.8.3;
  otherwise four each).
- **Unison voices** (web page, per patch, 2-8, default 8; 0.9.5): how many voices each note takes with the Unison
  button on. In poly, as many notes play as fit: 2 voices play 4 notes, 3 or 4 play 2, 5 to 8 play one line. With
  3 voices, two voices stay silent. In mono or legato it's one line on that many voices. In the two-layer modes the
  notes fit in the layer's own voices, so with four each, 2 voices play 2 notes per layer and 3 or more play one line.
  Unison detune (Settings key 8 `dEtU`, Shift + M TUNE, or the web page's knob; 0-100 cents) spreads each note's voices.
  The Unison button shows `Un.on` / `Un.oF` (0.10.0).
- **Chord memory** (per layer, 0.10.0, as on the stock synth): hold 2 or more keys and turn Unison on: they're the
  patch's chord (`CHrd`), and from then on every key plays it, transposed, in place of the unison stack (no unison
  detune). One key or none held: plain unison, and the chord is gone. With Unison already on, the sustain pedal
  pressed over 2 or more keys takes them as a new chord too (a pedal over one key, or with Unison off, only
  sustains; it plays the held keys again with the new chord, for the pedal to hold). The keys held count with the
  pedal's, and the lowest is the root: in poly the keys sounding (the most recent ones when there are more keys than
  voices), in mono and legato the lowest 8 held. A chord plays at most as many notes as the layer has voices (8, or 4
  each in split and stack unless Layer 1's voices says otherwise): the top ones are left out.
  In poly each key takes a voice per chord note (a chord never steals its own; another key's voices are taken as
  ever, the oldest first), and a key struck again takes back its own voices; in mono and legato the line plays the
  chord on as many voices, legato moving it without a retrigger. In split each layer takes the keys held on it; in
  the per-channel modes (`8CH`, `nPE`) there's no chord. A sequence's step plays the chord from its note, unless the
  step has a Note 2 / Note 3 of its own (then those, plain); the arp walks the chord's notes from one key. Turning
  Unison off keeps the chord (a host's Unison on brings it back; the next press over held keys replaces it). It's
  saved with the patch; 0.9.5 and older play such a patch as plain unison. A scale snaps each chord note. The web
  page's Voice section shows the edit layer's chord as numbers and note names from C (type `0 4 7` to set one),
  with Capture (the keys held now) and Clear; `pro800 chord` does the same.
- **Chord voicing** (a mod destination, `CH.Uo`; in MOD ASSIGN the Unison button picks it without switching): moves
  each chord along a ladder of inversions. Each step up takes the lowest note, then the second lowest, to its first
  octave above the highest; down mirrors it (the highest, then the second highest, below the lowest). C E G: +1 E G
  C, +2 E C G, +3 C G E, each an octave up the way; −1 G C E, −2 C G E, −3 E C G. Depth 99 reaches as many steps as
  the chord has notes, so depth 25 on a triad only inverts it. It's read as a chord starts, for that note (velocity →
  voicing: harder notes spread wider), and a held chord follows it as it moves (the mod wheel, an LFO): each note
  glides with GLIDE to its new place, without a retrigger. Near a step's edge it keeps the step it's on until the
  value is clearly past (a slow LFO doesn't flutter there). Notes past the MIDI range fold back by octaves.
- **Drift** (Settings key 0 `drFt`, 0-99): each voice's pitch (up to 15 cents) and cutoff (up to a semitone) wander
  slowly at random, so stacked notes and unison breathe like an old poly.
- **Scale** (web page: scale and root): the pitch of each voice, with its common pitch modulation (LFO → Freq, LFO
  2 → pitch, routes to Pitch A + B), snaps to the scale. An S&H or drift LFO on pitch plays melodies; a sequence's
  transpositions stay in key. Keys off the scale snap too. Major, minor, Dorian, Phrygian, Lydian, Mixolydian,
  harmonic minor, pentatonic major / minor, blues, whole tone, chromatic.
- **Morph** (web page): pick another patch as the morph target and a source to morph by (a route to the Morph
  destination). The source fades every knob from this patch's value to the target's: wheel up for a different
  sound, an LFO for a slow evolution, a sequencer lane for a different sound on every step, velocity for harder
  sounds on harder notes. Buttons, routes and settings stay this patch's.

## Patches

There are 128 patches, shown as `P  7` or `P128`. Each has its own step sequence, kept with it (from 0.8.0; the
patches saved by 0.7.x firmware are wiped at the first start of 0.8.0, since their records moved; the EEPROM backups
keep them).

- **Load:** in preset mode (Preset LED on), type the number: a third digit, or a pause of 3 seconds, or a number
  that no further digit could keep within 1-128 ends it (`7` then `2` loads P72 at once; `1`, `2` waits for a third
  digit). Or turn VALUE to step through them: the faster it turns, the further it goes (up to 8 slots a step), and the
  patch loads once the turn has rested half a second, so a slow search doesn't load every patch on the way; until then
  the number shows with a dot (`P  7.`). With Shift held it goes ten at a time, round the ends (P125 + 10 is P7). An empty slot loads the init sound (the display keeps the slot number), ready to
  build and save there with Rec, Rec (Shift + Perf brings back the sound before). Boot loads the last patch, whichever
  mode you left it in (P1 on a freshly formatted memory).
- **Edit:** a loaded patch's knobs are in pickup (with pickup off: until you move them) and its buttons keep their
  stored state until you press them.
  Press Preset for manual mode, where the whole panel is live as it is. The display shows `PAnL` there, as it shows
  the slot in preset mode; a knob's value appears over it for a second. The mod routes aren't on the panel, so they
  stay as the sound had them (memory that starts on the panel, stock or never formatted, starts with none).
- **Save:** press Rec (it blinks), choose a slot by number or with VALUE, then press Rec again (`donE`). You don't
  have to wait after typing: `5`, Rec saves to P5 at once. Preset cancels. The patch's name follows the sound into an empty slot.
  Perf instead of the second Rec saves there and makes that patch your init patch (`InIt.`).
- **Init:** hold Perf (0.6 s; a tap only shows `HoLd`, so a stray press can't replace the sound). With an init
  patch of your own set (Settings menu → System menu), that's what it loads; otherwise a plain sound: one sawtooth,
  the filter open, and on each layer two ordinary mod routes,
  velocity → VCA at 70 (full level at velocity 127, about 0.65 at 64) and velocity → cutoff at 20 (about 19 semitones
  above the knob at 127). The cutoff knob starts at its maximum, but full keyboard tracking takes a low note's cutoff well
  under that, so velocity changes how bright a low note is straight away (note 36: about 4 kHz at the softest, about
  13 kHz at 127). From about middle C up that one is out of hearing until the knob comes down. They
  take 2 of the layer's 16 routes; MOD ASSIGN lists them, 5 s at depth 0 removes them, Shift + M VOL (`VE.A`) and Shift + FIL ENV AMT (`VE.F`) turn them, and the web page's Sound tab has a Velocity
  knob for each, in its filter and amplifier sections. Each layer has its own: with layers off only layer 1 plays, so
  taking layer 1's off leaves layer 2's in the patch, saved with it, and they play once the patch has two layers (Seq 2
  picks layer 2 to edit). Rec saves it anywhere. An empty
  slot and freshly formatted memory's P1 are this sound too. A patch saved earlier keeps the routes it was saved
  with, and the preset bank, a preset or JSON file and a factory sound have only their own. An editor page or
  `presets/install.sh` older than this firmware doesn't know about the two routes and leaves them in everything it
  builds, so use the ones that came with the firmware.
- **Names, export, backup and restore, the factory bank:** on the web page (Patches tab).
- **Filling the slots after installing:** the firmware starts with no patches of its own, and slots that still hold
  the stock firmware's data show `nonE`. Saving a patch or installing a bank is enough for the synth to start on your
last patch from then on; the other slots stay as they are. On the web page's Patches tab: **Format the patch memory** (every slot
  empty), then **Copy the whole factory bank** (the 100 stock sounds into the empty slots, converted) and/or
  **Install the preset bank** (73 sounds into P1-P66 and P75-P81; or **Install a bank file…** with the release's
  `pro8000-presets-<version>.json`). Each asks first.

A patch stores:

- both layers' knobs, Env 3 / 4 and LFO 2 rate and amount;
- the latching buttons and the keyboard tracking;
- the layer mode and split;
- both LFOs' sync, retrigger, one shot cycles, shapes and LFO 2 routing;
- both layers' mod routes;
- the name;
- its step sequence and automation lanes.

M VOL is never stored.

## Layers

Settings → key 3 (`LAYr`) has six modes:

| Mode | Voices | Notes |
|---|---|---|
| `OFF` | Layer 1 on all 8 voices | — |
| `SPLt` | 4 each (7 + 1 with one layer mono), or as set below | Layer 1 below the split note, layer 2 from it up. Set the note with Settings → key 4, VALUE, or by playing it while that page shows. |
| `StAC` | 4 each (7 + 1 with one layer mono), or as set below | Both layers on every note. A sequence on one layer's keys plays that layer while the other plays the keys: a pad with an arpeggio on top. |
| `CHAn` | 4 each (7 + 1 with one layer mono), or as set below | MIDI channel 2 plays layer 2, every other channel layer 1. |
| `8CH` | Layer 1, one voice per MIDI channel | Channels 1-8 each play one voice, mono, with their own pitch bend (the bend-range setting), pressure and CC 74. Channels 9-16 play nothing. For sequencers that drive eight mono lines. |
| `nPE` | Layer 1 on all 8 voices (with an upper zone too, 4 each, or as set below) | MPE: channel 1 is the master (its bend, mod wheel, pressure and pedal reach every voice, its notes play polyphonically), and each note on channels 2-16 takes a voice of its own with its own bend (48 semitones), pressure and CC 74. The zones and bend ranges follow what the controller sends. See [MPE](#mpe). |

**Voices per layer** (0.9.0): on the `LAYr` page, Arp Up-Dn switches to `Lr.Uo`, how split, stack and channel
mode share the eight voices: VALUE chooses `AUto` (4 + 4, or 7 + 1 with one layer mono or legato) or layer 1's
count, `1-7` … `7-1` (layer 1 - layer 2); Arp Up-Dn goes back. A stack of a 6-voice pad and a 2-voice lead is
`6-2`. Changing it releases every note. It's stored in the patch; the web page has it as Voices next to Layers.

In both per-channel modes the mod matrix's `Timbre` source is that voice's CC 74, and `Aftertouch` its channel
pressure, so a slide or a press shapes each note on its own.

### MPE

MPE (MIDI Polyphonic Expression) gives every note its own MIDI channel, so each finger's slide, pressure and
up-and-down movement reaches only its own note. The LinnStrument, Roli Seaboard, Expressive E Osmose and Haken
Continuum send it. With MPE playing (from 0.10.6):

- **Notes take voices as they start.** Each note on a member channel takes a free voice, else the quietest released
  one, else the oldest; whichever channel it comes on. A controller that rotates its notes over channels 2-16 (the
  LinnStrument's default) plays all eight voices, and a ninth note takes the oldest voice. Two fingers on the same
  pitch on different channels are two voices.
- **Each note has its own** pitch bend, channel pressure (`Aftertouch` in the mod matrix) and CC 74 (`Timbre`). What
  the channel sent just before the note is the note's from its start, as MPE controllers send it. After its key is
  up, a note's release still follows its channel, until a new note starts on that channel.
- **The master channel** (channel 1) reaches every note: its pitch bend (at the patch's bend range, Settings key 7),
  mod wheel, pressure, CC 74 (for its own notes), sustain pedal and the knobs' CCs. Its notes play polyphonically.
  On a member channel only CC 74 and the bend-range RPN count: its mod wheel, pedal and other CCs are ignored.
- **The pedal** on the master holds the members' notes until it's let go.
- **Per-voice expression glides** over about 4 ms to each new value, so a slide sent over the 5-pin socket in steps
  of a few milliseconds doesn't sound stepped. A note's first values aren't glided.
- **Zones** come from the controller's MPE configuration message (MCM, RPN 6). Until it sends one: a lower zone
  with channel 1 the master and channels 2-16 the members. An MCM on channel 1 sets the lower zone's members (channels
  2 up), on channel 16 the upper zone's (channel 16 the master, members 15 down). Both zones at once share 14
  members; the upper zone then plays layer 2 and the lower layer 1, the voices shared as in split (4 + 4, or the
  patch's `Lr.Uo`). A LinnStrument split in two MPE halves plays two sounds that way. Channels outside the zones play
  nothing. An MCM releases every note and resets its zone's bend ranges.
- **Bend ranges** (RPN 0): 48 semitones on the members until the controller sends its own; the master's is the
  patch's bend range until the controller sends one for it. An MCM puts them back.
- **MIDI out** with notes out set to `PLAY`: a note goes out on the channel it came in on.

**MPE input** (system menu key 1, Arp Up-Dn: `nPE`; the web page's System tab; `pro800 set mpe`) says when MPE plays.
It's system-wide, stored about a second after a change:

| Value | What plays |
|---|---|
| `Auto` (default) | A patch set to `nPE` plays MPE, and so does every patch once a controller sends an MCM with members, until it sends one with none or the synth is switched off. An MPE controller sends the MCM when its MPE is turned on: if the synth was switched on after the controller, turn the controller's MPE off and on again, or set MPE input to `on`. |
| `on` | Every patch plays MPE. |
| `PAtC` | Only a patch set to `nPE`; an MCM still sets the zones, but switches nothing on. |

While MPE input plays MPE, the patch keeps its own layer mode (`LAYr` and the web page show it, and a save stores
it); it's back as soon as MPE input stops. MPE plays layer 1 (and layer 2 with two zones), so a split or stack patch
plays its layer 1. When an MCM switches MPE on, the display shows `nPE` for a second.

With the MIDI channel set to N instead of `ALL`, the lower zone's master is channel N and its members the channels after
it. The upper zone's master is always the last channel, so it needs `ALL` or 1.

**A LinnStrument** has no USB host, and nor does the PRO-800, so they connect through the 5-pin sockets: on the
LinnStrument, Global Settings, MIDI I/O: MIDI jacks, then a MIDI cable from its MIDI OUT to the synth's MIDI IN. In
its Per-Split Settings turn on MPE: it sends the MCM, and the synth plays MPE with any patch (MPE input `Auto`). Its
defaults (channel 1 the master, 2-16 the members, 48 semitones of bend, Y as CC 74, Z as channel pressure) are the
synth's. Then route the expression in the mod matrix (P58 "MPE Glide" is an example): `Aftertouch` → VCA or cutoff
for pressure, `Timbre` → cutoff for the slide up the key. The init sound's routes are velocity's only.

Seq 1 / Seq 2 choose the layer the knobs edit (`L  1` / `L  2`).

**Links** (0.9.3): in split, stack and channel mode, layer 2 can follow layer 1, so a stack of two oscillator sounds
shares one filter sweep or one vibrato. The groups are the filter (CUTOFF and FIL ENV AMT), each of the four
envelopes (knobs, mode, trigger, curve, delay, hold, cycles, sync, timing) and each LFO (rate, amount, shape, step
pattern, LFO 2's routing). Set them with the Link buttons in those sections of the web page, or `pro800 set link`.
They're stored in the patch. While a group is linked:

- Layer 2 plays layer 1's values. Its own stay stored and come back when you unlink.
- Turning one of its knobs on layer 2 edits layer 1, and both layer LEDs light for a second to say so. So do the
  envelope pages in Settings and the LFO Shape button.
- A linked LFO is layer 1's LFO itself, so the layers stay in phase; in per-voice retrigger each voice keeps its own
  phase at that rate, and a key on either layer restarts a linked one shot.
- Mod routes stay per layer, so layer 2's routes still add to the shared values. To share one route, see Both in
  [the mod matrix](#mod-matrix-mod-assign).

**Per layer:**
- FREQ A/B and FINE;
- CUTOFF and FIL ENV AMT;
- all four ADSRs;
- GLIDE and M TUNE (Macro 1's knob);
- both LFOs: rate, amount and shape, plus LFO 2's routing;
- PMOD FIL ENV;
- the mod routes.

**Shared,** because the hardware has a single wire for these or a button can show only one state:
- the mixer levels and noise;
- resonance;
- PW A and PW B;
- PMOD OSC B;
- M VOL;
- every button, and LFO → PW, which comes from layer 1's LFOs.

## LFOs

Each layer has two LFOs. **Arp Up-Dn** chooses which one you're editing (display `LFO1` / `LFO2`, LED lit =
LFO 2). The selection applies to:

- LFO FREQ and LFO AMOUNT (with pickup);
- the LFO Shape button;
- the LFO → Freq / Filter / PW buttons;
- the Sync and Retrigger settings pages.

**Shapes:** press LFO Shape to step to the next one. For 2 seconds afterwards, VALUE steps through them both
ways, until something else shows on the display: a knob (VALUE then fine-adjusts it) or another button's name. The button's up/down position no longer means anything.

**Delay and fade-in** (web page, LFO sections, or `pro800 set lfo-delay|lfo-fade 1|2 <0-99>`): each LFO can wait
after a note starts and then fade in, per voice, from 20 ms to about 5 s (0 = off). It applies to the LFO's
routing buttons, its mod routes and LFO → PW alike, and restarts with each new note on the voice (legato keeps it).
The setting is per LFO, shared by both layers, and saved in the patch.

While the LFO is synced (`Settings` `1` on `CLoC`), both are note values instead: the same 0-99 reads as off, then 1/32 up to
8 bars, in the 16 steps an envelope's note values use (0-3 are off, 57-62 are 1/4). They follow the tempo at once, a
one shot's wait included: 120 BPM before any clock, the last tempo when it stops. Once a note's LFO has opened it stays open: a
slower tempo or a larger value counts from the next key (a free LFO's larger delay shuts it at once). The display under Shift,
the web page and `pro800 settings` show the note value (the display `0`, `1-32` .. `8bAr`). Turning the sync on or off
changes what the stored value means and not the value, so a patch made with a synced LFO's delay or fade before 0.9.4
keeps its number and takes a different time. The page and the tool show seconds for firmware before 0.9.4, which still acts in them.

| Display | Shape |
|---|---|
| `trI` | Triangle |
| `PULS` | Square |
| `SA.UP` | Ramp up (saw) |
| `SA.dn` | Ramp down |
| `SInE` | Sine |
| `S-H` | Sample & hold: a new random step every cycle |
| `drFt` | Drift: smooth glides between random values |
| `StEP` | Steps: a pattern of 1-16 on/off steps, edited on the web page |
| `nOIS` | Noise: a new random value 16 times a cycle, glided to: a rough wander at low rates, a fast jitter at the top (up to about 800 values a second) |

### Step patterns and trance gates

The `StEP` shape plays a pattern of up to 16 steps over one LFO cycle: high for a step that's on, low for one
that's off. Each LFO of each layer has its own pattern, stored in the patch. The default is the trance gate
`1 0 1 0 1 1 1 0`, twice. Edit it on the web page's Sound tab: choose Steps as the LFO's shape and a row of step
boxes appears. Click steps on or off, choose 2-16 steps, and use Clear, Invert or rotate ◀ ▶. On the
command line: `build/pro800 set steps <layer> <lfo> x.x.xx..`.

For a gate on the volume:

1. Give the LFO the `StEP` shape.
2. Route it to the VCA at depth 99, with the web page's "Route to VCA" button or MOD ASSIGN (key 1, touch AMP SUS,
   VALUE to 99). Lower depths only dip the volume instead of cutting it.
3. Set the rate. With MIDI clock (Sync `CLoC`), one cycle is the whole pattern: 16 steps at `1bAr`, or 8 steps at
   `1-2`, are 16th notes. With retrigger `EACH` the pattern starts with every chord.

Every change is softened over 8 ms so the gate doesn't click. The pattern works on any destination too: steps to
the filter, or to pitch for octave jumps (LFO → Freq at full depth is ±12 semitones).

**Rate:** LFO FREQ, 0.05-51 Hz. **Depth:** LFO AMOUNT, on a squared curve so small values are fine. The mod wheel
adds to LFO 1's depth.

**Routing:** for LFO 1, the LFO → Freq / Filter / PW buttons work as printed. For LFO 2, select it and press the
same buttons. Either way the display shows the result, e.g. `Fr.on` or `FL.oF`. With LFO 2 selected, LFO 1's
routing stays as it was, but the button moves, so it no longer shows LFO 1's routing: with LFO 1 selected again, the
next press of it brings it back in step and changes nothing (the display says what LFO 1 does), and the press after
that switches LFO 1. LFO → PW is one wire, so it takes layer 1's LFOs. Pitch ±12 semitones and filter ±48 at full
depth.

**Sync** (Settings → key 1, `SYnC`, or `SYn2` for LFO 2): `FrEE` or `CLoC`. With the clock, LFO FREQ chooses a
division (shown while turning): `8bAr`, `4bAr`, `2bAr`, `1bAr`, `1-2`, `1-4d`, `1-4`, `1-4t`, `1-8d`, `1-8`,
`1-8t`, `16d`, `1-16`, `16t`, `1-32`. MIDI Start lines the LFO up with the bar; Continue picks up where Song Position
put it (or where the clock stopped). Until a clock arrives, `CLoC` runs the division at 120 BPM.

**Retrigger** (Settings → key 2, `trIG` / `trI2`):

| Display | Mode |
|---|---|
| `FrEE` | Free-running; with the clock, the phase follows the grid |
| `1St` | Restarts on the first key after all were released |
| `EACH` | Restarts on every key |
| `PoLY` | Every voice runs its own LFO from its note-on: per-voice LFOs |
| `1Sht` | One shot: restarts on every key, runs its cycles, then stops |
| `1S.Po` | One shot per voice: every voice runs its own one shot from its note-on |

Sync and retrigger are set per LFO (LFO 1, LFO 2) and apply to both layers.

**One shot** turns an LFO into an extra envelope. It runs its count of cycles from the key, 1 to 99 and 1 by default:
press key 2 again on the retrigger page for `Cn.1` / `Cn.2` and turn VALUE (Arp Up-Dn still picks the LFO; on the web
page, the Cycles knob). Letting go of the key doesn't stop it, and it goes on to the end whether the note is held or not.

- **When it stops,** it holds the value the shape ended on, so nothing jumps: triangle, sine, square and ramp down end
  low, ramp up ends high, steps on its last step's value, and sample & hold, drift and noise on the random value they
  had reached. The next key starts it from the shape's start. Triangle, sine and drift start where they stopped, so they
  don't jump there either; ramps and square do, as they do on any retrigger.
- **As an envelope,** use the source `LFO 1 (0 to 1)` in the web page's mod matrix: ramp down falls from 1 to 0 and stays, ramp
  up rises from 0 to 1 and stays. The bipolar source, and the LFO's own routing, swing either side of the knob and stop
  at the bottom (or at the top with ramp up).
- **`1Sht` or `1S.Po`:** `1Sht` is one LFO that every new key restarts, so a chord's notes move together and a new note
  restarts them all. In `1S.Po` each note's LFO runs out on its own. Pulse width is one wire, so LFO → PW always follows
  the shared one shot, restarted by each key.
- **Delay and fade** (Shift + LFO FREQ / AMOUNT): the cycles start when the delay ends, and the fade fades them in. With
  the clock the delay is a note value, and a tempo change during the wait moves its end at once.
- **With the clock:** a cycle lasts the division, from the key, not on the grid. MIDI Start doesn't restart a one shot.
- **The count** does nothing in the other retrigger modes. Firmware before 0.9.3 loads a one shot patch as `FrEE`.

## Envelopes

Every voice has four ADSRs: filter, amp, Env 3 and Env 4. With **Shift** (Sync Source) held or latched, the four
filter ADSR knobs edit Env 3 and the four amp ADSR knobs Env 4, with pickup; without it they edit the filter and
amp envelopes. Env 3 and Env 4 do nothing until a mod route uses them. Keyboard tracking is the switch again
(`OFF` / `HALF` / `FULL`; a loaded patch's value holds until the switch moves), also Settings → key 5 (`trAC`).

While you turn a time knob the display shows the time: milliseconds as a whole number (` 150`), seconds with a
point (` 1.25`, ` 12.5`).

| Knob position | 0 | 10 % | 25 % | 50 % | 75 % | 100 % |
|---|---|---|---|---|---|---|
| Attack | instant | 3 ms | 17 ms | 154 ms | 1.25 s | 10 s |
| Decay, release | 3 ms | 9 ms | 37 ms | 311 ms | 2.5 s | 20 s |

Decay and release times are how long the fall takes to reach −60 dB, so a release showing 2 s is gone at 2 s.
The attack has the concave shape of an analog envelope: it shoots up first and eases into the top. Decay and
release fall exponentially. Sustain is a level, 0-99, that the decay heads for. Moved during the decay, it takes the
level along by the part of the decay already done: hardly at all at its start, all of it near its end, so nothing jumps
when the decay's time is up. Once it is, the level follows the knob and what's routed to it within about 20 ms.

A note that retriggers a sounding envelope (a note in its release, a stolen voice, each new note in mono) has its whole
attack: an attack of 30 ms or more first fades the level to 0 in up to 8 ms (0.9.5). A shorter attack rises from
where the level is, as it's over before a fade could be heard as anything but a gap. In mono, Env 3 and Env 4 start
again from 0 whatever their attack. Legato notes don't retrigger.

The engine's pass takes about 1.2 ms with one voice sounding
and about 2.4 ms with all eight (measured on the synth), and within it the VCAs get a new value four times and the
cutoffs twice: with eight voices the VCAs move about every 0.6 ms and the cutoffs about every 1.2 ms, with one voice
every 0.3 and 0.6 ms, so attacks below that sound like an instant attack. MIDI is read and the sequence advanced
before every one of those four steps, so a note starts within about 0.3-0.6 ms of its message. The LFOs and the routes from envelopes and
LFOs into pitch, cutoff and the VCA move at that rate too; each voice's pitch goes out once a pass with its value at
that moment, and the knobs and other routes update once a pass.

### Envelope modes, triggers, curves, delay and hold

Settings → key 6 sets one envelope: `En.A` (amp), `En.F` (filter), `En.3` or `En.4`. It opens on the envelope the
filter ADSR knobs edit, or amp; press 6 again for the next one. Arp Up-Dn steps through the envelope's five values,
and from the last back to the first:

| Page | VALUE |
|---|---|
| `En.A` … mode | `AdSr` (ADSR, the default), `dAHd` (DAHDSR: a delay before the attack and a hold at the top before the decay), `CYCL` (cycling on its own times, below), `8bAr` … `1-32` (synced cycling, below) |
| `tr.A` … trigger | `dn` (from the key going down, the default) or `UP` (from key up), in any mode |
| `tI.A` … timing | `SEC` (the time knobs in seconds, the default) or `SYnC` (in note values at the tempo, below) |
| `CU.A` … curve | `AnLG`, `LIn`, `SUEL` |
| `Cn.A` … cycles | `LOOP` (endless, the default) or `1` … `99`: how many cycles a cycling envelope runs |

- **Delay and hold:** while page 6 is open, the ATT knob sets the envelope's delay (`dLY`) and the DEC knob its hold
  (`HoLd`), each 0-10 s on the attack's curve, by how far you turn them; the display shows the time. Meanwhile those
  knobs leave the attack and decay alone (they pick up again after). They count in the `dAHd` modes only. During
  the delay the level goes on falling as in a release, so a retriggered note doesn't click.
- **Key up** (`UP`): while the key is down the envelope rests at zero. When you let go it runs its delay, attack and
  hold, then the decay for its time towards the sustain level, then the release. A new note on that voice fades it
  with the release time. Use it for a sound that starts when you lift your finger: a key-up amp envelope plays only after
  the key (a release "thump"), a key-up Env 3 → CUTOFF opens the filter as a note ends. With sustain at 0 it's an
  attack-decay blip; with sustain up, DEC is how long it holds there before the release.
- **Timing** (`tI.A` …): with `SYnC` the envelope's time knobs step through note values instead of seconds: `0`,
  then `1-32`, `16t`, `1-16`, `16d`, `1-8t`, `1-8`, `1-8d`, `1-4t`, `1-4`, `1-4d`, `1-2`, `1bAr` … `8bAr` (the
  synced LFO's divisions), at the clock's tempo (the MIDI clock, the internal tempo or SYNC IN; 120 BPM until a MIDI
  clock arrives). Turning one shows its note value. That's the attack, decay and release (sustain stays a level), the
  delay and hold, and while it cycles, the attack, hold, fall and rest. Times follow tempo changes. Synced cycling
  (a division in the mode) keeps its own scheme, where the knobs share out one division; the timing setting doesn't
  apply to it. A decay or release in note values is the time to fade away (-60 dB), like the seconds.
- **Curve** (`CU.A` …): `AnLG` (analog: the
  concave attack and exponential decay and release described above, the default), `LIn` (linear: straight lines;
  each stage covers full scale in its time, so a release from half way takes half of it) or `SUEL` (swell: an attack
  that starts slowly and rises faster, the analog decay and release).

All of these are per layer and stored in the patch. On the web page, each envelope has a Mode menu, a Trigger menu
(Key down / Key up), a Timing menu (Seconds / Note values), a Curve menu, Delay and Hold knobs in DAHDSR mode and a
Cycles knob while it cycles.

In 0.9.0 key up was a mode of its own (`UP.AS`, `UP.dA`) and cycling ignored it. Patches saved by 0.9.0 load as
they sounded: a cycling envelope's key-up trigger is cleared when such a patch loads.

### Cycling envelopes

Any envelope can cycle while the key is held, like a one-shot LFO per note that restarts itself: on page 6 choose
`CYCL` (cycling on its own times) or a clock division (`8bAr` … `1-32`, synced cycling, below). DAHDSR's delay and
hold don't apply while it cycles; the curve and the trigger do.

While it cycles, the knobs mean:

| Knob | In a cycle |
|---|---|
| ATT | Attack: the rise to the top (0-10 s) |
| SUS | Hold: time at the top (0-10 s) |
| DEC | Fall: the drop to zero (3 ms-20 s) |
| REL | Rest: time at zero before the next attack (0-10 s) |

On key up the envelope falls to zero with the DEC time. One cycle lasts attack + hold + fall + rest.

**Count** (`Cn.A` …): `LOOP` cycles for as long as the key is held. A number runs that many cycles and then
rests at zero until you let go, however long you hold: `1` is a one-shot attack-hold-fall, `3` a triple hit.

**From key up** (`tr.A` … `UP`): the cycles start when you let go of the key, and the envelope rests at zero while it
is down. With a count, it runs that many cycles and ends, so a key-up cycling amp envelope plays a burst of repeats
after each note (an echo-like tail; the rest sets the gap between them). With `LOOP` it goes on cycling until the
next note on that voice fades it, or the voice is taken for another note: give an amp envelope a count unless you
want notes that never end.

Some ideas:

- A cycling amp envelope with short attack and fall makes rhythmic gating that restarts with every note.
- A cycling Env 3 → CUTOFF gives each note its own filter "wah" pattern.
- Cycling Env 4 → pitch A with a long rest gives a recurring blip.
- An amp envelope synced to `1-16`, count 4, from key up: four sixteenth-note repeats after each note.
- Env 3, count 1, from key up, → CUTOFF or pitch: one shaped blip as each note ends.
- `CYCL` with timing `SYnC`: attack `1-16`, hold `0`, fall `1-8`, rest `1-4` is a cycle of a half note with each
  stage on the grid; unlike synced cycling, each stage keeps its own note value as you change the others.

### Synced cycling

With a clock division instead of `FrEE`, one cycle lasts that division at the MIDI clock's tempo (120 BPM when no
clock has arrived). The four knobs become weights that share the cycle out: attack, hold (SUS), fall (DEC) and rest
(REL) in proportion. Turning one up takes time from the others, and REL at 0 means no gap. While you turn one, the
display shows its share of the cycle in percent; the web page shows all four. On the panel that means the only knob above
0 is 100 % wherever it stands, and one at its top can't take more: turn the others down. On the web page a knob sets its
share directly and the others make room in proportion, so it can always move. Both store the same weights.

The cycle restarts with each key and follows tempo changes, so it stays on the beat however long you hold. A
synced amp envelope at `1-16`, with a short attack, some hold and a longer fall, is a pulsing gate with shaped
edges. On key up it falls with its share of the cycle. A count counts whole cycles of the division.

## Sequencer

Each patch has a step sequence that plays from a key. Edit it on the web page (Sound tab, Sequencer); the panel
only plays it.

- **Playing:** with the sequence on, pressing a key starts it at step 1, transposed so that a step of 0 plays that
  key. It loops while keys are held (or plays once per key). Pressing another key while holding transposes it
  from the next step without restarting. Letting go of every key stops it. The notes go through the normal
  voices, envelopes and modulation.
- **Steps:** up to 60. Each is on or a rest, with a note offset (semitones from the key), a gate (1-99 % of the
  step; 100 % ties into the next step, legato), a velocity (0 = the key's), a probability (100 % down to 12.5 %,
  in eighths: some steps sometimes don't play) and ratchets (the step plays as 2, 3 or 4 quick notes).
- **Arpeggio:** instead of transposing, the steps can walk the held notes (up, down, up-down, random, or in the
  order played); each step's note offset transposes the arpeggio note (+12 for an octave jump). A chord played
  within 30 ms counts as one. Changing the chord takes effect from the next step.
- **Walk (0.9.5):** an arp mode that plays a line instead of a pattern: two notes on and one back, turning at the top and
  bottom. It goes on from where it is, so a new chord continues from its nearest note instead of starting over.
- **Arp range (0.9.5):** the arp's notes spread over 1 to 3 octaves.
- **Arp adds (0.9.5):** notes the arp plays that you don't: the octave, then the fifth, the seventh and the ninth, each above
  the chord you hold; only the arp plays them. The root and third are worked out from the notes you hold, so inversions work. A
  scale on the patch decides the added notes; with none, a minor third takes a minor seventh and a major one a major seventh,
  and with no third to go by it stops at the fifth.
- **Chaos (0.9.5):** 0-99, read at each step, and how far an arp strays. A walk takes jumps of 2-4 notes instead of steps, drawn
  towards the middle; the other modes play a random note of theirs instead of the next; and every 8 steps the added notes are chosen
  afresh, each kept with the same odds against. It's also a mod destination, **Arp Chaos** (`CHAo`), that adds to the value set here
  (from the layer's latest note): velocity, the mod wheel, a clock-synced LFO or a lane can play it.
- **Arp note position (0.9.5):** a mod source (`ArP`): where the note sits among the arp's notes, 0 for the lowest and 1 for
  the highest, kept for the whole note and 0 for any note that isn't the arp's. Into cutoff, the line brightens as it climbs; into
  an envelope's decay, each note has its own length. On a mono layer with tied steps it moves a note that's already sounding,
  so use a gate below 100 % for a cutoff route. Range, adds and Chaos are saved with the patch; P75-P78 show them off.
- **Timing:** a step lasts a clock division (1/16, 1/8T, …) at the MIDI clock's tempo (120 BPM until a clock
  arrives), or at the sequence's own BPM; swing makes even steps longer and odd ones shorter.
- **LFOs restart from** (Sequencer, stored with the patch): `Steps`, the default, restarts the LFOs on every step's note,
  as if each were a key: the retrigger modes, delay and fade all start again. `Keys` restarts them only when you press a
  key, so a `1Sht` or a slow LFO can run across the whole phrase. With `Keys`, `1St` waits for the first key after all
  are up, `EACH` and `1Sht` take every key, and `PoLY` and `1S.Po` restart every voice's phase together, because the steps
  move from voice to voice. Layers and keys the sequence doesn't take are unchanged.
- **Layers:** the sequence can take keys of both layers, or only those of layer 1 or layer 2. In a split, one hand
  plays a sequenced bass and the other plays normally. In a stack, the sequence plays its layer and the other
  layer plays the keys as usual (from 0.8.3; before, the other layer stayed silent): for a pad with an arpeggio
  on top, put the pad on layer 1 (poly), the arp sound on layer 2 in mono, and the sequence on layer 2's keys
  with an arp mode. The pad then has seven voices and the arp one.
- **Automation lanes:** up to four, one value per step (−99..+99), optionally gliding from step to step. They're
  mod sources Seq A-D: choose a destination next to each lane (a route at depth 99 on the layer you're editing) or
  route them in the Mod matrix with any depth. Steps and lanes share the space in the sequence's slot: 60 steps
  with no lanes, 48 with 1, 40 with 2, 34 with 3, 30 with 4.
- **Piano roll (0.9.3):** above the steps on the web page, the current page's notes over their step columns, three
  octaves at a time with a keyboard beside them and ▼ ▲ to scroll by an octave. Offsets are from the key you hold, so
  offset 0 is drawn as C and the Cs are labelled in semitones.
  - **Add:** click. A rest becomes that note, and on a played step the note goes beside what's there. When a step needs
    another note the Chords menu goes up by itself, as long as the sequence still fits; otherwise, with one note a step, the
    note moves there, or a full step says so.
  - **Move:** drag a note up or down. A note held over several steps moves as one.
  - **Stretch:** drag a note's right edge. Inside its step this sets the step's gate, shared by the notes that aren't held.
    Past its step the note holds and joins the next steps beside their notes, so a long bass can run under short notes; dragging
    back restores what was there. A step with no room stops the stretch. In the last step, a note alone ends where you let
    go; beside other notes it lasts to the step's end.
  - **Remove:** double-click or right-click a note. If it was the step's own note, a chord note takes over.

  A longer sequence also gets a thin strip showing all of it.
- **Chords (0.9.3):** a step can play up to three notes. Choose Two or Three notes under Chords on the web page, and
  each step gets a Note 2 / Note 3 cell, in semitones from the step's own note (`·` = no extra note, so a step can
  have fewer). Each extra note takes a lane's room, so three notes alone leave 40 steps and at most two automation
  lanes (30 steps). The notes share the step's velocity, probability and ratchets, and its gate unless a note holds. A
  held note ignores the gate and carries on into the next step, without restarting if that step plays it too (the piano roll sets
  this when you stretch a note). A gate of 100 % (`tie`) holds all of the step's notes. Ratchets switch holds off. They use real voices: a chord on a 4-voice layer leaves little room for
  overlap, and a mono or legato layer plays only the last of them. In an arpeggio, the extra notes follow the arp's
  note. Step recording writes single notes.
- **Recording on the panel (0.9.0):** hold Rec and press Seq 1 (`rSEq`; the edit layer stays, and REC blinks fast).
  Each MIDI note you play is the next step from step 1 (`St 3`): its offset from the first note, its velocity, a
  50 % gate. Seq 2 writes a rest. Rec or Seq 1 ends it (`donE`); `FULL` when the steps run out. The length follows,
  the sequence is switched on, and its lanes and settings stay. The notes sound while you record, without the
  sequence. Rec then saves it with the patch as usual.
- **Resizing on the web page (0.9.3):** **Duplicate** repeats the pattern, doubling the number of steps; it's greyed out when they
  wouldn't fit what the lanes and chords leave. **Halve** keeps the first half of the steps as they are and drops the rest (an odd
  length rounds up). The step length stays the same for both.
- **On the web page also:** Euclid fills the steps with k hits spread evenly over the length; Record writes notes
  you play (the on-screen keys or the routed MIDI input, e.g. the Move) into the steps one by one, relative to the
  first; Reset steps.
- **Saving:** the sequence is saved with the patch (REC, or Save in Patches) and loaded with it. The built-in init
  sound has none; your init patch brings its own.

## Mod matrix (MOD ASSIGN)

Each layer has 16 routes. A route adds source × depth (−99 to 99) to a destination. The init sound starts with two
on each layer (velocity → VCA 70, velocity → cutoff 20; see Patches); any other sound has what it was saved with. On
the web page those two destinations also have a Velocity knob each on the faceplate, and on the panel Shift + M VOL and
Shift + FIL ENV AMT turn them (see Shift): the same routes as here.

1. Press **Arp Assign** (LED blinks slowly, display `SrC`; once a source is taken it blinks fast, so you can tell the
   pages apart). The knobs go into pickup and stay there until you leave MOD
   ASSIGN, so touching one won't change the sound.
2. **Pick the source:** a number key (table below), or touch a knob that stands for one: LFO FREQ or LFO AMOUNT
   for the selected LFO, a filter ADSR knob for the filter envelope, an amp ADSR knob for the amp envelope (with
   Shift held: Env 3 and Env 4). Or turn **VALUE** to scroll through every source, the web-only ones included, alike ones together
   (LFO 1 and LFO 2 with their 0-to-1 forms, the envelopes, the player's controllers, then the rest)
   (one per click cycle, as patches scroll), and press **Arp Assign** to take the one shown (touching a destination
   takes it too). VALUE keeps scrolling sources until one is taken. A knob that picks the source keeps picking it
   while you turn it; it can be the destination too (an envelope into its own stage) once it has rested a second.
3. **Pick the destination:** turn its knob a little, or press its LFO routing button. Or scroll with VALUE (the
   display shows only the destination's name) and press Arp Assign to take the one shown. The envelope stages are
   reached by touching the ADSR knobs (with Shift held: Env 3 on the filter knobs, Env 4 on the amp knobs); AMP SUS
   stays the VCA unless Shift is held. A knob you touched in the 5 seconds before pressing Arp Assign is already
   the destination: tweak a knob, press Arp Assign, pick the source and you're at the depth.
4. Turn **VALUE** to set the depth for the edit layer: a step per half click turned slowly, two or three turned faster,
   so about a turn goes from 0 to 99. At 0 the route plays nothing and keeps its slot; after 5 s at 0 it's
   removed, so you can sweep through 0, or stop to hear it, and lose nothing. `FULL` means all 16 are in use with none at
   0: a new route takes the slot of one waiting at 0.
5. Press **Arp Assign** again to finish. The display goes back to the patch number.

**Browse:** hold Arp Assign for half a second (LED steady). Turn VALUE to step through the edit layer's routes by
number, `nod1` to `nod9`, then `no10` to `no16` (n stands in for m on the display). When VALUE rests, the route
shown cycles through its number, source, destination and depth. A short press opens the route shown for editing;
holding Arp Assign again leaves, back to the patch number. If the layer has no routes (the init sound has two, so
there a hold browses them), the hold starts MOD ASSIGN (`SrC`) as a press does.

Touching a destination shows its current depth. Seq 1 / Seq 2 and Arp Up-Dn still work while assigning.

**Macros:** `nAC1` and `nAC2` are destinations and sources at once. The M TUNE knob is Macro 1's own knob (0.9.0;
master tune is gone, autotune keeps the voices in tune): its position, −1 to 1 with 0 in the middle, adds to the
macro along with its offset (Shift + CUTOFF) and whatever is routed into it, so Macro 1 → anything is a hand knob
for those destinations. Route anything into a macro (several things, if
you like; the sum is the macro's value, −1 to 1), then route the macro to as many destinations as you want, each
with its own depth and sign: mod wheel → Macro 1, Macro 1 → cutoff 40, resonance 20, A pulse width −30. The web
page's Mod matrix shows each macro's inputs and outputs on one line. A macro is worked out once a pass (1-2.4 ms),
so for a fast LFO straight into the cutoff route the LFO directly.

| Key | Source | Display |
|---|---|---|
| 1 | The selected LFO; press 1 again for the other one | `LFO1` / `LFO2` |
| 2 | Filter envelope | `FEnV` |
| 3 | Amp envelope | `AEnV` |
| 4 | Velocity; press 4 again for release velocity, and again back | `VEL` / `rVEL` |
| 5 | Mod wheel | `nod` |
| 6 | Aftertouch | `PrES` |
| 7 | Env 3 | `EnV3` |
| 8 | Env 4 | `EnV4` |
| 9 | Random, new for every note | `rAnd` |
| 0 | Note number (centred on middle C) | `notE` |
| VALUE / web | Sequence lanes A-D | `SEqA`… |
| VALUE / web | LFO 1 / LFO 2 as 0-to-1 (bottom to top, for things that should only open) | `L1.U` `L2.U` |
| VALUE / web | Gate: 1 while the key is down, 0 in the release | `GAtE` |
| VALUE / web | Timbre, CC 74 (per voice in the per-channel modes) | `tInb` |
| VALUE / web | Pitch bend, −1 to 1 | `bEnd` |
| VALUE / web | Sustain pedal, 0 or 1 | `PEdL` |
| VALUE / web | CC A, CC B: two controllers, numbers set on the web page or `pro800 set cc-a|cc-b` (11 and 2 by default) | `CC.A` `CC.b` |
| VALUE / web | Voice number, 0 to 1 across the layer's voices: a different offset on every voice | `VoIC` |
| VALUE / web | Fixed, always 1: the route is a plain offset | `FIX` |
| VALUE / web | Macro 1, Macro 2 | `nAC1` `nAC2` |
| VALUE / web | Arp note position, 0 lowest to 1 highest of the arp's notes (see Sequencer) | `ArP` |
| 4 again / VALUE / web | Release velocity, 0 to 1: how fast the key came up (0.10.0) | `rVEL` |
| VALUE / web | Drift, −1 to 1: a slow random wander, each voice its own (0.10.5) | `drFt` |

**Release velocity** (`rVEL`) is how fast a key was let go, from keyboards that send it. A route from it does
nothing while the key is down (so `rVEL` → VCA at 99 doesn't silence a held note; as a Via it's ×1 meanwhile) and
acts from the moment the key comes up, as `rVEL` × the depth: into the amp or filter release (a quick lift, a
shorter tail, with a negative depth), the cutoff or the VCA (a step at key-up, as Gate makes), or a key-up Env 3 /
Env 4's depth via `rVEL` (play that note again while its key-up envelope still runs and the Via is ×1 again: the
envelope's fading part jumps to its full depth). Under the sustain pedal the key's lift is kept and acts when the pedal lets go. A release
no key made gives 64, the middle: a sequence's or the arp's step ending, all notes off, and a note-on at velocity 0
(MIDI's note-off); when you let go of a sequence's or the arp's last key, a step still sounding then releases at
that key's lift (one whose gate already ended has released at 64). A keyboard without
release velocity sends one value every time (most send 64, some 0), so the route does the same each time.

**Drift** (`drFt`, 0.10.5; VALUE scrolls to it next to `rAnd`) is a slow random wander, −1 to 1, every voice its
own: a new target every 0.4 to 2 seconds, glided to. It moves as the Drift setting moves the pitch and cutoff, but it's a
source of its own and runs whatever Drift is set to, so it can wander anything: a little into the cutoff or PW for
an old poly's unsteadiness, more into a level or an LFO rate. Unlike the LFOs' `drFt` shape (one wander for the
layer, at the LFO's rate), each voice's is different, and it leaves both LFOs free.
`pro800 play --release V` sends one; `pro800 engine` shows each voice's last. The single-wire destinations
(levels, noise, resonance, detune, volume) follow the newest voice, usually still held, so a route there seldom acts.

The Morph destination (web page only) fades toward the morph target patch (see Voice modes, drift, scale, morph).

| Touch | Destination | Display | Full depth |
|---|---|---|---|
| FREQ A | Pitch A | `P.A` | ±24 semitones ‡ |
| FREQ B or FINE | Pitch B | `P.b` | ±24 semitones ‡ |
| M TUNE | Macro 1 | `nAC1` | ±1 |
| CUTOFF | Cutoff | `CUt` | ±96 semitones |
| FIL ENV AMT | Filter envelope amount | `F.EA` | full scale |
| PMOD FIL ENV | Poly-mod envelope amount | `P.EA` | full scale |
| AMP SUS | VCA gain † | `VCA` | closed to full |
| LFO AMOUNT | LFO 1 / 2 depth | `L.An` / `L2.An` | full scale |
| LFO FREQ | LFO 1 / 2 rate | `L.rt` / `L2.rt` | ±4 octaves |
| LFO → Freq button | LFO 1 / 2 → pitch depth | `L.Fr` / `L2.Fr` | full scale |
| LFO → Filter button | LFO 1 / 2 → filter depth | `L.FL` / `L2.FL` | full scale |
| LFO → PW button | LFO 1 / 2 → PW depth * | `L.PU` / `L2.PU` | full scale |
| A LEVEL / B LEVEL / NOISE * | Mixer | `A.LE` `b.LE` `noIS` | full scale |
| RESONANCE * | Resonance | `rES` | full scale |
| PW A / PW B * | Pulse width | `A.PU` `b.PU` | ±50 % |
| PMOD OSC B * | Poly-mod oscillator B amount | `P.ob` | full scale |
| AMP ATT / DEC / REL | Amp envelope attack / decay / release time | `EA-A` `EA-d` `EA-r` | 16× shorter or longer |
| VALUE (scroll) | Amp envelope sustain level | `EA-S` | ± full scale |
| FIL ATT / DEC / SUS / REL | Filter envelope stage | `EF-A` `EF-d` `EF-S` `EF-r` | as above |
| Shift + filter / amp ADSR knobs | Env 3 / Env 4 stage | `E3-A`… `E4-r` | as above |
| GLIDE | Glide time | `GLId` | 16× shorter or longer |
| VALUE / web | Unison detune * | `dEtU` | ±50 cents |
| VALUE / web | Master volume * (a 0-to-1 source counts down from full, as the VCA) | `VOL` | closed to full |
| VALUE / web | Macro 1, Macro 2 | `nAC1` `nAC2` | −1 to 1 |
| VALUE / web | Arp Chaos, added to the patch's (see Sequencer) * | `CHAo` | ±99 |
| Unison button / VALUE / web | Chord voicing, read as each chord starts; held chords follow the layer's newest note (see Voice modes; 0.10.0) | `CH.Uo` | ± the chord's notes, in steps |
| VALUE / web | CC A out, CC B out: the routes' sum out as a MIDI CC (see MIDI out; 0.10.0) * | `CCo.A` `CCo.b` | 0-127 |

\* Single wires for all voices: they follow the most recently played note of the layer. Everything else acts per
voice.

‡ Pitch depths follow a squared curve, fine near zero for vibrato: depth 5 = 6 cents, 10 = 25 cents, 20 = 1
semitone, 50 = 6 semitones, 99 = 24 semitones.

† The VCA destination is a gain on the amp envelope, so it never opens a voice that isn't playing. A swinging
source (an LFO, random, note) at depth 99 goes from closed to fully open: tremolo, or a gate with the step shape.
A 0-to-1 source (envelopes, velocity, mod wheel, aftertouch) turns the volume down where it's low: velocity → VCA at
99 is plain velocity sensitivity, aftertouch → VCA at 99 is silent until you press. `FIX` → VCA turns the layer down
by its depth, whichever the sign: 50 plays it at half, so it sets one layer's level against the other's in split or
stack mode (`FIX` → `VOL` does the same to the master volume, for both layers).

The LFO rate is per voice in `PoLY` retrigger mode. Otherwise it follows the most recently played note.

Rate modulation sweeps smoothly, also on a clock-synced LFO: depth 99 is ±4 octaves, so LFO 2 (triangle) → LFO 1
rate at depth 50, with LFO 1 synced at `1-8`, sweeps it between 1/2 and 1/32. While it's swept the LFO leaves the
beat; with retrigger `FrEE` it slides back onto the bar within a cycle or two once the modulation stops.

### A route on both layers

In split, stack and channel, the web page's Mod matrix has a **Both** switch on each route: the route plays on both
layers' voices, with one slot and one depth. Each voice reads its own source: its velocity and envelopes, and its layer's
LFOs, unless that LFO is linked. It's saved with the patch. The route stays on the layer it was made on, and shows on
the other one too, marked, where you can change its depth or switch it off. A single wire (levels, noise, resonance,
pulse width, volume) counts it once, from the newest note. Copying a layer leaves it out, as it already plays there.
On the panel, Arp Assign makes routes for one layer, and browsing shows a both-layers route only on its own layer.
At depth 0 it keeps its mark; 5 s at 0 removes the route and the mark with it. A Both route adds to the other layer's own routes rather than replacing them. The init sound has velocity → VCA and
velocity → cutoff on each layer already, so marking one of those Both doubles it on the other layer (at velocity 64,
a level of 0.8 becomes 0.6). For one shared response, take the other layer's copy off first.

### Ideas to try

- **Delayed vibrato:** set LFO 1 to pitch with AMOUNT at 0. Route 7 (Env 3) → LFO AMOUNT at depth 30, and give
  Env 3 a slow attack.
- **Faster vibrato for harder notes:** use `PoLY` retrigger and route 4 (velocity) → LFO FREQ.
- **Analog-style drift:** LFO 2 on `drFt` at a slow rate with `PoLY` retrigger, routed to pitch at a small
  AMOUNT. Every voice wanders on its own.
- **Sample & hold filter:** LFO 2 on `S-H`, clock-synced at `1-16`, routed to the filter.
- **Split bass and lead:** split at C3. Give layer 1 a short filter envelope, and layer 2 glide plus Env 4 →
  pitch A for a scoop.
- **Pressure brightens:** route 6 (aftertouch) → CUTOFF.
- **Trance gate:** an LFO on `StEP`, clock-synced, routed to the VCA at 99 (see Step patterns above).

## Shift (Sync Source)

Hold **Sync Source**, or press it twice quickly to latch it (LED on; twice again, or hold and release, to leave).
Latching it while a knob's value shows keeps the value on the display, and VALUE still fine-adjusts it.
While Shift is on, the knobs don't edit their printed parameters but a secondary value; the display shows the name,
then the value. Drift, the LFO's delay and fade, unison detune and the macro offsets go where the knob points, and
pick up as a loaded patch's knobs do: the value shows with a dot, and stays, until the knob is turned onto it or past
it (with pickup off, until the knob moves). The others (bend range, the CC A / B numbers, the MIDI channel, pickup and
the Velocity routes) move by how far you turn, so nothing jumps and nothing needs picking up.

| Shift + knob | Secondary value |
|---|---|
| Filter ATT / DEC / SUS / REL | Env 3 (with pickup, as a loaded patch's knobs) |
| Amp ATT / DEC / SUS / REL | Env 4 (the same) |
| LFO FREQ | The selected LFO's delay (`dLY`, 0-99: off, 20 ms to 5 s; synced, it shows the note value, `0`, `1-32` .. `8bAr`) |
| LFO AMOUNT | The selected LFO's fade-in (`FAdE`, the same) |
| GLIDE | Drift (`drFt`, 0-99) |
| M TUNE | Unison detune (`dEtU`, 0-100 cents) |
| FINE | Pitch-bend range (`bEnd`, 1-12 semitones) |
| CUTOFF | Macro 1's offset (`nAC1`, -99 to 99): a hand-set input to the macro, saved in the patch |
| RESONANCE | Macro 2's offset (`nAC2`) |
| A LEVEL / B LEVEL | The CC A / CC B source numbers (`CC.A` / `CC.b`, 1-127; a system setting) |
| NOISE | The MIDI channel the synth listens on (`CHnL`: `ALL`, 1-16; a system setting, see Playing) |
| M VOL | The edit layer's velocity → VCA route (`VE.A`, 0-99). The level stays where it is meanwhile; see below |
| FIL ENV AMT | The edit layer's velocity → cutoff route (`VE.F`, -99 to 99) |
| PMOD FIL ENV | Knob pickup (`P.UP`: a quarter turn up `on`, down `OFF`; a system setting, see The panel at a glance) |

| Shift + button | Does |
|---|---|
| Rec | Compare: the stored patch sounds while Rec is held (`CoNP`), your edit comes back when you let go (`EdIt`) |
| Perf | Undo the last patch load or init (`Undo`): the sound comes back with its step sequence, morph target, name and slot. Again redoes |
| Preset | Save to the current slot (`donE`), without Rec, slot, Rec |
| Seq 1 / Seq 2 | Copy the edit layer onto that layer (`CoPY`) |
| 1-9 | Open that Settings page directly |
| Settings | Open the system menu (`SYS`); with a menu open, it closes it as Settings alone does |
| 0 | Panic: every note off, the pedal cleared, the sequence stopped (`PAnC`) |

`VE.A` and `VE.F` are ordinary routes, the ones MOD ASSIGN lists and the web page's Velocity knobs turn, on the layer
you're editing and saved with the patch. At 0 the route plays nothing (a slow turn of `VE.F` stops there); turning on from
there within 5 s keeps its slot and its Both mark, and after 5 s at 0 it's removed with its mark, when turning up adds it again. A link between the layers doesn't reach a route: on a linked layer they still edit that layer's own. With the
layer's 16 routes taken, none at 0 and none of this kind to adjust, the display says `FULL` and nothing changes. A negative
velocity → VCA route, which only MOD ASSIGN or the host can make, shows as it is (`-40`): turning down leaves it, turning
up replaces it, from 0.

These two turn by how far the knob moves, so with the knob at the top of its travel the depth can't go above where it is,
and turning down far enough to come back higher passes 0, which costs nothing unless the depth rests there for 5 s. To go
higher without that, turn the knob down a little under Shift and let go: with pickup on it now waits, so it can come further down without Shift as far as its
own value without changing anything, and from there it has room to go up under Shift.

When Shift is released the knobs go into pickup, as after loading a patch, so letting go doesn't move anything
(with pickup off too: a knob takes over when you move it after). M VOL only does if you turned it under Shift: the
level stays until the knob comes back to it, with the dot, so a volume knob left at the bottom has to come up past
the level before it can bring it down. Left alone under Shift it's where its knob is, as always.

## Clock

Synced LFOs, cycling envelopes and the sequence follow one clock, chosen with Shift + Sync Clock (`nIdI`, `Int`,
`SYnC`; also the web page's Voice section or `pro800 set clock`), a system setting that survives power-off (stored about
a second after the last change, see Settings menu):

- **MIDI** (the default): MIDI clock, Start, Continue and Song Position as they come, from USB or the 5-pin
  socket. Without a clock the synced things run at the internal tempo.
- **Internal**: the firmware's own clock, 30-300 BPM. **Tap Sync Clock** two or more times to set it (`tAP`, then
  the BPM; the last tap is a beat), or `pro800 set bpm`, or the web page. **Hold Sync Clock** half a second to
  restart the bar (`StAr`): the next tick is the downbeat, so synced LFOs line up. The tempo is remembered.
- **SYNC IN**: the rear jack's pulses set the tempo and the phase, two pulses per quarter note (Korg-style). Not
  yet tried with a real clock source.

The Sync Clock LED blinks on the beat of whichever clock is in use, so a missing MIDI clock shows at once. For a quiet
panel, the system menu's key 0 (`bEAt`) turns that off.

## Settings menu

Settings opens it (LED on, `SEt`). A number key picks a page, VALUE changes the value (with Shift held, ten at a
time on a page with more than 20 values), and Settings closes it.

| Key | Page | Values |
|---|---|---|
| 1 | `SYnC` / `SYn2`: selected LFO's sync | `FrEE`, `CLoC` |
| 2 | `trIG` / `trI2`: selected LFO's retrigger (2 again: a one shot's cycles, `Cn.1` / `Cn.2`) | `FrEE`, `1St`, `EACH`, `PoLY`, `1Sht`, `1S.Po`; cycles `1` … `99` |
| 3 | `LAYr`: layer mode (Arp Up-Dn: `Lr.Uo`, the voices per layer) | `OFF`, `SPLt`, `StAC`, `CHAn`, `8CH`, `nPE`; `AUto`, `1-7` … `7-1` |
| 4 | `SPLt`: split note | 0-127, or play a note |
| 5 | `trAC`: keyboard tracking (also the switch) | `OFF`, `HALF`, `FULL` |
| 6 | `En.A` / `En.F` / `En.3` / `En.4`: envelope mode (6 again: next one; Arp Up-Dn: its trigger `tr.A`, timing `tI.A`, curve `CU.A`, cycles `Cn.A`; ATT / DEC: delay / hold) | `AdSr`, `dAHd`, `CYCL`, `8bAr` … `1-32`; trigger `dn`, `UP`; timing `SEC`, `SYnC`; curve `AnLG`, `LIn`, `SUEL`; cycles `LOOP`, `1` … `99` |
| 7 | `bEnd`: pitch bend range | 1-12 semitones (default 2) |
| 8 | `dEtU`: unison detune, cents between the outermost voices | 0-100 (default 14) |
| 9 | `UOIC`: the edit layer's voice mode | `POLY`, `nono`, `LEG` |
| 0 | `drFt`: drift | 0-99 |

Settings live in the patch, so save the patch to keep them.

### System menu

Hold Settings (0.6 s: `SEt` first, then `SYS`), or press Shift + Settings. The Settings LED blinks while it's open.
The same keys pick its pages, VALUE changes them (Shift: ten at a time on the long ones), Settings closes it, and
Shift + 1-9 goes to a page of the settings menu instead.

| Key | Page | Values |
|---|---|---|
| 1 | `CHnL`: the MIDI channel it listens on (also Shift + NOISE). Arp Up-Dn: `nPE`, MPE input (see [MPE](#mpe)) | `ALL`, 1-16; `Auto`, `on`, `PAtC` |
| 2 | `P.UP`: knob pickup (also Shift + PMOD FIL ENV) | `on`, `OFF` |
| 3 | `CC.A`: CC A's controller (also Shift + A LEVEL) | 1-127 (default 11) |
| 4 | `CC.b`: CC B's controller (also Shift + B LEVEL) | 1-127 (default 2) |
| 5 | `CLoC`: the clock source (also Shift + Sync Clock) | `nIdI`, `Int`, `SYnC` |
| 6 | `tEnP`: the internal clock's tempo (also tapping Sync Clock) | 30-300 BPM |
| 7 | `InIt`: your init patch, what a held Perf loads | `nonE` (the built-in sound), `P  1` … `P128` |
| 8 | `dIn`: MIDI out (Arp Up-Dn: `nOtE`, `CH.ou`, `CL.ou`, `Pt.CC`, `PC.ou`; see MIDI out) | `tHru`, `Out`, `nErG`; `OFF`, `In`, `PLAY`; `FoL`, 1-16; `OFF`, `on` |
| 9 | `diSP`: how long a knob's or a button's value stays on the display | `Auto` (as ever, a second or so), `StAY` (until something else shows), 2-20 s |
| 0 | `bEAt`: the Sync Clock LED on the beat | `on`, `OFF` |

Perf and Rec do nothing while it's open.

**The display's hold** (key 9) keeps an edit on the display: a knob's value, a button's name, a Shift value, VALUE's
tenth. With `StAY` it stays until something else shows, and with seconds it stays that long from when it showed.
Messages (`donE`, `PAnC`, `HoLd`) and menus go as ever. VALUE fine-adjusts a knob's value for as long as it shows: with
`StAY` until something else shows (a button, a message, a loaded patch), and only then does it step the patches again.

**Your init patch:** with a slot chosen here (or by Rec, the slot, Perf), a held Perf loads that patch as a
template: its sound, routes, layer settings and step sequence, but not its slot: the slot number stays where you
were, and Rec, Rec saves there. That's the template's own slot if you were on it (as straight after Rec, the slot,
Perf), so choose another slot to keep the template as it is. The display says `InIt.` with a dot (the built-in sound has
none), and Shift + Perf undoes it as any load. If the slot is empty, Perf gives the built-in sound. A format sets it
back to none.

**System-wide settings** need no save: the MIDI channel, CC A / B, knob pickup, the clock source, the tempo, your
init patch, the CC map, MIDI out, the display's hold and the beat LED. They take
effect and read back at once, and the synth stores them about a second after the last change, so a knob sweep or a run
of taps costs one write to the memory. Turning the power off inside that second loses the change. An update, an
autotune, loading another patch, a save on memory never formatted or a format stores them straight away.

## Tuning

Tune measures every oscillator and filter and stores the tables in the EEPROM, where they survive firmware
updates. It takes about 25 seconds, silent, with `tUnE` on the display; incoming notes are discarded meanwhile, and the
clock keeps running. A new firmware tunes by itself the first
time if it finds no tables, or tables made for a different way of writing the CVs (0.7.8 and 0.7.9 each did this once after their
update: its refresh holds slightly different voltages, and the old tables read up to 28 cents sharp with it). Retune
after the synth has warmed up for best results: the filters keep moving for about an hour after switching on, by nearly 200 cents at
the low notes when measured on the synth, while the oscillators stay within a couple of cents.

An update keeps the tables, so it doesn't retune by itself. Retune after moving the synth to another place, power supply
or computer, too: the tables are what was measured where it was. One synth read 7-33 cents flat on the oscillators
(more going up) and about 200 cents sharp on the low filters after a move, until Tune put it right.

## The web page

Open https://klaine.github.io/pro-8000/editor/ in **Chrome or Edge**, or start it from the repository with
`scripts/web.sh` and open http://localhost:8800. It needs WebMIDI with SysEx, which Safari and the desktop app's built-in
browser don't offer. Click Connect; from then on the page connects by itself whenever it opens, on the tab you left, and
again about 3 s after a PRO 800 comes back (a power cycle, a replug, after an install). It stays off a synth in its
bootloader or on stock and says so; while an installer runs in another tab it lets go and comes back afterwards. The
header links the two guides (How it works, Sound design), and the PRO·800 logo the site's home page, all in the same
browser tab: coming back reconnects and restores the routing.

The page works with any firmware from the 0.9.0 release on, and shows what the connected firmware has: with an
earlier build it hides what that build lacks (the Timing menu and the Cycles knob, and the Trigger menu while an
envelope cycles), the Device cheat sheet describes that build's panel, and the status line says what's missing.

The arrows beside the patch name in the top bar load the previous or next patch, as VALUE does on the panel: an empty slot gives the init sound, and the ends go round. A run of clicks loads where it stops. What wasn't saved goes with the load, and Undo brings it back.

**Init** in the top bar, beside the layer buttons, loads what a held Perf loads on the panel: your init patch if one
is set (the System tab's Init sound, from 0.10.0), else the built-in init sound. It isn't saved anywhere. **Undo** beside it brings back the sound before the last patch load or Init, and again redoes, as Shift + Perf does on the panel.

A knob turned on the page shows its value on the synth's display too, as the knob itself would (from 0.10.0); the
page's other changes (settings, buttons, presets loading) leave the display as it is.

| Tab | What it does |
|---|---|
| **Sound** | On top, the synth's own faceplate: oscillators, poly-mod, LFO-MOD (with a rotary for LFO 1's nine shapes), noise, glide, filter (its Env select switch is the keyboard-tracking switch, as on the synth: down, middle and up make the four ADSR knobs edit the filter envelope, Env 3 or Env 4; it follows the synth's switch, and a click holds until you move that), amplifier, Macro 1 (M TUNE) and volume, with knurled knobs and bat-lever switches laid out as on the synth. Values show under the pointer, or always with the Values switch. The filter and the amplifier each have a **Velocity** knob, first in their envelope row: the depth of the edit layer's route Velocity → Cutoff (−99 to +99; negative closes the filter on harder notes) and Velocity → VCA (0 to 99). That's the same route the mod matrix lists and MOD ASSIGN edits, kept nowhere else, so all three agree and the ring on the Cutoff knob follows. At 0 it reads `off` and plays nothing, and the route stays in the mod matrix at 0 for 5 s, keeping its slot and any Both mark if you turn back; then it's removed. Turning creates it; a double-click takes it off the same way (0, not the init sound's depth). With all 16 of the layer's routes in use, none at 0 and no route to turn, the status line says so and the knob stays where it was. A negative Velocity → VCA route (the mod matrix can make one) does nothing on its own, only taking back some of what another route into the VCA takes away, so the knob rests at 0 with the number in red and leaves the route as it is until you turn the knob up, which replaces it; the matrix's Range reads "none on its own". A route marked Both reads `both` beside its depth: it's one route, so turning it changes both layers' voices. Through 0 it stays as it is; 5 s at 0 removes it and its mark, and the status line says so, and turning up after that brings it back as this layer's alone. The other layer's Both route on the same destination reads `+L1` or `+L2`: it plays here too and this knob doesn't touch it. Links don't take routes: linked or not, layer 2's Velocity knobs are layer 2's own routes. A red arc around a knob is its modulation range: how far the edit layer's mod routes can move it from where it stands (both ways for sources that swing either side of the middle, one way for 0-to-1 sources); when two or more sources move one knob, each gets a thinner arc of its own under the scale, outer to inner in the routes' order, with the combined arc outside the scale; hover for the routes and what each adds in real units. Each oscillator section shows its waveform (as measured at the output: the enabled waves added at their own levels and pulse width, the saw falling), the filter section its response curve (above its knobs) and the envelope its ADSR knobs are editing, and the amplifier its envelope; under each envelope picture are its Mode menu (ADSR / DAHDSR / cycle / synced cycle), Trigger menu (key down / key up), Timing menu (seconds / note values), Curve menu, Delay and Hold knobs (DAHDSR), Cycles knob (cycling) and ⇆ to copy it from the other layer (in the filter section they follow the Env select switch). Below it, "Beyond the panel": Env 3 and Env 4 (picture, Mode, knobs, ⇆), LFO 1 and LFO 2 (shape, rate, amount, delay and fade, sync, retrigger, Cycles knob for a one shot, routing, depth bars to VCA / cutoff / pitch A and B / PWM, the step grid for the Steps shape; LFO 1's rate, amount, shape and routing are also on the faceplate), voice settings (layers, filter keytracking, voice mode and note priority, drift, scale and root, morph, Mutate, bend, detune), the mod matrix (the titles of Voice, Mod matrix and Sequencer fold their sections away, open by default, and the browser remembers; Via multiplies a route: source × via × depth, by a number from 0.01 to 8, 1 being plain, or by any source but Fixed, so depth 99 via 0.25 into an LFO rate is exactly one octave and via 2 into a pitch is ±48 semitones, and the mod wheel as Via brings a route in as you push it; a source that swings both ways flips the route's direction, and a macro can't be the Via of a route into a macro. Past their ends levels simply stop, pitch stops being in tune and then stops, and rates and times stop at 256× either way. Changing a route's source or destination swaps it at once, in its row; Remove sets a route to 0; a row at 0 plays nothing, its Range says so, and it goes after 5 s, or its slot goes to a new route if the table's otherwise full; the slider moves a depth in whole steps, and the number beside it takes steps of 0.1, typed or with the arrow keys, so depth 53.5 is there for a pitch that falls between 53 and 54 (the panel shows the tenths and sets whole numbers: VALUE takes 53.5 to 54 or to 53, and a whole number set there, or with the slider, replaces the tenths); each route's Range in the destination's own units: semitones or cents of pitch, semitones of cutoff, a × factor on a time, per cent of a level, and for a cutoff or a time where that takes the knob from where it stands; an LFO rate's Range is the rates it reaches, in Hz or, when the LFO is synced, in note values such as 1/4 – 1/64, with the octaves under them; with a knob for each macro's offset: its ring is what the routes into the macro can add, the text beside it what feeds and what it drives) and the sequencer. Drag a knob up and down (shift: fine), scroll over it or use the arrow keys; double-click resets it. The red screen shows the last control you touched and the patch; click the patch's name there to rename it (Enter or clicking away saves it to the slot, Escape leaves it). Layer 1 / Layer 2 are in the header; knobs, depth bars and the mod matrix edit that layer. It follows the synth about once a second; moving a control puts that knob in pickup on the panel. Amber knobs are shared by both layers (mixer levels, noise, resonance, PW A / B, poly-mod osc B, volume). |
| **Device cheat sheet** | How to reach everything this firmware adds from the synth's own panel: the remapped buttons, the display, patches, layers, LFOs, envelopes, mod assign with its source keys and destinations, the settings menu, MIDI and recovery, and what's web-only. |
| **Patches** | Load, save the current sound to any slot, rename, clear, export one patch as a `.p8p` file and import it into any slot, back up all 128 as a `.bin` and restore that file over every slot. Kind and the scan say "stock or unreadable" for anything neither empty nor ours (a stock patch and a damaged record read the same). Restore everything on memory holding stock or unreadable data and no patches asks for a format first; on empty, never-formatted memory it works and marks the memory as PRO-8000's. Save here, Import and the JSON box's save check the slot on the synth first, and ask if it holds something or doesn't answer. **In one go:** format the patch memory, copy the whole factory bank into the empty slots, or install the preset bank (73 sounds into P1-P66 and P75-P81, from the page's own copy, or a bank file such as the release's `pro8000-presets-<version>.json`; a bank pasted or opened in the JSON box installs too), each after a confirmation. Empty slots are hidden unless "show empty slots" is ticked. **Sound as JSON:** the current sound as JSON in the preset files' format (`presets/README.md`: knobs 0-99, buttons, settings, routes, LFO step patterns, the sequence, the morph target, by the `pro800` tool's names): show it in the text box, copy it, or download it as a `.json` file. Paste JSON into the box (or open a `.json` file, such as one of `presets/`) to load it into the sound: it starts from the init sound and sets what the JSON names, after checking every name and range, and settings the connected firmware hasn't got are left out with a note. Then save it into a slot with its name. A file from here installs with `presets/install.sh` too. Copy factory sounds into empty slots. |
| **Play** | An on-screen keyboard (also playable from the computer keyboard), and a MIDI router that forwards another MIDI input, such as the Ableton Move, to the synth. The browser remembers the router's input and its clock box, and routes again whenever that input is there (after a reload, or when it's plugged back in); choose (off) to forget it. |
| **System** | Firmware version, timing, autotune and the tuning tables, knob pickup on or off (0.9.3), and the Init sound: the built-in one or your init patch (0.10.0). |
| **Panel mapping** | The developer tools used to map the panel. |

## The command-line tool

`scripts/tools.sh` builds `build/pro800` on a Mac. On Windows there's nothing to build: use `python tools/pro800.py` where
this manual says `build/pro800` (it needs Python 3.8 or later). `build/pro800 help` lists every command. The ones you'll use most:

```
build/pro800 settings
build/pro800 params 1
build/pro800 patches
build/pro800 patch rename P7 Warm Pad
build/pro800 factory import 12 P101
build/pro800 set shape 1 2 drift
build/pro800 route 1 env3 lfo-amount 30
build/pro800 install build/pro800-0.9.5.syx --yes
```

A forced factory import (`factory import <f> <slot> --force`) replaces the whole slot: the sequence that was there goes
too.

## Updating, recovery and going back to stock

**The easy way is the [installer page](https://klaine.github.io/pro-8000/editor/install.html)** (Chrome or Edge on a
computer). It sees what the synth is running and walks through the rest, asking you to hold 0 and 7 only if it has to:

- **Install PRO-8000:** flashes the current release, and if you want, initialises the patch memory and installs the
  preset bank. Coming from stock, it first saves a memory image, your only copy of your stock patches.
- **Back to stock:** fixes the patch memory while PRO-8000 still runs, flashes stock 1.4.6 from a file you provide
  (see step 3 below for where SynthTribe keeps it on a Mac; this site can't share Behringer's firmware), and tells you
  what's left to do on the synth. On Windows SynthTribe leaves no file to provide, so fix the patch memory from the web
  editor and flash with SynthTribe itself (step 3, route 1).

Before you start, quit SynthTribe and close anything else that uses MIDI, MIDI patchbays and other browser pages
included. One stray message makes the bootloader refuse the update and stop answering, though nothing is harmed: close
it and try again. Editor tabs in the same browser let go of the synth by themselves and come back when it's done, and a
second installer tab says another one is running and keeps off the synth until it finishes.

The rest of this section is the same thing by hand, with the command-line tool.

- **First install:** after flashing from the stock firmware the slots are empty or unreadable; fill them from the
  web page (see Patches: "Filling the slots after installing").

- **Update:** `build/pro800 install build/pro800-<version>.syx --yes` puts the synth into update mode, waits 8 s for
  the bootloader's MIDI port to settle (a page left open finishes looking at it by then), flashes it and waits until it
  runs the file's version. Patches and tuning stay. If the stock firmware doesn't go into update mode, it stops without
  flashing: hold 0 and 7 at power-up, then run it again. If the synth reaches its bootloader but the MIDI port doesn't
  appear, nothing was flashed: restart the MIDI service or replug the USB cable, then run the `flash` command it prints.
- **By hand:** `build/pro800 update-mode --yes` restarts the synth into its bootloader. It erases flash sector 4, so the
  synth stays there until it gets a firmware (without `--yes` nothing is sent and the tool says this). The way back is
  `build/pro800 flash <file.syx> --yes`, with PRO-8000 or a stock firmware `.syx`.
- **If a firmware won't start:** hold buttons **0 and 7** while switching on to reach the bootloader. Then flash
  any firmware `.syx` with `build/pro800 flash <file.syx> --yes` or Behringer's SynthTribe. The bootloader can't be
  overwritten from here.
- **`CrSh` on the display:** for 1.5 s at a start, where the version goes, it means the last run crashed and the synth
  restarted itself. It plays on as usual, though a sound you hadn't saved is gone. After three crashes without 10 s of
  running between them it stays frozen instead of restarting: switch it off, hold 0 and 7 and switch it on for the
  bootloader. `build/pro800 fault` (0.9.4 or later) prints the last crash, for a bug report; switching off clears it.
  `build/pro800 fault-test --yes` crashes the synth on purpose, to try this, and prints the record once it's back. If it
  says the record matches the one from before the crash, switch off and on and run it again.
- **No working crystal:** the synth still starts, on its internal clock. The panel and the 5-pin socket work, USB doesn't
  (so no web page or tool reaches it, and a crash record can't be read), and everything runs slower. The way to the
  bootloader is buttons 0 and 7 at power-up.

**What `flash` refuses, and what its messages mean.** `flash`, `flash --dry-run` and `install` check the file first and
send nothing if it holds only a header, is under 10,000 bytes, has no `BEHRINGER PRO 800` and version in its header, or
has blocks out of order, missing, or not as many as the header's size says (the file is cut short: get it again). Then
`flash` stops at the first thing that goes wrong and exits with an error:

| It says | What happened |
|---|---|
| `the bootloader did not accept the header; nothing was written` | No `03 31` came back within 7 s after the erase wait. Is the synth in its bootloader? |
| `the bootloader refused the update: 01 00 xx` | It turned a block down. `01 00 07` usually means something else was talking to the synth. |
| `the bootloader did not confirm the update` | No `01 00 00` within 6 s of the last block. An earlier OK doesn't count. |

Before the bootloader has accepted the header, it adds: if the synth still plays, it wasn't in its bootloader and nothing
changed. After that, the synth stays in its bootloader until it gets a firmware. Nothing is harmed either way, and the
bootloader takes a fresh header without a power-cycle: close other MIDI software and run `flash` again. Or hold buttons
0 and 7 at power-up. A stock firmware `.syx` also brings it back.

### Going back to the stock firmware

The installer page does steps 2 to 4 for you. By hand, do these steps in order. **Fix the patch memory (step 2) before you flash stock (step 3):** the stock firmware can't
read PRO-8000's patches, and the step 2 tools only work while PRO-8000 is running.

**What has been tested:** one synth went back to stock 1.4.6 by route A and by route B in step 2, each time with
route 2 in step 3. On that synth the SynthTribe route (route 1) has failed every time on a Mac but worked on Windows,
so read its note first.

**1. Save your PRO-8000 sounds (optional).** Open the [web editor](https://klaine.github.io/pro-8000/editor/) in Chrome
or Edge, go to the Patches tab and click **Back up everything**. Only PRO-8000 can read this file, so it is useful only
if you come back to PRO-8000 later: **Restore everything** on the same tab writes it back.

**2. Fix the patch memory.** Choose one route. Leave the synth switched on, running PRO-8000.

- **Route A: you saved a full EEPROM image of your synth before you first installed PRO-8000** (with `pro800 eeprom`).
  This puts back your stock patches and settings exactly. It needs a Mac and the command-line tool: clone this
  repository, run `scripts/tools.sh`, then run:

  ```bash
  build/pro800 eeprom-write <your-image.bin> --yes
  ```

  Wait for the line `verified: the EEPROM matches`. The message then says to power-cycle the synth: don't, go straight
  to step 3. Use only an image from your own synth, because it holds that synth's data as well as its patches. If a
  block fails or the read-back differs, it says the memory is half old, half new: run `eeprom-write` again, or
  `format --yes` and go on by route B.

- **Route B: you have no image.** Your original stock patches can't be brought back from the synth, because PRO-8000
  overwrote them. In the web editor's Patches tab, click **Format the patch memory**. Every slot becomes empty, which
  is also how the stock firmware stores an empty slot. The 100 factory sounds stay in the EEPROM, and step 4 brings
  them back. If you kept `.syx` patch backups from before installing, you can load them after step 4.

**3. Flash the stock firmware.** First quit Chrome, Edge, and any other program that uses MIDI, completely (Cmd+Q on a
Mac). An open editor page can make the update fail, because the bootloader's USB port is also called "PRO 800". Connect
the synth by USB. Switch it off, hold buttons **0** and **7**, and switch it on. The display shows `boot` and stays there, which means
the bootloader is ready, so let go of the buttons. Then choose a route.

- **Route 1: SynthTribe.** Open Behringer's SynthTribe, go to **Update**, and start the update. It downloads the
  current stock firmware itself. It may show the PRO-8000 version number or `0.0.0` as the current firmware; that's
  normal. Clicking update changes the display to `UPDA`.

  *On Windows this seems to work:* SynthTribe 2.6.7 on Windows 11, started after the synth was already showing `boot`,
  put 1.4.6 back on our synth. Only that one version and computer have been tried, so check the result in step 4.

  *On a Mac it has never finished on our synth* (SynthTribe 3.2.4, macOS 26, Chrome closed): the bar stays at 0% or 1%
  and the display stays on `UPDA`. PRO-8000 isn't running at that point, so the cause isn't in its code. If the bar
  hasn't moved after 2 minutes, quit SynthTribe, switch the synth off and on with 0 and 7 held again, and use route 2.
  The stalled attempt does no harm.

- **Route 2: the command-line tool (Mac).** Run SynthTribe's update once so that it downloads the firmware, then quit
  it, even if the bar is stuck. The file is in `~/Library/Caches/com.behringer.synthtribe/fsCachedData/`. It has a random name and is about
  169 kB. (SynthTribe 2.6.7 on Windows leaves no such file: after its update there was no copy on any drive.) Copy it
  somewhere and name it `pro800-stock.syx`, then run:

  ```bash
  build/pro800 flash pro800-stock.syx --yes
  ```

  It takes about a minute. A good update prints a reply ending in `03 31 F7` near the start and one ending in
  `01 00 00 F7` at the very end. It stops at a block answered with `01 00 07`, which means something else was talking
  to the synth: quit it and run the same command again. The bootloader takes a fresh header without a power-cycle.

**4. Check the result.** Switch the synth off and on if it hasn't restarted by itself. It should start as a stock
PRO-800, showing a patch number such as `A-13`. SynthTribe, or `build/pro800 version`, should show the stock version
(`firmware 1.4.6` when this was written); if the tool gets no reply, wait a few seconds and try again. The bootloader
also answers version requests, so a number alone doesn't prove the flash worked: the synth must also start and play.

After route B, the synth is out of tune and its slots are empty, so a key plays a plain saw with the filter open.
Finish it like this:

1. Press **Tune** and let it finish. It takes longer than PRO-8000's Tune, going voice by voice.
2. Press **Settings**, then **0**, then **0** again to confirm the factory reset. Don't switch off during it.
3. The 100 factory sounds are back in the first 100 slots, starting with "Organ I". The other 300 slots stay empty.
4. The reset also returns the system settings to their defaults. The MIDI channel goes back to `DIPS`, so set it again
   if your MIDI source plays on one channel.

**If it goes wrong:** the bootloader can't be overwritten. If the tool says `MIDI port "PRO 800" not found`, wait a few
seconds and run it again. If the display stays on `boot` after a flash or shows `noFW`, switch the synth off and on,
then go back to step 3. To return to PRO-8000 at any point, enter the bootloader the same way and
flash a PRO-8000 `.syx` from the [releases](https://github.com/klaine/pro-8000/releases).

## Known limitations

- Waveform levels within one oscillator (e.g. saw louder than triangle on oscillator A) can't be mixed: the
  waveform buttons are on/off lines to the voice board. Put the second waveform on the other oscillator instead.
- Oscillator B with all its waveforms off is silent, except while poly-mod from it is in use (PMOD OSC B up with
  FREQ A or FILTER on): then a thin pulse of it can still be heard. Its square has no on/off line, so it's switched
  off by pushing the pulse width to an end, and the silent end would detune oscillator A and the filter through
  poly-mod.
- SysEx works over USB only, and goes out on USB only. The sequencer, scale, morph and note priority are set on the
  web page only.
- The THRU socket's switch between the hardware's copy of IN and the synth's own (`MIDI_SEL`) was found on the
  schematic, not measured: if `Out` sends the IN socket's messages and `tHru` sends nothing, the level is the other
  way round (see NOTES).
- `nErG` has the socket's 31250 baud for both streams: IN sending at full rate (a long SysEx dump) while the synth adds
  its own clock or notes fills the forward buffer (128 bytes, a few seconds of it) and bytes are lost. Merge a dump
  with clock out off and the synth quiet.
- 128 patches, each with its sequence; the 0.7.x patches are not carried over (the EEPROM backups keep them).
- The LFO routing buttons are latches with no LEDs: LFO 2's routing shows only on the display when toggled, and on
  the web page, and after an LFO 2 toggle a button no longer shows LFO 1's routing until it's pressed once with LFO 1
  selected (that press changes nothing).
- Going to manual mode (Preset) makes every button live, so LFO 1's routing jumps to what the buttons show.

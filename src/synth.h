// The synth engine: 8 voices, one or two layers, four ADSRs per voice, two LFOs per layer, a mod matrix, glide and
// poly-mod, all set
// from the front panel. Pitch and filter modulation are worked out in semitones and turned into CVs through the
// autotune tables, so every voice's oscillators and filter track in tune.
#ifndef SYNTH_H
#define SYNTH_H

#include <stdint.h>
#include "mod.h"
#include "store.h"

typedef enum {
    LAYER_OFF,     // one sound on all 8 voices
    LAYER_SPLIT,   // layer 1 below the split note, layer 2 from it up; 4 voices each
    LAYER_STACK,   // every note on both layers; 4 voices each
    LAYER_CHANNEL, // MIDI channel 2 plays layer 2, every other channel layer 1; 4 voices each
    // One sound, a voice per MIDI channel, each mono with its own pitch bend, pressure and CC 74:
    LAYER_VOICE_PER_CHANNEL, // channels 1-8 play voices 1-8 (bend range: the bend setting); other channels, nothing
    LAYER_MPE,               // MPE: a zone's master channel reaches every voice of the zone, each note on a member
                             // channel takes a voice of its own as it starts (synth_mpe_*() below)
    LAYER_MODE_COUNT
} layer_mode_t;

typedef enum {
    OSC_TUNE_SEMITONES,
    OSC_TUNE_OCTAVE,
    OSC_TUNE_FREE,
    OSC_TUNE_FIXED,
    OSC_TUNE_MODE_COUNT
} oscillator_tune_mode_t;

void synth_init(void);
void synth_note_on(uint8_t note, uint8_t velocity, int channel); // channel 0-15
// 8CH: the voice a MIDI channel (0-15) plays, or -1 (none; and in MPE always: its voices go to notes as they start),
// and what its channel's messages do to that voice.
int synth_channel_voice(int channel);
int synth_channel_plays(int channel); // 0 for a channel the mode gives nothing to play (8CH: channels 9-16)
void synth_voice_note_on(int voice, uint8_t note, uint8_t velocity);
// A release with no key's velocity of its own: a sequence step ending, all notes off, a note-on at velocity 0 (MIDI's rule)
#define RELEASE_VELOCITY_NONE 64
void synth_voice_note_off(int voice, uint8_t note, uint8_t release_velocity);
void synth_voice_bend(int voice, int value); // 14-bit, centre 8192
void synth_voice_pressure(int voice, uint8_t value);
void synth_voice_timbre(int voice, uint8_t value); // CC 74
void synth_timbre(uint8_t value, int layers);      // CC 74 for the layers a channel plays (a mod source)

// MPE (0.10.6). Channels as main.c numbers them (0-15, counted from the MIDI channel setting). The lower zone's master
// is channel 0 and its members 1..n; the upper zone's master is 15 and its members 15 - n..14. Until an MCM (RPN 6 on
// a master channel) says otherwise the lower zone has 15 members and the upper none. With both zones, the lower plays
// layer 1 and the upper layer 2, sharing the voices as split does; one zone alone plays layer 1 on every voice.
enum { MPE_NONE, MPE_LOWER_MASTER, MPE_LOWER_MEMBER, MPE_UPPER_MASTER, MPE_UPPER_MEMBER };
int synth_mpe_role(int channel);               // in the zones as they are, whether MPE plays or not
int synth_mpe_member(int channel);             // 1: MPE plays, and the channel is a member's
void synth_mpe_zone(int upper, int members);   // an MCM: 0-15 members (the other zone gives way); bend ranges reset
int synth_mpe_zones_set(void);                 // 1 if either zone has members
void synth_mpe_bend_range(int channel, int cents); // RPN 0 on a zone's channel: its master's or its members' range
void synth_set_mpe_input(int on);              // every patch plays MPE, whatever its own layer mode (main.c decides)
layer_mode_t synth_patch_layer_mode(void);     // the patch's own layer mode, as it's shown and stored
int synth_voice_played_channel(int voice);     // the channel a voice's note came on (a master's note: its master's)
void synth_mpe_note_on(int channel, uint8_t note, uint8_t velocity);
void synth_mpe_note_off(int channel, uint8_t note, uint8_t release_velocity, int pedal); // pedal: hold it until it's up
void synth_mpe_pedal_up(int layers);           // the notes it held on these layers go
void synth_mpe_bend(int channel, int value);   // 14-bit, centre 8192
void synth_mpe_pressure(int channel, uint8_t value);
void synth_mpe_timbre(int channel, uint8_t value);
// More mod sources from MIDI: the sustain pedal's state and the two assignable controllers (CC A / CC B), for the
// layers a channel plays; and which controller numbers those are (1-127, kept in the system settings)
void synth_set_pedal(int layers, int down);
void synth_cc_source(int which, uint8_t value, int layers);
int synth_cc_number(int which);
void synth_set_cc_number(int which, int number);
// MOD ASSIGN: the source touching a knob means (SRC_NONE if none): the LFO knobs the selected LFO, the ADSR knobs
// their envelope (the filter's per the keytrack switch).
int synth_source_for_pot(int pot);
// Shift (Sync Source held or latched): the filter ADSR knobs edit Env 3 and the amp ADSR knobs Env 4, with pickup;
// every other knob is frozen (main.c turns them into secondary values). Off again, the knobs pick up as usual.
void synth_set_shift(int on);
int synth_shift(void);
// The macros' hand-set offsets, per layer, -99..99: added to whatever is routed into them
int synth_macro_offset(int layer, int which);
void synth_set_macro_offset(int layer, int which, int value);
// Copies a layer's sound (knobs, Env 3 / 4, LFOs, routes, voice mode, macro offsets) onto the other
void synth_copy_layer(int from, int to);
// The layers (bit 0 layer 1, bit 1 layer 2) a key would play, and playing a note on given layers (the sequencer).
int synth_key_layers(uint8_t note, int channel);
void synth_note_on_layers(uint8_t note, uint8_t velocity, int layers);
// A sequence's LFO restarts (0.9.3): 0 from its steps, as any note; 1 from the keys pressed, the steps leaving the LFOs,
// their delay and fade alone. Per patch.
int synth_lfo_restart_keys(void);
void synth_set_lfo_restart_keys(int on);
void synth_lfos_key(int layers, int busy); // seq.c: a key went down on `layers`, `busy` already had one
// A note-off on given layers, and the layers a note-off on `channel` releases: the channel's layer in channel mode,
// else both (a key's voices stay on the layer they started on, wherever the split is now).
void synth_note_off_layers(uint8_t note, uint8_t release_velocity, int layers);
int synth_channel_layers(int channel);
void synth_all_off(void);
// Controllers, for the layers a channel plays (synth_channel_layers(): both, but in channel mode the channel's)
void synth_pitch_bend(int value, int layers);   // 14-bit, centre 8192
void synth_mod_wheel(uint8_t value, int layers); // 0-127, adds LFO depth (and is a mod source)
void synth_aftertouch(uint8_t value, int layers); // channel pressure 0-127 (a mod source)
void synth_poly_pressure(uint8_t note, uint8_t value, int layers); // per voice: those playing the note
// Reads the panel, advances glide and drift by dt seconds, works out what the ticks build on (synth_tick()), and sets
// every CV and gate.
void synth_update(float dt);
// The fast path, run between the parts of the CV refresh: advances the envelopes and LFOs by dt and sets the VCA CVs,
// the cutoff CVs when `cutoff` and the pitch CVs of `pitch_voices` (a bitmask), with the envelopes, LFOs and the
// routes from them into pitch, cutoff and the VCA as they are now. synth_update() works out the rest once a pass.
void synth_tick(float dt, int cutoff, unsigned pitch_voices);
unsigned synth_active_voices(void);     // bitmask: voices whose amp envelope runs (the rest are silent)
unsigned synth_take_fresh_voices(void); // voices started since the last call: their pitch goes out before their VCA
// Works out the pass terms and CVs of voices that started between two ticks (a bitmask), before their pitch goes out.
void synth_prepare_voices(unsigned mask);
int synth_any_gate(void);

layer_mode_t synth_layer_mode(void);
void synth_set_layer_mode(layer_mode_t mode);
int synth_split_note(void);
// Layer 1's voices in the two-layer modes (split, stack, channel), 1-7, the rest layer 2's; 0 = automatic: 4 + 4, or
// 7 + 1 (1 + 7) with exactly one layer mono or legato (0.9.0). Changing it releases every voice.
// Layer links (per patch, 0.9.3): in the two-layer modes, what layer 2 plays from layer 1's settings. Layer 2's own
// values stay stored and come back when unlinked; the host reads and writes them as they are, and the panel's
// knobs and pages edit layer 1 instead while the group is linked. A linked LFO is layer 1's LFO, phase included.
#define LINK_ENV(e)   (1u << (e))        // amp, filter, Env 3, Env 4 (ENV_CYCLE_* order): knobs and every mode
#define LINK_LFO(w)   (1u << (4 + (w)))  // LFO 1, LFO 2: rate, amount, shape, step pattern; LFO 2's destinations
#define LINK_FILTER   (1u << 6)          // cutoff, envelope amount
#define LINK_ALL      127u
int synth_layer_link(void);
void synth_set_layer_link(int bits);
int synth_env_edit_layer(int env); // the layer the panel edits this envelope, LFO or pot on
int synth_env_layer(int layer, int env); // the layer whose envelope `layer` uses: 0 for a linked one on layer 2
int synth_lfo_layer(int layer, int which); // the same for an LFO
int synth_param_layer(int layer, int param); // the layer whose value of a knob's parameter `layer` plays (its knob's)
int synth_lfo_edit_layer(int which);
int synth_pot_linked(int pot);     // this knob, on layer 2, is editing layer 1
int synth_layer_voices(void);
void synth_set_layer_voices(int n);
void synth_set_split_note(int note);
// The layer the per-layer knobs edit (0 or 1). Switching it puts those knobs in pickup.
int synth_edit_layer(void);
void synth_set_edit_layer(int layer);
oscillator_tune_mode_t synth_osc_tune_mode(int layer, int osc);
void synth_set_osc_tune_mode(int layer, int osc, int mode);
// Keyboard tracking (0 off, 1 half, 2 full) is a setting now: the keyboard-tracking switch picks which envelope
// the filter ADSR knobs edit (0 = bottom: filter envelope, 1 = middle: Env 3, 2 = top: Env 4).
int synth_keytrack(void);
void synth_set_keytrack(int amount);
int synth_env_select(void);

// Voice modes per layer (bits: mode | priority << 2)
enum { VOICE_POLY, VOICE_MONO, VOICE_LEGATO };
enum { PRIORITY_LAST, PRIORITY_LOW, PRIORITY_HIGH };
int synth_voice_mode(int layer);
void synth_set_voice_mode(int layer, int bits);
// Drift: slow random wander of each voice's pitch and cutoff, 0-99
int synth_drift(void);
void synth_set_drift(int amount);
// Scale quantize (bits: scale | root << 4, root 0-11 = C-B; scale 0 = off)
enum { SCALE_OFF, SCALE_MAJOR, SCALE_MINOR, SCALE_DORIAN, SCALE_PHRYGIAN, SCALE_LYDIAN, SCALE_MIXOLYDIAN,
       SCALE_HARMONIC_MINOR, SCALE_PENTATONIC_MAJOR, SCALE_PENTATONIC_MINOR, SCALE_BLUES, SCALE_WHOLE_TONE,
       SCALE_CHROMATIC, SCALE_COUNT };
int synth_scale(void);
void synth_set_scale(int bits);
// Morph: the target patch (its number + 1, 0 = none) and its knob values, which the Morph destination fades to.
// The caller loads the target's data (0 if it couldn't); applying a patch doesn't.
int synth_morph_target(void);
void synth_set_morph(int target, const patch_t *data);

// LFO 1 / LFO 2 (0 / 1): which one the LFO knobs, the shape button and the LFO routing buttons edit. Switching
// puts the LFO knobs in pickup.
int synth_lfo_select(void);
void synth_set_lfo_select(int which);
int synth_lfo_shape(int layer, int which); // lfo_shape_t
void synth_set_lfo_shape(int layer, int which, int shape);
// LFO 2's routing (LFO2_TO_* bits) per layer. Toggle: a routing button was toggled while LFO 2 is selected; flips
// that routing on the edit layer and keeps LFO 1's. Returns the new state, or -1 if it isn't a routing button.
int synth_lfo2_dests(int layer);
void synth_set_lfo2_dests(int layer, int bits);
int synth_lfo2_toggle(int s);

// Cycling envelopes per layer (ENV_CYCLE_* bits): attack, hold, fall, rest, again while the key is held (from key
// up: after the key is let go), endlessly or for a count of cycles per envelope (0 = endless, 1-99).
int synth_env_cycle(int layer);
void synth_set_env_cycle(int layer, int bits);
int synth_env_count(int layer, int env);
void synth_set_env_count(int layer, int env, int count);
// Envelope modes per layer, a bit per envelope (ENV_CYCLE_* order). Key-up trigger: the envelope starts when the key
// is let go (its delay, attack, hold, then the decay for its time, then the release from the sustain level; cycling,
// its cycles), stays at rest while the key is down, and fades with its release at the next key. DAHDSR: a delay
// before the attack and a hold at the top (0-99 each, on the attack's time curve: synth_env_extra_time()); it
// doesn't apply while an envelope cycles. The trigger applies in every mode.
int synth_env_trigger(int layer);
void synth_set_env_trigger(int layer, int bits);
int synth_env_dahdsr(int layer);
void synth_set_env_dahdsr(int layer, int bits);
int synth_env_delay(int layer, int env); // 0-99
void synth_set_env_delay(int layer, int env, int value);
int synth_env_hold(int layer, int env);  // 0-99
void synth_set_env_hold(int layer, int env, int value);
float synth_env_extra_time(int value);   // a delay or hold (0-99) in seconds
// Stage times in note values per layer, a bit per envelope: its time knobs (attack, decay, release; hold and rest
// while it cycles) and its delay and hold step through 0 and the clock divisions, 1/32 .. 8 bars, at the clock's
// tempo, instead of seconds. Synced cycling keeps its shares of the cycle instead.
int synth_env_tempo(int layer);
void synth_set_env_tempo(int layer, int bits);
// For the display: the step an envelope knob (stage 0-3) at `knob` sets on `layer` (the edit layer for the panel; a
// linked envelope is layer 1's); -1 if that stage isn't a note value (seconds, or the sustain level)
int synth_env_tempo_step(int layer, int env, int stage, float knob);
// Envelope curves per layer, 2 bits per envelope (envelope e at bits 2e): analog (an RC attack, exponential decay
// and release, the default), linear (straight lines, each stage full scale in its time) or swell (an attack that
// starts slowly and rises faster, the analog decay and release).
enum { ENV_CURVE_ANALOG, ENV_CURVE_LINEAR, ENV_CURVE_SWELL, ENV_CURVE_COUNT };
int synth_env_curve(int layer);
void synth_set_env_curve(int layer, int bits);

// Synced cycling per envelope (0 amp, 1 filter, 2 Env 3, 3 Env 4): 0 free, else an LFO clock division + 1. Synced,
// the cycle lasts that division and the four knobs share it out.
int synth_env_sync(int layer, int env);
void synth_set_env_sync(int layer, int env, int sync);
// For the display: the share (0..1) of a synced cycle that a knob (stage 0 attack, 1 decay = fall, 2 sustain =
// hold, 3 release = rest) at `knob` gets on `layer`; -1 if that envelope isn't synced.
float synth_env_share(int layer, int env, int stage, float knob);
// The envelope (0 amp, 1 filter, 2 Env 3, 3 Env 4) and stage (0-3) a parameter is; 0 if it isn't an envelope's
int synth_param_env(int param, int *env, int *stage);
// An envelope time knob in seconds: stage 0 attack, 1 decay, 2 sustain (a time only when cycling: hold, else -1),
// 3 release (rest when cycling).
float synth_env_time(int stage, float knob, int cycling);

// A layer's parameter (0..1, PARAM_COUNT of them: the knobs, Env 3 / 4, LFO 2) for the host; setting one puts its
// knob in pickup.
float synth_param(int layer, int param);
void synth_set_param(int layer, int param, float value);

// Mod matrix, per layer: the depth (-99..99, 0 = no route) of source → destination; setting 0 removes a route.
// Setting returns 0 when the layer's ROUTES are all used.
int synth_route(int layer, mod_source_t source, mod_dest_t dest);
// Depth 0 keeps the route in its slot, with its Both mark, playing nothing: sweeping through 0 loses nothing. After
// ROUTE_HOLD_MS at 0 synth_route_poll() (once a pass, with ms_ticks) takes it and the mark away; until then a depth brings
// it back, and a new route that finds no empty slot takes its. Returns 0 only when a new route finds neither.
#define ROUTE_HOLD_MS 5000
int synth_set_route(int layer, mod_source_t source, mod_dest_t dest, int depth);
// A route's Via (mod.h). Setting it returns 0 if there's no such route, it's no Via, or it's a macro on a route into a macro,
// which would depend on its own result. A new route starts at a number of 1.
// The same in tenths, -990..990 (0.9.5). A whole depth, from here or synth_set_route(), clears what was on it.
int synth_set_route_tenths(int layer, mod_source_t source, mod_dest_t dest, int tenths);
int synth_route_fine(int layer, int slot); // the tenths on that slot's depth (mod.h)
int synth_route_tenths(int layer, mod_source_t source, mod_dest_t dest); // the exact depth, as synth_route()
int synth_route_via(int layer, int slot);
int synth_set_route_via(int layer, mod_source_t source, mod_dest_t dest, int via);
// A route becomes another at once, in its slot with its Both mark, with no hold at 0. Onto a route that's there, that one
// takes the depth and this one goes. Returns 0 for a depth of 0 or what's no route.
int synth_move_route(int layer, mod_source_t source, mod_dest_t dest, mod_source_t to_source, mod_dest_t to_dest, int depth);
void synth_route_poll(uint32_t now);
const route_t *synth_routes(int layer); // ROUTES entries; source SRC_NONE = unused
// Bit r: route r of this layer plays on the other layer's voices too, in the two-layer modes (0.9.3)
int synth_route_both(int layer);
void synth_set_route_both(int layer, int bits);
// What touching a control means in MOD ASSIGN (DEST_NONE if it isn't a destination).
int synth_dest_for_pot(int pot);
int synth_dest_for_switch(int s);
// MOD ASSIGN: on puts every knob in pickup and keeps it there, however close it is to its value, so touching one
// only chooses a destination; off lets them pick up as usual. A button toggled while assigning keeps its routing.
void synth_freeze_knobs(int on);
// Knobs (bit = pot) that stay in pickup however close they come, while main.c uses them for something else (the
// envelope settings page: ATT and DEC set the delay and hold). 0 lets them pick up as usual.
void synth_freeze_pots(uint32_t mask);
// A latching button's state as the engine uses it (a loaded patch's, until the button is toggled), and setting it
// from the host, which holds the same way.
int synth_switch(int s);
int synth_probe(uint8_t *out); // the engine's state for the host's probe (55); returns the byte count (93)
void synth_set_switch(int s, int on);
void synth_hold_switch(int s);

// For the display: the edit layer's value of a pot (0..1), and whether the knob is still waiting to pick it up.
float synth_pot_value(int pot);
// A stepped knob's reading (FREQ A / B; LFO FREQ while its LFO is synced) as the engine takes it: the middle of its
// step, which changes with some hysteresis against pot noise. Other knobs' readings come back as they are.
float synth_knob_snap(int pot, float knob);
// What a knob position means for FREQ A / B (whole semitones, ±36) and FINE (cents, ±100).
int synth_knob_semitones(float knob);
int synth_knob_cents(float knob);
float synth_knob_tune_value(int layer, int osc, float knob); // semitones (octave mode too), or the MIDI note in Fixed mode
// ... and the other knobs with units: filter env amount and poly-mod filter env (semitones), cutoff (Hz), glide
// (time constant in seconds, 0 = off). LFO rates: lfo.h.
float synth_knob_env_amount(float knob);
float synth_knob_pmod(float knob);
float synth_knob_cutoff_hz(float knob);
float synth_knob_glide_s(float knob);
// M TUNE is Macro 1's knob (0.9.0): -1..1, 0 in the middle (with a little dead zone), added to the macro's offset
// and whatever is routed into it.
float synth_knob_macro(float knob);
// Per patch: pitch bend range (1-12 semitones), unison detune (0-100 cents between a stack's outermost voices) and
// the voices a note takes in unison (2-8; changing it releases every voice).
int synth_bend_range(void);
void synth_set_bend_range(int semitones);
int synth_detune(void);
void synth_set_detune(int cents);
// A sequence's arp (seq.h), per patch: the octaves above the first, the notes it adds, its Chaos. synth_arp_chaos() is the
// patch's plus the routes into it on the first of these layers, 0..1. The position is what the next notes on take as
// SRC_ARP_NOTE; the sequence sets it around its own notes.
int synth_arp_range(void);
void synth_set_arp_range(int octaves);
int synth_arp_extend(void);
void synth_set_arp_extend(int level);
int synth_arp_chaos_setting(void);
void synth_set_arp_chaos(int chaos);
float synth_arp_chaos(int layers);
void synth_set_arp_position(float position);
int synth_in_scale(int note); // 0 with the scale off
int synth_unison_voices(void);
void synth_set_unison_voices(int n);
// Chord memory (#36). Per layer up to 7 intervals above the key (1-127, ascending; 0 ends them), then a flags byte (0;
// bit 0 kept for unison stacks on each chord note). With Unison on, a layer with a chord plays it from every key in
// place of the unison stack (not in the per-channel modes); Unison off keeps it for the next time it comes on.
#define CHORD_NOTES 8 // the key and up to 7 more (CHORD_BYTES: store.h)
void synth_chord(int layer, uint8_t *out); // its CHORD_BYTES
// Sets it as far as it's valid (ascending, up to the first 0 or a step back); a change on a layer that plays its chord
// silences the voices. Returns the chord's notes, 1 for none.
int synth_set_chord(int layer, const uint8_t *bytes);
// From the keys held now on each layer in `layers` (the sequence's when it takes the layer): 2 or more notes set its
// chord, fewer clear it; counts[layer] gets the notes (0 cleared, CHORD_UNTOUCHED for a layer it left alone: not
// asked for, layer 2 with layers off, the per-channel modes). Returns the layers that got one.
#define CHORD_UNTOUCHED 127
int synth_capture_chord(int layers, uint8_t *counts);
void synth_unison_pressed(void); // the panel's Unison button: if it turns Unison on, what's held is the chord (stock)
int synth_pedal_down(int layers); // the pedal went down: with Unison on, 2 or more keys held are the new chord (stock)
int synth_take_chord_captured(void); // the layers the panel's button or the pedal gave a chord since the last call
void synth_chord_plain(int on); // the notes started meanwhile play without the chord (a sequence's own chord, the arp)
// The notes the voices play, for MIDI out (0.10.0): fn(layer, voice, note, on, velocity) as a voice's note starts, stops
// or moves (legato, a chord re-voiced: an off, then an on). A unison stack calls it for each of its voices.
void synth_set_note_out(void (*fn)(int layer, int voice, uint8_t note, int on, uint8_t velocity));
// The parameters (bits, PARAM_* order) whose knobs moved a 7-bit step since the last call, latched (after pickup) on
// the edit layer: knob moves out as CCs
uint64_t synth_take_panel_moves(void);
// CC A / B out (DEST_CC_OUT_A + which): 1 and the routes' sum over both layers (0..1) if any route reaches it
int synth_cc_out(int which, float *value);
int synth_chord_notes(int layer, uint8_t key, uint8_t *out); // what `key` plays on `layer` now (voiced); 1 without a chord
int synth_pot_pending(int pot);
// VALUE's fine adjustment of a knob's value (on the edit layer, as the knob edits it): `steps` of the knob's grid, a
// tenth of the 0-99 the display shows (990), a tenth of a semitone in free tuning (720), or a stepped knob's steps,
// starting from the nearest point of it. The knob then waits until it's turned. The new value, or -1 (M VOL).
float synth_nudge_pot(int pot, int steps);
// The parameter a knob edits now (Env 3 / 4 under Shift or the keytrack switch's page, LFO 2 while it's selected)
int synth_pot_param(int pot);
// The panel reported the knob at `reading` (0-4095): if that's 24 counts from where it began waiting, it's been turned,
// for pickup (a waiting knob takes over only once it has been), and one that rested on its value takes it over now.
// Call it before asking synth_pot_pending() for the display, so the first value shown is already the knob's.
void synth_pot_touched(int pot, int reading);
// Pickup (on, the default): a knob in pickup takes over once it reaches or sweeps past the stored value. Off (jump):
// it takes over as soon as it moves from where it was when it started waiting, jumping the value to its position.
// Either way a knob only starts waiting once it's free: one frozen by a gesture (Shift, MOD ASSIGN, the envelope
// page, Seq + FREQ) starts from where it is when the gesture ends, so letting go moves nothing. System-wide.
int synth_pickup(void);
void synth_set_pickup(int on);

// Patches: applying one puts every stored knob in pickup and holds each button's stored state until that button
// is toggled. Manual mode makes the whole panel live again. M VOL is never stored.
void synth_apply_patch(const patch_t *patch);
void synth_capture_patch(patch_t *patch); // fills everything but the name
void synth_manual(void);

#endif

// pro800: talks to a Behringer PRO-800 over USB MIDI (macOS, CoreMIDI).
//
// Read-only:
//   pro800 ports                          list MIDI ports
//   pro800 version                        firmware version
//   pro800 listen [seconds]               print everything the synth sends (default 20 s)
//   pro800 backup <dir> [first] [last]    dump system settings and patches as .syx (stock firmware only)
//   pro800 play <note> [options]          play a note, optionally recording and measuring it
//       --channel N (1-16 or "all"; default the synth's MIDI channel, else 6)  --hold S (default 2)  --velocity V (default 100)
//       --release V (the key-up's velocity, default 64; 0.10.0)
//       --record [audio device]  (default "Ableton Move Audio")  --wav <file>
//   pro800 record [seconds] [--window S] [--device D] [--wav file]
//                                         record the synth's audio, print level and pitch per window
//   pro800 fault                          the last crash the firmware recorded
//
// Changes the synth (only when you mean it):
//   pro800 update-mode --yes              reboot into the bootloader's update mode
//   pro800 flash <file.syx> --yes [--rate B/s] [--erase-wait S] [--dry-run]
//                                         stream a firmware update to the bootloader; fails unless it confirms
//   pro800 fault-test --yes               crash the synth on purpose and print the record
//
// Options for every command: --port <name> (default "PRO 800").
import AVFoundation
import AudioToolbox
import CoreAudio
import CoreMIDI
import Foundation
import IOKit

let helpText = """
Read-only:
  pro800 ports                          list MIDI ports
  pro800 version                        firmware version
  pro800 listen [seconds]               print everything the synth sends (default 20 s)
  pro800 backup <dir> [first] [last]    dump system settings and patches as .syx (stock firmware only)
  pro800 play <note> [options]          play a note, optionally recording and measuring it
      --channel N (1-16 or "all"; default the synth's MIDI channel, else 6)  --hold S (default 2)  --velocity V (default 100)
      --release V (the key-up's velocity, default 64; 0.10.0)
      --record [audio device]  (default "Ableton Move Audio")  --wav <file>
  pro800 record [seconds] [--window S] [--device D] [--wav file]
                                        record the synth's audio, print level and pitch per window

Probe (our firmware 0.0.9+):
  pro800 direct on|off                  stop/start the voice engine so CVs and gates stay as set
  pro800 cv <name> <value> ...          set CVs (osca1-8 oscb1-8 fil1-8 amp1-8 pmod vola volb master
                                        noise extfil pwa pwb res), values 0-65535 or 0x...
  pro800 gate <name> 0|1 ...            set gates (sawa tria sync sawb trib pmodfa pmodfil)
  pro800 measure [periods] [--timeout ms] [--repeat n] [--rising]
                                        time TUNE_CPR (the tuning comparator) in the synth
  pro800 tune                           run autotune in the synth (about 25 s) and save it
  pro800 tuning                         print the tuning tables (Hz per CV point)
  pro800 check [notes...] [--osc|--filters]
                                        play notes through the tables on every oscillator and filter (filters
                                        self-oscillating, 0.8.4+), print cents off
  pro800 dac-test [--bus-only|--timing-only|--clock]
                                        sweep DAC80501 buses and S&H waits, checked by osc A1's pitch (0.7.4+;
                                        silent; changes nothing stored)
  pro800 sh-waits <settle µs> <sample µs>  the S&H waits for channels written alone (RAM only; 0 0 = default)
  pro800 dac-heal                       set the DAC80501's gain wrong on purpose and check the firmware's re-send
                                        puts it right (0.8.5+; silent)
  pro800 panel [seconds]                print every pot, switch, button and encoder change live
  pro800 state                          print every pot (0-99) and switch as the firmware reads them
  pro800 set <setting> <value>          lfo-sync / lfo2-sync free|clock, lfo-trigger / lfo2-trigger
                                        free|first|every|voice|one-shot|one-shot-voice, lfo-cycles / lfo2-cycles <1-99>
                                        (how many cycles a one shot runs), lfo-restart steps|keys (what restarts the LFOs with a sequence on), layers off|split|stack|channel|8ch|mpe, mpe auto|on|patch (when every patch plays MPE), split <note>,
                                        keytrack off|half|full, lfo 1|2 (the LFO the knobs edit),
                                        bend <1-12> (semitones), detune <0-100> (unison, cents), unison-voices <2-8>, arp-range <1-3> (octaves), arp-extend none|octave|fifth|seventh|ninth, arp-chaos <0-99>, drift <0-99>,
                                        scale off|major|minor|dorian|…|chromatic, root C..B,
                                        voice <layer> poly|mono|legato last|low|high,
                                        shape <layer> <lfo> tri|square|ramp-up|ramp-down|sine|sh|drift,
                                        lfo2-dests <layer> none|pitch,filter,pw,
                                        cycle <layer> none|amp,filter,env3,env4 (cycling envelopes),
                                        steps <layer> <lfo> x.x.xx.. (the step shape's pattern, 1-16),
                                        cycle-sync <layer> <env> free|1/16|… (a cycle's length from the clock),
                                        button a-saw|…|sync on|off (the panel's latching buttons),
                                        midi-channel all|1-16 (the channel it listens on; 0.9.1),
                                        pickup on|off (off: a knob that moves takes over at once; 0.9.3)
                                        init-patch none|<slot 0-127 or P1-P128> (what PERF loads; 0.10.0)
  pro800 settings                       print every setting
  pro800 params [layer]                 print a layer's parameters (0-99), Env 3 / 4 and LFO 2 included
  pro800 param <layer> <name> <0-99>    set one (its knob then picks it up)
  pro800 layer 1|2                      choose the layer the per-layer knobs edit
  pro800 route <layer> <src> <dest> <depth>  set a mod route (-99..99, in steps of 0.1 from 0.9.5; 5 s at 0 removes it); pro800 routes lists them
  pro800 route-both <layer> <src> <dest> on|off  the route plays on the other layer's voices too, in the two-layer modes
  pro800 route-move <layer> <src> <dest> <new src> <new dest> <depth>  a route becomes another at once, in its slot (0.9.5)
  pro800 route-via <layer> <src> <dest> <number 0.01-8|source>  what the route is multiplied by (0.9.5; 1 is plain)
  pro800 chord [<layer> off|<notes>]    chord memory (0.10.0): print both layers' chords, or set one, e.g. 0,4,7
  pro800 chord capture [1|2|both] --yes take the keys held now as the chord, as Unison pressed over them does
  pro800 nrpn <name|id> <value> [--layer edit|1|2|both] [--channel N]
                                        set a parameter by NRPN (0.10.0): a knob 0-16383, a macro offset -99..99,
                                        the others their number or name; pro800 nrpn list [--csv] prints every id
  pro800 cc-map [set <cc> <param|none> [--layer edit|1|2|both] [--fine] | reset --yes | export <file> | import <file> --yes]
                                        the CC map (0.10.0): which controller sets which parameter; a file replaces it
  pro800 timing                         engine, CV refresh and main-loop pass times
  pro800 sysex                          for scripts: SysEx requests from stdin ("<hex> [; <reply prefix hex>]" per line),
                                        replies on stdout as hex; over one MIDI connection
  pro800 engine                         the engine's state: held keys, voice gates and envelope stages, keytrack,
                                        switch overrides (read-only probe, 0.9.1+)
  pro800 fault                          the last crash the firmware recorded: exception, pc, lr, fault registers,
                                        streak (read-only, 0.9.4+)
  pro800 cc <controller> <value>        send a control change (e.g. 1 = mod wheel)
  pro800 bend <0-16383>                 send pitch bend (8192 = centre); --channel N for both
  pro800 eeprom <file> [start] [length] read the patch EEPROM (read-only; default all 128 kB)
  pro800 patches [--all]                list the patch slots (ours, stock, empty)
  pro800 patch load|save|clear <slot>   load a patch, save the current sound, or empty a slot (0-127, P1-P128;
                                        each patch has its own sequence, saved and cleared with it)
  pro800 seq                            print the loaded patch's step sequence (firmware 0.7.0+)
  pro800 seq set key=value…             its header: on, length, step (division), clock, bpm, swing, once, keys, arp,
                                        lanes, chord (0-2 extra notes per step), smooth (e.g. seq set on=1 length=16 step=1/16 clock=1 lanes=1 smooth=A)
  pro800 seq step <n> <note|.> <gate|tie> [v<vel>] [p<prob>] [x<ratchets>] [a<v>]… [n2<v>] [n3<v>] [h<v>]  one step (a-d: lanes, -99..99; n2, n3: chord notes, semitones from the step's note; h: notes held past the gate, 1 own + 2 Note 2 + 4 Note 3)
  pro800 set morph <slot|none>          the morph target patch
  pro800 patch init                     load the basic sound (osc A saw)
  pro800 patch perf                     load what PERF (held) loads: your init patch, else the basic sound (0.10.0)
  pro800 patch undo                     undo the last load or init, again redoes, as Shift + PERF does (0.9.5)
  pro800 patch rename <slot> <name>     rename a patch (up to 16 characters)
  pro800 factory                        list the stock factory bank (100 patches, kept in the EEPROM)
  pro800 factory import <f> <slot> [--force]  copy factory patch f (0-99) into a slot (empty unless --force)
  pro800 clock <bpm> [seconds]          send MIDI clock (Start, then 24 per quarter note)
  pro800 leds <address> <value> ...     write display RAM bytes (HT16K33, addresses 0-15)

Changes the synth (only when you mean it):
  pro800 update-mode --yes              reboot into the bootloader's update mode (erases flash sector 4: the synth
                                        stays in the bootloader until a firmware is flashed)
  pro800 flash <file.syx> --yes [--rate B/s] [--erase-wait S] [--dry-run]
                                        stream a firmware update to the bootloader; fails unless it confirms
  pro800 format --yes                   wipe every patch slot and mark the EEPROM as ours (format 2), in place
  pro800 eeprom-write <file> --yes      write a whole EEPROM image and verify it (e.g. back to stock)
  pro800 install <file.syx> --yes       update-mode + flash + check the synth runs the file's version
  pro800 fault-test --yes               crash the synth on purpose, wait for it to restart and print the record
                                        (an unsaved sound is lost; 0.9.4+)

Options for every command: --port <name> (default "PRO 800").
"""

let sysexHeader: [UInt8] = [0xF0, 0x00, 0x20, 0x32, 0x00, 0x01, 0x24, 0x00]
let emptySlot: [UInt8] = [0xF0, 0xF7]
let emptyGrace = 0.1
let stockError: [UInt8] = [0x01, 0x00, 0x01] // the stock firmware's answer to a request it doesn't know

// Added to whatever stops the command from here on, whoever notices: flash and eeprom-write say how to go on with it.
var failNote = ""
// exit() runs no defer, so what must happen even when a command stops goes here too: direct mode going off.
var onFail: (() -> Void)?

func fail(_ message: String) -> Never {
    fflush(stdout)
    FileHandle.standardError.write((message + failNote + "\n").data(using: .utf8)!)
    if let cleanup = onFail { onFail = nil; cleanup() }
    exit(1)
}

func hex(_ bytes: [UInt8]) -> String { bytes.map { String(format: "%02X", $0) }.joined(separator: " ") }

func refuseStock(_ reply: [UInt8]) {
    if reply.dropFirst(sysexHeader.count).starts(with: stockError) {
        fail("the stock firmware does not do this (it answered 01 00 01): this command needs our firmware")
    }
}

@discardableResult
func enough(_ data: [UInt8], _ need: Int) -> [UInt8] {
    guard data.count >= need else { fail("short reply (\(data.count) bytes)") }
    return data
}

// A reply's bytes after `skip` of them (the command and its echo), without the F7, at least `need` of them
func replyData(_ reply: [UInt8], _ skip: Int, _ need: Int = 0) -> [UInt8] {
    refuseStock(reply)
    return enough(Array(reply.dropFirst(sysexHeader.count + skip).dropLast()), need)
}

// MARK: - Arguments

var args = Array(CommandLine.arguments.dropFirst())

func option(_ name: String) -> String? {
    guard let i = args.firstIndex(of: name) else { return nil }
    guard i + 1 < args.count, !args[i + 1].hasPrefix("--") else { args.remove(at: i); return "" }
    let value = args[i + 1]
    args.removeSubrange(i...(i + 1))
    return value
}

func flag(_ name: String) -> Bool {
    guard let i = args.firstIndex(of: name) else { return false }
    args.remove(at: i)
    return true
}

let portName = option("--port") ?? "PRO 800"

// MARK: - MIDI

func endpointName(_ e: MIDIEndpointRef) -> String {
    var s: Unmanaged<CFString>?
    MIDIObjectGetStringProperty(e, kMIDIPropertyDisplayName, &s)
    return (s?.takeRetainedValue() as String?) ?? ""
}

final class Midi {
    private var client = MIDIClientRef()
    private var inPort = MIDIPortRef()
    private var outPort = MIDIPortRef()
    private var dest: MIDIEndpointRef = 0
    private let lock = NSLock()
    private var partial = [UInt8]()
    private var sysex = [[UInt8]]()
    private let arrived = DispatchSemaphore(value: 0)
    // non-SysEx messages, for `listen`; realtime bytes are dropped
    var onShortMessage: (([UInt8]) -> Void)?

    convenience init(port: String) {
        guard let _ = Midi.endpoints(port) else { fail("MIDI port \"\(port)\" not found (see `pro800 ports`)") }
        self.init(existing: port)!
    }

    static func endpoints(_ port: String) -> (MIDIEndpointRef, MIDIEndpointRef)? {
        var src: MIDIEndpointRef = 0, dest: MIDIEndpointRef = 0
        for i in 0..<MIDIGetNumberOfSources() where endpointName(MIDIGetSource(i)) == port { src = MIDIGetSource(i) }
        for i in 0..<MIDIGetNumberOfDestinations() where endpointName(MIDIGetDestination(i)) == port { dest = MIDIGetDestination(i) }
        return src != 0 && dest != 0 ? (src, dest) : nil
    }

    // nil if the port isn't there (it can vanish while a device re-enumerates)
    init?(existing port: String) {
        guard let (src, dest) = Midi.endpoints(port) else { return nil }
        self.dest = dest
        MIDIClientCreate("pro800" as CFString, nil, nil, &client)
        MIDIOutputPortCreate(client, "out" as CFString, &outPort)
        // weak: CoreMIDI can still deliver to a port after its Midi object is gone
        MIDIInputPortCreateWithBlock(client, "in" as CFString, &inPort) { [weak self] list, _ in
            guard let self else { return }
            var p = list.pointee.packet
            for _ in 0..<list.pointee.numPackets {
                let bytes = withUnsafeBytes(of: p.data) { Array($0.prefix(Int(p.length))) }
                self.receive(bytes)
                p = MIDIPacketNext(&p).pointee
            }
        }
        MIDIPortConnectSource(inPort, src, nil)
    }

    deinit { MIDIClientDispose(client) }

    // One message can span several packets, so SysEx is assembled here.
    private func receive(_ bytes: [UInt8]) {
        lock.lock()
        defer { lock.unlock() }
        var short = [UInt8]()
        for b in bytes {
            if b >= 0xF8 { continue }
            if b == 0xF0 { partial = [b]; continue }
            if !partial.isEmpty {
                partial.append(b)
                if b == 0xF7 { sysex.append(partial); partial = []; arrived.signal() }
                continue
            }
            if b & 0x80 != 0, !short.isEmpty { onShortMessage?(short); short = [] }
            short.append(b)
        }
        if !short.isEmpty { onShortMessage?(short) }
    }

    func send(_ bytes: [UInt8]) {
        let size = bytes.count + 1024
        let raw = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 8)
        defer { raw.deallocate() }
        let list = raw.bindMemory(to: MIDIPacketList.self, capacity: 1)
        let packet = MIDIPacketListInit(list)
        _ = MIDIPacketListAdd(list, size, packet, 0, bytes.count, bytes)
        let status = MIDISend(outPort, dest, list)
        if status != 0 { fail("MIDISend failed: \(status)") }
    }

    // Sends at a CoreMIDI timestamp (host time), so CoreMIDI schedules it.
    func send(_ bytes: [UInt8], at time: MIDITimeStamp) {
        var list = MIDIPacketList()
        let packet = MIDIPacketListInit(&list)
        _ = MIDIPacketListAdd(&list, MemoryLayout<MIDIPacketList>.size, packet, time, bytes.count, bytes)
        MIDISend(outPort, dest, &list)
    }

    func takeSysex() -> [[UInt8]] {
        lock.lock(); defer { lock.unlock() }
        let all = sysex
        sysex.removeAll()
        return all
    }

    // Sends header + data + F7 and waits for a PRO-800 reply whose data starts with `expect`. An empty patch slot
    // answers with a bare F0 F7, returned as is with allowEmpty (only `backup` asks for the stock firmware's slots).
    // Another program's reply can arrive during this request: a real reply gets emptyGrace seconds to follow it.
    func request(_ data: [UInt8], expect: [UInt8], timeout: Double = 1.5, allowEmpty: Bool = false) -> [UInt8]? {
        _ = takeSysex()
        send(sysexHeader + data + [0xF7])
        let deadline = Date().addingTimeInterval(timeout)
        var seen = [[UInt8]]()
        var emptyAt: Date?
        while Date() < deadline {
            _ = arrived.wait(timeout: .now() + 0.02)
            seen += takeSysex()
            for m in seen where m.count > sysexHeader.count && m.starts(with: sysexHeader) {
                let body = m[sysexHeader.count...]
                if body.starts(with: expect) || body.starts(with: stockError) { return m }
            }
            if allowEmpty && seen.contains(emptySlot) {
                if emptyAt == nil { emptyAt = Date() }
                if Date().timeIntervalSince(emptyAt!) >= emptyGrace { return emptySlot }
            }
        }
        return allowEmpty && seen.contains(emptySlot) ? emptySlot : nil
    }
}

// 7-bit → 8-bit: each group starts with a byte holding the MSBs of the next 7 (bit 0 → first byte).
func unpack(_ packed: ArraySlice<UInt8>) -> [UInt8] {
    var out = [UInt8]()
    var i = packed.startIndex
    while i < packed.endIndex {
        let msbs = packed[i]
        i += 1
        for bit in 0..<7 where i < packed.endIndex {
            out.append(packed[i] | (((msbs >> bit) & 1) << 7))
            i += 1
        }
    }
    return out
}

func patchLabel(_ n: Int) -> String { "P\(n + 1)" }

// Patch name: offset 150 of the unpacked data, up to 16 bytes, 0-terminated.
func patchName(_ data: [UInt8]) -> String {
    guard data.count > 150 else { return "" }
    var name = ""
    for c in data[150...].prefix(16) {
        if c == 0 { break }
        name.append(c >= 0x20 && c < 0x7F ? Character(UnicodeScalar(c)) : "?")
    }
    return name
}

// MARK: - Commands

func ports() {
    print("MIDI sources:")
    for i in 0..<MIDIGetNumberOfSources() { print("  \(endpointName(MIDIGetSource(i)))") }
    print("MIDI destinations:")
    for i in 0..<MIDIGetNumberOfDestinations() { print("  \(endpointName(MIDIGetDestination(i)))") }
}

func version() {
    let midi = Midi(port: portName)
    guard let reply = midi.request([0x08, 0x00], expect: [0x09, 0x00]) else { fail("no reply to the version request") }
    let v = reply.dropFirst(sysexHeader.count + 2).dropLast()
    print("firmware \(v.map(String.init).joined(separator: "."))")
}

func listen() {
    let seconds = Double(args.first ?? "20") ?? 20
    let midi = Midi(port: portName)
    var count = 0
    midi.onShortMessage = { print(hex($0)); count += 1; fflush(stdout) }
    print("listening on \"\(portName)\" for \(Int(seconds)) s (clock and active sensing hidden)")
    let end = Date().addingTimeInterval(seconds)
    while Date() < end {
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        for m in midi.takeSysex() { print(hex(m)); count += 1 }
        fflush(stdout)
    }
    print("\(count) messages")
}

func backup() {
    guard let dir = args.first else { fail("usage: pro800 backup <dir> [first] [last]") }
    let first = args.count > 1 ? Int(args[1]) ?? 0 : 0
    let last = args.count > 2 ? Int(args[2]) ?? 399 : 399
    guard 0 <= first, first <= last, last <= 399 else { fail("patch range must be within 0-399") }
    let out = URL(fileURLWithPath: dir)
    try! FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    func save(_ m: [UInt8], _ name: String) { try! Data(m).write(to: out.appendingPathComponent(name)) }

    let midi = Midi(port: portName)
    var log = ""
    func note(_ s: String) { print(s); log += s + "\n"; fflush(stdout) }

    guard let ver = midi.request([0x08, 0x00], expect: [0x09, 0x00]) else { fail("no reply to the version request") }
    note("firmware \(ver.dropFirst(sysexHeader.count + 2).dropLast().map(String.init).joined(separator: "."))")
    save(ver, "version.syx")

    var all = [UInt8]()
    if let sys = midi.request([0x77, 0x7E, 0x03], expect: [0x78, 0x7E, 0x03]) {
        save(sys, "system.syx")
        all += sys
        note("system settings: \(sys.count) bytes")
    } else {
        note("system settings: NO REPLY")
    }

    var saved = 0, empty = 0, failed = [String]()
    for n in first...last {
        let lo = UInt8(n & 0x7F), hi = UInt8(n >> 7)
        var reply = midi.request([0x77, lo, hi], expect: [0x78, lo, hi], allowEmpty: true)
        if reply == nil { reply = midi.request([0x77, lo, hi], expect: [0x78, lo, hi], timeout: 3, allowEmpty: true) }
        let label = patchLabel(n)
        if reply == emptySlot { empty += 1; note("\(label): empty"); continue }
        guard let r = reply, r.count > sysexHeader.count + 3, r[sysexHeader.count] == 0x78 else {
            failed.append(label)
            note("\(label): \(reply.map { "unexpected " + hex($0) } ?? "NO REPLY")")
            continue
        }
        save(r, String(format: "patch-%03d-%@.syx", n, label))
        all += r
        saved += 1
        let data = unpack(r[(sysexHeader.count + 3)..<(r.count - 1)])
        let format = data.count > 4 ? String(format: "0x%02X", data[4]) : "?"
        note("\(label): \(r.count) bytes, format \(format), name \"\(patchName(data))\"")
    }
    save(all, "pro800-all.syx")
    note("done: \(saved) patches saved, \(empty) empty slots, \(failed.count) failed \(failed)")
    try! log.write(to: out.appendingPathComponent("dump-log.txt"), atomically: true, encoding: .utf8)
    if !failed.isEmpty { exit(1) }
}

// MARK: - play / record

func audioDevice(named name: String) -> AudioDeviceID? {
    var size: UInt32 = 0
    var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
                                          mElement: kAudioObjectPropertyElementMain)
    AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size)
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &ids)
    for id in ids {
        var nameAddr = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName, mScope: kAudioObjectPropertyScopeGlobal,
                                                  mElement: kAudioObjectPropertyElementMain)
        var cf: Unmanaged<CFString>?
        var n = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        AudioObjectGetPropertyData(id, &nameAddr, 0, nil, &n, &cf)
        if (cf?.takeRetainedValue() as String?) == name { return id }
    }
    return nil
}

func rmsDB(_ a: ArraySlice<Float>) -> Float {
    guard !a.isEmpty else { return -120 }
    let r = sqrt(a.reduce(0) { $0 + $1 * $1 } / Float(a.count))
    return 20 * log10(max(r, 1e-6))
}

// Autocorrelation with parabolic interpolation around the best lag, so high notes are measured to a few cents.
func estimatePitch(_ x: [Float], sampleRate: Float) -> Float? {
    let n = min(x.count, 16384)
    guard n > 4096 else { return nil }
    let minLag = max(2, Int(sampleRate / 10000)), maxLag = Int(sampleRate / 25)
    var corr = [Float](repeating: 0, count: maxLag + 2)
    for lag in minLag...(maxLag + 1) {
        var s: Float = 0
        for i in 0..<(n - lag) { s += x[i] * x[i + lag] }
        corr[lag] = s
    }
    // the first peak above 90% of the global maximum, to avoid locking onto a multiple of the period
    let top = corr[minLag...maxLag].max() ?? 0
    guard top > 0 else { return nil }
    var lag = minLag + 1
    while lag < maxLag, !(corr[lag] >= 0.9 * top && corr[lag] >= corr[lag - 1] && corr[lag] >= corr[lag + 1]) { lag += 1 }
    let a = corr[lag - 1], b = corr[lag], c = corr[lag + 1]
    let denom = a - 2 * b + c
    let shift = denom == 0 ? 0 : 0.5 * (a - c) / denom
    return sampleRate / (Float(lag) + shift)
}

let defaultAudioDevice = "Ableton Move Audio"

// Records the first input channel of an audio device, optionally also to a WAV file.
final class Recorder {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var samples = [Float]()
    let sampleRate: Float

    init(device name: String, wav: String?) {
        guard var device = audioDevice(named: name) else { fail("audio device \"\(name)\" not found") }
        let input = engine.inputNode
        AudioUnitSetProperty(input.audioUnit!, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &device,
                             UInt32(MemoryLayout<AudioDeviceID>.size))
        let format = input.outputFormat(forBus: 0)
        sampleRate = Float(format.sampleRate)
        let file = wav.map { try! AVAudioFile(forWriting: URL(fileURLWithPath: $0), settings: format.settings) }
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [unowned self] buf, _ in
            try? file?.write(from: buf)
            self.lock.lock()
            self.samples.append(contentsOf: UnsafeBufferPointer(start: buf.floatChannelData![0], count: Int(buf.frameLength)))
            self.lock.unlock()
        }
    }

    func start() { try! engine.start() }

    func stop() -> [Float] {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        lock.lock(); defer { lock.unlock() }
        return samples
    }
}

func play() {
    guard let noteArg = args.first, let note = UInt8(noteArg), note < 128 else {
        fail("usage: pro800 play <note 0-127> [--channel N|all] [--hold S] [--velocity V] [--release V] [--record [device]] [--wav file]")
    }
    let channelArg = option("--channel") ?? "\(synthChannel() ?? 6)"
    let hold = Double(option("--hold") ?? "2") ?? 2
    let velocity = UInt8(option("--velocity") ?? "100") ?? 100
    let release = min(UInt8(option("--release") ?? "64") ?? 64, 127) // the note-off's velocity (release velocity, 0.10.0)
    let record = option("--record")
    let wav = option("--wav")
    let channels: [UInt8]
    if channelArg == "all" {
        channels = Array(0...15)
    } else if let c = Int(channelArg), (1...16).contains(c) {
        channels = [UInt8(c - 1)]
    } else {
        fail("--channel must be 1-16 or all")
    }

    let midi = Midi(port: portName)
    let recorder = record.map { Recorder(device: $0.isEmpty ? defaultAudioDevice : $0, wav: wav) }
    recorder?.start()
    if recorder != nil { Thread.sleep(forTimeInterval: 0.5) }

    for c in channels { midi.send([0x90 | c, note, velocity]) }
    Thread.sleep(forTimeInterval: hold)
    for c in channels { midi.send([0x80 | c, note, release]) }

    guard let recorder else { return }
    Thread.sleep(forTimeInterval: 0.5)
    let x = recorder.stop()
    let sampleRate = recorder.sampleRate
    let sr = Int(sampleRate)
    let before = x[0..<min(x.count, sr * 4 / 10)]
    let heldStart = min(x.count, sr / 2 + sr / 4), heldEnd = min(x.count, sr / 2 + Int(hold * Double(sr)) - sr / 10)
    let held = heldStart < heldEnd ? x[heldStart..<heldEnd] : []
    print(String(format: "level: noise floor %.1f dBFS, note %.1f dBFS, peak %.1f dBFS",
                 rmsDB(before), rmsDB(held), 20 * log10(max(x.map(abs).max() ?? 0, 1e-6))))
    let expected = 440 * pow(2, (Float(note) - 69) / 12)
    if rmsDB(held) - rmsDB(before) < 10 {
        print("no note detected (less than 10 dB above the noise floor)")
    } else if let f = estimatePitch(Array(held), sampleRate: sampleRate) {
        print(String(format: "pitch: %.2f Hz, expected %.2f Hz (A440), %+.1f cents", f, expected, 1200 * log2(f / expected)))
    }
}

// Records for a while and prints level and pitch per window, to measure what the synth plays on its own.
func record() {
    let seconds = Double(args.first ?? "20") ?? 20
    let window = Double(option("--window") ?? "0.5") ?? 0.5
    let device = option("--device") ?? defaultAudioDevice
    let wav = option("--wav")
    guard window >= 0.1 else { fail("--window must be at least 0.1 s") }
    let recorder = Recorder(device: device, wav: wav)
    recorder.start()
    print("recording \(Int(seconds)) s from \"\(device)\"")
    Thread.sleep(forTimeInterval: seconds)
    let x = recorder.stop()
    let n = Int(window * Double(recorder.sampleRate))
    print("  time    level     pitch")
    var start = 0
    while start + n <= x.count {
        let w = Array(x[start..<(start + n)])
        let db = rmsDB(w[...])
        var pitch = ""
        if db > -45, let f = estimatePitch(w, sampleRate: recorder.sampleRate) {
            let midi = 69 + 12 * log2(f / 440)
            pitch = String(format: "%8.2f Hz  (MIDI %.2f)", f, midi)
        }
        print(String(format: "%6.2f  %6.1f dB  %@", Double(start) / Double(recorder.sampleRate), db, pitch))
        start += n
    }
}

// MARK: - Probe (our firmware only)

let cvNames: [String] = (1...8).map { "osca\($0)" } + (1...8).map { "oscb\($0)" } + (1...8).map { "fil\($0)" }
    + (1...8).map { "amp\($0)" } + ["pmod", "vola", "volb", "master", "noise", "extfil", "pwa", "pwb", "res"]
let gateNames = ["sawa", "tria", "sync", "sawb", "trib", "pmodfa", "pmodfil"]

func parseValue(_ text: String) -> Int? {
    text.lowercased().hasPrefix("0x") ? Int(text.dropFirst(2), radix: 16) : Int(text)
}

// False without a reply. The stock firmware's error isn't an acknowledgement, though request() hands it over too.
func acked(_ midi: Midi, _ data: [UInt8], timeout: Double = 1.5) -> Bool {
    guard let reply = midi.request(data, expect: [0x7F, data[0]], timeout: timeout) else { return false }
    refuseStock(reply)
    return reply.count > sysexHeader.count && reply[sysexHeader.count] == 0x7F
}

func probeAck(_ midi: Midi, _ data: [UInt8]) {
    guard acked(midi, data) else { fail("no acknowledgement (is our firmware 0.0.9 or later running?)") }
}

func direct() {
    guard let mode = args.first, mode == "on" || mode == "off" else { fail("usage: pro800 direct on|off") }
    probeAck(Midi(port: portName), [0x74, mode == "on" ? 1 : 0])
    print("direct mode \(mode)")
}

// Sets CVs: pro800 cv <name> <value> [<name> <value> ...]
func cv() {
    guard args.count >= 2, args.count % 2 == 0 else {
        fail("usage: pro800 cv <name> <value 0-65535 or 0x...> ...\nnames: \(cvNames.joined(separator: " "))")
    }
    let midi = Midi(port: portName)
    for i in stride(from: 0, to: args.count, by: 2) {
        guard let index = cvNames.firstIndex(of: args[i].lowercased()) else { fail("unknown CV \(args[i])") }
        guard let value = parseValue(args[i + 1]), (0...0xFFFF).contains(value) else { fail("bad value \(args[i + 1])") }
        probeAck(midi, [0x70, UInt8(index), UInt8(value >> 14), UInt8((value >> 7) & 0x7F), UInt8(value & 0x7F)])
    }
}

// Sets gates: pro800 gate <name> 0|1 [...]
func gate() {
    guard args.count >= 2, args.count % 2 == 0 else {
        fail("usage: pro800 gate <name> 0|1 ...\nnames: \(gateNames.joined(separator: " "))")
    }
    let midi = Midi(port: portName)
    for i in stride(from: 0, to: args.count, by: 2) {
        guard let index = gateNames.firstIndex(of: args[i].lowercased()) else { fail("unknown gate \(args[i])") }
        probeAck(midi, [0x71, UInt8(index), args[i + 1] == "0" ? 0 : 1])
    }
}

// One TUNE_CPR measurement in the synth: (Hz, periods counted), or nil without a usable signal.
func measureOnce(_ midi: Midi, periods: Int, timeoutMs: Int, rising: Bool = false) -> (Double, Int)? {
    let data: [UInt8] = [0x72, UInt8(periods >> 7), UInt8(periods & 0x7F), UInt8(timeoutMs >> 7), UInt8(timeoutMs & 0x7F),
                         rising ? 1 : 0]
    guard let reply = midi.request(data, expect: [0x73], timeout: Double(timeoutMs) / 1000 + 2) else {
        fail("no reply (is our firmware 0.1.3 or later running?)")
    }
    let b = replyData(reply, 1)
    guard b.count >= 11, b[0] == 1 else { return nil }
    let counted = Int(b[1]) << 7 | Int(b[2])
    let cycles = b[3...7].reduce(0) { $0 << 7 | Int($1) }, khz = b[8...10].reduce(0) { $0 << 7 | Int($1) }
    return (Double(counted) * Double(khz) * 1000 / Double(cycles), counted)
}

// Times TUNE_CPR in the synth: pro800 measure [periods] [--timeout ms] [--repeat n] [--rising]
func measure() {
    let timeout = Int(option("--timeout") ?? "1000") ?? 1000
    let repeatCount = Int(option("--repeat") ?? "1") ?? 1
    let rising = flag("--rising")
    let periods = Int(args.first ?? "16") ?? 16
    guard (1...255).contains(periods), (1...16383).contains(timeout) else { fail("periods 1-255, timeout 1-16383 ms") }
    let midi = Midi(port: portName)
    for _ in 0..<repeatCount {
        if let (hz, counted) = measureOnce(midi, periods: periods, timeoutMs: timeout, rising: rising) {
            print(String(format: "%.4f Hz  (%d periods)", hz, counted))
        } else {
            print("no signal on TUNE_CPR within \(timeout) ms")
        }
    }
}

// Runs autotune in the synth (about 25 s).
func tune() {
    let midi = Midi(port: portName)
    print("tuning (about 25 s, silent)...")
    guard let reply = midi.request([0x75], expect: [0x76], timeout: 120) else { fail("no reply (firmware 0.1.1 or later?)") }
    print("done: \(replyData(reply, 1, 1)[0]) of 24 rows measured")
}

func tuningRows(_ midi: Midi) -> [[Double]] {
    (0..<24).map { row in
        guard let reply = midi.request([0x77, UInt8(row)], expect: [0x77, UInt8(row)], timeout: 2) else { fail("no reply for row \(row)") }
        let b = replyData(reply, 3)
        return stride(from: 0, to: b.count - 3, by: 4).map { i in Double(b[i...(i + 3)].reduce(0) { $0 << 7 | Int($1) }) / 100 }
    }
}

// Prints the tuning tables: measured Hz per CV point (0x2000 ... 0xF000).
func tuning() {
    let rows = tuningRows(Midi(port: portName))
    let names = (1...8).map { "osc A\($0)" } + (1...8).map { "osc B\($0)" } + (1...8).map { "filter\($0)" }
    print("row       " + (0..<14).map { String(format: "%8@", String(format: "%04X", 0x2000 + 0x1000 * $0)) }.joined())
    for (r, row) in rows.enumerated() {
        print(names[r].padding(toLength: 10, withPad: " ", startingAt: 0) + row.map { $0 == 0 ? "       -" : String(format: "%8.1f", $0) }.joined())
    }
}

// Plays notes through the tables on every oscillator and filter and measures them with TUNE_CPR; prints the error
// in cents. pro800 check [notes...] [--osc | --filters]. Filters are measured as autotune measures them,
// self-oscillating at full resonance with the mixer off (filters from firmware 0.8.4).
func check() {
    let onlyOsc = flag("--osc"), onlyFilters = flag("--filters")
    let given = args.compactMap { Int($0) }
    guard given.allSatisfy({ (0...127).contains($0) }) else { fail("notes 0-127") }
    let oscNotes = given.isEmpty ? [36, 48, 60, 72, 84, 96] : given
    let filterNotes = given.isEmpty ? [48, 60, 72, 84, 96, 108, 120] : given
    let midi = Midi(port: portName)
    func ack(_ data: [UInt8]) { probeAck(midi, data) }
    func setCV(_ name: String, _ value: Int) {
        ack([0x70, UInt8(cvNames.firstIndex(of: name)!), UInt8(value >> 14), UInt8((value >> 7) & 0x7F), UInt8(value & 0x7F)])
    }
    // sets the source (0 osc A, 1 osc B, 2 filter) of voice v to the note through the tables; measures; cents off
    func cents(_ v: Int, _ source: Int, _ note: Int) -> Double? {
        let data: [UInt8] = [0x78, UInt8(v - 1), UInt8(source), UInt8(note)]
        guard let r = midi.request(data, expect: [0x7F, 0x78], timeout: 2), r[sysexHeader.count] == 0x7F else {
            fail(source == 2 ? "no acknowledgement: checking filters needs firmware 0.8.4 or later (or pass --osc)"
                             : "no acknowledgement (is our firmware running?)")
        }
        let expected = 440 * pow(2, Double(note - 69) / 12)
        let periods = min(255, max(6, Int(expected * 0.08)))
        pump(source == 2 ? 0.06 : 0.03)
        // the comparator now and then reads an octave high below ~50 Hz: retry big errors, keep the best
        var best: Double?
        for _ in 0..<3 {
            if let (hz, _) = measureOnce(midi, periods: periods, timeoutMs: 2047) {
                let c = 1200 * log2(hz / expected)
                if best == nil || abs(c) < abs(best!) { best = c }
                if abs(c) < 50 { break }
            }
        }
        return best
    }
    var worst = [0.0, 0.0]
    func row(_ name: String, _ v: Int, _ source: Int, _ notes: [Int]) {
        setCV("amp\(v)", 0xFFFF)
        var line = name.padding(toLength: 20, withPad: " ", startingAt: 0)
        for note in notes {
            if let c = cents(v, source, note) {
                worst[source / 2] = max(worst[source / 2], abs(c))
                line += String(format: "%+6.1f", c)
            } else {
                line += "     -"
            }
        }
        print(line)
        setCV("amp\(v)", 0)
    }
    onFail = { ack([0x74, 0]) }
    defer { onFail = nil; ack([0x74, 0]) }
    ack([0x74, 1])
    setCV("master", 0); setCV("res", 0); setCV("pwa", 0xFFFF); setCV("pwb", 0)
    for v in 1...8 { setCV("amp\(v)", 0); setCV("fil\(v)", 0xFFFF) }
    if !onlyFilters {
        print("cents off per note: " + oscNotes.map { String(format: "%6d", $0) }.joined())
        for osc in 0...1 {
            ack([0x71, 0, osc == 0 ? 1 : 0]); ack([0x71, 3, osc == 1 ? 1 : 0])
            setCV("vola", osc == 0 ? 0xFFFF : 0); setCV("volb", osc == 1 ? 0xFFFF : 0)
            for v in 1...8 { row("osc \(osc == 0 ? "A" : "B")\(v)", v, osc, oscNotes) }
        }
    }
    if !onlyOsc {
        ack([0x71, 0, 0]); ack([0x71, 3, 0]); setCV("vola", 0); setCV("volb", 0); setCV("res", 0xFFFF)
        if !onlyFilters { print("") }
        print("filters, self-oscillating at full resonance")
        print("cents off per note: " + filterNotes.map { String(format: "%6d", $0) }.joined())
        for v in 1...8 {
            row("filter \(v)", v, 2, filterNotes)
            setCV("fil\(v)", 0xFFFF)
        }
        setCV("res", 0)
    }
    if !onlyFilters { print(String(format: "worst oscillator: %.1f cents", worst[0])) }
    if !onlyOsc { print(String(format: "worst filter: %.1f cents", worst[1])) }
}

// Checks the DAC80501 setup re-send (0.8.5): in direct mode, osc A1 at CV 0x8000 through TUNE_CPR, then with the re-send
// off and the gain at reference / 2 × 1 (half the CV range: about 92 Hz instead of 343), then with the re-send on
// again. pro800 dac-heal
func dacHeal() {
    let midi = Midi(port: portName)
    func ack(_ data: [UInt8]) {
        guard let r = midi.request(data, expect: [0x7F, data[0]], timeout: 2), r[sysexHeader.count] == 0x7F else {
            fail("no acknowledgement (firmware 0.8.5 or later?)")
        }
    }
    func setCV(_ name: String, _ value: Int) {
        probeAck(midi, [0x70, UInt8(cvNames.firstIndex(of: name)!), UInt8(value >> 14), UInt8((value >> 7) & 0x7F), UInt8(value & 0x7F)])
    }
    func hz() -> Double? {
        pump(0.05)
        var readings: [Double] = []
        for _ in 0..<3 { if let (f, _) = measureOnce(midi, periods: 16, timeoutMs: 1500) { readings.append(f) } }
        return readings.isEmpty ? nil : readings.sorted()[readings.count / 2]
    }
    func show(_ label: String) { print(label + (hz().map { String(format: "%8.1f Hz", $0) } ?? "  no signal")) }
    onFail = { ack([0x6E, 1]); probeAck(midi, [0x74, 0]) }
    defer { onFail = nil; ack([0x6E, 1]); probeAck(midi, [0x74, 0]) }
    probeAck(midi, [0x74, 1])
    setCV("master", 0); setCV("res", 0); setCV("pwa", 0xFFFF); setCV("pwb", 0); setCV("volb", 0); setCV("vola", 0xFFFF)
    for v in 1...8 { setCV("amp\(v)", 0); setCV("fil\(v)", 0xFFFF) }
    probeAck(midi, [0x71, 0, 1]); probeAck(midi, [0x71, 3, 0])
    setCV("osca1", 0x8000); setCV("amp1", 0xFFFF)
    show("osc A1 at 0x8000, as set up:          ")
    ack([0x6E, 0])
    ack([0x6F, 0x04, 0, 0x02, 0x00]) // gain register: reference / 2, buffer gain 1
    show("gain wrong, re-send off:              ")
    show("still wrong a moment later:           ")
    ack([0x6E, 1])
    pump(0.3)
    show("re-send on again, 0.3 s later:        ")
    setCV("amp1", 0)
}

// pro800 sh-waits <settle µs> <sample µs>: the S&H waits for channels written on their own (RAM only, default
// bus; 0 0 restores the defaults). For measuring the VCA path through the Move, which dac-test can't judge.
func shWaits() {
    guard args.count == 2, let settle = Double(args[0]), let sample = Double(args[1]), settle >= 0, sample >= 0,
          settle <= 12.7, sample <= 12.7 else { fail("usage: pro800 sh-waits <settle µs 0-12.7> <sample µs 0-12.7>") }
    let midi = Midi(port: portName)
    let data: [UInt8] = [0x6C, 0, 0, 168 >> 7, 168 & 0x7F, 168 >> 7, 168 & 0x7F, 0, 0, UInt8(settle * 10 + 0.5), UInt8(sample * 10 + 0.5)]
    guard let r = midi.request(data, expect: [0x7F, 0x6C], timeout: 2), replyData(r, 2, 1)[0] == 1 else { fail("rejected") }
    print("S&H waits: settle \(settle) µs, sample \(sample) µs (0 = default)")
}

// Sweeps the CV path's speed (firmware 0.7.4): DAC80501 buses and S&H waits, each checked by oscillator A1's pitch
// through the tuning comparator against the safe default. pro800 dac-test [--bus-only | --timing-only]
// Everything is a probe: the synth goes back to the default at the end, and on any reboot.
func dacTest() {
    let midi = Midi(port: portName)
    func ack(_ data: [UInt8]) { probeAck(midi, data) }
    func setCV(_ name: String, _ value: Int) {
        ack([0x70, UInt8(cvNames.firstIndex(of: name)!), UInt8(value >> 14), UInt8((value >> 7) & 0x7F), UInt8(value & 0x7F)])
    }
    struct Bus { var bus = 0, mode = 0, high = 168, low = 168, speed = 0, sync = 0 }
    func configure(_ b: Bus, settle: Int = 0, sample: Int = 0) -> Bool {
        let data: [UInt8] = [0x6C, UInt8(b.bus), UInt8(b.mode), UInt8(b.high >> 7), UInt8(b.high & 0x7F), UInt8(b.low >> 7),
                             UInt8(b.low & 0x7F), UInt8(b.speed), UInt8(b.sync), UInt8(settle), UInt8(sample)]
        guard let r = midi.request(data, expect: [0x7F, 0x6C], timeout: 2) else { fail("no reply (firmware 0.7.4 or later?)") }
        return replyData(r, 2, 1)[0] == 1
    }
    // the bus's time for one 24-bit frame plus the SYNC waits, in µs
    func frameUs(_ b: Bus) -> Double {
        b.bus == 1 ? 24 / (42.0 / pow(2, Double(b.high + 1))) + 2 * Double(b.sync)
                   : 24 * Double(b.high + b.low) / 168 + 2 * Double(b.sync)
    }
    func describe(_ b: Bus) -> String {
        b.bus == 1 ? String(format: "SPI mode %d, %5.2f MHz, GPIO speed %d", b.mode, 42 / pow(2, Double(b.high + 1)), b.speed)
                   : String(format: "bit-bang mode %d, %5.2f MHz (%d/%d cycles), GPIO speed %d", b.mode,
                            168 / Double(b.high + b.low), b.high, b.low, b.speed)
    }
    func hz(_ cv: Int) -> Double? {
        setCV("osca1", cv)
        pump(0.05)
        var readings: [Double] = []
        for _ in 0..<3 { if let (f, _) = measureOnce(midi, periods: 32, timeoutMs: 1500) { readings.append(f) } }
        return readings.isEmpty ? nil : readings.sorted()[readings.count / 2]
    }
    let points = [0x5000, 0x8000, 0xB000]
    onFail = { _ = configure(Bus()); ack([0x74, 0]) }
    defer { onFail = nil; _ = configure(Bus()); ack([0x74, 0]) }

    ack([0x74, 1])
    setCV("master", 0); setCV("res", 0); setCV("pwa", 0xFFFF); setCV("pwb", 0); setCV("volb", 0); setCV("vola", 0xFFFF)
    for v in 1...8 { setCV("amp\(v)", 0); setCV("fil\(v)", 0xFFFF) }
    setCV("amp1", 0xFFFF)
    ack([0x71, 0, 1]); ack([0x71, 3, 0])
    _ = configure(Bus())
    let reference = points.map { hz($0) }
    guard reference.allSatisfy({ $0 != nil }) else { fail("no signal from oscillator A1 on the default bus") }
    print("default bus: " + zip(points, reference).map { String(format: "%04X %.2f Hz", $0, $1!) }.joined(separator: ", "))

    var best = Bus()
    if !flag("--timing-only") {
        var buses: [Bus] = []
        if flag("--clock") {
            // the edge of the working range, asymmetric clocks (one slew-limited edge would allow a short other
            // half), and no SYNC wait: bit-bang only
            for mode in 0...1 { for speed in [0, 3] {
                for (h, l) in [(154, 154), (140, 140), (126, 126), (168, 112), (168, 84), (168, 56), (168, 28), (168, 14),
                               (112, 168), (84, 168), (56, 168), (28, 168), (14, 168), (140, 112), (112, 140)] {
                    buses.append(Bus(bus: 0, mode: mode, high: h, low: l, speed: speed))
                }
            } }
            buses.append(Bus(bus: 0, mode: 0, high: 168, low: 168, speed: 0, sync: 0))
        } else {
            for mode in 0...1 { for speed in [0, 3] { for h in [168, 112, 84, 56, 42, 28, 21, 14, 8] {
                buses.append(Bus(bus: 0, mode: mode, high: h, low: h, speed: speed))
            } } }
            for mode in 0...3 { for div in (1...7).reversed() { buses.append(Bus(bus: 1, mode: mode, high: div, low: 0, speed: 2)) } }
        }
        print("\nbus                                                  frame   worst error")
        for b in buses {
            guard configure(b) else { print(describe(b).padding(toLength: 52, withPad: " ", startingAt: 0) + "  rejected"); continue }
            var worst = 0.0, silent = false
            for (i, cv) in points.enumerated() {
                guard let f = hz(cv) else { silent = true; break }
                worst = max(worst, abs(1200 * log2(f / reference[i]!)))
            }
            let ok = !silent && worst < 3
            print(describe(b).padding(toLength: 52, withPad: " ", startingAt: 0) + String(format: " %5.1f µs  ", frameUs(b)) +
                  (silent ? "no signal" : String(format: "%7.1f cents %@", worst, ok ? "ok" : "BAD")))
            if ok && frameUs(b) < frameUs(best) { best = b }
        }
        _ = configure(Bus())
        print("\nfastest good bus: \(describe(best)), \(String(format: "%.1f", frameUs(best))) µs a frame (default \(String(format: "%.1f", frameUs(Bus()))) µs)")
    }
    if !flag("--bus-only") {
        // The DAC80501's previous write in the refresh order is FIL8: a settle time that's too short lets FIL8's
        // value leak into OSC1A's pitch, so measure A1 with FIL8 at both ends.
        print("\nS&H waits on \(describe(best))")
        print("settle  sample   per channel   A1 shift with FIL8 0 → max   A1 vs default")
        for (settle, sample) in [(60, 120), (40, 80), (30, 60), (20, 40), (20, 20), (10, 20), (10, 10), (5, 10)] {
            guard configure(best, settle: settle, sample: sample) else { continue }
            setCV("fil8", 0)
            let low = hz(0x8000)
            setCV("fil8", 0xFFFF)
            let high = hz(0x8000)
            let line = String(format: "%4.1f µs %5.1f µs  %7.1f µs  ", Double(settle) / 10, Double(sample) / 10,
                              frameUs(best) + Double(settle + sample) / 10)
            if let l = low, let h = high {
                print(line + String(format: "%15.2f cents %18.2f cents", 1200 * log2(h / l), 1200 * log2(h / reference[1]!)))
            } else {
                print(line + "no signal")
            }
        }
    }
}

// Live panel events: pro800 panel [seconds]
let switchNames = ["OSC1_SAW", "OSC1_TRI", "OSC1_SQ", "OSC2_SAW", "OSC2_TRI", "OSC2_SQ", "PW_A_B", "F_A_B", "FREQ_A",
                   "LFO_SHAP", "LFO_FILTER", "FILTER", "UNISON", "HALF", "FULL", "SYNC_SEL", "MIDI_CH_0", "MIDI_CH_1",
                   "MIDI_CH_2", "MIDI_CH_3", "BACKPANEL_PRESENCE", "PEDAL_DT", "SYNC_IN_A", "SYNC_IN_B"]

func potLabel(_ i: Int) -> String {
    i < 24 ? "pot \(["U22/VMUX1", "U21/VMUX2", "U42/VMUX3"][i / 8]).Y\(i % 8) (#\(i))" : (i == 24 ? "pot CUTOFF (#24)" : "pot NOISE (#25)")
}

var panelMidi: Midi?
func panelOff() {
    if let midi = panelMidi { _ = midi.request([0x7A, 0], expect: [0x7F, 0x7A], timeout: 1) }
}

func panel() {
    let seconds = Double(args.first ?? "120") ?? 120
    let midi = Midi(port: portName)
    panelMidi = midi
    probeAck(midi, [0x7A, 1])
    signal(SIGINT) { _ in panelOff(); exit(0) }
    print("panel report on for \(Int(seconds)) s: move knobs, press buttons (Ctrl-C to stop)")
    let start = Date(), end = start.addingTimeInterval(seconds)
    while Date() < end {
        pump(0.05)
        for m in midi.takeSysex() where m.count > sysexHeader.count + 2 && m.starts(with: sysexHeader) {
            let b = Array(m[sysexHeader.count..<(m.count - 1)])
            print(String(format: "%6.1f  ", Date().timeIntervalSince(start)), terminator: "")
            switch b[0] {
            case 0x60 where b.count >= 4: print("\(potLabel(Int(b[1])))  \(Int(b[2]) << 7 | Int(b[3]))")
            case 0x61 where b.count >= 3:
                print("switch \(Int(b[1]) < switchNames.count ? switchNames[Int(b[1])] : "#\(b[1])") = \(b[2])")
            case 0x62 where b.count >= 4:
                let v = Int(b[2]) << 7 | Int(b[3])
                print("keys byte \(b[1]) = " + String(v, radix: 2).leftPad(8))
            case 0x63 where b.count >= 3: print("encoder \(Int(b[2]) - 64 > 0 ? "+" : "-")")
            case 0x64 where b.count >= 3: print("button #\(b[1]) \(b[2] == 1 ? "pressed" : "released")")
            default: print(hex(b))
            }
            fflush(stdout)
        }
    }
    panelOff()
}

// Writes HT16K33 display RAM bytes (report mode keeps the firmware off the display): pro800 leds <addr> <value> ...
func leds() {
    guard args.count >= 2, args.count % 2 == 0 else { fail("usage: pro800 leds <address 0-15> <value 0-255 or 0x..> ...") }
    let midi = Midi(port: portName)
    probeAck(midi, [0x7A, 1])
    for i in stride(from: 0, to: args.count, by: 2) {
        guard let a = parseValue(args[i]), (0..<16).contains(a), let v = parseValue(args[i + 1]), (0..<256).contains(v) else {
            fail("bad address/value \(args[i]) \(args[i + 1])")
        }
        probeAck(midi, [0x7B, UInt8(a), UInt8(v >> 7), UInt8(v & 0x7F)])
    }
}

extension String {
    func leftPad(_ n: Int) -> String { String(repeating: "0", count: max(0, n - count)) + self }
}

let potNames = ["AMP REL", "AMP SUS", "AMP DEC", "AMP ATT", "FIL REL", "FIL SUS", "FIL DEC", "FIL ATT", "RESONANCE",
                "FIL ENV AMT", "FREQ A", "FREQ B", "FINE", "A PW", "B PW", "A LEVEL", "GLIDE", "LFO FREQ", "LFO AMOUNT",
                "M TUNE", "M VOL", "B LEVEL", "PMOD OSC B", "PMOD FIL ENV", "CUTOFF", "NOISE"]
let switchLabels = ["Osc A Saw", "Osc A Tri", "Osc A Square", "Osc B Saw", "Osc B Tri", "Osc B Square", "LFO → PW",
                    "LFO → Freq", "Poly-mod → Freq A", "LFO Shape", "LFO → Filter", "Poly-mod → Filter", "Unison",
                    "Keytrack HALF line", "Keytrack FULL line", "Sync", "MIDI_CH_0", "MIDI_CH_1", "MIDI_CH_2", "MIDI_CH_3",
                    "BACKPANEL_PRESENCE", "PEDAL_DT", "SYNC_IN_A", "SYNC_IN_B"]

// Prints every pot (0-99) and switch as the firmware reads them.
func state() {
    let midi = Midi(port: portName)
    guard let reply = midi.request([0x7C], expect: [0x7C], timeout: 2) else { fail("no reply (firmware 0.2.0 or later?)") }
    let b = replyData(reply, 1, 26 * 2 + 24)
    for i in 0..<26 {
        let v = Int(b[2 * i]) << 7 | Int(b[2 * i + 1])
        print(potNames[i].padding(toLength: 14, withPad: " ", startingAt: 0) + String(format: "%3d", v * 99 / 4095))
    }
    // latching buttons read 1 when latched down, which is off on this panel
    let on = (0..<16).filter { b[52 + $0] == 0 && $0 != 13 && $0 != 14 }.map { switchLabels[$0] }
    print("on: " + (on.isEmpty ? "none" : on.joined(separator: ", ")))
    let keytrack = b[52 + 14] == 0 ? "Full" : b[52 + 13] == 0 ? "Half" : "Off"
    print("keyboard tracking: \(keytrack)")
}

let shapeNames = ["tri", "square", "ramp-up", "ramp-down", "sine", "sh", "drift", "steps", "noise"]
let lfo2DestNames = ["pitch", "filter", "pw"]
let layerModes = ["off", "split", "stack", "channel", "8ch", "mpe"], triggerModes = ["free", "first", "every", "voice", "one-shot", "one-shot-voice"]
let cycleNames = ["amp", "filter", "env3", "env4"]
func perEnvelope(_ name: String) -> [String] { (1...2).flatMap { l in cycleNames.map { "\(name) \(l) \($0)" } } }
let settingNames: [String] = ["lfo-sync", "lfo-trigger", "layers", "split", "keytrack", "lfo2-sync", "lfo2-trigger", "edit-layer",
                    "lfo", "shape 1 1", "shape 1 2", "shape 2 1", "shape 2 2", "lfo2-dests 1", "lfo2-dests 2",
                    "cycle 1", "cycle 2", "cycle-sync 1 amp", "cycle-sync 1 filter", "cycle-sync 1 env3",
                    "cycle-sync 1 env4", "cycle-sync 2 amp", "cycle-sync 2 filter", "cycle-sync 2 env3",
                    "cycle-sync 2 env4", "bend", "detune", "voice 1", "voice 2", "drift", "scale", "root",
                    "lfo-delay", "lfo-fade", "lfo2-delay", "lfo2-fade", "cc-a", "cc-b", "macro 1 1", "macro 1 2", "macro 2 1",
                   "macro 2 2", "clock", "bpm", "env-up 1", "env-up 2", "dahdsr 1", "dahdsr 2", "env-curve 1", "env-curve 2"]
    + perEnvelope("env-delay") + perEnvelope("env-hold") + ["layer-voices"] + perEnvelope("env-count")
    + ["env-tempo 1", "env-tempo 2", "midi-channel",
       "osc-tune 1 a", "osc-tune 1 b", "osc-tune 2 a", "osc-tune 2 b", "pickup", "link", "lfo-cycles", "lfo2-cycles", "lfo-restart", "route-both 1 (0-7)", "route-both 1 (8-15)",
       "route-both 2 (0-7)", "route-both 2 (8-15)", "unison-voices", "arp-range", "arp-extend", "arp-chaos", "init-patch",
       "midi-socket", "notes-out", "out-channel", "clock-out", "knob-cc", "cc-out-a", "cc-out-b", "pc-out",
       "display-hold", "beat-led", "mpe",
       "env-select", "preset-mode", "patch", "morph"]
let linkNames = ["amp-env", "filter-env", "env3", "env4", "lfo1", "lfo2", "filter"]
let curveNames = ["analog", "linear", "swell"]
let scaleNames = ["off", "major", "minor", "dorian", "phrygian", "lydian", "mixolydian", "harmonic-minor", "pentatonic-major",
                  "pentatonic-minor", "blues", "whole-tone", "chromatic"]
let rootNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
let voiceModes = ["poly", "mono", "legato"], priorities = ["last", "low", "high"]
let divisionNames = ["8bar", "4bar", "2bar", "1bar", "1/2", "1/4.", "1/4", "1/4T", "1/8.", "1/8", "1/8T", "1/16.", "1/16",
                     "1/16T", "1/32"]
// the latching buttons (switch_t indices) the engine reports with 4C and takes with 4B
let buttonNames: [Int: String] = [0: "a-saw", 1: "a-tri", 2: "a-square", 3: "b-saw", 4: "b-tri", 5: "b-square",
                                  6: "lfo-pw", 7: "lfo-freq", 8: "pmod-freq-a", 10: "lfo-filter", 11: "pmod-filter",
                                  12: "unison", 15: "sync"]

func lfo2DestText(_ bits: Int) -> String {
    let on = lfo2DestNames.indices.filter { bits >> $0 & 1 != 0 }.map { lfo2DestNames[$0] }
    return on.isEmpty ? "none" : on.joined(separator: ",")
}

// Settings: pro800 set <setting> <value> (see the help)
func setSetting() {
    let table: [String: (UInt8, [String])] = ["lfo-sync": (0, ["free", "clock"]), "lfo-trigger": (1, triggerModes),
                                               "layers": (2, layerModes), "keytrack": (4, ["off", "half", "full"]),
                                               "lfo2-sync": (5, ["free", "clock"]), "lfo2-trigger": (6, triggerModes),
                                               "lfo": (8, ["1", "2"]), "lfo-restart": (86, ["steps", "keys"]), "arp-range": (92, ["1", "2", "3"]),
                                               "arp-extend": (93, ["none", "octave", "fifth", "seventh", "ninth"])]
    let usage = "usage: pro800 set lfo-sync|lfo2-sync free|clock | lfo-trigger|lfo2-trigger \(triggerModes.joined(separator: "|")) | lfo-cycles|lfo2-cycles <1-99> | lfo-restart steps|keys | " +
        "layers off|split|stack|channel|8ch|mpe | split <note 0-127> | layer-voices auto|<layer 1's voices 1-7> | keytrack off|half|full | lfo 1|2 | " +
        "lfo-delay|lfo-fade <lfo 1|2> <0-99> | cc-a|cc-b <controller 1-127> | macro <layer 1|2> <1|2> <offset -99..99> | " +
        "clock midi|internal|sync-in | bpm <30-300> | midi-channel all|<1-16> | pickup on|off | init-patch none|<slot> | " +
        "midi-socket thru|out|merge | notes-out off|keys|played | out-channel follow|<1-16> | clock-out|knob-cc|pc-out on|off | " +
        "display-hold auto|stay|<2-20 s> | beat-led on|off | mpe auto|on|patch | " +
        "cc-out-a|cc-out-b default|<1-127, not 1 6 32 38 64 96-101 120-127> | " +
        "shape <layer 1|2> <lfo 1|2> \(shapeNames.joined(separator: "|")) | lfo2-dests <layer 1|2> none|pitch,filter,pw | " +
        "cycle <layer 1|2> none|amp,filter,env3,env4 | steps <layer 1|2> <lfo 1|2> <x.x.xx.. (1-16 steps)> | " +
        "cycle-sync <layer 1|2> amp|filter|env3|env4 free|\(divisionNames.joined(separator: "|")) | " +
        "env-up|dahdsr|env-tempo <layer 1|2> none|amp,filter,env3,env4 | env-curve <layer 1|2> amp|filter|env3|env4 " +
        "\(curveNames.joined(separator: "|")) | env-delay|env-hold <layer 1|2> amp|filter|env3|env4 <0-99> | " +
        "env-count <layer 1|2> amp|filter|env3|env4 loop|<cycles 1-99> | " +
        "osc-tune <layer 1|2> <a|b> semitones|octave|free|fixed | " +
        "link none|\(linkNames.joined(separator: ",")) | " +
        "button \(buttonNames.values.sorted().joined(separator: "|")) on|off"
    var id: UInt8, v: Int
    if args.count == 2, args[0] == "morph" { // the morph target: a slot, or none (SysEx 44)
        let t = args[1] == "none" ? 0 : (slotNumber(args[1]).map { $0 + 1 } ?? -1)
        guard t >= 0 else { fail("usage: pro800 set morph <slot 1-128|P1-P128|none>") }
        probeAck(Midi(port: portName), [0x44, UInt8(t >> 7), UInt8(t & 0x7F)])
        print("morph target: " + (t == 0 ? "none" : patchLabel(t - 1)))
        return
    }
    if args.count == 2, ["lfo-cycles", "lfo2-cycles"].contains(args[0]), let n = Int(args[1]), (1...99).contains(n) {
        (id, v) = (args[0] == "lfo-cycles" ? 84 : 85, n)
    } else if args.count == 2, args[0] == "split", let note = Int(args[1]), (0...127).contains(note) {
        (id, v) = (3, note)
    } else if args.count == 2, args[0] == "bend", let st = Int(args[1]), (1...12).contains(st) {
        (id, v) = (25, st)
    } else if args.count == 2, args[0] == "detune", let ct = Int(args[1]), (0...100).contains(ct) {
        (id, v) = (26, ct)
    } else if args.count == 2, args[0] == "unison-voices", let n = Int(args[1]), (2...8).contains(n) {
        (id, v) = (91, n)
    } else if args.count == 2, args[0] == "arp-chaos", let n = Int(args[1]), (0...99).contains(n) {
        (id, v) = (94, n)
    } else if args.count == 2, args[0] == "init-patch", args[1] == "none" {
        (id, v) = (95, 0)
    } else if args.count == 2, args[0] == "init-patch", let n = slotNumber(args[1]) {
        (id, v) = (95, n + 1)
    } else if args.count == 2, args[0] == "midi-socket", let i = ["thru", "out", "merge"].firstIndex(of: args[1]) {
        (id, v) = (96, i) // MIDI out (0.10.0), system-wide
    } else if args.count == 2, args[0] == "notes-out", let i = ["off", "keys", "played"].firstIndex(of: args[1]) {
        (id, v) = (97, i)
    } else if args.count == 2, args[0] == "out-channel", args[1] == "follow" {
        (id, v) = (98, 0)
    } else if args.count == 2, args[0] == "out-channel", let c = Int(args[1]), (1...16).contains(c) {
        (id, v) = (98, c)
    } else if args.count == 2, args[0] == "display-hold", let h = ["auto": 0, "stay": 1][args[1]] ?? Int(args[1]).flatMap({ (2...20).contains($0) ? $0 : nil }) {
        (id, v) = (104, h) // how long an edit stays on the display (0.10.5, system-wide)
    } else if args.count == 2, args[0] == "beat-led", ["on", "off"].contains(args[1]) {
        (id, v) = (105, args[1] == "off" ? 1 : 0) // the Sync Clock LED on the beat, or quiet
    } else if args.count == 2, args[0] == "mpe", let m = ["auto", "on", "patch"].firstIndex(of: args[1]) {
        (id, v) = (106, m) // MPE input (0.10.6, system-wide)
    } else if args.count == 2, let i = ["clock-out": 99, "knob-cc": 100, "pc-out": 103][args[0]], ["on", "off"].contains(args[1]) {
        (id, v) = (UInt8(i), args[1] == "on" ? 1 : 0)
    } else if args.count == 2, ["cc-out-a", "cc-out-b"].contains(args[0]), args[1] == "default" {
        (id, v) = (args[0] == "cc-out-a" ? 101 : 102, 0)
    } else if args.count == 2, ["cc-out-a", "cc-out-b"].contains(args[0]), let n = Int(args[1]), (1...127).contains(n),
              !ccReserved.contains(n) { // (the firmware refuses a CC with its own meaning too)
        (id, v) = (args[0] == "cc-out-a" ? 101 : 102, n)
    } else if args.count == 2, args[0] == "drift", let a = Int(args[1]), (0...99).contains(a) {
        (id, v) = (29, a)
    } else if args.count == 2, args[0] == "scale", let i = scaleNames.firstIndex(of: args[1]) {
        (id, v) = (30, i)
    } else if args.count == 2, args[0] == "root", let i = rootNames.firstIndex(of: args[1].uppercased()) {
        (id, v) = (31, i)
    } else if args.count == 3, ["lfo-delay", "lfo-fade"].contains(args[0]), let lfo = Int(args[1]), (1...2).contains(lfo),
              let a = Int(args[2]), (0...99).contains(a) {
        (id, v) = (UInt8(32 + 2 * (lfo - 1) + (args[0] == "lfo-fade" ? 1 : 0)), a)
    } else if args.count == 2, ["cc-a", "cc-b"].contains(args[0]), let num = Int(args[1]), (1...127).contains(num) {
        (id, v) = (args[0] == "cc-a" ? 36 : 37, num)
    } else if args.count == 4, args[0] == "macro", let layer = Int(args[1]), (1...2).contains(layer), let m = Int(args[2]),
              (1...2).contains(m), let off = Int(args[3]), (-99...99).contains(off) {
        (id, v) = (UInt8(38 + 2 * (layer - 1) + (m - 1)), off + 99)
    } else if args.count == 2, args[0] == "clock", let i = ["midi", "internal", "sync-in"].firstIndex(of: args[1]) {
        (id, v) = (42, i)
    } else if args.count == 2, args[0] == "layer-voices", let n = args[1] == "auto" ? 0 : Int(args[1]), (0...7).contains(n) {
        (id, v) = (66, n)
    } else if args.count == 2, args[0] == "midi-channel", let c = args[1] == "all" ? 0 : Int(args[1]), (0...16).contains(c) {
        (id, v) = (77, c)
    } else if args.count == 2, args[0] == "pickup", let i = ["off", "on"].firstIndex(of: args[1]) {
        (id, v) = (82, i)
    } else if args.count == 4, args[0] == "osc-tune", let layer = Int(args[1]), (1...2).contains(layer),
              let osc = ["a", "b"].firstIndex(of: args[2]),
              let mode = ["semitones", "octave", "free", "fixed"].firstIndex(of: args[3]) {
        (id, v) = (UInt8(78 + (layer - 1) * 2 + osc), mode)
    } else if args.count == 2, args[0] == "bpm", let b = Int(args[1]), (30...300).contains(b) {
        (id, v) = (43, b)
    } else if args.count == 4, args[0] == "voice", let layer = Int(args[1]), (1...2).contains(layer),
              let m = voiceModes.firstIndex(of: args[2]), let p = priorities.firstIndex(of: args[3]) {
        (id, v) = (UInt8(27 + layer - 1), m | p << 2)
    } else if args.count == 2, let (i, values) = table[args[0]], let index = values.firstIndex(of: args[1]) {
        (id, v) = (i, index)
    } else if args.count == 4, args[0] == "shape", let layer = Int(args[1]), (1...2).contains(layer),
              let lfo = Int(args[2]), (1...2).contains(lfo), let shape = shapeNames.firstIndex(of: args[3]) {
        (id, v) = (UInt8(9 + (layer - 1) * 2 + lfo - 1), shape)
    } else if args.count == 3, args[0] == "lfo2-dests", let layer = Int(args[1]), (1...2).contains(layer) {
        var bits = 0
        for name in args[2].split(separator: ",") where name != "none" {
            guard let i = lfo2DestNames.firstIndex(of: String(name)) else { fail(usage) }
            bits |= 1 << i
        }
        (id, v) = (UInt8(13 + layer - 1), bits)
    } else if args.count == 4, args[0] == "steps", let layer = Int(args[1]), (1...2).contains(layer),
              let lfo = Int(args[2]), (1...2).contains(lfo) {
        // x / 1 = on, . / 0 / - = off; the length is the step count (1-16)
        let steps = Array(args[3])
        guard (1...16).contains(steps.count), steps.allSatisfy({ "x1.0-".contains($0) }) else { fail(usage) }
        let bits = steps.indices.reduce(0) { $0 | ("x1".contains(steps[$1]) ? 1 << $1 : 0) }
        probeAck(Midi(port: portName), [0x4E, UInt8(layer - 1), UInt8(lfo - 1), UInt8(steps.count),
                                        UInt8(bits >> 14 & 0x7F), UInt8(bits >> 7 & 0x7F), UInt8(bits & 0x7F)])
        print("layer \(layer) LFO \(lfo) steps: " + String(steps.indices.map { bits >> $0 & 1 != 0 ? "x" : "." }))
        return
    } else if args.count == 4, args[0] == "cycle-sync", let layer = Int(args[1]), (1...2).contains(layer),
              let env = cycleNames.firstIndex(of: args[2]), args[3] == "free" || divisionNames.contains(args[3]) {
        (id, v) = (UInt8(17 + (layer - 1) * 4 + env), args[3] == "free" ? 0 : divisionNames.firstIndex(of: args[3])! + 1)
    } else if args.count == 3, args[0] == "button", let i = buttonNames.first(where: { $0.value == args[1] })?.key,
              args[2] == "on" || args[2] == "off" {
        probeAck(Midi(port: portName), [0x4B, UInt8(i), args[2] == "on" ? 1 : 0])
        print("\(args[1]) \(args[2])")
        return
    } else if args.count == 2, args[0] == "link" {
        var bits = 0
        for name in args[1].split(separator: ",") where name != "none" {
            guard let i = linkNames.firstIndex(of: String(name)) else { fail(usage) }
            bits |= 1 << i
        }
        (id, v) = (83, bits)
    } else if args.count == 3, ["cycle", "env-up", "dahdsr", "env-tempo"].contains(args[0]), let layer = Int(args[1]), (1...2).contains(layer) {
        var bits = 0
        for name in args[2].split(separator: ",") where name != "none" {
            guard let i = cycleNames.firstIndex(of: String(name)) else { fail(usage) }
            bits |= 1 << i
        }
        let first = ["cycle": 15, "env-up": 44, "dahdsr": 46, "env-tempo": 75][args[0]]!
        (id, v) = (UInt8(first + layer - 1), bits)
    } else if args.count == 4, args[0] == "env-curve", let layer = Int(args[1]), (1...2).contains(layer),
              let env = cycleNames.firstIndex(of: args[2]), let curve = curveNames.firstIndex(of: args[3]) {
        // the other envelopes' curves stay: read them first
        guard let reply = Midi(port: portName).request([0x54], expect: [0x54], timeout: 2) else { fail("no reply") }
        let b = settingsData(reply), i = 48 + layer - 1
        guard Int(b[0]) > i else { fail("the firmware has no envelope curves (0.9.0 or later?)") }
        let bits = Int(b[1 + 2 * i]) << 7 | Int(b[2 + 2 * i])
        (id, v) = (UInt8(i), bits & ~(3 << (2 * env)) | curve << (2 * env))
    } else if args.count == 4, ["env-delay", "env-hold"].contains(args[0]), let layer = Int(args[1]), (1...2).contains(layer),
              let env = cycleNames.firstIndex(of: args[2]), let a = Int(args[3]), (0...99).contains(a) {
        (id, v) = (UInt8((args[0] == "env-delay" ? 50 : 58) + (layer - 1) * 4 + env), a)
    } else if args.count == 4, args[0] == "env-count", let layer = Int(args[1]), (1...2).contains(layer),
              let env = cycleNames.firstIndex(of: args[2]), let n = args[3] == "loop" ? 0 : Int(args[3]), (0...99).contains(n) {
        (id, v) = (UInt8(67 + (layer - 1) * 4 + env), n)
    } else {
        fail(usage)
    }
    probeAck(Midi(port: portName), [0x7D, id, UInt8(v >> 7), UInt8(v & 0x7F)])
    print("\(args.joined(separator: " "))")
}

// The MIDI channel the synth listens on (1-16), or nil when it takes every channel or can't say (stock firmware, or
// ours before the setting): what play, cc and bend send on without --channel
func synthChannel() -> Int? {
    guard let reply = Midi(port: portName).request([0x54], expect: [0x54], timeout: 1) else { return nil }
    let b = Array(reply[(sysexHeader.count + 1)..<(reply.count - 1)]), id = 77
    guard b.count > 0, Int(b[0]) - 4 > id, b.count > 2 + 2 * id else { return nil }
    let v = Int(b[1 + 2 * id]) << 7 | Int(b[2 + 2 * id])
    return (1...16).contains(v) ? v : nil
}

// 54's reply: how many settings, then 2 bytes each
func settingsData(_ reply: [UInt8]) -> [UInt8] {
    let b = replyData(reply, 1, 1)
    return enough(b, 1 + 2 * Int(b[0]))
}

// A synced LFO's delay or fade, from 0.9.4: a note value, 0-99 → off, then 1/32 .. 8 bars. Nothing in the settings marks
// that firmware, and an older one still acts in seconds, so it's the version that tells.
func lfoNoteText(_ v: Int) -> String {
    let step = min(Int(Double(v) / 99 * 15 + 0.5), 15)
    return v == 0 ? "off" : "\(v) (\(step == 0 ? "off" : divisionNames[15 - step]))"
}

func lfoNoteTimes(_ midi: Midi) -> Bool {
    guard let reply = midi.request([0x08, 0x00], expect: [0x09, 0x00]) else { return false }
    return Array(reply.dropFirst(sysexHeader.count + 2).dropLast()).lexicographicallyPrecedes([0, 9, 4]) == false
}

// pro800 settings: every setting, as the firmware has them now
func settings() {
    let midi = Midi(port: portName)
    guard let reply = midi.request([0x54], expect: [0x54], timeout: 2) else {
        fail("no reply (firmware 0.6.0 or later?)")
    }
    let b = settingsData(reply)
    let count = Int(b[0]), readOnly = 4 // env-select, preset-mode, patch, morph: always the reply's last four
    let synced = [0, 5].map { count > $0 && (Int(b[1 + 2 * $0]) << 7 | Int(b[2 + 2 * $0])) == 1 } // lfo-sync, lfo2-sync
    let notes = synced.contains(true) && lfoNoteTimes(midi)
    for r in 0..<count {
        // the settable ones from the start, as far as both know them; the read-only ones from the end
        let i = r >= count - readOnly ? settingNames.count - (count - r) : r
        guard r >= count - readOnly || i < settingNames.count - readOnly else { continue }
        let v = Int(b[1 + 2 * r]) << 7 | Int(b[2 + 2 * r])
        var text = "\(v)"
        switch i {
        case 0, 5: text = ["free", "clock"][safe: v] ?? text
        case 1, 6: text = triggerModes[safe: v] ?? text
        case 2: text = layerModes[safe: v] ?? text
        case 4: text = ["off", "half", "full"][safe: v] ?? text
        case 7, 8: text = "\(v + 1)"
        case 9...12: text = shapeNames[safe: v] ?? text
        case 13, 14: text = lfo2DestText(v)
        case 15, 16, 44...47, 75, 76:
            let on = cycleNames.indices.filter { v >> $0 & 1 != 0 }.map { cycleNames[$0] }
            text = on.isEmpty ? "none" : on.joined(separator: ",")
        case 48, 49: text = cycleNames.indices.map { "\(cycleNames[$0]) \(curveNames[safe: v >> (2 * $0) & 3] ?? "?")" }.joined(separator: ", ")
        case 50...65: text = String(format: "%d (%.3f s)", v, 10 * (pow(2, Double(v) / 99 * 12) - 1) / 4095)
        case 17...24: text = v == 0 ? "free" : divisionNames[safe: v - 1] ?? text
        case 67...74: text = v == 0 ? "loop (endless)" : "\(v) cycles"
        case 25: text = "±\(v) semitones"
        case 26: text = "\(v) cents"
        case 27, 28: text = "\(voiceModes[safe: v & 3] ?? "?"), \(priorities[safe: v >> 2 & 3] ?? "?") note priority"
        case 30: text = scaleNames[safe: v] ?? text
        case 31: text = rootNames[safe: v] ?? text
        case 32...35: text = notes && synced[(i - 32) / 2] ? lfoNoteText(v) : v == 0 ? "off" : String(format: "%d (%.2f s)", v, 0.02 * pow(2, Double(v) * 8 / 99))
        case 36, 37: text = "CC \(v)"
        case 38...41: text = String(format: "%+d", v - 99)
        case 42: text = ["midi", "internal", "sync-in"][safe: v] ?? text
        case 43: text = "\(v) BPM"
        case 66: text = v == 0 ? "automatic" : "\(v) + \(8 - v)"
        case 77: text = v == 0 ? "all" : "\(v)"
        case 78...81: text = ["semitones", "octave", "free", "fixed"][safe: v] ?? text
        case 82: text = v == 0 ? "off (a knob jumps)" : "on"
        case 83:
            let on = linkNames.indices.filter { v >> $0 & 1 != 0 }.map { linkNames[$0] }
            text = on.isEmpty ? "none" : on.joined(separator: ",")
        case 84, 85: text = v == 1 ? "1 cycle (one shot)" : "\(v) cycles (one shot)"
        case 86: text = v == 0 ? "steps (a sequence's notes restart the LFOs)" : "keys (the keys restart them, not a sequence's steps)"
        case 92: text = v == 0 ? "1 octave" : "\(v + 1) octaves"
        case 93: text = ["none", "octave", "fifth", "seventh", "ninth"][safe: v] ?? text
        case 95: text = v == 0 ? "none (the built-in sound)" : slotName(v - 1)
        case 96: text = ["thru", "out", "merge"][safe: v] ?? text
        case 97: text = ["off", "keys", "played"][safe: v] ?? text
        case 98: text = v == 0 ? "follow (the MIDI channel, 1 with all)" : String(v)
        case 99, 100, 103: text = v != 0 ? "on" : "off"
        case 101, 102: text = v != 0 ? "CC \(v)" : "CC \(i == 101 ? 12 : 13) (default)"
        case 104: text = v == 0 ? "auto (as ever)" : v == 1 ? "stay (until something else shows)" : "\(v) s"
        case 105: text = v != 0 ? "off (quiet)" : "on (blinks on the beat)"
        case 106: text = ["auto (an MCM turns it on)", "on (every patch plays MPE)", "patch (the patch's layer mode)"][safe: v] ?? text
        case settingNames.firstIndex(of: "env-select")!: text = ["filter and amp", "env 3", "env 4", "env 3 / env 4 (Shift)"][safe: v] ?? text
        case settingNames.firstIndex(of: "patch")!: text = slotName(v)
        case settingNames.firstIndex(of: "morph")!: text = v == 0 ? "none" : slotName(v - 1)
        default: break
        }
        print("\(settingNames[i].padding(toLength: 20, withPad: " ", startingAt: 0)) \(text)")
    }
    if let r = midi.request([0x4C], expect: [0x4C]) {
        let d = replyData(r, 1)
        let on = buttonNames.keys.sorted().filter { $0 < d.count && d[$0] != 0 }.map { buttonNames[$0]! }
        print("buttons".padding(toLength: 21, withPad: " ", startingAt: 0) + (on.isEmpty ? "none" : on.joined(separator: " ")))
    }
    for layer in 0..<2 {
        for lfo in 0..<2 {
            guard let r = midi.request([0x4D, UInt8(layer), UInt8(lfo)], expect: [0x4D, UInt8(layer), UInt8(lfo)]) else { continue }
            let d = replyData(r, 0, 7)
            let count = Int(d[3]), bits = Int(d[4]) << 14 | Int(d[5]) << 7 | Int(d[6])
            print("steps \(layer + 1) \(lfo + 1)".padding(toLength: 21, withPad: " ", startingAt: 0) +
                  String((0..<count).map { bits >> $0 & 1 != 0 ? "x" : "." }))
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// Parameter names, in the firmware's order (the knobs by hardware position, then Env 3, Env 4, LFO 2); macro1 is the
// M TUNE knob (0.9.0)
let paramNames = ["amp-rel", "amp-sus", "amp-dec", "amp-att", "fil-rel", "fil-sus", "fil-dec", "fil-att",
                  "resonance", "fil-env-amt", "freq-a", "freq-b", "fine", "a-pw", "b-pw", "a-level",
                  "glide", "lfo-freq", "lfo-amount", "macro1", "master-vol", "b-level", "pmod-osc-b", "pmod-fil-env",
                  "cutoff", "noise",
                  "env3-att", "env3-dec", "env3-sus", "env3-rel", "env4-att", "env4-dec", "env4-sus", "env4-rel",
                  "lfo2-rate", "lfo2-amount"]

// pro800 params [layer]: a layer's parameters, 0-99
func params() {
    let layers = args.isEmpty ? [1, 2] : args.compactMap { Int($0) }.filter { $0 == 1 || $0 == 2 }
    let midi = Midi(port: portName)
    for layer in layers {
        guard let reply = midi.request([0x53, UInt8(layer - 1)], expect: [0x53, UInt8(layer - 1)], timeout: 2) else {
            fail("no reply (firmware 0.6.0 or later?)")
        }
        let b = replyData(reply, 2, 1), count = min(Int(b[0]), paramNames.count)
        enough(b, 1 + 2 * count)
        print("layer \(layer):")
        var line = ""
        for i in 0..<count {
            let v = Int(b[1 + 2 * i]) << 7 | Int(b[2 + 2 * i])
            line += "\(paramNames[i].padding(toLength: 13, withPad: " ", startingAt: 0))\(String(format: "%3d", (v * 99 + 8191) / 16383))   "
            if i % 4 == 3 { print("  " + line); line = "" }
        }
        if !line.isEmpty { print("  " + line) }
    }
}

// pro800 param <layer> <name> <0-99>
func param() {
    guard args.count == 3, let layer = Int(args[0]), layer == 1 || layer == 2,
          let index = paramNames.firstIndex(of: args[1]), let value = Double(args[2]), (0...99).contains(value) else {
        fail("usage: pro800 param <layer 1|2> <name> <0-99>\nnames: " + paramNames.joined(separator: " "))
    }
    let v = Int(value / 99 * 16383 + 0.5)
    probeAck(Midi(port: portName), [0x52, UInt8(layer - 1), UInt8(index), UInt8(v >> 7), UInt8(v & 0x7F)])
    print("layer \(layer) \(args[1]) = \(args[2])")
}

// pro800 seq: the loaded patch's step sequence
let arpModeNames = ["off", "up", "down", "updown", "random", "played", "walk"]

// pro800 seq set key=value…: the sequence's header, read first, the given keys changed (SysEx 47)
func seqSet() {
    let midi = Midi(port: portName)
    guard let h = midi.request([0x48], expect: [0x48], timeout: 2) else { fail("no reply (firmware 0.7.0 or later?)") }
    let d = replyData(h, 1, 9)
    var length = Int(d[0]), division = Int(d[2]), bpm = Int(d[3]) << 7 | Int(d[4]), flags = Int(d[5])
    var chord = flags >> 5 & 3, lanes = Int(d[1]) - chord // automation lanes; the header counts the chord lanes too
    var swing = Int(d[6]), smooth = Int(d[7]), arp = d.count > 9 ? Int(d[9]) : 0 // a firmware without the arp byte
    let usage = "usage: pro800 seq set on=0|1 length=1-64 step=<division> clock=0|1 bpm=30-255 swing=0-75 once=0|1 " +
                "keys=both|1|2 arp=\(arpModeNames.joined(separator: "|")) lanes=0-4 chord=0-2 smooth=none|A..D (lanes + chord: at most 4)"
    for kv in args.dropFirst() {
        let parts = kv.split(separator: "=", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { fail(usage) }
        let (key, value) = (parts[0], parts[1])
        func bit(_ mask: Int) { if let v = Int(value), v == 0 || v == 1 { flags = v == 1 ? flags | mask : flags & ~mask } else { fail(usage) } }
        switch key {
        case "on": bit(1)
        case "clock": bit(2)
        case "once": bit(4)
        case "length": guard let v = Int(value), (1...64).contains(v) else { fail(usage) }; length = v
        case "step": guard let i = divisionNames.firstIndex(of: value) else { fail(usage) }; division = i
        case "bpm": guard let v = Int(value), (30...255).contains(v) else { fail(usage) }; bpm = v
        case "swing": guard let v = Int(value), (0...75).contains(v) else { fail(usage) }; swing = v
        case "keys": guard let i = ["both", "1", "2"].firstIndex(of: value) else { fail(usage) }; flags = flags & ~(3 << 3) | i << 3
        case "arp": guard let i = arpModeNames.firstIndex(of: value) else { fail(usage) }; arp = i
        case "lanes": guard let v = Int(value), (0...4).contains(v) else { fail(usage) }; lanes = v
        case "chord": guard let v = Int(value), (0...2).contains(v) else { fail(usage) }; chord = v
        case "smooth":
            smooth = 0
            for ch in value.uppercased() where ch != "N" && ch != "O" && ch != "E" {
                guard let i = ["A", "B", "C", "D"].firstIndex(of: String(ch)) else { fail(usage) }
                smooth |= 1 << i
            }
        default: fail(usage)
        }
    }
    guard lanes + chord <= 4 else { fail(usage) }
    flags = flags & ~(3 << 5) | chord << 5
    probeAck(midi, [0x47, UInt8(length), UInt8(lanes + chord), UInt8(division), UInt8(bpm >> 7), UInt8(bpm & 0x7F), UInt8(flags & 0x7F),
                    UInt8(swing), UInt8(smooth), UInt8(arp)])
    print("sequence: \(flags & 1 != 0 ? "on" : "off"), \(length) steps of \(divisionNames[division]), " +
          (flags & 2 != 0 ? "MIDI clock" : "\(bpm) BPM") + ", \(lanes) lanes" + (chord > 0 ? ", \(chord + 1)-note chords" : ""))
}

// pro800 seq step <n> <note|.> <gate|tie> [v<vel>] [p<prob 1-8>] [x<ratchets 1-4>] [a<-99..99>] … [d<..>]
// [n2<+-semitones>] [n3<..>] [h<1-7>] (SysEx 45; n2 and n3 are the chord notes, from the step's note, 0 = none; h: the
// notes that hold past the gate into the next step, 1 own note + 2 Note 2 + 4 Note 3)
func seqStep() {
    let usage = "usage: pro800 seq step <1-64> <+offset|-offset|.> <gate 1-99|tie> [v0-127] [p1-8] [x1-4] [a-99..99] [b..] [c..] [d..] [n2-63..63] [n3..] [h1-7]"
    let a = Array(args.dropFirst())
    guard a.count >= 2, let n = Int(a[0]), (1...64).contains(n) else { fail(usage) }
    var on: UInt8 = 1, note = 64, gate = 50, velocity = 0, probability = 8, ratchets = 1, lanes = [64, 64, 64, 64]
    var options = 2, holds = 0
    if a[1] == "." {
        on = 0
        if a.count >= 3, a[2] == "tie" || Int(a[2]) != nil { options = 3 } // a rest may still carry its gate
    } else {
        guard let off = Int(a[1]), (-64...63).contains(off), a.count >= 3 else { fail(usage) }
        note = 64 + off
        if a[2] == "tie" { gate = 100 } else { guard let g = Int(a[2]), (1...99).contains(g) else { fail(usage) }; gate = g }
        options = 3
    }
    for opt in a.dropFirst(options) {
        if opt.hasPrefix("n2") || opt.hasPrefix("n3") { // a chord note: its lane depends on the header
            guard let v = Int(opt.dropFirst(2)), (-63...63).contains(v) else { fail(usage) }
            guard let h = Midi(port: portName).request([0x48], expect: [0x48], timeout: 2) else { fail("no reply") }
            let d = replyData(h, 1, 6), chord = Int(d[5]) >> 5 & 3, which = opt.hasPrefix("n2") ? 0 : 1
            guard which < chord else { fail("the sequence has \(chord) chord lane(s): seq set chord=\(which + 1) first") }
            lanes[Int(d[1]) - chord + which] = 64 + v
            continue
        }
        guard let first = opt.first, let v = Int(opt.dropFirst()) else { fail(usage) }
        switch first {
        case "v": guard (0...127).contains(v) else { fail(usage) }; velocity = v
        case "p": guard (1...8).contains(v) else { fail(usage) }; probability = v
        case "x": guard (1...4).contains(v) else { fail(usage) }; ratchets = v
        case "h": guard (0...7).contains(v) else { fail(usage) }; holds = v
        case "a", "b", "c", "d":
            guard (-99...99).contains(v) else { fail(usage) }
            lanes[Int(first.asciiValue! - Character("a").asciiValue!)] = 64 + Int((Double(v) * 63 / 99).rounded())
        default: fail(usage)
        }
    }
    let extra = UInt8((8 - probability) | (ratchets - 1) << 3)
    probeAck(Midi(port: portName), [0x45, UInt8(n - 1), 1, UInt8(note), UInt8(velocity), UInt8(gate), on | UInt8(holds << 1), extra] + lanes.map { UInt8($0) })
}

func arpText(_ d: [UInt8]) -> String {
    guard d.count > 9, d[9] != 0 else { return "" }
    return ", arp " + (["off", "up", "down", "up-down", "random", "played", "walk"][safe: Int(d[9])] ?? "?")
}

func showSequence() {
    let midi = Midi(port: portName)
    guard let h = midi.request([0x48], expect: [0x48], timeout: 2) else { fail("no reply (firmware 0.7.0 or later?)") }
    let d = replyData(h, 1, 9)
    let length = Int(d[0]), flags = Int(d[5]), chord = flags >> 5 & 3, lanes = Int(d[1]) - chord
    print("\(flags & 1 != 0 ? "on" : "off"), \(length) steps of \(divisionNames[safe: Int(d[2])] ?? "?"), " +
          (flags & 2 != 0 ? "MIDI clock" : "\(Int(d[3]) << 7 | Int(d[4])) BPM") + ", swing \(d[6]) %, " +
          (flags & 4 != 0 ? "once per key" : "loops") + ", keys of " + ["both layers", "layer 1", "layer 2", "?"][flags >> 3 & 3] +
          ", \(lanes) lane\(lanes == 1 ? "" : "s")" + (chord > 0 ? ", \(chord + 1)-note chords" : "") +
          " (max \(d[8]) steps)" + arpText(d))
    var notes = [String](), gates = [String](), extras = [String](), laneRows = [[String]](repeating: [], count: lanes)
    var chordRows = [[String]](repeating: [], count: chord), holdRow = [String]()
    for first in stride(from: 0, to: length, by: 8) {
        guard let r = midi.request([0x46, UInt8(first), 8], expect: [0x46, UInt8(first), 8], timeout: 2) else { fail("no reply") }
        let x = replyData(r, 3, 9 * min(8, length - first))
        for k in 0..<8 where first + k < length {
            let s = Array(x[(9 * k)..<(9 * k + 9)]) // note, velocity, gate, on, extra, lanes A-D
            let offset = Int(s[0]) - 64
            notes.append(s[3] == 0 ? "  ." : String(format: "%+3d", offset).replacingOccurrences(of: "+0", with: " 0"))
            gates.append(s[3] == 0 ? "  ." : s[2] >= 100 ? "tie" : String(format: "%3d", s[2]))
            holdRow.append(s[3] >> 1 == 0 ? "  ." : String(format: "%3d", s[3] >> 1))
            let probability = 8 - Int(s[4] & 7), ratchets = Int(s[4] >> 3 & 3) + 1
            extras.append(probability == 8 && ratchets == 1 ? "  ." : ratchets > 1 && probability == 8 ? " x\(ratchets)" :
                          ratchets > 1 ? "\(probability)x\(ratchets)" : " \(probability)8")
            for l in 0..<lanes { laneRows[l].append(String(format: "%+3d", Int((Double(Int(s[5 + l]) - 64) / 63 * 99).rounded()))) }
            for c in 0..<chord { let v = Int(s[5 + lanes + c]) - 64; chordRows[c].append(v == 0 || s[3] == 0 ? "  ." : String(format: "%+3d", v)) }
        }
    }
    print("note  " + notes.joined(separator: " "))
    for c in 0..<chord { print("n\(c + 2)    " + chordRows[c].joined(separator: " ")) }
    print("gate  " + gates.joined(separator: " "))
    if holdRow.contains(where: { $0 != "  ." }) { print("hold  " + holdRow.joined(separator: " ") + "   (1 own note, 2 Note 2, 4 Note 3)") }
    if extras.contains(where: { $0 != "  ." }) { print("prob  " + extras.joined(separator: " ") + "   (n8 = n in 8, xN = ratchets)") }
    for l in 0..<lanes { print("seq \(["A", "B", "C", "D"][l]) " + laneRows[l].joined(separator: " ")) }
}

// pro800 factory [import <f> <slot> [--force]]
func factory() {
    let midi = Midi(port: portName)
    if args.first == "import" {
        guard args.count >= 3, let f = Int(args[1]), (0..<100).contains(f), let n = slotNumber(args[2]) else {
            fail("usage: pro800 factory import <0-99> <slot> [--force]")
        }
        var data: [UInt8] = [0x51, UInt8(f), UInt8(n >> 7), UInt8(n & 0x7F)]
        if flag("--force") { data.append(1) }
        guard let reply = midi.request(data, expect: [0x51], timeout: 3) else { fail("no reply (firmware 0.6.0 or later?)") }
        let status = Int(replyData(reply, 1, 1)[0])
        print(["copied factory \(f) to \(slotName(n))", "\(slotName(n)) isn't empty (--force to replace it)",
               "factory patch \(f) isn't there", "write error"][safe: status] ?? "status \(status)")
        return
    }
    for f in 0..<100 {
        guard let reply = midi.request([0x50, UInt8(f)], expect: [0x50, UInt8(f)], timeout: 2) else {
            fail("no reply (firmware 0.6.0 or later?)")
        }
        let b = replyData(reply, 2, 1)
        print(String(format: "%2d  ", f) + (b.first == 1 ? String(decoding: b.dropFirst(), as: UTF8.self) : "(none)"))
    }
}

// The layer the per-layer knobs edit: pro800 layer 1|2
func layer() {
    guard let n = Int(args.first ?? ""), n == 1 || n == 2 else { fail("usage: pro800 layer 1|2") }
    probeAck(Midi(port: portName), [0x7E, UInt8(n - 1)])
    print("editing layer \(n)")
}

// Sends MIDI clock: Start, then 24 timing clocks per quarter note, scheduled with CoreMIDI timestamps.
func clockOut() {
    guard let bpm = Double(args.first ?? ""), bpm >= 20, bpm <= 300 else { fail("usage: pro800 clock <bpm 20-300> [seconds]") }
    let seconds = args.count > 1 ? Double(args[1]) ?? 10 : 10
    let midi = Midi(port: portName)
    var timebase = mach_timebase_info_data_t()
    mach_timebase_info(&timebase)
    func hostTime(_ s: Double) -> UInt64 { UInt64(s * 1e9 * Double(timebase.denom) / Double(timebase.numer)) }
    let start = mach_absolute_time() + hostTime(0.05)
    let tick = 60.0 / bpm / 24
    midi.send([0xFA], at: start)
    let total = Int(seconds / tick)
    var sent = 0
    print(String(format: "clock at %.1f BPM for %.0f s", bpm, seconds))
    while sent < total {
        let horizon = mach_absolute_time() + hostTime(0.1) // keep 100 ms scheduled ahead
        while sent < total && start + hostTime(Double(sent) * tick) < horizon {
            midi.send([0xF8], at: start + hostTime(Double(sent) * tick))
            sent += 1
        }
        pump(0.02)
    }
    pump(0.15)
    midi.send([0xFC], at: 0)
    pump(0.05)
}

// Reads the patch EEPROM (read-only): pro800 eeprom <file> [start] [length]
func eeprom() {
    guard let path = args.first else { fail("usage: pro800 eeprom <file> [start] [length]") }
    let start = args.count > 1 ? parseValue(args[1]) ?? 0 : 0
    let length = args.count > 2 ? parseValue(args[2]) ?? 0x20000 : 0x20000
    let midi = Midi(port: portName)
    var data = [UInt8](), address = start, status = -1
    let began = Date()
    while address < start + length {
        let n = min(48, start + length - address)
        let request: [UInt8] = [0x79, UInt8(address >> 14 & 0x7F), UInt8(address >> 7 & 0x7F), UInt8(address & 0x7F), UInt8(n)]
        guard let reply = midi.request(request, expect: Array(request), timeout: 2) else {
            fail("no reply at 0x\(String(address, radix: 16)) (firmware 0.3.2 or later?)")
        }
        let b = replyData(reply, 5)
        guard b.count == 2 + 2 * n else { fail("short reply at 0x\(String(address, radix: 16))") }
        status = Int(b[0]) << 4 | Int(b[1])
        for i in 0..<n { data.append(b[2 + 2 * i] << 4 | b[3 + 2 * i]) }
        address += n
        if (address - start) % 0x2000 < 48 {
            print("\r\(address - start) / \(length) bytes", terminator: "")
            fflush(stdout)
        }
    }
    try! Data(data).write(to: URL(fileURLWithPath: path))
    print(String(format: "\r%d bytes in %.1f s → %@ (status register 0x%02X)", data.count, Date().timeIntervalSince(began), path, status))
}

func slotNumber(_ text: String) -> Int? {
    let t = text.uppercased()
    if let n = Int(t), (0..<128).contains(n) { return n }
    if let first = t.first, first == "P" || first == "p", let p = Int(t.dropFirst()), (1...128).contains(p) {
        return p - 1 // "P7": patch 7 = slot 6
    }
    return nil
}

func slotName(_ n: Int) -> String { patchLabel(n) }

let eepromHalfWritten = "\nThe memory is now half old, half new, so don't trust its patches. Run eeprom-write again, " +
    "or pro800 format --yes to start empty."

// Writes a whole EEPROM image and reads it back: pro800 eeprom-write <file> --yes (e.g. the stock image)
func eepromWrite() {
    guard flag("--yes"), let path = args.first else { fail("usage: pro800 eeprom-write <file> --yes") }
    guard let image = FileManager.default.contents(atPath: path), image.count == 0x20000 else { fail("\(path) isn't a 128 kB image") }
    let bytes = [UInt8](image), midi = Midi(port: portName)
    var address = 0
    while address < bytes.count {
        let n = min(48, bytes.count - address)
        var data: [UInt8] = [0x5A, UInt8(address >> 14 & 0x7F), UInt8(address >> 7 & 0x7F), UInt8(address & 0x7F), UInt8(n)]
        for b in bytes[address..<(address + n)] { data += [b >> 4, b & 0x0F] }
        guard acked(midi, data, timeout: 2) else { fail("\nwrite failed at 0x\(String(address, radix: 16))") }
        address += n
        failNote = eepromHalfWritten
        if address % 0x2000 < 48 { print("\rwritten \(address) / \(bytes.count)", terminator: ""); fflush(stdout) }
    }
    failNote = ""
    print("\nverifying")
    let check = FileManager.default.temporaryDirectory.appendingPathComponent("pro800-verify.bin").path
    args = [check]
    eeprom()
    let back = FileManager.default.contents(atPath: check)
    guard back == image else { fail("MISMATCH after writing." + eepromHalfWritten) }
    print("verified: the EEPROM matches \(path); power-cycle the synth")
    print("The image carries the tuning tables: if it came from another synth, run a Tune (pro800 tune).")
}

// Empties every slot: pro800 format --yes
func formatPatches() {
    guard flag("--yes") else { fail("usage: pro800 format --yes (wipes every patch slot and marks the EEPROM as ours)") }
    let midi = Midi(port: portName)
    print("formatting...")
    guard let reply = midi.request([0x5B], expect: [0x5B], timeout: 60) else { fail("no reply (firmware 0.8.0 or later?)") }
    let b = replyData(reply, 1, 3)
    guard b[2] == 0 else { fail("format failed") }
    print("\(Int(b[0]) << 7 | Int(b[1])) empty slots") // 01 00 from 0.9.4; 00 80 before, which this reads as 128 too
}

// pro800 patch load|save|clear <slot>  (slot 0-127, or P1-P128)
func patchCommand() {
    if args.count >= 3, args[0] == "rename", let n = slotNumber(args[1]) {
        let text = args[2...].joined(separator: " "), characters = text.unicodeScalars.count
        let name = Array(text.utf8.filter { $0 >= 0x20 && $0 < 0x7F }.prefix(16))
        probeAck(Midi(port: portName), [0x59, UInt8(n >> 7), UInt8(n & 0x7F)] + name)
        print("renamed \(slotName(n)) to \(String(decoding: name, as: UTF8.self))")
        if name.count < characters { print("note: \(characters - name.count) characters dropped (16 at most, plain ASCII only)") }
        return
    }
    if args == ["init"] { // the basic sound PERF loads
        guard acked(Midi(port: portName), [0x5F], timeout: 3) else { fail("no reply") }
        print("loaded the init sound")
        return
    }
    if args == ["perf"] { // what PERF (held) loads: the init patch set with set init-patch, else the basic sound
        guard let reply = Midi(port: portName).request([0x5F, 1], expect: [0x5F], timeout: 3) else { fail("no reply (firmware 0.10.0 or later?)") }
        let theirs = replyData(reply, 1, 1)[0]
        print(theirs != 0 ? "loaded your init patch" : "loaded the init sound (no init patch set, or its slot is empty)")
        return
    }
    if args == ["undo"] { // the last load or init, as Shift + PERF
        guard let reply = Midi(port: portName).request([0x60], expect: [0x60], timeout: 3) else { fail("no reply (firmware 0.9.5 or later?)") }
        let b = replyData(reply, 1, 1)
        guard b[0] != 0 else { fail("nothing to undo") }
        let name = String(decoding: b[1...], as: UTF8.self)
        print("undone: now " + (name.isEmpty ? "(no name)" : name))
        return
    }
    guard args.count == 2, ["load", "save", "clear"].contains(args[0]), let n = slotNumber(args[1]) else {
        fail("usage: pro800 patch load|save|clear <slot 0-127 or P1-P128>  or  pro800 patch init|perf|undo")
    }
    if args[0] == "clear" { // an empty slot is 256 zero bytes
        probeAck(Midi(port: portName), [0x4F, UInt8(n >> 7), UInt8(n & 0x7F)])
        print("cleared \(slotName(n))")
        return
    }
    let cmd: UInt8 = args[0] == "load" ? 0x5C : 0x5D
    guard acked(Midi(port: portName), [cmd, UInt8(n >> 7), UInt8(n & 0x7F)], timeout: 3) else {
        fail("\(args[0]) \(slotName(n)) failed (empty slot?)")
    }
    print("\(args[0] == "load" ? "loaded" : "saved") \(slotName(n))")
}

// Lists the patch slots: pro800 patches [--all]
func patches() {
    let all = flag("--all"), midi = Midi(port: portName)
    let kinds = ["empty", "ours", "STOCK", "corrupt"]
    var counts = [0, 0, 0, 0]
    for n in 0..<128 {
        guard let reply = midi.request([0x5E, UInt8(n >> 7), UInt8(n & 0x7F)], expect: [0x5E, UInt8(n >> 7), UInt8(n & 0x7F)], timeout: 2) else {
            fail("no reply (firmware 0.4.0 or later?)")
        }
        let b = replyData(reply, 3, 1)
        let kind = min(Int(b[0]), 3) // a kind this tool doesn't know reads as what it can't use
        let name = String(decoding: b.dropFirst(), as: UTF8.self)
        counts[kind] += 1
        if kind != 0 || all { print("\(slotName(n))  \(kinds[kind].padding(toLength: 7, withPad: " ", startingAt: 0)) \(name)") }
    }
    print("\(counts[1]) ours, \(counts[2]) stock, \(counts[0]) empty, \(counts[3]) corrupt")
}

let sourceNames = ["", "lfo", "filter-env", "amp-env", "velocity", "mod-wheel", "aftertouch", "env3", "env4", "random", "note",
                   "lfo2", "seq-a", "seq-b", "seq-c", "seq-d", "lfo-uni", "lfo2-uni", "gate", "timbre",
                   "bend", "pedal", "cc-a", "cc-b", "voice", "fixed", "macro1", "macro2", "arp-note", "release-velocity", "drift"]
let destNames = ["pitch-a", "pitch-b", "pitch", "cutoff", "filter-env-amount", "pmod-env", "lfo-amount", "lfo-to-pitch",
                 "lfo-to-filter", "vca", "a-level", "b-level", "noise", "resonance", "a-pw", "b-pw", "pmod-osc-b", "lfo-to-pw",
                 "lfo-rate", "lfo2-amount", "lfo2-rate", "lfo2-to-pitch", "lfo2-to-filter", "lfo2-to-pw", "morph",
                 "amp-att", "amp-dec", "amp-sus", "amp-rel", "fil-att", "fil-dec", "fil-sus", "fil-rel",
                 "env3-att", "env3-dec", "env3-sus", "env3-rel", "env4-att", "env4-dec", "env4-sus", "env4-rel",
                 "glide", "detune", "volume", "macro1", "macro2", "arp-chaos", "chord-voicing", "cc-out-a", "cc-out-b"]

// A depth in tenths, -990..990, or nil if it's out of range or finer than that
func tenthsFromText(_ text: String) -> Int? {
    guard let x = Double(text).map({ $0 * 10 }), abs(x - x.rounded()) < 1e-6, abs(x.rounded()) <= 990 else { return nil }
    return Int(x.rounded())
}

// pro800 route <layer 1|2> <source> <dest> <depth -99..99, in steps of 0.1>  (5 s at 0 removes it)
func route() {
    guard args.count == 4, let layer = Int(args[0]), layer == 1 || layer == 2,
          let src = sourceNames.firstIndex(of: args[1]), src > 0, let dest = destNames.firstIndex(of: args[2]),
          let tenths = tenthsFromText(args[3]) else {
        fail("usage: pro800 route <layer 1|2> <source> <destination> <depth -99..99, in steps of 0.1>\nsources: " +
             sourceNames.dropFirst().joined(separator: " ") + "\ndestinations: " + destNames.joined(separator: " "))
    }
    if tenths % 10 != 0 {
        let t = tenths + 990
        guard acked(Midi(port: portName), [0x66, UInt8(layer - 1), UInt8(src), UInt8(dest), UInt8(t >> 7), UInt8(t & 0x7F)]) else {
            fail("not set: the routes are full, or firmware before 0.9.5 (a whole number needs neither)")
        }
    } else {
        let d = tenths / 10 + 99
        probeAck(Midi(port: portName), [0x56, UInt8(layer - 1), UInt8(src), UInt8(dest), UInt8(d >> 7), UInt8(d & 0x7F)])
    }
    print("layer \(layer): \(args[1]) → \(args[2]) = \(String(format: "%g", Double(tenths) / 10))")
}

// pro800 route-move <layer 1|2> <source> <dest> <new source> <new dest> <depth>: at once, in its slot with its Both mark
func routeMove() {
    guard args.count == 6, let layer = Int(args[0]), layer == 1 || layer == 2,
          let src = sourceNames.firstIndex(of: args[1]), src > 0, let dest = destNames.firstIndex(of: args[2]),
          let src2 = sourceNames.firstIndex(of: args[3]), src2 > 0, let dest2 = destNames.firstIndex(of: args[4]),
          let depth = Int(args[5]), (-99...99).contains(depth), depth != 0 else {
        fail("usage: pro800 route-move <layer 1|2> <source> <destination> <new source> <new destination> <depth -99..99, not 0>")
    }
    let d = depth + 99
    probeAck(Midi(port: portName), [0x61, UInt8(layer - 1), UInt8(src), UInt8(dest), UInt8(src2), UInt8(dest2), UInt8(d >> 7), UInt8(d & 0x7F)])
    print("layer \(layer): \(args[1]) → \(args[2]) is now \(args[3]) → \(args[4]) = \(depth)")
}

// A Via as 62 takes it and 63 gives it (src/mod.h): a number 0.01-8 in hundredths, or 1000 + a source; nil if it's neither
func viaFromText(_ text: String) -> Int? {
    if let s = sourceNames.firstIndex(of: text), s > 0, text != "fixed" { return 1000 + s }
    guard let x = Double(text) else { return nil }
    let hundredths = Int((x * 100).rounded())
    return (1...800).contains(hundredths) ? hundredths : nil
}

func viaText(_ via: Int) -> String {
    if via >= 1000 { return via - 1000 < sourceNames.count ? sourceNames[via - 1000] : String(via) }
    return String(format: "%g", Double(via == 0 ? 100 : via) / 100)
}

// pro800 route-via <layer 1|2> <source> <dest> <number|source>: source x depth x via
func routeVia() {
    guard args.count == 4, let layer = Int(args[0]), layer == 1 || layer == 2,
          let src = sourceNames.firstIndex(of: args[1]), src > 0, let dest = destNames.firstIndex(of: args[2]),
          let via = viaFromText(args[3]) else {
        fail("usage: pro800 route-via <layer 1|2> <source> <destination> <number 0.01-8|source>")
    }
    guard acked(Midi(port: portName), [0x62, UInt8(layer - 1), UInt8(src), UInt8(dest), UInt8(via >> 7), UInt8(via & 0x7F)]) else {
        fail("not set: no such route, a macro on a route into a macro, or firmware before 0.9.5")
    }
    print("layer \(layer): \(args[1]) → \(args[2]) via \(viaText(via))")
}

// Chord memory (0.10.0): pro800 chord prints both layers' (68); pro800 chord <layer> off|0,4,7 sets one (69, the
// leading 0 optional); pro800 chord capture [1|2|both] --yes takes the keys held now (6A)
func chordText(_ intervals: [Int]) -> String {
    let notes = [60] + intervals.map { 60 + $0 }
    return notes.map { String($0 - 60) }.joined(separator: " ") + " (from C4: "
        + notes.map { "\(rootNames[$0 % 12])\($0 / 12 - 1)" }.joined(separator: " ") + ")"
}

func chord() {
    let midi = Midi(port: portName)
    if args.first == "capture" {
        let yes = flag("--yes")
        let which = args.count == 2 ? args[1] : args.count == 1 ? "both" : ""
        guard let bits = ["1": 1, "2": 2, "both": 3][which], yes else {
            fail("usage: pro800 chord capture [1|2|both] --yes (it changes the sound)")
        }
        guard let reply = midi.request([0x6A, UInt8(bits)], expect: [0x6A], timeout: 2) else { fail("no reply: firmware before 0.10.0?") }
        let b = replyData(reply, 1, 2)
        for layer in 1...2 where bits >> (layer - 1) & 1 == 1 {
            print("layer \(layer): " + (b[layer - 1] == 127 ? "not captured (layer 2 with layers off, or a per-channel mode)"
                                        : b[layer - 1] > 0 ? "\(b[layer - 1]) notes" : "fewer than 2 keys held: its chord is cleared"))
        }
        return
    }
    if args.count == 2 {
        var notes: [Int]? = args[1] == "off" ? [] : args[1].split(separator: ",").map { Int($0) ?? -1 }
        if let n = notes, n.first == 0 { notes = Array(n.dropFirst()) }
        guard let layer = Int(args[0]), layer == 1 || layer == 2, let n = notes, n.count <= 7,
              n.allSatisfy({ (1...127).contains($0) }), n == Array(Set(n)).sorted() else {
            fail("usage: pro800 chord <layer 1|2> off|<notes above the key, ascending: 0,4,7 or 4,7; up to 7 besides 0>")
        }
        guard acked(midi, [0x69, UInt8(layer - 1)] + n.map { UInt8($0) } + Array(repeating: 0, count: 8 - n.count)) else {
            fail("not set: firmware before 0.10.0?")
        }
        print("layer \(layer): " + (n.isEmpty ? "no chord" : chordText(n)))
        return
    }
    guard args.isEmpty else { fail("usage: pro800 chord [<layer 1|2> off|0,4,7] | pro800 chord capture [1|2|both] --yes") }
    guard let reply = midi.request([0x68], expect: [0x68], timeout: 2) else { fail("no reply: firmware before 0.10.0?") }
    let b = replyData(reply, 1, 16).map(Int.init)
    let switches = midi.request([0x4C], expect: [0x4C], timeout: 2)
    let unison = switches.map { replyData($0, 1, 16)[12] != 0 } ?? false
    for layer in 1...2 {
        let intervals = b[(8 * (layer - 1))..<(8 * (layer - 1) + 7)].filter { $0 != 0 }
        print("layer \(layer): " + (intervals.isEmpty ? "no chord" : chordText(Array(intervals))))
    }
    print(unison ? "Unison is on: a layer with a chord plays it from every key"
                 : "Unison is off: the chords are kept for when it's on")
}

// pro800 route-both <layer 1|2> <source> <dest> on|off: the route plays on the other layer too (settings 87-90: a bit per slot)
func routeBoth() {
    guard args.count == 4, let layer = Int(args[0]), layer == 1 || layer == 2,
          let src = sourceNames.firstIndex(of: args[1]), src > 0, let dest = destNames.firstIndex(of: args[2]),
          args[3] == "on" || args[3] == "off" else {
        fail("usage: pro800 route-both <layer 1|2> <source> <destination> on|off")
    }
    let midi = Midi(port: portName)
    guard let reply = midi.request([0x57, UInt8(layer - 1)], expect: [0x57, UInt8(layer - 1)], timeout: 2) else { fail("no reply") }
    let b = replyData(reply, 2)
    guard let slot = stride(from: 0, to: b.count - 3, by: 4).first(where: { Int(b[$0]) == src && Int(b[$0 + 1]) == dest }).map({ $0 / 4 }) else {
        fail("layer \(layer) has no route \(args[1]) → \(args[2])")
    }
    guard let masks = routeBothMasks(midi) else { fail("this firmware hasn't got both-layers routes (0.9.3)") }
    let id = 87 + 2 * (layer - 1) + slot / 8, part = masks[layer - 1] >> (8 * (slot / 8)) & 0xFF, bit = 1 << (slot % 8)
    let v = args[3] == "on" ? part | bit : part & ~bit
    probeAck(midi, [0x7D, UInt8(id), UInt8(v >> 7), UInt8(v & 0x7F)])
    print("layer \(layer): \(args[1]) → \(args[2]) on both layers \(args[3])")
}

// Each layer's both-layers routes, a bit per slot; nil from firmware without them (fewer settings than 0.9.3's 95)
func routeBothMasks(_ midi: Midi) -> [Int]? {
    guard let reply = midi.request([0x54], expect: [0x54], timeout: 2) else { return nil }
    let b = settingsData(reply).map(Int.init)
    guard b[0] >= 95 else { return nil }
    let value = { (i: Int) in b[1 + 2 * i] << 7 | b[2 + 2 * i] }
    return [value(87) | value(88) << 8, value(89) | value(90) << 8]
}

// pro800 routes: both layers' mod routes
func routes() {
    let midi = Midi(port: portName)
    let both = routeBothMasks(midi) ?? [0, 0]
    var noVia = false, noFine = false
    for layer in 0..<2 {
        guard let reply = midi.request([0x57, UInt8(layer)], expect: [0x57, UInt8(layer)], timeout: 2) else {
            fail("no reply (firmware 0.5.0 or later?)")
        }
        let b = replyData(reply, 2)
        var lines = [String]()
        let viaReply = noVia ? nil : midi.request([0x63, UInt8(layer)], expect: [0x63, UInt8(layer)], timeout: 0.5)
        noVia = viaReply == nil // firmware before 0.9.5: once is enough
        let vias = viaReply.map { replyData($0, 2) } ?? []
        let fineReply = noFine || noVia ? nil : midi.request([0x67, UInt8(layer)], expect: [0x67, UInt8(layer)], timeout: 0.5)
        noFine = fineReply == nil // firmware before it: once is enough
        let fines = fineReply.map { replyData($0, 2) } ?? []
        for i in stride(from: 0, to: b.count - 3, by: 4) where b[i] != 0 && Int(b[i]) < sourceNames.count && Int(b[i + 1]) < destNames.count {
            let depth = (Int(b[i + 2]) << 7 | Int(b[i + 3])) - 99
            let exact = Double(depth) + (fines.count > i / 4 ? Double(Int(fines[i / 4]) - 9) / 10 : 0)
            lines.append("  \(sourceNames[Int(b[i])]) → \(destNames[Int(b[i + 1])]): \(String(format: "%g", exact))"
                         + (vias.count > i / 2 + 1 && (Int(vias[i / 2]) << 7 | Int(vias[i / 2 + 1])) != 0 ? " via \(viaText(Int(vias[i / 2]) << 7 | Int(vias[i / 2 + 1])))" : "")
                         + (both[layer] >> (i / 4) & 1 != 0 ? " (both layers)" : "")
                         + (depth != 0 ? "" : " (plays nothing; 5 s at 0 removes it)"))
        }
        print("layer \(layer + 1): " + (lines.isEmpty ? "no routes" : "\n" + lines.joined(separator: "\n")))
    }
}

// pro800 sysex: for scripts. Requests from stdin, one per line ("<request hex> [; <reply prefix hex>]", the bytes after
// the PRO-800 header; the prefix defaults to the request's command byte), each reply on stdout as hex from the command
// byte on, without F7, or "none"; all over one MIDI connection. Sends whatever it's given: read-only only if the
// requests are.
func sysexPipe() {
    let midi = Midi(port: portName)
    while let line = readLine() {
        let parts = line.split(separator: ";", maxSplits: 1).map { $0.split(separator: " ").compactMap { UInt8($0, radix: 16) } }
        guard let request = parts.first, !request.isEmpty else { print("none"); fflush(stdout); continue }
        let expect = parts.count > 1 && !parts[1].isEmpty ? parts[1] : [request[0]]
        if let reply = midi.request(request, expect: expect, timeout: 5), reply.count > sysexHeader.count + 1 {
            print(reply[sysexHeader.count..<(reply.count - 1)].map { String(format: "%02x", $0) }.joined(separator: " "))
        } else {
            print("none")
        }
        fflush(stdout)
    }
}

// pro800 engine: the engine-state probe (55), read-only
func engine() {
    guard let reply = Midi(port: portName).request([0x55], expect: [0x55], timeout: 2) else {
        fail("no reply (needs firmware 0.9.1 or later)")
    }
    let b = replyData(reply, 1, 53).map(Int.init)
    let stages = ["idle", "attack", "decay", "release", "hold", "rest", "delay"]
    for l in 0..<2 {
        let count = b[5 * l], notes = b[(5 * l + 1)..<(5 * l + 1 + min(count, 4))].map(String.init)
        print("layer \(l + 1) held keys: \(count)" + (notes.isEmpty ? "" : " (" + notes.joined(separator: " ") + ")"))
    }
    for v in 0..<8 {
        let g = b[10 + 3 * v], a = b[11 + 3 * v], f = b[12 + 3 * v]
        print("voice \(v + 1): gate \(g), amp \(stages[safe: a] ?? "\(a)"), filter \(stages[safe: f] ?? "\(f)")")
    }
    let kt = ["off", "half", "full"]
    print("keytrack \(kt[safe: b[34]] ?? "?"), switch last seen \(b[35] == 0 ? "unknown" : kt[safe: b[35] - 1] ?? "?"), now \(kt[safe: b[36]] ?? "?")")
    for s in 0..<16 {
        let x = b[37 + s]
        print("switch \(switchNames[safe: s] ?? "\(s)"): " + (x & 1 != 0 ? "patch holds it, \(x >> 1 & 1)" : "follows the panel")
              + ", panel \(x >> 2 & 1)")
    }
    guard b.count >= 93 else { return } // the LFOs' phases: 0.9.3
    for l in 0..<4 {
        let at = 53 + 10 * l, phase = { (p: Int) in p >= 100 ? "stopped" : "\(p)%" }
        print("LFO \(l / 2 + 1) layer \(l % 2 + 1): shared \(phase(b[at])), cycles done \(b[at + 1]); voices "
              + b[(at + 2)..<(at + 10)].map { phase($0) }.joined(separator: " "))
    }
    guard b.count >= 117 else { return } // per voice its key, note and last release velocity: 0.10.0
    for v in 0..<8 {
        print("voice \(v + 1): key \(b[93 + 3 * v]), note \(b[94 + 3 * v]), release velocity \(b[95 + 3 * v])")
    }
}

// The record src/fault.h keeps across a reset
let exceptionNames: [Int: String] = [2: "NMI", 3: "HardFault", 4: "MemManage", 5: "BusFault", 6: "UsageFault", 11: "SVCall",
                                     12: "DebugMonitor", 14: "PendSV", 15: "SysTick"]
let cfsrBits: [(Int, String)] = [(0, "IACCVIOL"), (1, "DACCVIOL"), (3, "MUNSTKERR"), (4, "MSTKERR"), (5, "MLSPERR"), (7, "MMARVALID"),
                                 (8, "IBUSERR"), (9, "PRECISERR"), (10, "IMPRECISERR"), (11, "UNSTKERR"), (12, "STKERR"), (13, "LSPERR"),
                                 (15, "BFARVALID"), (16, "UNDEFINSTR"), (17, "INVSTATE"), (18, "INVPC"), (19, "NOCP"), (24, "UNALIGNED"),
                                 (25, "DIVBYZERO")]
let hfsrBits: [(Int, String)] = [(1, "VECTTBL"), (30, "FORCED"), (31, "DEBUGEVT")]
let faultStreakStop = 3 // src/fault.h's FAULT_STREAK_LIMIT: this crash in a row stays put instead of resetting

func bitNames(_ table: [(Int, String)], _ value: Int) -> String {
    table.filter { value >> $0.0 & 1 != 0 }.map { " " + $0.1 }.joined()
}

// 49's reply: <1 if there is a record> <streak> <exception>, then seven values of 5 × 7 bits
func readFault(_ midi: Midi) -> [UInt8] {
    guard let reply = midi.request([0x49], expect: [0x49], timeout: 2) else { fail("no reply (firmware 0.9.4 or later?)") }
    return replyData(reply, 1, 3 + 5 * 7)
}

func faultText(_ b: [UInt8]) -> String {
    guard b[0] != 0 else { return "no fault recorded" }
    let streak = Int(b[1]), exception = Int(b[2])
    let v: [Int] = (0..<7).map { i in b[(3 + 5 * i)..<(8 + 5 * i)].reduce(0) { $0 << 7 | Int($1) } }
    let (pc, lr, excReturn, cfsr, hfsr, mmfar, bfar) = (v[0], v[1], v[2], v[3], v[4], v[5], v[6])
    let name = exception >= 16 ? "interrupt \(exception - 16)" : exceptionNames[exception] ?? "reserved"
    func word(_ x: Int) -> String { String(format: "0x%08X", UInt32(truncatingIfNeeded: x)) }
    let noFrame = pc == 0 ? " (no stack frame to read)" : ""
    let mmfarNote = cfsr >> 7 & 1 != 0 ? "" : " (not valid)", bfarNote = cfsr >> 15 & 1 != 0 ? "" : " (not valid)"
    let lines: [String] = ["last crash: \(name) (exception \(exception))",
                           "  pc         \(word(pc))\(noFrame)",
                           "  lr         \(word(lr))",
                           "  EXC_RETURN \(word(excReturn))",
                           "  CFSR       \(word(cfsr))\(bitNames(cfsrBits, cfsr))",
                           "  HFSR       \(word(hfsr))\(bitNames(hfsrBits, hfsr))",
                           "  MMFAR      \(word(mmfar))\(mmfarNote)",
                           "  BFAR       \(word(bfar))\(bfarNote)",
                           "  streak     \(streak)"]
    return lines.joined(separator: "\n")
}

// pro800 fault: the last crash, read-only
func fault() {
    print(faultText(readFault(Midi(port: portName))))
}

// pro800 fault-test --yes: crashes the synth on purpose and reads the record after the restart
func faultTest() {
    guard flag("--yes") else { fail("usage: pro800 fault-test --yes (crashes the synth on purpose: it restarts, and an unsaved sound is lost)") }
    let midi = Midi(port: portName)
    let before = readFault(midi)
    if before[0] != 0, Int(before[1]) >= faultStreakStop - 1 {
        fail("not crashing it: \(before[1]) crashes in a row already, and number \(faultStreakStop) would stop the synth " +
             "until a power cycle. Wait 10 s and run this again.")
    }
    // an open client keeps this process's list of ports current while the synth re-enumerates
    var watcher = MIDIClientRef()
    MIDIClientCreateWithBlock("pro800 fault-test" as CFString, &watcher) { _ in }
    defer { MIDIClientDispose(watcher) }
    print("crashing the synth on purpose; it restarts")
    midi.send(sysexHeader + [0x4A, 0x43, 0x52, 0xF7])
    for _ in 0..<60 {
        pump(1)
        guard let again = Midi(existing: portName), let reply = again.request([0x49], expect: [0x49], timeout: 2) else { continue }
        let b = replyData(reply, 1, 3 + 5 * 7)
        guard b[0] != 0 else {
            fail("the synth answers, but holds no record of this crash. Either it didn't crash (firmware older than 0.9.4?) " +
                 "or the bootloader used that RAM on the way back.")
        }
        // After 10 s of running the firmware clears the streak and keeps the rest, and the port can take longer than that
        // to answer. So a streak of 0 says this crash only if the record isn't the one from before it.
        if b[1] == 0 && before[0] != 0 && Array(b[2...]) == Array(before[2...]) {
            fail("the synth answers, with the same record as before the crash and its streak cleared: either it didn't crash, " +
                 "or it took over 10 s to answer and this crash looks just like the last. Switch it off and on, which clears " +
                 "the record, and run this again.")
        }
        print(faultText(b))
        return
    }
    fail("the synth didn't answer within 60 s of the crash. Switch it off and on; with buttons 0 and 7 held it starts in the bootloader.")
}

// pro800 timing: how long the engine, the CV refresh and a main-loop pass take
func timing() {
    let midi = Midi(port: portName)
    _ = midi.request([0x58], expect: [0x58], timeout: 2) // resets the longest pass
    pump(2)
    guard let reply = midi.request([0x58], expect: [0x58], timeout: 2) else { fail("no reply (firmware 0.5.0 or later?)") }
    let b = replyData(reply, 1, 3 * 4)
    func value(_ i: Int) -> Int {
        let high = Int(b[3 * i]) << 14, mid = Int(b[3 * i + 1]) << 7
        return high | mid | Int(b[3 * i + 2])
    }
    let v = (0..<min(8, b.count / 3)).map(value)
    print("engine \(v[0]) µs, CV refresh \(v[1]) µs" + (v.count >= 8 ? " (of which the four ticks \(v[7]) µs)" : "")
          + ", main-loop pass \(v[2]) µs (longest in 2 s: \(v[3]) µs)")
    if v.count >= 6 { print("panel poll \(v[4]) µs, display \(v[5]) µs (last pass)") }
    if v.count >= 7, v[6] > 0 {
        print("\(v[6]) passes in the last second: \(1_000_000 / v[6]) µs per pass on average, modulation \(v[6]) times a second")
    }
}

func channelOption(_ fallback: Int) -> UInt8 {
    let channel = Int(option("--channel") ?? "") ?? synthChannel() ?? fallback
    guard (1...16).contains(channel) else { fail("--channel must be 1-16") }
    return UInt8(channel - 1)
}

// pro800 cc <controller> <value> [--channel N]
func cc() {
    let channel = channelOption(1)
    guard args.count == 2, let num = Int(args[0]), let value = Int(args[1]), (0...127).contains(num), (0...127).contains(value) else {
        fail("usage: pro800 cc <controller 0-127> <value 0-127> [--channel N]")
    }
    let midi = Midi(port: portName)
    midi.send([0xB0 | channel, UInt8(num), UInt8(value)])
    pump(0.05)
}

// BEGIN PARAMS (tools/gen_params.py): id, name, kind, scope, min, max, value names
let paramTable: [(id: Int, name: String, kind: String, scope: String, min: Int, max: Int, values: [String])] = [
    (0, "amp-rel", "knob", "layer", 0, 16383, []),
    (1, "amp-sus", "knob", "layer", 0, 16383, []),
    (2, "amp-dec", "knob", "layer", 0, 16383, []),
    (3, "amp-att", "knob", "layer", 0, 16383, []),
    (4, "fil-rel", "knob", "layer", 0, 16383, []),
    (5, "fil-sus", "knob", "layer", 0, 16383, []),
    (6, "fil-dec", "knob", "layer", 0, 16383, []),
    (7, "fil-att", "knob", "layer", 0, 16383, []),
    (8, "resonance", "knob", "shared", 0, 16383, []),
    (9, "fil-env-amt", "knob", "layer", 0, 16383, []),
    (10, "freq-a", "knob", "layer", 0, 16383, []),
    (11, "freq-b", "knob", "layer", 0, 16383, []),
    (12, "fine", "knob", "layer", 0, 16383, []),
    (13, "a-pw", "knob", "shared", 0, 16383, []),
    (14, "b-pw", "knob", "shared", 0, 16383, []),
    (15, "a-level", "knob", "shared", 0, 16383, []),
    (16, "glide", "knob", "layer", 0, 16383, []),
    (17, "lfo-freq", "knob", "layer", 0, 16383, []),
    (18, "lfo-amount", "knob", "layer", 0, 16383, []),
    (19, "macro1", "knob", "layer", 0, 16383, []),
    (21, "b-level", "knob", "shared", 0, 16383, []),
    (22, "pmod-osc-b", "knob", "shared", 0, 16383, []),
    (23, "pmod-fil-env", "knob", "layer", 0, 16383, []),
    (24, "cutoff", "knob", "layer", 0, 16383, []),
    (25, "noise", "knob", "shared", 0, 16383, []),
    (26, "env3-att", "knob", "layer", 0, 16383, []),
    (27, "env3-dec", "knob", "layer", 0, 16383, []),
    (28, "env3-sus", "knob", "layer", 0, 16383, []),
    (29, "env3-rel", "knob", "layer", 0, 16383, []),
    (30, "env4-att", "knob", "layer", 0, 16383, []),
    (31, "env4-dec", "knob", "layer", 0, 16383, []),
    (32, "env4-sus", "knob", "layer", 0, 16383, []),
    (33, "env4-rel", "knob", "layer", 0, 16383, []),
    (34, "lfo2-rate", "knob", "layer", 0, 16383, []),
    (35, "lfo2-amount", "knob", "layer", 0, 16383, []),
    (36, "button a-saw", "bool", "shared", 0, 1, []),
    (37, "button a-tri", "bool", "shared", 0, 1, []),
    (38, "button a-square", "bool", "shared", 0, 1, []),
    (39, "button b-saw", "bool", "shared", 0, 1, []),
    (40, "button b-tri", "bool", "shared", 0, 1, []),
    (41, "button b-square", "bool", "shared", 0, 1, []),
    (42, "button lfo-pw", "bool", "shared", 0, 1, []),
    (43, "button lfo-freq", "bool", "shared", 0, 1, []),
    (44, "button pmod-freq-a", "bool", "shared", 0, 1, []),
    (46, "button lfo-filter", "bool", "shared", 0, 1, []),
    (47, "button pmod-filter", "bool", "shared", 0, 1, []),
    (48, "button unison", "bool", "shared", 0, 1, []),
    (51, "button sync", "bool", "shared", 0, 1, []),
    (52, "layers", "raw", "patch", 0, 5, ["off", "split", "stack", "channel", "8ch", "mpe"]),
    (53, "split", "raw", "patch", 0, 127, []),
    (54, "layer-voices", "raw", "patch", 0, 7, []),
    (55, "keytrack", "raw", "patch", 0, 2, ["off", "half", "full"]),
    (56, "lfo-sync", "raw", "patch", 0, 1, ["free", "clock"]),
    (57, "lfo-trigger", "raw", "patch", 0, 5, ["free", "first", "every", "voice", "one-shot", "one-shot-voice"]),
    (58, "lfo-delay 1", "raw", "patch", 0, 99, []),
    (59, "lfo-fade 1", "raw", "patch", 0, 99, []),
    (60, "lfo-cycles", "raw", "patch", 1, 99, []),
    (61, "lfo2-sync", "raw", "patch", 0, 1, ["free", "clock"]),
    (62, "lfo2-trigger", "raw", "patch", 0, 5, ["free", "first", "every", "voice", "one-shot", "one-shot-voice"]),
    (63, "lfo-delay 2", "raw", "patch", 0, 99, []),
    (64, "lfo-fade 2", "raw", "patch", 0, 99, []),
    (65, "lfo2-cycles", "raw", "patch", 1, 99, []),
    (66, "lfo-restart", "raw", "patch", 0, 1, ["steps", "keys"]),
    (67, "bend", "raw", "patch", 1, 12, []),
    (68, "detune", "raw", "patch", 0, 100, []),
    (69, "unison-voices", "raw", "patch", 2, 8, []),
    (70, "drift", "raw", "patch", 0, 99, []),
    (71, "scale", "raw", "patch", 0, 12, ["off", "major", "minor", "dorian", "phrygian", "lydian", "mixolydian", "harmonic-minor", "pentatonic-major", "pentatonic-minor", "blues", "whole-tone", "chromatic"]),
    (72, "root", "raw", "patch", 0, 11, ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]),
    (73, "link amp-env", "bool", "patch", 0, 1, []),
    (74, "link filter-env", "bool", "patch", 0, 1, []),
    (75, "link env3", "bool", "patch", 0, 1, []),
    (76, "link env4", "bool", "patch", 0, 1, []),
    (77, "link lfo1", "bool", "patch", 0, 1, []),
    (78, "link lfo2", "bool", "patch", 0, 1, []),
    (79, "link filter", "bool", "patch", 0, 1, []),
    (80, "arp-range", "raw", "patch", 0, 2, ["1", "2", "3"]),
    (81, "arp-extend", "raw", "patch", 0, 4, ["none", "octave", "fifth", "seventh", "ninth"]),
    (82, "arp-chaos", "raw", "patch", 0, 99, []),
    (83, "shape 1", "raw", "layer", 0, 8, ["tri", "square", "ramp-up", "ramp-down", "sine", "sh", "drift", "steps", "noise"]),
    (84, "shape 2", "raw", "layer", 0, 8, ["tri", "square", "ramp-up", "ramp-down", "sine", "sh", "drift", "steps", "noise"]),
    (85, "lfo2-dests pitch", "bool", "layer", 0, 1, []),
    (86, "lfo2-dests filter", "bool", "layer", 0, 1, []),
    (87, "lfo2-dests pw", "bool", "layer", 0, 1, []),
    (88, "voice", "raw", "layer", 0, 2, ["poly", "mono", "legato"]),
    (89, "priority", "raw", "layer", 0, 2, ["last", "low", "high"]),
    (90, "macro 1", "signed", "layer", -99, 99, []),
    (91, "macro 2", "signed", "layer", -99, 99, []),
    (92, "osc-tune a", "raw", "layer", 0, 3, ["semitones", "octave", "free", "fixed"]),
    (93, "osc-tune b", "raw", "layer", 0, 3, ["semitones", "octave", "free", "fixed"]),
    (94, "env-mode amp", "raw", "layer", 0, 17, ["adsr", "dahdsr", "cycle", "cycle 8bar", "cycle 4bar", "cycle 2bar", "cycle 1bar", "cycle 1/2", "cycle 1/4.", "cycle 1/4", "cycle 1/4T", "cycle 1/8.", "cycle 1/8", "cycle 1/8T", "cycle 1/16.", "cycle 1/16", "cycle 1/16T", "cycle 1/32"]),
    (95, "env-up amp", "bool", "layer", 0, 1, []),
    (96, "env-tempo amp", "bool", "layer", 0, 1, []),
    (97, "env-curve amp", "raw", "layer", 0, 2, ["analog", "linear", "swell"]),
    (98, "env-count amp", "raw", "layer", 0, 99, []),
    (99, "env-delay amp", "raw", "layer", 0, 99, []),
    (100, "env-hold amp", "raw", "layer", 0, 99, []),
    (101, "env-mode filter", "raw", "layer", 0, 17, ["adsr", "dahdsr", "cycle", "cycle 8bar", "cycle 4bar", "cycle 2bar", "cycle 1bar", "cycle 1/2", "cycle 1/4.", "cycle 1/4", "cycle 1/4T", "cycle 1/8.", "cycle 1/8", "cycle 1/8T", "cycle 1/16.", "cycle 1/16", "cycle 1/16T", "cycle 1/32"]),
    (102, "env-up filter", "bool", "layer", 0, 1, []),
    (103, "env-tempo filter", "bool", "layer", 0, 1, []),
    (104, "env-curve filter", "raw", "layer", 0, 2, ["analog", "linear", "swell"]),
    (105, "env-count filter", "raw", "layer", 0, 99, []),
    (106, "env-delay filter", "raw", "layer", 0, 99, []),
    (107, "env-hold filter", "raw", "layer", 0, 99, []),
    (108, "env-mode env3", "raw", "layer", 0, 17, ["adsr", "dahdsr", "cycle", "cycle 8bar", "cycle 4bar", "cycle 2bar", "cycle 1bar", "cycle 1/2", "cycle 1/4.", "cycle 1/4", "cycle 1/4T", "cycle 1/8.", "cycle 1/8", "cycle 1/8T", "cycle 1/16.", "cycle 1/16", "cycle 1/16T", "cycle 1/32"]),
    (109, "env-up env3", "bool", "layer", 0, 1, []),
    (110, "env-tempo env3", "bool", "layer", 0, 1, []),
    (111, "env-curve env3", "raw", "layer", 0, 2, ["analog", "linear", "swell"]),
    (112, "env-count env3", "raw", "layer", 0, 99, []),
    (113, "env-delay env3", "raw", "layer", 0, 99, []),
    (114, "env-hold env3", "raw", "layer", 0, 99, []),
    (115, "env-mode env4", "raw", "layer", 0, 17, ["adsr", "dahdsr", "cycle", "cycle 8bar", "cycle 4bar", "cycle 2bar", "cycle 1bar", "cycle 1/2", "cycle 1/4.", "cycle 1/4", "cycle 1/4T", "cycle 1/8.", "cycle 1/8", "cycle 1/8T", "cycle 1/16.", "cycle 1/16", "cycle 1/16T", "cycle 1/32"]),
    (116, "env-up env4", "bool", "layer", 0, 1, []),
    (117, "env-tempo env4", "bool", "layer", 0, 1, []),
    (118, "env-curve env4", "raw", "layer", 0, 2, ["analog", "linear", "swell"]),
    (119, "env-count env4", "raw", "layer", 0, 99, []),
    (120, "env-delay env4", "raw", "layer", 0, 99, []),
    (121, "env-hold env4", "raw", "layer", 0, 99, []),
    (122, "edit-layer", "raw", "ui", 0, 1, ["1", "2"]),
    (123, "lfo-select", "raw", "ui", 0, 1, ["1", "2"]),
]
// END PARAMS

// pro800 nrpn <name|id> <value> [--layer edit|1|2|both] [--channel N]: a parameter by NRPN (0.10.0): CC 99 the layer
// rule, 98 the id, then 6 (and 38 for a knob's or a macro offset's 14 bits); pro800 nrpn list prints the table
func nrpn() {
    if args.first == "list" {
        let csv = flag("--csv") // for a controller editor's template: one line a parameter
        if csv { print("id,name,kind,scope,min,max,values") }
        for p in paramTable where csv {
            print("\(p.id),\(p.name),\(p.kind),\(p.scope),\(p.min),\(p.max),\(p.values.joined(separator: " "))")
        }
        for p in paramTable where !csv {
            let pad = { (s: String, n: Int) in s + String(repeating: " ", count: max(0, n - s.count)) }
            let id = String(repeating: " ", count: 3 - String(p.id).count) + String(p.id)
            print("\(id)  \(pad(p.name, 24)) \(pad(p.kind, 6)) \(pad(p.scope, 6)) \(p.min)..\(p.max)"
                  + (p.values.isEmpty ? "" : "  " + p.values.joined(separator: " ")))
        }
        return
    }
    let rule = ["edit": 0, "1": 1, "2": 2, "both": 3][option("--layer") ?? "edit"]
    let given = option("--channel") // read after the arguments are checked: nothing goes out for a refused one
    let entry = args.count == 2 ? paramTable.first(where: { args[0] == $0.name || args[0] == String($0.id) }) : nil
    var value: Int? = nil
    if let p = entry {
        value = p.values.firstIndex(of: args[1]) ?? Int(args[1]).flatMap { (p.min...p.max).contains($0) ? $0 : nil }
    }
    guard let r = rule, let p = entry, let v = value else {
        fail("usage: pro800 nrpn <name|id> <value> [--layer edit|1|2|both] [--channel N] (pro800 nrpn list: the names and ranges)")
    }
    if let g = given { args += ["--channel", g] }
    let channel = channelOption(1)
    var messages: [[UInt8]] = [[0xB0 | channel, 99, UInt8(r)], [0xB0 | channel, 98, UInt8(p.id)]]
    if p.kind == "knob" || p.kind == "signed" {
        let v14 = p.kind == "knob" ? v : max(0, min(16383, Int((Double(v) * 8191 / 99).rounded()) + 8192))
        messages += [[0xB0 | channel, 6, UInt8(v14 >> 7)], [0xB0 | channel, 38, UInt8(v14 & 0x7F)]]
    } else {
        messages.append([0xB0 | channel, 6, UInt8(v)])
    }
    let midi = Midi(port: portName)
    for m in messages { midi.send(m) }
    pump(0.05)
    let layers = ["the edit layer", "layer 1", "layer 2", "both layers"]
    print("\(p.name) = \(args[1])" + (["patch", "shared", "ui"].contains(p.scope) ? "" : " (\(layers[r]))"))
}

// The CC map (0.10.0), as pro800.py's cc_map_command: cc-map lists it (65), set maps one CC (43), reset --yes the
// default (42), export / import --yes a JSON file ({"format": "pro8000-cc-map", "version": 1, "map": [{"cc": 74,
// "param": "cutoff", "layer": "edit", "fine": false}]}; import replaces the whole map)
let ccReserved: Set<Int> = Set([0, 1, 6, 32, 38, 64, 96, 97, 98, 99, 100, 101]).union(Set(120...127))
let layerRules = ["edit", "1", "2", "both"]

func readCcMap(_ midi: Midi) -> (ids: [Int], nibbles: [Int]) {
    var ids: [Int] = [], nibbles: [Int] = []
    for q in 0..<4 {
        guard let reply = midi.request([0x65, UInt8(q)], expect: [0x65, UInt8(q)], timeout: 2) else {
            fail("no reply: firmware before 0.10.0?")
        }
        let b = replyData(reply, 2, 64).map(Int.init)
        for i in 0..<32 {
            ids.append(b[2 * i])
            nibbles.append(b[2 * i + 1])
        }
    }
    return (ids, nibbles)
}

func ccMapEntries(_ ids: [Int], _ nibbles: [Int]) -> [[String: Any]] {
    var out: [[String: Any]] = []
    for cc in 0..<128 where ids[cc] != 127 {
        let name = paramTable.first(where: { $0.id == ids[cc] })?.name ?? String(ids[cc])
        out.append(["cc": cc, "param": name, "layer": layerRules[nibbles[cc] & 3], "fine": nibbles[cc] & 4 != 0, "nrpn": ids[cc]])
    }
    return out
}

// A map file's slots (cc: (id, nibble)) and what's wrong with it: nothing is taken if anything is
func ccMapFromFile(_ j: Any) -> (slots: [Int: (Int, Int)], problems: [String]) {
    guard let d = j as? [String: Any], d["format"] as? String == "pro8000-cc-map", d["version"] as? Int == 1,
          let map = d["map"] as? [Any] else {
        return ([:], ["not a CC map file: {\"format\": \"pro8000-cc-map\", \"version\": 1, \"map\": [...]}"])
    }
    var slots: [Int: (Int, Int)] = [:], problems: [String] = []
    for item in map {
        let e = item as? [String: Any] ?? [:]
        // a layer that isn't text, a fine that isn't true or false: refused, as pro800.py and the page refuse them
        let isBool = { (x: Any?) in x.map { CFGetTypeID($0 as CFTypeRef) == CFBooleanGetTypeID() } ?? true }
        guard e["layer"] == nil || e["layer"] is String, isBool(e["fine"]) else {
            problems.append("\(item): layer is edit, 1, 2 or both, and fine true or false")
            continue
        }
        let layer = e["layer"] as? String ?? "edit", fine = e["fine"] as? Bool ?? false
        guard let cc = e["cc"] as? Int, (0...127).contains(cc) else { problems.append("\(item): cc must be 0-127"); continue }
        let p = paramTable.first(where: { $0.name == (e["param"] as? String ?? "") })
        if ccReserved.contains(cc) {
            problems.append("CC \(cc) keeps its own meaning (0 1 6 32 38 64 96-101 120-127)")
        } else if slots[cc] != nil {
            problems.append("CC \(cc) is listed twice")
        } else if p == nil {
            problems.append("CC \(cc): no parameter \(e["param"] ?? "") (pro800 nrpn list)")
        } else if !layerRules.contains(layer) {
            problems.append("CC \(cc): layer must be edit, 1, 2 or both")
        } else if fine && p!.kind != "knob" && p!.kind != "signed" {
            problems.append("CC \(cc): fine is true or false, and only for a knob or a macro offset")
        } else {
            slots[cc] = (p!.id, layerRules.firstIndex(of: layer)! | (fine ? 4 : 0))
        }
    }
    return (slots, problems)
}

func ccMapCommand() {
    let yes = flag("--yes"), fine = flag("--fine"), layer = option("--layer") ?? "edit"
    let words = args // each branch opens the port once its arguments (and a file) have passed their checks
    if words.isEmpty || words == ["list"] {
        let midi = Midi(port: portName)
        let map = readCcMap(midi)
        let entries = ccMapEntries(map.ids, map.nibbles)
        for e in entries {
            let cc = e["cc"] as! Int, l = e["layer"] as! String
            print("CC " + String(repeating: " ", count: 3 - String(cc).count) + "\(cc)  \(e["param"]!)"
                  + (l != "edit" ? " (layer \(l))" : "") + ((e["fine"] as! Bool) ? " fine" : ""))
        }
        if entries.isEmpty { print("no CC is mapped") }
        return
    }
    if words.first == "set" {
        let none = words.count == 3 && words[2] == "none"
        let p = words.count == 3 ? paramTable.first(where: { words[2] == $0.name || words[2] == String($0.id) }) : nil
        guard words.count == 3, let cc = Int(words[1]), (0...127).contains(cc), p != nil || none,
              let rule = layerRules.firstIndex(of: layer), !(fine && (none || (p!.kind != "knob" && p!.kind != "signed"))) else {
            fail("usage: pro800 cc-map set <cc 0-127> <param|none> [--layer edit|1|2|both] [--fine (a knob or a macro offset)]")
        }
        if ccReserved.contains(cc) { fail("CC \(cc) keeps its own meaning (0 1 6 32 38 64 96-101 120-127)") }
        let id = none ? 127 : p!.id, nibble = none ? 0 : rule | (fine ? 4 : 0)
        let midi = Midi(port: portName)
        guard acked(midi, [0x43, UInt8(cc), UInt8(id), UInt8(nibble)]) else { fail("not set: firmware before 0.10.0?") }
        print("CC \(cc): " + (none ? "none" : p!.name + (rule != 0 ? " (layer \(layer))" : "") + (fine ? " fine" : "")))
        return
    }
    if words == ["reset"] {
        guard yes else { fail("usage: pro800 cc-map reset --yes (the default map again; your own is gone)") }
        let midi = Midi(port: portName)
        guard acked(midi, [0x42]) else { fail("not reset: firmware before 0.10.0?") }
        print("the default CC map")
        return
    }
    if words.count == 2 && words[0] == "export" {
        let midi = Midi(port: portName)
        let map = readCcMap(midi)
        let entries = ccMapEntries(map.ids, map.nibbles)
        let doc: [String: Any] = ["format": "pro8000-cc-map", "version": 1, "map": entries]
        guard let data = try? JSONSerialization.data(withJSONObject: doc, options: [.prettyPrinted, .sortedKeys]),
              FileManager.default.createFile(atPath: words[1], contents: data + Data("\n".utf8)) else {
            fail("can't write \(words[1])")
        }
        print("\(entries.count) CCs written to \(words[1])")
        return
    }
    if words.count == 2 && words[0] == "import" {
        guard let data = FileManager.default.contents(atPath: words[1]), let j = try? JSONSerialization.jsonObject(with: data) else {
            fail("can't read \(words[1])")
        }
        let (slots, problems) = ccMapFromFile(j)
        if !problems.isEmpty { fail("refused, nothing changed:\n  " + problems.joined(separator: "\n  ")) }
        guard yes else { fail("usage: pro800 cc-map import <file> --yes (\(slots.count) CCs; it replaces the whole map)") }
        let midi = Midi(port: portName)
        let now = readCcMap(midi)
        var sent = 0
        for cc in 0..<128 where !ccReserved.contains(cc) {
            let want = slots[cc] ?? (127, 0), have = (now.ids[cc], now.ids[cc] != 127 ? now.nibbles[cc] : 0)
            if have != want {
                guard acked(midi, [0x43, UInt8(cc), UInt8(want.0), UInt8(want.1)]) else {
                    fail("CC \(cc) wasn't taken; the map is partly the file's (pro800 cc-map shows it)")
                }
                sent += 1
            }
        }
        print("the map is the file's: \(slots.count) CCs (\(sent) changed)")
        return
    }
    fail("usage: pro800 cc-map [list | set <cc> <param|none> [--layer edit|1|2|both] [--fine] | reset --yes | export <file> | import <file> --yes]")
}

// pro800 bend <0-16383> [--channel N]: pitch bend (8192 = centre)
func bend() {
    let channel = channelOption(1)
    guard args.count == 1, let value = Int(args[0]), (0...16383).contains(value) else {
        fail("usage: pro800 bend <0-16383> [--channel N]  (8192 = centre)")
    }
    let midi = Midi(port: portName)
    midi.send([0xE0 | channel, UInt8(value & 0x7F), UInt8(value >> 7)])
    pump(0.05)
}

// MARK: - Bootloader

func updateMode() {
    guard flag("--yes") else {
        fail("""
        usage: pro800 update-mode --yes
        This erases flash sector 4, and the synth stays in its bootloader until a firmware is flashed. The way back:
        pro800 flash <file.syx> --yes, with our firmware or a stock firmware .syx.
        """)
    }
    let midi = Midi(port: portName)
    midi.send(sysexHeader + [0x03, 0x30, 0xF7])
    print("""
    sent the update-mode command; the PRO-800 restarts into its bootloader and stays there until a firmware is
    flashed: pro800 flash <file.syx> --yes, with our firmware or a stock firmware .syx
    """)
}

let minUpdateBytes = 10000 // a firmware is tens of kB
let updateBlockBytes = 210
let flashWayBack = "until it gets a firmware, and the bootloader takes a fresh header without a power-cycle: close other MIDI " +
    "software and run flash again. Or hold buttons 0 and 7 at power-up. A stock firmware .syx also brings it back."
let flashRecovery = "\nThe synth stays in its bootloader " + flashWayBack
let flashNotStarted = "\nIf the synth still plays, it wasn't in its bootloader and nothing changed. If it is there, it stays there " + flashWayBack
let flashAcceptWait = 7.0, flashConfirmWait = 6.0 // seconds, as tools/web/install.html

// Splits a .syx file into messages and checks it is a PRO-800 update made by PRO800_update_gen.
func updateMessages(_ path: String) -> [[UInt8]] {
    guard let data = FileManager.default.contents(atPath: path) else { fail("can't read \(path)") }
    var messages = [[UInt8]](), current = [UInt8]()
    for b in data {
        if b == 0xF0 {
            guard current.isEmpty else { fail("\(path): F0 inside a message") }
            current = [b]
        } else if current.isEmpty {
            fail("\(path): data outside a SysEx message")
        } else {
            current.append(b)
            if b == 0xF7 { messages.append(current); current = [] } else if b & 0x80 != 0 { fail("\(path): byte \(hex([b])) inside SysEx") }
        }
    }
    guard current.isEmpty else { fail("\(path): last message has no F7") }
    guard let first = messages.first, first.starts(with: sysexHeader + [0x0A]) else {
        fail("\(path): doesn't start with a PRO-800 update header (\(hex(sysexHeader + [0x0A])))")
    }
    guard first.count > 44, String(decoding: first[24..<41], as: UTF8.self) == "BEHRINGER PRO 800" else {
        fail("\(path): the header isn't a PRO-800 update's (no BEHRINGER PRO 800 and version in it)")
    }
    guard messages.dropFirst().allSatisfy({ $0.starts(with: sysexHeader + [0x0B]) }) else {
        fail("\(path): expected only update data messages (0B) after the header")
    }
    guard messages.count >= 2 else { fail("\(path): only a header, no firmware in it") }
    guard data.count >= minUpdateBytes else { fail("\(path): only \(data.count) bytes, too small for a firmware: the file is cut short") }
    // Bytes 10-12 are the firmware's size, 210 bytes to a block, and each block counts itself in bytes 10-11: so in
    // stock 1.4.6 and everything PRO800_update_gen has made here (NOTES).
    let size = Int(first[10]) | Int(first[11]) << 7 | Int(first[12]) << 14
    let blocks = (size + updateBlockBytes - 1) / updateBlockBytes
    guard messages.count - 1 == blocks else {
        fail("\(path): \(messages.count - 1) data blocks where the header's size says \(blocks): the file is cut short")
    }
    for (i, m) in messages.dropFirst().enumerated() where m.count < 13 || Int(m[10]) | Int(m[11]) << 7 != i {
        fail("\(path): the data blocks aren't in order, or one is missing")
    }
    return messages
}

// xx of the bootloader's 01 00 xx, else nil
func bootloaderStatus(_ reply: [UInt8]) -> UInt8? {
    guard reply.starts(with: sysexHeader) else { return nil }
    let body = Array(reply.dropFirst(sysexHeader.count).dropLast())
    return body.count >= 3 && body[0] == 0x01 && body[1] == 0x00 ? body[2] : nil
}

func flash() {
    let rate = Double(option("--rate") ?? "3000") ?? 3000 // bytes/s; the bootloader takes up to 9640
    let eraseWait = Double(option("--erase-wait") ?? "3") ?? 3
    let confirmed = flag("--yes")
    let dryRun = flag("--dry-run")
    _ = flag("--require-ok") // the checks are always on now; old scripts may still pass it
    guard let path = args.first else { fail("usage: pro800 flash <file.syx> --yes [--rate B/s] [--erase-wait S] [--dry-run]") }
    guard rate > 0, rate <= 9000 else { fail("--rate must be 1-9000 bytes/s") }
    guard eraseWait >= 0 else { fail("--erase-wait can't be negative") }

    let messages = updateMessages(path)
    let total = messages.reduce(0) { $0 + $1.count }
    let seconds = Double(total) / rate + eraseWait
    print("\(path): \(messages.count) messages, \(total) bytes, about \(Int(seconds.rounded(.up))) s at \(Int(rate)) B/s")
    if dryRun { return }
    guard confirmed else {
        fail("""
        not sent. The PRO-800 must already be in update mode (hold buttons 0 and 7 at power-up, or run
        `pro800 update-mode --yes`). Add --yes to send. If the update fails, the synth stays in update mode
        and a stock firmware .syx brings it back.
        """)
    }

    let midi = Midi(port: portName)
    _ = midi.takeSysex()
    var accepted = false, finished = false

    // prints what came back; the first error ends it, and only an OK after the last block counts
    func takeReplies(_ place: String, lastBlockSent: Bool) {
        for reply in midi.takeSysex() {
            print("\nreply\(place): \(hex(reply))")
            let status = bootloaderStatus(reply)
            if let status, status != 0 { fail("\nthe bootloader refused the update: 01 00 \(hex([status]))\(place).") }
            if status == 0 && lastBlockSent { finished = true }
            if reply.starts(with: sysexHeader + [0x03, 0x31]) {
                accepted = true
                failNote = flashRecovery // only this says it's in the bootloader: a running firmware ignores or refuses a header
            }
        }
    }

    failNote = flashNotStarted // whatever stops it from here on, a dead port included
    for (i, m) in messages.enumerated() {
        midi.send(m)
        // the header comes first; give the bootloader time to erase the application flash
        Thread.sleep(forTimeInterval: Double(m.count) / rate + (i == 0 ? eraseWait : 0))
        takeReplies(" after message \(i + 1)", lastBlockSent: i == messages.count - 1)
        if i == 0 {
            let acceptBy = Date().addingTimeInterval(flashAcceptWait)
            while !accepted && Date() < acceptBy {
                Thread.sleep(forTimeInterval: 0.05)
                takeReplies(" after message 1", lastBlockSent: false)
            }
            guard accepted else {
                fail("\nthe bootloader did not accept the header; nothing was written. (Is the synth in its bootloader? " +
                     "pro800 update-mode --yes puts it there.)")
            }
        }
        print("\rsent \(i + 1)/\(messages.count)", terminator: "")
        fflush(stdout)
    }
    let confirmBy = Date().addingTimeInterval(flashConfirmWait)
    while !finished && Date() < confirmBy {
        Thread.sleep(forTimeInterval: 0.05)
        takeReplies("", lastBlockSent: true)
    }
    guard finished else { fail("\nthe bootloader did not confirm the update: no 01 00 00 after the last block.") }
    failNote = ""
    print("\ndone. If the synth doesn't restart by itself, power-cycle it.")
}

// The synth on USB: 1397:125F running a firmware, 1397:1260 in the bootloader. The bootloader answers the version
// request too (with the version of the last update), so only this tells the two apart.
let usbFirmware = 0x125F, usbBootloader = 0x1260

func usbDevicePresent(product: Int) -> Bool {
    guard let matching = IOServiceMatching("IOUSBHostDevice") as NSMutableDictionary? else { return false }
    matching["idVendor"] = 0x1397
    matching["idProduct"] = product
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(0, matching, &iterator) == KERN_SUCCESS else { return false }
    defer { IOObjectRelease(iterator) }
    let device = IOIteratorNext(iterator)
    if device != 0 { IOObjectRelease(device) }
    return device != 0
}

// Waits up to `seconds` for a condition, letting CoreMIDI run.
func waitFor(_ seconds: Double, _ condition: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while !condition() {
        if Date() > end { return false }
        pump(0.25)
    }
    return true
}

// Waits while letting CoreMIDI process its notifications: without the run loop, a process that keeps running across
// a re-enumeration keeps sending to the old, dead endpoint.
func pump(_ seconds: Double) {
    RunLoop.main.run(until: Date().addingTimeInterval(seconds))
}

// How long the bootloader's port has to stay before install flashes, in seconds. A device can drop the port and set it up
// again right after it appears. And a web page left open looks at a port that comes back, which would spoil a flash under
// way: the editor sends its two messages 3 s after the port's last change, an idle installer tab starts 3.5 s after it and
// sends its last, with no answers, about 3.2 s later. So this waits for all of that, with a margin for a browser that hears
// of the port late.
let portSteady = 8.0

// update-mode, flash, then wait until the new firmware answers the version request
func install() {
    guard flag("--yes") else { fail("usage: pro800 install <file.syx> --yes (switches to update mode, flashes, waits)") }
    guard let path = args.first else { fail("usage: pro800 install <file.syx> --yes") }
    let messages = updateMessages(path) // check the file before touching the synth
    let expected = Array(messages[0][42...44]) // the version PRO800_update_gen packed into the header
    let expectedText = expected.map(String.init).joined(separator: ".")

    // an open client keeps this process's list of ports current while the synth re-enumerates
    var watcher = MIDIClientRef()
    MIDIClientCreateWithBlock("pro800 install" as CFString, &watcher) { _ in }
    defer { MIDIClientDispose(watcher) }

    if usbDevicePresent(product: usbBootloader) {
        print("already in the bootloader")
    } else {
        guard usbDevicePresent(product: usbFirmware) else { fail("no PRO-800 on USB") }
        print("update mode requested; waiting for the bootloader")
        var entered = false
        for _ in 0..<3 where !entered { // the stock firmware sometimes misses a SysEx message
            Midi(existing: portName)?.send(sysexHeader + [0x03, 0x30, 0xF7])
            entered = waitFor(6) { usbDevicePresent(product: usbBootloader) }
        }
        guard entered else {
            fail("the synth didn't enter the bootloader, so nothing was flashed. Switch it off, hold buttons 0 and 7, switch it on, and run this again.")
        }
    }
    // macOS can drop the port and set it up again right after the device appears: wait until it stays
    var steady: Date?
    let portReady = waitFor(20) {
        guard Midi.endpoints(portName) != nil else { steady = nil; return false }
        if steady == nil { steady = Date() }
        return Date().timeIntervalSince(steady!) >= portSteady
    }
    guard portReady else {
        fail("the synth is in its bootloader, but its MIDI port didn't appear, so nothing was flashed. " +
             "Restart the MIDI service or replug the USB cable, then run: pro800 flash \(path) --yes")
    }
    args = [path, "--yes"]
    flash() // says why and exits if the bootloader doesn't confirm
    // a first boot after an update also autotunes (about 30 s) before it answers
    print("waiting for the new firmware (up to about 30 s if it has to tune first)", terminator: "")
    for _ in 0..<75 {
        pump(1)
        print(".", terminator: ""); fflush(stdout)
        guard usbDevicePresent(product: usbFirmware), let midi = Midi(existing: portName),
              midi.request([0x08, 0x00], expect: [0x09, 0x00], timeout: 1) != nil else { continue }
        // macOS sets the port up once more shortly after it first appears: answer again after a pause
        pump(3)
        guard let reply = Midi(existing: portName)?.request([0x08, 0x00], expect: [0x09, 0x00], timeout: 2) else { continue }
        let running = Array(reply.dropFirst(sysexHeader.count + 2).dropLast())
        let runningText = running.map(String.init).joined(separator: ".")
        guard running == expected else { fail("\nthe synth runs firmware \(runningText), not the \(expectedText) in \(path)") }
        print("\nrunning firmware \(runningText)")
        return
    }
    fail(usbDevicePresent(product: usbBootloader)
        ? "\nthe synth is still in the bootloader. Switch it off and on, and run this again if it stays on the display's boot screen."
        : "\nthe firmware didn't answer within 75 s")
}

// MARK: - Main

let command = args.isEmpty ? "help" : args.removeFirst()
switch command {
case "ports": ports()
case "version": version()
case "listen": listen()
case "backup": backup()
case "play": play()
case "record": record()
case "direct": direct()
case "cv": cv()
case "gate": gate()
case "measure": measure()
case "tune": tune()
case "tuning": tuning()
case "check": check()
case "dac-test": dacTest()
case "sh-waits": shWaits()
case "dac-heal": dacHeal()
case "panel": panel()
case "state": state()
case "set": setSetting()
case "settings": settings()
case "params": params()
case "param": param()
case "factory": factory()
case "seq": args.first == "set" ? seqSet() : args.first == "step" ? seqStep() : showSequence()
case "layer": layer()
case "eeprom": eeprom()
case "route": route()
case "routes": routes()
case "route-both": routeBoth()
case "route-move": routeMove()
case "route-via": routeVia()
case "chord": chord()
case "nrpn": nrpn()
case "cc-map": ccMapCommand()
case "timing": timing()
case "engine": engine()
case "sysex": sysexPipe()
case "cc": cc()
case "bend": bend()
case "eeprom-write": eepromWrite()
case "format": formatPatches()
case "patch": patchCommand()
case "patches": patches()
case "clock": clockOut()
case "leds": leds()
case "update-mode": updateMode()
case "flash": flash()
case "install": install()
case "fault": fault()
case "fault-test": faultTest()
default:
    print(helpText)
    if command != "help" && command != "-h" && command != "--help" { exit(1) }
}

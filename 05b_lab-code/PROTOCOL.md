# KestrelSAT link protocol

This is how KestrelSAT and the KestrelSAT Ground Control Station (GCS) talk to each other.
The same text goes over the USB cable (Direct Connection) and over the XBee radios (Remote
Connection), so firmware that works on one works on the other.

**Status:** draft for GCS v4.0. Labs 3, 4, 6 and 7 use this format. Commands `5` and `6` (file
download) are not built yet. Lab 5 uses the camera's own format over USB.

## 1. Lines

Everything is plain text, one message per line, each ending in a newline. There are two kinds.

**Ordinary text**, such as `[INFO] File created`, is for people. The GCS shows it and does
nothing else with it.

**Data lines** start with `$`, and the GCS checks, counts and plots them:

```
$TP,42,I_mA:12.31,V:3.712*44
```

| Part | In the example | Meaning |
| --- | --- | --- |
| `$` | `$` | Start of a data line |
| Type | `TP` | What kind of line this is (section 2) |
| Sequence number | `42` | Goes up by 1 for every `$` line sent, whatever its type |
| Fields | `I_mA:12.31,V:3.712` | Any number of `name:value` pairs, separated by commas |
| `*` and checksum | `*44` | Lets the receiver detect a damaged line |

Rules:

- **Sequence number.** Starts at 0 when KestrelSAT starts. After 65535 it goes back to 0. A
  gap in the numbers means lines were lost.
- **Checksum.** Exclusive-OR (XOR) of every character between `$` and `*`, written as two
  hexadecimal digits. GPS receivers use the same one.
- **Field names** use letters, digits and underscores. Put the unit in the name: `I_mA`,
  `bat_V`, `t_ms`.
- **Values** may not contain `,` `:` `*` or `$`.
- **Length.** Keep a line to 100 characters or fewer, including the newline, so that it fits
  in one radio packet. Send the whole line at once, so the XBee does not split it.

## 2. Line types

| Type | Sent when | Fields |
| --- | --- | --- |
| `HB` | Heartbeat: every 1 s while no test is running | `up_s` (seconds since start), and others as needed, such as `bat_V` |
| `ACK` | A command was received and accepted | `cmd`, and `arg` (its first argument) if it had one |
| `ERR` | A command was received but refused | `cmd`, `msg` |
| `ST` | Reply to the status command | `up_s`, and others as needed, such as `bat_V` |
| `TP` | One test point of a lab test. **These are what the GCS plots** | Chosen by the test |
| `LT` | One packet of a link-test burst | `tp`, `k`, `n`, `pad` |
| `FI`, `FS`, `FD`, `FE` | SD card file list and download | To be defined when that feature is built |

In a link-test burst, `tp` is the test point, `k` is the packet's number within the burst
(1 to `n`), and `pad` is filler that brings the line to a set length.

## 3. Commands

The ground sends a command as a number, with any arguments after commas, then a newline:

```
40,3
```

Shared commands have the same number in every lab. Each lab's own tests start with the lab
number, so commands never clash when you combine labs for the capstone.

| Command | Action | Labs |
| --- | --- | --- |
| `0` | Stop: end the running test and stop the wheel | All |
| `1` | Show the menu | All |
| `2` | Status | All |
| `3` | Toggle the LED | All |
| `4` | List files on the SD card | All |
| `5,<file>` | Download a file | All |
| `6,<file>,<offset>,<length>` | Resend part of a file (sent by the GCS, not by you) | All |
| `30` | EPS test | 3 |
| `40,<test point>` | Link-test burst: 100 packets at 20 per second. `40,<test point>,<packets>,<length>` changes the number and length of the packets | 4 and later |
| `60` | Attitude determination test | 6, 7 |
| `70`, `71` | Reaction wheel tests A and B | 7 |
| `72,<percent>` | Set the wheel throttle | 7 |
| `73` | Stream the wheel speed | 7 |

KestrelSAT answers every command with an `ACK` or `ERR` line right away. If neither arrives
within 2 seconds, the GCS says that the command may not have reached KestrelSAT and offers to
send it again.

## 4. Radios

| Setting | KestrelSAT XBee | Ground XBee |
| --- | --- | --- |
| Profile to load in XCTU | `KestrelSAT_sat_profile_2014.xpro` | `KestrelSAT_ground_profile_2014.xpro` |
| Mode (`AP`) | 0, transparent | 1, API |
| Serial speed (`BD`) | 115200 | 115200 |
| PAN ID (`ID`) and channel (`CH`) | Your team's values | The same values |

In **transparent mode**, the XBee sends out whatever text it is given. KestrelSAT's code only
has to print text to it.

In **API mode**, the ground XBee wraps each packet in a frame that also carries the signal
strength (RSSI). The GCS adds and removes these frames, so you never see them.

Packets are broadcast, which means the radios do not retry them. A lost packet stays lost,
and shows up as a gap in the sequence numbers.

## 5. Adding your own data (capstone)

Add a `name:value` field to a `TP` line, or send a new `TP` line of your own. The GCS picks up
new names by itself, with no changes on the ground side. For a new command, choose a number
of 80 or higher, so it stays clear of the lab commands.

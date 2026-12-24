/*---------------------------------------------------------------------------------------------*/
// KestrelSAT link: talking to the ground station.
//
// Everything sent with these functions goes to BOTH the USB cable and the XBee radio, and
// commands are accepted from both. You should not need to change this file or link.cpp.
// The format of the lines is described in PROTOCOL.md.
/*---------------------------------------------------------------------------------------------*/
#pragma once
#include <Arduino.h>

// Start the USB and XBee serial ports. Call once, at the top of setup().
void linkBegin();

// Send ordinary text for a person to read. Example: say("[INFO] Test started");
void say(const String &text);

/*---------------------------------------------------------------------------------------------*/
// Sending data. Example:
//     tlm.start("TP");              // TP = test point. The ground station plots these.
//     tlm.add("t_ms", millis());
//     tlm.add("V", voltage, 3);     // 3 = number of decimal places
//     tlm.send();
// This sends one numbered line with a checksum, such as  $TP,42,t_ms:1500,V:3.712*0C
// Keep a line to 100 characters or fewer so that it fits in one radio packet.
/*---------------------------------------------------------------------------------------------*/
class Telemetry {
public:
  void start(const char *type);
  void add(const char *name, const String &text);
  void add(const char *name, long value)          { add(name, String(value)); }
  void add(const char *name, int value)           { add(name, String(value)); }
  void add(const char *name, unsigned long value) { add(name, String(value)); }
  void add(const char *name, unsigned int value)  { add(name, String(value)); }
  void add(const char *name, float value, int decimals = 2) { add(name, String(value, decimals)); }
  void add(const char *name, double value, int decimals = 2) { add(name, String(value, decimals)); }
  void padTo(int length);            // add filler so the whole line has this many characters
  void send();

private:
  String type;                       // such as "TP"
  String fields;                     // such as ",t_ms:1500,V:3.712"
  String body() const;               // type, sequence number and fields
  static uint16_t sequence;          // goes up by 1 per line, and from 65535 back to 0
};
extern Telemetry tlm;

// True once every second. Used to send the heartbeat line.
bool heartbeatDue();

/*---------------------------------------------------------------------------------------------*/
// Receiving commands. A command is a number, sometimes with arguments: "40,3"
/*---------------------------------------------------------------------------------------------*/
struct Command {
  int number;                        // 40 in the example
  String args;                       // "3" in the example

  // One argument as a whole number. The first is argument 0.
  // If it was not sent, this returns ifMissing.
  long arg(int index, long ifMissing) const;
};

bool readCommand(Command &command);  // true if a new command has arrived
void acknowledge(const Command &command);                  // reply "got it"
void refuse(const Command &command, const char *reason);   // reply "no, because..."

// Call this inside a test's loop. It returns true if command 0 (stop) has arrived.
// Any other command is refused until the test ends.
bool stopRequested();

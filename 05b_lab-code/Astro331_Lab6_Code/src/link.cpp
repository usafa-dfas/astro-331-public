// KestrelSAT link: see link.h for how to use these functions, and PROTOCOL.md for the format.
#include "link.h"
#include "kestrelsat_pins.h"

Telemetry tlm;

static const unsigned long XBEE_BAUD = 115200;        // set by both XCTU profiles (BD = 7)
static const unsigned long XBEE_GAP_MS = 10;          // quiet time between messages
static const unsigned long HEARTBEAT_MS = 1000;
static const unsigned int  MAX_COMMAND_LENGTH = 80;

/*---------------------------------------------------------------------------------------------*/
// Sending:
/*---------------------------------------------------------------------------------------------*/

void linkBegin() {
  Serial.begin(115200);
#if defined(ESP32)
  XBEE_SERIAL.begin(XBEE_BAUD, SERIAL_8N1, XBEE_RX_PIN, XBEE_TX_PIN);
#else
  XBEE_SERIAL.begin(XBEE_BAUD);
#endif
  // Give the serial monitor up to 3 s to open. After that, carry on without it, so that
  // KestrelSAT also starts on battery power with no USB cable.
  while (!Serial && millis() < 3000) delay(10);
}

void say(const String &text) {
  static unsigned long lastSent = 0;
  // The XBee sends a packet when its input goes quiet. This gap puts each message in its own
  // packet, so losing one packet loses only one message.
  while (millis() - lastSent < XBEE_GAP_MS) delay(1);
  Serial.println(text);
  XBEE_SERIAL.print(text + "\n");
  XBEE_SERIAL.flush();                                // wait until it has all gone out
  lastSent = millis();
}

uint16_t Telemetry::sequence = 0;                     // one count shared by every line sent

void Telemetry::start(const char *newType) {
  type = newType;
  fields = "";
}

void Telemetry::add(const char *name, const String &text) {
  fields += "," + String(name) + ":" + text;
}

String Telemetry::body() const {
  return type + "," + String(sequence) + fields;
}

void Telemetry::padTo(int length) {
  fields += ",pad:";
  int others = 5;                                     // $, *, two checksum digits, newline
  while ((int)body().length() + others < length) fields += "x";
}

void Telemetry::send() {
  String text = body();
  uint8_t checksum = 0;
  for (unsigned int i = 0; i < text.length(); i++) checksum ^= (uint8_t)text[i];
  char ending[4];
  snprintf(ending, sizeof(ending), "*%02X", checksum);  // two hexadecimal digits
  sequence++;
  say("$" + text + ending);
}

bool heartbeatDue() {
  static unsigned long last = 0;
  if (millis() - last < HEARTBEAT_MS) return false;
  last = millis();
  return true;
}

/*---------------------------------------------------------------------------------------------*/
// Receiving:
/*---------------------------------------------------------------------------------------------*/

// Collect characters from one port. Returns true when a whole line has arrived.
static bool readLine(Stream &port, String &partial, String &line) {
  while (port.available()) {
    char c = port.read();
    if (c == '\n') {
      line = partial;
      partial = "";
      line.trim();
      if (line.length() > 0) return true;
    } else if (partial.length() < MAX_COMMAND_LENGTH) {
      partial += c;
    }
  }
  return false;
}

bool readCommand(Command &command) {
  static String fromUSB, fromXBee;                    // lines that are still arriving
  String line;
  if (!readLine(Serial, fromUSB, line) && !readLine(XBEE_SERIAL, fromXBee, line)) return false;

  int comma = line.indexOf(',');
  String number = (comma < 0) ? line : line.substring(0, comma);
  command.args = (comma < 0) ? String("") : line.substring(comma + 1);
  // toInt() turns ordinary words into 0, which would mean "stop", so check for a digit first.
  command.number = isDigit(number[0]) ? number.toInt() : -1;
  return true;
}

long Command::arg(int index, long ifMissing) const {
  int from = 0;
  for (int i = 0; i < index; i++) {                   // step over the earlier arguments
    from = args.indexOf(',', from) + 1;
    if (from == 0) return ifMissing;
  }
  int to = args.indexOf(',', from);
  String text = (to < 0) ? args.substring(from) : args.substring(from, to);
  return text.length() > 0 ? text.toInt() : ifMissing;
}

// Replies use their own Telemetry object, so they cannot disturb a line that the lab code is
// in the middle of building with tlm.
static Telemetry reply;

void acknowledge(const Command &command) {
  reply.start("ACK");
  reply.add("cmd", command.number);
  if (command.args.length() > 0) reply.add("arg", command.arg(0, 0));
  reply.send();
}

void refuse(const Command &command, const char *reason) {
  reply.start("ERR");
  reply.add("cmd", command.number);
  reply.add("msg", String(reason));
  reply.send();
}

bool stopRequested() {
  Command command;
  if (!readCommand(command)) return false;
  if (command.number == 0) {
    acknowledge(command);
    return true;
  }
  refuse(command, "busy - send 0 to stop");
  return false;
}

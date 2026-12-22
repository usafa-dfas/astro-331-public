/* Astro331_Lab4_Code
* ===========================================================
* Created by: Lt Col Wyatt Harris, Spring 2026
* Updated for Spring 2027: RP2040 Adalogger, numbered data lines, link-test burst
* Description: Use this code IAW Astro 331 Lab 4 instructions.
* Project: Communication Subsystem Lab
*
* How it works:
*   - Once a second KestrelSAT sends a heartbeat, so the ground knows it is alive.
*   - The ground sends a command, which is a number such as 1 or 40,3.
*   - KestrelSAT replies that it got the command, then does it.
*   Everything goes over both the USB cable and the XBee radio.
*
* Files:
*   src/main.cpp       this file: the menu and the link test
*   include/link.h     how to send data and read commands (you only need to read this one)
*   PROTOCOL.md        the format of the messages (in the 05b_lab-code folder)
* =========================================================== */

/*---------------------------------------------------------------------------------------------*/
// Library includes:
/*---------------------------------------------------------------------------------------------*/
#include <Arduino.h>          // Main Arduino library
#include "link.h"             // Talk to the ground station: say(), tlm, readCommand()
#include "status_led.h"       // RGB status LED: setStatusColor()

/*---------------------------------------------------------------------------------------------*/
// Link-test settings:
/*---------------------------------------------------------------------------------------------*/
const int PACKETS_PER_BURST = 100;
const int PACKET_LENGTH = 70;               // characters in each packet
const unsigned long PACKET_INTERVAL = 50;   // time between packets (ms): 50 ms = 20 per second

/*---------------------------------------------------------------------------------------------*/
// Function Prototypes (see definitions after loop()):
/*---------------------------------------------------------------------------------------------*/
void sendHeartbeat();
void doCommand(const Command &command);
void showMenu();
void sendStatus();
void runLinkTest(long testPoint, long packets, long length);

/////////////////////////////////////////////////////////////////////////////////////////////////
// SETUP:
/////////////////////////////////////////////////////////////////////////////////////////////////
void setup() {
  linkBegin();                      // Start the USB and XBee links
  pinMode(LED_BUILTIN, OUTPUT);
  setStatusColor(0, 40, 0);         // green = ready
  say("[INFO] KestrelSAT online. Send 1 for the menu.");
}

/////////////////////////////////////////////////////////////////////////////////////////////////
// MAIN LOOP:
/////////////////////////////////////////////////////////////////////////////////////////////////
void loop() {
  if (heartbeatDue()) sendHeartbeat();

  Command command;
  if (readCommand(command)) doCommand(command);
}

/////////////////////////////////////////////////////////////////////////////////////////////////
// FUNCTION DEFINITIONS:
/////////////////////////////////////////////////////////////////////////////////////////////////

// Tell the ground station that KestrelSAT is alive, and for how long it has been on.
void sendHeartbeat() {
  tlm.start("HB");
  tlm.add("up_s", millis() / 1000);
  tlm.send();
}

// Do what the ground station asked for.
void doCommand(const Command &command) {
  switch (command.number) {
    case 0:                         // Stop. Nothing is running here, so just reply.
      acknowledge(command);
      break;

    case 1:
      acknowledge(command);
      showMenu();
      break;

    case 2:
      acknowledge(command);
      sendStatus();
      break;

    case 3:
      acknowledge(command);
      digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
      say(digitalRead(LED_BUILTIN) ? "[INFO] LED on" : "[INFO] LED off");
      break;

    case 40:                        // 40,<test point>,<packets>,<length>  (last two optional)
      acknowledge(command);
      runLinkTest(command.arg(0, 0),
                  command.arg(1, PACKETS_PER_BURST),
                  command.arg(2, PACKET_LENGTH));
      break;

    default:
      refuse(command, "unknown command - send 1 for the menu");
  }
}

void showMenu() {
  say("[MENU] Send a number:");
  say("  0  Stop the running test");
  say("  1  Show this menu");
  say("  2  Status");
  say("  3  Toggle the LED");
  say("  40,<test point>  Link test: send a burst of 100 packets");
}

void sendStatus() {
  tlm.start("ST");
  tlm.add("up_s", millis() / 1000);
  tlm.send();
}

/**
 * @brief Send a burst of numbered packets so the ground station can measure the link.
 *
 * The ground station records the signal strength (RSSI) of each packet that arrives. Each
 * packet carries its own number k, so the ground station can also tell which ones were lost.
 *
 * @param testPoint  Number the ground station gave this measurement
 * @param packets    How many packets to send
 * @param length     Characters in each packet
 */
void runLinkTest(long testPoint, long packets, long length) {
  packets = constrain(packets, 1, 1000);
  length = constrain(length, 50, 100);         // 100 is the most that fits in one radio packet
  setStatusColor(0, 0, 40);                    // blue = test running

  unsigned long nextSend = millis();
  for (long k = 1; k <= packets; k++) {
    while (millis() < nextSend) delay(1);      // wait for this packet's turn
    nextSend += PACKET_INTERVAL;
    if (stopRequested()) break;                // command 0 ends the test early

    tlm.start("LT");
    tlm.add("tp", testPoint);
    tlm.add("k", k);
    tlm.add("n", packets);
    tlm.padTo(length);                         // filler, so every packet is the same size
    tlm.send();
  }
  setStatusColor(0, 40, 0);                    // green = ready
}

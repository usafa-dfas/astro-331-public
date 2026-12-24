/*---------------------------------------------------------------------------------------------*/
// Data files on the microSD card. You should not need to change this file or sd_files.cpp.
//
// Example:
//     openDataFile("Lab3", "time (ms),current (mA),voltage (V)");   // makes Lab3_data001.csv
//     writeDataRow("1500,12.31,3.712");
//     closeDataFile();
/*---------------------------------------------------------------------------------------------*/
#pragma once
#include <Arduino.h>

bool startSDCard();       // true if a card is in the slot and working

// Make a new, numbered .csv file whose first row is header. Returns false if it could not.
bool openDataFile(const char *name, const char *header);

void writeDataRow(const String &row);   // add one row to the file
void closeDataFile();                   // finish the file and say its name

void listFiles();                       // send the name and size of every file on the card

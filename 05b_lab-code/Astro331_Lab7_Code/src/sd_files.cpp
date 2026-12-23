// Data files on the microSD card: see sd_files.h for how to use these functions.
#include "sd_files.h"
#include <SPI.h>
#include <SdFat.h>
#include "kestrelsat_pins.h"
#include "link.h"

static SdFat sd;                        // the card
static FsFile dataFile;                 // the file that is open now
static char fileName[40];
static bool cardReady = false;

bool startSDCard() {
#if defined(ARDUINO_ARCH_RP2040)
  // The Adalogger's card slot has its own SPI bus, called SPI1.
  cardReady = sd.begin(SdSpiConfig(SD_CS_PIN, DEDICATED_SPI, SD_SCK_MHZ(16), &SPI1));
#else
  cardReady = sd.begin(SdSpiConfig(SD_CS_PIN, SHARED_SPI, SD_SCK_MHZ(25)));
#endif
  say(cardReady ? "[INFO] SD card ready." : "[ERROR] SD card not found. Is a card inserted?");
  return cardReady;
}

bool openDataFile(const char *name, const char *header) {
  // Start the card again every time, in case it was taken out and put back.
  if (!startSDCard()) return false;

  // Use the first number that is not taken yet: 001, 002, 003, ...
  int number = 1;
  do {
    snprintf(fileName, sizeof(fileName), "%s_data%03d.csv", name, number);
    number++;
  } while (sd.exists(fileName) && number <= 999);

  dataFile = sd.open(fileName, O_WRONLY | O_CREAT | O_EXCL);   // EXCL: never overwrite a file
  if (!dataFile) {
    say("[ERROR] Could not create a file on the SD card.");
    return false;
  }
  dataFile.println(header);
  dataFile.flush();
  say(String("[INFO] Saving data to ") + fileName);
  return true;
}

void writeDataRow(const String &row) {
  static unsigned long lastFlush = 0;
  dataFile.println(row);
  // flush() makes sure the data is really on the card. Once a second is enough: if the power
  // fails, at most the last second is lost.
  if (millis() - lastFlush >= 1000) {
    lastFlush = millis();
    dataFile.flush();
  }
}

void closeDataFile() {
  // A write error (card full or pulled out) is remembered by the file until now.
  bool saved = !dataFile.getWriteError();
  if (!dataFile.close()) saved = false;
  say(String(saved ? "[INFO] Data saved in " : "[ERROR] Some data was NOT saved in ") + fileName);
}

void listFiles() {
  if (!startSDCard()) return;
  FsFile folder = sd.open("/");
  FsFile file;
  int count = 0;
  while (file.openNext(&folder, O_RDONLY)) {
    if (!file.isDirectory()) {
      char name[60];
      file.getName(name, sizeof(name));
      say(String("  ") + name + "  " + String((unsigned long)file.fileSize()) + " bytes");
      count++;
    }
    file.close();
  }
  folder.close();
  say("[INFO] " + String(count) + " files on the SD card.");
}

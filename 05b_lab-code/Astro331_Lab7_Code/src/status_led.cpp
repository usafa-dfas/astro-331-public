// The two boards drive their RGB LED in different ways. This file hides the difference.
#include "status_led.h"

#if defined(ARDUINO_ARCH_RP2040)
#include <Adafruit_NeoPixel.h>
static Adafruit_NeoPixel pixel(1, PIN_NEOPIXEL, NEO_GRB + NEO_KHZ800);
#endif

void setStatusColor(uint8_t red, uint8_t green, uint8_t blue) {
#if defined(ARDUINO_ARCH_RP2040)
  pixel.begin();
  pixel.setPixelColor(0, pixel.Color(red, green, blue));
  pixel.show();
#else
  neopixelWrite(RGB_BUILTIN, red, green, blue);
#endif
}

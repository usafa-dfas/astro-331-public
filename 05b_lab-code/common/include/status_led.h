#pragma once
#include <Arduino.h>

// Set the board's RGB status LED. Each color goes from 0 (off) to 255 (full brightness).
// Example: setStatusColor(0, 40, 0);   // dim green
void setStatusColor(uint8_t red, uint8_t green, uint8_t blue);

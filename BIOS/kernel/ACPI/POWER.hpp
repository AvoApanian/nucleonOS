#pragma once

#include "../types.hpp"
#include "FADT.hpp"

bool acpiFindS5(const uint8_t* aml, uint32_t length, uint8_t* typeA, uint8_t* typeB);
void acpiPowerInit(const FADT* fadt, const ACPISDTHeader* dsdt);
void acpiShutdown();

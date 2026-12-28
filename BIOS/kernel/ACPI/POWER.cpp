#include "POWER.hpp"
#include "../../driver/vga/vga.hpp"

#define PM1_SCI_EN   0x0001
#define PM1_SLP_EN   0x2000
#define PM1_SLP_MASK 0x1C00

static const FADT* powerFadt = nullptr;
static uint8_t slpTypA = 0;
static uint8_t slpTypB = 0;

static inline uint16_t inw(uint16_t port)
{
    uint16_t value;
    asm volatile("inw %1, %0" : "=a"(value) : "Nd"(port));
    return value;
}

static inline void outw(uint16_t port, uint16_t value)
{
    asm volatile("outw %0, %1" : : "a"(value), "Nd"(port));
}

static inline void outb(uint16_t port, uint8_t value)
{
    asm volatile("outb %0, %1" : : "a"(value), "Nd"(port));
}

// Un entier AML dans le package : Zero, One ou BytePrefix + octet
static bool readSmallInteger(const uint8_t* aml, uint32_t length, uint32_t* pos, uint8_t* value)
{
    if(*pos >= length)
        return false;

    uint8_t op = aml[(*pos)++];

    if(op <= 0x01)
    {
        *value = op;
        return true;
    }

    if(op != 0x0A || *pos >= length)
        return false;

    *value = aml[(*pos)++];
    return true;
}

// Cherche Name(_S5_, Package(){ SLP_TYPa, SLP_TYPb, ... })
bool acpiFindS5(const uint8_t* aml, uint32_t length, uint8_t* typeA, uint8_t* typeB)
{
    for(uint32_t i = 1; i + 6 < length; i++)
    {
        if(aml[i] != '_' || aml[i + 1] != 'S' || aml[i + 2] != '5' || aml[i + 3] != '_')
            continue;

        bool named = aml[i - 1] == 0x08 ||
                     (i >= 2 && aml[i - 2] == 0x08 && aml[i - 1] == '\\');

        if(!named || aml[i + 4] != 0x12)
            continue;

        // saute PkgLength (1 à 4 octets) puis NumElements
        uint32_t pos = i + 5;
        pos += 1 + (aml[pos] >> 6) + 1;

        uint8_t a = 0;
        uint8_t b = 0;

        if(!readSmallInteger(aml, length, &pos, &a) ||
           !readSmallInteger(aml, length, &pos, &b))
            continue;

        *typeA = a;
        *typeB = b;
        return true;
    }

    return false;
}

void acpiPowerInit(const FADT* fadt, const ACPISDTHeader* dsdt)
{
    const uint8_t* aml = (const uint8_t*)dsdt + sizeof(ACPISDTHeader);

    if(!acpiFindS5(aml, dsdt->length - sizeof(ACPISDTHeader), &slpTypA, &slpTypB))
    {
        vga("POWER: _S5_ NOT FOUND", 0x04, 1);
        return;
    }

    powerFadt = fadt;
    vga("POWER: S5 READY - PRESS P TO SHUTDOWN", 0x0A, 1);
}

void acpiShutdown()
{
    if(powerFadt == nullptr || powerFadt->pm1aControlBlock == 0)
    {
        vga("POWER: SHUTDOWN NOT AVAILABLE", 0x04, 1);
        return;
    }

    uint16_t pm1a = (uint16_t)powerFadt->pm1aControlBlock;
    uint16_t pm1b = (uint16_t)powerFadt->pm1bControlBlock;

    // Passe en mode ACPI si le BIOS ne l'a pas fait
    if(!(inw(pm1a) & PM1_SCI_EN) &&
       powerFadt->smiCommandPort != 0 && powerFadt->acpiEnable != 0)
    {
        outb((uint16_t)powerFadt->smiCommandPort, powerFadt->acpiEnable);

        for(uint32_t i = 0; i < 1000000 && !(inw(pm1a) & PM1_SCI_EN); i++)
        {
        }
    }

    outw(pm1a, (inw(pm1a) & ~PM1_SLP_MASK) | (slpTypA << 10) | PM1_SLP_EN);

    if(pm1b != 0)
        outw(pm1b, (inw(pm1b) & ~PM1_SLP_MASK) | (slpTypB << 10) | PM1_SLP_EN);
}

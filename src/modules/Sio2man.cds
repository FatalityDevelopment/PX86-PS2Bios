/*******************************************************************************
 SIO2MAN - the serial port of controllers and memory cards (library sio2man)

 The functions are in Sio2.cds.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "sio2man"


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $326f6973                       // "sio2man"
    hexcode $006e616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :SetControl                     // 4
    hexcode :GetControl                     // 5
    hexcode :GetStat6c                      // 6
    hexcode :SetPortControl1                // 7
    hexcode :GetPortControl1                // 8
    hexcode :SetPortControl2                // 9
    hexcode :GetPortControl2                // 10
    hexcode :GetStat70                      // 11
    hexcode :SetQueue                       // 12
    hexcode :GetQueue                       // 13
    hexcode :GetStat74                      // 14
    hexcode :SetReg78                       // 15
    hexcode :GetReg78                       // 16
    hexcode :SetReg7c                       // 17
    hexcode :GetReg7c                       // 18
    hexcode :DataOut                        // 19
    hexcode :DataIn                         // 20
    hexcode :SetInterrupt                   // 21
    hexcode :GetInterrupt                   // 22
    hexcode :TakePort                       // 23 for controllers
    hexcode :TakePort                       // 24 for memory cards
    hexcode :Transfer                       // 25
    hexcode :Nothing                        // 26 gives the port back; Transfer did already
    hexcode 0

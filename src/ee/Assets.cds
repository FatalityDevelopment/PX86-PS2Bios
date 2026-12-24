/*******************************************************************************
 Browser - the embedded assets

 Textures are GS pixels. The others are packs of pictures: a table of (offset, quadwords),
 then the GIF packets that draw them. The GIF reads both straight from the program. The sounds are blocks
 of the SPU2, after a table of where in its memory each one starts.
 ******************************************************************************/


//==============================================================================
// Pictures
//==============================================================================

fnc DrawPicture(EE a0, EE a1) \s0,s1                    // asset, number of the picture
{
    s0 = a0
    s1 = a1
    call FlushDraw()                        // what was drawn before lies below

    lw t0, :Asset.Address(s0)
    sll t1, s1, 3
    addu t1, t0, t1
    lw t2, $0(t1)
    lw a1, $4(t1)
    addu a0, t0, t2
    call SendGif(a0, a1)
}


//==============================================================================
// Table
//==============================================================================

Assets.Environment:
    hexcode :File.Environment
    hexcode :File.Environment.size

Assets.Font:                                // drawn for this menu
    hexcode :File.Font
    hexcode :File.Font.size

Assets.Icons:
    hexcode :File.Icons
    hexcode :File.Icons.size

Assets.Logo:
    hexcode :File.Logo
    hexcode :File.Logo.size

Assets.Screen:                              // background, logo
    hexcode :File.Screen
    hexcode :File.Screen.size

Assets.Sounds:                              // see Sound.cds
    hexcode :File.Sounds
    hexcode :File.Sounds.size

Assets.Starter:                             // the programs for the IOP
    hexcode :File.Starter
    hexcode :File.Starter.size

Assets.SoundChip:
    hexcode :File.SoundChip
    hexcode :File.SoundChip.size

Assets.NetSys:                              // icon.sys and the icon of the network configuration
    hexcode :File.NetSys
    hexcode :File.NetSys.size

Assets.NetIcon:
    hexcode :File.NetIcon
    hexcode :File.NetIcon.size


//==============================================================================
// Files
//==============================================================================

resource %next File.Environment "environment.bin"
resource %next File.Font "font_atlas.bin"
resource %next File.Icons "ui_atlas.bin"
resource %next File.Logo "chrome_logo.bin"
resource %next File.Screen "screen.bin"
resource %next File.Sounds "sounds.bin"
resource %next File.NetSys "network_sys.bin"
resource %next File.NetIcon "network_icon.bin"
resource %next File.Starter "../../build/iop/Starter.bin"
resource %next File.SoundChip "../../build/iop/SoundChip.irx"

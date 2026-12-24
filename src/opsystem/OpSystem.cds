/*******************************************************************************
 OpSystem - the program the EE kernel loads from ROM and starts with ExecPS2()

 Stub: it halts here. The system browser and the game launcher will go in this file.
 ******************************************************************************/

address $00100000

fnc OpSystem(EE a0, EE a1)                              // argc, argv
{
    while (1)
    {
    }
}

elf.entry :OpSystem

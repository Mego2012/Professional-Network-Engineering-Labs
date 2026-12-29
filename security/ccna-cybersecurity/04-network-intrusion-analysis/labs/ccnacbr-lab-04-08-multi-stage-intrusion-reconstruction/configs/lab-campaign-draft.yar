/*
  Lab 04-08 - the first draft of the implant rule (one detection bug; see README section 11).
*/

rule LAB_Implant_Config_Draft
{
    meta:
        description = "Lab sample: implant configuration"
        scope = "lab only"
    strings:
        $magic = "LABIMPLANT/"
        $c2    = "c2=http://"
    condition:
        $magic and $c2
}

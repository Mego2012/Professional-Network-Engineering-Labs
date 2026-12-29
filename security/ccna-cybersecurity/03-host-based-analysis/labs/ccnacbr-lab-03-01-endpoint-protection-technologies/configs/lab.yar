// Lab 03-01 YARA rules - teaching rules for the inert sample set
rule LAB_EICAR_Test_File
{
    meta:
        description = "EICAR anti-malware test string at file start"
    strings:
        $e = "EICAR-STANDARD-ANTIVIRUS-TEST-FILE"
    condition:
        $e in (0..68)
}

rule LAB_PowerShell_Dropper_Strings
{
    meta:
        description = "Download-and-execute idioms often found in PowerShell droppers (also in admin scripts - verify)"
    strings:
        $a = "DownloadFile" ascii nocase
        $b = "Net.WebClient" ascii nocase
        $c = "-w hidden" ascii nocase
        $d = "-enc" ascii nocase
    condition:
        filesize < 50KB and 2 of them
}

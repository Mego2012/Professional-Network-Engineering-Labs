// Lab 04-14 YARA rules — FINAL. Samples are harmless text files made by make_samples.py.
rule Lab_Dropper_Marker
{
    meta:
        description = "Lab 04-14 simulated dropper script (marker + function name together)"
        test_case = "dropper"
    strings:
        $marker = "LAB-DROPPER-MARKER" ascii wide
        $func = "Invoke-LabPayload" nocase
        $dl = "DownloadString(" nocase
    condition:
        filesize < 200KB and $marker and ($func or $dl)
}

rule Lab_Ransom_Note
{
    meta:
        description = "Lab 04-14 simulated ransom note"
    strings:
        $n1 = "your files are 'locked'" nocase
        $n2 = /recovery@[a-z0-9.-]+\.example/ nocase
    condition:
        all of them
}

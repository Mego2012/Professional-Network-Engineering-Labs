// Lab 04-14 YARA rules — as merged last sprint (faulty)
rule Lab_Dropper_Marker
{
    strings:
        $marker = "LAB-DROPPER-MARKER" ascii wide
        $func = "Invoke-LabPayload" nocase
        $dl = "DownloadString(" nocase
    condition:
        any of them
}

rule Lab_Ransom_Note
{
    strings:
        $n1 = "your files are 'locked'"
        $n2 = /recovery@[a-z0-9.-]+\.example/
    condition:
        all of them
}

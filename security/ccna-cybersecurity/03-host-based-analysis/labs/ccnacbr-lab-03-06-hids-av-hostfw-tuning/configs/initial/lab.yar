// Lab 03-06 YARA rules - AS HANDED OVER
rule LAB_EICAR_Test_File
{
    strings:
        $e = "EICAR-STANDARD-ANTIVIRUS-TEST-FILE"
    condition:
        $e at 0
}

rule LAB_PowerShell_Downloader
{
    strings:
        $a = "Net.WebClient" ascii nocase
        $b = "DownloadFile" ascii nocase
        $c = "-w hidden" ascii nocase
    condition:
        filesize < 2KB and all of them
}

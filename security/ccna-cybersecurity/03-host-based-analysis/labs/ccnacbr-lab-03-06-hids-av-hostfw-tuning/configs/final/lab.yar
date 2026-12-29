// Lab 03-06 YARA rules - corrected
rule LAB_EICAR_Test_File
{
    strings:
        $e = "EICAR-STANDARD-ANTIVIRUS-TEST-FILE"
    condition:
        $e in (0..68)
}

rule LAB_PowerShell_Downloader
{
    strings:
        $dl1 = "Net.WebClient" ascii nocase
        $dl2 = "Net.Http.HttpClient" ascii nocase
        $dl3 = "DownloadFile" ascii nocase
        $dl4 = "GetByteArrayAsync" ascii nocase
        $ex1 = "-w hidden" ascii nocase
        $ex2 = "Start-Process" ascii nocase
    condition:
        filesize < 100KB and any of ($dl*) and any of ($ex*)
}

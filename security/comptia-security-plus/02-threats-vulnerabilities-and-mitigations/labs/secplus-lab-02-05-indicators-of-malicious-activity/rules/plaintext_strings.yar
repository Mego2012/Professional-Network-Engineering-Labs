rule Lab_Ransom_Note_Strings
{
    meta:
        description = "Plaintext strings typical of a ransom note (lab sample only)"
        author = "Security+ lab 02-05"
    strings:
        $a = "your files have been encrypted" nocase
        $b = "bitcoin" nocase
        $c = /contact\s+[a-z0-9._-]+@[a-z0-9.-]+\.example\.(net|org|com)/ nocase
    condition:
        2 of them
}

rule Lab_Keylogger_Strings
{
    meta:
        description = "API and path strings left in a keylogger-like lab sample"
    strings:
        $hook = "SetWindowsHookExA" ascii
        $ll = "WH_KEYBOARD_LL" ascii
        $out = "\\ProgramData\\k.dat" ascii
    condition:
        all of them
}

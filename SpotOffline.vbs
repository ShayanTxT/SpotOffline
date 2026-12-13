Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
venvPyw = dir & "\.venv\Scripts\pythonw.exe"
If fso.FileExists(venvPyw) Then
    shell.Run """" & venvPyw & """ """ & dir & "\main.py""", 1, False
Else
    shell.Run "pythonw """ & dir & "\main.py""", 1, False
End If
